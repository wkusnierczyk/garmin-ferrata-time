using Toybox.Graphics;

import Toybox.Lang;
import Toybox.Test;

// Pages 22 and 23 (#70, design/page-22.md): the margin to the last cable car or bus, a table of two
// columns and three rows: now and the arrival at the destination, the top and the last departure, the
// hint and the margin; page 23 as durations from now. The times ahead (Numbers.times) are the model
// pages 24 to 27 share. Without the route's destination (#83, not in 0.2.0) the arrival, the last
// departure, the hint and the margin are drawn dim; the tests set a destination to check the rest.
module MarginTest {

    function at(d as Float, pace as Float) as Climb.State { return GradesTest.at(d, pace); }

    // As the app is in 0.2.0: no destination, no emergency number, no tracker's rest of the approach,
    // and the layouts worked out again.
    function none() as Void {
        Numbers.destination = null;
        Numbers.sos = null;
        Numbers.ride = :car;
        Numbers.toHead = null;
        Numbers.forget();
    }

    function name(k as Symbol?) as String {
        if (k == null) { return "-"; }
        var ks = [:clock, :watch, :summit, :car, :bus, :phone, :walker, :runner] as Array<Symbol>;
        var ns = ["clock", "watch", "summit", "car", "bus", "phone", "walker", "runner"] as Array<String>;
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

    // Pages 22 and 23 follow page 21; pages 28 to 31 follow them (NextTest).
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
        near(t[0], 480.0, "now at the head");
        near(t[1], 530.0, "the top");
        Test.assertMessage(t[2] == null, "no destination");
        near(t[3], 0.0, "no approach on the ferrata");
        t = Numbers.times(at(200.0, 1.0));
        near(t[0], 480.0 + 30.0 + 10.0 / 6.0, "now 200 m on");
        near(t[1], 530.0, "the top at the guidebook's pace");
        near(Numbers.times(at(0.0, 1.5))[1], 555.0, "the top at 1.5");
        // The Daubenhorn's approach: 40 minutes, then 330 on the ferrata.
        Climb.use(GradesTest.daubenhorn(), :approach);
        t = Numbers.times(at(0.0, 1.0));
        near(t[0], 480.0, "now, before the head");
        near(t[1], 850.0, "the top after the approach and the ferrata");
        near(t[3], 40.0, "the rest of the approach");
        near(Numbers.times(at(0.0, 1.2))[1], 924.0, "at 1.2");
        Numbers.toHead = [1000.0, 30.0];
        t = Numbers.times(at(0.0, 1.2));
        near(t[1], 906.0, "by the tracker's rest of the approach");
        near(t[3], 30.0, "the tracker's");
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
        Test.assertEqualMessage(cells(st, false), "clock 8:00, car –:––, summit 8:50, car –:––, phone ---, walker –:––", "page 22");
        Test.assertEqualMessage(cells(st, true), "watch 0:00, car –:––, summit 0:50, car –:––, phone ---, walker –:––", "page 23");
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
        Test.assertEqualMessage(cells(st, false), "clock 8:00, car 9:10, summit 8:50, car 10:40, -, - 1:30", "an hour and a half");
        Test.assertEqualMessage(cells(st, true), "watch 0:00, car 1:10, summit 0:50, car 2:40, -, - 1:30", "page 23");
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
        Test.assertEqualMessage(cells(st, false), "clock 8:00, car 9:10, summit 8:50, car 9:00, phone ?, - 0:00", "missed");
        c = Numbers.marginCells(d, Numbers.times(st), false);
        Test.assertEqualMessage(c[4][1] as Number, Numbers.SOS, "the call sign orange");
        Test.assertEqualMessage(c[4][3] as Number, Numbers.SOS, "and its text");
        Numbers.sos = "112";
        Test.assertEqualMessage(cells(st, true), "watch 0:00, car 1:10, summit 0:50, car 1:00, phone 112, - 0:00", "the number, page 23");
        none();
        return true;
    }

    // One size on every screen, from the 416 widths: page 22 (hh:mm) 46, page 23 (h:mm) 52 on every
    // route; page 23 with durations of ten hours or more from the part's first frame 46.
    (:test)
    function sizeTheSameOnEveryScreen(logger as Logger) as Boolean {
        var ps = GradesTest.parts();
        for (var p = 0; p < ps.size(); p++) {
            none();
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var t = Numbers.times(at(0.0, 1.0));
            Test.assertEqualMessage(Numbers.marginLayout(t, false)[0], Numbers.NEXT_SIZES[1], "part " + p + ": page 22 at 46");
            Test.assertEqualMessage(Numbers.marginLayout(t, true)[0], Numbers.F52, "part " + p + ": page 23 at 52");
        }
        none();
        Climb.use(GradesTest.daubenhorn(), :approach);
        var L = Numbers.marginLayout(Numbers.times(at(0.0, 1.7)), true);
        Test.assertEqualMessage(L[1].toNumber(), 2, "over ten hours to the top");
        Test.assertEqualMessage(L[0], Numbers.NEXT_SIZES[1], "46");
        none();
        return true;
    }

    // What marginPage draws for page 22 (page 23, intervals) at state st, recorded (NextTest.RecDraw),
    // checked on the way: everything 6 % of the width clear of the edge (to half a pixel); every value
    // within its column, those right-aligned at its right edge; in each cell the sign before its value
    // and no further left than its column (the runner a hair, as it leans); one dim line, between row
    // 2's baseline and row 3's digits. Returns what holds still: the right-aligned values' right edges,
    // the other texts' edges, the baselines and the shapes.
    function drawn(d as NextTest.RecDraw, st as Climb.State, intervals as Boolean, where as String) as Array<Float> {
        d.reset();
        Numbers.marginPage(d, st, intervals);
        var L = Numbers.cache[Numbers.MARGIN_KEY + (intervals ? 1 : 0)] as Array<Float>;
        var G = Numbers.marginGeometry(d, L, intervals), eps = 0.5 / d.w, fs = G[0], p = G[3], mid = (G[5] + G[6]) / 2;
        var signs = new Array<Array<Float>?>[6], vals = new Array<Array<Float>?>[6], pos = [] as Array<Float>;
        for (var i = 0; i < d.texts.size(); i++) {
            var t = d.texts[i], j = t[0] + t[2] > 2 * mid ? 1 : 0;
            Test.assertMessage(NumbersTest.boxClear(d, t, Numbers.FIT_R), where + ": " + d.strs[i] + " clear of the edge");
            Test.assertMessage(t[0] >= G[4 + 2 * j] - eps && t[2] <= G[5 + 2 * j] + eps, where + ": " + d.strs[i] + " within its column");
            if (d.justs[i] == Graphics.TEXT_JUSTIFY_RIGHT && !d.strs[i].equals(":")) {
                Test.assertMessage((t[2] - G[5 + 2 * j]).abs() <= eps, where + ": " + d.strs[i] + " at its column's right");
            }
            var c = row(G, t[3], 0.0) * 2 + j;
            vals[c] = vals[c] == null ? t : NextTest.union(vals[c] as Array<Float>, t);
            pos.addAll(d.justs[i] == Graphics.TEXT_JUSTIFY_RIGHT ? [t[2], t[3]] as Array<Float> : [t[0], t[2], t[3]] as Array<Float>);
        }
        var rules = 0;
        for (var i = 0; i < d.shapes.size(); i++) {
            var s = d.shapes[i];
            Test.assertMessage(NumbersTest.boxClear(d, s, Numbers.FIT_R), where + ": shape " + i + " clear of the edge");
            pos.addAll(s);
            if (s[3] - s[1] < Numbers.RULE_W + eps && s[2] - s[0] > 0.3) {
                rules++;
                Test.assertMessage(s[0] >= G[4] - eps && s[2] <= G[7] + eps, where + ": the line across the table");
                Test.assertMessage(s[1] >= G[8] + p && s[3] <= G[8] + 2 * p - Numbers.CAP * fs, where + ": the line between rows 2 and 3");
                continue;
            }
            var c = row(G, (s[1] + s[3]) / 2, Numbers.MARGIN_MID * fs) * 2 + (s[0] + s[2] > 2 * mid ? 1 : 0);
            signs[c] = signs[c] == null ? s : NextTest.union(signs[c] as Array<Float>, s);
        }
        Test.assertEqualMessage(rules, 1, where + ": one dim line");
        for (var c = 0; c < 6; c++) {
            var s = signs[c], v = vals[c];
            if (s == null || v == null) { continue; }
            Test.assertMessage(s[2] <= v[0] + eps, where + ", cell " + c + ": the sign before its value");
            Test.assertMessage(s[0] >= G[4 + 2 * (c % 2)] - 0.05 * G[1], where + ", cell " + c + ": the sign in its column");
        }
        return pos;
    }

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
    // first state; the emergency number once missed): what is drawn fits and keeps to its columns
    // (drawn), and without a destination holds still through the part: only a duration outgrowing its
    // column moves it, once (the slow pace on page 23).
    (:test, :noreplay)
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
                    Numbers.destination = [60.0, (Numbers.times(sts[0])[1] as Float) + 60 + (intervals ? 20 : 45)];
                    Numbers.sos = "112";
                }
                for (var s = 0; s < sts.size(); s++) {
                    var pos = drawn(d, sts[s], intervals, where + " at state " + s);
                    if (known) { continue; }
                    var L = Numbers.cache[Numbers.MARGIN_KEY + (intervals ? 1 : 0)] as Array<Float>;
                    if (was == null || L[0] != was[0] || L[1] != was[1]) { first = null; was = [L[0], L[1]] as Array<Float>; }
                    if (first == null) { first = pos; }
                    Test.assertEqualMessage(pos.size(), first.size(), where + " at state " + s + ": as much drawn");
                    for (var i = 0; i < pos.size(); i++) {
                        Test.assertMessage((pos[i] - first[i]).abs() < 0.0001, where + " at state " + s + ": position " + i + " moved");
                    }
                }
            }
        }
        none();
        return true;
    }

    // A pace that later puts page 23's durations past ten hours widens the time's columns by a digit for
    // the rest of the part; at 52 the wider table would come nearer the edge than 6 %, so the size steps
    // down to 46, once: it stays there and the columns wide as the pace comes back.
    (:test, :noreplay)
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
        Test.assertEqualMessage(L[0], Numbers.NEXT_SIZES[1], "46");
        drawn(d, at(q, 1.0), true, "the pace back");
        Test.assertMessage(Numbers.cache[Numbers.MARGIN_KEY + 1] == L, "the layout kept");
        none();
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
