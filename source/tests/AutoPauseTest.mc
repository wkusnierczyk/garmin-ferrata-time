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
    (:test)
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
    (:test)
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
    (:test)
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
            Test.assertMessage(f.feed.autoPaused() && f.menu == null && !f.onScreen(), "auto-paused, no menu: the pages");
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

    // With the activity, in Ferrata only, where the climb records (as RecorderTest's): it follows (its
    // timer stopped and started, no pause menu counted), no menu opens and the pages keep the screen
    // under the auto pause's mark; Start resumes; Back makes the pause the climber's, with the pause menu. The
    // setting, from the pause menu: AUTO PAUSE, On or Off.
    (:test, :noreplay, :nodemo)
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
            Test.assertMessage(f.menu == null && !f.onScreen(), "no menu: the pages");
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
            FlowTest.choose(f, :autoChoice);
            var m = f.menu as FlowMenu;
            Test.assertMessage(m.id == :autoPause && m.sel == 0, "AUTO PAUSE, On selected");
            Test.assertMessage(FlowDraw.draw(PagesTest.draw(), f), "drawn");
            FlowTest.choose(f, :autoOff);
            Test.assertMessage(!Flow.autoPause, "off");
            Test.assertEqualMessage((f.menu as FlowMenu).id, :paused, "back to the pause menu");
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
            FlowTest.choose(f, :continue);
            Test.assertMessage(f.menu == null && f.feed.autoPaused(), "the offer closed, still auto-paused");
            ticks(f, 1, 1275.0);
            Test.assertEqualMessage(f.phase(), Tracker.APPROACH, "moving on resumes");
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }

    // The bars of the pause symbol drawn (Symbols.PAUSE), as one box [x0, y0, x1, y1], and the size of
    // the first bar [w, h].
    function bars(d as NextTest.RecDraw) as Array<Float> {
        var b = null as Array<Float>?, size = [0.0, 0.0] as Array<Float>;
        for (var i = 0; i < d.shapes.size(); i++) {
            if (d.shapeCols[i] != Symbols.PAUSE) { continue; }
            var s = d.shapes[i];
            if (b == null) { size = [s[2] - s[0], s[3] - s[1]] as Array<Float>; }
            b = b == null ? s : NextTest.union(b, s);
        }
        var x = b != null ? b : [0.0, 0.0, 0.0, 0.0] as Array<Float>;
        return [x[0], x[1], x[2], x[3], size[0], size[1]] as Array<Float>;
    }

    // The auto pause's mark as drawn (owner, 2026-12-02): the pause symbol at its size and colour, in
    // one rounded square outline in the rests' blue, only while auto-paused; the outline centred on
    // the symbol, AUTO_GAP clear of its bars all round, its outer edge, rounded corners included,
    // inside the 6 % margin (FIT_R), on a black square under it all.
    (:test)
    function theMarkAsDrawn(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        d.reset();
        FlowDraw.band(d, false);
        var manual = bars(d);
        Test.assertEqualMessage(d.frames.size(), 0, "no outline on a manual pause");
        d.reset();
        FlowDraw.band(d, true);
        var auto = bars(d);
        Test.assertEqualMessage(d.frames.size(), 1, "one outline");
        Test.assertEqualMessage(d.frameCols[0], Widgets.REST, "in the rests' blue");
        Test.assertMessage(near(auto[4], manual[4], 0.0001) && near(auto[5], manual[5], 0.0001), "the pause symbol's size");
        var f = d.frames[0], pen = d.framePens[0];
        Test.assertMessage(near(pen, FlowDraw.AUTO_PEN, 0.0001), "the pen: " + pen);
        var cx = (f[0] + f[2]) / 2, cy = (f[1] + f[3]) / 2;
        Test.assertMessage(near(cx, (auto[0] + auto[2]) / 2, 0.0005) && near(cy, (auto[1] + auto[3]) / 2, 0.0005),
            "centred on the symbol: " + f + " around " + auto);
        Test.assertMessage(near(f[2] - f[0], f[3] - f[1], 0.0001), "a square");
        var inner = [f[0] + pen / 2, f[1] + pen / 2, f[2] - pen / 2, f[3] - pen / 2] as Array<Float>;
        Test.assertMessage(auto[1] - inner[1] >= FlowDraw.AUTO_GAP - 0.0005 && inner[3] - auto[3] >= FlowDraw.AUTO_GAP - 0.0005
            && auto[0] - inner[0] >= FlowDraw.AUTO_GAP - 0.0005 && inner[2] - auto[2] >= FlowDraw.AUTO_GAP - 0.0005, "clear of the bars");
        var o = [f[0] - pen / 2, f[1] - pen / 2, f[2] + pen / 2, f[3] + pen / 2] as Array<Float>;
        var rc = FlowDraw.AUTO_CORNER, dx = 0.5 - (o[0] + rc), dy = 0.5 - (o[1] + rc);
        Test.assertMessage(Numbers.corner(0.5, o[1], Numbers.FIT_R), "the top inside the margin: " + o[1]);
        Test.assertMessage(Math.sqrt(dx * dx + dy * dy) + rc <= Numbers.FIT_R + 0.0001, "the corners inside the margin");
        var black = false;
        for (var i = 0; i < d.shapes.size(); i++) {
            var s = d.shapes[i];
            if (d.shapeCols[i] == Graphics.COLOR_BLACK && s[0] <= o[0] + 0.0001 && s[1] <= o[1] + 0.0001
                && s[2] >= o[2] - 0.0001 && s[3] >= o[3] - 0.0001) { black = true; }
        }
        Test.assertMessage(black, "on a black square");
        return true;
    }

    // Ferrata Demo has no sensors: no Auto Pause, nor its row in the pause menu.
    (:test)
    function notInTheDemo(logger as Logger) as Boolean {
        var was = Flow.autoPause;
        Flow.autoPause = true;
        try {
            var f = new UnitsFlow(new TestFeed(RouteTest.demo(), true, false), false);
            f.feed.start(:head);
            Test.assertMessage(!f.feed.autoPauseOn(), "off in the demo");
            f.press(:start);
            Test.assertMessage(FlowTest.rows(f.menu, [:continue, :calibrate, :end, :discard]), "no Auto Pause row: " + FlowTest.ids(f.menu));
        } finally {
            Flow.autoPause = was;
        }
        return true;
    }
}
