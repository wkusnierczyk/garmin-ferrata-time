using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;
import Toybox.Test;

// Pages 35 and 36 (#75, design/page-35.md): the activity's moving, total and resting time from Start,
// pauses left out, and its stops; the tracker's standing still (Tracker.sampleStill): the altitude
// within 2 m and the GPS fix within 30 m (or none) over 2 minutes of the activity.
module ActivityTest {

    // ---------------------------------------------------------------- the cycle

    // Pages 35 and 36 follow page 34 (pages 32 to 34, #74), page 37 after them, the cycle's last; their screen-time
    // slots by number, 35 and 36, below pages 16L to 19L's; their cache keys apart from the others'.
    (:test)
    function pagesFollowPageThirtyFour(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.ACTIVITY_PAGE, Pages.SPEED_PAGE + 3, "page 35 after page 34");
        Test.assertEqualMessage(Pages.pageAt(Pages.ACTIVITY_PAGE - 1), 33, "after page 34");
        Test.assertEqualMessage(Pages.pageAt(Pages.ACTIVITY_PAGE), 34, "page 35 at its place");
        Test.assertEqualMessage(Pages.pageAt(Pages.ACTIVITY_PAGE + 1), 35, "page 36 after it");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.ACTIVITY_PAGE + 2, "page 37 after page 36");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.COUNT - 1, "page 37 the cycle's last");
        Test.assertEqualMessage(Pages.COUNT, 38, "38 pages in the cycle");
        Test.assertMessage(Pages.pageAt(Pages.ACTIVITY_PAGE + 1) + 1 < Pages.LEFT + 1, "slots 35 and 36 below 16L's");
        Test.assertMessage(Pages.PLAIN + 1 < NullRecorder.SLOTS, "every slot within the activity's");
        var keys = [0, 1, 2, 3, Numbers.GRADES_KEY, Numbers.AHEAD_KEY, Numbers.NEXT_KEY, Numbers.MARGIN_KEY,
            Numbers.MARGIN_KEY + 1, Numbers.DAYLIGHT_KEY, Numbers.DAYLIGHT_KEY + 1, Numbers.BATTERY_KEY,
            Numbers.BATTERY_KEY + 1, Numbers.SPEED_KEY, Numbers.SPEED_KEY + 1] as Array<Number>;
        for (var k = 0; k < 2; k++) {
            Test.assertMessage(keys.indexOf(Numbers.ACTIVITY_KEY + k) < 0, "key " + (Numbers.ACTIVITY_KEY + k) + " apart");
        }
        return true;
    }

    // ---------------------------------------------------------------- standing still

    // The Bench on the demo route, where the readings stand: a position to wander around.
    const LAT = 46.39;
    const LON = 7.61;

    // A tracker on the demo's ferrata from the head at second 0, the watch reading 1290 m.
    function started() as Tracker {
        var t = new Tracker(RouteTest.demo());
        t.start(:head, new Reading(1290.0, LAT, LON, 0));
        return t;
    }

    // Readings every 10 s from second t0 up to t1 (both in), the altitude alt + rate per second since
    // t0 (plus wobble, alternately up and down), the position east of LON by east metres a second since
    // t0 (none when east is negative).
    function feed(t as Tracker, t0 as Number, t1 as Number, alt as Float, rate as Float, wobble as Float, east as Float) as Void {
        for (var s = t0; s <= t1; s += 10) {
            var a = alt + rate * (s - t0) + ((s / 10) % 2 == 0 ? wobble : -wobble);
            var lon = east < 0 ? null : LON + east * (s - t0) / (111320.0 * Math.cos(Math.toRadians(LAT)));
            t.update(new Reading(a.toFloat(), east < 0 ? null : LAT, lon == null ? null : lon.toFloat(), s));
        }
    }

    function between(v as Number, lo as Number, hi as Number) as Boolean { return v >= lo && v <= hi; }

    // Five minutes climbing (3 m every 10 s), five standing, five climbing: one stop of five minutes,
    // to a sample (the window takes under 2 m as still, so a climb's first metre may count).
    (:test)
    function fiveMinutesStillIsAStop(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 300, 1290.3, 0.3, 0.0, 0.0);
        feed(t, 310, 600, 1378.0, 0.0, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 1, "a stop once two minutes stood");
        Test.assertMessage(between(t.resting(), 290, 310), "the stop going on, from its start: " + t.resting());
        feed(t, 610, 900, 1378.3, 0.3, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 1, "one stop");
        Test.assertMessage(between(t.resting(), 290, 320), "five minutes resting: " + t.resting());
        Test.assertMessage(t.resting() <= t.activeS, "within the activity");
        return true;
    }

    // Under two minutes still is no stop; a climb, even a slow one (6 m in two minutes), none either;
    // the barometer's wobble under 2 m does not end a stop.
    (:test)
    function whatIsNoStop(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 100, 1290.0, 0.0, 0.0, 0.0);
        feed(t, 110, 600, 1291.0, 1.0, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 0, "90 s still, then a climb: no stop");
        Test.assertEqualMessage(t.resting(), 0, "no resting");
        t = started();
        feed(t, 10, 1200, 1290.05, 0.05, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 0, "a slow climb: no stop");
        t = started();
        feed(t, 10, 600, 1290.0, 0.0, 0.9, 0.0);
        Test.assertEqualMessage(t.stops, 1, "a wobble of 1.8 m: a stop");
        t = started();
        feed(t, 10, 600, 1290.0, 0.0, 1.0, 0.0);
        Test.assertEqualMessage(t.stops, 0, "a wobble of 2 m: none");
        return true;
    }

    // On a flat traverse the GPS tells: walking half a metre a second (60 m in two minutes) is no stop,
    // a fix wandering within metres is; with no fix the altitude alone decides (owner: "or no fix").
    (:test)
    function aTraverseNeedsTheFix(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 900, 1290.0, 0.0, 0.0, 0.5);
        Test.assertEqualMessage(t.stops, 0, "walking with a fix: no stop");
        t = started();
        feed(t, 10, 900, 1290.0, 0.0, 0.0, 0.1);
        Test.assertEqualMessage(t.stops, 1, "12 m in two minutes, a fix wandering: a stop");
        t = started();
        feed(t, 10, 900, 1290.0, 0.0, 0.0, -1.0);
        Test.assertEqualMessage(t.stops, 1, "no fix: a stop");
        Test.assertMessage(between(t.resting(), 880, 900), "the whole stretch: " + t.resting());
        return true;
    }

    // A stop that starts again within a minute of the last one's end is the same stop, the moment
    // between resting; a longer move makes two.
    (:test)
    function aShuffleIsTheSameStop(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 240, 1290.0, 0.0, 0.0, 0.0);
        feed(t, 250, 260, 1292.0, 0.1, 0.0, 0.0);
        feed(t, 270, 600, 1295.0, 0.0, 0.0, 0.0);
        feed(t, 610, 700, 1296.0, 0.5, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 1, "a 30 s shuffle: one stop");
        Test.assertMessage(between(t.resting(), 590, 610), "the shuffle counted: " + t.resting());
        t = started();
        feed(t, 10, 240, 1290.0, 0.0, 0.0, 0.0);
        feed(t, 250, 340, 1292.0, 0.1, 0.0, 0.0);
        feed(t, 350, 700, 1305.0, 0.0, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 2, "a move of 110 s: two");
        Test.assertMessage(between(t.resting(), 570, 600), "the move not counted: " + t.resting());
        return true;
    }

    // A Garmin pause is out of every count (owner, 2026-11-30): its half hour adds to neither the total
    // (the activity's time) nor resting, standing still before and after it one stop.
    (:test)
    function aPauseIsOut(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 180, 1290.0, 0.0, 0.0, 0.0);
        t.pause(new Reading(1290.0, LAT, LON, 190));
        feed(t, 200, 1990, 1290.0, 0.0, 0.0, 0.0);
        t.resume(new Reading(1290.0, LAT, LON, 2000));
        Test.assertEqualMessage(t.activeS, 190, "the pause out of the activity's time");
        feed(t, 2010, 2120, 1290.0, 0.0, 0.0, 0.0);
        feed(t, 2130, 2400, 1291.0, 0.5, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 1, "one stop across the pause");
        Test.assertMessage(between(t.resting(), 290, 320), "resting without the pause: " + t.resting());
        Test.assertMessage(t.resting() <= t.activeS, "within the activity");
        return true;
    }

    // Stops count from Start, the approach's too (owner, 2026-11-30), and go on across the head.
    (:test)
    function theApproachCounts(logger as Logger) as Boolean {
        var t = new Tracker(RouteTest.demo());
        t.start(:approachPoint, new Reading(1230.0, null, null, 0));
        feed(t, 10, 300, 1230.0, 0.0, 0.0, -1.0);
        Test.assertEqualMessage(t.phase, Tracker.APPROACH, "on the approach");
        Test.assertEqualMessage(t.stops, 1, "a stop on the approach");
        feed(t, 310, 400, 1231.0, 0.5, 0.0, -1.0);
        t.startAscent(new Reading(1290.0, null, null, 410));
        Test.assertEqualMessage(t.stops, 1, "kept at the head");
        Test.assertMessage(between(t.resting(), 290, 310), "and its time: " + t.resting());
        return true;
    }

    // Light per reading: a sample every 10 s, at most a window's worth and the one before it kept.
    (:test)
    function theSamplesStayFew(logger as Logger) as Boolean {
        var t = started();
        for (var s = 1; s <= 1800; s++) { t.update(new Reading(1290.0 + s / 20.0, LAT, LON, s)); }
        var n = t.stillT.size();
        Test.assertMessage(n <= Tracker.STILL_WINDOW / Tracker.STILL_STEP + 2, "samples kept: " + n);
        Test.assertEqualMessage(t.stillA.size(), n, "an altitude each");
        Test.assertEqualMessage(t.stillP.size(), n, "a fix each");
        return true;
    }

    // Kept through a resume (#54): the resting time (the stop going on closed) and the stops; a climb
    // kept before pages 35 and 36 resumes with neither, and one with counts out of range keeps the climb
    // with them at 0; a count of another type drops the climb, as any corrupt one.
    (:test)
    function keptThroughAResume(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 400, 1290.0, 0.0, 0.0, 0.0);
        var rest = t.resting(), k = t.toDict();
        Test.assertEqualMessage(k["rest"] as Number, rest, "the resting time kept");
        Test.assertEqualMessage(k["stops"] as Number, 1, "the stops kept");
        var u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertEqualMessage(u.resting(), rest, "restored");
        Test.assertEqualMessage(u.stops, 1, "restored");
        Test.assertMessage(u.stillFrom == t.activeS && u.stillT.size() == 0, "the stop going on open from there, no samples");
        k.remove("rest");
        k.remove("stops");
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker?;
        Test.assertMessage(u != null && u.resting() == 0 && u.stops == 0, "an older climb: zeros");
        k["rest"] = t.activeS + 1;
        k["stops"] = 1;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker?;
        Test.assertMessage(u != null && u.resting() == 0 && u.stops == 0, "resting past the activity: zeros");
        k["rest"] = 100;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker?;
        Test.assertMessage(u != null && u.resting() == 0 && u.stops == 0, "a stop under two minutes: zeros");
        k["rest"] = -1;
        k["stops"] = 0;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker?;
        Test.assertMessage(u != null && u.resting() == 0, "negative: zeros");
        k["rest"] = 300.0;
        Test.assertMessage(Tracker.fromDict(t.route, new Kept(k)) == null, "a Float: dropped");
        return true;
    }

    // Patchy GPS (the review of PR #207): a flat walk at half a metre a second with every other fix
    // missing is no stop; the first and last samples with a fix are compared, the altitude alone only
    // with fewer than two fixes in the window.
    (:test)
    function aWalkWithGapsInTheFix(logger as Logger) as Boolean {
        var t = started();
        for (var s = 10; s <= 900; s += 10) {
            var lon = LON + 0.5 * (s - 10) / (111320.0 * Math.cos(Math.toRadians(LAT)));
            var gap = (s / 10) % 2 == 0;
            t.update(new Reading(1290.0, gap ? null : LAT, gap ? null : lon.toFloat(), s));
        }
        Test.assertEqualMessage(t.stops, 0, "every other fix missing: no stop");
        t = started();
        for (var s = 10; s <= 900; s += 10) {
            var one = s == 500;
            t.update(new Reading(1290.0, one ? LAT : null, one ? LON : null, s));
        }
        Test.assertEqualMessage(t.stops, 1, "one fix in a window: the altitude alone, a stop");
        return true;
    }

    // A stop going on when the climb is kept (a crash, #54) and standing on after the resume is the
    // same stop (the review of PR #207): its time goes on from what was kept, one stop.
    (:test)
    function aStopGoesOnThroughAResume(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 400, 1290.0, 0.0, 0.0, 0.0);
        var k = t.toDict();
        Test.assertMessage(k["still"] as Boolean, "kept going on");
        var u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        u.resume(new Reading(1290.0, LAT, LON, 1000));
        feed(u, 1010, 1300, 1290.0, 0.0, 0.0, 0.0);
        Test.assertEqualMessage(u.stops, 1, "the same stop");
        Test.assertMessage(between(u.resting(), 670, 690), "its time from the start: " + u.resting());
        // Kept again before a sample says anything (Codex on PR #207), then again after a minute
        // standing: still going on, one stop.
        var v = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(v.toDict()["still"] as Boolean, "kept again at once: going on");
        v = Tracker.fromDict(t.route, new Kept(v.toDict())) as Tracker;
        v.resume(new Reading(1290.0, LAT, LON, 2000));
        feed(v, 2010, 2060, 1290.0, 0.0, 0.0, 0.0);
        var k2 = v.toDict();
        Test.assertMessage(k2["still"] as Boolean, "kept after a minute standing: going on");
        var x = Tracker.fromDict(t.route, new Kept(k2)) as Tracker;
        x.resume(new Reading(1290.0, LAT, LON, 3000));
        feed(x, 3010, 3300, 1290.0, 0.0, 0.0, 0.0);
        Test.assertEqualMessage(x.stops, 1, "two restores in a row: one stop");
        Test.assertMessage(between(x.resting(), 730, 750), "its time from the start: " + x.resting());
        feed(x, 3310, 3400, 1291.0, 1.0, 0.0, 0.0);
        Test.assertMessage(x.stillFrom == null && x.stops == 1, "moving ends it");
        k["still"] = false;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        u.resume(new Reading(1290.0, LAT, LON, 1000));
        feed(u, 1010, 1300, 1290.0, 0.0, 0.0, 0.0);
        Test.assertEqualMessage(u.stops, 2, "none going on: a new one");
        return true;
    }

    // A calibration in a stop (to an altitude entered, or at a known point) moves the offset, not the
    // watch's altitude the samples hold: the stop goes on, one stop.
    (:test)
    function aStopThroughACalibration(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 300, 1290.0, 0.0, 0.0, 0.0);
        t.calibrateTo(1350.0, new Reading(1290.0, LAT, LON, 305));
        feed(t, 310, 450, 1290.0, 0.0, 0.0, 0.0);
        t.syncAt(TrackerTest.BENCH, new Reading(1290.0, LAT, LON, 455));
        feed(t, 460, 600, 1290.0, 0.0, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 1, "one stop");
        Test.assertEqualMessage(t.resting(), 590, "standing all along: " + t.resting());
        return true;
    }

    // A new climb counts from 0.
    (:test)
    function aNewClimbStartsAtZero(logger as Logger) as Boolean {
        var t = started();
        feed(t, 10, 400, 1290.0, 0.0, 0.0, 0.0);
        Test.assertEqualMessage(t.stops, 1, "a stop");
        t.start(:head, new Reading(1290.0, LAT, LON, 500));
        Test.assertMessage(t.stops == 0 && t.resting() == 0 && t.stillT.size() == 0, "none at the next start");
        return true;
    }

    // The replay build only (make test REPLAY=1): the recording through the tracker at a reading every
    // 10 s of it (the samples' step): the counts within the activity, every stop at least the window.
    // On the owner's Daubenhorn recording (8 h 28) the rule was tuned to 24 stops and 2 h 20 resting
    // (design/page-35.md); in CI the recording is a stand-in of two entries, so nothing is asserted of
    // the figures there.
    (:test, :replay)
    function theReplaysStops(logger as Logger) as Boolean {
        var f = new Feed(RouteTest.demo());
        var input = new ReplayInput((f.input as ReplayInput).samples, 10);
        var t = new Tracker(RouteTest.demo());
        t.start(:head, input.read(0));
        var n = input.samples.size(), span = (input.samples[n - 1][0] as Number) - (input.samples[0][0] as Number);
        for (var ms = 1000; ms <= (span / 10 + 1) * 1000; ms += 1000) { t.update(input.read(ms)); }
        logger.debug(n + " entries, " + span + " s: " + t.stops + " stops, " + t.resting() + " s resting of " + t.activeS);
        Test.assertMessage(t.resting() <= t.activeS, "resting within the activity");
        Test.assertMessage(t.stops * Tracker.STILL_WINDOW <= t.resting(), "every stop at least the window");
        if (span > 8 * 3600) {
            Test.assertMessage(between(t.stops, 20, 28), "the Daubenhorn's stops: " + t.stops);
            Test.assertMessage(between(t.resting(), 100 * 60, 160 * 60), "the Daubenhorn's resting: " + t.resting());
        }
        return true;
    }

    // ---------------------------------------------------------------- the times

    // Moving is the total less resting, in whole minutes so they add up; resting never more than the
    // total.
    (:test, :nodemo)
    function theTimes(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        var st = new Climb.State(30.0);
        set(125.4, 20.6, 3);
        var v = Numbers.activityTimes(st);
        Test.assertEqualMessage(v[0], 105.0, "moving");
        Test.assertEqualMessage(v[1], 125.0, "total");
        Test.assertEqualMessage(v[2], 20.0, "resting");
        Test.assertEqualMessage(v[3], 3, "stops");
        set(10.0, 12.0, 1);
        v = Numbers.activityTimes(st);
        Test.assertMessage(v[0].toFloat() == 0.0 && v[2].toFloat() == 10.0, "resting capped at the total");
        set(0.0, 0.0, 0);
        return true;
    }

    function set(total as Float, rest as Float, n as Number) as Void {
        Numbers.totalMin = total;
        Numbers.restMin = rest;
        Numbers.stopCount = n;
    }

    // The tracker's figures reach the pages (the view's fromTracker): the activity's whole time, not
    // the part's.
    (:test)
    function thePagesReadTheTracker(logger as Logger) as Boolean {
        var t = new Tracker(RouteTest.demo());
        t.start(:approachPoint, new Reading(1230.0, null, null, 0));
        feed(t, 10, 300, 1230.0, 0.0, 0.0, -1.0);
        t.startAscent(new Reading(1290.0, null, null, 600));
        feed(t, 610, 900, 1290.1, 0.1, 0.0, -1.0);
        Numbers.fromTracker(t, 1.0);
        Test.assertMessage((Numbers.totalMin - 15.0).abs() < 0.01, "the activity's 15 minutes: " + Numbers.totalMin);
        Test.assertMessage((Numbers.restMin - t.resting() / 60.0).abs() < 0.01, "resting");
        Test.assertEqualMessage(Numbers.stopCount, 1, "stops");
        set(0.0, 0.0, 0);
        return true;
    }

    // Ferrata Demo's stops (demo data, the scratch demo's), on the demo's clock from the head at
    // Climb.PACE: the rest stretches (the demo route's Ledge, minutes 20 to 30, and Bench, 79 to 89)
    // the clock's minutes in them; the 40-minute stops of 9, 13 and 5 minutes the clock's since their
    // marks outside the stretches, up to their length (the second's mark, 80, is on the Bench, so it
    // grows from 89); none on the approach.
    (:test)
    function theDemosStops(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        Numbers.startPace = Climb.PACE;
        var T = Climb.totalM().toFloat();
        var ms = [0.0, 25.0, 40.0, 41.0, 60.0, 85.0, 95.0, 154.0] as Array<Float>;
        var n = [0, 1, 1, 2, 2, 4, 4, 5] as Array<Number>;
        for (var i = 0; i < ms.size(); i++) {
            var m = ms[i], st = new Climb.State(m), r = Numbers.demoRested(st);
            var want = clock(20.0, m < 30.0 ? m : 30.0, T) + clock(79.0, m < 89.0 ? m : 89.0, T);
            var s1 = clock(40.0, m, T) - (m > 79.0 ? clock(79.0, m < 89.0 ? m : 89.0, T) : 0.0);
            var s2 = clock(89.0, m, T), s3 = clock(120.0, m, T);
            want += (s1 < 9 ? s1 : 9) + (s2 < 13 ? s2 : 13) + (s3 < 5 ? s3 : 5);
            Test.assertMessage((r[0] - want).abs() < 0.01, "minute " + m + ": resting " + r[0] + ", want " + want);
            Test.assertEqualMessage(r[1], n[i], "minute " + m + ": stops");
        }
        Climb.use(RouteTest.demo(), :approach);
        var a = Numbers.demoRested(new Climb.State(5.0));
        Test.assertMessage(a[0] == 0.0 && a[1] == 0, "none on the approach");
        Climb.use(RouteTest.demo(), :ferrata);
        Numbers.startPace = 1.0;
        return true;
    }

    // The demo's clock from guidebook minute a to b (0 when b is not past a), at Climb.PACE.
    function clock(a as Float, b as Float, total as Float) as Float {
        if (b <= a) { return 0.0; }
        return Climb.demoElapsed(b, total, Climb.PACE) - Climb.demoElapsed(a, total, Climb.PACE);
    }

    // In the demo, moving (the clock less the demo's resting) never goes back, a guidebook minute at a
    // time over the ferrata, nor at a tenth of one around the 40-minute marks; and resting grows.
    (:test)
    function theDemosMovingNeverGoesBack(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        Numbers.startPace = Climb.PACE;
        var T = Climb.totalM().toFloat(), last = -1.0, lastRest = -1.0;
        for (var m = 0.0; m <= T; m += 0.1) {
            var rest = Numbers.demoRested(new Climb.State(m))[0], moving = clock(0.0, m, T) - rest;
            Test.assertMessage(moving >= last - 0.001, "minute " + m + ": moving " + moving + " after " + last);
            Test.assertMessage(rest >= lastRest - 0.001, "minute " + m + ": resting " + rest + " after " + lastRest);
            last = moving;
            lastRest = rest;
        }
        Numbers.startPace = 1.0;
        return true;
    }

    // Ferrata Demo shows its demo stops, the app the tracker's.
    (:test, :demo)
    function theDemoShowsItsStops(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        Numbers.startPace = Climb.PACE;
        var st = new Climb.State(85.0);
        set(200.0, 0.0, 0);
        var v = Numbers.activityTimes(st), r = Numbers.demoRested(st);
        Test.assertEqualMessage(v[0], Math.round(200.0 - r[0]).toFloat(), "moving: the total less the demo's resting");
        Test.assertEqualMessage(v[3], r[1], "the demo's stops");
        Test.assertEqualMessage(v[1], 200.0, "the total the stopwatch's, the stops within it");
        set(0.0, 0.0, 0);
        Numbers.startPace = 1.0;
        return true;
    }

    // Standing, moving holds to the minute while the total and resting grow (no flicker, the review of
    // PR #207): the tracker's figures at every second of a stop.
    (:test, :nodemo)
    function movingHoldsWhileStanding(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        var t = started();
        feed(t, 10, 300, 1290.3, 0.3, 0.0, 0.0);
        feed(t, 310, 450, 1378.0, 0.0, 0.0, 0.0);
        var st = new Climb.State(30.0), first = null as Numeric?;
        for (var s = 451; s <= 1200; s++) {
            t.update(new Reading(1378.0, LAT, LON, s));
            Numbers.fromTracker(t, 1.0);
            var v = Numbers.activityTimes(st);
            if (first == null) { first = v[0]; }
            Test.assertEqualMessage(v[0], first, "second " + s + ": moving held");
            Test.assertEqualMessage((v[0] as Float) + (v[2] as Float), v[1], "second " + s + ": they add up");
        }
        set(0.0, 0.0, 0);
        return true;
    }

    // ---------------------------------------------------------------- drawn

    // What page 35 (page 36, two) draws at the figures set, recorded: everything 6 % of the width clear
    // of the edge; the title "ACTIVITY" white and "time" grey; the times in their colours, moving
    // ending before the total (page 36: the middle) and resting starting after it; the names dim, each
    // centred under its time on page 35, aligned to it on page 36; the stops line. Returns the times'
    // places, [moving's right, the total's centre, resting's left, their baseline].
    function drawn(d as NextTest.RecDraw, two as Boolean, want as Array<String>, where as String) as Array<Float> {
        d.reset();
        Climb.use(RouteTest.demo(), :ferrata);
        Pages.draw(Pages.ACTIVITY_PAGE + (two ? 1 : 0), d, new Climb.State(30.0));
        var eps = 0.5 / d.w, dim = d.dimmed(Pages.DIM, 1.0, 0), white = d.dimmed(Widgets.WHITE, 1.0, 0);
        for (var i = 0; i < d.texts.size(); i++) {
            Test.assertMessage(NumbersTest.boxClear(d, d.texts[i], Numbers.FIT_R), where + ": " + d.strs[i] + " clear of the edge");
        }
        var mv = find(d, want[0], Widgets.CLIMBER), rs = find(d, want[2], Widgets.REST);
        Test.assertMessage(find(d, "ACTIVITY", white) >= 0 && find(d, "time", d.dimmed(Numbers.GREY, 1.0, 0)) >= 0, where + ": the title");
        Test.assertMessage(mv >= 0 && rs >= 0, where + ": moving and resting");
        if (mv < 0 || rs < 0) { return [] as Array<Float>; }
        var m = d.texts[mv], r = d.texts[rs], mid = 0.5;
        Test.assertEqualMessage(d.justs[mv], Graphics.TEXT_JUSTIFY_RIGHT, where + ": moving right-aligned");
        Test.assertEqualMessage(d.justs[rs], Graphics.TEXT_JUSTIFY_LEFT, where + ": resting left-aligned");
        var names = ["Moving", "Resting"] as Array<String>, under = [m, r] as Array<Array<Float> >;
        for (var k = 0; k < 2; k++) {
            var nm = find(d, names[k], dim);
            Test.assertMessage(nm >= 0, where + ": " + names[k]);
            if (nm < 0) { continue; }
            var b = d.texts[nm], c = under[k];
            Test.assertMessage(b[1] > c[3], where + ": " + names[k] + " under its time");
            if (two) {
                Test.assertMessage((k == 0 ? (b[2] - c[2]).abs() : (b[0] - c[0]).abs()) <= eps, where + ": " + names[k] + " aligned");
            } else {
                Test.assertMessage(((b[0] + b[2]) / 2 - (c[0] + c[2]) / 2).abs() <= eps, where + ": " + names[k] + " centred");
            }
        }
        if (two) {
            Test.assertMessage(m[2] <= mid && r[0] >= mid, where + ": meeting in the middle");
            var parts = ["Total ", want[1], " · ", want[3], want[4]] as Array<String>;
            var cols = [dim, white, dim, white, dim] as Array<Number>, at = -1;
            for (var j = 0; j < parts.size(); j++) {
                var i = find(d, parts[j], cols[j]);
                Test.assertMessage(i >= 0, where + ": \"" + parts[j] + "\" in its colour");
                if (i >= 0 && at >= 0) { Test.assertMessage((d.texts[i][0] - d.texts[at][2]).abs() <= eps, where + ": \"" + parts[j] + "\" after the last"); }
                at = i;
            }
            return [m[2], mid, r[0], m[3]] as Array<Float>;
        }
        var tt = find(d, want[1], white);
        Test.assertMessage(tt >= 0 && find(d, "Total", dim) >= 0, where + ": the total and its name");
        Test.assertMessage(find(d, want[3] + want[4], white) >= 0, where + ": the stops");
        if (tt < 0) { return [] as Array<Float>; }
        var c = d.texts[tt];
        Test.assertMessage(((c[0] + c[2]) / 2 - mid).abs() <= eps, where + ": the total centred");
        Test.assertMessage(m[2] < c[0] && c[2] < r[0], where + ": moving, the total, resting");
        return [m[2], (c[0] + c[2]) / 2, r[0], m[3]] as Array<Float>;
    }

    // The index of the text s drawn in colour c, -1 if none.
    function find(d as NextTest.RecDraw, s as String, c as Number) as Number {
        for (var i = 0; i < d.strs.size(); i++) { if (d.strs[i].equals(s) && d.cols[i] == c) { return i; } }
        return -1;
    }

    // Pages 35 and 36 at the figures set: drawn as the mock (drawn), the plural and the singular, and
    // holding still as the times change under ten hours; past ten hours still clear of the edge, at the
    // mock's size or below. In the app only: Ferrata Demo shows its demo stops.
    (:test, :nodemo, :noreplay)
    function pagesDrawAsTheMock(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        Numbers.forget();
        var figures = [[125.4, 20.6, 3], [61.0, 2.0, 1], [599.0, 0.0, 0], [5.0, 5.0, 2]] as Array<Array>;
        var want = [["1:45", "2:05", "0:20", "3", " stops"], ["0:59", "1:01", "0:02", "1", " stop"],
            ["9:59", "9:59", "0:00", "0", " stops"], ["0:00", "0:05", "0:05", "2", " stops"]] as Array<Array<String> >;
        for (var p = 0; p < 2; p++) {
            // Page 35, side by side, is Premium's (#295).
            if (p == 0 && !Edition.isPremium()) { continue; }
            var first = null as Array<Float>?;
            for (var i = 0; i < figures.size(); i++) {
                var f = figures[i];
                set(f[0] as Float, f[1] as Float, f[2] as Number);
                var pos = drawn(d, p == 1, want[i], "page " + (35 + p) + ", figures " + i);
                Test.assertEqualMessage((Numbers.cache[Numbers.ACTIVITY_KEY + p] as Array<Float>)[0],
                    p == 1 ? Numbers.F84 : Numbers.F52, "page " + (35 + p) + ": at the mock's size");
                if (first == null) { first = pos; }
                for (var k = 0; k < pos.size() && k < first.size(); k++) {
                    Test.assertMessage((pos[k] - first[k]).abs() < 0.0001, "page " + (35 + p) + ", figures " + i + ": place " + k + " moved");
                }
            }
            set(725.0, 30.0, 4);
            drawn(d, p == 1, ["11:35", "12:05", "0:30", "4", " stops"], "page " + (35 + p) + " past ten hours");
            Test.assertMessage((Numbers.cache[Numbers.ACTIVITY_KEY + p] as Array<Float>)[0] <= (p == 1 ? Numbers.F84 : Numbers.F52),
                "page " + (35 + p) + " past ten hours: at most the mock's size");
        }
        set(0.0, 0.0, 0);
        Numbers.forget();
        return true;
    }

    // On the approach the pages draw the activity as anywhere (it runs from Start): no HEAD line.
    (:test, :nodemo, :noreplay)
    function theApproachDrawsTheActivity(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        Climb.use(RouteTest.demo(), :approach);
        set(14.0, 3.0, 1);
        for (var p = 0; p < 2; p++) {
            // Page 35, side by side, is Premium's (#295).
            if (p == 0 && !Edition.isPremium()) { continue; }
            d.reset();
            Pages.draw(Pages.ACTIVITY_PAGE + p, d, new Climb.State(5.0));
            Test.assertMessage(find(d, "0:11", Widgets.CLIMBER) >= 0, "page " + (35 + p) + ": moving the walk's");
            Test.assertMessage(!ApproachTest.mentions(d.strs, "HEAD"), "page " + (35 + p) + ": no HEAD");
            Test.assertMessage(!Climb.FERRATA, "the approach in use");
        }
        set(0.0, 0.0, 0);
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // The titles at one height (owner, 2026-12-01): "ACTIVITY" and "time" on the same baseline on
    // pages 35 and 36 (Numbers.ACTIVITY_TITLE), at the figures as drawn and past ten hours; page 36's
    // own stack's in the mock; 6 % of the width clear of the edge, as drawn here and, from its width
    // here, on every screen the app builds for (a pixel's leeway); below the pause band (FlowDraw.band);
    // and above everything else on the page.
    (:test)
    function titlesAtOneHeight(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        d.reset();
        FlowDraw.band(d);
        var band = 0.0;
        for (var i = 0; i < d.shapes.size(); i++) { if (d.shapes[i][3] > band) { band = d.shapes[i][3]; } }
        Test.assertMessage(band > 0.1, "the band drawn: " + band);
        Test.assertMessage((Numbers.activityLines(Numbers.F84, Numbers.F32)[0] - Numbers.ACTIVITY_TITLE).abs() < 0.0001,
            "page 36's own title place");
        Climb.use(RouteTest.demo(), :ferrata);
        var figures = [[125.4, 20.6, 3], [725.0, 30.0, 4]] as Array<Array>;
        for (var f = 0; f < figures.size(); f++) {
            set(figures[f][0] as Float, figures[f][1] as Float, figures[f][2] as Number);
            for (var p = 0; p < 2; p++) {
                // Page 35, side by side, is Premium's (#295).
                if (p == 0 && !Edition.isPremium()) { continue; }
                var where = "page " + (35 + p) + ", figures " + f;
                d.reset();
                Pages.draw(Pages.ACTIVITY_PAGE + p, d, new Climb.State(30.0));
                var a = d.strs.indexOf("ACTIVITY"), t = d.strs.indexOf("time");
                Test.assertMessage(a >= 0 && t >= 0, where + ": the title");
                if (a < 0 || t < 0) { continue; }
                var b = NextTest.union(d.texts[a], d.texts[t]);
                Test.assertMessage((d.texts[a][3] - Numbers.ACTIVITY_TITLE).abs() < 0.0001
                    && (d.texts[t][3] - Numbers.ACTIVITY_TITLE).abs() < 0.0001, where + ": the baseline at " + b[3]);
                Test.assertMessage(NumbersTest.boxClear(d, b, Numbers.FIT_R), where + ": 6 % clear, " + b);
                var tw = b[2] - b[0], screens = [280, 360, 390, 416, 454, 466] as Array<Number>;
                for (var w = 0; w < screens.size(); w++) {
                    var px = 1.0 / screens[w];
                    var box = [0.5 - tw / 2 - px, Numbers.ACTIVITY_TITLE - Numbers.CAP * Numbers.F40 - px,
                        0.5 + tw / 2 + px, Numbers.ACTIVITY_TITLE + px] as Array<Float>;
                    Test.assertMessage(Numbers.fits(box, Numbers.FIT_R), where + ": 6 % clear at " + screens[w] + " px");
                }
                Test.assertMessage(b[1] > band, where + ": the title's top " + b[1] + " under the pause band's bottom " + band);
                for (var o = 0; o < d.texts.size(); o++) {
                    if (o == a || o == t) { continue; }
                    Test.assertMessage(d.texts[o][1] > b[3], where + ": " + d.strs[o] + " under the title, " + d.texts[o]);
                }
            }
        }
        set(0.0, 0.0, 0);
        return true;
    }
}
