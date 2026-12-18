using Toybox.Math;

import Toybox.Lang;
import Toybox.Test;

// Page 37 (#76, design/page-37.md): the hard climbing ahead, AHEAD over a row for each of the
// ferrata's three hardest grades, "{ascent} m  {time} in {grade}": the height still to gain and the
// time still to go in it, from page 21's and page 20's sums; dimmed, and kept, with nothing left; on
// the approach the whole ferrata, as at the head; in the unit the watch shows; laid out once per part
// from the widest values, 6 % of the width clear of the edge.
module AheadTest {

    // A route of sections [grade, height up (negative: down)], each 100 m long and 10 guidebook
    // minutes (AscentGradesTest.climbing).
    function climbing(steps as Array<Array<Number> >) as Route {
        return AscentGradesTest.climbing(steps);
    }

    // A walk up 20, B up 50, D up 40, a rest up 10, C up 30, D down 10, D/E up 20, C up 10: the three
    // hardest D/E, D and C; B is not a row, nor the walk or the rest.
    function mixed() as Route {
        return climbing([[0, 20], [3, 50], [7, 40], [-1, 10], [5, 30], [7, -10], [8, 20], [5, 10]] as Array<Array<Number> >);
    }

    function at(d as Float, pace as Float) as Climb.State { return GradesTest.at(d, pace); }

    // The rows as text: "{ascent} {unit} {time} in {grade}" each, top to bottom, in feet (ft) or metres,
    // a row with nothing left ahead in brackets.
    function rows(st as Climb.State, ft as Boolean) as String {
        var v = Numbers.aheadIn(st, ft), hard = Numbers.hardest(), s = "";
        for (var k = 0; k < hard.size(); k++) {
            var g = hard[k], up = v[0][g], min = v[1][g];
            var r = Numbers.int(up) + (ft ? " ft " : " m ") + Numbers.hmm(min) + " in " + Widgets.BOX_NAME[g];
            s += (k > 0 ? ", " : "") + (Numbers.aheadDone(up, min) ? "(" + r + ")" : r);
        }
        return s;
    }

    // Page 37 follows page 36 (pages 35 and 36, #75), the cycle's last.
    (:test)
    function aheadPageFollowsPageThirtySix(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.pageAt(Pages.AHEAD_PAGE), 36, "page 37 at its place");
        Test.assertEqualMessage(Pages.pageAt(Pages.AHEAD_PAGE - 1), 35, "after page 36");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.COUNT - 1, "the cycle's last");
        return true;
    }

    // The three hardest grades the ferrata has, hardest first; fewer on a ferrata with fewer; a walk
    // and a rest never.
    (:test)
    function threeHardestGrades(logger as Logger) as Boolean {
        Climb.use(mixed(), :ferrata);
        Test.assertEqualMessage(Numbers.hardest().toString(), [8, 7, 5].toString(), "D/E, D, C");
        Climb.use(climbing([[0, 20], [3, 50], [-1, 0]] as Array<Array<Number> >), :ferrata);
        Test.assertEqualMessage(Numbers.hardest().toString(), [3].toString(), "B alone");
        Climb.use(climbing([[0, 20], [-1, 0]] as Array<Array<Number> >), :ferrata);
        Test.assertEqualMessage(Numbers.hardest().size(), 0, "a walk: no row");
        return true;
    }

    // What is left ahead in a grade: its sections ahead and the current one from the place, the height
    // from the route's profile (a descent gains none) and the guidebook's minutes at the climber's
    // pace. A grade with nothing left is dimmed and keeps its row.
    (:test)
    function heightAndTimeLeftPerGrade(logger as Logger) as Boolean {
        Climb.use(mixed(), :ferrata);
        Test.assertEqualMessage(rows(at(0.0, 1.0), false), "20 m 0:10 in D/E, 40 m 0:20 in D, 40 m 0:20 in C", "at the head");
        Test.assertEqualMessage(rows(at(250.0, 1.0), false), "20 m 0:10 in D/E, 20 m 0:15 in D, 40 m 0:20 in C", "halfway up D");
        Test.assertEqualMessage(rows(at(550.0, 1.0), false), "20 m 0:10 in D/E, 0 m 0:05 in D, 10 m 0:10 in C", "halfway down D");
        Test.assertEqualMessage(rows(at(650.0, 1.0), false), "10 m 0:05 in D/E, (0 m 0:00 in D), 10 m 0:10 in C", "D done, dimmed and kept");
        Test.assertEqualMessage(rows(at(800.0, 1.0), false), "(0 m 0:00 in D/E), (0 m 0:00 in D), (0 m 0:00 in C)", "at the top");
        // At the climber's pace: half again slower, half again longer.
        Test.assertEqualMessage(rows(at(0.0, 1.5), false), "20 m 0:15 in D/E, 40 m 0:30 in D, 40 m 0:30 in C", "at 1.5");
        // Converted, never relabelled: 20 m is 66 ft, 40 m 131 ft.
        Test.assertEqualMessage(rows(at(0.0, 1.0), true), "66 ft 0:10 in D/E, 131 ft 0:20 in D, 131 ft 0:20 in C", "in feet");
        // The place, not the tracker's climbed height (st.u).
        var st = Climb.State.placed(250.0, 999.0, 25.0, 1.0, 480.0, 25);
        Test.assertEqualMessage(rows(st, false), "20 m 0:10 in D/E, 20 m 0:15 in D, 40 m 0:20 in C", "from the profile");
        return true;
    }

    // On the approach the whole ferrata is ahead, its rows as at the head, wherever on the approach and
    // in either unit; no approach row.
    (:test)
    function theWholeFerrataOnTheApproach(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn();
        Climb.use(r, :ferrata);
        var head = [rows(at(0.0, 1.2), false), rows(at(0.0, 1.2), true)] as Array<String>;
        Climb.use(r, :approach);
        var mid = Climb.totalD() / 2.0, end = Climb.totalD().toFloat();
        Test.assertEqualMessage(rows(at(0.0, 1.2), false), head[0], "at the approach's start");
        Test.assertEqualMessage(rows(at(mid, 1.2), false), head[0], "halfway");
        Test.assertEqualMessage(rows(at(end, 1.2), true), head[1], "at its end, in feet");
        Test.assertEqualMessage(Numbers.hardest().size(), 3, "the ferrata's three hardest, no approach row");
        Test.assertMessage(Numbers.hardest().indexOf(0) < 0, "no walk");
        return true;
    }

    // The boxes page 37 draws at state st, in feet (ft) or metres, from the positions ahead() draws at
    // (aheadGeometry) and the widths of the strings it draws: the title's, then each row's, [x0, y0,
    // x1, y1], from its ascent's left to its grade's right, from the digits' top to the baseline. The
    // columns checked on the way: the ascent and its unit within its column, the time within its own.
    function drawn(d as Draw, st as Climb.State, ft as Boolean, where as String) as Array<Array<Float> > {
        var v = Numbers.aheadIn(st, ft), long = Numbers.longAhead(v[1]), L = Numbers.aheadLayout(ft, long);
        var G = Numbers.aheadGeometry(d, L, long || L[2] > 0.5), rows = Numbers.hardest(), eps = 0.5 / d.w;
        var font = d.semi(G[0]), gfont = d.bold(Numbers.boldAtMost(G[0])), uf = d.semi(Numbers.F32);
        var uw = d.width(uf, ft ? "ft" : "m"), cap = Numbers.CAP * G[0], tw = d.width(d.semi(Numbers.AHEAD_TITLE), "AHEAD");
        var out = [[0.5 - tw / 2, G[9] - Numbers.CAP * Numbers.AHEAD_TITLE, 0.5 + tw / 2, G[9]] as Array<Float>] as Array<Array<Float> >;
        for (var k = 0; k < rows.size(); k++) {
            var g = rows[k], y = G[10] + k * G[8];
            var a = G[3] - uw - Numbers.AHEAD_UNIT_GAP - d.width(font, Numbers.int(v[0][g]));
            var t = G[4] - d.width(font, Numbers.hmm(v[1][g]));
            Test.assertMessage(a >= G[2] - eps, where + ", row " + k + ": the ascent " + a + " left of its column " + G[2]);
            Test.assertMessage(t >= G[3] + G[1] - eps, where + ", row " + k + ": the time " + t + " into the gap at " + (G[3] + G[1]));
            out.add([a, y - cap, G[6] + d.width(gfont, Widgets.BOX_NAME[g]), y] as Array<Float>);
        }
        return out;
    }

    // Whether every box drawn keeps 6 % of the width clear of the edge, to half a pixel.
    function allClear(d as Draw, boxes as Array<Array<Float> >, where as String) as Void {
        for (var b = 0; b < boxes.size(); b++) {
            Test.assertMessage(NumbersTest.boxClear(d, boxes[b], Numbers.FIT_R), where + (b == 0 ? ": the title " : ": row " + (b - 1) + " ") + boxes[b]);
        }
    }

    // Through the climb of every part page 20 checks, and on the mixed route, in metres and in feet:
    // the layout holds still, what ahead() draws stays within its columns, laid out for the widest, so
    // nothing moves, and 6 % of the width clear of the edge (at the size the tests run at, 416 in CI);
    // on the approach the head's layout.
    (:test)
    function pageThirtySevenFitsAndHoldsStill(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = GradesTest.parts();
        ps.add([mixed(), :ferrata]);
        for (var p = 0; p < ps.size(); p++) {
            var r = ps[p][0] as Route, part = ps[p][1] as Symbol, where = "part " + p;
            for (var u = 0; u < 2; u++) {
                var ft = u == 1, head = null as Array<Float>?;
                if (part == :approach) {
                    Climb.use(r, :ferrata);
                    drawn(d, at(0.0, 1.0), ft, where + " at the head");
                    head = Numbers.cache[Numbers.AHEAD_KEY] as Array<Float>;
                }
                Climb.use(r, part);
                var sts = GradesTest.states(), first = null as Array<Float>?;
                for (var s = 0; s < sts.size(); s++) {
                    var msg = where + (ft ? ", feet" : ", metres") + " at state " + s, b = drawn(d, sts[s], ft, msg);
                    var L = Numbers.cache[Numbers.AHEAD_KEY] as Array<Float>;
                    // A pace that puts a row past ten hours only later (the states' last, on the
                    // approach) widens the table by a digit, the size kept (tenHoursAhead): its fit is
                    // not the layout's.
                    if (L[2] > 0.5 || !Numbers.longAhead(Numbers.aheadIn(sts[s], ft)[1])) { allClear(d, b, msg); }
                    if (first == null) { first = L; }
                    for (var i = 0; i < 4; i++) { Test.assertEqualMessage(L[i], first[i], msg + ": layout " + i); }
                }
                if (head != null && first != null) {
                    for (var i = 0; i < 4; i++) { Test.assertEqualMessage(first[i], head[i], where + ": the head's layout, " + i); }
                }
                if (first != null) { logger.debug(where + (ft ? " feet" : " metres") + " at " + first[0] + ", gap " + first[1]); }
            }
        }
        return true;
    }

    // The size and gaps are chosen in the 416 px widths, so every screen chooses the same: on the
    // bundled routes, 52 with the gaps at 6 px (the Daubenhorn and the Sulzfluh, in metres and in
    // feet) or 14 (the demo), 40 at 14 once a row's time has hh:mm on the Daubenhorn and the Sulzfluh.
    // The 416 widths are the 416 fonts' (checked on a 416 screen).
    (:test)
    function sizeTheSameOnEveryScreen(logger as Logger) as Boolean {
        var want = [[GradesTest.daubenhorn(), 52, 6, 40, 14], [GradesTest.sulzfluh(), 52, 6, 40, 14],
            [RouteTest.demo(), 52, 14, 52, 14]] as Array<Array>;
        for (var k = 0; k < want.size(); k++) {
            Climb.use(want[k][0] as Route, :ferrata);
            for (var u = 0; u < 2; u++) {
                for (var l = 0; l < 2; l++) {
                    var c = Numbers.aheadChoice(u == 1, l == 1), where = "route " + k + (u == 1 ? ", feet" : ", metres") + (l == 1 ? ", hh:mm" : "");
                    Test.assertEqualMessage(Math.round(c[0] * 416).toNumber(), want[k][1 + 2 * l] as Number, where + ": the size");
                    Test.assertEqualMessage(Math.round(c[1] * 416).toNumber(), want[k][2 + 2 * l] as Number, where + ": the gaps");
                }
            }
        }
        var d = PagesTest.draw();
        if (d.w < 415.5 || d.w > 416.5) { return true; }
        var e = 0.5 / 416;
        for (var i = 0; i < 2; i++) {
            var sf = d.semi(Numbers.AHEAD_SIZES[i]), bf = d.bold(Numbers.boldAtMost(Numbers.AHEAD_SIZES[i]));
            Test.assertMessage((d.width(sf, "0") - Numbers.REF_DIGIT[i]).abs() <= e, "digit " + i);
            Test.assertMessage((d.width(sf, ":") - Numbers.REF_COLON[i]).abs() <= e, "colon " + i);
            for (var g = 0; g < 13; g++) {
                Test.assertMessage((d.width(bf, Widgets.BOX_NAME[g]) - Numbers.REF_GRADE[i][g]).abs() <= e, "grade " + g + " at " + i);
            }
        }
        var uf = d.semi(Numbers.F32);
        Test.assertMessage((d.width(uf, "m") - Numbers.REF_M).abs() <= e, "m");
        Test.assertMessage((d.width(uf, "ft") - Numbers.REF_FT).abs() <= e, "ft");
        Test.assertMessage((d.width(uf, "in") - Numbers.REF_IN).abs() <= e, "in");
        Test.assertMessage((d.width(d.semi(Numbers.AHEAD_TITLE), "AHEAD") - Numbers.REF_TITLE).abs() <= e, "AHEAD");
        return true;
    }

    // A time of ten hours or more: laid out with hh:mm when the part starts so (a slow pace on the
    // approach), within its column and clear of the edge. A pace that later puts a row past ten hours
    // (a long pause) widens the time column, the size and the gaps kept, and narrows it again as the
    // pace comes back; the size never drops within the part.
    (:test)
    function tenHoursAhead(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Climb.use(mixed(), :ferrata);
        var st = at(0.0, 40.0), where = "hh:mm from the start";
        Test.assertMessage(Numbers.longAhead(Numbers.aheadIn(st, false)[1]), "D's 0:20 at 40 is 13:20");
        allClear(d, drawn(d, st, false, where), where);
        Test.assertEqualMessage((Numbers.cache[Numbers.AHEAD_KEY] as Array<Float>)[2], 1.0, "laid out for hh:mm");
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        drawn(d, at(0.0, 1.0), false, "the head");
        var L = Numbers.cache[Numbers.AHEAD_KEY] as Array<Float>, narrow = Numbers.aheadGeometry(d, L, false);
        var spike = at(Climb.totalD() / 4.0, 15.0);
        Test.assertMessage(Numbers.longAhead(Numbers.aheadIn(spike, false)[1]), "a row past ten hours at 15");
        drawn(d, spike, false, "the spike");
        var wide = Numbers.aheadGeometry(d, L, true);
        Test.assertMessage(Numbers.cache[Numbers.AHEAD_KEY] == L, "the layout kept");
        Test.assertEqualMessage(wide[0], narrow[0], "the size kept");
        Test.assertEqualMessage(wide[1], narrow[1], "the gaps kept");
        Test.assertMessage(wide[7] > narrow[7], "the time column a digit wider");
        drawn(d, at(Climb.totalD() / 4.0, 1.0), false, "the pace back");
        Test.assertMessage(Numbers.cache[Numbers.AHEAD_KEY] == L, "still the part's layout");
        Test.assertEqualMessage(L[0], Numbers.F52, "at 52 throughout");
        return true;
    }

    // One and two rows keep the mock's top slots: the first row where it stands with three, the title
    // above it; they fit and stay within their columns.
    (:test)
    function fewerRowsKeepTheTopSlots(logger as Logger) as Boolean {
        var d = PagesTest.draw(), routes = [climbing([[0, 20], [3, 50]] as Array<Array<Number> >),
            climbing([[3, 50], [5, 40], [0, 10]] as Array<Array<Number> >), mixed()] as Array<Route>;
        var tops = [] as Array<Float>;
        for (var k = 0; k < routes.size(); k++) {
            Climb.use(routes[k], :ferrata);
            Test.assertEqualMessage(Numbers.hardest().size(), k + 1, (k + 1) + " rows");
            for (var u = 0; u < 2; u++) {
                var where = (k + 1) + " rows" + (u == 1 ? ", feet" : ", metres"), b = drawn(d, at(0.0, 1.0), u == 1, where);
                allClear(d, b, where);
                Test.assertEqualMessage(b.size(), k + 2, where + ": the title and the rows");
                if (u == 0) { tops.add(b[1][3]); }
            }
            Test.assertEqualMessage((Numbers.cache[Numbers.AHEAD_KEY] as Array<Float>)[0], Numbers.F52, (k + 1) + " rows at 52");
        }
        Test.assertEqualMessage(tops[0], tops[2], "one row in the first slot");
        Test.assertEqualMessage(tops[1], tops[2], "two rows from the first slot");
        return true;
    }

    // Page 37 draws at every place, on every part checked, the route that dips below its head, and a
    // ferrata with no graded section (the title alone); a throw fails the test.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function pageThirtySevenDrawsEverywhere(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = GradesTest.parts();
        DescentTest.drawsEverywhere(DescentTest.dipRoute(), Pages.AHEAD, Pages.AHEAD);
        Climb.use(climbing([[0, 20], [-1, 0]] as Array<Array<Number> >), :ferrata);
        Pages.drawPage(Pages.AHEAD, d, at(50.0, 1.0));
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var sts = GradesTest.states();
            for (var s = 0; s < sts.size(); s++) { Pages.draw(Pages.AHEAD_PAGE, d, sts[s]); }
        }
        return true;
    }

    // On MIP (#39) a row with nothing left ahead is two levels down, as page 20's rows at 0:00: its
    // values (white) and every grade apart from the full row's and never black; "m" and "in" stay on
    // the screen. Off MIP the mock's 0.35.
    (:test)
    function mipDimsARowDone(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Palette.use(PaletteTest.mip());
        var white = d.dimmed(Numbers.WHITE, 1.0, 0), whiteDone = d.dimmed(Numbers.WHITE, Numbers.AHEAD_DIM, Numbers.AHEAD_DIM_STEPS);
        var grey = d.dimmed(Pages.DIM, 1.0, 0), greyDone = d.dimmed(Pages.DIM, Numbers.AHEAD_DIM, Numbers.AHEAD_DIM_STEPS);
        var full = [] as Array<Number>, done = [] as Array<Number>;
        for (var g = 1; g < 13; g++) {
            full.add(d.dimmed(d.grade(g, false), 1.0, 0));
            done.add(d.dimmed(d.grade(g, false), Numbers.AHEAD_DIM, Numbers.AHEAD_DIM_STEPS));
        }
        Palette.use({} as Dictionary);
        var off = d.dimmed(Numbers.WHITE, Numbers.AHEAD_DIM, Numbers.AHEAD_DIM_STEPS);
        PaletteTest.restore();
        Test.assertEqualMessage(white, 0xffffff, "a value white");
        Test.assertEqualMessage(whiteDone, 0x555555, "a value done two levels down");
        Test.assertEqualMessage(grey, 0x555555, "\"m\" and \"in\" the dark grey");
        Test.assertEqualMessage(greyDone, 0x555555, "and never black");
        for (var k = 0; k < full.size(); k++) {
            Test.assertMessage(full[k] != done[k], "grade " + (k + 1) + ": done apart from ahead");
            Test.assertMessage(done[k] != 0, "grade " + (k + 1) + ": done not black");
        }
        Test.assertEqualMessage(off, 0x595959, "off MIP at 0.35");
        return true;
    }
}
