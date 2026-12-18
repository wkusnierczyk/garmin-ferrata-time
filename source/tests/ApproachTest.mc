using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;
import Toybox.Test;

// Pages 1 to 7 and 12 to 21 on the approach (#90; design/real-functionality.md, "On the approach"):
// the ferrata not started, walking current, the head as the next point on pages 1 to 15; pages 16
// to 21 as at the head, with no head. Checked on what the pages draw (NextTest.RecDraw). And no page
// divides by a part's height when it gains none (Climb.totalU, its guard gone).
module ApproachTest {

    // The pages with an approach state, by their number less 1.
    const PAGES = [0, 1, 2, 3, 4, 5, 6, 11, 12, 13, 14] as Array<Number>;

    // The texts drawn, a letter-spaced word's letters joined back into the word.
    function words(d as NextTest.RecDraw) as Array<String> {
        var out = [] as Array<String>, word = "", last = -1.0;
        for (var i = 0; i < d.strs.size(); i++) {
            var s = d.strs[i], t = d.texts[i];
            if (s.length() == 1 && word.length() > 0 && (t[0] - last).abs() < 0.01) {
                word += s;
            } else {
                if (word.length() > 0) { out.add(word); }
                word = s;
            }
            last = t[2] + d.SPACING;
            if (s.length() > 1) { out.add(word); word = ""; }
        }
        if (word.length() > 0) { out.add(word); }
        return out;
    }

    function holds(list as Array<String>, s as String) as Boolean { return list.indexOf(s) >= 0; }

    // On every page with an approach state: HEAD, the box W and the ferrata's first grade drawn, no
    // NOW, and the approach's part in use again after (everythingOnTheScreen).
    function checkPage(d as NextTest.RecDraw, page as Number, first as String, len as Array<Number>, n as Number,
            where as String) as Void {
        var w = words(d);
        Test.assertMessage(mentions(w, "HEAD"), where + ": HEAD " + w);
        Test.assertMessage(!mentions(w, "NOW"), where + ": no NOW");
        // Page 15 shows the ferrata's first section in its own box; the others walking, W.
        if (page != 14) { Test.assertMessage(holds(w, "W"), where + ": W"); }
        Test.assertMessage(hasStart(w, first), where + ": the first grade " + first + " in " + w);
        Test.assertMessage(!Climb.FERRATA && Climb.LEN == len && Climb.count() == n, where + ": the approach back in use");
    }

    // Whether a word drawn has s in it (page 15 joins its words with a dot: "HEAD · REST").
    function mentions(list as Array<String>, s as String) as Boolean {
        for (var i = 0; i < list.size(); i++) { if (list[i].find(s) != null) { return true; } }
        return false;
    }

    function hasStart(list as Array<String>, s as String) as Boolean {
        for (var i = 0; i < list.size(); i++) {
            if (list[i].length() >= s.length() && s.equals(list[i].substring(0, s.length()))) { return true; }
        }
        return false;
    }

    // Everything the pages draw on the approach stays on the round screen (within half its width of
    // the centre, a pixel's leeway), on the demo's and the Daubenhorn's approaches in metres and on the
    // demo's in feet too; and every page draws what checkPage looks for.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function everythingOnTheScreen(logger as Logger) as Boolean {
        var parts = GradesTest.parts(), d = NextTest.recorder(), px = 1.0 / d.w;
        Numbers.toHead = null;
        for (var r = 0; r < 2 * parts.size(); r++) {
            // In either unit, set here, not the simulator's; feet on the demo's only, and not the
            // Sulzfluh's (RoutesTest draws it), for the test's time.
            if (parts[r / 2][1] != :approach || (r % 2 == 1 && r / 2 > 1) || r / 2 > 3) { continue; }
            Widgets.feetSet = r % 2 == 1;
            Climb.use(parts[r / 2][0] as Route, :ferrata);
            var first = Widgets.BOX_NAME[Widgets.section(0, false)];
            Climb.use(parts[r / 2][0] as Route, :approach);
            var len = Climb.LEN, n = Climb.count();
            // The figures are laid out from their widest, so one place stands for all.
            var places = [Climb.totalD() / 2.0] as Array<Float>;
            for (var s = 0; s < places.size(); s++) {
                for (var p = 0; p < PAGES.size(); p++) {
                    if (!PagesTest.inBuild(PAGES[p])) { continue; }
                    d.reset();
                    Pages.drawPage(PAGES[p], d, PagesTest.at(places[s]));
                    checkPage(d, PAGES[p], first, len, n, "part " + r + ", page " + (PAGES[p] + 1));
                    for (var t = 0; t < d.texts.size(); t++) {
                        var b = d.texts[t];
                        Test.assertMessage(NumbersTest.boxClear(d, b, 0.5 + px),
                            "part " + r + ", page " + (PAGES[p] + 1) + ": " + d.strs[t] + " at " + b);
                    }
                }
            }
        }
        Widgets.feetSet = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Pages 5 to 7: the HEAD line keeps 6 % of the width clear of the edge, as drawn, its five parts
    // in one line (HEAD, in, the distance, its unit, the time), and holds still as the climber walks.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function headRowClearAndStill(logger as Logger) as Boolean {
        var parts = GradesTest.parts(), d = NextTest.recorder(), px = 1.0 / d.w;
        Numbers.toHead = null;
        for (var r = 0; r < parts.size(); r++) {
            if (parts[r][1] != :approach) { continue; }
            Climb.use(parts[r][0] as Route, :approach);
            for (var page = 4; page <= 6; page++) {
                var ends = null as Array<Float>?;
                for (var s = 0; s <= 1; s++) {
                    d.reset();
                    Pages.drawPage(page, d, PagesTest.at((Climb.totalD() * s).toFloat()));
                    var i = d.strs.indexOf("HEAD"), where = "part " + r + ", page " + (page + 1) + " at " + s;
                    Test.assertMessage(i >= 0 && i + 4 < d.strs.size(), where + ": the line");
                    Test.assertEqualMessage(d.strs[i + 1], "in", where);
                    var b = d.texts[i];
                    for (var k = 1; k <= 4; k++) { b = NextTest.union(b, d.texts[i + k]); }
                    // 6 % clear where one of its sizes is; on page 7, high on the screen, a long line at
                    // the smallest (the mock's rule) may come nearer the edge, but stays on the screen.
                    Test.assertMessage(NumbersTest.boxClear(d, b, (page == 6 ? 0.5 : 0.44) + px), where + ": clear of the edge " + b);
                    // The line's start, and the time's, hold still.
                    var at = [d.texts[i][0], d.texts[i + 4][0]] as Array<Float>;
                    if (ends == null) { ends = at; }
                    Test.assertMessage((at[0] - (ends as Array<Float>)[0]).abs() < 0.0001, where + ": HEAD still");
                    Test.assertMessage((at[1] - (ends as Array<Float>)[1]).abs() < 0.0001, where + ": the time still");
                }
            }
        }
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // The ascent not started (page 12's along the gauge's gap): 0 and the ferrata's whole ascent, not
    // the approach's. Premium's, as page 12 is (#295).
    (:test, :premium)
    function ascentNotStarted(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn(), d = NextTest.recorder();
        Climb.use(r, :ferrata);
        var total = Widgets.ascentHeight(Climb.netAt(Climb.count()).toFloat(), Widgets.feet()).format("%d");
        Climb.use(r, :approach);
        Numbers.toHead = null;
        Pages.drawPage(11, d, PagesTest.at(Climb.totalD() / 2.0));
        Test.assertMessage(d.strs.indexOf("0") >= 0 && d.strs.indexOf(total) >= 0, "0 and " + total + " in " + d.strs);
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // The distance to the head as the pages write it: metres to 10 m under 995, then kilometres to one
    // place; feet to 10 ft under 995 ft, then miles.
    (:test)
    function headDistances(logger as Logger) as Boolean {
        var cases = [[80.0, false, "80", "m"], [994.0, false, "990", "m"], [995.0, false, "1.0", "km"],
            [2400.0, false, "2.4", "km"], [-5.0, false, "0", "m"], [100.0, true, "330", "ft"],
            [400.0, true, "0.2", "mi"]] as Array<Array>;
        for (var i = 0; i < cases.size(); i++) {
            var c = cases[i], got = Flow.toHead(c[0] as Float, c[1] as Boolean);
            Test.assertEqualMessage(got[0], c[2] as String, "case " + i);
            Test.assertEqualMessage(got[1], c[3] as String, "case " + i);
        }
        return true;
    }

    // The time and distance the pages show are the approach's left (Numbers.approachLeft): from the
    // tracker where it gives them, as the approach's own screen.
    (:test)
    function figuresFromTheTracker(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        Climb.use(RouteTest.demo(), :approach);
        Numbers.toHead = [2400.0, 36.0];
        Pages.drawPage(4, d, PagesTest.at(10.0));
        Numbers.toHead = null;
        var dist = Flow.toHead(2400.0, Widgets.feet());
        Test.assertMessage(d.strs.indexOf(dist[0]) >= 0 && d.strs.indexOf(dist[1]) >= 0 && d.strs.indexOf("0:36") >= 0,
            dist[0] + " " + dist[1] + " 0:36 in " + d.strs);
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Page 15 on the approach steps through the ferrata's sections, from its first.
    (:premium, :test)
    function sectionPreviewOnTheFerrata(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        var n = Climb.count();
        Climb.use(RouteTest.demo(), :approach);
        Test.assertEqualMessage(Pages.sectionCount(), n, "the ferrata's sections");
        Test.assertEqualMessage(Pages.climberSection(PagesTest.at(10.0)), 0, "from its first");
        Test.assertMessage(!Climb.FERRATA, "the approach back in use");
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // A start far from the head (GPS gives the straight line to it, unbounded): 15 km, in either unit.
    // The figures are laid out wider rather than running into their neighbours: on pages 1, 5 and 7
    // the number ends before its unit starts, on 5 and 7 "in" ends before the number starts; page 1's
    // mark stays on the screen, page 3's group keeps its margin and page 5's line 6 % clear. Page 7's
    // line, high on the screen, is the owner's to place (design/page-7.md): not checked against the edge.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function farFromTheHead(logger as Logger) as Boolean {
        var d = NextTest.recorder(), px = 1.0 / d.w;
        Climb.use(RouteTest.demo(), :approach);
        Numbers.toHead = [15000.0, 30.0];
        for (var u = 0; u < 2; u++) {
            var ft = u == 1;
            Widgets.feetSet = ft;
            var dist = Flow.toHead(15000.0, ft), pages = [0, 2, 4, 6] as Array<Number>;
            for (var p = 0; p < pages.size(); p++) {
                var page = pages[p], where = (ft ? "feet" : "metres") + ", page " + (page + 1);
                d.reset();
                Pages.drawPage(page, d, PagesTest.at(10.0));
                if (page == 2) {
                    Test.assertMessage(d.strs.indexOf(" " + dist[0] + " " + dist[1]) >= 0, where + ": the next line in " + d.strs);
                } else {
                    var n = d.strs.indexOf(dist[0]);
                    Test.assertMessage(n > 0 && d.strs[n + 1].equals(dist[1]), where + ": " + dist[0] + " " + dist[1] + " in " + d.strs);
                    Test.assertMessage(d.texts[n][2] <= d.texts[n + 1][0] + px, where + ": the number before its unit");
                    if (page != 0) {
                        Test.assertMessage(d.texts[n - 1][2] <= d.texts[n][0] + px, where + ": \"in\" before the number");
                    }
                }
                if (page == 6) { continue; }
                var r = page == 4 ? 0.44 : (page == 2 ? 0.5 - Widgets.GROUP_MARGIN : 0.5);
                for (var t = 0; t < d.texts.size(); t++) {
                    Test.assertMessage(NumbersTest.boxClear(d, d.texts[t], r + px), where + ": " + d.strs[t] + " at " + d.texts[t]);
                }
            }
        }
        Widgets.feetSet = null;
        Numbers.toHead = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // No climber outline on the route drawings on the approach (pages 1 to 4, 12 and 13), nothing in
    // the climber's orange but the ascent's ring; on the ferrata page 1 draws one.
    (:test)
    function noOutlineOnTheApproach(logger as Logger) as Boolean {
        var d = NextTest.recorder(), pages = [0, 1, 2, 3, 11, 12] as Array<Number>;
        Numbers.toHead = null;
        Climb.use(RouteTest.demo(), :approach);
        for (var p = 0; p < pages.size(); p++) {
            if (!PagesTest.inBuild(pages[p])) { continue; }
            d.reset();
            Pages.drawPage(pages[p], d, PagesTest.at(30.0));
            Test.assertEqualMessage(d.climber, 0, "page " + (pages[p] + 1));
        }
        Climb.use(RouteTest.demo(), :ferrata);
        d.reset();
        Pages.drawPage(0, d, PagesTest.at(Climb.totalD() / 2.0));
        Test.assertMessage(d.climber > 0, "the ferrata's outline is counted");
        return true;
    }

    // Page 2: the half-transparent box covers the head's mark, the word and the figures.
    (:test)
    function pageTwoGroundCoversTheMark(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        Numbers.toHead = null;
        Climb.use(RouteTest.demo(), :approach);
        Pages.drawPage(1, d, PagesTest.at(30.0));
        Test.assertEqualMessage(d.shades.size(), 1, "one box");
        var g = d.shades[0], h = d.strs.indexOf("H");
        Test.assertMessage(h >= 0, "the mark drawn");
        for (var t = h; t < d.texts.size(); t++) {
            var b = d.texts[t];
            Test.assertMessage(b[0] >= g[0] && b[2] <= g[2] && b[1] >= g[1] && b[3] <= g[3], d.strs[t] + " at " + b + " in " + g);
        }
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Pages 5 and 6: nothing below the W box but the HEAD line; the lowest altitude is at W's top, the
    // head's (page 5) or 0 (page 6).
    (:test)
    function columnFromTheHead(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        Widgets.feetSet = false;
        Climb.use(RouteTest.demo(), :ferrata);
        var head = Widgets.borderAltitude(0, false).format("%d");
        Climb.use(RouteTest.demo(), :approach);
        Numbers.toHead = null;
        for (var page = 4; page <= 5; page++) {
            d.reset();
            Pages.drawPage(page, d, PagesTest.at(30.0));
            // The W box: the tallest box drawn.
            var w = d.shapes[0];
            for (var k = 1; k < d.shapes.size(); k++) { if (d.shapes[k][3] - d.shapes[k][1] > w[3] - w[1]) { w = d.shapes[k]; } }
            for (var k = 0; k < d.shapes.size(); k++) {
                Test.assertMessage(d.shapes[k][1] < w[3] - 0.001, "page " + (page + 1) + ": a box below W at " + d.shapes[k]);
            }
            // The lowest altitude above W's bottom.
            var low = "", y = 0.0;
            for (var t = 0; t < d.texts.size(); t++) {
                if (d.texts[t][3] < w[3] && d.texts[t][3] > y && !d.strs[t].equals("m") && !d.strs[t].equals("W")) {
                    low = d.strs[t];
                    y = d.texts[t][3];
                }
            }
            Test.assertEqualMessage(low, page == 4 ? head : "0", "page " + (page + 1) + ": the altitude at W's top");
        }
        Widgets.feetSet = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Page 15 on the approach: the first section's foot shows the distance and the time to the head,
    // not its altitude (below the box; above it when the section descends); the next section shows
    // both its altitudes, as on the ferrata.
    (:premium, :test)
    function sectionPreviewFoot(logger as Logger) as Boolean {
        var d = NextTest.recorder(), routes = [RouteTest.demo(), descentFirst()] as Array<Route>;
        Widgets.feetSet = false;
        Numbers.toHead = null;
        for (var r = 0; r < routes.size(); r++) {
            Climb.use(routes[r], :ferrata);
            var down = Climb.descends(0), first = Pages.sectionLines(0, false), second = Pages.sectionLines(1, false);
            Climb.use(routes[r], :approach);
            var st = PagesTest.at(30.0), h = Numbers.approachLeft(st), time = Numbers.hmm(h[1]);
            var foot = down ? first[0] : first[1], top = down ? first[1] : first[0];
            for (var sel = 0; sel <= 1; sel++) {
                var where = "route " + r + ", section " + sel;
                Pages.selected = sel;
                d.reset();
                Pages.drawPage(14, d, st);
                var t = d.strs.indexOf(time);
                if (sel == 0) {
                    Test.assertMessage(t >= 0, where + ": the time " + time + " in " + d.strs);
                    Test.assertMessage(down ? d.texts[t][3] < 0.5 : d.texts[t][3] > 0.5, where + ": in the foot's place");
                    Test.assertMessage(d.strs.indexOf(foot.format("%d")) < 0, where + ": no foot altitude");
                    Test.assertMessage(d.strs.indexOf(top.format("%d")) >= 0, where + ": the top's altitude");
                } else {
                    Test.assertMessage(t < 0, where + ": no time");
                    Test.assertMessage(d.strs.indexOf(second[0].format("%d")) >= 0 && d.strs.indexOf(second[1].format("%d")) >= 0,
                        where + ": both altitudes in " + d.strs);
                }
            }
        }
        Pages.selected = -1;
        Widgets.feetSet = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // A route whose ferrata starts going down from the head, after a walk.
    function descentFirst() as Route {
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "dd", "name" => "Down first", "short" => "Down",
            "approach" => [{"len" => 200, "up" => 30, "grade" => 0, "min" => 20, "name" => "Walk", "side" => 0.0}],
            "sections" => [{"len" => 60, "up" => -20, "grade" => 3, "min" => 10, "name" => "Down", "side" => 0.3},
                {"len" => 150, "up" => 140, "grade" => 5, "min" => 40, "name" => "Wall", "side" => -0.3}],
            "points" => [{"kind" => "approach", "at" => -200, "type" => "Car park", "name" => "Car park"},
                {"kind" => "head", "at" => 0, "alt" => 1500, "name" => "Head"},
                {"kind" => "top", "at" => 210, "name" => "Top"}]}) as Route;
    }


    // Pages 1 and 2: the head's mark, HEAD at the figures' size over them (owner, 2026-11-30), stays
    // right of the ascent's ring and on the screen, at the rule's widest and for a start 15 km out, in
    // either unit.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function headMarkClearOfTheAscent(logger as Logger) as Boolean {
        var d = NextTest.recorder(), px = 1.0 / d.w;
        Climb.use(RouteTest.demo(), :approach);
        var heads = [null, [15000.0, 30.0]] as Array<[Float, Float]?>;
        for (var c = 0; c < 4; c++) {
            Widgets.feetSet = c % 2 == 1;
            Numbers.toHead = heads[c / 2];
            for (var page = 0; page <= 1; page++) {
                d.reset();
                Pages.drawPage(page, d, PagesTest.at(10.0));
                var line = Pages.profileLeft(d) + Widgets.RING_OUTER, h = d.strs.indexOf("H"), where = "case " + c + ", page " + (page + 1);
                Test.assertMessage(h >= 0, where + ": the mark");
                for (var t = h; t < d.texts.size(); t++) {
                    var b = d.texts[t];
                    Test.assertMessage(b[0] >= line - px, where + ": " + d.strs[t] + " right of the ascent at " + b);
                    Test.assertMessage(NumbersTest.boxClear(d, b, 0.5 + px), where + ": " + d.strs[t] + " on the screen at " + b);
                }
            }
        }
        Widgets.feetSet = null;
        Numbers.toHead = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }


    // ---------------------------------------------------------------- pages 16 to 21 (#90, part 2)

    // Pages 16 to 19 on the approach: 0 of the ferrata's distance, ascent and time (owner, 2026-11-25),
    // the time 0:00 though the activity has run, of the ferrata's guidebook time at the pace it starts
    // with (Numbers.startPace, not the approach's: owner, PR #198, Q47);
    // no head; the approach's part back in use after. In metres and in feet.
    (:test)
    function progressNotStarted(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn(), d = NextTest.recorder();
        try {
            for (var u = 0; u < 2; u++) {
                var ft = u == 1, k0 = ft ? Numbers.FEET : 1.0, unit = ft ? "ft" : "m";
                Widgets.feetSet = ft;
                Climb.use(r, :ferrata);
                var path = Numbers.int(Widgets.pathAt(Climb.count()) * k0), up = Numbers.int(Climb.totalU() * k0);
                var time = Numbers.hmm(Climb.totalM() * 1.25);
                Climb.use(r, :approach);
                var len = Climb.LEN;
                Numbers.toHead = null;
                Numbers.activeMin = 50.0;
                Numbers.startPace = 1.25;
                var st = Climb.State.placed(Climb.totalD() / 2.0, 0.0, 50.0, 1.5, 480.0, 25);
                var totals = [path, up, time] as Array<String>, done = ["0", "0", "0:00"] as Array<String>;
                for (var page = 15; page <= 18; page++) {
                    if (!PagesTest.inBuild(page)) { continue; }
                    d.reset();
                    Pages.drawPage(page, d, st);
                    var where = "page " + (page + 1) + " in " + unit;
                    for (var k = 0; k < 3; k++) {
                        if (page > 15 && k != page - 16) { continue; }
                        Test.assertMessage(d.strs.indexOf(totals[k]) >= 0, where + ": the ferrata's " + totals[k] + " in " + d.strs);
                        Test.assertMessage(d.strs.indexOf(done[k]) >= 0, where + ": " + done[k] + " done in " + d.strs);
                    }
                    if (page != 18) {
                        Test.assertMessage(d.strs.indexOf(unit) >= 0 && d.strs.indexOf(ft ? "m" : "ft") < 0, where + ": the unit");
                    }
                    Test.assertMessage(!mentions(words(d), "HEAD"), where + ": no head");
                    Test.assertMessage(d.strs.indexOf("0:50") < 0, where + ": not the activity's time");
                    Test.assertMessage(!Climb.FERRATA && Climb.LEN == len, where + ": the approach back in use");
                }
                // Pages 16L to 19L (#202): nothing done, so the whole of each total left.
                for (var page = Pages.LEFT; page <= Pages.LEFT + 3; page++) {
                    if (!PagesTest.inBuild(page)) { continue; }
                    d.reset();
                    Pages.drawPage(page, d, st);
                    var where = "page " + (page - Pages.LEFT + 16) + "L in " + unit;
                    Test.assertMessage(d.strs.indexOf("LEFT") >= 0, where + ": the title");
                    for (var k = 0; k < 3; k++) {
                        if (page > Pages.LEFT && k != page - Pages.LEFT - 1) { continue; }
                        var n = 0;
                        for (var t = 0; t < d.strs.size(); t++) { if (d.strs[t].equals(totals[k])) { n++; } }
                        Test.assertMessage(n >= 2, where + ": the ferrata's " + totals[k] + " left of " + totals[k] + " in " + d.strs);
                    }
                    Test.assertMessage(!mentions(words(d), "HEAD"), where + ": no head");
                    Test.assertMessage(!Climb.FERRATA && Climb.LEN == len, where + ": the approach back in use");
                }
            }
        } catch (e) {
            Widgets.feetSet = null;
            Numbers.activeMin = 0.0;
            Numbers.startPace = 1.0;
            Climb.use(RouteTest.demo(), :ferrata);
            throw e;
        }
        Widgets.feetSet = null;
        Numbers.activeMin = 0.0;
        Numbers.startPace = 1.0;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Across the head (owner, PR #198, Q47 and Q48): the approach's last frame and the ferrata's first
    // show pages 16 to 19 alike, and pages 16L to 19L (#202): the whole totals left on both. The approach walked at 2.5 times the guidebook's pace, then the
    // ferrata started from the tracker (Tracker.startAscent): the time done 0:00 on both (the ferrata's
    // own active time, not the activity's), the totals the same (the ferrata's at its starting pace,
    // not the approach's), and pages 16 to 19's sizes the same.
    (:test)
    function nothingJumpsAtTheHead(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        Widgets.feetSet = false;
        try {
            var t = new Tracker(RouteTest.demo());
            t.start(:approachPoint, TrackerTest.at(0, 1270.0));
            // A fix that moves (the demo route has no coordinates, so it moves nothing else): 1.9 m up
            // every 3 minutes alone would read as standing still, a rest out of the pace (#208).
            for (var m = 3; m <= 30; m += 3) { t.update(TrackerTest.walk(m, 1270.0 + m * 19 / 30.0)); }
            Test.assertMessage(t.pace > 2.0 && !Climb.FERRATA, "on the approach at its own pace: " + t.pace);
            var frames = [] as Array<Array>;
            for (var f = 0; f < 2; f++) {
                if (f == 1) { t.startAscent(TrackerTest.at(31, 1290.0)); }
                Numbers.fromTracker(t, t.basePace);
                var st = t.state(), rows = [] as Array<String>, sizes = [] as Array<Float>;
                for (var page = 15; page <= 18; page++) {
                    if (!PagesTest.inBuild(page)) { continue; }
                    d.reset();
                    Pages.drawPage(page, d, st);
                    d.reset();
                    Pages.drawPage(Pages.LEFT + page - 15, d, st);
                }
                // The sizes the pages chose: the ferrata's, kept in its part on the approach.
                var cache = f == 0 ? (Pages.ferrataPart as Pages.Part).numbers : Numbers.cache;
                // Lite draws page 16's alone (#295).
                for (var k = 0; k < (Edition.isPremium() ? 4 : 1); k++) { sizes.add((cache[k] as Array<Float>)[0]); }
                // The rows as the pages draw them: on the approach on the state they draw, the
                // ferrata's part in use (Pages.drawPage).
                var shown = st, mine = null as Pages.Part?;
                if (f == 0) {
                    var h = Numbers.approachLeft(st);
                    mine = Pages.ferrataIn();
                    shown = Pages.approachState(st, h);
                }
                for (var k = 0; k < 3; k++) {
                    var r = Numbers.row(shown, k);
                    rows.add(r[0]);
                    rows.add(r[1]);
                }
                for (var k = 0; k < 3; k++) { rows.add(Numbers.leftRow(shown, k)[0]); }
                if (mine != null) { Pages.ferrataOut(mine); }
                frames.add([rows, sizes] as Array);
            }
            var a = frames[0][0] as Array<String>, b = frames[1][0] as Array<String>;
            Test.assertEqualMessage(a[4], "0:00", "0:00 done on the approach");
            for (var i = 0; i < 9; i++) { Test.assertEqualMessage(b[i], a[i], "row value " + i + ": " + a + " then " + b); }
            for (var k = 0; k < 3; k++) { Test.assertEqualMessage(a[6 + k], a[2 * k + 1], "the whole " + a[2 * k + 1] + " left at the head"); }
            var sa = frames[0][1] as Array<Float>, sb = frames[1][1] as Array<Float>;
            for (var k = 0; k < sa.size(); k++) { Test.assertEqualMessage(sb[k], sa[k], "page " + (16 + k) + "'s size"); }
        } catch (e) {
            Widgets.feetSet = null;
            Numbers.activeMin = 0.0;
            Numbers.startPace = 1.0;
            Numbers.toHead = null;
            Climb.use(RouteTest.demo(), :ferrata);
            throw e;
        }
        Widgets.feetSet = null;
        Numbers.activeMin = 0.0;
        Numbers.startPace = 1.0;
        Numbers.toHead = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Pages 20 and 21 on the approach: the ferrata's grades, every one at 0:00 or 0 m, none current (all
    // at the zero tone), no row for the approach's walk or the head (owner, 2026-11-25); with Hide too,
    // as none is reached, every row. Page 21 in feet too: its unit, and the ferrata's layout for feet.
    (:premium, :test)
    function gradesNotStarted(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn(), d = NextTest.recorder();
        Widgets.feetSet = false;
        Climb.use(r, :ferrata);
        var grades = Numbers.partGrades();
        Climb.use(r, :approach);
        Numbers.toHead = null;
        var st = PagesTest.at(Climb.totalD() / 2.0), zero = Numbers.GRADE_TONE[2];
        try {
            for (var c = 0; c < 5; c++) {
                Numbers.showZero = c < 2 || c == 4;
                var ft = c == 4, page = ft ? 20 : 19 + c % 2;
                Widgets.feetSet = ft;
                var where = "page " + (page + 1) + (c < 2 || ft ? ", Show" : ", Hide") + (ft ? ", feet" : "");
                d.reset();
                Pages.drawPage(page, d, st);
                var figure = page == 19 ? "0:00" : "0", n = 0, names = 0;
                for (var t = 0; t < d.strs.size(); t++) {
                    var s = d.strs[t];
                    if (s.equals(figure)) { n++; }
                    Test.assertMessage(!s.equals("W") && !s.equals("HEAD"), where + ": " + s);
                    for (var k = 0; k < grades.size(); k++) {
                        var g = grades[k];
                        if (!s.equals(Widgets.BOX_NAME[g])) { continue; }
                        names++;
                        Test.assertEqualMessage(d.cols[t], d.dimmed(d.grade(g, false), zero, 2), where + ": " + s + " not current");
                    }
                }
                Test.assertEqualMessage(n, grades.size(), where + ": every grade at " + figure);
                Test.assertEqualMessage(names, grades.size(), where + ": the ferrata's grades");
                if (page == 20) {
                    var unit = ft ? "ft" : "m";
                    Test.assertMessage(d.strs.indexOf(unit) >= 0 && d.strs.indexOf(ft ? "m" : "ft") < 0, where + ": in " + unit);
                    var L = (Pages.ferrataPart as Pages.Part).numbers[Numbers.GRADES_KEY] as Array<Float>;
                    Test.assertEqualMessage(L[4], ft ? 1.0 : 0.0, where + ": the ferrata's layout for the unit");
                }
                Test.assertMessage(!Climb.FERRATA, where + ": the approach back in use");
            }
        } catch (e) {
            Numbers.showZero = true;
            Widgets.feetSet = null;
            throw e;
        }
        Numbers.showZero = true;
        Widgets.feetSet = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Drawing pages 16 to 21 on the approach keeps the approach's own sizes and rows apart: page 22's,
    // page 28's and page 37's layouts, laid out on the approach, are the same after, and so are the
    // approach's grades; none of the ferrata's lands in the approach's.
    (:premium, :test)
    function approachLayoutsKept(logger as Logger) as Boolean {
        var d = NextTest.recorder();
        Numbers.toHead = null;
        Climb.use(GradesTest.daubenhorn(), :approach);
        var st = PagesTest.at(Climb.totalD() / 2.0);
        Pages.draw(Pages.MARGIN_PAGE, d, st);
        Pages.drawPage(Pages.NEXT, d, st);
        Pages.drawPage(Pages.AHEAD, d, st);
        var keys = [Numbers.MARGIN_KEY, Numbers.NEXT_KEY, Numbers.AHEAD_KEY] as Array<Number>;
        var before = [] as Array<Array<Float>?>, grades = Numbers.partGrades();
        for (var k = 0; k < keys.size(); k++) { before.add(Numbers.cache[keys[k]]); }
        for (var page = 15; page <= 20; page++) { Pages.drawPage(page, d, st); }
        for (var page = Pages.LEFT; page <= Pages.LEFT + 3; page++) { Pages.drawPage(page, d, st); }
        for (var k = 0; k < keys.size(); k++) {
            Test.assertMessage(before[k] != null && Numbers.cache[keys[k]] == before[k], "layout " + keys[k] + " kept");
        }
        Test.assertMessage(Numbers.grades == grades, "the approach's grades kept");
        Test.assertMessage(Numbers.cache[0] == null && Numbers.cache[Numbers.GRADES_KEY] == null, "the ferrata's apart");
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // A ferrata that gains no height: flat, then down.
    function levelFerrata() as Route {
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "lv", "name" => "Level", "short" => "Level",
            "approach" => [{"len" => 300, "up" => -40, "grade" => 0, "min" => 15, "name" => "Down", "side" => 0.0}],
            "sections" => [{"len" => 100, "up" => 0, "grade" => 3, "min" => 10, "name" => "Ledge", "side" => 0.2},
                {"len" => 80, "up" => -30, "grade" => 4, "min" => 10, "name" => "Down", "side" => -0.2}],
            "points" => [{"kind" => "approach", "at" => -300, "type" => "Car park", "name" => "Car park"},
                {"kind" => "head", "at" => 0, "alt" => 1500, "name" => "Head"},
                {"kind" => "top", "at" => 180, "name" => "Top"}]}) as Route;
    }

    // With the guard gone, a part that gains no height has 0 to divide by (Climb.totalU): a flat and a
    // descending approach, and a ferrata that gains none, on its approach and on it. Every page in the
    // cycle draws at the start, halfway and the end, its text where it can be seen (no coordinate
    // thrown off by a division by 0), its shapes and boxes at finite places, and the ascent reads 0 of 0.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code, but for the figures it
    // works out its own way (noHeightToDivideByInTheDemo, #217).
    (:test, :noreplay, :nodemo)
    function noHeightToDivideBy(logger as Logger) as Boolean {
        var places = [] as Array<Number>;
        for (var p = 0; p < Pages.COUNT; p++) { places.add(p); }
        return noHeight(places);
    }

    // Ferrata Demo's pages 24 to 27, 35 and 36 with no height gained: their figures are its own
    // (Numbers.sunPlace, charges and rested), so they are drawn in its build too (#217).
    (:test, :demo)
    function noHeightToDivideByInTheDemo(logger as Logger) as Boolean {
        return noHeight([Pages.DAYLIGHT_PAGE, Pages.DAYLIGHT_PAGE + 1, Pages.BATTERY_PAGE, Pages.BATTERY_PAGE + 1,
            Pages.ACTIVITY_PAGE, Pages.ACTIVITY_PAGE + 1] as Array<Number>);
    }

    // noHeightToDivideBy on the pages at the cycle's places given. Each message built only on a failure:
    // built on every pass they took most of the test's time (#217).
    function noHeight(places as Array<Number>) as Boolean {
        var d = NextTest.recorder();
        var cases = [[NumbersTest.withApproach(200, 0), :approach], [NumbersTest.withApproach(200, -60), :approach],
            [levelFerrata(), :approach], [levelFerrata(), :ferrata]] as Array<Array>;
        Numbers.toHead = null;
        Widgets.feetSet = false;
        for (var c = 0; c < cases.size(); c++) {
            Climb.use(cases[c][0] as Route, cases[c][1] as Symbol);
            Test.assertEqualMessage(Climb.totalU(), 0, "case " + c + ": no height gained");
            Test.assertEqualMessage(Climb.heightAtDistance(Climb.totalD() + 10.0), 0.0, "case " + c + ": none past the end");
            var total = Climb.totalD().toFloat();
            for (var s = 0; s <= 2; s++) {
                var st = PagesTest.at(total * s / 2);
                Test.assertEqualMessage(Numbers.rowIn(st, 1, false)[1], "0", "case " + c + ": the part's ascent");
                for (var q = 0; q < places.size(); q++) {
                    var p = places[q];
                    d.reset();
                    Pages.draw(p, d, st);
                    for (var t = 0; t < d.texts.size(); t++) {
                        var b = d.texts[t];
                        for (var k = 0; k < 4; k++) {
                            if (!(b[k] == b[k] && b[k] > -0.5 && b[k] < 1.5)) {
                                Test.assertMessage(false, "case " + c + ", place " + s + ", page " + (Pages.pageAt(p) + 1) + ": " + d.strs[t] + " at " + b);
                            }
                        }
                    }
                    // The shapes and boxes at finite places (a zoomed drawing may reach past the screen).
                    var all = [] as Array<Array<Float> >;
                    all.addAll(d.shapes);
                    all.addAll(d.boxes);
                    for (var t = 0; t < all.size(); t++) {
                        var b = all[t];
                        for (var k = 0; k < 4; k++) {
                            if (!(b[k] == b[k] && b[k] > -100.0 && b[k] < 100.0)) {
                                Test.assertMessage(false, "case " + c + ", place " + s + ", page " + (Pages.pageAt(p) + 1) + ": a shape at " + b);
                            }
                        }
                    }
                }
            }
        }
        Widgets.feetSet = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

}
