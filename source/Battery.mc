using Toybox.System;

import Toybox.Lang;

// The watch's battery through the climb, for pages 26 and 27 (#72, design/page-26.md): how fast it
// falls, to colour the charge expected at the top and at the destination. A fixed rate at the start,
// then adapted from the readings taken during the activity (owner, 2026-11-30): the starting rate
// counts as PRIOR_H hours of readings at it, so the rate is (START * PRIOR_H + the fall since the
// first reading counted) / (PRIOR_H + the hours since): the starting rate's at that reading, the two
// weighed equally PRIOR_H hours on, the starting rate a quarter of the weight at three times that. The
// readings' whole percents (and a reading that steps down just after the first) move it little early
// on, and a watch that drains faster or slower than the starting rate is followed within the first
// hours. A rise of RISE or more above the lowest reading so far (a power bank on the way, whether or
// not it brings the charge back above the first reading) starts the count again from there, so a
// charge never reads as a watch that drains slowly; a smaller rise (the readings' jitter) does not,
// and as it is below START * PRIOR_H the rate never goes below 0. In the replay build, whose readings
// run far faster than the battery falls, the rate holds at START.
class Drain {

    // The starting rate, in percent of the charge an hour: a conservative default from Garmin's GPS
    // battery figures for the supported watches (design/page-26.md, which gives the figures and their
    // sources).
    static const START = 8.0;
    // The starting rate's weight, in hours of readings.
    static const PRIOR_H = 1.0;
    // The rise above the lowest reading, in percent, that counts as a charge.
    static const RISE = 1.0;

    // The first reading counted (its time in reading seconds and its charge), and the last; null before
    // the first.
    var t0 as Number? = null;
    var c0 as Float = 0.0;
    var t1 as Number = 0;
    var c1 as Float? = null;
    // The lowest reading since the first counted.
    var lo as Float = 0.0;

    function initialize() {
    }

    // The watch's charge now, in percent: what Tracker.update hands add at every reading.
    static function charge() as Float? {
        return System.getSystemStats().battery;
    }

    // A reading of charge c (percent; null: none) at t (reading seconds). The first starts the count,
    // and so does one RISE above the lowest since (the watch charged) or before the first (the clock
    // gone back).
    function add(t as Number, c as Float?) as Void {
        if (c == null) { return; }
        var s = t0;
        if (s == null || c >= lo + RISE || t < s) {
            t0 = t;
            c0 = c;
            lo = c;
        } else if (c < lo) {
            lo = c;
        }
        t1 = t;
        c1 = c;
    }

    // The rate the charge falls at, in percent an hour (blend).
    (:noreplay)
    function rate() as Float {
        return blend();
    }

    // The replay build's: START (above).
    (:replay)
    function rate() as Float {
        return START;
    }

    // START before any reading, then blended with the climb's own (above).
    function blend() as Float {
        var s = t0, c = c1;
        if (s == null || c == null) { return START; }
        return (START * PRIOR_H + (c0 - c)) / (PRIOR_H + (t1 - s) / 3600.0);
    }

    // The charge at the last reading, null before any.
    function now() as Float? {
        return c1;
    }
}
