using Toybox.Application;
using Toybox.Math;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// Page 20 (#68, design/page-20.md): the time spent in each grade, "{time} in {grade}", hardest first,
// as the tracker counted it (#171, GradeTimeTest); laid out once per part from the widest values, so
// nothing moves, 6 % of the width clear of the edge at every size the app builds for; its menu shows or
// hides the grades still at 0:00.
module GradesTest {

    // A route of sections [grade, guidebook minutes], each 100 m long and 50 m up.
    function graded(steps as Array<Array<Number> >) as Route {
        var sections = [] as Array<Dictionary>, len = 0;
        for (var i = 0; i < steps.size(); i++) {
            sections.add({"len" => 100, "up" => 50, "grade" => steps[i][0], "min" => steps[i][1],
                "name" => "S" + i, "side" => 0.0});
            len += 100;
        }
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "g", "name" => "Graded", "short" => "Graded",
            "sections" => sections, "points" => [
                {"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "top", "at" => len, "name" => "Top"}]}) as Route;
    }

    function daubenhorn() as Route {
        return Route.fromJson(WatchUi.loadResource(Rez.JsonData.daubenhorn) as Dictionary) as Route;
    }

    // The Sulzfluh is Premium's (#295): its route is declared on Premium's resource path and the unit
    // tests' (test.jungle), not Lite's nor Ferrata Demo's, so this and the helpers that climb it are
    // compiled into the unit tests' build alone: (:nophone), which every other build leaves out
    // (phone.jungle), as App's (:nophone) twins.
    (:nophone)
    function sulzfluh() as Route {
        return Route.fromJson(WatchUi.loadResource(Rez.JsonData.sulzfluh) as Dictionary) as Route;
    }

    // The parts checked, [route, part]: the demo's ferrata and approach (a walk alone), and the
    // Daubenhorn's and the Sulzfluh's ferratas (seven and five grades) and approaches.
    (:nophone)
    function parts() as Array<Array> {
        return [[RouteTest.demo(), :ferrata], [RouteTest.demo(), :approach], [daubenhorn(), :ferrata],
            [daubenhorn(), :approach], [sulzfluh(), :ferrata], [sulzfluh(), :approach]] as Array<Array>;
    }

    // The ferratas alone, for the layouts of pages 20 and 21: on the approach the pages draw the
    // ferrata (#90), so an approach's own layout is never drawn.
    (:nophone)
    function ferratas() as Array<Array> {
        return [[RouteTest.demo(), :ferrata], [daubenhorn(), :ferrata], [sulzfluh(), :ferrata]] as Array<Array>;
    }

    function at(d as Float, pace as Float) as Climb.State {
        return Climb.State.placed(d, Climb.heightAtDistance(d), Climb.minuteAtDistance(d) * pace, pace, 480.0, 25);
    }

    // The time counted in each grade (Numbers.gradeS, the tracker's, #171) set as a climb at st's pace
    // would have it, the guidebook's minutes done in each grade at that pace (Numbers.spent), to the
    // second; st returned.
    (:premium)
    function counted(st as Climb.State) as Climb.State {
        var m = Numbers.spent(st), s = new Array<Number>[13];
        for (var g = 0; g < 13; g++) { s[g] = Math.round(m[g] * 60).toNumber(); }
        Numbers.gradeS = s;
        return st;
    }

    // States along the part in use: every section's start, middle and end, at the guidebook's pace, and
    // the top once more at a pace that puts more than ten hours in the grade with the most minutes
    // (h:mm a digit wider).
    function states() as Array<Climb.State> {
        var out = [] as Array<Climb.State>;
        for (var i = 0; i < Climb.count(); i++) {
            var b = Climb.dAt(i).toFloat(), e = Climb.dAt(i + 1).toFloat();
            out.add(at(b, 1.0));
            out.add(at((b + e) / 2, 1.0));
            out.add(at(e - 0.5, 1.0));
        }
        // The guidebook's minutes in each grade over the whole part (Numbers.spent at the top, which is
        // Premium's, #295), at the guidebook's pace.
        var top = at(Climb.totalD().toFloat(), 1.0), t = new Array<Float>[13], most = 1.0;
        for (var g = 0; g < 13; g++) { t[g] = 0.0; }
        for (var i = 0; i < Climb.count(); i++) {
            var g = Climb.GRADE[i];
            if (g >= 0 && g <= 12) { t[g] += Climb.MIN[i].toFloat(); }
        }
        for (var g = 0; g < 13; g++) { if (t[g] > most) { most = t[g]; } }
        out.add(top);
        out.add(at(Climb.totalD().toFloat(), 700.0 / most));
        return out;
    }

    // states() thinned, for the tests that draw the climb through on every part (#217): every section's
    // start, at its boundary with the section before; the middle and the end of every third section
    // and of the last; and the top at both paces, states()'s last two (the widest values, which a test
    // of a layout holding still looks for).
    function sampled() as Array<Climb.State> {
        var all = states(), n = Climb.count(), out = [] as Array<Climb.State>;
        for (var i = 0; i < n; i++) {
            out.add(all[3 * i]);
            if (i % 3 == 0 || i == n - 1) { out.add(all[3 * i + 1]); out.add(all[3 * i + 2]); }
        }
        out.add(all[3 * n]);
        out.add(all[3 * n + 1]);
        return out;
    }

    // The rows as text: "{time} in {grade}" each, top to bottom.
    (:premium)
    function rows(st as Climb.State) as String {
        var t = Numbers.timeIn(st), shown = Numbers.shownGrades(st), s = "";
        for (var k = 0; k < shown.size(); k++) {
            s += (k > 0 ? ", " : "") + Numbers.hmm(t[shown[k]]) + " in " + Widgets.BOX_NAME[shown[k]];
        }
        return s;
    }

    // Page 20 follows page 19.
    (:premium, :test)
    function timePageFollowsPageNineteen(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.pageAt(Pages.GRADES_PAGE), 19, "page 20 at its place");
        Test.assertEqualMessage(Pages.pageAt(Pages.GRADES_PAGE - 1), Pages.LEFT + 3, "page 19L before it");
        return true;
    }

    // One row per grade the part has, hardest first; a walk is W, the last; a rest is no row (the
    // mock, owner 2026-11-22). The Daubenhorn has seven grades (on its approach page 20 shows them too,
    // ApproachTest.gradesNotStarted).
    (:premium, :test)
    function oneRowPerGradeHardestFirst(logger as Logger) as Boolean {
        Numbers.showZero = true;
        Climb.use(graded([[3, 10], [-1, 5], [0, 4], [5, 20], [3, 10], [12, 6]] as Array<Array<Number> >), :ferrata);
        Test.assertEqualMessage(rows(counted(at(0.0, 1.0))), "0:00 in F/G, 0:00 in C, 0:00 in B, 0:00 in W", "the grades, hardest first");
        Climb.use(daubenhorn(), :ferrata);
        Test.assertEqualMessage(Numbers.partGrades().toString(), [8, 7, 6, 5, 4, 3, 1].toString(), "the Daubenhorn's");
        return true;
    }

    // The time in a grade is the tracker's count (#171), not the guidebook's minutes at the pace: the
    // pace and the place change nothing of it (the estimate before it moved a grade done with the pace,
    // the review of PR #168); h:mm, past ten hours too.
    (:premium, :test)
    function timeSpentPerGrade(logger as Logger) as Boolean {
        Numbers.showZero = true;
        Climb.use(graded([[3, 10], [-1, 5], [5, 20], [3, 10]] as Array<Array<Number> >), :ferrata);
        Numbers.gradeS = [0, 0, 0, 1530, 0, 545, 0, 0, 0, 0, 0, 0, 0] as Array<Number>;
        Test.assertEqualMessage(rows(at(250.0, 1.0)), "0:09 in C, 0:26 in B", "halfway along C");
        Test.assertEqualMessage(rows(at(250.0, 1.5)), "0:09 in C, 0:26 in B", "at 1.5: the same");
        Test.assertEqualMessage(rows(at(400.0, 1.0)), "0:09 in C, 0:26 in B", "at the top: the same");
        Numbers.gradeS = [0, 0, 0, 48000, 0, 36000, 0, 0, 0, 0, 0, 0, 0] as Array<Number>;
        Test.assertEqualMessage(rows(at(400.0, 1.0)), "10:00 in C, 13:20 in B", "past ten hours");
        return true;
    }

    // With the menu's Hide, only the grades with time and the current one: the page grows as the climb
    // goes on, the rows centred again.
    (:premium, :test)
    function hideLeavesOutTheGradesAtZero(logger as Logger) as Boolean {
        try {
            Climb.use(graded([[3, 10], [-1, 5], [5, 20], [3, 10]] as Array<Array<Number> >), :ferrata);
            Numbers.showZero = false;
            Test.assertEqualMessage(rows(counted(at(0.0, 1.0))), "0:00 in B", "at the head: the current grade alone");
            Test.assertEqualMessage(rows(counted(at(150.0, 1.0))), "0:10 in B", "on the rest: none current");
            Test.assertEqualMessage(rows(counted(at(250.0, 1.0))), "0:10 in C, 0:10 in B", "in C");
            // On a rest before any grade has time, none would show: every row does (review of #168).
            Climb.use(graded([[-1, 5], [3, 10], [5, 10]] as Array<Array<Number> >), :ferrata);
            Test.assertEqualMessage(rows(counted(at(50.0, 1.0))), "0:00 in C, 0:00 in B", "on a first rest: every row");
            Numbers.showZero = true;
            Test.assertEqualMessage(rows(counted(at(50.0, 1.0))), "0:00 in C, 0:00 in B", "with Show, every grade");
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        return true;
    }

    // The choice is the showZeroRows property, the phone's setting too: what the menu writes is what
    // the app reads as it starts or the settings change. Premium's (Lite has not pages 20 and 21).
    (:test, :premium)
    function theChoiceIsAProperty(logger as Logger) as Boolean {
        try {
            Numbers.keepShowZero(false);
            Test.assertEqualMessage(Application.Properties.getValue(Numbers.SHOW_ZERO), false, "Hide written");
            Numbers.showZero = true;
            Numbers.loadShowZero();
            Test.assertMessage(!Numbers.showZero, "Hide read back");
            Numbers.keepShowZero(true);
            Numbers.showZero = false;
            Numbers.loadShowZero();
            Test.assertMessage(Numbers.showZero, "Show read back");
        } catch (e) {
            Numbers.keepShowZero(true);
            throw e;
        }
        return true;
    }

    // Each row's box at layout L, top to bottom, for n rows: from the widest the time can get to the
    // widest grade name, from the digits' top to the baseline.
    (:premium)
    function rowBoxes(d as Draw, L as Array<Float>, n as Number) as Array<Array<Float> > {
        var fs = L[0], cols = Numbers.gradeColumns(d, fs, L[1], L[3] > 0.5, L[4] > 0.5), inW = d.width(d.semi(Numbers.F32), "in");
        var pitch = d.whole(fs * Numbers.GRADES_PITCH), y0 = 0.5 - (n - 1) * pitch / 2 + Numbers.CAP * fs / 2, out = [] as Array<Array<Float> >;
        for (var k = 0; k < n; k++) {
            var y = y0 + k * pitch;
            out.add([L[2] - inW / 2 - Numbers.IN_GAP - cols[0], y - Numbers.CAP * fs, L[2] + inW / 2 + Numbers.IN_GAP + cols[1], y] as Array<Float>);
        }
        return out;
    }

    // Through the climb of every ferrata, the time counted as at each state's pace (counted), the layout
    // chosen at the start holds (the size, the grades' size and the "in" column) until a grade passes
    // ten hours; then it is chosen again for the wider time, as afresh, and kept for the rest of the
    // part, even should the time come back under (review of #168; a safeguard since #171: the time
    // counted never does within a part, and a resume or a new climb lays the page out afresh). Every row, all of them shown, keeps 6 % of the width clear of the edge.
    // The left column is as wide as the widest time or page 21's ascent in the unit shown, both units
    // checked: on the Daubenhorn in metres the times at 44 (0.1058), as in the mock (the simulator may
    // show feet). Logged: the size per part.
    (:premium, :test)
    function pageTwentyFitsAndHoldsStill(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = ferratas();
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var sts = states(), where = "part " + p + ": ", n = Numbers.partGrades().size();
            sts.add(at(Climb.totalD().toFloat(), 1.0));
            Numbers.forget();
            var first = Numbers.gradesLayout(d, counted(sts[0])), long = null as Array<Float>?;
            for (var s = 0; s < sts.size(); s++) {
                var L = Numbers.gradesLayout(d, counted(sts[s]));
                if (long == null && Numbers.longGrade(Numbers.timeIn(sts[s]))) {
                    Test.assertEqualMessage(L[3], 1.0, where + "chosen again past ten hours at state " + s);
                    Numbers.forget();
                    var fresh = Numbers.gradesLayout(d, sts[s]);
                    for (var i = 0; i < 5; i++) { Test.assertEqualMessage(L[i], fresh[i], where + "as afresh, " + i); }
                    long = L;
                } else if (long != null) {
                    for (var i = 0; i < 5; i++) { Test.assertEqualMessage(L[i], long[i], where + "kept past ten hours, " + i + " at state " + s); }
                } else {
                    for (var i = 0; i < 5; i++) { Test.assertEqualMessage(L[i], first[i], where + "layout " + i + " at state " + s); }
                }
                var boxes = rowBoxes(d, L, n);
                for (var k = 0; k < n; k++) {
                    Test.assertMessage(NumbersTest.boxClear(d, boxes[k], Numbers.FIT_R), where + "row " + k + " at state " + s + ": " + boxes[k]);
                }
            }
            Test.assertMessage(long != null, where + "a grade passed ten hours");
            // In either unit, whichever the watch shows: in metres the column is the mock's.
            Numbers.forget();
            var m = Numbers.gradesLayoutIn(d, counted(sts[0]), false);
            Numbers.forget();
            var f = Numbers.gradesLayoutIn(d, sts[0], true);
            for (var k = 0; k < n; k++) {
                Test.assertMessage(NumbersTest.boxClear(d, rowBoxes(d, m, n)[k], Numbers.FIT_R), where + "row " + k + " in metres");
                Test.assertMessage(NumbersTest.boxClear(d, rowBoxes(d, f, n)[k], Numbers.FIT_R), where + "row " + k + " in feet");
            }
            if (p == 1) { Test.assertEqualMessage(m[0], 0.1058, where + "the Daubenhorn in metres at 44"); }
            Numbers.forget();
            logger.debug(where + n + " rows at " + first[0] + " (" + m[0] + " in metres, " + f[0] + " in feet), grades at " + first[1] + ", \"in\" at " + first[2]);
        }
        return true;
    }

    // Page 20 draws at every place, every row shown and the zeros hidden, on every part checked and the
    // route that dips below its head (a throw fails the test).
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:premium, :test, :noreplay, :nodemo)
    function pageTwentyDrawsEverywhere(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = parts();
        try {
            for (var z = 0; z < 2; z++) {
                Numbers.showZero = z == 0;
                DescentTest.drawsEverywhere(DescentTest.dipRoute(), 19, 19);
                for (var p = 0; p < ps.size(); p++) {
                    Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                    var sts = states();
                    for (var s = 0; s < sts.size(); s++) { Pages.drawPage(19, d, counted(sts[s])); }
                }
            }
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        Numbers.showZero = true;
        return true;
    }

    // The page's menu (hold Up on page 20): GRADES (#58), whose first row opens ROWS at 0:00, Show or
    // Hide, on the one in use; Start on the other changes it and closes the menu, Back returns to
    // GRADES, and Back there closes it as it was. Not on another page, nor while the flow has the screen.
    (:premium, :test)
    function pageMenuShowsOrHidesTheZeros(logger as Logger) as Boolean {
        try {
            Numbers.showZero = true;
            var f = FlowTest.flow();
            Test.assertMessage(!f.openPageMenu(Pages.GRADES_PAGE), "not before the start: the flow has the screen");
            f.feed.start(:head);
            Test.assertMessage(!f.openPageMenu(Pages.GRADES_PAGE - 1), "not on page 19L");
            Test.assertMessage(f.openPageMenu(Pages.GRADES_PAGE), "on page 20");
            var g = f.menu as FlowMenu;
            Test.assertEqualMessage(g.id, :grades, "the page's menu");
            Test.assertMessage(FlowTest.rows(g, [:zeroChoice, :scaleChoice, :askChoice] as Array<Symbol>), "Rows at 0:00, Scale, Ask (#232)");
            Test.assertEqualMessage(g.items[0].label, "Rows at 0:00", "the rows' label");
            Test.assertEqualMessage(g.sel, 0, "on the rows");
            f.press(:start);
            var m = f.menu as FlowMenu;
            Test.assertEqualMessage(m.id, :zeroRows, "the rows' choice");
            Test.assertMessage(FlowTest.rows(m, [:showZero, :hideZero] as Array<Symbol>), "Show, Hide");
            Test.assertEqualMessage(m.sel, 0, "on Show, in use");
            Test.assertMessage(!f.feed.paused(), "the climb goes on");
            f.press(:down);
            f.press(:start);
            Test.assertMessage(!Numbers.showZero, "Hide");
            Test.assertMessage(f.menu == null, "closed");
            Test.assertMessage(f.openPageMenu(Pages.GRADES_PAGE), "again");
            f.press(:start);
            Test.assertEqualMessage((f.menu as FlowMenu).sel, 1, "on Hide, in use");
            f.press(:up);
            f.press(:back);
            Test.assertMessage(!Numbers.showZero, "Back changes nothing");
            Test.assertEqualMessage((f.menu as FlowMenu).id, :grades, "Back returns to GRADES");
            f.press(:back);
            Test.assertMessage(f.menu == null, "and Back there closes it");
            f.openPageMenu(Pages.GRADES_PAGE);
            f.press(:start);
            f.press(:up);
            f.press(:start);
            Test.assertMessage(Numbers.showZero, "Show again");
        } catch (e) {
            Numbers.showZero = true;
            throw e;
        }
        return true;
    }

    // The grade scale in the same menu (#58): Scale opens SCALE, A to F or K1 to K6, on the one in use;
    // Start on the other sets it for every page and closes the menu, Back changes nothing. Page 21's
    // menu is the same, its rows' label at 0 m.
    (:premium, :test)
    function pageMenuSwitchesTheScale(logger as Logger) as Boolean {
        try {
            Widgets.kScale = false;
            var f = FlowTest.flow();
            f.feed.start(:head);
            Test.assertMessage(f.openPageMenu(Pages.ASCENT_GRADES_PAGE), "on page 21");
            var g = f.menu as FlowMenu;
            Test.assertEqualMessage(g.id, :gradesAscent, "page 21's menu");
            Test.assertEqualMessage(g.items[0].label, "Rows at 0 m", "the rows' label at 0 m");
            f.press(:down);
            f.press(:start);
            var m = f.menu as FlowMenu;
            Test.assertEqualMessage(m.id, :gradeScale, "the scale's choice");
            Test.assertMessage(FlowTest.rows(m, [:scaleAf, :scaleK] as Array<Symbol>), "A to F, K1 to K6");
            Test.assertEqualMessage(m.sel, 0, "on A to F, in use");
            f.press(:down);
            f.press(:back);
            Test.assertMessage(!Widgets.kScale, "Back changes nothing");
            f.press(:start);
            f.press(:down);
            f.press(:start);
            Test.assertMessage(Widgets.kScale, "K");
            Test.assertMessage(f.menu == null, "closed");
            Test.assertEqualMessage(Widgets.gradeName(6), "K3/4", "the pages name C/D K3/4");
            f.openPageMenu(Pages.GRADES_PAGE);
            f.press(:down);
            f.press(:start);
            Test.assertEqualMessage((f.menu as FlowMenu).sel, 1, "on K, in use, from page 20 too");
            f.press(:up);
            f.press(:start);
            Test.assertMessage(!Widgets.kScale, "A to F again");
        } catch (e) {
            Widgets.kScale = false;
            throw e;
        }
        return true;
    }

    // Holding Up on page 20 (the delegate's menu behaviour, through the view) opens its menu; on
    // another page the view opens none (Ask is the delegate's then).
    (:premium, :test)
    function holdingUpOnPageTwentyOpensItsMenu(logger as Logger) as Boolean {
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r)), del = new Delegate(v);
        var fl = v.flow as FlowMenus;
        fl.feed.start(:head);
        v.page = Pages.GRADES_PAGE - 1;
        Test.assertMessage(!v.openPageMenu(), "none on page 19L");
        v.page = Pages.GRADES_PAGE;
        Test.assertMessage(del.onMenu(), "taken on page 20");
        var m = fl.menu;
        Test.assertMessage(m != null && m.id == :grades, "page 20's menu");
        Test.assertMessage(v.flowOnScreen(), "on the screen");
        fl.press(:back);
        Test.assertMessage(fl.menu == null, "Back closes it");
        (v.feed as Feed).stop();
        return true;
    }
}
