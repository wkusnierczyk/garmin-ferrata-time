using Toybox.Math;
using Toybox.Position;
using Toybox.System;
using Toybox.Time;

import Toybox.Lang;
import Toybox.Test;

// The inputs (#50): the demo input plays 0.1.0's climb as readings, the sensor input reads the watch,
// and the setting's choice is in FeedTest.
module InputsTest {

    function near(a as Float, b as Float, e as Float) as Boolean {
        var x = a - b;
        return x <= e && x >= -e;
    }

    // The demo through the tracker keeps to the demo's own place on every climbing and descending
    // section (the plan's bar: 15 m; within a metre and a half on the steep descent), and ends at the
    // top. Driven as the view drives it, a reading every tick, the tracker as Ferrata Demo's (Feed.ready):
    // the demo's pace, and its stops, which its clock has in it, out of the pace (#208).
    (:test)
    function demoThroughTrackerFollowsDemoClock(logger as Logger) as Boolean {
        var r = RouteTest.demo();
        var input = new DemoInput(r);
        var t = new Tracker(r);
        t.basePace = Climb.PACE;
        t.demoRests = true;
        t.start(:head, input.read(0));
        var worst = 0.0, checked = 0, worstDown = 0.0, down = 0, worstAt = 0.0;
        for (var ms = 250; ms <= DemoInput.LOOP_MS + 4000; ms += 250) {
            var rd = input.read(ms);
            t.demoRestS = input.restS();
            t.update(rd);
            var st = new Climb.State(input.minute);
            if (Climb.UP[st.cur] == 0) { continue; }
            var e = (t.d - st.d).abs();
            if (Climb.UP[st.cur] > 0) {
                if (e > worst) { worst = e; }
                checked++;
            } else if (Climb.UP[st.cur] < 0 && Climb.netAtDistance(st.d) - Climb.netAt(st.cur + 1) > Climb.CREST) {
                // Down the descent, short of its foot's turn allowance (below).
                if (e > worstDown) { worstDown = e; worstAt = input.minute; }
                down++;
            }
            Test.assertMessage(e <= 15.0, "minute " + input.minute + ": tracker " + t.d + ", demo " + st.d);
        }
        logger.debug("checked " + checked + ", worst " + worst + " m; descending " + down + ", worst " + worstDown + " m at minute " + worstAt);
        Test.assertMessage(checked > 100, "climbing readings checked: " + checked);
        Test.assertMessage(down > 50, "descending readings checked: " + down);
        // The Dihedral falls 4.4 m a metre along, so the height alone places the climber to a fraction of
        // a metre there: a metre and a half is room enough, and lag on the descent shows (the review of
        // #101). Not one metre since the demo's climber tires (#196). Down to CREST above its foot only:
        // there, where the descent turns into the Band, the turn allowance (Climb.turnAhead) lets time
        // carry the place past the foot at the pace so far before the height holds it, the further the
        // more readings fall in that last metre: some 4.6 m at the demo's half speed (owner, #231's
        // review), within the 15 m bar above.
        Test.assertMessage(worstDown <= 1.5, "on the descent, worst " + worstDown + " m");
        Test.assertMessage(near(t.d, Climb.totalD().toFloat(), 0.01), "at the top, d " + t.d);
        return true;
    }

    // Ferrata Demo at half speed (owner on #231's review): each part, the approach and the ferrata, is
    // still going 120 s after its start and at its end at 240 s. Fixed times, not LOOP_MS.
    (:test)
    function aPartTakesFourMinutes(logger as Logger) as Boolean {
        var r = RouteTest.demo();
        var parts = [:ferrata, :approach] as Array<Symbol>;
        for (var k = 0; k < parts.size(); k++) {
            var input = new DemoInput(r);
            Climb.use(r, parts[k]);
            input.read(0);
            input.read(120000);
            Test.assertMessage(!input.atEnd(), parts[k] + ": still going at 120 s, minute " + input.minute);
            input.read(240000);
            Test.assertMessage(input.atEnd(), parts[k] + ": at its end at 240 s, minute " + input.minute);
        }
        Climb.use(r, :ferrata);
        return true;
    }

    // The demo's vertical pace weighs a descent by its height, as a climb (the review of #101): the
    // Dihedral, down 110 m at grade 7, takes as long as a climb of 110 m at grade 7, not a moment as a
    // flat stretch; a flat one weighs 5 m.
    (:test)
    function demoDescentTakesItsHeight(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        Test.assertEqualMessage(Climb.NAME[3], "Dihedral", "the Dihedral");
        var grade7 = Math.pow(1.1, 3.5).toFloat();
        Test.assertMessage(near(Climb.demoWeight(3), 110 * grade7, 0.01), "the Dihedral " + Climb.demoWeight(3));
        Test.assertMessage(Climb.GRADE[1] < 0 && near(Climb.demoWeight(1), 5.0, 0.01), "the Ledge " + Climb.demoWeight(1));
        // Its share of the demo's four minutes (LOOP_MS): as its weight's share of the whole.
        var w = 0.0;
        for (var i = 0; i < Climb.count(); i++) { w += Climb.demoWeight(i); }
        var f0 = 0.0;
        for (var i = 0; i < 3; i++) { f0 += Climb.demoWeight(i) / w; }
        var f1 = f0 + Climb.demoWeight(3) / w;
        Test.assertMessage(near(Climb.demoMinute(f0), Climb.mAt(3).toFloat(), 0.01), "the Dihedral starts " + Climb.demoMinute(f0));
        Test.assertMessage(near(Climb.demoMinute(f1), Climb.mAt(4).toFloat(), 0.01), "and ends " + Climb.demoMinute(f1));
        Test.assertMessage((f1 - f0) * DemoInput.LOOP_MS > 10000, "over 10 s of the demo: " + (f1 - f0) * DemoInput.LOOP_MS + " ms");
        return true;
    }

    // The demo's watch reads 12 m low, so the sync at the head is visible; the clock starts at 0.1.0's
    // 08:22.
    (:test)
    function demoInputStartsTwelveMetresLow(logger as Logger) as Boolean {
        var input = new DemoInput(RouteTest.demo());
        var rd = input.read(0);
        Test.assertMessage(near(rd.alt as Float, 1278.0, 0.01), "alt " + rd.alt);
        Test.assertEqualMessage(rd.t, Climb.START_CLOCK * 60, "t at 08:22");
        // The demo route has no positions.
        Test.assertMessage(rd.lat == null && rd.lon == null, "no position");
        var t = new Tracker(RouteTest.demo());
        t.start(:head, rd);
        Test.assertMessage(near(t.offset as Float, 12.0, 0.01), "offset " + t.offset);
        return true;
    }

    // The clock runs at the demo's tiring pace (#196): minute m of the guidebook at Climb.demoElapsed(m)
    // minutes past 08:22, PACE up to the tracker's first pace (Tracker.PACE_AFTER) and slower from
    // there, and the demo's stops besides (Climb.demoRested, #208). At the end it holds at the top.
    (:test)
    function demoInputEndsAtTheTop(logger as Logger) as Boolean {
        var input = new DemoInput(RouteTest.demo());
        input.read(0);
        var rd = input.read(DemoInput.LOOP_MS);
        Test.assertMessage(near(rd.alt as Float, 1568.0, 0.01), "alt " + rd.alt);
        var tm = Climb.totalM().toFloat();
        var a = Tracker.PACE_AFTER.toFloat();
        Test.assertMessage(near(Climb.demoElapsed(a, tm, Climb.PACE), a * Climb.PACE, 0.001), "PACE until the tracker's first pace");
        Test.assertMessage(near(Climb.demoElapsed(tm, tm, Climb.PACE), tm * Climb.PACE + Climb.TIRING * (tm - a), 0.01), "the top");
        var end = Math.round((Climb.START_CLOCK + Climb.demoElapsed(tm, tm, Climb.PACE) + Climb.demoRested(tm, Climb.PACE)[0]) * 60).toNumber();
        Test.assertEqualMessage(rd.t, end, "t at the top");
        var later = input.read(DemoInput.LOOP_MS + 4000);
        Test.assertEqualMessage(later.t, end, "the clock holds at the top");
        return true;
    }

    // Ferrata Demo's tiring climber (#196) against its example destination (its route's, #83),
    // driven as the view drives it: page 22's margin falls through green, yellow with a walker, red with
    // a runner, to missed with the call sign and 112 by the top, each colour first seen in that order,
    // from the head and from the approach (then the ferrata from the head, the climber as tired as the
    // approach left them, owner, Q50), and never back up by more than a few minutes of the tracker's
    // rounding, the head included: no jump back there. The slowest pace is bounded:
    // the tracker's pace at most PACE + TIRING (about 2), the time's estimate (pages 16 to 19) under ten
    // hours (Numbers.longTime), and page 23's durations one hour digit (Numbers.marginHours). Ferrata
    // Demo only, where the destination is.
    (:test, :demo)
    function demoMarginFallsThroughEveryColour(logger as Logger) as Boolean {
        var starts = [:head, :approachPoint] as Array<Symbol>, names = ["from the head", "from the approach"] as Array<String>;
        for (var k = 0; k < starts.size(); k++) {
            MarginTest.none();
            Numbers.useDestination(RouteTest.demo());
            var f = new TestFeed(RouteTest.demo(), true, false);
            f.start(starts[k]);
            var input = f.input as DemoInput, first = [-1, -1, -1, -1] as Array<Number>, ticks = 0, t = null;
            var last = null as Float?, rise = 0.0, riseAt = 0;
            for (var part = Climb.FERRATA ? 1 : 0; part < 2; part++) {
                if (part == 1 && !Climb.FERRATA) { f.startAscent(); }
                for (var n = 0; n < DemoInput.LOOP_MS / Feed.DEMO_TICK_MS + 8; n++) {
                    f.tick();
                    ticks++;
                    Numbers.activeMin = f.tracker.activeS / 60.0;
                    Numbers.toHead = Climb.FERRATA ? null : f.tracker.toHead();
                    var st = f.tracker.state();
                    t = Numbers.times(st);
                    var m = Numbers.margin(t, (Numbers.destination as [Float, Float?])[1]) as Float;
                    var c = m >= 60 ? 0 : (m >= 30 ? 1 : (m >= 0 ? 2 : 3));
                    if (first[c] < 0) { first[c] = ticks; }
                    if (last != null && m - last > rise) { rise = m - last; riseAt = ticks; }
                    last = m;
                    Test.assertMessage(st.pace <= Climb.PACE + Climb.TIRING + 0.01, names[k] + ": pace " + st.pace);
                    Test.assertMessage(!Numbers.longTime(st), names[k] + ": the estimate " + Numbers.estimate(st));
                    Test.assertEqualMessage(Numbers.marginHours(t, true), 1, names[k] + ": page 23's hours");
                }
                Test.assertMessage(input.atEnd(), names[k] + ": the part played to its end");
            }
            logger.debug(names[k] + ": green, yellow, red, missed first at ticks " + first + "; most back up " + rise + " at tick " + riseAt);
            Test.assertMessage(rise <= 3.0, names[k] + ": the margin back up " + rise + " min at tick " + riseAt);
            for (var c = 0; c < 4; c++) {
                Test.assertMessage(first[c] >= 0 && (c == 0 || first[c] > first[c - 1]), names[k] + ": the colours in order " + first);
            }
            Test.assertEqualMessage(first[0], 1, names[k] + ": green at the start");
            var cells = Numbers.marginCells(PagesTest.draw(), t as Array<Float?>, false);
            var hint = cells[4][2] as String;
            Test.assertMessage(hint.equals("112"), names[k] + ": the call sign at the top, " + hint);
        }
        MarginTest.none();
        return true;
    }

    // On the demo's approach the ferrata's time (pages 16 to 19) is at the pace its tiring climber would
    // carry to the head (Feed.startPace; PR #198, Q47, with #196, Q50): played to the head, that pace is
    // the one the ferrata starts with, so its time does not jump there.
    (:test)
    function demoApproachShowsTheHeadPace(logger as Logger) as Boolean {
        var f = new TestFeed(RouteTest.demo(), true, false);
        f.start(:approachPoint);
        Test.assertEqualMessage(f.startPace(), Climb.PACE, "the demo's pace before it starts");
        for (var n = 0; n < DemoInput.LOOP_MS / Feed.DEMO_TICK_MS + 8; n++) { f.tick(); }
        var p = f.startPace();
        Test.assertMessage(!Climb.FERRATA && p > Climb.PACE, "tired by the head: " + p);
        f.startAscent();
        Test.assertEqualMessage(f.tracker.basePace, p, "the ferrata starts at the pace shown");
        Test.assertEqualMessage(f.startPace(), p, "and the pages keep it");
        return true;
    }

    // A second demo climb, after Save or Discard (rewind), starts at 08:22 again, not where the first
    // ended (the review of #199): its first reading's clock within the first tick's guidebook minute.
    (:test)
    function demoSecondClimbStartsAtEightTwentyTwo(logger as Logger) as Boolean {
        var f = new TestFeed(RouteTest.demo(), true, false);
        f.start(:head);
        f.demoMs += DemoInput.LOOP_MS;
        f.tick();
        Test.assertMessage(f.tracker.lastT > Climb.START_CLOCK * 60 + 3600, "the first climb ran on: " + f.tracker.lastT);
        f.end(-1);
        f.discard();
        f.start(:head);
        f.tick();
        Test.assertMessage(f.tracker.lastT - Climb.START_CLOCK * 60 < 60, "the second from 08:22: " + f.tracker.lastT);
        Test.assertMessage(f.tracker.state().clock() < Climb.START_CLOCK + 1, "its clock " + f.tracker.state().clock());
        return true;
    }

    // Between points with coordinates the position is interpolated by distance; before the first and
    // past the last it is theirs.
    (:test)
    function demoInputInterpolatesPosition(logger as Logger) as Boolean {
        var r = RouteTest.made([[100, 100], [100, 100]]);
        r.points[0]["lat"] = 46.0;
        r.points[0]["lon"] = 7.0;
        r.points.add({"kind" => "landmark", "at" => 100, "alt" => 1100, "name" => "Mid",
            "lat" => 46.01, "lon" => 7.02});
        var input = new DemoInput(r);
        var p = input.positionAt(50.0);
        Test.assertMessage(p != null && near(p[0], 46.005, 1e-4) && near(p[1], 7.01, 1e-4), "half way " + p);
        p = input.positionAt(150.0);
        Test.assertMessage(p != null && near(p[0], 46.01, 1e-4) && near(p[1], 7.02, 1e-4), "past the last " + p);
        p = input.positionAt(0.0);
        Test.assertMessage(p != null && near(p[0], 46.0, 1e-4), "at the first " + p);
        return true;
    }

    // The sensor input's time is seconds since local midnight (the watch's clock, not UTC), moving with
    // the caller's clock. Not in Ferrata Demo, which has no sensor input (#140).
    (:test, :nodemo)
    function sensorInputCountsFromMidnight(logger as Logger) as Boolean {
        var input = new SensorInput();
        var before = clockSeconds();
        var a = input.read(5000);
        var after = clockSeconds();
        var b = input.read(65000);
        input.stop();
        // Across midnight the two clock readings straddle it: then either side will do.
        var ok = before <= after ? a.t >= before && a.t <= after : a.t >= before || a.t <= after;
        Test.assertMessage(ok, "t " + a.t + ", local clock " + before + " to " + after);
        Test.assertEqualMessage(b.t - a.t, 60, "a minute on");
        return true;
    }

    function clockSeconds() as Number {
        var c = System.getClockTime();
        return c.hour * 3600 + c.min * 60 + c.sec;
    }

    // A GPS fix is a position only while it is recent: 30 s at most (from the review of #91), and of
    // usable accuracy or better. Not in Ferrata Demo, which has no sensor input (#140).
    (:test, :nodemo)
    function staleFixIsNoPosition(logger as Logger) as Boolean {
        var input = new SensorInput();
        input.stop();
        var fix = new Position.Info();
        fix.position = new Position.Location({:latitude => 46.0, :longitude => 7.0, :format => :degrees});
        fix.accuracy = Position.QUALITY_GOOD;
        fix.when = new Time.Moment(1000000);
        var p = input.positionOf(fix, 1000010);
        Test.assertMessage(p != null && near(p[0], 46.0, 1e-4) && near(p[1], 7.0, 1e-4), "10 s old: " + p);
        Test.assertMessage(input.positionOf(fix, 1000030) != null, "30 s old");
        Test.assertMessage(input.positionOf(fix, 1000031) == null, "31 s old");
        // At usable accuracy or better (#113, owner).
        fix.accuracy = Position.QUALITY_USABLE;
        Test.assertMessage(input.positionOf(fix, 1000010) != null, "usable");
        fix.accuracy = Position.QUALITY_POOR;
        Test.assertMessage(input.positionOf(fix, 1000010) == null, "poor");
        fix.accuracy = Position.QUALITY_NOT_AVAILABLE;
        Test.assertMessage(input.positionOf(fix, 1000010) == null, "no quality");
        Test.assertMessage(input.positionOf(null, 1000010) == null, "no fix");
        return true;
    }
}
