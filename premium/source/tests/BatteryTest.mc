using Toybox.Graphics;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// Pages 26 and 27 (#72, design/page-26.md): now, the top and the destination in three rows, each with
// the watch's and the phone's signs coloured by the charge expected then: green above 25 %, orange 10
// to 25 %, red under 10 %; page 27 as durations from now. The watch's charge falls at a starting rate,
// then at one adapted from the climb's readings (Drain); the phone's as the phone app sends it (#81,
// Phone.charge), dim before it does.
// Without the route's destination (#83) its row is dim; the tests set one to check the rest.
module BatteryTest {

    function at(d as Float, pace as Float) as Climb.State { return GradesTest.at(d, pace); }

    // A drain whose last reading is 27 % and whose rate is 12 % an hour: 43 % an hour before, so
    // (START 8 + 16) / (1 + 1).
    function drain() as Drain {
        var dr = new Drain();
        dr.add(0, 43.0);
        dr.add(3600, 27.0);
        return dr;
    }

    function near(a as Float?, b as Float) as Boolean { return a != null && (a - b).abs() < 0.0001; }

    // Whether c is within a percent of the watch's charge read just before (b) and just after (a): the
    // simulator's battery may move between the reads.
    function within(c as Float, b as Float, a as Float) as Boolean {
        var lo = b < a ? b : a, hi = b < a ? a : b;
        return c >= lo - 1 && c <= hi + 1;
    }

    // Pages 26 and 27 follow pages 24 and 25; pages 28 to 31 follow them (NextTest), page 37 the
    // cycle's last.
    (:test)
    function batteryPagesFollowPageTwentyFive(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.BATTERY_PAGE, Pages.DAYLIGHT_PAGE + 2, "page 26 after page 25");
        Test.assertEqualMessage(Pages.pageAt(Pages.BATTERY_PAGE), 25, "page 26 at its place");
        Test.assertEqualMessage(Pages.pageAt(Pages.BATTERY_PAGE + 1), 26, "page 27 after it");
        Test.assertEqualMessage(Pages.COUNT, 38, "38 pages in the cycle (pages 32P to 36, #209, #74, #75)");
        // Their screen-time slots, by page number, 26 and 27, clear of pages 16L to 19L's (38 to 41).
        Test.assertEqualMessage(Pages.pageAt(Pages.BATTERY_PAGE) + 1, 26, "page 26's slot");
        Test.assertMessage(Pages.LEFT + 1 > 27, "pages 16L to 19L's slots after page 27's");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.COUNT - 1, "page 37 the cycle's last");
        return true;
    }

    // The rate: the starting one before any reading and at the first; then the starting rate counted as
    // an hour of readings beside the climb's own: an hour at 12 % an hour gives 10, three hours at it
    // 11; a rise of a percent or more above the lowest reading (a power bank, whether or not back above
    // the first) or a clock gone back starts the count again; a smaller rise does not.
    (:test)
    function theRate(logger as Logger) as Boolean {
        var dr = new Drain();
        Test.assertMessage(near(dr.blend(), Drain.START), "the starting rate before any reading");
        Test.assertMessage(dr.now() == null, "no charge before any reading");
        dr.add(0, null);
        Test.assertMessage(dr.now() == null, "a reading without a charge counts for nothing");
        dr.add(100, 80.0);
        Test.assertMessage(near(dr.blend(), Drain.START), "the starting rate at the first reading");
        dr.add(100 + 3600, 68.0);
        Test.assertMessage(near(dr.blend(), (Drain.START + 12) / 2), "an hour at 12 % an hour: " + dr.blend());
        dr.add(100 + 3 * 3600, 44.0);
        Test.assertMessage(near(dr.blend(), (Drain.START + 36) / 4), "three hours at it: " + dr.blend());
        Test.assertMessage(near(dr.now(), 44.0), "the charge now, the last reading's");
        dr.add(100 + 4 * 3600, 90.0);
        Test.assertMessage(near(dr.blend(), Drain.START), "charged: counted again from there");
        dr.add(100 + 5 * 3600, 84.0);
        Test.assertMessage(near(dr.blend(), (Drain.START + 6) / 2), "an hour on from the charge: " + dr.blend());
        dr.add(50, 83.0);
        Test.assertMessage(near(dr.blend(), Drain.START), "the clock gone back: counted again");
        // A power bank that brings the charge up but not back to the first reading: 90 at the start, 50
        // three hours on, charged to 70, 60 an hour later: counted from 70, (8 + 10) / 2, not from 90.
        dr = new Drain();
        dr.add(0, 90.0);
        dr.add(3 * 3600, 50.0);
        Test.assertMessage(near(dr.blend(), (Drain.START + 40) / 4), "three hours from 90 to 50: " + dr.blend());
        dr.add(3 * 3600 + 60, 70.0);
        dr.add(4 * 3600 + 60, 60.0);
        Test.assertMessage(near(dr.blend(), (Drain.START + 10) / 2), "charged below the first reading: counted again, " + dr.blend());
        // A rise of less than RISE (the readings' jitter) is no charge: the count goes on.
        dr = new Drain();
        dr.add(0, 80.0);
        dr.add(1800, 75.0);
        dr.add(1860, 75.5);
        Test.assertEqualMessage(dr.t0 as Number, 0, "a jitter of half a percent: no new count");
        Test.assertMessage(dr.blend() > 0, "and the rate above 0");
        Test.assertMessage(Drain.START >= 4.0 && Drain.START <= 12.0, "a starting rate within Garmin's GPS figures");
        return true;
    }

    // The replay build's readings run 60 times faster than the battery falls: its rate holds at START.
    (:test, :replay)
    function theReplaysRate(logger as Logger) as Boolean {
        var dr = new Drain();
        dr.add(0, 80.0);
        dr.add(3600, 40.0);
        Test.assertMessage(near(dr.rate(), Drain.START), "the starting rate in the replay build");
        return true;
    }

    // The colours: green above 25 %, the call sign's orange from 10 to 25 %, red under 10 %; on MIP the
    // palette's (55FF55, FFAA00, FF0000), off MIP the mock's exactly.
    (:test)
    function theColours(logger as Logger) as Boolean {
        Test.assertEqualMessage(Numbers.chargeColour(25.01), 0x3fd77f, "above 25: green");
        Test.assertEqualMessage(Numbers.chargeColour(25.0), 0xff8c1a, "25: orange");
        Test.assertEqualMessage(Numbers.chargeColour(10.0), 0xff8c1a, "10: orange");
        Test.assertEqualMessage(Numbers.chargeColour(9.99), 0xff4b4b, "under 10: red");
        Test.assertEqualMessage(Numbers.chargeColour(-20.0), 0xff4b4b, "below empty: red");
        var cs = [Numbers.chargeColour(50.0), Numbers.chargeColour(20.0), Numbers.chargeColour(5.0)] as Array<Number>;
        var own = [0x3fd77f, 0xff8c1a, 0xff4b4b] as Array<Number>, mip = [0x55ff55, 0xffaa00, 0xff0000] as Array<Number>;
        var d = PagesTest.draw();
        Palette.use(PaletteTest.mip());
        var got = [] as Array<Number>;
        for (var i = 0; i < 3; i++) { got.add(Palette.mapped(cs[i])); }
        var dim = d.dimmed(Pages.DIM, Numbers.NONE_DIM, 1);
        Palette.use({} as Dictionary);
        var off = [] as Array<Number>;
        for (var i = 0; i < 3; i++) { off.add(Palette.mapped(cs[i])); }
        PaletteTest.restore();
        for (var i = 0; i < 3; i++) {
            Test.assertEqualMessage(got[i], mip[i], "charge colour " + i + " on MIP");
            Test.assertEqualMessage(off[i], own[i], "charge colour " + i + " off MIP");
        }
        Test.assertEqualMessage(dim, 0x555555, "dim on MIP");
        return true;
    }

    // The charges expected: from a charge at a time, falling at a rate, at each row's time; none where
    // the time is not known; higher before the charge's time.
    (:test)
    function theProjection(logger as Logger) as Boolean {
        var c = Numbers.project([600.0, 660.0, null] as Array<Float?>, 50.0, 630.0, 10.0);
        Test.assertMessage(near(c[0], 55.0), "half an hour before: 55");
        Test.assertMessage(near(c[1], 45.0), "half an hour after: 45");
        Test.assertMessage(c[2] == null, "the destination not known");
        return true;
    }

    // Ferrata: the watch's charge now, the tracker's last reading, at the drain's rate; the phone's
    // none without the phone app's battery; with no drain (no tracker), the watch's own now at the
    // starting rate.
    (:test, :nodemo, :noreplay)
    function theAppsCharges(logger as Logger) as Boolean {
        MarginTest.none();
        Phone.reset();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [40.0, 1400.0];
        Numbers.drain = drain();
        var st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1240.0, 25), t = Numbers.times(st), ch = Numbers.charges(st, t);
        // Started at 20:40: the top at 21:30, the ride at 22:10.
        Test.assertMessage(near(ch[0][0], 27.0), "now: 27");
        Test.assertMessage(near(ch[0][1], 17.0), "the top, 50 minutes on at 12 % an hour: 17");
        Test.assertMessage(near(ch[0][2], 9.0), "the ride, 90 minutes on: 9");
        for (var i = 0; i < 3; i++) { Test.assertMessage(ch[1][i] == null, "row " + i + ": no phone"); }
        Numbers.drain = null;
        var before = Drain.charge() as Float;
        ch = Numbers.charges(st, t);
        var after = Drain.charge() as Float, own = ch[0][0];
        Test.assertMessage(own != null && within(own, before, after), "no tracker: the watch's own now, " + own);
        Test.assertMessage(own != null && near(ch[0][1], own - Drain.START * 50 / 60), "at the starting rate");
        MarginTest.none();
        return true;
    }

    // Ferrata with the phone app's battery (#81): the phone's charge from the time it came, at the
    // rate the app sent; 50 % ten minutes ago at 6 % an hour: 49 now, 44 at the top 50 minutes on, 40
    // at the ride 90 minutes on, all green; 20 % at 12 % an hour: 18 now (orange), 8 at the top (red).
    // Each row's phone in its colour; dim from the frame the phone disconnects, before the minute's
    // Phone.due.
    (:test, :nodemo, :noreplay)
    function theAppsPhone(logger as Logger) as Boolean {
        MarginTest.none();
        Phone.reset();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [40.0, 1400.0];
        Numbers.drain = drain();
        Numbers.phoneConnected = true;
        var st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1240.0, 25), t = Numbers.times(st);
        Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 6.0}, System.getTimer() - 600000);
        var ch = Numbers.charges(st, t);
        Test.assertMessage(close(ch[1][0], 49.0), "the phone now: 49, " + ch[1][0]);
        Test.assertMessage(close(ch[1][1], 44.0), "at the top: 44, " + ch[1][1]);
        Test.assertMessage(close(ch[1][2], 40.0), "at the ride: 40, " + ch[1][2]);
        Test.assertMessage(near(ch[0][0], 27.0), "the watch's as before");
        var r = Numbers.batteryCells(PagesTest.draw(), t, ch, false);
        for (var i = 0; i < 3; i++) { Test.assertEqualMessage(r[i][5] as Number, Widgets.GREEN, "row " + i + ": the phone green"); }
        Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 18, "rate" => 12.0}, System.getTimer());
        ch = Numbers.charges(st, t);
        r = Numbers.batteryCells(PagesTest.draw(), t, ch, false);
        Test.assertMessage(close(ch[1][0], 18.0) && close(ch[1][1], 8.0), "18 now, 8 at the top");
        Test.assertEqualMessage(r[0][5] as Number, Numbers.SOS, "the phone orange now");
        Test.assertEqualMessage(r[1][5] as Number, Widgets.RED, "red at the top");
        Numbers.phoneConnected = false;
        ch = Numbers.charges(st, t);
        r = Numbers.batteryCells(PagesTest.draw(), t, ch, false);
        for (var i = 0; i < 3; i++) {
            Test.assertMessage(ch[1][i] == null, "row " + i + ": disconnected, no phone");
            Test.assertEqualMessage(r[i][5] as Number, 0x4a5050, "row " + i + ": the phone dim");
        }
        Numbers.phoneConnected = null;
        Phone.reset();
        MarginTest.none();
        return true;
    }

    // Within a hundredth of a percent: the timer moves between taking the phone's battery and reading it.
    function close(a as Float?, b as Float) as Boolean { return a != null && (a - b).abs() < 0.01; }

    // Ferrata Demo: the mock's example charges, the watch 80 % and the phone 60 % at the head, each
    // falling 7 % an hour: at the head every sign green; eight hours on the watch at 24 % (orange) and
    // the phone at 4 % (red). On the approach the head is ahead, so the charges now read higher.
    (:test, :demo)
    function theDemosCharges(logger as Logger) as Boolean {
        MarginTest.none();
        Numbers.useDestination(RouteTest.demo());
        Climb.use(RouteTest.demo(), :ferrata);
        var head = Climb.START_CLOCK.toFloat();
        var st = Climb.State.placed(0.0, 0.0, 0.0, Climb.PACE, head, 25), t = Numbers.times(st), ch = Numbers.charges(st, t);
        Test.assertMessage(near(ch[0][0], 80.0) && near(ch[1][0], 60.0), "at the head: 80 and 60");
        Test.assertMessage(near(ch[0][2], 80.0 - 7 * ((t[Numbers.T_DEST] as Float) - head) / 60), "the ride, at 7 % an hour");
        var r = Numbers.batteryCells(PagesTest.draw(), t, ch, false);
        for (var i = 0; i < 3; i++) {
            Test.assertEqualMessage(r[i][4] as Number, Widgets.GREEN, "row " + i + ": the watch green at the head");
            Test.assertEqualMessage(r[i][5] as Number, Widgets.GREEN, "row " + i + ": the phone green at the head");
        }
        st = Climb.State.placed(0.0, 0.0, 480.0, Climb.PACE, head, 25);
        t = Numbers.times(st);
        ch = Numbers.charges(st, t);
        Test.assertMessage(near(ch[0][0], 24.0) && near(ch[1][0], 4.0), "eight hours on: 24 and 4");
        r = Numbers.batteryCells(PagesTest.draw(), t, ch, false);
        Test.assertEqualMessage(r[0][4] as Number, Numbers.SOS, "the watch orange");
        Test.assertEqualMessage(r[0][5] as Number, Widgets.RED, "the phone red");
        Climb.use(RouteTest.demo(), :approach);
        st = Climb.State.placed(0.0, 0.0, 0.0, Climb.PACE, head, 25);
        ch = Numbers.charges(st, Numbers.times(st));
        Test.assertMessage((ch[0][0] as Float) > 80.0 && (ch[1][0] as Float) > 60.0, "before the head: higher");
        MarginTest.none();
        return true;
    }

    // The rows: the signs and times as pages 24 and 25's; the devices by their charges; without a
    // destination its row dim (#4a5050 the signs, both devices too, #7f8a8a the dashes); the phone dim
    // where its charge is not known.
    (:test)
    function theCells(logger as Logger) as Boolean {
        MarginTest.none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [40.0, 1400.0];
        var d = PagesTest.draw(), st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1240.0, 25), t = Numbers.times(st);
        var ch = [[30.0, 20.0, 5.0], [null, null, null]] as Array<Array<Float?> >;
        var r = Numbers.batteryCells(d, t, ch, false);
        var signs = [Widgets.GREEN, Widgets.WARNING, Widgets.REST] as Array<Number>;
        var watch = [0x3fd77f, 0xff8c1a, 0xff4b4b] as Array<Number>;
        var times = ["20:40", "21:30", "22:10"] as Array<String>;
        for (var i = 0; i < 3; i++) {
            Test.assertEqualMessage(r[i][1] as Number, signs[i], "row " + i + "'s sign");
            Test.assertEqualMessage(r[i][2] as String, times[i], "row " + i + "'s time");
            Test.assertEqualMessage(r[i][3] as Number, Numbers.WHITE, "row " + i + "'s time white");
            Test.assertEqualMessage(r[i][4] as Number, watch[i], "row " + i + "'s watch");
            Test.assertEqualMessage(r[i][5] as Number, 0x4a5050, "row " + i + "'s phone dim");
        }
        r = Numbers.batteryCells(d, t, ch, true);
        Test.assertEqualMessage(r[0][0] as Symbol, :watch, "page 27: now a stopwatch");
        Test.assertEqualMessage(r[1][2] as String, "0:50", "page 27: the top in 0:50");
        Numbers.destination = null;
        t = Numbers.times(st);
        r = Numbers.batteryCells(d, t, [[30.0, 20.0, null], [null, null, null]] as Array<Array<Float?> >, false);
        Test.assertEqualMessage(r[2][1] as Number, 0x4a5050, "the ride dim");
        Test.assertEqualMessage(r[2][2] as String, Numbers.DASHES, "dashes for its time");
        Test.assertEqualMessage(r[2][3] as Number, 0x7f8a8a, "its dashes dim");
        Test.assertEqualMessage(r[2][4] as Number, 0x4a5050, "its watch dim");
        MarginTest.none();
        return true;
    }

    // Pages 26 and 27 share one size, 52 px at 416, on every bundled part, with durations of ten hours
    // or more too: only page 27's time column widens.
    (:test)
    function bothPagesAtFiftyTwo(logger as Logger) as Boolean {
        var ps = GradesTest.parts();
        for (var p = 0; p < ps.size(); p++) {
            MarginTest.none();
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var t = Numbers.times(at(0.0, 1.0));
            Test.assertEqualMessage(Numbers.batteryLayout(t, false)[0], Numbers.F52, "part " + p + ": page 26 at 52");
            Test.assertEqualMessage(Numbers.batteryLayout(t, true)[0], Numbers.F52, "part " + p + ": page 27 at 52");
            Test.assertEqualMessage(Numbers.batteryLayout(t, false)[1].toNumber(), 2, "part " + p + ": page 26 hh:mm");
        }
        MarginTest.none();
        Climb.use(GradesTest.daubenhorn(), :approach);
        var L = Numbers.batteryLayout(Numbers.times(at(0.0, 1.7)), true);
        Test.assertEqualMessage(L[1].toNumber(), 2, "over ten hours to the top");
        Test.assertEqualMessage(L[0], Numbers.F52, "still 52");
        MarginTest.none();
        return true;
    }

    // What batteryPage draws for page 26 (page 27, intervals) at state st, recorded: everything 6 % of
    // the width clear of the edge (Numbers.FIT_R), to half a pixel; every time right-aligned at the
    // time's column and in its row's colour; the row signs left of the times in their colour (or black,
    // their cut-outs); the watch and the phone right of them, each within its box on its column, in its
    // colour (the phone's screen and keys black).
    // Returns what should hold still, by row: the time's right edge and baseline, the row sign's centre
    // across and the two devices' boxes.
    function drawn(d as NextTest.RecDraw, st as Climb.State, intervals as Boolean, where as String) as Array<Float> {
        var t = Numbers.times(st), want = Numbers.batteryCells(d, t, Numbers.charges(st, t), intervals);
        d.reset();
        Numbers.batteryPage(d, st, intervals);
        var L = Numbers.cache[Numbers.BATTERY_KEY + (intervals ? 1 : 0)] as Array<Float>;
        var G = Numbers.batteryGeometry(d, L, intervals), eps = 0.5 / d.w, fs = G[0], dev = G[7];
        var rowsOf = [0.0, 0.0, 0.0, G[2], 0.0, 0.0, 0.0, 0.0, G[8]] as Array<Float>;
        var vals = new Array<Array<Float>?>[3], signs = new Array<Array<Float>?>[3];
        var devs = [new Array<Array<Float>?>[3], new Array<Array<Float>?>[3]] as Array<Array<Array<Float>?> >;
        for (var i = 0; i < d.texts.size(); i++) {
            var b = d.texts[i], r = MarginTest.row(rowsOf, b[3], 0.0);
            Test.assertMessage(NumbersTest.boxClear(d, b, Numbers.FIT_R), where + ": " + d.strs[i] + " clear of the edge");
            Test.assertMessage(b[2] <= G[4] + eps, where + ": " + d.strs[i] + " within the time's column");
            if (d.justs[i] == Graphics.TEXT_JUSTIFY_RIGHT && !d.strs[i].equals(":")) {
                Test.assertMessage((b[2] - G[4]).abs() <= eps, where + ": " + d.strs[i] + " at the column's right");
            }
            Test.assertEqualMessage(d.cols[i], want[r][3] as Number, where + ": " + d.strs[i] + "'s colour");
            vals[r] = vals[r] == null ? b : NextTest.union(vals[r] as Array<Float>, b);
        }
        for (var i = 0; i < d.shapes.size(); i++) {
            var s = d.shapes[i], sc = d.shapeCols[i], cx = (s[0] + s[2]) / 2;
            Test.assertMessage(NumbersTest.boxClear(d, s, Numbers.FIT_R), where + ": shape " + i + " clear of the edge");
            var r = MarginTest.row(rowsOf, (s[1] + s[3]) / 2, Numbers.MARGIN_MID * fs);
            if (cx > G[4]) {
                var k = cx < (G[5] + G[6]) / 2 ? 0 : 1, x = G[5 + k], mid = G[8] + r * G[2] - Numbers.MARGIN_MID * fs;
                Test.assertMessage(sc == (want[r][4 + k] as Number) || k == 1 && sc == Graphics.COLOR_BLACK,
                    where + ", row " + r + ": the " + (k == 0 ? "watch" : "phone") + "'s colour " + sc);
                Test.assertMessage(s[0] >= x - dev / 2 - eps && s[2] <= x + dev / 2 + eps && s[1] >= mid - dev / 2 - eps
                    && s[3] <= mid + dev / 2 + eps, where + ", row " + r + ": the " + (k == 0 ? "watch" : "phone") + " in its box");
                devs[k][r] = devs[k][r] == null ? s : NextTest.union(devs[k][r] as Array<Float>, s);
            } else {
                Test.assertMessage(sc == (want[r][1] as Number) || sc == Graphics.COLOR_BLACK, where + ", row " + r + ": a sign's colour " + sc);
                signs[r] = signs[r] == null ? s : NextTest.union(signs[r] as Array<Float>, s);
            }
        }
        var pos = [] as Array<Float>;
        for (var r = 0; r < 3; r++) {
            var s = signs[r], v = vals[r], w = devs[0][r], p = devs[1][r];
            Test.assertMessage(s != null && v != null && w != null && p != null, where + ", row " + r + ": a sign, a time, a watch and a phone");
            if (s == null || v == null || w == null || p == null) { continue; }
            Test.assertMessage(s[2] <= v[0] + eps, where + ", row " + r + ": the sign before its time");
            Test.assertMessage(v[2] <= w[0] + eps && w[2] <= p[0] + eps, where + ", row " + r + ": the time, the watch, the phone");
            pos.addAll([v[2], v[3], (s[0] + s[2]) / 2] as Array<Float>);
            pos.addAll(w);
            pos.addAll(p);
        }
        return pos;
    }

    // On the demo's ferrata and the Daubenhorn's approach, pages 26 and 27, without a destination and
    // with one: what is drawn fits, keeps to its columns and is in its colours (drawn), and holds still
    // through the part but for page 27's column widening past ten hours.
    (:test, :noreplay)
    function pagesFitAndHoldStill(logger as Logger) as Boolean {
        var d = NextTest.recorder(), ps = [[RouteTest.demo(), :ferrata], [GradesTest.daubenhorn(), :approach]] as Array<Array>;
        Numbers.drain = drain();
        for (var p = 0; p < ps.size(); p++) {
            for (var k = 0; k < 4; k++) {
                var intervals = k % 2 == 1, known = k >= 2, where = "part " + p + ", page " + (intervals ? 27 : 26) + (known ? ", known" : "");
                MarginTest.none();
                Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                if (known) { Numbers.destination = [60.0, 1200.0]; }
                var sts = MarginTest.someStates(), first = null as Array<Float>?, was = -1.0;
                for (var s = 0; s < sts.size(); s++) {
                    var pos = drawn(d, sts[s], intervals, where + " at state " + s);
                    var L = Numbers.cache[Numbers.BATTERY_KEY + (intervals ? 1 : 0)] as Array<Float>;
                    Test.assertEqualMessage(L[0], Numbers.F52, where + " at state " + s + ": at 52");
                    if (L[1] != was) { first = null; was = L[1]; }
                    if (first == null) { first = pos; }
                    for (var i = 0; i < pos.size() && i < first.size(); i++) {
                        Test.assertMessage((pos[i] - first[i]).abs() < 0.0001, where + " at state " + s + ": position " + i + " moved");
                    }
                }
            }
        }
        Numbers.drain = null;
        MarginTest.none();
        return true;
    }

    // A fixed evening drawn, its colours written out (not taken from the page's own functions): from
    // 20:40 on the dip, the top at 21:30 and the ride at 22:10, the watch at 27 % falling 12 % an hour
    // (17 % at the top, 9 % at the ride). Page 26: a green clock, a yellow summit, a blue cable car;
    // white times; the watch green, orange, red; the phone dim on every row. Page 27 without a
    // destination: its row #4a5050 and #7f8a8a, its watch dim too.
    (:test, :nodemo, :noreplay)
    function aFixedEvening(logger as Logger) as Boolean {
        MarginTest.none();
        Palette.use({} as Dictionary);
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [40.0, 1400.0];
        Numbers.drain = drain();
        var d = NextTest.recorder(), st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1240.0, 25), dim = 0x4a5050;
        var ok = evening(d, st, false, ["20:40", "21:30", "22:10"] as Array<String>, [0xffffff, 0xffffff, 0xffffff] as Array<Number>,
            [0x3fd77f, 0xffd60a, 0x3a86ff] as Array<Number>, [0x3fd77f, 0xff8c1a, 0xff4b4b] as Array<Number>);
        Numbers.destination = null;
        ok = ok && evening(d, st, true, ["0:00", "0:50", "–:––"] as Array<String>, [0xffffff, 0xffffff, 0x7f8a8a] as Array<Number>,
            [0x3fd77f, 0xffd60a, dim] as Array<Number>, [0x3fd77f, 0xff8c1a, dim] as Array<Number>);
        Numbers.drain = null;
        PaletteTest.restore();
        MarginTest.none();
        return ok;
    }

    // Draws page 26 (page 27, intervals) at st and checks each row: its text, in texts' colours, its
    // sign's shapes in signs' colours (or black, the cut-outs), its watch's in watches' colours, its
    // phone's dim (or black, its screen and keys).
    function evening(d as NextTest.RecDraw, st as Climb.State, intervals as Boolean, texts as Array<String>,
            textCols as Array<Number>, signCols as Array<Number>, watches as Array<Number>) as Boolean {
        d.reset();
        Numbers.batteryPage(d, st, intervals);
        var G = Numbers.batteryGeometry(d, Numbers.cache[Numbers.BATTERY_KEY + (intervals ? 1 : 0)] as Array<Float>, intervals);
        var rowsOf = [0.0, 0.0, 0.0, G[2], 0.0, 0.0, 0.0, 0.0, G[8]] as Array<Float>, where = "page " + (intervals ? 27 : 26);
        var said = ["", "", ""] as Array<String>;
        for (var i = 0; i < d.texts.size(); i++) {
            var r = MarginTest.row(rowsOf, d.texts[i][3], 0.0);
            Test.assertEqualMessage(d.cols[i], textCols[r], where + ", row " + r + ": " + d.strs[i] + "'s colour");
            said[r] = said[r] + d.strs[i];
        }
        var seen = [[false, false, false], [false, false, false]] as Array<Array<Boolean> >;
        for (var i = 0; i < d.shapes.size(); i++) {
            var b = d.shapes[i], c = d.shapeCols[i], cx = (b[0] + b[2]) / 2, r = MarginTest.row(rowsOf, (b[1] + b[3]) / 2, Numbers.MARGIN_MID * G[0]);
            if (cx > G[4] && cx < (G[5] + G[6]) / 2) {
                Test.assertEqualMessage(c, watches[r], where + ", row " + r + ": the watch's colour");
                seen[0][r] = true;
            } else if (cx > G[4]) {
                Test.assertMessage(c == 0x4a5050 || c == Graphics.COLOR_BLACK, where + ", row " + r + ": the phone dim, not " + c);
                if (c == 0x4a5050) { seen[1][r] = true; }
            } else {
                Test.assertMessage(c == signCols[r] || c == Graphics.COLOR_BLACK, where + ", row " + r + ": the sign's colour " + c);
            }
        }
        for (var r = 0; r < 3; r++) {
            // The dashes are drawn a character at a time: the colon, then the dashes.
            if (!texts[r].equals("–:––")) { Test.assertEqualMessage(said[r], texts[r], where + ", row " + r + "'s time"); }
            Test.assertMessage(seen[0][r] && seen[1][r], where + ", row " + r + ": a watch and a phone");
        }
        return true;
    }

    // Codex on #204: the lowest reading is kept for a resume, so a watch charged while the app was
    // stopped (90 % at the first reading, 20 % at the last, 70 % at the resume) starts the count again
    // at the starting rate rather than reading as a slow discharge (20 points in 3.5 hours: 5.6 % an
    // hour). The lowest is dropped with the pair when out of range (above the first, below 0); a climb
    // kept without it (an older build) takes the first reading's.
    (:test)
    function aChargeWhileStoppedCountsAgain(logger as Logger) as Boolean {
        var t = TrackerTest.climbing(0);
        t.update(new Reading(1290.0, null, null, 120));
        // The readings as they were when the app stopped (the simulator's own battery set aside).
        t.drain.t0 = 60;
        t.drain.c0 = 90.0;
        t.drain.lo = 20.0;
        var k = t.toDict();
        Test.assertMessage(near(k["blo"] as Float, 20.0), "the lowest kept");
        var u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(near(u.drain.lo, 20.0), "and restored");
        u.drain.add(120 + 3 * 3600, 70.0);
        Test.assertEqualMessage(u.drain.t0 as Number, 120 + 3 * 3600, "charged while stopped: counted again");
        Test.assertMessage(near(u.drain.blend(), Drain.START), "at the starting rate, not " + u.drain.blend());
        k["blo"] = 95.0;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(u.drain.t0 == null, "a lowest above the first: all three dropped");
        k["blo"] = -1.0;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(u.drain.t0 == null, "a lowest below 0: all three dropped");
        k.remove("blo");
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(u.drain.t0 != null && near(u.drain.lo, 90.0), "kept without it: the first reading's");
        return true;
    }

    // The tracker adds the watch's charge at every reading, whatever screen is shown, while paused and
    // on the approach too; a resume keeps the first reading counted, so the rate goes on from the
    // climb's readings, unless what was kept is out of range (a charge outside 0 to 100, a time after
    // the last reading) or missing (a climb kept by an older build), when the count starts at the next
    // reading; a new climb, a new tracker, counts from its own first.
    (:test)
    function theTrackerReadsTheBattery(logger as Logger) as Boolean {
        var t = TrackerTest.climbing(0);
        Test.assertMessage(t.drain.now() == null, "none before a reading");
        var before = Drain.charge() as Float;
        t.update(new Reading(1290.0, null, null, 60));
        var after = Drain.charge() as Float, c = t.drain.now();
        Test.assertMessage(c != null && within(c, before, after), "the watch's charge at the reading: " + c);
        Test.assertEqualMessage(t.drain.t0 as Number, 60, "counted from the first reading");
        t.update(new Reading(1290.0, null, null, 120));
        Test.assertEqualMessage(t.drain.t1, 120, "and the next");
        t.pause(new Reading(1290.0, null, null, 180));
        t.update(new Reading(1290.0, null, null, 240));
        Test.assertEqualMessage(t.drain.t1, 240, "paused, the readings go on");
        t.drain.c0 = 95.0;
        var k = t.toDict();
        var u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertEqualMessage(u.drain.t0 as Number, 60, "the first reading kept for a resume");
        Test.assertMessage(near(u.drain.c0, 95.0), "and its charge");
        k["bc0"] = 150.0;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(u.drain.t0 == null, "a charge above 100 dropped");
        k["bc0"] = 95.0;
        k["bt0"] = 99999.0;
        u = Tracker.fromDict(t.route, new Kept(k)) as Tracker;
        Test.assertMessage(u.drain.t0 == null, "a time after the last reading dropped");
        k.remove("bt0");
        k.remove("bc0");
        var v = Tracker.fromDict(t.route, new Kept(k));
        Test.assertMessage(v != null && v.drain.t0 == null, "a climb kept without them resumes, no count");
        if (v == null) { return false; }
        v.update(new Reading(1290.0, null, null, 300));
        Test.assertEqualMessage(v.drain.t0 as Number, 300, "counted from its next reading");
        var a = new Tracker(RouteTest.demo());
        a.start(:approachPoint, new Reading(1265.0, null, null, 0));
        a.update(new Reading(1265.0, null, null, 60));
        Test.assertMessage(a.drain.now() != null && a.drain.t1 == 60, "on the approach too");
        Test.assertMessage(new Tracker(RouteTest.demo()).drain.now() == null, "a new climb: none");
        return true;
    }
}
