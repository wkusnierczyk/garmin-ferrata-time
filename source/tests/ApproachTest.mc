using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;
import Toybox.Test;

// Pages 1 to 7 and 12 to 15 on the approach (#90; design/real-functionality.md, "On the approach"):
// the ferrata not started, walking current, the head as the next point. Checked on what the pages
// draw (NextTest.RecDraw).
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

    // On every page with an approach state, on the demo's approach and the Daubenhorn's: HEAD, the box
    // W and the ferrata's first grade drawn, no NOW, and the approach's part in use again after.
    (:test)
    function headAndWalkingOnEveryPage(logger as Logger) as Boolean {
        var routes = [RouteTest.demo(), GradesTest.daubenhorn()] as Array<Route>;
        var d = NextTest.recorder();
        Numbers.toHead = null;
        for (var r = 0; r < routes.size(); r++) {
            Climb.use(routes[r], :ferrata);
            var first = Widgets.BOX_NAME[Widgets.section(0, false)];
            Climb.use(routes[r], :approach);
            var len = Climb.LEN, n = Climb.count(), st = PagesTest.at(Climb.totalD() / 3.0);
            for (var p = 0; p < PAGES.size(); p++) {
                var page = PAGES[p], where = "route " + r + ", page " + (page + 1);
                d.reset();
                Pages.drawPage(page, d, st);
                var w = words(d);
                Test.assertMessage(mentions(w, "HEAD"), where + ": HEAD " + w);
                Test.assertMessage(!mentions(w, "NOW"), where + ": no NOW");
                // Page 15 shows the ferrata's first section in its own box; the others walking, W.
                if (page != 14) { Test.assertMessage(holds(w, "W"), where + ": W"); }
                Test.assertMessage(hasStart(w, first), where + ": the first grade " + first + " in " + w);
                Test.assertMessage(!Climb.FERRATA && Climb.LEN == len && Climb.count() == n, where + ": the approach back in use");
            }
        }
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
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
    // the centre, a pixel's leeway), on every route's approach and in either unit's widest figures.
    (:test, :noreplay)
    function everythingOnTheScreen(logger as Logger) as Boolean {
        var parts = GradesTest.parts(), d = NextTest.recorder(), px = 1.0 / d.w;
        Numbers.toHead = null;
        for (var r = 0; r < parts.size(); r++) {
            if (parts[r][1] != :approach) { continue; }
            Climb.use(parts[r][0] as Route, :approach);
            // The figures are laid out from their widest, so one place stands for all.
            var places = [Climb.totalD() / 2.0] as Array<Float>;
            for (var s = 0; s < places.size(); s++) {
                for (var p = 0; p < PAGES.size(); p++) {
                    d.reset();
                    Pages.drawPage(PAGES[p], d, PagesTest.at(places[s]));
                    for (var t = 0; t < d.texts.size(); t++) {
                        var b = d.texts[t];
                        Test.assertMessage(NumbersTest.boxClear(d, b, 0.5 + px),
                            "part " + r + ", page " + (PAGES[p] + 1) + ": " + d.strs[t] + " at " + b);
                    }
                }
            }
        }
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Pages 5 to 7: the HEAD line keeps 6 % of the width clear of the edge, as drawn, its five parts
    // in one line (HEAD, in, the distance, its unit, the time), and holds still as the climber walks.
    (:test, :noreplay)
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
                }
            }
        }
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // The ascent not started (page 12's along the gauge's gap): 0 and the ferrata's whole ascent, not
    // the approach's.
    (:test)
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
            var c = cases[i], got = Widgets.headDistance(c[0] as Float, c[1] as Boolean);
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
        var dist = Widgets.headDistance(2400.0, Widgets.feet());
        Test.assertMessage(d.strs.indexOf(dist[0]) >= 0 && d.strs.indexOf(dist[1]) >= 0 && d.strs.indexOf("0:36") >= 0,
            dist[0] + " " + dist[1] + " 0:36 in " + d.strs);
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Page 15 on the approach steps through the ferrata's sections, from its first.
    (:test)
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
}
