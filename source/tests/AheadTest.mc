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

    // Page 37 follows page 21, the cycle's last until pages 22 to 36 come.
    (:test)
    function aheadPageFollowsPageTwentyOne(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.pageAt(Pages.AHEAD_PAGE), 36, "page 37 at its place");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.ASCENT_GRADES_PAGE + 1, "after page 21");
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

    // Each row's drawn values at layout L, in feet (ft) or metres: [the ascent with its unit's width,
    // its column's, the time's width, its column's].
    function widths(d as Draw, st as Climb.State, L as Array<Float>, ft as Boolean) as Array<Array<Float> > {
        var v = Numbers.aheadIn(st, ft), hard = Numbers.hardest(), font = d.semi(L[0]), uf = d.semi(Numbers.F32);
        var out = [] as Array<Array<Float> >;
        for (var k = 0; k < hard.size(); k++) {
            var g = hard[k];
            var a = d.width(font, Numbers.int(v[0][g])) + Numbers.AHEAD_UNIT_GAP + d.width(uf, ft ? "ft" : "m");
            out.add([a, L[2], d.width(font, Numbers.hmm(v[1][g])), L[3]] as Array<Float>);
        }
        return out;
    }

    // The table's and the title's boxes as page 37 draws them at layout L, [x0, y0, x1, y1].
    function boxes(d as Draw, L as Array<Float>) as Array<Array<Float> > {
        var n = Numbers.hardest().size(), x0 = 0.5 - d.half(L[5]), tw = d.width(d.semi(Numbers.AHEAD_TITLE), "AHEAD");
        return [[x0, L[8] - Numbers.CAP * L[0], x0 + L[5], L[8] + (n > 0 ? n - 1 : 0) * L[6]],
            [0.5 - tw / 2, L[7] - Numbers.CAP * Numbers.AHEAD_TITLE, 0.5 + tw / 2, L[7]]] as Array<Array<Float> >;
    }

    // Through the climb of every part page 20 checks, and on the mixed route, in metres and in feet:
    // the layout holds still (but once past ten hours), every value within the column laid out for
    // the widest, so nothing moves, the table and the title 6 % of the width clear of the edge, the
    // gaps between 6 and 14 px at 416, and on the approach the head's layout.
    (:test)
    function pageThirtySevenFitsAndHoldsStill(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = GradesTest.parts();
        ps.add([mixed(), :ferrata]);
        var eps = 0.5 / d.w;
        for (var p = 0; p < ps.size(); p++) {
            var r = ps[p][0] as Route, part = ps[p][1] as Symbol, where = "part " + p + ": ";
            for (var u = 0; u < 2; u++) {
                var ft = u == 1, head = null as Array<Float>?;
                if (part == :approach) {
                    Climb.use(r, :ferrata);
                    Numbers.forget();
                    head = Numbers.aheadLayoutIn(d, at(0.0, 1.0), ft);
                }
                Climb.use(r, part);
                Numbers.forget();
                var sts = GradesTest.states(), first = Numbers.aheadLayoutIn(d, sts[0], ft);
                if (head != null) {
                    for (var i = 0; i < 12; i++) { Test.assertEqualMessage(first[i], head[i], where + "the head's layout, " + i); }
                }
                Test.assertMessage(first[1] >= Numbers.AHEAD_GAP_MIN - 0.0001 && first[1] <= Numbers.AHEAD_GAP + 0.0001, where + "gap " + first[1]);
                for (var s = 0; s < sts.size(); s++) {
                    var L = Numbers.aheadLayoutIn(d, sts[s], ft), msg = where + (ft ? "feet" : "metres") + " at state " + s;
                    if (L[10] < 0.5) {
                        for (var i = 0; i < 12; i++) { Test.assertEqualMessage(L[i], first[i], msg + ": layout " + i); }
                    }
                    var w = widths(d, sts[s], L, ft);
                    for (var k = 0; k < w.size(); k++) {
                        Test.assertMessage(w[k][0] <= w[k][1] + eps, msg + ", row " + k + ": ascent " + w[k][0] + " past " + w[k][1]);
                        Test.assertMessage(w[k][2] <= w[k][3] + eps, msg + ", row " + k + ": time " + w[k][2] + " past " + w[k][3]);
                    }
                    var b = boxes(d, L);
                    Test.assertMessage(NumbersTest.boxClear(d, b[0], Numbers.FIT_R), msg + ": the table " + b[0]);
                    Test.assertMessage(NumbersTest.boxClear(d, b[1], Numbers.FIT_R), msg + ": the title " + b[1]);
                }
                logger.debug(where + (ft ? "feet" : "metres") + " at " + first[0] + ", gap " + first[1]);
            }
        }
        Numbers.forget();
        return true;
    }

    // The size is the mock's, 52 where the table fits at it in Barlow Condensed, else 40; the gaps the
    // widest from 14 px down at which it fits in Semi Condensed.
    (:test)
    function sizeAsTheMock(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = GradesTest.parts();
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            for (var u = 0; u < 2; u++) {
                var ft = u == 1, hard = Numbers.hardest(), st = at(0.0, 1.0);
                Numbers.forget();
                var L = Numbers.aheadLayoutIn(d, st, ft), where = "part " + p + (ft ? ", feet" : ", metres");
                var c52 = Numbers.aheadTable(d, hard, Numbers.F52, Numbers.AHEAD_GAP, ft, false, true)[9] > 0.5;
                var fits40 = Numbers.aheadTable(d, hard, Numbers.F40, Numbers.AHEAD_GAP_MIN, ft, false, false)[9] > 0.5;
                if (c52 || fits40) {
                    Test.assertEqualMessage(L[0], c52 ? Numbers.F52 : Numbers.F40, where + ": the size");
                }
                if (L[1] < Numbers.AHEAD_GAP - 0.0001) {
                    var wider = Numbers.aheadTable(d, hard, L[0], L[1] + Numbers.AHEAD_GAP_STEP, ft, false, false);
                    Test.assertMessage(wider[9] < 0.5, where + ": a wider gap would have fitted");
                }
            }
        }
        Numbers.forget();
        return true;
    }

    // Page 37 draws at every place, on every part checked and the route that dips below its head (a
    // throw fails the test).
    (:test, :noreplay)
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
        var grey = d.dimmed(Numbers.DIM, 1.0, 0), greyDone = d.dimmed(Numbers.DIM, Numbers.AHEAD_DIM, Numbers.AHEAD_DIM_STEPS);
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
