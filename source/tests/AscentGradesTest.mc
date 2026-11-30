import Toybox.Lang;
import Toybox.Test;

// Page 21 (#69, design/page-21.md): the height gained in each grade, "{m} in {grade}", in page 20's
// layout (GradesTest), hardest first, from the route's profile up to the place; in the unit the watch
// shows; a dash on the approach, which shows no height figures (#90); every row's figures within the
// left column page 20's layout keeps for them, 6 % of the width clear of the edge; the menu and its
// choice page 20's.
module AscentGradesTest {

    // A route of sections [grade, height up (negative: down)], each 100 m long and 10 guidebook minutes.
    function climbing(steps as Array<Array<Number> >) as Route {
        var sections = [] as Array<Dictionary>, len = 0;
        for (var i = 0; i < steps.size(); i++) {
            sections.add({"len" => 100, "up" => steps[i][1], "grade" => steps[i][0], "min" => 10,
                "name" => "S" + i, "side" => 0.0});
            len += 100;
        }
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "a", "name" => "Ascent", "short" => "Ascent",
            "sections" => sections, "points" => [
                {"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "top", "at" => len, "name" => "Top"}]}) as Route;
    }

    // B up 50, a rest up 10, C up 40, C down 20, B up 30.
    function mixed() as Route {
        return climbing([[3, 50], [-1, 10], [5, 40], [5, -20], [3, 30]] as Array<Array<Number> >);
    }

    function at(d as Float) as Climb.State { return GradesTest.at(d, 1.0); }

    // The rows as text: "{m} {unit} in {grade}" each, top to bottom, in feet (ft) or metres.
    function rows(st as Climb.State, ft as Boolean) as String {
        var t = Numbers.gained(st, ft), shown = Numbers.shownGrades(st), s = "";
        for (var k = 0; k < shown.size(); k++) {
            var r = Numbers.gradeText(t[shown[k]], true, ft);
            s += (k > 0 ? ", " : "") + r[0] + (r[1].length() > 0 ? " " + r[1] : "") + " in " + Widgets.BOX_NAME[shown[k]];
        }
        return s;
    }

    // Page 21 follows page 20, the cycle's last.
    (:test)
    function ascentPageFollowsPageTwenty(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.pageAt(Pages.ASCENT_GRADES_PAGE), 20, "page 21 at its place");
        Test.assertEqualMessage(Pages.ASCENT_GRADES_PAGE, Pages.GRADES_PAGE + 1, "after page 20");
        Test.assertEqualMessage(Pages.ASCENT_GRADES_PAGE, Pages.COUNT - 1, "the cycle's last");
        return true;
    }

    // The height in a grade: what its sections done gain and the current one up to the place, from the
    // route's profile; a descent gains none, a rest counts in none. Halfway along C's climb 20 in C and
    // B's 50; down C's descent C keeps its 40; at the top B has 50 and 30.
    (:test)
    function heightGainedPerGrade(logger as Logger) as Boolean {
        Numbers.showZero = true;
        Climb.use(mixed(), :ferrata);
        Test.assertEqualMessage(rows(at(0.0), false), "0 m in C, 0 m in B", "at the head");
        Test.assertEqualMessage(rows(at(150.0), false), "0 m in C, 50 m in B", "on the rest");
        Test.assertEqualMessage(rows(at(250.0), false), "20 m in C, 50 m in B", "halfway along C");
        Test.assertEqualMessage(rows(at(350.0), false), "40 m in C, 50 m in B", "halfway down");
        Test.assertEqualMessage(rows(at(500.0), false), "40 m in C, 80 m in B", "at the top");
        // Converted, as page 16's: 40 m is 131 ft, 80 m 262 ft.
        Test.assertEqualMessage(rows(at(500.0), true), "131 ft in C, 262 ft in B", "in feet");
        // The place, not the tracker's climbed height (st.u), which the altimeter moves.
        var st = Climb.State.placed(250.0, 999.0, 25.0, 1.0, 480.0, 25);
        Test.assertEqualMessage(rows(st, false), "20 m in C, 50 m in B", "from the profile");
        return true;
    }

    // With the menu's Hide (page 20's choice too), the grades reached, as on page 20, so paging between
    // the two moves no row: those with time or height and the current one. A grade with time and no
    // height (one that only goes down, a flat walk) shows at 0 m, dimmed as a zero.
    (:test)
    function hideLeavesOutTheGradesAtZero(logger as Logger) as Boolean {
        try {
            Climb.use(mixed(), :ferrata);
            Numbers.showZero = false;
            Test.assertEqualMessage(rows(at(0.0), false), "0 m in B", "at the head: the current grade alone");
            Test.assertEqualMessage(rows(at(150.0), false), "50 m in B", "on the rest");
            Test.assertEqualMessage(rows(at(250.0), false), "20 m in C, 50 m in B", "in C");
            Climb.use(climbing([[3, 50], [5, -20], [3, 10]] as Array<Array<Number> >), :ferrata);
            Test.assertEqualMessage(rows(at(150.0), false), "0 m in C, 50 m in B", "on C's descent, current");
            Test.assertEqualMessage(rows(at(250.0), false), "0 m in C, 55 m in B", "past it: C reached, 0 m");
            Climb.use(climbing([[0, 0], [3, 50], [5, 40]] as Array<Array<Number> >), :ferrata);
            var st = at(150.0), h = Numbers.gained(st, false);
            Test.assertEqualMessage(rows(st, false), "25 m in B, 0 m in W", "a flat walk with time: 0 m in W");
            Test.assertEqualMessage(GradesTest.rows(st), "0:05 in B, 0:10 in W", "page 20's rows, the same grades");
            Test.assertEqualMessage(Numbers.gradeTone(false, Numbers.toneValues(st, true, h)[0]), 2, "W dimmed as a zero");
            Test.assertEqualMessage(Numbers.gradeTone(false, Numbers.toneValues(st, false, Numbers.spent(st))[0]), 1, "on page 20 a grade done");
            Numbers.showZero = true;
            Test.assertEqualMessage(rows(st, false), "0 m in C, 25 m in B, 0 m in W", "with Show, every grade");
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        return true;
    }

    // On the approach the pages show no height figures (#90): page 21 keeps the approach's rows (a walk,
    // W, as page 20) with a dash in place of the height, in either unit, dimmed and kept with Hide by
    // page 20's times, not by the height it hides. Page 20's times are unchanged.
    (:test)
    function aDashOnTheApproach(logger as Logger) as Boolean {
        Numbers.showZero = true;
        Climb.use(GradesTest.daubenhorn(), :approach);
        var mid = at(Climb.totalD() / 2.0);
        Test.assertEqualMessage(rows(mid, false), "– in W", "in metres");
        Test.assertEqualMessage(rows(mid, true), "– in W", "in feet");
        var tv = Numbers.toneValues(mid, true, Numbers.gained(mid, false));
        Test.assertEqualMessage(tv[0], Numbers.spent(mid)[0], "the dash row's tone from page 20's time");
        try {
            Numbers.showZero = false;
            Test.assertEqualMessage(rows(mid, false), "– in W", "kept with Hide");
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        Numbers.showZero = true;
        Test.assertEqualMessage(Numbers.gradeText(75.0, false, false)[0], "1:15", "page 20's time");
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        Test.assertEqualMessage(Numbers.gradeText(20.4, true, false).toString(), ["20", "m"].toString(), "on the ferrata");
        return true;
    }

    // Each shown row's box as page 21 draws it at layout L, in feet (ft) or metres: from its figures'
    // left (the figure, UNIT_GAP and the unit, right-aligned together where the times end) to the
    // widest grade name, from the digits' top to the baseline.
    function drawnBoxes(d as Draw, st as Climb.State, L as Array<Float>, ft as Boolean) as Array<Array<Float> > {
        var fs = L[0], font = d.semi(fs), inF = d.semi(Numbers.F32), inW = d.width(inF, "in");
        var cols = Numbers.gradeColumns(d, fs, L[1], L[3] > 0.5, ft), t = Numbers.gained(st, ft);
        var shown = Numbers.shownGrades(st), n = shown.size(), pitch = d.whole(fs * Numbers.GRADES_PITCH);
        var y0 = 0.5 - (n - 1) * pitch / 2 + Numbers.CAP * fs / 2, xr = L[2] - inW / 2 - Numbers.IN_GAP;
        var out = [] as Array<Array<Float> >;
        for (var k = 0; k < n; k++) {
            var r = Numbers.gradeText(t[shown[k]], true, ft), y = y0 + k * pitch;
            var w = d.width(font, r[0]) + (r[1].length() > 0 ? Numbers.UNIT_GAP + d.width(inF, r[1]) : 0.0);
            out.add([xr - w, y - Numbers.CAP * fs, L[2] + inW / 2 + Numbers.IN_GAP + cols[1], y, w, cols[0]] as Array<Float>);
        }
        return out;
    }

    // Through the climb of every part page 20 checks (GradesTest.parts), in metres and in feet, with
    // every row shown and with the zeros hidden: page 21 draws in page 20's layout (the same size and
    // columns whichever of the two is drawn first), every row's figures within the left column it
    // keeps for the widest, so nothing moves, and every row 6 % of the width clear of the edge.
    (:test)
    function pageTwentyOneFitsInPageTwentysLayout(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = parts();
        try {
            for (var p = 0; p < ps.size(); p++) {
                Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                var sts = GradesTest.states(), where = "part " + p + ": ";
                for (var u = 0; u < 2; u++) {
                    var ft = u == 1;
                    var first = [] as Array<Float>;
                    for (var z = 0; z < 2; z++) {
                        Numbers.showZero = z == 0;
                        Numbers.forget();
                        first = Numbers.gradesLayoutIn(d, sts[0], ft);
                        for (var s = 0; s < sts.size(); s++) {
                            var L = Numbers.gradesLayoutIn(d, sts[s], ft);
                            if (L[3] < 0.5) {
                                for (var i = 0; i < 5; i++) { Test.assertEqualMessage(L[i], first[i], where + "layout " + i + " at state " + s); }
                            }
                            var boxes = drawnBoxes(d, sts[s], L, ft);
                            for (var k = 0; k < boxes.size(); k++) {
                                var b = boxes[k], msg = where + (ft ? "feet" : "metres") + ", row " + k + " at state " + s;
                                Test.assertMessage(b[4] <= b[5] + 0.0001, msg + ": " + b[4] + " wider than the column " + b[5]);
                                Test.assertMessage(NumbersTest.boxClear(d, b, Numbers.FIT_R), msg + ": " + b);
                            }
                        }
                    }
                    logger.debug(where + (ft ? "feet" : "metres") + " at " + first[0]);
                }
            }
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        Numbers.showZero = true;
        // One layout for both pages: drawing page 21 first lays out what page 20 then draws with,
        // unchanged (the same array, not laid out again), and it is the layout page 20 lays out afresh.
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        var st = at(1000.0);
        Numbers.forget();
        Pages.drawPage(20, d, st);
        var a = Numbers.cache[Numbers.GRADES_KEY] as Array<Float>;
        Pages.drawPage(19, d, st);
        var b = Numbers.cache[Numbers.GRADES_KEY] as Array<Float>;
        Test.assertMessage(a == b, "page 20 draws with page 21's layout, not one of its own");
        Numbers.forget();
        Pages.drawPage(19, d, st);
        var fresh = Numbers.cache[Numbers.GRADES_KEY] as Array<Float>;
        for (var i = 0; i < 5; i++) { Test.assertEqualMessage(a[i], fresh[i], "page 21's layout is page 20's, " + i); }
        Numbers.forget();
        return true;
    }

    function parts() as Array<Array> { return GradesTest.parts(); }

    // Page 21 draws at every place, every row shown and the zeros hidden, on every part checked and the
    // route that dips below its head (a throw fails the test).
    (:test, :noreplay)
    function pageTwentyOneDrawsEverywhere(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = parts();
        try {
            for (var z = 0; z < 2; z++) {
                Numbers.showZero = z == 0;
                DescentTest.drawsEverywhere(DescentTest.dipRoute(), 20, 20);
                for (var p = 0; p < ps.size(); p++) {
                    Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                    var sts = GradesTest.states();
                    for (var s = 0; s < sts.size(); s++) { Pages.drawPage(20, d, sts[s]); }
                }
            }
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        Numbers.showZero = true;
        return true;
    }

    // Holding Up on page 21 opens page 20's menu, titled for metres (:zeroAscent), on the same choice:
    // Hide set here is Hide on page 20.
    (:test)
    function pageMenuIsPageTwentys(logger as Logger) as Boolean {
        try {
            Numbers.showZero = true;
            var f = FlowTest.flow();
            Test.assertMessage(!f.openPageMenu(Pages.ASCENT_GRADES_PAGE), "not before the start: the flow has the screen");
            f.feed.start(:head);
            Test.assertMessage(f.openPageMenu(Pages.ASCENT_GRADES_PAGE), "on page 21");
            var m = f.menu as FlowMenu;
            Test.assertEqualMessage(m.id, :zeroAscent, "page 21's title");
            Test.assertMessage(FlowTest.rows(m, [:showZero, :hideZero] as Array<Symbol>), "Show, Hide");
            Test.assertEqualMessage(m.sel, 0, "on Show, in use");
            f.press(:down);
            f.press(:start);
            Test.assertMessage(!Numbers.showZero && f.menu == null, "Hide, closed");
            Test.assertMessage(f.openPageMenu(Pages.GRADES_PAGE), "page 20's");
            Test.assertEqualMessage((f.menu as FlowMenu).sel, 1, "on Hide there too");
            f.press(:up);
            f.press(:start);
            Test.assertMessage(Numbers.showZero, "Show again");
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        return true;
    }

    // Holding Up on page 21, through the view and the delegate, opens its menu.
    (:test)
    function holdingUpOnPageTwentyOneOpensItsMenu(logger as Logger) as Boolean {
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r)), del = new Delegate(v);
        var fl = v.flow as FlowMenus;
        fl.feed.start(:head);
        v.page = Pages.ASCENT_GRADES_PAGE;
        Test.assertMessage(del.onMenu(), "taken on page 21");
        var m = fl.menu;
        Test.assertMessage(m != null && m.id == :zeroAscent, "page 21's menu");
        fl.press(:back);
        Test.assertMessage(fl.menu == null, "Back closes it");
        (v.feed as Feed).stop();
        return true;
    }
}
