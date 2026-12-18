using Toybox.Graphics;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// Pages 22 and 23 (#70, design/page-22.md): the margin to the last cable car or bus, a table of two
// columns and three rows: now and the arrival at the destination, the top and the last departure, the
// hint and the margin; page 23 as durations from now. The times ahead (Numbers.times) are the model
// pages 24 to 27 share. Without the route's destination (#83, not in 0.2.0) the arrival, the last
// departure, the hint and the margin are drawn dim; the tests set a destination to check the rest.
module MarginTest {

    function at(d as Float, pace as Float) as Climb.State { return GradesTest.at(d, pace); }

    // No destination (a route without one), no emergency number, no tracker's rest of the approach, and
    // the layouts worked out again.
    function none() as Void {
        Numbers.useDestination(null);
        Numbers.toHead = null;
        Numbers.forget();
    }

    function name(k as Symbol?) as String {
        if (k == null) { return "-"; }
        var ks = [:clock, :watch, :summit, :cable, :bus, :car, :phone, :walker, :runner] as Array<Symbol>;
        var ns = ["clock", "watch", "summit", "cable", "bus", "car", "phone", "walker", "runner"] as Array<String>;
        for (var i = 0; i < ks.size(); i++) { if (ks[i] == k) { return ns[i]; } }
        return "?";
    }

    // Page 22's cells (page 23's, intervals) at state st as text, "{sign} {text}" each, row by row, left
    // then right, "-" for no sign.
    function cells(st as Climb.State, intervals as Boolean) as String {
        var c = Numbers.marginCells(PagesTest.draw(), Numbers.times(st), intervals), s = "";
        for (var i = 0; i < c.size(); i++) {
            var t = c[i][2] as String;
            s += (i > 0 ? ", " : "") + name(c[i][0] as Symbol?) + (t.length() > 0 ? " " + t : "");
        }
        return s;
    }

    function near(a as Float?, b as Float, what as String) as Void {
        Test.assertMessage(a != null && (a - b).abs() < 0.001, what + ": " + a + ", not " + b);
    }

    // Pages 22 and 23 follow page 21; pages 24 and 25 follow them (DaylightTest).
    (:test)
    function marginPagesFollowPageTwentyOne(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.MARGIN_PAGE, Pages.ASCENT_GRADES_PAGE + 1, "page 22 after page 21");
        Test.assertEqualMessage(Pages.pageAt(Pages.MARGIN_PAGE), 21, "page 22 at its place");
        Test.assertEqualMessage(Pages.pageAt(Pages.MARGIN_PAGE + 1), 22, "page 23 after it");
        return true;
    }

    // The times ahead: now the part's clock, the top now and what is left at the climber's pace; on the
    // approach (#90) now before the head and the top after the rest of the approach and the whole
    // ferrata, by the tracker's rest of the approach where it gives one; no destination without one.
    (:test)
    function theTimesAhead(logger as Logger) as Boolean {
        none();
        // The dip: 50 guidebook minutes, 31.67 of them done 200 m along (10 m into S3's 60).
        Climb.use(DescentTest.dipRoute(), :ferrata);
        var t = Numbers.times(at(0.0, 1.0));
        near(t[Numbers.T_NOW], 480.0, "now at the head");
        near(t[Numbers.T_TOP], 530.0, "the top");
        Test.assertMessage(t[Numbers.T_DEST] == null, "no destination");
        near(t[Numbers.T_REST], 0.0, "no approach on the ferrata");
        t = Numbers.times(at(200.0, 1.0));
        near(t[Numbers.T_NOW], 480.0 + 30.0 + 10.0 / 6.0, "now 200 m on");
        near(t[Numbers.T_TOP], 530.0, "the top at the guidebook's pace");
        near(Numbers.times(at(0.0, 1.5))[Numbers.T_TOP], 555.0, "the top at 1.5");
        // The Daubenhorn's approach: 40 minutes, then 330 on the ferrata.
        Climb.use(GradesTest.daubenhorn(), :approach);
        t = Numbers.times(at(0.0, 1.0));
        near(t[Numbers.T_NOW], 480.0, "now, before the head");
        near(t[Numbers.T_TOP], 850.0, "the top after the approach and the ferrata");
        near(t[Numbers.T_REST], 40.0, "the rest of the approach");
        near(Numbers.times(at(0.0, 1.2))[Numbers.T_TOP], 924.0, "at 1.2");
        Numbers.toHead = [1000.0, 30.0];
        t = Numbers.times(at(0.0, 1.2));
        near(t[Numbers.T_TOP], 906.0, "by the tracker's rest of the approach");
        near(t[Numbers.T_REST], 30.0, "the tracker's");
        none();
        return true;
    }

    // The times of day as a clock shows them: cut to the minute (8:00:40 is 8:00), past midnight from
    // 0:00, before it from 23:59 back; a departure as a time of day put on times' base nearest the
    // arrival, so the margin holds across midnight; durations and the margin from the minutes shown,
    // so they agree with the times beside them.
    (:test)
    function aClockAndMidnight(logger as Logger) as Boolean {
        Test.assertEqualMessage(Numbers.clk(480.7), "8:00", "8:00:42");
        Test.assertEqualMessage(Numbers.clk(1500.0), "1:00", "past midnight");
        Test.assertEqualMessage(Numbers.clk(-30.0), "23:30", "before midnight");
        near(Numbers.departureNear(30.0, 1430.0), 1470.0, "0:30 after a 23:50 arrival");
        near(Numbers.departureNear(1410.0, 1470.0), 1410.0, "23:30 before a 0:30 arrival");
        near(Numbers.departureNear(1110.0, 600.0), 1110.0, "the same day");
        near(Numbers.margin([0.0, 0.0, 1430.0, 0.0] as Array<Float?>, 30.0), 40.0, "40 minutes across midnight");
        near(Numbers.margin([0.0, 0.0, 1470.0, 0.0] as Array<Float?>, 1410.0), -60.0, "missed across midnight");
        Test.assertMessage(Numbers.margin([0.0, 0.0, 1470.0, 0.0] as Array<Float?>, null) == null, "no departure");
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        // Started at 23:20: the top at 0:10, the ride at 0:30, its last departure at 1:00.
        var st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1400.0, 25);
        Numbers.destination = [20.0, 60.0];
        Test.assertEqualMessage(cells(st, false), "clock 23:20, cable 0:30, summit 0:10, cable 1:00, -, walker 0:30", "page 22 past midnight");
        Test.assertEqualMessage(cells(st, true), "watch 0:00, cable 1:10, summit 0:50, cable 1:40, -, walker 0:30", "page 23 past midnight");
        // Started at 8:00:36, the ride 20.3 minutes after the top: the arrival shown 9:10, the margin
        // from it, 0:50, as page 23's 2:00 less 1:10.
        st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 480.6, 25);
        Numbers.destination = [20.3, 600.0];
        Test.assertEqualMessage(cells(st, false), "clock 8:00, cable 9:10, summit 8:50, cable 10:00, -, walker 0:50", "page 22 to the minute");
        Test.assertEqualMessage(cells(st, true), "watch 0:00, cable 1:10, summit 0:50, cable 2:00, -, walker 0:50", "page 23 agrees");
        none();
        return true;
    }

    // Without a destination (0.2.0): now and the top, the ride's two cells, the hint and the margin dim
    // dashes beside dim signs, the hint "---"; page 23 durations from now, now a stopwatch at 0:00. A
    // dim cell's sign #4a5050 and its text #7f8a8a; now green and the top yellow, their values white.
    (:test)
    function withoutADestination(logger as Logger) as Boolean {
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        var st = at(0.0, 1.0);
        Test.assertEqualMessage(cells(st, false), "clock 8:00, cable –:––, summit 8:50, cable –:––, phone ---, walker –:––", "page 22");
        Test.assertEqualMessage(cells(st, true), "watch 0:00, cable –:––, summit 0:50, cable –:––, phone ---, walker –:––", "page 23");
        var c = Numbers.marginCells(PagesTest.draw(), Numbers.times(st), false);
        Test.assertEqualMessage(c[0][1] as Number, Widgets.GREEN, "now green");
        Test.assertEqualMessage(c[2][1] as Number, Widgets.WARNING, "the top yellow");
        Test.assertEqualMessage(c[0][3] as Number, Numbers.WHITE, "values white");
        var dim = [1, 3, 4, 5] as Array<Number>;
        for (var k = 0; k < dim.size(); k++) {
            Test.assertEqualMessage(c[dim[k]][1] as Number, 0x4a5050, "cell " + dim[k] + "'s sign dim");
            Test.assertEqualMessage(c[dim[k]][3] as Number, 0x7f8a8a, "cell " + dim[k] + "'s text dim");
        }
        // On the approach, now before the head, the top after the approach; the bus where the route
        // has one.
        Climb.use(GradesTest.daubenhorn(), :approach);
        Numbers.ride = :bus;
        Test.assertEqualMessage(cells(at(0.0, 1.0), false), "clock 8:00, bus –:––, summit 14:10, bus –:––, phone ---, walker –:––", "the approach");
        Test.assertEqualMessage(cells(at(0.0, 1.0), true), "watch 0:00, bus –:––, summit 6:10, bus –:––, phone ---, walker –:––", "page 23");
        none();
        return true;
    }

    // With a destination: the arrival the top and the walk, the last departure, the margin in its
    // colour, a walker at 30 to 60 minutes, a runner under 30, none from an hour; once missed 0:00 red,
    // no figure, the hint the orange call sign and the emergency number, or "?".
    (:test)
    function withADestination(logger as Logger) as Boolean {
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        var st = at(0.0, 1.0), d = PagesTest.draw();
        // The top at 8:50, the ride 20 minutes on, at 9:10.
        Numbers.destination = [20.0, 640.0];
        Test.assertEqualMessage(cells(st, false), "clock 8:00, cable 9:10, summit 8:50, cable 10:40, -, - 1:30", "an hour and a half");
        Test.assertEqualMessage(cells(st, true), "watch 0:00, cable 1:10, summit 0:50, cable 2:40, -, - 1:30", "page 23");
        var c = Numbers.marginCells(d, Numbers.times(st), false);
        Test.assertEqualMessage(c[1][1] as Number, Widgets.REST, "the arrival's ride blue");
        Test.assertEqualMessage(c[3][1] as Number, Widgets.RED, "the last departure's red");
        Test.assertEqualMessage(c[5][3] as Number, Widgets.GREEN, "green");
        var want = [[60, "- 1:00", Widgets.GREEN], [59, "walker 0:59", Widgets.WARNING], [30, "walker 0:30", Widgets.WARNING],
            [29, "runner 0:29", Widgets.RED], [0, "runner 0:00", Widgets.RED]] as Array<Array>;
        for (var k = 0; k < want.size(); k++) {
            var m = want[k][0] as Number;
            Numbers.destination = [20.0, 550.0 + m];
            var all = cells(st, false), w = want[k][1] as String;
            Test.assertEqualMessage(all.substring(all.length() - w.length() - 3, all.length()) as String, "-, " + w, "a margin of " + m);
            Test.assertEqualMessage((Numbers.marginCells(d, Numbers.times(st), false)[5][3] as Number), want[k][2] as Number, "its colour at " + m);
        }
        Numbers.destination = [20.0, 540.0];
        Test.assertEqualMessage(cells(st, false), "clock 8:00, cable 9:10, summit 8:50, cable 9:00, phone ?, - 0:00", "missed");
        c = Numbers.marginCells(d, Numbers.times(st), false);
        Test.assertEqualMessage(c[4][1] as Number, Numbers.SOS, "the call sign orange");
        Test.assertEqualMessage(c[4][3] as Number, Numbers.SOS, "and its text");
        Numbers.sos = "112";
        Test.assertEqualMessage(cells(st, true), "watch 0:00, cable 1:10, summit 0:50, cable 1:00, phone 112, - 0:00", "the number, page 23");
        none();
        return true;
    }

    // Pages 22 and 23 share one size, 52 px at 416, on every bundled part and on every screen, with
    // times of day (hh:mm) and with durations of ten hours or more, to the top or to the last departure
    // (owner, 2026-12-01): only the columns widen.
    (:test)
    function bothPagesAtFiftyTwo(logger as Logger) as Boolean {
        var ps = GradesTest.parts();
        for (var p = 0; p < ps.size(); p++) {
            none();
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var t = Numbers.times(at(0.0, 1.0));
            Test.assertEqualMessage(Numbers.marginLayout(t, false)[0], Numbers.F52, "part " + p + ": page 22 at 52");
            Test.assertEqualMessage(Numbers.marginLayout(t, true)[0], Numbers.F52, "part " + p + ": page 23 at 52");
        }
        none();
        Climb.use(GradesTest.daubenhorn(), :approach);
        var L = Numbers.marginLayout(Numbers.times(at(0.0, 1.7)), true);
        Test.assertEqualMessage(L[1].toNumber(), 2, "over ten hours to the top");
        Test.assertEqualMessage(L[0], Numbers.F52, "still 52");
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [20.0, 1140.0];
        L = Numbers.marginLayout(Numbers.times(at(0.0, 1.0)), true);
        Test.assertEqualMessage(L[1].toNumber(), 2, "11 hours to the last departure");
        Test.assertEqualMessage(L[0], Numbers.F52, "52 with the destination");
        none();
        return true;
    }

    // How far from the edge pages 22 and 23 keep: at 52 with hh:mm about 4.5 % of the width (owner,
    // 2026-12-01, as pages 28 to 31), so 4 % (NumbersTest.clear's 0.46), to half a pixel.
    const CLEAR_R = 0.46;

    // What marginPage draws for page 22 (page 23, intervals) at state st, recorded (NextTest.RecDraw),
    // checked on the way: everything 4 % of the width clear of the edge (CLEAR_R); every value
    // within its column, those right-aligned at its right edge, in its cell's colour (marginCells); "?"
    // at 46 above it; in each cell the sign before its value, no further left than its column (the
    // runner a hair, as it leans), in its colour or black (its cut-outs); one dim line, its colour the
    // rule's, between row 2's baseline and row 3's digits. Returns what should hold still, by cell: the
    // values' right edge, their baseline and the sign's centre across, -1 where the cell draws none.
    function drawn(d as NextTest.RecDraw, st as Climb.State, intervals as Boolean, where as String) as Array<Float> {
        var want = Numbers.marginCells(d, Numbers.times(st), intervals);
        d.reset();
        Numbers.marginPage(d, st, intervals);
        var L = Numbers.cache[Numbers.MARGIN_KEY + (intervals ? 1 : 0)] as Array<Float>;
        var G = Numbers.marginGeometry(d, L, intervals), eps = 0.5 / d.w, fs = G[0], p = G[3], mid = (G[5] + G[6]) / 2;
        var q = Numbers.NEXT_SIZES[Numbers.QUESTION];
        var signs = new Array<Array<Float>?>[6], vals = new Array<Array<Float>?>[6];
        for (var i = 0; i < d.texts.size(); i++) {
            var t = d.texts[i], j = t[0] + t[2] > 2 * mid ? 1 : 0, c = row(G, t[3], 0.0) * 2 + j;
            Test.assertMessage(NumbersTest.boxClear(d, t, CLEAR_R), where + ": " + d.strs[i] + " clear of the edge");
            Test.assertMessage(t[0] >= G[4 + 2 * j] - eps && t[2] <= G[5 + 2 * j] + eps, where + ": " + d.strs[i] + " within its column");
            if (d.justs[i] == Graphics.TEXT_JUSTIFY_RIGHT && !d.strs[i].equals(":")) {
                Test.assertMessage((t[2] - G[5 + 2 * j]).abs() <= eps, where + ": " + d.strs[i] + " at its column's right");
            }
            Test.assertEqualMessage(d.cols[i], want[c][3] as Number, where + ": " + d.strs[i] + "'s colour");
            if (d.strs[i].equals("?") && fs > q) {
                Test.assertMessage((t[2] - t[0] - d.width(d.semi(q), "?")).abs() <= eps, where + ": ? at 46");
                questions++;
            }
            vals[c] = vals[c] == null ? t : NextTest.union(vals[c] as Array<Float>, t);
        }
        var rules = 0;
        for (var i = 0; i < d.shapes.size(); i++) {
            var s = d.shapes[i];
            Test.assertMessage(NumbersTest.boxClear(d, s, CLEAR_R), where + ": shape " + i + " clear of the edge");
            if (s[3] - s[1] < Numbers.RULE_W + eps && s[2] - s[0] > 0.3) {
                rules++;
                Test.assertMessage(s[0] >= G[4] - eps && s[2] <= G[7] + eps, where + ": the line across the table");
                Test.assertMessage(s[1] >= G[8] + p && s[3] <= G[8] + 2 * p - Numbers.CAP * fs, where + ": the line between rows 2 and 3");
                Test.assertEqualMessage(d.shapeCols[i], d.dimmed(Numbers.RULE, 1.0, 0), where + ": the line's colour");
                continue;
            }
            var c = row(G, (s[1] + s[3]) / 2, Numbers.MARGIN_MID * fs) * 2 + (s[0] + s[2] > 2 * mid ? 1 : 0);
            var sc = d.shapeCols[i];
            Test.assertMessage(sc == (want[c][1] as Number) || sc == Graphics.COLOR_BLACK, where + ", cell " + c + ": a sign's colour " + sc);
            signs[c] = signs[c] == null ? s : NextTest.union(signs[c] as Array<Float>, s);
        }
        Test.assertEqualMessage(rules, 1, where + ": one dim line");
        var pos = [] as Array<Float>;
        for (var c = 0; c < 6; c++) {
            var s = signs[c], v = vals[c];
            if (s != null && v != null) {
                Test.assertMessage(s[2] <= v[0] + eps, where + ", cell " + c + ": the sign before its value");
                Test.assertMessage(s[0] >= G[4 + 2 * (c % 2)] - 0.05 * G[1], where + ", cell " + c + ": the sign in its column");
            }
            pos.addAll((v != null ? [v[2], v[3]] : [-1.0, -1.0]) as Array<Float>);
            pos.add(s != null ? (s[0] + s[2]) / 2 : -1.0);
        }
        return pos;
    }

    // How many "?" drawn has checked at 46.
    var questions as Number = 0;

    // The row (0 to 2) whose baseline, raised by up, is nearest y.
    function row(G as Array<Float>, y as Float, up as Float) as Number {
        var best = 0, off = 2.0;
        for (var r = 0; r < 3; r++) {
            var e = (G[8] + r * G[3] - up - y).abs();
            if (e < off) { best = r; off = e; }
        }
        return best;
    }

    // A few states along the part: the start, a third, two thirds, the top, and the top at a pace that
    // puts the times past ten hours (GradesTest.states' last).
    function someStates() as Array<Climb.State> {
        var all = GradesTest.states(), n = all.size();
        return [all[0], all[n / 3], all[2 * n / 3], all[n - 2], all[n - 1]] as Array<Climb.State>;
    }

    // On the demo's ferrata, the Daubenhorn's approach and the Sulzfluh's ferrata, pages 22 and 23,
    // without a destination and with one (a walker's margin on page 22, a runner's on page 23 at the
    // first state; once missed at the slow pace the call sign, with the emergency number on page 22):
    // what is drawn fits, keeps to its columns and is in its colours (drawn), and holds still through
    // the part, each cell's value and sign where they were whenever both frames draw them, but for
    // page 23's columns widening as its durations pass ten hours (the slow pace).
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function pagesFitAndHoldStill(logger as Logger) as Boolean {
        var d = NextTest.recorder(), ps = [[RouteTest.demo(), :ferrata], [GradesTest.daubenhorn(), :approach],
            [GradesTest.sulzfluh(), :ferrata]] as Array<Array>;
        for (var p = 0; p < ps.size(); p++) {
            for (var k = 0; k < 4; k++) {
                var intervals = k % 2 == 1, known = k >= 2, where = "part " + p + ", page " + (intervals ? 23 : 22) + (known ? ", known" : "");
                none();
                Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                var sts = someStates(), first = null as Array<Float>?, was = null as Array<Float>?;
                if (known) {
                    Numbers.destination = [60.0, (Numbers.times(sts[0])[Numbers.T_TOP] as Float) + 60 + (intervals ? 20 : 45)];
                    Numbers.sos = intervals ? null : "112";
                }
                for (var s = 0; s < sts.size(); s++) {
                    var pos = drawn(d, sts[s], intervals, where + " at state " + s);
                    var L = Numbers.cache[Numbers.MARGIN_KEY + (intervals ? 1 : 0)] as Array<Float>;
                    Test.assertEqualMessage(L[0], Numbers.F52, where + " at state " + s + ": at 52");
                    if (was == null || L[1] != was[1]) {
                        first = null;
                        was = [L[0], L[1]] as Array<Float>;
                    }
                    if (first == null) { first = pos; }
                    for (var i = 0; i < pos.size(); i++) {
                        if (pos[i] < 0 || first[i] < 0) { continue; }
                        Test.assertMessage((pos[i] - first[i]).abs() < 0.0001, where + " at state " + s + ": position " + i + " moved");
                    }
                }
            }
        }
        none();
        return true;
    }

    // Once missed on page 23 at 52 with no emergency number, "?" is drawn at 46, the largest size that
    // has it, and the table still fits.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function aQuestionMarkAtFortySix(logger as Logger) as Boolean {
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [20.0, 540.0];
        questions = 0;
        drawn(NextTest.recorder(), at(0.0, 1.0), true, "missed");
        Test.assertEqualMessage((Numbers.cache[Numbers.MARGIN_KEY + 1] as Array<Float>)[0], Numbers.F52, "page 23 at 52");
        Test.assertEqualMessage(questions, 1, "? drawn");
        none();
        return true;
    }

    // A pace that later puts page 23's durations past ten hours widens the time's columns by a digit for
    // the rest of the part, the size kept at 52 (owner, 2026-12-01): the table moves once, and stays
    // as the pace comes back.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function aLongPauseWidensPageTwentyThree(logger as Logger) as Boolean {
        none();
        var d = NextTest.recorder();
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        drawn(d, at(0.0, 1.0), true, "the head");
        var L = Numbers.cache[Numbers.MARGIN_KEY + 1] as Array<Float>;
        Test.assertEqualMessage(L[0], Numbers.F52, "52 at the head");
        Test.assertEqualMessage(L[1].toNumber(), 1, "h:mm at the head");
        var q = Climb.totalD() / 4.0;
        drawn(d, at(q, 4.0), true, "the spike");
        L = Numbers.cache[Numbers.MARGIN_KEY + 1] as Array<Float>;
        Test.assertEqualMessage(L[1].toNumber(), 2, "hh:mm past ten hours");
        Test.assertEqualMessage(L[0], Numbers.F52, "still 52");
        drawn(d, at(q, 1.0), true, "the pace back");
        Test.assertMessage(Numbers.cache[Numbers.MARGIN_KEY + 1] == L, "the layout kept");
        none();
        return true;
    }

    // Ferrata Demo's route carries the mock's example destination (owner, 2026-11-30, Q42; #83): a cable
    // car 20 minutes' walk from the top, its last departure 13:30 all year, 112. The demo's feed puts it
    // in use, as the app's does its route's, and its pages show the arrival, the last departure and the
    // margin, the last departure picked for the date of times' base, whatever it is.
    (:test)
    function theDemoHasADestination(logger as Logger) as Boolean {
        none();
        Numbers.useDestination(RouteTest.demo());
        Test.assertMessage(Numbers.sos != null && (Numbers.sos as String).equals("112"), "its emergency number");
        Test.assertEqualMessage(Numbers.ride, :cable, "a cable car");
        Climb.use(RouteTest.demo(), :ferrata);
        var st = Climb.State.placed(0.0, 0.0, 0.0, Climb.PACE, Climb.START_CLOCK.toFloat(), 25);
        Test.assertEqualMessage(cells(st, false), "clock 8:22, cable 11:28, summit 11:08, cable 13:30, -, - 2:02", "the demo from the head");
        none();
        var f = new TestFeed(RouteTest.demo(), false, true);
        Test.assertMessage(Numbers.destination != null && Numbers.ride == :cable, "the feed's route's");
        f.use(GradesTest.sulzfluh());
        Test.assertEqualMessage(Numbers.ride, :car, "another route's, picked");
        none();
        return true;
    }

    // The last departure on a date (#83), month * 100 + day: the entry whose range holds it, both ends
    // included, a range across the year end too; outside every range, none.
    (:test)
    function theLastDepartureByDate(logger as Logger) as Boolean {
        var gemmi = [[515, 625, 1020], [626, 912, 1080], [913, 1114, 1020]] as Array<Array<Number> >;
        var want = [[514, -1], [515, 1020], [625, 1020], [626, 1080], [701, 1080], [912, 1080], [913, 1020],
            [1114, 1020], [1115, -1], [101, -1], [1231, -1]] as Array<Array<Number> >;
        for (var i = 0; i < want.size(); i++) {
            var got = Numbers.lastOn(gemmi, want[i][0]), w = want[i][1];
            Test.assertMessage(w < 0 ? got == null : got != null && got == w.toFloat(), "the Gemmi on " + want[i][0] + ": " + got);
        }
        var winter = [[1201, 228, 965], [301, 1130, 1050]] as Array<Array<Number> >;
        want = [[1201, 965], [1231, 965], [101, 965], [228, 965], [229, -1], [301, 1050], [1130, 1050]] as Array<Array<Number> >;
        for (var i = 0; i < want.size(); i++) {
            var got = Numbers.lastOn(winter, want[i][0]), w = want[i][1];
            Test.assertMessage(w < 0 ? got == null : got != null && got == w.toFloat(), "across the year end on " + want[i][0] + ": " + got);
        }
        Test.assertMessage(Numbers.lastOn([[101, 1231, 810]] as Array<Array<Number> >, 229) == 810.0, "all year, the leap day too");
        return true;
    }

    // A Julian day number's date as month * 100 + day, Sun.jdn's inverse, over the leap day and the
    // year's end.
    (:test)
    function aJulianDaysDate(logger as Logger) as Boolean {
        var dates = [[2026, 12, 18], [2026, 12, 31], [2027, 1, 1], [2027, 2, 28], [2027, 3, 1], [2028, 2, 28],
            [2028, 2, 29], [2028, 3, 1], [2027, 6, 26], [2100, 3, 1]] as Array<Array<Number> >;
        for (var i = 0; i < dates.size(); i++) {
            var d = dates[i];
            Test.assertEqualMessage(Numbers.monthDay(Sun.jdn(d[0], d[1], d[2])), d[1] * 100 + d[2], "the date " + d);
        }
        var day = Sun.jdn(2027, 1, 1), was = 0;
        for (var k = 0; k < 365; k++) {
            var md = Numbers.monthDay(day + k);
            Test.assertMessage(md > was && md % 100 >= 1 && md % 100 <= 31, "day " + k + " of 2027: " + md);
            was = md;
        }
        return true;
    }

    // A route's destination in use (Numbers.useDestination): its walk, its ride and its emergency
    // number, its last departure picked for a date (destinationFor, times' base day), none out of
    // season; a route without one, or none, leaves none.
    (:test)
    function aRoutesDestination(logger as Logger) as Boolean {
        none();
        Numbers.useDestination(GradesTest.daubenhorn());
        Test.assertEqualMessage(Numbers.ride, :cable, "the Gemmi's cable car");
        Test.assertEqualMessage(Numbers.sos as String, "144", "144");
        var d = Numbers.destinationFor(Sun.jdn(2027, 7, 1)) as Array<Float?>;
        Test.assertMessage(d[0] == 105.0 && d[1] == 1080.0, "1 July: 105 minutes, 18:00");
        d = Numbers.destinationFor(Sun.jdn(2027, 6, 1)) as Array<Float?>;
        Test.assertMessage(d[0] == 105.0 && d[1] == 1020.0, "1 June: 17:00");
        d = Numbers.destinationFor(Sun.jdn(2026, 12, 18)) as Array<Float?>;
        Test.assertMessage(d[0] == 105.0 && d[1] == null, "18 December: the walk, no last departure");
        Test.assertMessage(Numbers.destination == d, "kept");
        Numbers.useDestination(GradesTest.sulzfluh());
        Test.assertEqualMessage(Numbers.ride, :car, "the Sulzfluh's car");
        Test.assertEqualMessage(Numbers.sos as String, "1414", "1414");
        d = Numbers.destinationFor(Sun.jdn(2027, 7, 1)) as Array<Float?>;
        Test.assertMessage(d[0] == 150.0 && d[1] == null, "150 minutes, never a last departure");
        Numbers.useDestination(DescentTest.dipRoute());
        Test.assertMessage(Numbers.destination == null && Numbers.sos == null && Numbers.ride == :cable, "a route without one");
        Numbers.useDestination(GradesTest.sulzfluh());
        Numbers.useDestination(null);
        Test.assertMessage(Numbers.destination == null && Numbers.sos == null && Numbers.ride == :cable, "none");
        return true;
    }

    // The date the last departure is picked for is the part's own start's (Codex on PR #302): the
    // times' base is the midnight of the climb's first part, so a ferrata started at 0:30 after an
    // approach the evening before counts from the approach's midnight (its start clock 1470), and its
    // date is the next day: 26 June, the Gemmi's 18:00, not 25 June's 17:00.
    (:test)
    function theLastDepartureOfThePartsDate(logger as Logger) as Boolean {
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        var base = Sun.jdn(2027, 6, 25);
        var st = Climb.State.placed(0.0, 0.0, 30.0, 1.0, 1470.0, 25);
        Test.assertEqualMessage(Numbers.partDay(base, st), Sun.jdn(2027, 6, 26), "the ferrata's own date");
        st = Climb.State.placed(0.0, 0.0, 30.0, 1.0, 1300.0, 25);
        Test.assertEqualMessage(Numbers.partDay(base, st), base, "a part started before midnight: its day");
        Numbers.useDestination(GradesTest.daubenhorn());
        st = Climb.State.placed(0.0, 0.0, 30.0, 1.0, 1470.0, 25);
        var d = Numbers.destinationFor(Numbers.partDay(base, st)) as Array<Float?>;
        Test.assertMessage(d[1] == 1080.0, "26 June's 18:00, not " + d[1]);
        none();
        return true;
    }

    // The arrival without a last departure (#83): the Sulzfluh by the climber's own car, or a cable car
    // out of season. The arrival shown, its ride blue, the value white; the last departure, the hint and
    // the margin dim, as without a destination, the hint the route's number. Pages 24 and 25 show the
    // arrival too, with the car.
    (:test)
    function anArrivalWithoutALastDeparture(logger as Logger) as Boolean {
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.useDestination(GradesTest.sulzfluh());
        var st = at(0.0, 1.0), d = PagesTest.draw();
        // The top at 8:50, the car 150 minutes on, at 11:20.
        Test.assertEqualMessage(cells(st, false), "clock 8:00, car 11:20, summit 8:50, car –:––, phone 1414, walker –:––", "page 22 by car");
        Test.assertEqualMessage(cells(st, true), "watch 0:00, car 3:20, summit 0:50, car –:––, phone 1414, walker –:––", "page 23 by car");
        var t = Numbers.times(st), c = Numbers.marginCells(d, t, false);
        Test.assertEqualMessage(c[1][1] as Number, Widgets.REST, "the arrival's car blue");
        Test.assertEqualMessage(c[1][3] as Number, Numbers.WHITE, "its time white");
        var dim = [3, 4, 5] as Array<Number>;
        for (var k = 0; k < dim.size(); k++) {
            Test.assertEqualMessage(c[dim[k]][1] as Number, 0x4a5050, "cell " + dim[k] + "'s sign dim");
            Test.assertEqualMessage(c[dim[k]][3] as Number, 0x7f8a8a, "cell " + dim[k] + "'s text dim");
        }
        Test.assertEqualMessage(Numbers.marginHours(t, true), 1, "page 23's hours from the arrival");
        var rows = Numbers.daylightCells(d, t, [-1, -1, -1] as Array<Number>, false);
        Test.assertEqualMessage(rows[2][0] as Symbol, :car, "page 24's destination the car");
        Test.assertEqualMessage(rows[2][2] as String, "11:20", "at 11:20");
        Test.assertEqualMessage(rows[2][1] as Number, Widgets.REST, "blue");
        // A cable car out of season: its walk, no last departure.
        none();
        Numbers.destination = [105.0, null];
        Numbers.sos = "144";
        Test.assertEqualMessage(cells(st, false), "clock 8:00, cable 10:35, summit 8:50, cable –:––, phone 144, walker –:––", "out of season");
        none();
        return true;
    }

    // By car, what pages 22 and 23 draw fits, keeps to its columns and is in its colours (drawn), the
    // arrival with its car, the rest dim.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function byCarFits(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        for (var k = 0; k < 2; k++) {
            none();
            Climb.use(GradesTest.sulzfluh(), :ferrata);
            Numbers.useDestination(GradesTest.sulzfluh());
            var sts = someStates();
            for (var s = 0; s < sts.size(); s++) { drawn(d, sts[s], k == 1, "by car, page " + (22 + k) + " at state " + s); }
        }
        none();
        return true;
    }

    // The call sign's orange (owner, 2026-11-30, Q40): exactly #ff8c1a off MIP, where no palette maps
    // it; FFAA00 on MIP.
    (:test)
    function theCallSignsOrange(logger as Logger) as Boolean {
        Palette.use(PaletteTest.mip());
        var mip = Palette.mapped(Numbers.SOS);
        Palette.use(WatchUi.loadResource(Rez.JsonData.palette) as Dictionary);
        var own = Palette.mapped(Numbers.SOS);
        Palette.use({} as Dictionary);
        var off = Palette.mapped(Numbers.SOS);
        PaletteTest.restore();
        Test.assertEqualMessage(mip, 0xffaa00, "FFAA00 on MIP");
        Test.assertEqualMessage(off, 0xff8c1a, "ff8c1a off MIP");
        if (!Palette.mip) { Test.assertEqualMessage(own, 0xff8c1a, "ff8c1a on this screen"); }
        return true;
    }

    // The dims: off MIP the mock's, the signs #4a5050, the texts #7f8a8a, the line #444; on MIP (#39)
    // all 555555, the last grey above black (Draw.dimmed).
    (:test)
    function theDims(logger as Logger) as Boolean {
        none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        var d = PagesTest.draw(), t = Numbers.times(at(0.0, 1.0));
        Palette.use(PaletteTest.mip());
        var mip = Numbers.marginCells(d, t, false), mipRule = d.dimmed(Numbers.RULE, 1.0, 0);
        Palette.use({} as Dictionary);
        var off = Numbers.marginCells(d, t, false), offRule = d.dimmed(Numbers.RULE, 1.0, 0);
        PaletteTest.restore();
        Test.assertEqualMessage(off[1][1] as Number, 0x4a5050, "a dim sign");
        Test.assertEqualMessage(off[1][3] as Number, 0x7f8a8a, "a dim text");
        Test.assertEqualMessage(offRule, 0x444444, "the line");
        Test.assertEqualMessage(mip[1][1] as Number, 0x555555, "a dim sign on MIP");
        Test.assertEqualMessage(mip[1][3] as Number, 0x555555, "a dim text on MIP");
        Test.assertEqualMessage(mipRule, 0x555555, "the line on MIP");
        none();
        return true;
    }
}
