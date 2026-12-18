using Toybox.Application;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// The grade scale (#58; design/real-functionality.md, section 5): the pages name the route's half steps
// A to F ("C/D") or on the K scale (A K1 to F K6, "K3/4", F/G K6+), walking W and a rest R on either;
// one setting, on the phone and in pages 20 and 21's menu (GradesTest). What is drawn is measured, on
// both scales: every name in a box stays inside it, on the K scale within Widgets.LABEL_ROOM of its
// width, and every name in a line or a row keeps its page's margin from the edge.
module GradeScaleTest {

    // A recording Draw: the boxes drawn, each as its two side edges and its top and foot, [the left
    // edge's x0, y0, x1, y1, the right edge's x0, y0, x1, y1, the top, the foot, 1 in a colour or 0 in
    // black, the colour] (a rectangle's edges upright, a trapezium's slanted, from its corners' rounding; an
    // outlined box's black inside is a box in black), and each text, [x0, the capitals' top, x1, the
    // baseline], with its string.
    class BoxDraw extends Draw {
        var boxes as Array<Array<Float> > = [] as Array<Array<Float> >;
        var texts as Array<Array<Float> > = [] as Array<Array<Float> >;
        var strs as Array<String> = [] as Array<String>;

        function initialize(target as Graphics.Dc) { Draw.initialize(target); }

        function reset() as Void {
            boxes = [] as Array<Array<Float> >;
            texts = [] as Array<Array<Float> >;
            strs = [] as Array<String>;
        }

        function roundRect(x as Numeric, y as Numeric, wd as Numeric, h as Numeric, r as Numeric, c as Number) as Void {
            var x0 = x.toFloat(), y0 = y.toFloat(), x1 = (x + wd).toFloat(), y1 = (y + h).toFloat();
            boxes.add([x0, y0, x0, y1, x1, y0, x1, y1, y0, y1, c != Graphics.COLOR_BLACK ? 1.0 : 0.0, c.toFloat()] as Array<Float>);
            Draw.roundRect(x, y, wd, h, r, c);
        }

        // A trapezium (Widgets.trapeziumCorners): its corners' rounding clockwise from the top left.
        function roundPoly(pts as Array<Array<Float>>, r as Numeric, c as Number) as Void {
            if (pts.size() == 4) {
                var rf = r.toFloat();
                boxes.add([pts[0][0] - rf, pts[0][1], pts[3][0] - rf, pts[3][1], pts[1][0] + rf, pts[1][1], pts[2][0] + rf,
                    pts[2][1], pts[0][1] - rf, pts[3][1] + rf, c != Graphics.COLOR_BLACK ? 1.0 : 0.0, c.toFloat()] as Array<Float>);
            }
            Draw.roundPoly(pts, r, c);
        }

        function textTop(x as Numeric, y as Numeric, font as Graphics.FontType, str as String, c as Number, justify as Number) as Void {
            var wd = width(font, str), a = ascent(font), xf = x.toFloat(), yf = y.toFloat();
            var x0 = justify == Graphics.TEXT_JUSTIFY_LEFT ? xf : (justify == Graphics.TEXT_JUSTIFY_RIGHT ? xf - wd : xf - wd / 2);
            texts.add([x0, yf + a * (1 - CAP), x0 + wd, yf + a] as Array<Float>);
            strs.add(str);
            Draw.textTop(x, y, font, str, c, justify);
        }
    }

    // A box's left edge (side 0) or right edge (side 4) at height y.
    function edgeAt(b as Array<Float>, side as Number, y as Float) as Float {
        var x0 = b[side], y0 = b[side + 1], x1 = b[side + 2], y1 = b[side + 3];
        return y1 == y0 ? x0 : x0 + (x1 - x0) * (y - y0) / (y1 - y0);
    }

    // A box's extent, [x0, y0, x1, y1].
    function extent(b as Array<Float>) as Array<Float> {
        var l = b[0] < b[2] ? b[0] : b[2], r = b[4] > b[6] ? b[4] : b[6];
        return [l, b[8], r, b[9]] as Array<Float>;
    }

    function draw() as BoxDraw {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new BoxDraw(bitmap.getDc());
    }

    // A ferrata with every grade, walking to F/G, and a rest between C/D and D: sections 100 m long,
    // 50 m up, every third 30 m down (a trapezium on the pages with boxes).
    function everyGrade() as Route {
        var sections = [] as Array<Dictionary>, len = 0, grades = [] as Array<Number>;
        for (var g = 0; g <= 12; g++) {
            grades.add(g);
            if (g == 6) { grades.add(-1); }
        }
        for (var i = 0; i < grades.size(); i++) {
            sections.add({"len" => 100, "up" => i % 3 == 2 ? -30 : 50, "grade" => grades[i], "min" => 10,
                "name" => "S" + i, "side" => 0.0});
            len += 100;
        }
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "every", "name" => "Every grade", "short" => "Every",
            "sections" => sections, "points" => [
                {"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "top", "at" => len, "name" => "Top"}]}) as Route;
    }

    function inList(s as String, list as Array<String>) as Boolean {
        for (var i = 0; i < list.size(); i++) { if (list[i].equals(s)) { return true; } }
        return false;
    }

    // A name only the K scale has (K1 to K6+), or only A to F has: its half steps (A/B to F/G).
    function kOnly(s as String) as Boolean { return !s.equals("W") && inList(s, Widgets.K_NAME); }

    function afOnly(s as String) as Boolean { return s.find("/") != null && inList(s, Widgets.BOX_NAME); }

    // A name on the scale in use, or R.
    function isName(s as String) as Boolean {
        return s.equals("R") || inList(s, Widgets.kScale ? Widgets.K_NAME : Widgets.BOX_NAME);
    }

    // The smallest box drawn in a colour (colour 1) or in black (0) that holds the point (x, y), its
    // extent within ext where ext is given, or null.
    function boxAt(d as BoxDraw, x as Float, y as Float, colour as Float, ext as Array<Float>?) as Array<Float>? {
        var best = null, area = 2.0;
        for (var i = 0; i < d.boxes.size(); i++) {
            var b = d.boxes[i], e = extent(b), a = (e[2] - e[0]) * (e[3] - e[1]);
            if (b[10] != colour || x < e[0] || x > e[2] || y < e[1] || y > e[3] || a >= area) { continue; }
            if (ext != null && (e[0] < ext[0] || e[2] > ext[2] || e[1] < ext[1] || e[3] > ext[3])) { continue; }
            best = b;
            area = a;
        }
        return best;
    }

    // A whole grade's name on A to F (A to F, not W).
    function afWhole(s as String) as Boolean {
        return !s.equals("W") && s.find("/") == null && inList(s, Widgets.BOX_NAME);
    }

    function within(x as Float, y as Float, r as Float) as Boolean {
        return (x - 0.5) * (x - 0.5) + (y - 0.5) * (y - 0.5) <= r * r;
    }

    // The names drawn, checked: none of the other scale's own; a name of the scale in use whose middle
    // is in a box inside it to the pixel, within its slanted edges and within an outlined box's black
    // inside, from the capitals' top to the baseline, and on the K scale no wider than LABEL_ROOM of the
    // box at its baseline (a trapezium narrows towards its foot); a name of two letters or more outside
    // a box (a next line, a row) within r of the centre where r is above 0. On the K scale no A to F
    // name in a box, nor on a page of rows (rows: pages 20, 21 and 37, which draw no spaced words).
    // Returns [the names drawn in boxes, the K scale's own names drawn].
    function check(d as BoxDraw, where as String, r as Float) as [Number, Number] {
        return checkRows(d, where, r, false);
    }

    function checkRows(d as BoxDraw, where as String, r as Float, rows as Boolean) as [Number, Number] {
        var px = 1.0 / d.w, inBoxes = 0, kNames = 0;
        for (var i = 0; i < d.strs.size(); i++) {
            var s = d.strs[i], t = d.texts[i];
            var outer = boxAt(d, (t[0] + t[2]) / 2, (t[1] + t[3]) / 2, 1.0, null);
            // The messages built only on a failure: built on every pass they took most of the time
            // (#217; playbook, reference/testing.md).
            if (Widgets.kScale) {
                if (afOnly(s)) { Test.assertMessage(false, where + ": " + s + " on the K scale"); }
                if (afWhole(s) && (outer != null || rows)) { Test.assertMessage(false, where + ": " + s + ", A to F's, on the K scale"); }
            } else if (kOnly(s)) {
                Test.assertMessage(false, where + ": " + s + " on A to F");
            }
            if (!isName(s)) { continue; }
            if (kOnly(s)) { kNames++; }
            if (outer != null) {
                inBoxes++;
                var inner = boxAt(d, (t[0] + t[2]) / 2, (t[1] + t[3]) / 2, 0.0, extent(outer)), b = inner != null ? inner : outer;
                var inside = t[1] >= b[8] - px && t[3] <= b[9] + px;
                for (var k = 1; k <= 3; k += 2) {
                    inside = inside && t[0] >= edgeAt(b, 0, t[k]) - px && t[2] <= edgeAt(b, 4, t[k]) + px;
                }
                if (!inside) { Test.assertMessage(false, where + ": " + s + " " + t + " inside its box " + b); }
                if (Widgets.kScale) {
                    // A rectangle's room LABEL_ROOM of its width; a trapezium's its width inside its
                    // outline at the baseline less LABEL_GAP either side.
                    var slanted = outer[0] != outer[2], room = edgeAt(outer, 4, t[3]) - edgeAt(outer, 0, t[3]);
                    if (slanted) { room = edgeAt(b, 4, t[3]) - edgeAt(b, 0, t[3]) - 2 * Widgets.LABEL_GAP; } else { room *= Widgets.LABEL_ROOM; }
                    if (!(t[2] - t[0] <= room + px)) { Test.assertMessage(false, where + ": " + s + " within its room, " + (t[2] - t[0]) + " of " + room); }
                }
            } else if (r > 0 && s.length() > 1) {
                if (!(within(t[0], t[1], r) && within(t[2], t[1], r) && within(t[0], t[3], r + px) && within(t[2], t[3], r + px))) {
                    Test.assertMessage(false, where + ": " + s + " " + t + " within " + r + " of the centre");
                }
            }
        }
        return [inBoxes, kNames] as [Number, Number];
    }

    // The names: 0 walking (W), 1 A to 12 F/G with C/D between C and D; on the K scale A K1 to F K6,
    // C/D K3/4, E/F K5/6, F/G K6+ (owner, 2026-11-30); a rest R on either (owner, 2026-11-22).
    (:test)
    function namesOnBothScales(logger as Logger) as Boolean {
        try {
            var af = ["R", "W", "A", "A/B", "B", "B/C", "C", "C/D", "D", "D/E", "E", "E/F", "F", "F/G"] as Array<String>;
            var k = ["R", "W", "K1", "K1/2", "K2", "K2/3", "K3", "K3/4", "K4", "K4/5", "K5", "K5/6", "K6", "K6+"] as Array<String>;
            for (var s = 0; s < 2; s++) {
                Widgets.kScale = s == 1;
                for (var g = -1; g <= 12; g++) {
                    Test.assertEqualMessage(Widgets.gradeName(g), (s == 1 ? k : af)[g + 1], "grade " + g + (s == 1 ? " on K" : " on A to F"));
                }
            }
        } catch (e) {
            Widgets.kScale = false;
            throw e;
        }
        Widgets.kScale = false;
        return true;
    }

    // The choice is the gradeScale property, the phone's setting too: what the menu writes is what the
    // app reads as it starts or the settings change; any value but 1 reads as A to F.
    (:test)
    function theScaleIsAProperty(logger as Logger) as Boolean {
        try {
            Widgets.keepGradeScale(true);
            Test.assertEqualMessage(Application.Properties.getValue(Widgets.GRADE_SCALE), 1, "K written");
            Widgets.kScale = false;
            Widgets.loadGradeScale();
            Test.assertMessage(Widgets.kScale, "K read back");
            Widgets.keepGradeScale(false);
            Test.assertEqualMessage(Application.Properties.getValue(Widgets.GRADE_SCALE), 0, "A to F written");
            Widgets.kScale = true;
            Widgets.loadGradeScale();
            Test.assertMessage(!Widgets.kScale, "A to F read back");
            Application.Properties.setValue(Widgets.GRADE_SCALE, 7);
            Widgets.loadGradeScale();
            Test.assertMessage(!Widgets.kScale, "another value: A to F");
        } catch (e) {
            Widgets.keepGradeScale(false);
            throw e;
        }
        Widgets.keepGradeScale(false);
        return true;
    }

    // Every box holds its name, R and W too, at every size it is drawn at: the difficulty widget's
    // (pages 1 and 2, its satellites), the column's (pages 5 to 7) and the large box (pages 12 to 15,
    // and the group's on pages 3, 4 and 14), climbing or descending. On A to F the names keep the
    // mocks' size; on the K scale a half step is drawn a Bold smaller where it would crowd its box. The
    // widget at the sizes the pages draw it (pages 1 and 2: BOXES_BIG, its satellites that times
    // SATELLITE) and at 1.
    (:test)
    function boxesHoldTheirNames(logger as Logger) as Boolean {
        var d = draw(), ks = [1.0, Pages.BOXES_BIG, Pages.BOXES_BIG * Widgets.SATELLITE] as Array<Float>;
        try {
            for (var s = 0; s < 2; s++) {
                Widgets.kScale = s == 1;
                var scale = s == 1 ? "K, " : "A to F, ";
                for (var g = -1; g <= 12; g++) {
                    var name = Widgets.gradeName(g);
                    for (var j = 0; j < ks.size(); j++) {
                        for (var down = 0; down < (g >= 0 ? 2 : 1); down++) {
                            d.reset();
                            Widgets.badge(d, 0.5, 0.5, ks[j], g, down == 1);
                            var where = scale + name + " in the widget's box at " + ks[j] + (down == 1 ? ", descending" : "");
                            Test.assertEqualMessage(d.strs[0], name, where);
                            Test.assertEqualMessage(check(d, where, 0.0)[0], 1, where + ": in its box");
                            if (s == 0) {
                                var want = d.width(d.bold(Widgets.BOX_FS * ks[j]), name), t = d.texts[0];
                                Test.assertMessage((t[2] - t[0] - want).abs() < 0.0001, where + ": the mocks' size");
                            }
                        }
                    }
                    if (g < 0) { continue; }
                    // The large box, pages 12 to 15, and the group's, pages 3, 4 and 14 (k 1.5).
                    var big = [[Pages.SECTION_BW, Pages.SECTION_BH, 0.1683], [0.211538 * 1.5, 0.149038 * 1.5, 0.1106 * 1.5]] as Array<Array<Float> >;
                    for (var j = 0; j < big.size(); j++) {
                        for (var down = 0; down < 2; down++) {
                            d.reset();
                            Widgets.bigDifficultyOf(d, g, 0.5, 0.5, big[j][0], big[j][1], big[j][2], down == 1);
                            var where = scale + name + " in the large box " + j + (down == 1 ? ", descending" : "");
                            Test.assertEqualMessage(d.strs[0], name, where);
                            Test.assertEqualMessage(check(d, where, 0.0)[0], 1, where + ": in its box");
                        }
                    }
                }
            }
        } catch (e) {
            Widgets.kScale = false;
            throw e;
        }
        Widgets.kScale = false;
        return true;
    }

    // The pages as drawn on both scales: on a ferrata with every grade and a rest, the pages with boxes
    // (1 to 7, 12 to 15) at every section's middle, every name in its box and only the scale's own; on
    // the bundled routes the pages with names in lines or rows too: the next line on pages 3 and 4
    // within the group's margin of the edge (Widgets.GROUP_MARGIN), on pages 12 to 14 and the rows of
    // pages 20, 21 and 37 6 % of the width clear of it (Numbers.FIT_R), in metres and in feet. On the
    // bundled routes at every other section's middle and the last's; the rows (laid out once per part
    // from the widest values, every grade's row drawn wherever the climber is) at the first section's,
    // all at 0:00, and the last's, the values at their widest; pages 1 and 2 as their names are drawn,
    // in the difficulty widget alone (Pages.difficulty, the same on both), without the profiles (#217:
    // the test's time). Ferrata's build only: Ferrata Demo's draws these pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function pagesHoldTheirNames(logger as Logger) as Boolean {
        var d = draw(), routes = [everyGrade(), GradesTest.daubenhorn(), GradesTest.sulzfluh(), RouteTest.demo()] as Array<Route>;
        var boxed = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10] as Array<Number>;
        var lined = [2, 3, 7, 8, 9, Pages.GRADES_PAGE, Pages.ASCENT_GRADES_PAGE, Pages.AHEAD_PAGE] as Array<Number>;
        var group = 0.5 - Widgets.GROUP_MARGIN;
        try {
            for (var s = 0; s < 2; s++) {
                Widgets.kScale = s == 1;
                var inBoxes = 0, kNames = 0;
                for (var r = 0; r < routes.size(); r++) {
                    Climb.use(routes[r], :ferrata);
                    var places = r == 0 ? boxed : lined;
                    for (var u = 0; u < (r == 0 ? 1 : 2); u++) {
                        Widgets.feetSet = u == 1;
                        var n = Climb.count();
                        for (var i = 0; i < n; i = (r == 0 || i == n - 1 ? i + 1 : (i + 2 < n ? i + 2 : n - 1))) {
                            var st = GradesTest.at((Climb.dAt(i) + Climb.dAt(i + 1)) / 2.0, 1.0);
                            for (var p = 0; p < places.size(); p++) {
                                if (!PagesTest.placeInBuild(places[p])) { continue; }
                                var place = places[p], rad = place == 2 || place == 3 ? group : (place < 7 || place == 10 ? 0.0 : Numbers.FIT_R);
                                var rows = place == Pages.GRADES_PAGE || place == Pages.ASCENT_GRADES_PAGE || place == Pages.AHEAD_PAGE;
                                if (rows && i > 0 && i < n - 1 || place == 1) { continue; }
                                d.reset();
                                if (place == 0) { Pages.difficulty(d, st); } else { Pages.draw(place, d, st); }
                                var c = checkRows(d, (s == 1 ? "K, " : "A to F, ") + "route " + r + (u == 1 ? " in feet" : "") + ", section " + i + ", place " + place, rad, rows);
                                inBoxes += c[0];
                                kNames += c[1];
                            }
                        }
                    }
                }
                Test.assertMessage(inBoxes > 0, "names drawn in boxes");
                Test.assertEqualMessage(kNames > 0, s == 1, "the K scale's own names drawn on K only");
            }
        } catch (e) {
            Widgets.kScale = false;
            Widgets.feetSet = null;
            throw e;
        }
        Widgets.kScale = false;
        Widgets.feetSet = null;
        return true;
    }

    // A change of scale mid-climb lays out again what sizes from the names, as a change of units does,
    // and changing back draws the page as before: page 20's rows and page 37's table (their layouts
    // keep the scale), and pages 3 and 4's group (Widgets.groupPlace).
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function aChangeOfScaleLaysOutAgain(logger as Logger) as Boolean {
        var d = draw();
        try {
            Widgets.kScale = false;
            Climb.use(GradesTest.daubenhorn(), :ferrata);
            var st = GradesTest.at(Climb.totalD() / 2.0, 1.0);
            var places = [Pages.GRADES_PAGE, Pages.AHEAD_PAGE, 2] as Array<Number>;
            var keys = [Numbers.GRADES_KEY, Numbers.AHEAD_KEY, -1] as Array<Number>;
            var slots = [5, 4, -1] as Array<Number>;
            for (var p = 0; p < places.size(); p++) {
                if (!PagesTest.placeInBuild(places[p])) { continue; }
                Widgets.kScale = false;
                d.reset();
                Pages.draw(places[p], d, st);
                var first = d.texts.toString() + d.strs.toString(), placed = Widgets.groupPlace(d, 0.5, Pages.FRONT_GROUP, null);
                Widgets.kScale = true;
                d.reset();
                Pages.draw(places[p], d, st);
                var where = "place " + places[p];
                var c = check(d, where + " on K", places[p] == 2 ? 0.5 - Widgets.GROUP_MARGIN : Numbers.FIT_R);
                Test.assertMessage(c[1] > 0, where + ": the K names drawn");
                if (keys[p] >= 0) {
                    var L = Numbers.cache[keys[p]] as Array<Float>;
                    Test.assertEqualMessage(L[slots[p]], 1.0, where + ": laid out on K");
                } else {
                    var k = Widgets.groupPlace(d, 0.5, Pages.FRONT_GROUP, null);
                    Test.assertEqualMessage(Widgets.groupAt[3], 1.0, where + ": placed on K");
                    Test.assertMessage(k[0] >= placed[0], where + ": the wider next line keeps the group as far from the edge");
                }
                Widgets.kScale = false;
                d.reset();
                Pages.draw(places[p], d, st);
                Test.assertEqualMessage(d.texts.toString() + d.strs.toString(), first, where + ": as before on A to F again");
            }
        } catch (e) {
            Widgets.kScale = false;
            throw e;
        }
        Widgets.kScale = false;
        return true;
    }

    // A rest reads R, in a rest's blue (Widgets.REST), on every page that names a section (the owner's
    // pick on #58, 2026-11-22, applied 2026-12-01), on either scale: on the rest, the widget (pages 1
    // and 2), the large box (pages 3, 4 and 12 to 15) and the column (pages 5 to 7) draw R in a box of
    // that blue; just before it, page 12's next line names it R. What "next" means is unchanged: a rest
    // still counts as walking there.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function restsReadR(logger as Logger) as Boolean {
        var d = draw();
        try {
            Climb.use(everyGrade(), :ferrata);
            var rest = 7;
            Test.assertMessage(Climb.GRADE[rest] < 0, "the rest");
            var on = GradesTest.at((Climb.dAt(rest) + Climb.dAt(rest + 1)) / 2.0, 1.0);
            var before = GradesTest.at((Climb.dAt(rest - 1) + Climb.dAt(rest)) / 2.0, 1.0);
            for (var s = 0; s < 2; s++) {
                Widgets.kScale = s == 1;
                for (var place = 0; place <= 10; place++) {
                    if (!PagesTest.placeInBuild(place)) { continue; }
                    d.reset();
                    Pages.draw(place, d, on);
                    var where = (s == 1 ? "K" : "A to F") + ", on the rest, place " + place, found = false;
                    for (var i = 0; i < d.strs.size(); i++) {
                        if (!d.strs[i].equals("R")) { continue; }
                        var t = d.texts[i], b = boxAt(d, (t[0] + t[2]) / 2, (t[1] + t[3]) / 2, 1.0, null);
                        if (b != null && b[11].toNumber() == Widgets.REST) { found = true; }
                    }
                    Test.assertMessage(found, where + ": R in a rest's blue box");
                    check(d, where, 0.0);
                }
                // Page 12, Premium's (#295).
                if (PagesTest.placeInBuild(7)) {
                    d.reset();
                    Pages.draw(7, d, before);
                    var named = false;
                    for (var i = 0; i < d.strs.size(); i++) {
                        var t = d.texts[i];
                        if (d.strs[i].equals("R") && boxAt(d, (t[0] + t[2]) / 2, (t[1] + t[3]) / 2, 1.0, null) == null) { named = true; }
                    }
                    Test.assertMessage(named, (s == 1 ? "K" : "A to F") + ": page 12's next line names the rest R");
                }
                var n = Widgets.nextSection(before, false);
                Test.assertEqualMessage(n[0], rest, "next: the rest after C/D");
                n = Widgets.nextSection(on, false);
                Test.assertEqualMessage(n[0], rest + 1, "next from the rest: D, a rest counting as walking");
            }
        } catch (e) {
            Widgets.kScale = false;
            throw e;
        }
        Widgets.kScale = false;
        return true;
    }

    // Pages 1 and 2's difficulty widget keeps as clear of the edge on the K scale as on A to F: its K
    // half steps take A to F's wide box, their letters smaller, so the widget is the same size. Its
    // boxes' outer corners, over every section's middle of the bundled routes and a ferrata with every
    // grade, come no nearer the edge on K than on A to F. A to F's widget is the mock's: with three
    // half steps side by side its satellites' outer corners sit beyond 6 % of the width from the edge
    // (logged), so the check is against A to F, not against 6 %. The widget drawn alone (Pages.difficulty),
    // as pages 1 and 2 draw it, both at the same place: their profiles took most of the test's time
    // (#217). Ferrata's build only: Ferrata Demo's draws it with the same code (#217).
    (:test, :noreplay, :nodemo)
    function theWidgetKeepsItsMargin(logger as Logger) as Boolean {
        var d = draw(), routes = [everyGrade(), GradesTest.daubenhorn(), GradesTest.sulzfluh(), RouteTest.demo()] as Array<Route>;
        var worst = [0.0, 0.0] as Array<Float>;
        try {
            for (var s = 0; s < 2; s++) {
                Widgets.kScale = s == 1;
                for (var r = 0; r < routes.size(); r++) {
                    Climb.use(routes[r], :ferrata);
                    for (var i = 0; i < Climb.count(); i++) {
                        var st = GradesTest.at((Climb.dAt(i) + Climb.dAt(i + 1)) / 2.0, 1.0);
                        d.reset();
                        Pages.difficulty(d, st);
                        for (var b = 0; b < d.boxes.size(); b++) {
                            var e = extent(d.boxes[b]);
                            if (d.boxes[b][10] < 0.5 || e[1] < Pages.PROFILE_Y0) { continue; }
                            for (var c = 0; c < 4; c++) {
                                var x = e[c % 2 == 0 ? 0 : 2] - 0.5, y = e[c < 2 ? 1 : 3] - 0.5, far = Math.sqrt(x * x + y * y);
                                if (far > worst[s]) { worst[s] = far.toFloat(); }
                            }
                        }
                    }
                }
            }
        } catch (e) {
            Widgets.kScale = false;
            throw e;
        }
        Widgets.kScale = false;
        logger.debug("the widget's outer corners from the edge: A to F " + (0.5 - worst[0]) + ", K " + (0.5 - worst[1]) + " of the width");
        Test.assertMessage(worst[0] > 0.3, "the widget's boxes measured");
        Test.assertMessage(worst[1] <= worst[0] + 0.5 / d.w, "K no nearer the edge than A to F: " + worst[1] + " against " + worst[0]);
        return true;
    }

    // The parked stacks, pages 8 to 11: their symbols start after the widest name of the route at the
    // climber's size on the scale in use (Widgets.stackSideWidth), on A to F as before the K scale
    // came, so the stacks draw the same symbols; on K after the widest K name, and on A to F again as
    // before. Counted on the Daubenhorn and the Sulzfluh at every section's middle.
    // Ferrata's build only: Ferrata Demo's draws the pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function stacksKeepAToF(logger as Logger) as Boolean {
        var d = NextTest.recorder(), routes = [GradesTest.daubenhorn(), GradesTest.sulzfluh()] as Array<Route>;
        try {
            for (var r = 0; r < routes.size(); r++) {
                Climb.use(routes[r], :ferrata);
                var counts = [0, 0] as Array<Number>, widths = [0.0, 0.0, 0.0] as Array<Float>;
                for (var pass = 0; pass < 3; pass++) {
                    Widgets.kScale = pass == 1;
                    var f = d.bold(Widgets.SIDE_FS_NOW), want = 0.0;
                    for (var i = 0; i < Climb.count(); i++) {
                        var w = d.width(f, Widgets.gradeName(Widgets.section(i, false)));
                        if (w > want) { want = w; }
                    }
                    widths[pass] = Widgets.stackSideWidth(d);
                    Test.assertMessage((widths[pass] - want).abs() < 0.0001, "route " + r + ", pass " + pass + ": the widest name on the scale in use");
                    if (pass == 1) { continue; }
                    var n = 0;
                    for (var i = 0; i < Climb.count(); i++) {
                        var st = GradesTest.at((Climb.dAt(i) + Climb.dAt(i + 1)) / 2.0, 1.0);
                        for (var page = 7; page <= 10; page++) {
                            d.reset();
                            Pages.drawPage(page, d, st);
                            n += d.shapes.size() + d.texts.size();
                        }
                    }
                    counts[pass / 2] = n;
                }
                logger.debug("route " + r + ": " + counts[0] + " shapes and texts on pages 8 to 11, side " + widths[0] + " on A to F, " + widths[1] + " on K");
                Test.assertEqualMessage(widths[2], widths[0], "route " + r + ": A to F's width again");
                Test.assertEqualMessage(counts[1], counts[0], "route " + r + ": the same drawn on A to F again");
                Test.assertMessage(widths[1] > widths[0], "route " + r + ": the K names wider");
            }
        } catch (e) {
            Widgets.kScale = false;
            throw e;
        }
        Widgets.kScale = false;
        return true;
    }

    // Page 37 chooses its size in the 416 fonts' widths (Numbers.REF_GRADE_K on the K scale): they are
    // the fonts' own, on a 416 screen.
    (:premium, :test)
    function kWidthsAreTheFonts(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        if (d.w < 415.5 || d.w > 416.5) { return true; }
        var e = 0.5 / 416;
        for (var i = 0; i < 2; i++) {
            var bf = d.bold(Numbers.boldAtMost(Numbers.AHEAD_SIZES[i]));
            for (var g = 0; g < 13; g++) {
                Test.assertMessage((d.width(bf, Widgets.K_NAME[g]) - Numbers.REF_GRADE_K[i][g]).abs() <= e, "K grade " + g + " at " + i);
            }
        }
        return true;
    }
}
