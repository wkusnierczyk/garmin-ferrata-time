using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;
import Toybox.Test;

// Rests out of the pace and Auto Pause (#208): the pace counts moving time, the part's active time
// less the resting the standing still of pages 35 and 36 detects (owner, Q72), whatever the setting;
// Auto Pause, on, pauses the climb at a stop seen and resumes it at the first sample that moves, or
// at Start, the time auto-paused resting. On the demo route, from the head at 1290 m (ActivityTest's
// readings: every 10 s, no fix unless said).
module AutoPauseTest {

    function started() as Tracker { return ActivityTest.started(); }

    function feed(t as Tracker, t0 as Number, t1 as Number, alt as Float, rate as Float) as Void {
        ActivityTest.feed(t, t0, t1, alt, rate, 0.0, -1.0);
    }

    function near(a as Float, b as Float, e as Float) as Boolean { return (a - b).abs() <= e; }

    // The part's guidebook minutes done, as the pace counts them.
    function done(t as Tracker) as Float { return Climb.minuteAtDistance(t.d) - t.m0; }

    // ---------------------------------------------------------------- the pace

    // Five minutes up the first wall, then ten standing on the Ledge: the stopwatch keeps the rest
    // (active time), the pace leaves it out, the part's moving minutes per guidebook minute.
    (:test)
    function restsOutOfThePace(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 300, 1290.3, 0.3);
        feed(t, 310, 900, 1378.0, 0.0);
        Test.assertEqualMessage(t.activeS, 900, "the stopwatch keeps the rest");
        Test.assertMessage(t.resting() > 550, "resting seen: " + t.resting());
        Test.assertEqualMessage(t.movingS(), t.activeS - t.resting(), "moving: active less resting");
        var m = done(t);
        Test.assertMessage(m >= Tracker.PACE_AFTER, "a pace of its own, " + m + " guidebook minutes done");
        Test.assertMessage(near(t.pace, t.movingS() / 60.0 / m, 0.001), "the pace on moving time: " + t.pace);
        Test.assertMessage(t.pace < t.activeS / 60.0 / m - 0.1, "below the active time's " + (t.activeS / 60.0 / m));
        Numbers.fromTracker(t, 1.0);
        Test.assertEqualMessage(Numbers.activeMin, 15.0, "page 16's stopwatch: 15 minutes");
        Test.assertEqualMessage(Numbers.totalMin, 15.0, "page 35's total: 15 minutes");
        ActivityTest.set(0.0, 0.0, 0);
        return true;
    }

    // The ferrata's pace counts the ferrata's rests only: a stop on the approach stays the approach's;
    // one standing across the head, seen on the ferrata and counted back to the window's start on the
    // approach, counts on the ferrata only from the head.
    (:test)
    function theApproachsRestsStayThere(logger as Logger) as Boolean {
        var t = new Tracker(RouteTest.demo());
        t.start(:approachPoint, new Reading(1230.0, null, null, 0));
        feed(t, 10, 300, 1230.0, 0.0);
        feed(t, 310, 400, 1231.0, 0.5);
        t.startAscent(new Reading(1290.0, null, null, 410));
        Test.assertMessage(t.resting() > 250 && t.partRestS == t.resting(), "the approach's stop: " + t.resting());
        feed(t, 420, 710, 1290.3, 0.3);
        Test.assertEqualMessage(t.movingS(), t.activeS - t.partActiveS, "the ferrata's pace: none of it");

        t = new Tracker(RouteTest.demo());
        t.start(:approachPoint, new Reading(1230.0, null, null, 0));
        feed(t, 10, 300, 1230.0, 0.5);
        feed(t, 310, 360, 1375.0, 0.0);
        t.startAscent(new Reading(1375.0, null, null, 370));
        feed(t, 380, 500, 1375.0, 0.0);
        Test.assertEqualMessage(t.stops, 1, "a stop across the head");
        Test.assertMessage(t.resting() > t.activeS - t.partActiveS, "counted from before the head: " + t.resting());
        Test.assertEqualMessage(t.resting() - t.partRestS, t.activeS - t.partActiveS, "the ferrata's part: from the head");
        Test.assertEqualMessage(t.movingS(), 0, "nothing moving on the ferrata yet");
        return true;
    }

    // Ferrata Demo's pace follows the same rule on its demo stops (Climb.demoRested), which its clock
    // has besides its tiring climber's moving clock (DemoInput.clockAt): the pace the tracker measures
    // is the tiring climber's, stops or not, and the clock is later by the stops.
    (:test)
    function theDemosPaceLeavesItsStopsOut(logger as Logger) as Boolean {
        var f = new TestFeed(RouteTest.demo(), true, false);
        f.start(:head);
        var input = f.input as DemoInput, T = Climb.totalM().toFloat();
        Test.assertMessage(f.tracker.demoRests && !f.autoPauseOn(), "the demo's stops; no Auto Pause");
        var marks = [50.0, 100.0, 135.0] as Array<Float>;
        for (var i = 0; i < marks.size(); i++) {
            while (input.minute < marks[i]) { f.tick(); }
            var m = input.minute, rest = Climb.demoRested(m, Climb.PACE)[0], moving = Climb.demoElapsed(m, T, Climb.PACE);
            Test.assertMessage(rest > 0, "minute " + m + ": stops behind, " + rest);
            Test.assertMessage(near(f.tracker.pace, moving / m, 0.02), "minute " + m + ": pace " + f.tracker.pace + ", the tiring climber's " + (moving / m));
            Test.assertMessage(near(f.tracker.state().clock(), Climb.START_CLOCK + moving + rest, 0.1), "minute " + m + ": the clock with the stops");
        }
        return true;
    }

    // A stop seen counts back 2 minutes at once, more than the second since the last reading: what is
    // not taken off the place then is taken off the time after (restDebt), so with a reading a second,
    // as on the watch, the place is where moving time puts it. 10 minutes up a 100 m wall (pace 1),
    // 5 walking a 600 m flat of 10 guidebook minutes with a fix (60 m a minute), 10 standing, then 3
    // walking: about 180 m on from where the standing began (less the seconds of walking the
    // detection counts as resting either side of the stop), not 300 (the 2 minutes before the stop
    // was seen kept as progress).
    (:premium, :test)
    function aStopSeenHoldsThePlace(logger as Logger) as Boolean {
        var t = new Tracker(RouteTest.made([[100, 100], [600, 0], [100, 100]]));
        t.start(:head, new Reading(1000.0, 46.0, 7.0, 0));
        var east = 1.0 / (111320.0 * Math.cos(Math.toRadians(46.0)));
        for (var s = 1; s <= 600; s++) { t.update(new Reading((1000.0 + s / 6.0).toFloat(), 46.0, 7.0, s)); }
        for (var s = 601; s <= 900; s++) { t.update(new Reading(1100.0, 46.0, (7.0 + (s - 600) * east).toFloat(), s)); }
        var d0 = t.d, lon = (7.0 + 300 * east).toFloat();
        Test.assertMessage(d0 > 390.0 && d0 < 410.0, "5 minutes along the flat: " + d0);
        for (var s = 901; s <= 1500; s++) { t.update(new Reading(1100.0, 46.0, lon, s)); }
        Test.assertEqualMessage(t.stops, 1, "a stop");
        for (var s = 1501; s <= 1680; s++) { t.update(new Reading(1100.0, 46.0, (lon + (s - 1500) * east).toFloat(), s)); }
        Test.assertMessage(t.stillFrom == null && t.restDebt == 0, "moving again, nothing left to take off");
        Test.assertMessage(t.d > d0 + 100.0 && t.d < d0 + 200.0, "3 minutes on from the standing: " + (t.d - d0));
        Test.assertMessage(near(t.pace, 1.0, 0.05), "the pace on moving time: " + t.pace);
        // The section boundaries on moving time too (owner, Q82): the wall's top at 10:00, the flat's
        // end at its 10 guidebook minutes more, the 10 standing in neither.
        var lonNow = (lon + 180 * east).toFloat();
        for (var s = 1681; s <= 2400 && t.bounds.size() < 3; s++) {
            t.update(new Reading(1100.0, 46.0, (lonNow + (s - 1680) * east).toFloat(), s));
        }
        Test.assertEqualMessage(t.bounds.size(), 3, "past the flat's end");
        Test.assertMessage(t.bounds[1] >= 595 && t.bounds[1] <= 605, "the wall's top: " + t.bounds[1]);
        Test.assertMessage(t.bounds[2] >= 1140 && t.bounds[2] <= 1260, "the flat's end on moving time: " + t.bounds[2]);
        Numbers.fromTracker(t, 1.0);
        Test.assertMessage(Numbers.movingMin < Numbers.activeMin - 8, "the average's minutes, moving: " + Numbers.movingMin);
        ActivityTest.set(0.0, 0.0, 0);
        return true;
    }

    // A stop seen after a boundary, counting back before it, takes moving time below that boundary's:
    // a later boundary passed while it is open (an end at the top) never takes less than the last, so
    // the times kept stay a previous climb (Feed.checkPrevious; Codex on PR #212).
    (:premium, :test)
    function boundsNeverGoBack(logger as Logger) as Boolean {
        // Up the first wall to 1377.3 m, then a step onto the Ledge at 1379 m, past the wall's top
        // (90 m up) but within 2 m of the last sample: standing there from 300 s, the boundary at 310 s.
        var t = started();
        feed(t, 10, 300, 1290.3, 0.3);
        feed(t, 310, 310, 1379.0, 0.0);
        var at = t.bounds.size(), b = t.bounds[at - 1];
        Test.assertMessage(at >= 2 && b > 0, "a boundary passed: " + t.bounds);
        feed(t, 320, 450, 1379.0, 0.0);
        Test.assertMessage(t.stillFrom != null && t.movingS() < b, "the stop counts back before it: " + t.movingS() + " < " + b);
        t.end(t.route.point("top"), new Reading(1378.0, null, null, 460));
        var bs = t.bounds;
        for (var i = 1; i < bs.size(); i++) { Test.assertMessage(bs[i] >= bs[i - 1], "never going back: " + bs); }
        Test.assertMessage(Feed.checkPrevious(bs, Climb.count()) != null, "kept as a previous climb: " + bs);
        return true;
    }

    // A previous climb kept by a build before #208, on active time, is not read as one on moving time
    // (owner, Q82): the app keeps the times under another key.
    (:premium, :test)
    function thePreviousClimbOnMovingTime(logger as Logger) as Boolean {
        var key = AppFeed.PREVIOUS as String;
        Test.assertMessage(!key.equals("previous."), "another key than the older builds': " + key);
        return true;
    }

    // ---------------------------------------------------------------- Auto Pause, the tracker

    // On: two minutes standing pause the climb at the sample that sees it (the timer then excludes the
    // rest, the place held); the first sample that moves resumes it. The time auto-paused is resting,
    // in the activity's clock (pages 35 and 36), out of the active time and the pace; one stop.
    (:test)
    function aStopPausesAndMovingResumes(logger as Logger) as Boolean {
        var t = started();
        t.autoPause = true;
        feed(t, 10, 300, 1290.3, 0.3);
        feed(t, 310, 410, 1378.0, 0.0);
        Test.assertEqualMessage(t.phase, Tracker.ASCENT, "not yet: under two minutes");
        feed(t, 420, 420, 1378.0, 0.0);
        Test.assertMessage(t.phase == Tracker.PAUSED && t.autoPaused && t.pausedFrom == Tracker.ASCENT, "paused at the stop seen");
        var d = t.d, active = t.activeS;
        feed(t, 430, 900, 1378.0, 0.0);
        Test.assertMessage(t.phase == Tracker.PAUSED && t.autoPaused, "still paused");
        Test.assertEqualMessage(t.activeS, active, "the active time held");
        Test.assertEqualMessage(t.autoS, 900 - active, "the time auto-paused");
        Test.assertEqualMessage(t.d, d, "the place held");
        Test.assertEqualMessage(t.resting(), 600, "resting from the stop's start, the pause in it");
        feed(t, 910, 910, 1378.0, 0.0);
        feed(t, 920, 1200, 1383.0, 0.5);
        Test.assertMessage(t.phase == Tracker.ASCENT && !t.autoPaused, "moving resumes");
        Test.assertEqualMessage(t.autoS, 920 - active, "resumed at the first sample that moved");
        Test.assertEqualMessage(t.actS(), 1200, "the activity's clock: active and auto-paused");
        Test.assertEqualMessage(t.stops, 1, "one stop");
        Test.assertMessage(t.resting() >= 620 && t.resting() <= 630, "resting to the move: " + t.resting());
        Test.assertEqualMessage(t.movingS(), t.activeS - (t.resting() - t.autoS), "the pace: active less resting, the pause in neither");
        Numbers.fromTracker(t, 1.0);
        Test.assertEqualMessage(Numbers.totalMin, 20.0, "page 35's total: the auto pause in it");
        Test.assertEqualMessage(Numbers.activeMin, t.activeS / 60.0, "page 16's stopwatch: without it");
        ActivityTest.set(0.0, 0.0, 0);
        return true;
    }

    // Off (the default), nothing pauses; turned off during an auto pause, the next reading resumes.
    (:test)
    function offNothingPauses(logger as Logger) as Boolean {
        var t = started();
        Test.assertMessage(!t.autoPause, "off by default");
        feed(t, 10, 900, 1290.0, 0.0);
        Test.assertMessage(t.phase == Tracker.ASCENT && t.stops == 1, "a stop, no pause");
        t = started();
        t.autoPause = true;
        feed(t, 10, 300, 1290.0, 0.0);
        Test.assertMessage(t.autoPaused, "paused");
        t.autoPause = false;
        feed(t, 310, 310, 1290.0, 0.0);
        Test.assertMessage(t.phase == Tracker.ASCENT && !t.autoPaused, "turned off: resumed");
        return true;
    }

    // A manual pause stays out of every count, an auto pause made one (Back) keeps its time so far as
    // resting and counts nothing from then; a manual resume (Start) leaves the stop going on, which
    // pauses nothing again until a new one.
    (:test)
    function manualOverAuto(logger as Logger) as Boolean {
        var t = started();
        t.autoPause = true;
        feed(t, 10, 300, 1290.0, 0.0);
        Test.assertMessage(t.autoPaused, "auto-paused");
        t.pause(new Reading(1290.0, null, null, 400));
        Test.assertMessage(t.phase == Tracker.PAUSED && !t.autoPaused, "the climber's pause now");
        var auto = t.autoS;
        Test.assertMessage(auto > 0, "the auto pause's time kept: " + auto);
        feed(t, 410, 1000, 1290.0, 0.0);
        Test.assertEqualMessage(t.autoS, auto, "nothing counts while paused by the climber");
        t.resume(new Reading(1290.0, null, null, 1010));
        feed(t, 1020, 1400, 1290.0, 0.0);
        Test.assertMessage(t.phase == Tracker.ASCENT, "standing on after Continue: no pause again");
        Test.assertEqualMessage(t.stops, 1, "the same stop");
        t = started();
        t.autoPause = true;
        feed(t, 10, 300, 1290.0, 0.0);
        t.resume(new Reading(1290.0, null, null, 305));
        Test.assertMessage(t.phase == Tracker.ASCENT && !t.autoPaused, "Start resumes");
        feed(t, 310, 900, 1290.0, 0.0);
        Test.assertMessage(t.phase == Tracker.ASCENT, "the stop going on pauses nothing again");
        feed(t, 910, 1000, 1295.0, 0.5);
        feed(t, 1010, 1300, 1340.0, 0.0);
        Test.assertMessage(t.autoPaused, "a new stop does");
        return true;
    }

    // On the approach too: the approach's phase comes back.
    (:test)
    function onTheApproach(logger as Logger) as Boolean {
        var t = new Tracker(RouteTest.demo());
        t.autoPause = true;
        t.start(:approachPoint, new Reading(1230.0, null, null, 0));
        feed(t, 10, 300, 1230.0, 0.0);
        Test.assertMessage(t.autoPaused && t.pausedFrom == Tracker.APPROACH, "paused on the approach");
        feed(t, 310, 400, 1235.0, 0.5);
        Test.assertEqualMessage(t.phase, Tracker.APPROACH, "back on the approach");
        return true;
    }

    // On an approach with a track, where each fix sets the place (Tracker.approachByGps), a stop seen
    // pauses too (Codex on PR #212), and moving along the track resumes: the Daubenhorn, standing at
    // its approach's start, then walking on along its track.
    (:test)
    function onAGpsApproach(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn(), tr = r.track as Array;
        var p0 = tr[0] as Array, p1 = tr[3] as Array;
        var t = new Tracker(r);
        t.autoPause = true;
        t.start(:approachPoint, new Reading(2348.0, p0[0] as Float, p0[1] as Float, 0));
        for (var s = 10; s <= 300; s += 10) { t.update(new Reading(2348.0, p0[0] as Float, p0[1] as Float, s)); }
        Test.assertMessage(t.autoPaused && t.pausedFrom == Tracker.APPROACH, "auto-paused on the track");
        var d = t.d, active = t.activeS;
        Test.assertMessage(active < 160, "the timer held from the stop seen: " + active);
        Test.assertEqualMessage(t.resting(), 290, "resting from the window's start, the pause in it");
        t.update(new Reading(2347.0, p1[0] as Float, p1[1] as Float, 310));
        Test.assertMessage(t.phase == Tracker.APPROACH && !t.autoPaused, "moving along the track resumes");
        t.update(new Reading(2346.0, p1[0] as Float, p1[1] as Float, 311));
        Test.assertMessage(t.d > d && t.restDebt == 0, "the fix places the climber, nothing owed: " + t.d);
        Test.assertEqualMessage(t.stops, 1, "one stop");
        return true;
    }

    // ---------------------------------------------------------------- kept for a resume (#54)

    // The time auto-paused, and the part's at its start with its resting, kept; a climb kept while
    // auto-paused resumes paused, as any, the climber's to continue. One kept before has none: no time
    // auto-paused, and its resting so far before the part, so its pace goes on from active time.
    (:test)
    function keptThroughAResume(logger as Logger) as Boolean {
        var t = started();
        t.autoPause = true;
        feed(t, 10, 600, 1290.0, 0.0);
        t.partRestS = 30;
        var k = t.toDict();
        Test.assertEqualMessage(k["auto"] as Number, t.autoS, "kept: the time auto-paused");
        Test.assertEqualMessage(k["auto0"] as Number, 0, "and the part's");
        Test.assertEqualMessage(k["rest0"] as Number, 30, "and the part's resting");
        var u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(u.phase == Tracker.PAUSED && u.pausedFrom == Tracker.ASCENT && !u.autoPaused, "paused, the climber's");
        Test.assertMessage(u.resting() > 0, "resting kept: " + u.resting());
        Test.assertMessage(u.autoS == t.autoS && u.partRestS == 30 && u.resting() == t.resting(), "restored");
        Test.assertMessage(u.stillFrom == u.actS(), "the stop going on, from there");
        k.remove("auto");
        k.remove("auto0");
        k.remove("rest0");
        k["rest"] = t.activeS;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker?;
        Test.assertMessage(u != null && u.resting() > 0, "an older climb: its resting kept");
        Test.assertMessage(u != null && u.autoS == 0 && u.partRestS == u.resting(), "an older climb: none, its rests the part's before");
        k = t.toDict();
        k["auto0"] = t.autoS + 1;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker?;
        Test.assertMessage(u != null && u.autoS == 0 && u.partAutoS == 0, "the part's above the whole: none");
        k = t.toDict();
        k["rest0"] = t.resting() + 1;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker?;
        Test.assertMessage(u != null && u.partRestS == u.resting(), "the part's resting above the whole: all before");
        k["auto"] = 1.5;
        Test.assertMessage(Tracker.fromDict(t.route, new Kept(k)) == null, "a Float: dropped");
        return true;
    }

    // ---------------------------------------------------------------- the feed and the flow

    function flow() as FlowMenus { return FlowTest.flow(); }

    // n readings 10 s apart, the watch at alt, as the view ticks.
    function ticks(f as FlowMenus, n as Number, alt as Float) as Void {
        var input = (f.feed as FlowFeed).set;
        for (var i = 0; i < n; i++) {
            input.t += 10;
            input.alt = alt;
            f.feed.tick();
            f.tick(10000);
        }
    }

    // The flow alone, in every build (Ferrata Demo's and the replay build's record nothing): no menu
    // opens at an auto pause, the pages keep the screen; Start resumes; Back makes the pause the
    // climber's, with the pause menu.
    (:test)
    function theFlow(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:head);
            ticks(f, 13, 1290.0);
            Test.assertMessage(f.feed.autoPaused() && f.menu == null && f.toast != null, "auto-paused, no menu: AUTO PAUSED");
            ticks(f, 1, 1290.0);
            Test.assertMessage(f.feed.autoPaused() && f.toast == null && !f.onScreen(), "then the pages");
            f.press(:start);
            Test.assertMessage(f.phase() == Tracker.ASCENT && f.menu == null, "Start resumes, no menu");
            ticks(f, 16, 1300.0);
            Test.assertMessage(f.feed.autoPaused(), "a new stop: auto-paused again");
            f.press(:back);
            Test.assertMessage(f.feed.paused() && !f.feed.autoPaused(), "Back: the climber's pause");
            Test.assertEqualMessage((f.menu as FlowMenu).id, :paused, "the pause menu");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // With the activity, in Ferrata Premium only, where the climb records (as RecorderTest's; Lite
    // records nothing, #295): it follows (its
    // timer stopped and started, no pause menu counted), no menu opens and the pages keep the screen
    // under the pause symbol once AUTO PAUSED has shown (#218); Start resumes; Back makes the pause the climber's, with the pause menu. The
    // setting, from the pause menu: AUTO PAUSE, On or Off.
    (:test, :premium, :noreplay, :nodemo)
    function theFlowAndTheActivity(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:head);
            var r = f.feed.recorder as Recorder;
            ticks(f, 11, 1290.0);
            Test.assertMessage(!f.feed.paused() && r.running, "not yet");
            ticks(f, 2, 1290.0);
            Test.assertMessage(f.feed.autoPaused(), "auto-paused");
            Test.assertMessage(!r.running && r.pauseMenus == 0, "the timer stopped, no pause menu counted");
            Test.assertMessage(f.menu == null && f.toast != null, "no menu: AUTO PAUSED (#218)");
            ticks(f, 1, 1290.0);
            Test.assertMessage(f.toast == null && !f.onScreen(), "then the pages");
            Test.assertMessage(f.feed.changed == false && f.feed.kept != null, "kept at the change");
            Test.assertMessage(f.press(:start), "Start taken");
            Test.assertMessage(f.phase() == Tracker.ASCENT && f.menu == null && r.running, "Start resumes, no menu");

            ticks(f, 3, 1300.0);
            ticks(f, 13, 1300.0);
            Test.assertMessage(f.feed.autoPaused(), "a new stop: auto-paused again");
            f.press(:back);
            Test.assertMessage(f.feed.paused() && !f.feed.autoPaused(), "Back: the climber's pause");
            Test.assertEqualMessage((f.menu as FlowMenu).id, :paused, "the pause menu");
            Test.assertEqualMessage(r.pauseMenus, 1, "counted");
            // Off in the settings menu (#320).
            var s = new TestSettings(false);
            Test.assertEqualMessage(s.inUse(:autoPause), 0, "On in use");
            s.pick(:autoPause, 1);
            Test.assertMessage(!Flow.autoPause, "off");
            FlowTest.choose(f, :continue);
            ticks(f, 30, 1300.0);
            Test.assertMessage(f.phase() == Tracker.ASCENT, "off: no pause");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // Continue approach on the head's offer (HEAD?, opened before the stop was seen) closes the offer and
    // leaves an auto pause as it is: only the pause menu's Continue resumes, and moving on (the review
    // of PR #212).
    (:test)
    function theHeadsOfferLeavesTheAutoPause(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:approachPoint);
            Test.assertMessage(f.offerHead(), "the head's offer");
            ticks(f, 13, 1270.0);
            Test.assertMessage(f.feed.autoPaused() && (f.menu as FlowMenu).id == :head, "auto-paused under the offer");
            f.press(:back);
            Test.assertMessage(f.toast == null && (f.menu as FlowMenu).id == :head, "Back on AUTO PAUSED: closed, the offer stays (#218)");
            FlowTest.choose(f, :continue);
            Test.assertMessage(f.menu == null && f.feed.autoPaused(), "the offer closed, still auto-paused");
            ticks(f, 1, 1275.0);
            Test.assertEqualMessage(f.phase(), Tracker.APPROACH, "moving on resumes");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // ---------------------------------------------------------------- announced (#218)

    // n ticks of the view, the readings 10 s apart, the watch at alt, the flow's ms each: under the
    // view's 10 s, a toast outlasts several readings.
    function ticksOf(f as FlowMenus, n as Number, alt as Float, ms as Number) as Void {
        var input = (f.feed as FlowFeed).set;
        for (var i = 0; i < n; i++) {
            input.t += 10;
            input.alt = alt;
            f.feed.tick();
            f.tick(ms);
        }
    }

    // Ticks, the watch at alt, until Auto Pause has paused the climb (paused) or resumed it, at most 30.
    function tickUntil(f as FlowMenus, alt as Float, paused as Boolean) as Void {
        for (var i = 0; i < 30 && f.feed.autoPaused() != paused; i++) { ticks(f, 1, alt); }
        Test.assertEqualMessage(f.feed.autoPaused(), paused, paused ? "auto-paused" : "resumed");
    }

    function buzzes(f as FlowMenus) as Number { return (f as UnitsFlow).buzzes; }

    // The flow's cues (#122), and the last one, -1 for none.
    function cues(f as FlowMenus) as Array<Number> { return (f as UnitsFlow).cues; }

    function last(f as FlowMenus) as Number {
        var c = cues(f);
        return c.size() > 0 ? c[c.size() - 1] : -1;
    }

    // The toast drawn: its text in its colour over the whole screen shaded; FlowDraw.draw leaves the
    // pages the screen (the view draws them, then the toast), on the approach's screen it draws it.
    function toastDrawn(f as FlowMenus, want as String, colour as Number, pages as Boolean) as Void {
        var d = NextTest.recorder();
        d.reset();
        Test.assertEqualMessage(FlowDraw.draw(d, f), !pages, pages ? "the pages under it" : "the approach's screen under it");
        if (pages) { FlowDraw.toast(d, f); }
        var at = -1;
        for (var i = 0; i < d.strs.size() && at < 0; i++) { if (want.equals(d.strs[i])) { at = i; } }
        Test.assertMessage(at >= 0, want + " drawn: " + d.strs);
        Test.assertEqualMessage(d.cols[at], colour, want + "'s colour");
        var s = d.shades[d.shades.size() - 1];
        Test.assertMessage(s[0] == 0.0 && s[1] == 0.0 && s[2] == 1.0 && s[3] == 1.0, "over the screen shaded: " + s);
    }

    // When Auto Pause pauses the climb, a buzz and AUTO PAUSED in the pause symbol's blue, for 3 s over
    // the pages; when it resumes it by itself, a buzz and RESUMED in the rests' blue (owner, Q89).
    (:test)
    function announcedByABuzzAndAToast(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:head);
            tickUntil(f, 1290.0, true);
            FlowTest.text(f.toast, "AUTO PAUSED", "AUTO PAUSED shows");
            Test.assertEqualMessage(buzzes(f), 1, "a buzz");
            Test.assertMessage(FlowTest.same(cues(f), [Sounds.AUTO_PAUSED] as Array<Number>), "its cue (#122): " + cues(f));
            Test.assertMessage(f.menu == null && f.onScreen(), "no menu; the toast has the screen");
            toastDrawn(f, "AUTO PAUSED", Symbols.PAUSE, true);
            ticksOf(f, 2, 1290.0, 1000);
            Test.assertMessage(f.toast != null, "for 3 s");
            ticksOf(f, 1, 1290.0, 1000);
            Test.assertMessage(f.toast == null && !f.onScreen() && f.feed.autoPaused(), "then the pages, still auto-paused");
            Test.assertEqualMessage(buzzes(f), 1, "one buzz");
            tickUntil(f, 1300.0, false);
            FlowTest.text(f.toast, "RESUMED", "RESUMED shows");
            Test.assertEqualMessage(buzzes(f), 2, "a buzz");
            Test.assertMessage(FlowTest.same(cues(f), [Sounds.AUTO_PAUSED, Sounds.AUTO_RESUMED] as Array<Number>), "its cue: " + cues(f));
            toastDrawn(f, "RESUMED", Widgets.REST, true);
            ticks(f, 1, 1300.0);
            Test.assertMessage(f.toast == null && f.phase() == Tracker.ASCENT, "then the pages, the climb going");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // One after another, the last one shows, for its whole time: RESUMED, then AUTO PAUSED at once.
    (:test)
    function theLastOneShows(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:head);
            tickUntil(f, 1290.0, true);
            ticks(f, 1, 1300.0);
            FlowTest.text(f.toast, "RESUMED", "RESUMED shows");
            // Each tick's toast time short, so RESUMED is still up at the next stop seen.
            for (var i = 0; i < 30 && !f.feed.autoPaused(); i++) { ticksOf(f, 1, 1300.0, 10); }
            Test.assertMessage(f.feed.autoPaused(), "a new stop: auto-paused");
            FlowTest.text(f.toast, "AUTO PAUSED", "AUTO PAUSED in its place");
            Test.assertMessage(f.toastColour == Symbols.PAUSE && f.toastMs == f.TOAST_MS, "its colour, its whole time");
            Test.assertEqualMessage(buzzes(f), 3, "a buzz each");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // The climber's own pause and resume: neither a toast nor a buzz, nor Start over an auto pause, nor
    // Back making it the climber's.
    (:test)
    function noneForTheClimbers(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:head);
            ticks(f, 1, 1290.0);
            f.press(:start);
            Test.assertMessage(f.feed.paused() && f.toast == null, "paused: no toast");
            ticks(f, 1, 1290.0);
            FlowTest.choose(f, :continue);
            ticks(f, 1, 1290.0);
            Test.assertMessage(f.phase() == Tracker.ASCENT && f.toast == null, "continued: no toast");
            Test.assertEqualMessage(buzzes(f), 0, "no buzz");
            tickUntil(f, 1290.0, true);
            ticks(f, 1, 1290.0);
            var n = buzzes(f);
            f.press(:start);
            ticks(f, 1, 1290.0);
            Test.assertMessage(f.phase() == Tracker.ASCENT && f.toast == null, "Start over the auto pause: no toast");
            Test.assertEqualMessage(buzzes(f), n, "no buzz at Start");
            Test.assertEqualMessage(last(f), Sounds.CONTINUED, "continued by a press (#122)");
            tickUntil(f, 1300.0, true);
            ticks(f, 1, 1300.0);
            n = buzzes(f);
            f.press(:back);
            ticks(f, 1, 1300.0);
            Test.assertMessage(f.feed.paused() && !f.feed.autoPaused() && f.toast == null, "Back: the climber's pause, no toast");
            Test.assertEqualMessage(buzzes(f), n, "no buzz for either");
            Test.assertEqualMessage(last(f), Sounds.AUTO_PAUSED, "Back over the auto pause: paused already, no cue of its own");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // The toast takes no key meant for what is under it (the review of PR #220). Over the pages, Up and
    // Down close it and change the page (not taken), Start closes it and resumes the auto pause, Back
    // only closes it, leaving the climb as it is. Over CALIBRATED or a menu, which the climber cannot
    // see under it, every key only closes it: the head's offer survives Down, Back and Start.
    (:test)
    function theToastTakesNoKey(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:head);
            tickUntil(f, 1290.0, true);
            Test.assertMessage(!f.press(:down) && f.toast == null, "Down: closed, the page changes");
            tickUntil(f, 1300.0, false);
            Test.assertMessage(!f.press(:up) && f.toast == null && f.phase() == Tracker.ASCENT, "Up on RESUMED: closed, the page changes");
            tickUntil(f, 1300.0, true);
            Test.assertMessage(f.press(:back) && f.toast == null, "Back on AUTO PAUSED: closed");
            Test.assertMessage(f.feed.autoPaused() && f.menu == null, "still auto-paused, no menu");
            tickUntil(f, 1310.0, false);
            Test.assertMessage(f.press(:back) && f.toast == null, "Back on RESUMED: closed");
            Test.assertMessage(f.phase() == Tracker.ASCENT && f.menu == null, "the climb going on, no menu");
            tickUntil(f, 1310.0, true);
            f.press(:start);
            Test.assertMessage(f.toast == null && f.phase() == Tracker.ASCENT && f.menu == null, "Start: closed and resumed");
            tickUntil(f, 1320.0, true);
            f.calibrated = 1320.0;
            Test.assertMessage(f.press(:back) && f.toast == null && f.calibrated != null, "Back over CALIBRATED: the toast only");
            f.press(:back);
            Test.assertMessage(f.calibrated == null, "then CALIBRATED");

            f = flow();
            f.feed.start(:approachPoint);
            Test.assertMessage(f.offerHead(), "the head's offer");
            tickUntil(f, 1270.0, true);
            var m = f.menu as FlowMenu, sel = m.sel;
            Test.assertMessage(m.id == :head && f.toast != null, "AUTO PAUSED over the offer");
            f.press(:down);
            Test.assertMessage(f.toast == null && f.menu == m && m.sel == sel, "Down: closed, the offer as it was");
            tickUntil(f, 1275.0, false);
            Test.assertMessage(f.menu == m && f.toast != null, "RESUMED over the offer");
            f.press(:back);
            Test.assertMessage(f.toast == null && f.menu == m, "Back: closed, the offer stays");
            tickUntil(f, 1275.0, true);
            f.press(:start);
            Test.assertMessage(f.toast == null && f.menu == m && f.feed.autoPaused(), "Start: closed, the offer and the auto pause stay");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // A toast that no longer holds goes (the review of PR #220): RESUMED, then a landmark's prompt a
    // tick later, which pauses the climb with the pause menu; RESUMED or AUTO PAUSED when the climb
    // was paused or resumed since, at the next tick.
    (:test)
    function aToastThatNoLongerHoldsGoes(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = flow();
            f.feed.start(:head);
            tickUntil(f, 1290.0, true);
            tickUntil(f, 1300.0, false);
            FlowTest.text(f.toast, "RESUMED", "RESUMED shows");
            ticksOf(f, 1, 1300.0, 10);
            Test.assertMessage(f.toast != null && f.nearLandmark(FlowTest.BENCH), "the Bench's prompt, RESUMED still up");
            Test.assertMessage(f.toast == null && f.feed.paused(), "RESUMED gone, the climb paused");
            var m = f.menu as FlowMenu;
            Test.assertMessage(m.id == :paused && m.items[m.sel].id == :calibrate, "the pause menu, Calibrate selected");

            f = flow();
            f.feed.start(:head);
            tickUntil(f, 1290.0, true);
            tickUntil(f, 1300.0, false);
            f.feed.pause();
            f.tick(10);
            Test.assertMessage(f.toast == null, "RESUMED, the climb paused since: gone");
            f.feed.resume();
            tickUntil(f, 1310.0, true);
            f.feed.resume();
            f.tick(10);
            Test.assertMessage(f.toast == null, "AUTO PAUSED, the climb going since: gone");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // ---------------------------------------------------------------- through the view

    function view() as View {
        var r = RouteTest.demo();
        return new View([Routes.entry(r)] as Array<RouteEntry>, 0, new FlowFeed(r));
    }

    // The view's ticks (a second each, the flow's), the readings 10 s apart, the watch at alt, until
    // Auto Pause has paused the climb (paused) or resumed it, at most 30.
    function viewUntil(v as View, alt as Float, paused as Boolean) as Void {
        var f = v.feed as FlowFeed;
        for (var i = 0; i < 30 && f.autoPaused() != paused; i++) {
            f.set.t += 10;
            f.set.alt = alt;
            v.tick();
        }
        Test.assertEqualMessage(f.autoPaused(), paused, paused ? "auto-paused" : "resumed");
    }

    // Over the pages the view draws the page, the pause symbol, then the toast over them all shaded
    // (#218). Down, as the delegate takes the button, closes it and changes the page once;
    // holding Up on page 20 closes it and opens the settings (#320); a tap on page 15 closes it, for the
    // page to take it.
    (:test)
    function theToastThroughTheView(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var v = view(), del = new Delegate(v), f = v.feed as FlowFeed, fl = v.flow as FlowMenus;
            f.start(:head);
            viewUntil(v, 1290.0, true);
            FlowTest.text(fl.toast, "AUTO PAUSED", "AUTO PAUSED shows");
            var b = NextTest.recorder();
            b.reset();
            FlowDraw.band(b);
            var d = NextTest.recorder();
            d.reset();
            v.draw(d, f, fl);
            var last = d.shades.size() - 1, n = d.strs.size();
            Test.assertMessage(last >= 0 && d.shades[last][0] == 0.0 && d.shades[last][3] == 1.0, "the whole screen shaded");
            Test.assertMessage(d.shadeTexts[last] > 0 && d.shadeTexts[last] == n - 1, "over the page's texts, the toast's alone after it");
            Test.assertMessage(d.strs[n - 1].equals("AUTO PAUSED") && d.cols[n - 1] == Symbols.PAUSE, "AUTO PAUSED last, in its blue");
            Test.assertEqualMessage(d.shadeShapes[last], d.shapes.size(), "no shape over the shade");
            for (var k = 0; k < b.shapes.size(); k++) {
                var at = -1;
                for (var i = 0; i < d.shapes.size() && at < 0; i++) {
                    var s = d.shapes[i], o = b.shapes[k];
                    if (d.shapeCols[i] == b.shapeCols[k] && near(s[0], o[0], 0.0001) && near(s[1], o[1], 0.0001)
                        && near(s[2], o[2], 0.0001) && near(s[3], o[3], 0.0001)) { at = i; }
                }
                Test.assertMessage(at >= 0 && at < d.shadeShapes[last], "the pause symbol's part " + k + " under the shade");
            }

            v.page = 0;
            // The button as Delegate.onKey takes it (a test cannot make a KeyEvent), then, not taken,
            // as the system passes it on to onNextPage.
            if (!(v.flowOnScreen() && v.press(:down))) { del.onNextPage(); }
            // The next page on (PageSet, #125): page 5 in the default set.
            Test.assertMessage(fl.toast == null && v.page == PageSet.places[1], "Down: closed, the next page, once: " + v.page);

            // Pages 20 and 15 are Premium's (#295).
            if (Edition.isPremium()) {
                viewUntil(v, 1300.0, false);
                FlowTest.text(fl.toast, "RESUMED", "RESUMED shows");
                v.page = Pages.GRADES_PAGE;
                // Holding Up (#320; a test cannot push the settings' view, so the flow's part).
                Test.assertMessage(fl.settingsOpen() && fl.toast == null, "holding Up on page 20: closed, the settings over it");
                fl.uncover();

                viewUntil(v, 1300.0, true);
                v.page = Pages.SECTION_PAGE;
                Test.assertMessage(fl.toast != null && !del.onSelect() && fl.toast == null, "a tap on page 15: closed, the page's");
                Test.assertMessage(!v.flowOnScreen(), "the page has the screen");
            }
            f.stop();
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // The toast over a page or the approach's screen is that screen's time in the activity (#53; the
    // review of PR #220), as the screen without it. Premium's: Lite records nothing (#295).
    (:test, :premium, :noreplay, :nodemo)
    function theToastsTimeIsTheScreens(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var v = view(), f = v.feed as FlowFeed, fl = v.flow as FlowMenus;
            f.start(:head);
            viewUntil(v, 1290.0, true);
            var r = f.recorder as Recorder, slot = Pages.pageAt(v.page) + 1, ms = r.screenMs[slot];
            f.set.t += 10;
            v.tick();
            Test.assertMessage(fl.toast != null, "AUTO PAUSED still up");
            Test.assertEqualMessage(r.screenMs[slot], ms + v.tickMs(), "the page's time");
            f.stop();

            v = view();
            f = v.feed as FlowFeed;
            fl = v.flow as FlowMenus;
            f.start(:approachPoint);
            viewUntil(v, 1270.0, true);
            r = f.recorder as Recorder;
            ms = r.screenMs[Recorder.SLOT_APPROACH];
            f.set.t += 10;
            v.tick();
            Test.assertMessage(fl.toast != null, "AUTO PAUSED still up");
            Test.assertEqualMessage(r.screenMs[Recorder.SLOT_APPROACH], ms + v.tickMs(), "the approach's time");
            f.stop();
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // The pause symbols drawn (Symbols.PAUSE) in the band at the top, each [x0, y0, x1, y1].
    function bars(d as NextTest.RecDraw) as Array<Array<Float> > {
        var out = [] as Array<Array<Float> >;
        for (var i = 0; i < d.shapes.size(); i++) {
            if (d.shapeCols[i] == Symbols.PAUSE && d.shapes[i][3] < 0.16) { out.add(d.shapes[i]); }
        }
        return out;
    }

    // After the toast an auto pause is drawn as the climber's (owner, Q89): the pause symbol at PAUSE_Y
    // at its size, on its black disk, and nothing round it (no outline). On the approach's screen,
    // which the flow draws, beside the same screen paused by the climber.
    (:test)
    function theRegularPauseSymbol(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var d = NextTest.recorder();
            d.reset();
            FlowDraw.band(d);
            var band = bars(d);
            Test.assertEqualMessage(band.size(), 2, "two bars");
            var b = NextTest.union(band[0], band[1]);
            Test.assertMessage(near((b[1] + b[3]) / 2, FlowDraw.PAUSE_Y, 0.0005) && near((b[0] + b[2]) / 2, 0.5, 0.0005), "at PAUSE_Y: " + b);

            var f = flow();
            f.feed.start(:approachPoint);
            tickUntil(f, 1270.0, true);
            toastDrawn(f, "AUTO PAUSED", Symbols.PAUSE, false);
            ticks(f, 1, 1270.0);
            Test.assertMessage(f.toast == null && f.feed.autoPaused() && f.approachShown, "the approach's screen, auto-paused");
            d.reset();
            Test.assertMessage(FlowDraw.draw(d, f), "drawn");
            var auto = d.shapes, autoCols = d.shapeCols, autoBars = bars(d);
            Test.assertEqualMessage(autoBars.size(), 2, "two bars");
            for (var i = 0; i < 2; i++) {
                for (var k = 0; k < 4; k++) { Test.assertMessage(near(autoBars[i][k], band[i][k], 0.0001), "the pause symbol's place and size: " + autoBars); }
            }
            var disk = false;
            for (var i = 0; i < auto.size(); i++) {
                var s = auto[i];
                if (autoCols[i] == Graphics.COLOR_BLACK && near((s[1] + s[3]) / 2, FlowDraw.PAUSE_Y, 0.0005)) { disk = true; }
            }
            Test.assertMessage(disk, "on its black disk");

            f.press(:back);
            f.press(:back);
            Test.assertMessage(f.feed.paused() && !f.feed.autoPaused() && f.menu == null && f.approachShown, "the climber's pause, the same screen");
            d.reset();
            FlowDraw.draw(d, f);
            Test.assertEqualMessage(auto.size(), d.shapes.size(), "as many shapes: none more round the symbol");
            for (var i = 0; i < auto.size(); i++) {
                Test.assertEqualMessage(autoCols[i], d.shapeCols[i], "shape " + i + "'s colour");
                for (var k = 0; k < 4; k++) { Test.assertMessage(near(auto[i][k], d.shapes[i][k], 0.0001), "shape " + i + ": " + auto[i] + ", " + d.shapes[i]); }
            }
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // Ferrata Demo has no sensors: no Auto Pause, nor its row in the settings menu (#320); Sounds is
    // there (#122).
    (:test)
    function notInTheDemo(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = new UnitsFlow(new TestFeed(RouteTest.demo(), true, false), false);
            f.feed.start(:head);
            Test.assertMessage(!f.feed.autoPauseOn(), "off in the demo");
            f.press(:start);
            Test.assertMessage(FlowTest.rows(f.menu, [:continue, :calibrate, :end, :askChoice, :discard]), "the pause menu as Ferrata's: " + FlowTest.ids(f.menu));
            var rows = new TestSettings(true).rows();
            for (var i = 0; i < rows.size(); i++) { Test.assertMessage(rows[i].id != :autoPause, "no Auto Pause row in the settings"); }
            Test.assertEqualMessage(rows[1].label, "Sounds", "Sounds there");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }
}
