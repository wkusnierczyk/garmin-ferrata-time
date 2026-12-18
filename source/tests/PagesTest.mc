using Toybox.Math;
using Toybox.Graphics;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// Pages 1 to 15 as the mocks draw them (#95): what the widgets work out, apart from the drawing itself.
module PagesTest {

    // Whether this build draws the page (drawPage's number, the parked ones included): Lite leaves
    // Premium's out (#295, Pages.drawPremium), drawing them blank, so a test that looks for what a page
    // draws skips them there.
    function inBuild(page as Number) as Boolean {
        if (Edition.isPremium()) { return true; }
        for (var p = 0; p < Pages.COUNT; p++) { if (Pages.pageAt(p) == page) { return !PageSet.premium(p); } }
        return true;
    }

    // The same by its place in the cycle.
    function placeInBuild(place as Number) as Boolean { return Edition.isPremium() || !PageSet.premium(place); }


    function draw() as Draw {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new Draw(bitmap.getDc());
    }

    function at(d as Float) as Climb.State {
        return Climb.State.placed(d, Climb.heightAtDistance(d), 30.0, 1.0, 480.0, 25);
    }

    // The page dots (View.pageDots, #209): 5 degrees apart up to 37 pages, closer past them, so the
    // first and the last stay within 12 to 6 o'clock (a spread of at most 180 degrees); the cycle's
    // 38 pages spread over exactly 180.
    (:test)
    function pageDotsStayOnTheLeftHalf(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.dotStep(37), 5.0, "37 pages: 5 degrees apart");
        Test.assertEqualMessage(Pages.dotStep(10), 5.0, "fewer: 5 degrees apart");
        var ns = [38, Pages.COUNT, 50] as Array<Number>;
        for (var k = 0; k < ns.size(); k++) {
            var n = ns[k], spread = (n - 1) * Pages.dotStep(n);
            Test.assertMessage(spread <= 180.001, n + " pages within 180 degrees: " + spread);
            Test.assertMessage(Pages.dotStep(n) < 5.0, n + " pages: closer than 5");
        }
        Test.assertMessage(((Pages.COUNT - 1) * Pages.dotStep(Pages.COUNT) - 180).abs() < 0.001, "the cycle's spread 180");
        return true;
    }

    // The cycle leaves out the parked stacks, pages 8 to 11 (#128): after page 7 comes page 12, and the
    // tap zone's page is the section preview's, page 15 (pages 16 to 19 after it: NumbersTest).
    (:test)
    function cycleSkipsTheParkedStacks(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.pageAt(6), 6, "page 7 in its own place");
        Test.assertEqualMessage(Pages.pageAt(7), 11, "page 12 right after page 7");
        Test.assertEqualMessage(Pages.pageAt(Pages.SECTION_PAGE), 14, "the tap zone on page 15");
        return true;
    }

    // Page 15 names the ferrata's head on its first section and the route's top on its last, and
    // neither on the approach, which starts elsewhere and ends at the head.
    (:premium, :test)
    function headAndTopOnlyOnTheFerrata(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        var n = Climb.count(), first = Widgets.sectionPoints(0), last = Widgets.sectionPoints(n - 1);
        Test.assertEqualMessage(first[0], Widgets.POI_HEAD, "HEAD first on the first section");
        Test.assertEqualMessage(last[last.size() - 1], Widgets.POI_TOP, "TOP last on the last section");
        Test.assertEqualMessage(Widgets.poiNear(at(0.0), true), Widgets.POI_HEAD, "page 14 at the head");
        Climb.use(RouteTest.demo(), :approach);
        var only = Widgets.sectionPoints(0);
        Test.assertMessage(only.indexOf(Widgets.POI_HEAD) < 0 && only.indexOf(Widgets.POI_TOP) < 0, "none on the approach");
        Test.assertMessage(Widgets.poiNear(at(0.0), true) != Widgets.POI_HEAD, "no HEAD at the approach's start");
        Test.assertMessage(Widgets.poiNear(at(Climb.totalD().toFloat()), true) != Widgets.POI_TOP, "no TOP at the head");
        return true;
    }

    // Page 2 draws the placement made for the climber's window, not one kept from an earlier window
    // (review of #99): the climber stays on the zoomed profile as the window moves on.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function zoomFollowsTheWindow(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        var d = draw(), places = [100.0, 150.0, 151.0, 400.0, 600.0] as Array<Float>;
        for (var p = 0; p < places.size(); p++) {
            var st = at(places[p]);
            // A few frames at each place: the window is worked out on the first, kept on the others.
            for (var frame = 0; frame < 3; frame++) { Pages.draw(1, d, st); }
            var f = Widgets.zoomFit as Array<Float>, win = Widgets.zoomWindow(st);
            Test.assertMessage(RouteTest.near(f[3], win[0]), "at " + places[p] + ": the window drawn starts at " + f[3] + ", not " + win[0]);
            var x = f[0] + (st.d - f[3]) * f[2];
            Test.assertMessage(x > 0.2 && x < 0.9, "at " + places[p] + ": the climber at " + x + ", off the profile");
        }
        return true;
    }

    // Page 2 draws each window at the largest scale that fits the rectangle, centred in it (#102: no
    // search for a place clear of the widgets), on the demo route and on one with a crest a metre wide,
    // narrower than the window's height samples.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function zoomLargestCentred(logger as Logger) as Boolean {
        var routes = [RouteTest.demo(), RouteTest.made([[60, 0], [1, 30], [1, -30], [60, 0]] as Array<Array<Number> >)] as Array<Route>;
        var d = draw(), y0 = Pages.PROFILE_Y0, h = Pages.PROFILE_H;
        for (var r = 0; r < routes.size(); r++) {
            Climb.use(routes[r], :ferrata);
            // The rectangle right of the ascent's line, where the profile page puts it.
            var x0 = Pages.profileLeft(d), w = Pages.PROFILE_X0 + Pages.PROFILE_W - x0;
            var total = Climb.totalD().toFloat();
            var places = [0.0, total / 4, total / 2, total * 3 / 4, total] as Array<Float>;
            for (var p = 0; p < places.size(); p++) {
                Pages.draw(1, d, at(places[p]));
                var f = Widgets.zoomFit as Array<Float>, a = Widgets.zoomArgs, k = f[2];
                var W = (a[1] - a[0]) * k, H = (a[3] - a[2]) * k, where = "route " + r + " at " + places[p] + ": ";
                Test.assertMessage(W <= w + 0.0001 && H <= h + 0.0001, where + "fits, " + W + " by " + H);
                Test.assertMessage(RouteTest.near(W, w) || RouteTest.near(H, h), where + "as large as fits, " + W + " by " + H);
                Test.assertMessage(RouteTest.near(f[0] - x0, x0 + w - (f[0] + W)), where + "centred across");
                Test.assertMessage(RouteTest.near(y0 - f[1], f[1] - H - (y0 - h)), where + "centred up");
                zoomInside(x0, w, where);
            }
        }
        return true;
    }

    // Page 2 drawn in metres and then in feet at the same place on the Daubenhorn (Codex on #150): the
    // ascent's inset differs by unit, so the rectangle does, and the zoom fits the new one, not the
    // placement worked out for the old.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function zoomFollowsTheUnitsRectangle(logger as Logger) as Boolean {
        Climb.use(daubenhorn(false), :ferrata);
        var d = draw(), y0 = Pages.PROFILE_Y0, h = Pages.PROFILE_H, st = at(Climb.totalD() / 2.0);
        for (var u = 0; u < 2; u++) {
            var ft = u == 1, x0 = Pages.PROFILE_X0 + Widgets.ascentInsetIn(d, Pages.PROFILE_X0, y0, h, ft);
            var w = Pages.PROFILE_X0 + Pages.PROFILE_W - x0, where = ft ? "in feet: " : "in metres: ";
            Widgets.profileZoom(d, st, x0, w, y0, h);
            var f = Widgets.zoomFit as Array<Float>, a = Widgets.zoomArgs, k = f[2];
            var W = (a[1] - a[0]) * k, H = (a[3] - a[2]) * k;
            Test.assertMessage(W <= w + 0.0001 && H <= h + 0.0001, where + "fits, " + W + " by " + H + " in " + w);
            Test.assertMessage(RouteTest.near(f[0] - x0, x0 + w - (f[0] + W)), where + "centred across, from " + f[0] + " in " + x0 + " to " + (x0 + w));
            zoomInside(x0, w, where);
        }
        return true;
    }

    // The route page 2 draws, at the window's ends and every section end between them, inside the
    // profile's rectangle, from x0, w wide.
    function zoomInside(x0 as Float, w as Float, where as String) as Void {
        var f = Widgets.zoomFit as Array<Float>, a = Widgets.zoomArgs, k = f[2], e = 0.0001;
        var y0 = Pages.PROFILE_Y0, h = Pages.PROFILE_H;
        var ds = [a[0], a[1]] as Array<Float>;
        for (var i = 0; i <= Climb.count(); i++) {
            var b = Climb.dAt(i).toFloat();
            if (b > a[0] && b < a[1]) { ds.add(b); }
        }
        for (var q = 0; q < ds.size(); q++) {
            var x = f[0] + (ds[q] - f[3]) * k, y = f[1] - (Climb.netAtDistance(ds[q]) - f[4]) * k;
            Test.assertMessage(x >= x0 - e && x <= x0 + w + e && y >= y0 - h - e && y <= y0 + e,
                where + "the route at " + ds[q] + " m drawn at " + x + ", " + y + ", outside the rectangle");
        }
    }

    // Page 2's zoomed profile frame by frame as the demo plays the route at its pace, the whole climb:
    // every frame drawn draws the climber's window, worked out anew only when the window moves, inside
    // the rectangle, the climber on it. The demo ticks every frame; the profile is drawn on every
    // fourth, on the first and the last, and on the two either side of every section's boundary,
    // where the window's ground changes (#217: every frame took most of the test's time). In Ferrata
    // Demo's build, which plays the demo: Ferrata's plays it with the same code (#217).
    (:test, :demo)
    function zoomDrawsTheDemoFrameByFrame(logger as Logger) as Boolean {
        var f = new TestFeed(RouteTest.demo(), true, false), d = draw(), moves = 0, frames = DemoInput.LOOP_MS / Feed.DEMO_TICK_MS;
        f.start(:head);
        var before = null as Array<Float>?, last = null as Climb.State?, lastDrawn = true, count = 0;
        for (var frame = 0; frame < frames; frame++) {
            f.tick();
            var now = f.tracker.state(), sts = [] as Array<Climb.State>, names = [] as Array<Number>;
            // A boundary crossed: the frame after it, and the frame before it once seen, if not drawn.
            var crossed = last != null && Climb.sectionAt(now.d) != Climb.sectionAt((last as Climb.State).d);
            if (crossed && !lastDrawn) {
                sts.add(last as Climb.State);
                names.add(frame - 1);
            }
            lastDrawn = frame % 4 == 0 || frame == frames - 1 || crossed;
            if (lastDrawn) {
                sts.add(now);
                names.add(frame);
            }
            last = now;
            for (var k = 0; k < sts.size(); k++) {
                count++;
                var st = sts[k], win = Widgets.zoomWindow(st), key = Widgets.zoomKey, end = Widgets.zoomArgs[1];
                var where = "frame " + names[k] + ": ";
                // The zoomed profile alone: the whole page every frame takes minutes in the simulator.
                Widgets.profileZoom(d, st, Pages.PROFILE_X0, Pages.PROFILE_W, Pages.PROFILE_Y0, Pages.PROFILE_H);
                var fit = Widgets.zoomFit as Array<Float>;
                if (key >= 0 && (win[0] - key).abs() <= 0.5 && (win[1] - end).abs() <= 0.5) {
                    Test.assertMessage(fit == before, where + "the window stayed, its placement worked out again");
                } else {
                    Test.assertMessage(RouteTest.near(fit[3], win[0]), where + "the window drawn starts at " + fit[3] + ", not " + win[0]);
                    moves++;
                }
                before = fit;
                zoomInside(Pages.PROFILE_X0, Pages.PROFILE_W, where);
                // Within the half metre the window may move before it is worked out again.
                var x = fit[0] + (st.d - fit[3]) * fit[2], e = 0.5 * fit[2];
                Test.assertMessage(x >= Pages.PROFILE_X0 - e && x <= Pages.PROFILE_X0 + Pages.PROFILE_W + e, where + "the climber at " + x + ", off the profile");
            }
        }
        logger.debug("the window moved on " + moves + " of " + count + " frames drawn, of " + frames);
        Test.assertMessage(moves > 1 && moves < count, "the window moved on " + moves + " of " + count + " frames drawn");
        return true;
    }

    // Page 2's half-transparent box under the altitude group (#102), in metres and in feet: it spans
    // the number's box and its unit; with a poi word it reaches down over the word, and left to the
    // word's start when the word is wider than the number, as "DANGER" is over three-digit altitudes
    // (the review of #103); without one it stops at the digits.
    (:test)
    function altitudeGroundFitsTheGroup(logger as Logger) as Boolean {
        var sections = [] as Array<Dictionary>;
        for (var i = 0; i < 2; i++) {
            sections.add({"len" => 100, "up" => 100, "grade" => 3, "min" => 10, "name" => "S" + i, "side" => 0.0});
        }
        Climb.use(Route.fromJson({"format" => 1, "units" => "m", "id" => "low", "name" => "Low", "short" => "Low",
            "sections" => sections, "points" => [
                {"kind" => "head", "at" => 0, "alt" => 500, "name" => "Head"},
                {"kind" => "danger", "at" => 100, "name" => "Danger"},
                {"kind" => "top", "at" => 200, "name" => "Top"}]}) as Route, :ferrata);
        var d = draw(), digits = d.capHeight(d.semi(Widgets.ALT_SIZE));
        var word = d.spacedWidth(Widgets.poiFont(d), "DANGER"), danger = at(100.0), none = at(200.0);
        Test.assertEqualMessage(Widgets.poiNear(danger, false), 0, "DANGER at 100 m");
        Test.assertEqualMessage(Widgets.poiNear(none, false), -1, "no word at 200 m");
        Test.assertMessage(word > Widgets.altitudeBox(d, false), "DANGER wider than three digits");
        for (var u = 0; u < 2; u++) {
            var ft = u == 1, unit = ft ? "ft: " : "m: ", box = Widgets.altitudeBox(d, ft);
            var right = box + 0.009615 + d.width(d.semi(Widgets.ALT_UNIT), ft ? "ft" : "m");
            var a = Widgets.altitudeGroupExtent(d, none, ft), b = Widgets.altitudeGroupExtent(d, danger, ft);
            Test.assertMessage(RouteTest.near(a[1], right) && RouteTest.near(b[1], right), unit + "to the unit's end");
            Test.assertMessage(RouteTest.near(a[0], 0.0), unit + "from the number's box without a word: " + a[0]);
            Test.assertMessage(RouteTest.near(a[2], digits), unit + "the digits alone: " + a[2]);
            var start = box - word;
            Test.assertMessage(RouteTest.near(b[0], start < 0 ? start : 0.0), unit + "from the word's start or the box's: " + b[0]);
            Test.assertMessage(RouteTest.near(b[2], digits + 0.028846 + 0.7 * Widgets.POI_SIZE), unit + "down over the word: " + b[2]);
        }
        Test.assertMessage(Widgets.altitudeGroupExtent(d, danger, false)[0] < 0, "m: left of the number, over DANGER");
        return true;
    }

    // A long flat stretch, as the Daubenhorn's 600 m traverse at its start: pages 2 and 4 draw only what
    // can be on the screen (review of #99, finding 2), and draw everywhere on it.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function zoomedPagesDrawOnALongTraverse(logger as Logger) as Boolean {
        var r = RouteTest.made([[600, 0], [60, 40], [40, 97], [60, 10]] as Array<Array<Number> >);
        DescentTest.drawsEverywhere(r, 1, 1);
        return DescentTest.drawsEverywhere(r, 3, 3);
    }

    // Counts the round brush's strokes and circles (Draw.brush), and keeps the climber's outline's
    // strokes, [x1, y1, x2, y2] (#132).
    class BrushCount extends Draw {
        var strokes as Number = 0;
        var circles as Number = 0;
        var outline as Array<Array<Float> > = [] as Array<Array<Float> >;

        function initialize(target as Graphics.Dc) { Draw.initialize(target); }

        function brush(x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric, r as Numeric, c as Number) as Void {
            strokes++;
            circles += brushSteps(x2 - x1, y2 - y1) + 1;
            if (c == Widgets.CLIMBER) { outline.add([x1.toFloat(), y1.toFloat(), x2.toFloat(), y2.toFloat()] as Array<Float>); }
            Draw.brush(x1, y1, x2, y2, r, c);
        }
    }

    function brushCount() as BrushCount {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new BrushCount(bitmap.getDc());
    }

    // Page 1's first draw on the ferrata was the app's costliest (#132): at the Daubenhorn's head the
    // climber's outline covers its first 637 m, and brushed a stroke every 8 m, in two passes, it took
    // 160 of the frame's 173 strokes and 320 of its 537 circles. The route is straight between section
    // ends, so the outline is a stroke to each, as the sections are: 2 strokes a pass here, about 58
    // circles each, and the frame about 333 circles.
    (:test)
    function pageOneFirstDrawCost(logger as Logger) as Boolean {
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        var d = brushCount();
        Pages.draw(0, d, at(0.0));
        Test.assertEqualMessage(d.outline.size(), 2, "the outline's strokes, orange");
        Test.assertMessage(d.strokes <= 13 + 2 * 2, d.strokes + " strokes: the 13 sections' and the outline's");
        Test.assertMessage(d.circles <= 340, d.circles + " circles");
        return true;
    }

    // The outline still covers the climber's stretch, along the route: from its start to its end, each
    // stroke where the last ended, the strokes joined at section ends and none of no length; at the
    // head, in the climb, on a section end and at the top.
    (:test)
    function profileOutlineFollowsTheRoute(logger as Logger) as Boolean {
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        var x0 = 0.1, w = 0.8, y0 = 0.9, h = 0.6, td = Climb.totalD().toFloat();
        var places = [0.0, 650.0, 700.0, Climb.dAt(8).toFloat(), 1000.0, td] as Array<Float>;
        for (var p = 0; p < places.size(); p++) {
            var st = at(places[p]), around = st.stretch(), lo = around[0], hi = around[1], where = "at " + places[p] + ": ";
            var d = brushCount();
            Widgets.stretch(d, lo, hi, x0, w, y0, h, Widgets.CLIMBER, 0.033654);
            var s = d.outline, n = s.size();
            // One stroke for each section the stretch runs over.
            var want = 0;
            for (var i = 0; i < Climb.count(); i++) { if (Climb.dAt(i) < hi && Climb.dAt(i + 1) > lo) { want++; } }
            Test.assertEqualMessage(n, want, where + "strokes");
            Test.assertMessage(RouteTest.near(s[0][0], x0 + lo / td * w) && RouteTest.near(s[0][1], Widgets.profileY(lo, y0, h)), where + "from the stretch's start");
            Test.assertMessage(RouteTest.near(s[n - 1][2], x0 + hi / td * w) && RouteTest.near(s[n - 1][3], Widgets.profileY(hi, y0, h)), where + "to its end");
            for (var j = 0; j < n; j++) {
                Test.assertMessage(s[j][2] > s[j][0], where + "stroke " + j + " has a length");
                if (j == 0) { continue; }
                Test.assertMessage(s[j][0] == s[j - 1][2] && s[j][1] == s[j - 1][3], where + "stroke " + j + " from the last one's end");
                var jd = (s[j][0] - x0) / w * td, k = -1;
                for (var i = 1; i < Climb.count(); i++) { if ((jd - Climb.dAt(i)).abs() < 0.01) { k = i; } }
                Test.assertMessage(k > 0, where + "a joint at " + jd + " m, a section's end");
                Test.assertMessage(k > 0 && RouteTest.near(s[j][1], Widgets.profileNetY(Climb.netAt(k).toFloat(), y0, h)), where + "the joint on the route");
            }
        }
        // A stretch starting on a section end: the section ending there (Climb.sectionAt's, the 600 m
        // traverse) adds no stroke, so one stroke, with a length.
        var d = brushCount();
        Widgets.stretch(d, 600.0, 650.0, x0, w, y0, h, Widgets.CLIMBER, 0.033654);
        Test.assertEqualMessage(d.outline.size(), 1, "from a section end: strokes");
        Test.assertMessage(d.outline[0][2] > d.outline[0][0], "from a section end: the stroke has a length");
        return true;
    }

    // Page 15's words, measured once, are as wide as measured each time.
    (:premium, :test)
    function pageFifteenWordsMeasuredOnce(logger as Logger) as Boolean {
        var d = draw(), font = d.bold(0.0673);
        for (var k = 0; k < Widgets.POI_WORD.size(); k++) {
            Test.assertEqualMessage(Pages.wordWidth(d, font, k), d.spacedWidth(font, Widgets.POI_WORD[k]), Widgets.POI_WORD[k]);
        }
        Test.assertEqualMessage(Pages.wordWidth(d, font, Pages.SEPARATOR), d.spacedWidth(font, " · "), "the dot");
        return true;
    }

    // Pages 3 and 4's group placement is worked out per size and height, not one for all.
    (:test)
    function groupPlaceFollowsItsSize(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        var d = draw(), big = Widgets.groupPlace(d, 0.5, 1.5, null)[1], small = Widgets.groupPlace(d, 0.5, 1.0, null)[1];
        Test.assertMessage(small != big, "a smaller group is placed anew: " + small + " against " + big);
        Test.assertEqualMessage(Widgets.groupPlace(d, 0.5, 1.5, null)[1], big, "the same again");
        return true;
    }

    // The Daubenhorn's ferrata, its sections' lengths and heights from the pages mock (make_route_mocks.py),
    // and the mock's stand-in with its fifth section a descent of its own height: three-digit numbers
    // high up the ascent's line (#109).
    function daubenhorn(standIn as Boolean) as Route {
        var len = [600, 60, 40, 60, 30, 25, 80, 60, 120, 40, 100, 200, 120, 10] as Array<Number>;
        var up = [0, 40, 97, 10, standIn ? -85 : 85, 67, 0, 140, 80, 105, 30, 142, 15, 30] as Array<Number>;
        var steps = [] as Array<Array<Number> >;
        for (var i = 0; i < len.size(); i++) { steps.add([len[i], up[i]] as Array<Number>); }
        return RouteTest.made(steps);
    }

    // How far, in pixels across, the ink of the ascent's numbers reaches past the round screen's edge at
    // most (below 0: how near it comes), with the line at x from y0 up to y0 - h and the climber at every
    // net height of the route, either side of each metre, or in feet (ft) of each change of the
    // numbers, the line's ends included; each number's ink as the watch draws it (Widgets.inkPastEdge). A number whose box, as wide as its advances and from
    // the digits' highest ink to their lowest, is inside the screen has its ink inside too: only the
    // others are traced, or the brute force trips the watchdog.
    function inkPastEdge(d as Draw, x as Float, y0 as Float, h as Float, ft as Boolean) as Float {
        var font = d.semi(Widgets.NUMBER_SIZE), nx = x - Widgets.RING_OUTER - Widgets.NUMBER_SPACE;
        var digit = d.dc.getTextWidthInPixels("0", font), minus = d.dc.getTextWidthInPixels("-", font);
        var em = Graphics.getFontAscent(font) / 1000.0, r = d.w / 2, lo = Climb.netLow(), hi = Climb.netHigh();
        var worst = -d.w, inkTop = 0, inkFoot = 0;
        for (var g = 0; g < DigitInk.LEFT.size(); g++) {
            for (var j = 1; j < DigitInk.LEFT[g].size(); j += 2) {
                var v = DigitInk.LEFT[g][j];
                if (v > inkTop) { inkTop = v; }
                if (v < inkFoot) { inkFoot = v; }
            }
        }
        // In metres either side of each metre; in feet (#148) either side of each change of the 5 ft
        // the numbers are rounded to, at 2.5 ft past each multiple of 5.
        var metres = [] as Array<Float>, feet = [lo.toFloat(), hi.toFloat()] as Array<Float>;
        for (var i = lo; i <= hi; i++) {
            for (var side = -1; side <= 1; side += 2) {
                var n = i + side * 0.49;
                metres.add(n < lo ? lo.toFloat() : (n > hi ? hi.toFloat() : n));
            }
        }
        for (var v = Math.floor(lo * 3.28084 / 5).toNumber() * 5; v <= hi * 3.28084; v += 5) {
            for (var side = -1; side <= 1; side += 2) {
                var n = (v + 2.5) / 3.28084 + side * 0.01;
                if (n > lo && n < hi) { feet.add(n.toFloat()); }
            }
        }
        var heights = ft ? feet : metres;
        for (var j = 0; j < heights.size(); j++) {
            var n = heights[j];
            var nums = Widgets.numbersAt(n, ft), ys = Widgets.numberYs(y0 - Widgets.shareAt(n) * h, y0, h);
            for (var k = 0; k < 2; k++) {
                var t = nums[k].format("%d"), w = (t.length() - (nums[k] < 0 ? 1 : 0)) * digit + (nums[k] < 0 ? minus : 0);
                var base = d.s(ys[k]) - Graphics.getFontHeight(font) / 2 + Graphics.getFontAscent(font);
                var box = -d.w, rows = [base - inkTop * em, base - inkFoot * em] as Array<Float>;
                for (var b = 0; b < 2; b++) {
                    var dy = rows[b] - r, q = r * r - dy * dy;
                    var over = (r - Math.sqrt(q > 0 ? q : 0.0) - (d.s(nx) - w)).toFloat();
                    if (over > box) { box = over; }
                }
                // The outlines traced in full (boxFirst false): the brute force has its own box, from
                // the ink's real extent, so a wrong box in Widgets cannot hide here.
                var over = box <= 0 ? box : Widgets.inkPastEdge(d, font, nx, ys[k], t, digit, minus, false);
                if (over > worst) { worst = over; }
            }
        }
        return worst;
    }

    // The box Widgets.inkPastEdge checks before tracing holds every number glyph's ink (#119): were
    // DigitInk made again with ink outside it, the box would pass numbers whose ink crosses the edge.
    (:test)
    function digitInkInsideTheBox(logger as Logger) as Boolean {
        for (var g = 0; g < DigitInk.LEFT.size(); g++) {
            var p = DigitInk.LEFT[g];
            for (var j = 0; j < p.size(); j += 2) {
                var at = DigitInk.CHARS.substring(g, g + 1) + " at " + p[j] + ", " + p[j + 1];
                Test.assertMessage(p[j] >= Widgets.INK_LEFT, at + ": left of the box");
                Test.assertMessage(p[j + 1] >= Widgets.INK_FOOT && p[j + 1] <= Widgets.INK_TOP, at + ": above or below the box");
            }
        }
        return true;
    }

    // With the box first or the outlines traced in full, the overshoot is the same wherever the ink
    // reaches the edge, and below 0 in both where it does not (#119): numbers of every width and sign,
    // along the left edge from top to bottom and either side of it.
    (:test)
    function inkBoxAgreesWithTrace(logger as Logger) as Boolean {
        var d = draw(), font = d.semi(Widgets.NUMBER_SIZE);
        var digit = d.dc.getTextWidthInPixels("0", font), minus = d.dc.getTextWidthInPixels("-", font);
        var texts = ["1", "7", "10", "100", "1000", "-1", "-10", "-100", "48", "350"] as Array<String>;
        for (var x = 0.02; x < 0.3; x += 0.02) {
            for (var y = 0.0; y <= 1.0; y += 0.05) {
                for (var i = 0; i < texts.size(); i++) {
                    var a = Widgets.inkPastEdge(d, font, x, y, texts[i], digit, minus, true);
                    var b = Widgets.inkPastEdge(d, font, x, y, texts[i], digit, minus, false);
                    var at = texts[i] + " at " + x + ", " + y + ": box first " + a + ", traced " + b;
                    Test.assertMessage(b < 0 ? a < 0 : a == b, at);
                }
            }
        }
        return true;
    }

    // A fill is opaque and never Graphics.COLOR_TRANSPARENT (-1), which opaque white made with createColor is: the
    // white shapes (the route's top, the current page's dot, a white box) drew nothing (#135).
    (:test)
    function fillsAreNeverTransparent(logger as Logger) as Boolean {
        var d = draw();
        if (!(d.dc has :setFill) || !(Graphics has :createColor)) { return true; }
        var colours = [Graphics.COLOR_WHITE, 0xffffff, Graphics.COLOR_BLACK, 0x4a5050, 0xfffffe] as Array<Number>;
        for (var i = 0; i < colours.size(); i++) {
            d.ink(colours[i]);
            var at = "the fill of " + colours[i].format("%06x");
            Test.assertMessage(d.fillIs != Graphics.COLOR_TRANSPARENT, at + " is transparent");
            Test.assertEqualMessage((d.fillIs >> 24) & 0xff, 0xff, at + " is not opaque");
        }
        return true;
    }

    // Pages 1 and 2 place the ascent from its numbers' ink (#109, design/page-1.md), in the unit shown
    // (#148, as the owner decided for the summary, #144): on the demo route and the mock's Daubenhorn
    // stand-in where the mock has it, the ink on the screen; on the Daubenhorn, in Barlow Semi
    // Condensed, the ink crosses the edge there, and the line moves right by whole pixels just until it
    // does not, the profile's right end where it was. Those places are the mock's, in metres at 416 px;
    // in feet, and at every other size (#116, the fonts' whole pixels move the ink), only the rule is
    // checked: on every route the ink on the screen, and a line moved right by no more than it needs.
    // The real Sulzfluh too, the route whose first frame tripped the watchdog (#153): the rule alone.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function ascentNumbersStayOnTheScreen(logger as Logger) as Boolean {
        var d = draw(), y0 = Pages.PROFILE_Y0, h = Pages.PROFILE_H, px = 1.0 / d.w, mock = d.w == 416;
        var sulzfluh = Route.fromJson(WatchUi.loadResource(Rez.JsonData.sulzfluh) as Dictionary) as Route;
        var routes = [RouteTest.demo(), daubenhorn(true), daubenhorn(false), sulzfluh] as Array<Route>;
        var names = ["the demo", "the mock's Daubenhorn", "the Daubenhorn", "the Sulzfluh"];
        for (var r = 0; r < routes.size(); r++) {
            Climb.use(routes[r], :ferrata);
            for (var u = 0; u < 2; u++) {
                var ft = u == 1, name = names[r] + (ft ? " in feet: " : " in metres: ");
                var x = Pages.PROFILE_X0 + Widgets.ascentInsetIn(d, Pages.PROFILE_X0, y0, h, ft), moved = (x - Pages.PROFILE_X0) * d.w;
                var at0 = inkPastEdge(d, Pages.PROFILE_X0, y0, h, ft), atX = inkPastEdge(d, x, y0, h, ft);
                logger.debug(name + "the ink " + at0 + " px past the edge where the mock has the line; moved " + moved + " px");
                Test.assertMessage(atX <= 0, name + "moved " + moved + " px, the ink still past the edge by " + atX + " px");
                if (moved > 0) {
                    var less = inkPastEdge(d, x - px, y0, h, ft);
                    Test.assertMessage(less > 0, name + "moved " + moved + " px, one fewer would do: the ink " + less + " px past the edge");
                }
                if (mock && !ft && r < 2) {
                    Test.assertEqualMessage(x, Pages.PROFILE_X0, name + "the profile's left where the mock has it");
                } else if (mock && !ft && r == 2) {
                    Test.assertMessage(at0 > 0, name + "the ink on the screen at the mock's place, " + at0 + " px past the edge");
                }
            }
        }
        for (var p = 0; p < 2; p++) { Pages.draw(p, d, at(Climb.totalD() / 2.0)); }
        return true;
    }

    // The work of the ascent's inset as a climb starts at the head of the real Daubenhorn (#309: the
    // Start on Head, Pages.prepare, came near the watchdog on every watch): the heights whose numbers
    // are measured, the numbers traced and their outline points, in metres and in feet, at the tests'
    // 416 px (the counts are that size's fonts', so checked there only). Before #309 both numbers were measured at every change of their text within the route:
    // 210 heights, 38 numbers traced and 1,190 points in metres, 170, 24 and 1,038 in feet. Now a
    // width at a time, the furthest-reaching first, and only the glyphs whose boxes reach further than
    // the ink found: 64, 4 and 24 in metres, 40, 14 and 126 in feet, the inset the same, 5 and 8 px.
    (:test, :noreplay, :nodemo)
    function ascentInsetWorkAtTheHead(logger as Logger) as Boolean {
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        var d = draw(), mock = d.w == 416;
        var want = [[64, 4, 24], [40, 14, 126]] as Array<Array<Number> >, before = [[210, 38, 1190], [170, 24, 1038]];
        for (var u = 0; u < 2; u++) {
            var ft = u == 1, name = ft ? "in feet: " : "in metres: ";
            Widgets.ascentInsetFor = null;
            var inset = Widgets.ascentInsetIn(d, Pages.PROFILE_X0, Pages.PROFILE_Y0, Pages.PROFILE_H, ft);
            var work = Widgets.ascentInsetWork;
            logger.debug(name + "inset " + inset * d.w + " px; " + work[0] + " heights, " + work[1] + " traced, " + work[2] + " points");
            if (mock) {
                Test.assertEqualMessage(work.toString(), want[u].toString(), name + "the heights, numbers traced and points");
                for (var i = 0; i < 3; i++) {
                    Test.assertMessage(work[i] < (before[u] as Array<Number>)[i], name + "less work than before #309: " + work.toString());
                }
            }
        }
        return true;
    }

    // The inset worked out a width at a time (#309) is the one worked out at every change before it,
    // to the bit, and so is the furthest ink it is rounded up from, so page 1 looks as it did: on the
    // real routes, the mock's stand-in, and routes that dip under the head, rise above the top, end
    // lower than the head or climb into four digits, in both units, with the line where page 1 has it
    // and a little either side.
    (:test, :noreplay, :nodemo)
    function ascentInsetAsBefore(logger as Logger) as Boolean {
        var d = draw(), y0 = Pages.PROFILE_Y0, h = Pages.PROFILE_H;
        var routes = [RouteTest.demo(), daubenhorn(true), GradesTest.daubenhorn(), GradesTest.sulzfluh(),
            RouteTest.made([[100, -50], [100, 20]] as Array<Array<Number> >),
            RouteTest.made([[50, -40], [100, 300], [60, 12]] as Array<Array<Number> >),
            RouteTest.made([[100, 1200], [100, -300]] as Array<Array<Number> >),
            RouteTest.made([[1000, 2500], [200, -7]] as Array<Array<Number> >)] as Array<Route>;
        var xs = [Pages.PROFILE_X0, Pages.PROFILE_X0 - 0.03, Pages.PROFILE_X0 + 0.02] as Array<Float>;
        for (var r = 0; r < routes.size(); r++) {
            Climb.use(routes[r], :ferrata);
            for (var u = 0; u < 2; u++) {
                for (var i = 0; i < xs.size(); i++) {
                    var ft = u == 1, name = "route " + r + (ft ? " in feet" : " in metres") + " at " + xs[i] + ": ";
                    Widgets.ascentInsetFor = null;
                    var now = Widgets.ascentInsetIn(d, xs[i], y0, h, ft), before = insetBefore309(d, xs[i], y0, h, ft);
                    Test.assertEqualMessage(Widgets.ascentInsetNeed, before[1], name + "the ink " + Widgets.ascentInsetNeed + " px past the edge, before " + before[1]);
                    Test.assertEqualMessage(now, before[0], name + "the inset " + now * d.w + " px, before " + before[0] * d.w);
                }
            }
        }
        return true;
    }

    // Widgets.ascentInsetIn as it was before #309, uncached: both numbers at each change of their text
    // within the route and at its ends, each number's box first, each number traced in full; as
    // [inset, the furthest ink past the edge in pixels before rounding].
    function insetBefore309(d as Draw, x as Float, y0 as Float, h as Float, ft as Boolean) as [Float, Float] {
        var font = d.semi(Widgets.NUMBER_SIZE), nx = x - Widgets.RING_OUTER - Widgets.NUMBER_SPACE;
        var digit = d.dc.getTextWidthInPixels("0", font), minus = d.dc.getTextWidthInPixels("-", font);
        var top = Climb.netAt(Climb.count()), lo = Climb.netLow(), hi = Climb.netHigh(), need = 0.0;
        var step = ft ? 5 : 1, k = ft ? 3.28084 : 1.0, topU = Widgets.ascentHeight(top.toFloat(), ft);
        var heights = [[lo.toFloat(), hi.toFloat()], [lo.toFloat(), hi.toFloat()]] as Array<Array<Float>>;
        var pts = [0] as Array<Number>;
        for (var t = 1; t <= 10000; t *= 10) {
            for (var g = 1; g <= 9; g++) {
                var v = g * t;
                if (v % step != 0) { continue; }
                pts.addAll(v == step ? [v, -v] : [v, v - step, -v, step - v]);
            }
        }
        for (var i = 0; i < pts.size(); i++) {
            for (var j = 0; j < 2; j++) {
                var a = j == 0 ? pts[i] : topU + pts[i];
                for (var side = -1; side <= 1; side += 2) {
                    var n = (a + side * 0.49 * step) / k;
                    if (n > lo && n < hi) { heights[j].add(n.toFloat()); }
                }
            }
        }
        var em = Graphics.getFontAscent(font) / 1000.0, r = d.w / 2, right = d.s(nx);
        var lift = Graphics.getFontAscent(font) - Graphics.getFontHeight(font) / 2;
        for (var e = 0; e < 2; e++) {
            var hs = heights[e];
            for (var q = 0; q < hs.size(); q++) {
                var n = hs[q];
                var num = Widgets.numbersAt(n, ft)[e];
                var base = d.s(Widgets.numberYs(y0 - Widgets.shareAt(n) * h, y0, h)[e]) + lift;
                var pen = right - Widgets.numberWidth(num, digit, minus);
                if (Widgets.inkBox(r, em, pen, base) <= need) { continue; }
                var over = Widgets.inkTrace(num.format("%d").toCharArray(), em, r, pen, base, digit, minus, -d.w, false);
                if (over > need) { need = over; }
            }
        }
        return [(Math.ceil(need - 0.0001) / d.w).toFloat(), need.toFloat()];
    }

    // A route of sections [len, up, grade], from a head at 1000 m, with the points given.
    function route(steps as Array<Array<Number> >, points as Array<Dictionary>) as Route {
        var sections = [] as Array<Dictionary>, len = 0;
        for (var i = 0; i < steps.size(); i++) {
            sections.add({"len" => steps[i][0], "up" => steps[i][1], "grade" => steps[i][2], "min" => 10,
                "name" => "S" + i, "side" => 0.0});
            len += steps[i][0];
        }
        var all = [{"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
            {"kind" => "top", "at" => len, "name" => "Top"}] as Array<Dictionary>;
        all.addAll(points);
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "p", "name" => "P", "short" => "P",
            "sections" => sections, "points" => all}) as Route;
    }

    // The half steps' colours: a full grade its colour of the map (A to E; F and F/G as E), a half step
    // the rounded mean of its neighbours, channel by channel. A MIP build has its own (PaletteTest).
    (:test)
    function halfStepColours(logger as Logger) as Boolean {
        var t = Palette.halfSteps(), c = Palette.HEAT_AMBER;
        if (Palette.mip) { return true; }
        Test.assertEqualMessage(t.size(), 13, "walking and twelve half steps");
        Test.assertEqualMessage(t[0], c[0], "walking");
        for (var k = 1; k <= 5; k++) { Test.assertEqualMessage(t[2 * k - 1], c[k], "full grade " + k); }
        for (var g = 10; g <= 12; g++) { Test.assertEqualMessage(t[g], c[5], "E/F to F/G as E"); }
        // C/D (6) between C (amber yellow) and D (amber).
        var mix = 0;
        for (var sh = 0; sh <= 16; sh += 8) {
            mix |= Math.round((((c[3] >> sh) & 0xff) + ((c[4] >> sh) & 0xff)) / 2.0).toNumber() << sh;
        }
        Test.assertEqualMessage(t[6], mix, "C/D");
        return true;
    }

    // The point of interest: the nearest; on a tie danger, then exit, then rest.
    (:test)
    function poiNearestThenInOrder(logger as Logger) as Boolean {
        var at100 = [{"kind" => "exit", "at" => 100, "name" => "Exit"}] as Array<Dictionary>;
        var both = [{"kind" => "exit", "at" => 100, "name" => "Exit"},
            {"kind" => "danger", "at" => 100, "name" => "Danger"}] as Array<Dictionary>;
        var steps = [[100, 100, 3], [20, 0, -1], [100, 100, 5]] as Array<Array<Number> >;
        Climb.use(route(steps, both), :ferrata);
        Test.assertEqualMessage(Widgets.poiNear(at(100.0), false), 0, "danger before exit and rest");
        Climb.use(route(steps, at100), :ferrata);
        Test.assertEqualMessage(Widgets.poiNear(at(100.0), false), 1, "exit before rest");
        Climb.use(route(steps, [] as Array<Dictionary>), :ferrata);
        Test.assertEqualMessage(Widgets.poiNear(at(100.0), false), 2, "the rest");
        Test.assertEqualMessage(Widgets.poiNear(at(220.0), true), Widgets.POI_TOP, "the top within the stretch");
        Test.assertEqualMessage(Widgets.poiNear(at(220.0), false), -1, "nothing without the ends");
        return true;
    }

    // What comes next: the next section of a different difficulty and its distance to 5 m, or the
    // top.
    (:test)
    function nextInMetres(logger as Logger) as Boolean {
        Climb.use(route([[100, 100, 1], [50, 0, 1], [100, 100, 3]] as Array<Array<Number> >, [] as Array<Dictionary>), :ferrata);
        var n = Widgets.nextSection(at(12.0), false);
        Test.assertEqualMessage(n[0], 2, "B after the two A sections");
        Test.assertEqualMessage(n[1], 140, "138 m, to 5 m");
        n = Widgets.nextSection(at(200.0), false);
        Test.assertEqualMessage(n[0], -1, "the top");
        Test.assertEqualMessage(n[1], 50, "50 m to the top");
        return true;
    }

    // The next line in feet (#148): the distance converted, to 20 ft (the round step at or above 5 m),
    // never relabelled; the group is placed by the widest line in the unit shown, the metric one or the
    // feet's (a change of units may move it, as the owner decided for the summary, #144).
    (:test)
    function nextInFeet(logger as Logger) as Boolean {
        Climb.use(route([[100, 100, 1], [50, 0, 1], [100, 100, 3]] as Array<Array<Number> >, [] as Array<Dictionary>), :ferrata);
        var n = Widgets.nextSection(at(12.0), true);
        Test.assertEqualMessage(n[0], 2, "B after the two A sections");
        Test.assertEqualMessage(n[1], 460, "138 m is 453 ft, to 20 ft");
        n = Widgets.nextSection(at(200.0), true);
        Test.assertEqualMessage(n[0], -1, "the top");
        Test.assertEqualMessage(n[1], 160, "50 m is 164 ft, to 20 ft");
        Test.assertEqualMessage(Widgets.nextText(n[1], true), " 160 ft", "in feet, never relabelled metres");
        Test.assertEqualMessage(Widgets.nextText(50, false), " 50 m", "in metres");
        var d = draw(), font = d.bold(0.0577);
        Test.assertEqualMessage(Widgets.longestNext(d, font, false), widestOf(d, font, ["B 150 m", "Top 100 m"]), "the longest in metres");
        Test.assertEqualMessage(Widgets.longestNext(d, font, true), widestOf(d, font, ["B 500 ft", "Top 320 ft"]), "the longest in feet");
        // One run of 300 m: "Top 300 m" against "Top 980 ft", as many digits, the m wider than the ft;
        // each unit measured on its own, so the metric line is the metric width and no wider.
        Climb.use(route([[300, 100, 1]] as Array<Array<Number> >, [] as Array<Dictionary>), :ferrata);
        var m = d.width(font, "Top 300 m"), f = d.width(font, "Top 980 ft");
        Test.assertMessage(m > f, "the metric line the wider: " + m + " against " + f);
        Test.assertEqualMessage(Widgets.longestNext(d, font, false), m, "in metres");
        Test.assertEqualMessage(Widgets.longestNext(d, font, true), f, "in feet, the narrower");
        return true;
    }

    function widestOf(d as Draw, font as Graphics.FontType, lines as Array<String>) as Float {
        var widest = 0.0;
        for (var i = 0; i < lines.size(); i++) {
            var w = d.width(font, lines[i]);
            if (w > widest) { widest = w; }
        }
        return widest;
    }

    // The ascent's numbers in feet (#148): converted, to 5 ft as the relative heights are, the top's
    // less the climber's; on the Daubenhorn the 841 m to the top reads 2760 ft.
    (:test)
    function ascentInFeet(logger as Logger) as Boolean {
        Climb.use(daubenhorn(false), :ferrata);
        Test.assertEqualMessage(Widgets.ascentNumbers(at(0.0), true).toString(), [0, 2760].toString(), "at the head");
        Test.assertEqualMessage(Widgets.ascentNumbers(at(Climb.totalD().toFloat()), true).toString(), [2760, 0].toString(), "at the top");
        Test.assertEqualMessage(Widgets.ascentNumbers(at(660.0), true).toString(), [130, 2630].toString(), "40 m up: 131 ft, 130");
        Test.assertEqualMessage(Widgets.ascentNumbers(at(660.0), false).toString(), [40, 801].toString(), "in metres");
        return true;
    }

    // The group's altitude row on pages 3 and 4 is laid out from its widest in the unit shown (#148):
    // above 3048 m the feet have five digits, and only the feet's row is that wide.
    (:test)
    function groupAltitudeInTheUnitShown(logger as Logger) as Boolean {
        Climb.use(route([[2200, 2100, 1]] as Array<Array<Number> >, [] as Array<Dictionary>), :ferrata);
        var d = draw(), font = d.semi(0.0962), unit = d.semi(0.0577), halves = [0.0, 0.0] as Array<Float>;
        for (var u = 0; u < 2; u++) {
            var ft = u == 1, w = 0.0;
            var vals = [Widgets.altitudeValue(Climb.netLow().toFloat(), ft), Widgets.altitudeValue(Climb.netHigh().toFloat(), ft)] as Array<Number>;
            for (var i = 0; i < 2; i++) {
                var e = d.width(font, vals[i].format("%d"));
                if (e > w) { w = e; }
            }
            halves[u] = (w + 0.007212 + d.width(unit, ft ? "ft" : "m")) / 2;
        }
        Test.assertEqualMessage(Widgets.altitudeValue(Climb.netHigh().toFloat(), true), 10150, "3100 m is 10171 ft, 10150 to 50 ft");
        Test.assertMessage(halves[1] > halves[0], "the feet the wider: " + halves[1] + " against " + halves[0]);
        Test.assertEqualMessage(Widgets.groupAltitudeHalf(d, false), halves[0], "the metres' half in metres");
        Test.assertEqualMessage(Widgets.groupAltitudeHalf(d, true), halves[1], "the feet's half in feet");
        return true;
    }

    // The stack's ticks in feet: every step in feet, where the route rises through them.
    (:test)
    function stackTicksInFeet(logger as Logger) as Boolean {
        Climb.use(DescentTest.downRoute(), :ferrata);
        // 1000 m is 3281 ft: 3300 to 3600 on the first climb, none down to 1050 m (3445 ft), then 3500
        // to 3700 on the second climb to 1150 m (3773 ft).
        var t = Widgets.stackTicks(true, 0.0, 200.0, 100, 3.28084);
        Test.assertEqualMessage(t[0].toString(), [3300, 3400, 3500, 3600, 3500, 3600, 3700].toString(), "altitudes in feet");
        Test.assertMessage(RouteTest.near(t[1][0], 3300 / 3.28084 - 1000), "3300 ft about 5.8 m up");
        return true;
    }

    // The front view on a long route like the Daubenhorn's 1545 m (#105): a point every 4 m of height on
    // the walls and one step on every other section, not a point every 4 m along the route (462 points,
    // which tripped the watchdog on the front page's first frame). The test runner does not enforce the
    // watchdog, so the point count stands in for it; the check on the watch stays the acceptance.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function frontViewLight(logger as Logger) as Boolean {
        var steps = [[600, 0], [60, 40], [40, 97], [60, 10], [30, 85], [25, 67], [80, 0], [60, 140], [120, 80],
            [40, 105], [100, 30], [200, 142], [120, 15], [10, 30]] as Array<Array<Number> >;
        useLong(steps);
        var pts = Widgets.frontPoints(), n = Climb.count();
        // The start, the walls' 131 points, one for each of the 8 other sections.
        Test.assertEqualMessage(pts.size(), 1 + 131 + 8, "points");
        // The points follow the route: distance never goes back, and the last is at the top's height.
        for (var j = 1; j < pts.size(); j++) { Test.assertMessage(pts[j][2] >= pts[j - 1][2], "distance at point " + j); }
        Test.assertMessage(RouteTest.near(pts[pts.size() - 1][1], Climb.netAt(n).toFloat()), "the top's height");
        var d = draw(), len = Climb.totalD().toFloat(), places = [0.0, 300.0, 700.0, len] as Array<Float>;
        for (var p = 0; p < places.size(); p++) {
            Pages.draw(2, d, at(places[p]));
            Pages.draw(3, d, at(places[p]));
        }
        return true;
    }

    // However much wall a route has, the walls together get at most FRONT_BUDGET points, a few more for
    // rounding (one per wall): 20 walls of 300 m would be 1500 points at one every 4 m.
    (:test)
    function frontViewWithinBudget(logger as Logger) as Boolean {
        var steps = [] as Array<Array<Number> >;
        for (var i = 0; i < 20; i++) { steps.add([50, 300] as Array<Number>); steps.add([200, 0] as Array<Number>); }
        useLong(steps);
        var pts = Widgets.frontPoints();
        Test.assertMessage(pts.size() <= 1 + Widgets.FRONT_BUDGET + 20 + 20, pts.size() + " points");
        Test.assertMessage(pts.size() >= Widgets.FRONT_BUDGET, pts.size() + " points: the walls still get their share");
        return true;
    }

    // Pages 3, 4 and 12 to 14 put what comes next above the box and the altitude below it (#157; owner,
    // 2026-11-28; pages 3 and 4, #222, owner 2026-12-03), but not on a section that descends, where what
    // comes next is below, nor on the approach, whose pages stay as they were. One section of each kind,
    // checked on the lines the pages drew: the altitude below the box's centre (0.5) when flipped.
    (:test)
    function nextAboveButOnADescentOrTheApproach(logger as Logger) as Boolean {
        Climb.use(RouteTest.demo(), :ferrata);
        var down = -1, up = -1;
        for (var i = 0; i < Climb.count(); i++) {
            if (Climb.descends(i)) { if (down < 0) { down = i; } } else if (up < 0) { up = i; }
        }
        Test.assertMessage(down >= 0 && up >= 0, "the demo has a descent and a climb");
        var d = draw();
        checkFlip(d, middle(up), true, "a climbing section");
        checkFlip(d, middle(down), false, "the descent");
        Climb.use(RouteTest.demo(), :approach);
        checkFlip(d, middle(0), false, "the approach");
        // Back to the ferrata, as the other tests expect.
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // The climber halfway along section i.
    function middle(i as Number) as Climb.State { return at((Climb.dAt(i) + Climb.dAt(i + 1)) / 2.0); }

    // Whether the last lines drawn put the altitude above the box and the next line below it.
    function altitudeAbove() as Boolean {
        var l = Widgets.linesDrawn as [Float, Float, Float];
        return l[0] < 0.5 && l[1] > 0.5 && l[2] > l[1];
    }

    // Pages 3, 4, 12, 13 and 14 drawn at st: what comes next above (flipped) or below.
    function checkFlip(d as Draw, st as Climb.State, flipped as Boolean, where as String) as Void {
        Test.assertEqualMessage(Widgets.nextAbove(st), flipped, where);
        var pages = [2, 3, 11, 12, 13] as Array<Number>;
        for (var q = 0; q < pages.size(); q++) {
            var p = pages[q];
            if (!inBuild(p)) { continue; }
            Widgets.linesDrawn = null;
            Pages.drawPage(p, d, st);
            var l = Widgets.linesDrawn as [Float, Float, Float];
            if (flipped) {
                Test.assertMessage(l[1] < 0.5 && l[0] > 0.5 && l[2] > l[0], "page " + (p + 1) + ", " + where + ": next above");
            } else {
                Test.assertMessage(altitudeAbove(), "page " + (p + 1) + ", " + where + ": the altitude above");
            }
        }
    }

    // Pages 3 and 4's group as drawn (#222; owner, 2026-12-03), as pages 12 to 14's (#157): on a climbing
    // section the next line above the box, its baseline GROUP_GAP above the box's top, and the altitude
    // below it, the top of its digits GROUP_GAP under the box's foot (its baseline 0.7 of its size
    // further), the whole line under the box; on a descent the altitude above and the next line below;
    // on the approach HEAD (its H) and the time to the head above, the next line below.
    // Every text of the group keeps GROUP_MARGIN clear of the round edge as drawn, at the size the tests
    // run at (half a pixel's leeway): the rows sit at new heights, and the group's place
    // (Widgets.groupPlace) is worked out from them. On
    // the demo's ferrata (which has a descent), the Daubenhorn's and the Sulzfluh's, in metres and feet.
    // Ferrata's build only: Ferrata Demo's draws these pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function frontGroupNextAbove(logger as Logger) as Boolean {
        var d = NextTest.recorder(), routes = [RouteTest.demo(), GradesTest.daubenhorn(), GradesTest.sulzfluh()] as Array<Route>;
        var descents = 0;
        try {
            for (var r = 0; r < routes.size(); r++) {
                Climb.use(routes[r], :ferrata);
                var up = -1, down = -1;
                for (var i = 0; i < Climb.count(); i++) {
                    if (Climb.descends(i)) { if (down < 0) { down = i; } } else if (up < 0) { up = i; }
                }
                for (var u = 0; u < 2; u++) {
                    Widgets.feetSet = u == 1;
                    var where = "route " + r + (u == 1 ? " in feet" : "");
                    frontOrder(d, middle(up), 0, where + ", a climbing section");
                    if (down >= 0) {
                        frontOrder(d, middle(down), 1, where + ", a descent");
                        descents++;
                    }
                }
            }
            Test.assertMessage(descents > 0, "a descent drawn");
            Climb.use(RouteTest.demo(), :approach);
            Widgets.feetSet = false;
            frontOrder(d, middle(0), 2, "the approach");
        } catch (e) {
            Widgets.feetSet = null;
            Climb.use(RouteTest.demo(), :ferrata);
            throw e;
        }
        Widgets.feetSet = null;
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Pages 3 and 4 drawn at st, the group's lines measured (frontGroupNextAbove): kind 0 a climbing
    // section (next above), 1 a descent, 2 the approach (the altitude's or HEAD's line above).
    function frontOrder(d as NextTest.RecDraw, st as Climb.State, kind as Number, where as String) as Void {
        var bh = 0.149038 * Pages.FRONT_GROUP, boxTop = 0.5 - bh / 2, boxFoot = 0.5 + bh / 2, px = 1.0 / d.w;
        var ft = Widgets.feet(), r = 0.5 - Widgets.GROUP_MARGIN;
        var upper = kind == 2 ? "H" : Widgets.altitudeNow(st, ft).format("%d");
        var above = boxTop - Widgets.GROUP_GAP, below = boxFoot + Widgets.GROUP_GAP;
        for (var p = 2; p <= 3; p++) {
            var here = where + ", page " + (p + 1);
            d.reset();
            Pages.drawPage(p, d, st);
            var next = -1;
            for (var t = 0; t < d.strs.size(); t++) {
                var s = d.strs[t];
                if (s.length() > 1 && s.find(" ") == 0) { next = t; }
            }
            var alt = d.strs.indexOf(upper);
            Test.assertMessage(next >= 0 && alt >= 0, here + ": the next line and " + upper + " in " + d.strs);
            var n = d.texts[next], a = d.texts[alt];
            if (kind == 0) {
                Test.assertMessage((n[3] - above).abs() < px, here + ": the next line's baseline above the box, " + n);
                Test.assertMessage((a[3] - (below + 0.7 * 0.0962)).abs() < px && a[1] > boxFoot, here + ": the altitude below the box, " + a);
            } else {
                Test.assertMessage((a[3] - above).abs() < px, here + ": " + upper + "'s baseline above the box, " + a);
                var nb = below + 0.7 * 0.0577 * Pages.FRONT_GROUP;
                Test.assertMessage((n[3] - nb).abs() < px && n[1] > boxFoot, here + ": the next line below the box, " + n);
            }
            for (var t = 0; t < d.texts.size(); t++) {
                var b = d.texts[t];
                if (b[0] > 0.5) { continue; }
                Test.assertMessage(NumbersTest.boxClear(d, b, r), here + ": " + d.strs[t] + " clear of the edge, " + b);
            }
        }
    }

    // The lines around the box, mirrored when flipped (#157): the upper line's baseline as far above the
    // box as the lower line's capitals are below it, and the poi word as far under the lower line.
    (:test)
    function groupLinesMirror(logger as Logger) as Boolean {
        var by = 0.5, bh = 0.149038, a = 0.0962, n = 0.0865;
        var was = Widgets.groupLines(by, bh, a, n, false), now = Widgets.groupLines(by, bh, a, n, true);
        Test.assertMessage(RouteTest.near(now[1], was[0]), "flipped: the next line where the altitude was");
        Test.assertMessage(RouteTest.near(now[0] - 0.7 * a, was[1] - 0.7 * n), "flipped: the altitude's capitals where the next line's were");
        Test.assertMessage(RouteTest.near(now[2] - now[0], was[2] - was[1]), "the poi as far under the lower line");
        Test.assertMessage(RouteTest.near(by - bh / 2 - was[0], was[1] - 0.7 * n - (by + bh / 2)), "the same gap above and below");
        return true;
    }

    // A route of [length, height] sections, sideways alternately, grade C.
    function useLong(steps as Array<Array<Number> >) as Void {
        var sections = [] as Array<Dictionary>, len = 0;
        for (var i = 0; i < steps.size(); i++) {
            sections.add({"len" => steps[i][0], "up" => steps[i][1], "grade" => 3, "min" => 10, "name" => "S" + i,
                "side" => i % 2 == 0 ? -0.6 : 0.4});
            len += steps[i][0];
        }
        Climb.use(Route.fromJson({"format" => 1, "units" => "m", "id" => "long", "name" => "Long", "short" => "Long",
            "sections" => sections, "points" => [
                {"kind" => "head", "at" => 0, "alt" => 2100, "name" => "Head"},
                {"kind" => "top", "at" => len, "name" => "Top"}]}) as Route, :ferrata);
    }
}
