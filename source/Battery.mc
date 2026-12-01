using Toybox.System;

import Toybox.Lang;

// The watch's battery through the climb, for pages 26 and 27 (#72, design/page-26.md): how fast it
// falls, to colour the charge expected at the top and at the destination. A fixed rate at the start,
// then adapted from the readings taken during the activity (owner, 2026-11-30): the starting rate
// counts as PRIOR_H hours of readings at it, so the rate is (START * PRIOR_H + the fall since the
// first reading) / (PRIOR_H + the hours since), the starting rate's at the first reading, half the
// climber's own after PRIOR_H hours, a quarter after three times that. The readings' whole percents
// (and a reading that steps down just after the first) move it little early on, and a watch that drains
// faster or slower than the starting rate is followed within the first hours. A charge above the first
// reading (a power bank on the way) starts the count again from there, so the rate never goes below 0
// and a charge never reads as a watch that drains backwards.
class Drain {

    // The starting rate, in percent of the charge an hour: a conservative default from Garmin's GPS
    // battery figures for the supported watches (design/page-26.md, which gives the figures and their
    // sources).
    static const START = 8.0;
    // The starting rate's weight, in hours of readings.
    static const PRIOR_H = 1.0;

    // The first reading counted (its time in reading seconds and its charge), and the last; null before
    // the first.
    var t0 as Number? = null;
    var c0 as Float = 0.0;
    var t1 as Number = 0;
    var c1 as Float? = null;

    function initialize() {
    }

    // The watch's charge now, in percent: what Tracker.update hands add at every reading.
    static function charge() as Float? {
        return System.getSystemStats().battery;
    }

    // A reading of charge c (percent; null: none) at t (reading seconds). The first starts the count,
    // and so does one above the first (the watch charged) or before it (the clock gone back).
    function add(t as Number, c as Float?) as Void {
        if (c == null) { return; }
        var s = t0;
        if (s == null || c > c0 || t < s) {
            t0 = t;
            c0 = c;
        }
        t1 = t;
        c1 = c;
    }

    // The rate the charge falls at, in percent an hour: START before any reading, then blended with
    // the climb's own (above).
    function rate() as Float {
        var s = t0, c = c1;
        if (s == null || c == null) { return START; }
        return (START * PRIOR_H + (c0 - c)) / (PRIOR_H + (t1 - s) / 3600.0);
    }

    // The charge at the last reading, null before any.
    function now() as Float? {
        return c1;
    }
}
