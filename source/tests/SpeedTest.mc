using Toybox.Graphics;

import Toybox.Lang;
import Toybox.Test;

// Pages 32 to 34 (#74, design/page-32.md): the vertical speed now and on average, against the
// guidebook (32), the climber's previous climb of the route (33) and a partner (34, none until the
// phone app links one: premium/source/tests/PartnerTest.mc, #82); page 32P (#209) the same plain, white, with no reference. Current is
// the height gained over the last 3 minutes of active time (a ring of samples in the tracker),
// average the height gained over the ferrata's active time; the values always coloured against the
// reference (the setting for white values is gone, #209); the previous climb is the last saved
// one's active time at each section boundary, kept per route.
module SpeedTest {

    // Two sections of 100 m, 10 guidebook minutes each: the first climbs 100 m (600 m/h), the second
    // is flat. The head at 1000 m.
    function wall() as Route {
        return RouteTest.made([[100, 100], [100, 0]] as Array<Array<Number> >);
    }

    function at(d as Float) as Climb.State {
        return Climb.State.placed(d, Climb.heightAtDistance(d), 30.0, 1.0, 480.0, 25);
    }

    // A flow on the wall, its watch at the head's 1000 m, started there at 30000 s.
    function started() as FlowMenus {
        var f = new UnitsFlow(new FlowFeed(wall()), false);
        input(f).alt = 1000.0;
        f.feed.start(:head);
        return f;
    }

    function input(f as FlowMenus) as SetInput { return (f.feed as FlowFeed).set; }

    // n readings 10 s apart, the watch's altitude rising by up each.
    function climb(f as FlowMenus, n as Number, up as Float) as Void {
        var s = input(f);
        for (var k = 0; k < n; k++) {
            s.t += 10;
            s.alt = (s.alt as Float) + up;
            f.feed.tick();
        }
    }

    // What the tests set in Numbers put back to the app's start, for the tests after.
    function clean() as Boolean {
        Numbers.activeMin = 0.0;
        Numbers.movingMin = 0.0;
        Numbers.climbRate = null;
        cleanPremium();
        Numbers.startD = 0.0;
        Numbers.forget();
        return true;
    }

    // Page 33's previous climb, Premium's (#295).
    (:premium)
    function cleanPremium() as Void {
        Numbers.previous = null;
        Numbers.previousDemo = false;
    }

    (:lite)
    function cleanPremium() as Void {}

    function near(a as Float?, b as Float, what as String) as Void {
        Test.assertMessage(a != null && (a - b).abs() < 0.01, what + ": " + a + ", not " + b);
    }

    // Page 32P follows page 31 (pages 28 to 31, #73; #209), pages 32 to 34 after it, page 37 after
    // them, the cycle's last; each page once, and each its own screen-time slot (NullRecorder.SLOTS: page
    // n in slot n, page 32P in slot 42, after pages 16L to 19L's).
    (:test)
    function pagesFollowPageThirtyOne(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.PLAIN_PAGE, Pages.NEXT_PAGE + 4, "page 32P after page 31");
        Test.assertEqualMessage(Pages.pageAt(Pages.PLAIN_PAGE), Pages.PLAIN, "page 32P at its place");
        Test.assertEqualMessage(Pages.PLAIN, Pages.LEFT + 4, "drawn after pages 16L to 19L");
        Test.assertEqualMessage(Pages.PLAIN + 1, NullRecorder.SLOTS - 1, "its slot, the last");
        Test.assertEqualMessage(Pages.SPEED_PAGE, Pages.PLAIN_PAGE + 1, "page 32 after page 32P");
        for (var k = 0; k < 3; k++) {
            Test.assertEqualMessage(Pages.pageAt(Pages.SPEED_PAGE + k), 31 + k, "page " + (32 + k) + " at its place");
            Test.assertMessage(Pages.pageAt(Pages.SPEED_PAGE + k) + 1 < NullRecorder.SLOTS, "its slot");
        }
        Test.assertEqualMessage(Pages.ACTIVITY_PAGE, Pages.SPEED_PAGE + 3, "page 35 after page 34 (#75)");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.ACTIVITY_PAGE + 2, "page 37 after page 36");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.COUNT - 1, "the cycle's last");
        return true;
    }

    // ---------------------------------------------------------------- current: the tracker's rate

    // A rate only once a minute of active time is there; then the height over as much as there is,
    // up to 3 minutes; past them the last 3 only, so a slower climb shows in it gradually.
    (:test)
    function currentIsTheLastThreeMinutes(logger as Logger) as Boolean {
        var f = started(), t = f.feed.tracker;
        Test.assertMessage(t.rate() == null, "none at the start");
        climb(f, 5, 1.0);
        Test.assertMessage(t.rate() == null, "none in the first minute: " + t.rate());
        climb(f, 1, 1.0);
        near(t.rate(), 360.0, "a metre every 10 s, after a minute");
        climb(f, 12, 1.0);
        near(t.rate(), 360.0, "after 3 minutes");
        climb(f, 9, 0.5);
        near(t.rate(), 270.0, "half the window at half the rate");
        climb(f, 9, 0.5);
        near(t.rate(), 180.0, "the whole window at half the rate");
        climb(f, 18, -1.0);
        near(t.rate(), 0.0, "down: no height gained");
        return true;
    }

    // Pauses are left out (owner, 2026-11-30): the window is 3 minutes of active time, however long
    // the pause between; the paused readings add no sample.
    (:test)
    function currentLeavesPausesOut(logger as Logger) as Boolean {
        var f = started(), t = f.feed.tracker, s = input(f);
        climb(f, 12, 1.0);
        f.feed.pause();
        for (var k = 0; k < 60; k++) {
            s.t += 10;
            f.feed.tick();
        }
        f.feed.resume();
        climb(f, 6, 1.0);
        near(t.rate(), 360.0, "2 minutes before the pause and 1 after, at 360 m/h");
        return true;
    }

    // A reading without an altitude adds nothing (Review Focus 1), and a calibration, which moves the
    // offset, not the watch's altitude, makes no height.
    (:test)
    function currentIgnoresGapsAndCalibrations(logger as Logger) as Boolean {
        var f = started(), t = f.feed.tracker, s = input(f);
        climb(f, 18, 1.0);
        s.alt = null;
        s.t += 10;
        f.feed.tick();
        near(t.rate(), 360.0, "no altitude: as it was");
        s.alt = 1018.0;
        f.feed.calibrateTo(1100.0);
        near(t.rate(), 360.0, "calibrated 82 m up: as it was");
        return true;
    }

    // The approach has none: the page shows dashes there; the ferrata's starts at the head.
    (:premium, :test)
    function noCurrentOnTheApproach(logger as Logger) as Boolean {
        var f = new UnitsFlow(new FlowFeed(RouteTest.demo()), false);
        f.feed.start(:approachPoint);
        climb(f, 18, 1.0);
        Test.assertMessage(f.feed.tracker.rate() == null, "none on the approach");
        Test.assertEqualMessage(f.feed.tracker.bounds.size(), 0, "no boundaries on the approach");
        f.feed.startAscent();
        Test.assertMessage(f.feed.tracker.rate() == null, "none at the head");
        Test.assertEqualMessage(f.feed.tracker.bounds.size(), 1, "the head's");
        return true;
    }

    // ---------------------------------------------------------------- the previous climb's times

    // Each section boundary the place reaches takes the ferrata's active seconds then; a jump over two
    // gives both the same; the end's are undone by Resume on the summary.
    (:premium, :test)
    function boundariesTakeTheActiveTime(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        var t = new Tracker(wall()), rd = new Reading(1000.0, null, null, 30000);
        t.start(:head, rd);
        Test.assertEqualMessage(t.bounds.toString(), "[0]", "the head at 0");
        t.activeS = 600;
        t.d = 99.0;
        t.passBounds();
        Test.assertEqualMessage(t.bounds.toString(), "[0]", "short of the first");
        t.d = 100.0;
        t.passBounds();
        Test.assertEqualMessage(t.bounds.toString(), "[0, 600]", "the first at 10:00");
        t.activeS = 900;
        t.d = 200.0;
        t.end(-1, rd);
        Test.assertEqualMessage(t.bounds.toString(), "[0, 600, 900]", "the top at the end");
        t.unend();
        Test.assertEqualMessage(t.bounds.toString(), "[0, 600]", "Resume undoes it");
        var j = new Tracker(wall());
        j.start(:head, rd);
        j.activeS = 700;
        j.d = 200.0;
        j.passBounds();
        Test.assertEqualMessage(j.bounds.toString(), "[0, 700, 700]", "a jump over two");
        return true;
    }

    // Save keeps the climb's times for its route (here in the feed; the app's AppFeed in the watch's
    // storage), the next climb
    // reads them; Discard keeps the last saved, as does a save that never passed a boundary past the
    // head. Not in the replay build, which records nothing (Feed.records), nor in Lite, which records
    // nothing and has not page 33 (#295).
    (:test, :premium, :noreplay)
    function saveKeepsThePreviousClimb(logger as Logger) as Boolean {
        var f = started();
        Test.assertMessage(f.feed.previous == null, "none before the first save");
        f.feed.tracker.bounds = [0, 600, 1000] as Array<Number>;
        f.feed.end(-1);
        Test.assertMessage(f.feed.save(), "saved");
        Test.assertEqualMessage((f.feed.previous as Array).toString(), "[0, 600, 1000]", "the next climb's previous");
        f.feed.start(:head);
        f.feed.tracker.bounds = [0, 300] as Array<Number>;
        f.feed.discard();
        Test.assertEqualMessage((f.feed.previous as Array).toString(), "[0, 600, 1000]", "Discard keeps it");
        f.feed.start(:head);
        f.feed.end(-1);
        f.feed.save();
        Test.assertEqualMessage((f.feed.previous as Array).toString(), "[0, 600, 1000]", "a save at the head keeps it");
        f.feed.start(:head);
        f.feed.tracker.bounds = [0, 500] as Array<Number>;
        f.feed.end(-1);
        f.feed.save();
        Test.assertEqualMessage((f.feed.previous as Array).toString(), "[0, 500]", "the last saved, ended early");
        return true;
    }

    // What is read back is checked against the route: whole seconds from 0, never falling, at most a
    // section and one.
    (:premium, :test)
    function previousIsChecked(logger as Logger) as Boolean {
        Test.assertMessage(Feed.checkPrevious([0, 60, 120] as Array<Number>, 2) != null, "as kept");
        Test.assertMessage(Feed.checkPrevious(null, 2) == null, "none");
        Test.assertMessage(Feed.checkPrevious("0, 60", 2) == null, "not an array");
        Test.assertMessage(Feed.checkPrevious([0] as Array<Number>, 2) == null, "the head alone");
        Test.assertMessage(Feed.checkPrevious([0, 60, 120, 180] as Array<Number>, 2) == null, "more boundaries than the route");
        Test.assertMessage(Feed.checkPrevious([5, 60] as Array<Number>, 2) == null, "not from 0");
        Test.assertMessage(Feed.checkPrevious([0, 60, 30] as Array<Number>, 2) == null, "falling");
        Test.assertMessage(Feed.checkPrevious([0, 60.0] as Array, 2) == null, "not whole");
        return true;
    }

    // Kept for a resume (#54) with the boundaries; one kept before them resumes without.
    (:premium, :test)
    function boundariesKeptForAResume(logger as Logger) as Boolean {
        var r = wall(), rd = new Reading(1000.0, null, null, 30000);
        Climb.use(r, :ferrata);
        var t = new Tracker(r);
        t.start(:head, rd);
        t.activeS = 600;
        t.d = 100.0;
        t.passBounds();
        var k = t.toDict(), back = Tracker.fromDict(r, new Kept(k));
        Test.assertMessage(back != null, "restored");
        Test.assertEqualMessage((back as Tracker).bounds.toString(), "[0, 600]", "the boundaries kept");
        Test.assertMessage((back as Tracker).onFerrata, "on the ferrata");
        k.remove("bounds");
        back = Tracker.fromDict(r, new Kept(k));
        Test.assertMessage(back != null && (back as Tracker).bounds.size() == 0, "kept before: none, restored still");
        Test.assertMessage(!(back as Tracker).onFerrata, "and none taken after: its head's time is not known");
        return true;
    }

    // Readings 7 s apart, so the window's start falls between two samples (every 14 s) and is
    // interpolated: a metre a reading for 98 s, then half a metre; at 210 s the window starts at 30 s,
    // between the samples at 28 s (1004 m) and 42 s (1006 m): 1004 + 2 * 2 / 14 m. The rate is
    // (1022 - 1004.2857) m over 180 s: 354.29 m/h.
    (:test)
    function currentInterpolatesTheWindowsStart(logger as Logger) as Boolean {
        var f = started(), s = input(f);
        for (var k = 1; k <= 30; k++) {
            s.t += 7;
            s.alt = (s.alt as Float) + (k <= 14 ? 1.0 : 0.5);
            f.feed.tick();
        }
        Test.assertEqualMessage(f.feed.tracker.rateT[0], 28, "the sample before the window kept");
        near(f.feed.tracker.rate(), (1022.0 - (1004.0 + 2.0 * 2 / 14)) * 20, "interpolated at 30 s");
        return true;
    }

    // After the approach the boundaries count the ferrata's own active time, from 0 at the head.
    (:premium, :test)
    function boundariesAfterTheApproach(logger as Logger) as Boolean {
        var r = RouteTest.demo(), t = new Tracker(r);
        t.start(:approachPoint, new Reading(1270.0, null, null, 30000));
        t.update(new Reading(1280.0, null, null, 30300));
        t.startAscent(new Reading(1290.0, null, null, 30300));
        Test.assertEqualMessage(t.partActiveS, 300, "5 minutes on the approach");
        Test.assertEqualMessage(t.bounds.toString(), "[0]", "the head at 0");
        t.activeS = 900;
        t.d = Climb.dAt(1).toFloat();
        t.passBounds();
        Test.assertEqualMessage(t.bounds.toString(), "[0, 600]", "the first boundary 10 minutes after the head");
        return true;
    }

    // At altitude partway up a ferrata with no approach (startAt): no boundary is known below the
    // start, so the climb takes none and is never kept as a previous climb; the average counts from
    // the start, the guidebook's and the previous climb's too.
    (:premium, :test)
    function startedPartwayUp(logger as Logger) as Boolean {
        var f = new UnitsFlow(new FlowFeed(wall()), false);
        input(f).alt = 1050.0;
        f.feed.startAt(1050.0);
        var t = f.feed.tracker;
        near(t.startD, 50.0, "started halfway up the first section");
        Test.assertEqualMessage(t.bounds.size(), 0, "no boundary known");
        t.activeS = 600;
        t.d = 150.0;
        t.passBounds();
        Test.assertEqualMessage(t.bounds.size(), 0, "none taken after either");
        f.feed.end(-1);
        f.feed.save();
        Test.assertMessage(f.feed.previous == null, "not kept as a previous climb");
        Climb.use(wall(), :ferrata);
        Numbers.startD = 50.0;
        Numbers.activeMin = 5.0;
        Numbers.movingMin = 5.0;
        Numbers.climbRate = 500.0;
        var v = Numbers.speedIn(at(100.0), Numbers.REF_GUIDE);
        near(v[1], 600.0, "50 m from the start in 5 minutes");
        near(v[3], 600.0, "50 m in the guidebook's 5 minutes from the start");
        Numbers.previous = [0, 720, 1200] as Array<Number>;
        v = Numbers.speedIn(at(100.0), Numbers.REF_PREVIOUS);
        near(v[3], 500.0, "50 m in the previous climb's 6 minutes from the start");
        return clean();
    }

    // A climbing section the previous climb passed in no time (a jump: an end at the top, a
    // calibration ahead) has nothing to compare with: white, not the flat stretch's grey.
    (:premium, :test)
    function sectionPassedInAJump(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        Numbers.previous = [0, 720, 720] as Array<Number>;
        var v = Numbers.speedIn(at(50.0), Numbers.REF_PREVIOUS);
        near(v[2], 500.0, "the first section as climbed");
        Numbers.previous = [0, 0, 720] as Array<Number>;
        v = Numbers.speedIn(at(50.0), Numbers.REF_PREVIOUS);
        Test.assertMessage(v[2] == null, "climbing, passed in no time: no reference");
        Numbers.previous = [0, 720, 720] as Array<Number>;
        v = Numbers.speedIn(at(150.0), Numbers.REF_PREVIOUS);
        near(v[2], 0.0, "flat, passed in no time: grey");
        return clean();
    }

    // ---------------------------------------------------------------- the values and colours

    // Green faster than the reference by more than 5 %, blue within 5 %, yellow up to 25 % slower, red
    // slower still, grey where the reference is under 1 m/h (a flat stretch); white without a
    // reference.
    (:premium, :test)
    function coloursAgainstTheReference(logger as Logger) as Boolean {
        Test.assertEqualMessage(Numbers.speedColour(106.0, 100.0), Widgets.GREEN, "faster");
        Test.assertEqualMessage(Numbers.speedColour(105.0, 100.0), Widgets.REST, "5 % faster: on pace");
        Test.assertEqualMessage(Numbers.speedColour(95.0, 100.0), Widgets.REST, "5 % slower: on pace");
        Test.assertEqualMessage(Numbers.speedColour(105.1, 100.0), Widgets.GREEN, "past 5 % faster");
        Test.assertEqualMessage(Numbers.speedColour(94.9, 100.0), Widgets.WARNING, "past 5 % slower");
        Test.assertEqualMessage(Numbers.speedColour(94.0, 100.0), Widgets.WARNING, "slower");
        Test.assertEqualMessage(Numbers.speedColour(75.0, 100.0), Widgets.WARNING, "a quarter slower");
        Test.assertEqualMessage(Numbers.speedColour(74.0, 100.0), Widgets.RED, "slower still");
        Test.assertEqualMessage(Numbers.speedColour(300.0, 0.0), Numbers.FLAT, "a flat stretch");
        Test.assertEqualMessage(Numbers.speedColour(300.0, null), Numbers.WHITE, "no reference");
        return true;
    }

    // Against the guidebook: the section's height over its minutes now, the height to the place over
    // the minutes to it on average; average over the active time; nothing to compare with on a page
    // without its reference.
    (:premium, :test)
    function valuesAgainstTheGuidebook(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.previous = null;
        Numbers.previousDemo = false;
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        var v = Numbers.speedIn(at(50.0), Numbers.REF_GUIDE);
        near(v[0], 500.0, "current");
        near(v[1], 250.0, "50 m in 12 minutes");
        near(v[2], 600.0, "100 m in the section's 10 minutes");
        near(v[3], 600.0, "50 m in 5 guidebook minutes");
        v = Numbers.speedIn(at(150.0), Numbers.REF_GUIDE);
        near(v[2], 0.0, "flat: grey");
        Test.assertMessage(!Numbers.hasReference(Numbers.REF_PREVIOUS), "no previous climb");
        v = Numbers.speedIn(at(50.0), Numbers.REF_PREVIOUS);
        Test.assertMessage(v[2] == null && v[3] == null, "nothing to compare with");
        Test.assertMessage(!Numbers.hasReference(Numbers.REF_PARTNER), "no partner");
        Numbers.activeMin = 0.5;
        Numbers.movingMin = 0.5;
        Test.assertMessage(Numbers.speedIn(at(5.0), Numbers.REF_GUIDE)[1] == null, "no average in the first minute: a dash");
        // A minute in, 5 m up: the guidebook took half a minute for them (Codex on #206): 600 m/h, red.
        Numbers.activeMin = 1.0;
        Numbers.movingMin = 1.0;
        v = Numbers.speedIn(at(5.0), Numbers.REF_GUIDE);
        near(v[1], 300.0, "5 m in a minute");
        near(v[3], 600.0, "5 m in the guidebook's half minute");
        Test.assertEqualMessage(Numbers.speedColour(v[1] as Float, v[3]), Widgets.RED, "red, not the flat grey");
        Test.assertMessage(Numbers.speedIn(at(0.0), Numbers.REF_GUIDE)[3] == null, "at the start no time: nothing to compare with");
        return clean();
    }

    // Against the previous climb: its times between the section's boundaries, the place's in
    // proportion; nothing past where it ended. In Ferrata Demo a steady 1.15 of the guidebook's.
    (:premium, :test)
    function valuesAgainstThePreviousClimb(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        Numbers.previousDemo = false;
        Numbers.previous = [0, 720, 1200] as Array<Number>;
        var v = Numbers.speedIn(at(50.0), Numbers.REF_PREVIOUS);
        near(v[2], 500.0, "100 m in its 12 minutes");
        near(v[3], 500.0, "50 m in its 6 minutes to the place");
        Numbers.previous = [0, 720] as Array<Number>;
        v = Numbers.speedIn(at(150.0), Numbers.REF_PREVIOUS);
        Test.assertMessage(v[2] == null && v[3] == null, "past where it ended");
        Numbers.previous = null;
        Numbers.previousDemo = true;
        v = Numbers.speedIn(at(50.0), Numbers.REF_PREVIOUS);
        near(v[2], 100 * 60 / 11.5, "the demo's: 1.15 of the guidebook's");
        Numbers.previousDemo = false;
        return clean();
    }

    // In the watch's unit, never past 9999 (the widest laid out).
    (:test)
    function valuesAsDrawn(logger as Logger) as Boolean {
        Test.assertEqualMessage(Numbers.speedText(100.0, false), "100", "m/h");
        Test.assertEqualMessage(Numbers.speedText(100.0, true), "328", "ft/h");
        Test.assertEqualMessage(Numbers.speedText(20000.0, false), "9999", "clipped");
        return true;
    }

    // ---------------------------------------------------------------- the page

    // The texts drawn and their colours, by string; the shapes' colours.
    function drawn(ref as Number, approach as Boolean) as NextTest.RecDraw {
        var d = NextTest.recorder();
        Numbers.forget();
        Numbers.speed(d, at(50.0), ref, approach);
        return d;
    }

    function colourOf(d as NextTest.RecDraw, s as String) as Number {
        var i = d.strs.indexOf(s);
        Test.assertMessage(i >= 0, "\"" + s + "\" drawn");
        return d.cols[i];
    }

    // Page 32 on the wall at 50 m: VERTICAL white, the unit grey; current 500 against 600, yellow;
    // average 250 against 600, red; the names dim; "guidebook" in a white box. Always coloured: no
    // setting turns them white (#209).
    (:premium, :test)
    function pageThirtyTwoDrawsTheMock(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        var d = drawn(Numbers.REF_GUIDE, false), ft = Widgets.feet();
        Test.assertEqualMessage(colourOf(d, "VERTICAL"), Numbers.WHITE, "the title");
        Test.assertEqualMessage(colourOf(d, ft ? "ft/h" : "m/h"), Numbers.GREY, "its unit");
        Test.assertEqualMessage(colourOf(d, ft ? "1640" : "500"), Widgets.WARNING, "current, 17 % slower");
        Test.assertEqualMessage(colourOf(d, ft ? "820" : "250"), Widgets.RED, "average, 58 % slower");
        Test.assertEqualMessage(colourOf(d, "Current"), Pages.DIM, "dim");
        Test.assertEqualMessage(colourOf(d, "Average"), Pages.DIM, "dim");
        Test.assertEqualMessage(colourOf(d, "guidebook"), Graphics.COLOR_BLACK, "black");
        Test.assertEqualMessage(d.shapeCols[d.shapeCols.size() - 1], Numbers.WHITE, "in a white box");
        // The current value right of the middle's gap, the average left of it, level.
        var c = d.texts[d.strs.indexOf(ft ? "1640" : "500")], a = d.texts[d.strs.indexOf(ft ? "820" : "250")];
        Test.assertMessage((c[2] - (0.5 - Numbers.SPEED_GAP)).abs() < 0.003, "current right-aligned at the gap");
        Test.assertMessage((a[0] - (0.5 + Numbers.SPEED_GAP)).abs() < 0.003, "average left-aligned at it");
        Test.assertMessage((c[3] - a[3]).abs() < 0.001, "on one line");
        return clean();
    }

    // Page 33 without a previous climb (the route's first): white values, "previous" in a dim box;
    // page 34 with no partner linked: the same with "partner".
    (:premium, :test)
    function pagesWithoutTheirReference(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        Numbers.previous = null;
        Numbers.previousDemo = false;
        var ft = Widgets.feet(), refs = [Numbers.REF_PREVIOUS, Numbers.REF_PARTNER] as Array<Number>;
        for (var k = 0; k < 2; k++) {
            var d = drawn(refs[k], false);
            Test.assertEqualMessage(colourOf(d, ft ? "1640" : "500"), Numbers.WHITE, Numbers.REF_NAME[refs[k]] + ": white");
            Test.assertEqualMessage(colourOf(d, ft ? "820" : "250"), Numbers.WHITE, Numbers.REF_NAME[refs[k]] + ": white");
            colourOf(d, Numbers.REF_NAME[refs[k]]);
            Test.assertEqualMessage(d.shapeCols[d.shapeCols.size() - 1], d.dimmed(Pages.DIM, Numbers.NONE_DIM, 1), "a dim box");
        }
        Numbers.previous = [0, 720, 1200] as Array<Number>;
        var p = drawn(Numbers.REF_PREVIOUS, false);
        Test.assertEqualMessage(colourOf(p, ft ? "1640" : "500"), Widgets.REST, "33: on the previous pace");
        Test.assertEqualMessage(p.shapeCols[p.shapeCols.size() - 1], Numbers.WHITE, "a white box");
        Numbers.previous = null;
        return clean();
    }

    // On the approach (#90) and in the ferrata's first minute: en dashes in the flat stretch's grey.
    (:premium, :test)
    function dashesBeforeARate(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        var d = drawn(Numbers.REF_GUIDE, true), n = 0;
        for (var i = 0; i < d.strs.size(); i++) {
            if (d.strs[i].equals(Numbers.EN_DASH)) {
                Test.assertEqualMessage(d.cols[i], Numbers.FLAT, "grey");
                n++;
            }
        }
        Test.assertEqualMessage(n, 2, "current and average on the approach");
        colourOf(d, "guidebook");
        Numbers.climbRate = null;
        d = drawn(Numbers.REF_GUIDE, false);
        Test.assertEqualMessage(colourOf(d, Numbers.EN_DASH), Numbers.FLAT, "no current yet");
        return clean();
    }

    // The values at the mock's 84 in metres on its 416 screen, where "888" keeps 6 % of the width
    // clear; in feet at a size where "8888" does; every text within the screen.
    (:test)
    function pageFits(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        var d = NextTest.recorder();
        Numbers.forget();
        for (var u = 0; u < 2; u++) {
            var f = Numbers.speedSize(d, u == 1);
            Test.assertMessage(Numbers.speedFits(d, f, u == 1), Numbers.SPEED_WIDEST[u] + " fits");
            if (u == 0 && d.w.toNumber() == 416) { Test.assertEqualMessage(f, Numbers.F84, "the mock's size in metres"); }
        }
        Numbers.climbRate = 9999.0;
        Numbers.activeMin = 1.0;
        Numbers.movingMin = 1.0;
        Numbers.speed(d, at(200.0), Numbers.REF_GUIDE, false);
        for (var i = 0; i < d.texts.size(); i++) {
            Test.assertMessage(Numbers.fits(d.texts[i], 0.5), "\"" + d.strs[i] + "\" on the screen");
        }
        return clean();
    }

    // ---------------------------------------------------------------- page 32P: plain (#209)

    // Page 32P on the wall at 50 m: VERTICAL and the unit as on page 32, the values white where page
    // 32 colours them, the names dim, no reference's word and no box; at page 32's sizes, the stack
    // centred on the screen without the box, every text within 6 % of the bezel.
    (:premium, :test)
    function plainPageDrawsNoComparison(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        var ft = Widgets.feet(), cur = ft ? "1640" : "500", avg = ft ? "820" : "250";
        var g = drawn(Numbers.REF_GUIDE, false), d = drawn(Numbers.REF_NONE, false);
        Test.assertEqualMessage(colourOf(d, "VERTICAL"), Numbers.WHITE, "the title");
        Test.assertEqualMessage(colourOf(d, ft ? "ft/h" : "m/h"), Numbers.GREY, "its unit");
        Test.assertEqualMessage(colourOf(g, cur), Widgets.WARNING, "page 32 colours current");
        Test.assertEqualMessage(colourOf(d, cur), Numbers.WHITE, "current white");
        Test.assertEqualMessage(colourOf(d, avg), Numbers.WHITE, "average white");
        Test.assertEqualMessage(colourOf(d, "Current"), Pages.DIM, "dim");
        Test.assertEqualMessage(colourOf(d, "Average"), Pages.DIM, "dim");
        for (var r = 0; r < Numbers.REF_NAME.size(); r++) {
            Test.assertMessage(d.strs.indexOf(Numbers.REF_NAME[r]) < 0, "no \"" + Numbers.REF_NAME[r] + "\"");
        }
        Test.assertEqualMessage(d.shapes.size(), 0, "no box");
        Test.assertEqualMessage(d.strs.size(), 6, "the title, its unit, the values and their names");
        // Page 32's sizes: the values and the names as high and as wide.
        var strs = [cur, avg, "VERTICAL", "Current"] as Array<String>;
        for (var k = 0; k < strs.size(); k++) {
            var a = d.texts[d.strs.indexOf(strs[k])], b = g.texts[g.strs.indexOf(strs[k])];
            Test.assertMessage(((a[3] - a[1]) - (b[3] - b[1])).abs() < 0.001 && ((a[2] - a[0]) - (b[2] - b[0])).abs() < 0.001,
                "\"" + strs[k] + "\" at page 32's size");
        }
        // Centred without the box: from the title's capitals to the names' descent, lower than page 32's.
        var top = d.texts[d.strs.indexOf("VERTICAL")][1], bottom = d.texts[d.strs.indexOf("Average")][3] + 0.2 * Numbers.F32;
        Test.assertMessage(((top + bottom) / 2 - 0.5).abs() < 0.01, "centred: " + top + " to " + bottom);
        Test.assertMessage(top > g.texts[g.strs.indexOf("VERTICAL")][1], "lower than on page 32, which has the box");
        for (var i = 0; i < d.texts.size(); i++) {
            Test.assertMessage(Numbers.fits(d.texts[i], Numbers.FIT_R), "\"" + d.strs[i] + "\" within 6 % of the bezel");
        }
        return clean();
    }

    // At its widest, in either unit (the values clipped at 9999 m/h, the widest laid out), page 32P's
    // values keep 6 % of the width clear of the edge as page 32's do.
    (:test)
    function plainPageFits(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        var d = NextTest.recorder();
        Numbers.forget();
        for (var u = 0; u < 2; u++) {
            var ft = u == 1, f = Numbers.speedSize(d, ft), w = d.width(d.semi(f), Numbers.SPEED_WIDEST[u]);
            var y = Numbers.speedLayout(f, false)[1];
            Test.assertMessage(Numbers.fits([0.5 - Numbers.SPEED_GAP - w, y - Numbers.CAP * f, 0.5 + Numbers.SPEED_GAP + w, y] as Array<Float>,
                Numbers.FIT_R), Numbers.SPEED_WIDEST[u] + " fits without the box");
        }
        return clean();
    }

    // On the approach and in the ferrata's first minute: en dashes in the flat stretch's grey, as on
    // page 32.
    (:test)
    function plainPageDashes(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        var d = drawn(Numbers.REF_NONE, true), n = 0;
        for (var i = 0; i < d.strs.size(); i++) {
            if (d.strs[i].equals(Numbers.EN_DASH)) {
                Test.assertEqualMessage(d.cols[i], Numbers.FLAT, "grey");
                n++;
            }
        }
        Test.assertEqualMessage(n, 2, "current and average on the approach");
        Numbers.climbRate = null;
        Numbers.activeMin = 0.5;
        Numbers.movingMin = 0.5;
        d = drawn(Numbers.REF_NONE, false);
        n = 0;
        for (var i = 0; i < d.strs.size(); i++) {
            if (d.strs[i].equals(Numbers.EN_DASH)) {
                Test.assertEqualMessage(d.cols[i], Numbers.FLAT, "grey");
                n++;
            }
        }
        Test.assertEqualMessage(n, 2, "current and average in the first minute");
        return clean();
    }

    // Page 32P through Pages.draw at its place: the plain page, no box.
    (:test)
    function plainPageAtItsPlace(logger as Logger) as Boolean {
        Climb.use(wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        var d = NextTest.recorder();
        Numbers.forget();
        Pages.draw(Pages.PLAIN_PAGE, d, at(50.0));
        // The speed page drawn there: colourOf asserts the title is drawn.
        colourOf(d, "VERTICAL");
        Test.assertEqualMessage(colourOf(d, Widgets.feet() ? "1640" : "500"), Numbers.WHITE, "white");
        Test.assertEqualMessage(d.shapes.size(), 0, "no box");
        return clean();
    }

    // ---------------------------------------------------------------- no menu (#209)

    // Holding Up on page 32P, 32, 33 or 34 opens no page menu (the VALUES menu is gone): Ask, as on
    // the pages without one; the climb goes on.
    (:test)
    function noMenuOnTheSpeedPages(logger as Logger) as Boolean {
        var f = new UnitsFlow(new FlowFeed(wall()), false);
        f.feed.start(:head);
        for (var k = 0; k < 4; k++) {
            Test.assertMessage(!f.openPageMenu(Pages.PLAIN_PAGE + k), "none at place " + (Pages.PLAIN_PAGE + k));
            Test.assertMessage(f.menu == null, "nothing open");
            Test.assertMessage(!f.feed.paused(), "the climb goes on");
        }
        return true;
    }
}
