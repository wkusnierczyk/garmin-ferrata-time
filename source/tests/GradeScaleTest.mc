using Toybox.Application;
using Toybox.Graphics;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// The grade scale (#58; design/real-functionality.md, section 5): the pages name the route's half steps
// A to F ("C/D") or on the K scale (A K1 to F K6, "K3/4", F/G K6+), walking W and a rest R on either;
// one setting, on the phone and in pages 20 and 21's menu (GradesTest). What is drawn is measured, on
// both scales: every name in a box stays inside it, on the K scale within Widgets.LABEL_ROOM of its
// width, and every name in a line or a row keeps its page's margin from the edge.
module GradeScaleTest {

    // A recording Draw: the boxes drawn in a colour, [x0, y0, x1, y1] (an outlined box's black inside is
    // not one; a trapezium's from its corners' rounding), and each text, [x0, the capitals' top, x1,
    // the baseline], with its string.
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
            if (c != Graphics.COLOR_BLACK) {
                boxes.add([x.toFloat(), y.toFloat(), (x + wd).toFloat(), (y + h).toFloat()] as Array<Float>);
            }
            Draw.roundRect(x, y, wd, h, r, c);
        }

        function roundPoly(pts as Array<Array<Float>>, r as Numeric, c as Number) as Void {
            if (c != Graphics.COLOR_BLACK) {
                var b = [pts[0][0], pts[0][1], pts[0][0], pts[0][1]] as Array<Float>, rf = r.toFloat();
                for (var i = 1; i < pts.size(); i++) {
                    if (pts[i][0] < b[0]) { b[0] = pts[i][0]; }
                    if (pts[i][1] < b[1]) { b[1] = pts[i][1]; }
                    if (pts[i][0] > b[2]) { b[2] = pts[i][0]; }
                    if (pts[i][1] > b[3]) { b[3] = pts[i][1]; }
                }
                boxes.add([b[0] - rf, b[1] - rf, b[2] + rf, b[3] + rf] as Array<Float>);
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

    function draw() as BoxDraw {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new BoxDraw(bitmap.getDc());
    }

    // A ferrata with every grade, walking to F/G, and a rest between C/D and D: sections 100 m long
    // and 50 m up.
    function everyGrade() as Route {
        var steps = [] as Array<Array<Number> >;
        for (var g = 0; g <= 12; g++) {
            steps.add([g, 10] as Array<Number>);
            if (g == 6) { steps.add([-1, 5] as Array<Number>); }
        }
        return GradesTest.graded(steps);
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

    // The smallest box drawn that holds the point (x, y), or null.
    function boxAt(d as BoxDraw, x as Float, y as Float) as Array<Float>? {
        var best = null, area = 2.0;
        for (var i = 0; i < d.boxes.size(); i++) {
            var b = d.boxes[i], a = (b[2] - b[0]) * (b[3] - b[1]);
            if (x >= b[0] && x <= b[2] && y >= b[1] && y <= b[3] && a < area) { best = b; area = a; }
        }
        return best;
    }

    function within(x as Float, y as Float, r as Float) as Boolean {
        return (x - 0.5) * (x - 0.5) + (y - 0.5) * (y - 0.5) <= r * r;
    }

    // The names drawn, checked: none of the other scale's own; a name of the scale in use whose middle
    // is in a box inside it, to the pixel, and on the K scale no wider than LABEL_ROOM of it; a name of
    // two letters or more outside a box (a next line, a row) within r of the centre where r is above 0.
    // Returns [the names drawn in boxes, the K scale's own names drawn].
    function check(d as BoxDraw, where as String, r as Float) as [Number, Number] {
        var px = 1.0 / d.w, inBoxes = 0, kNames = 0;
        for (var i = 0; i < d.strs.size(); i++) {
            var s = d.strs[i], t = d.texts[i];
            if (Widgets.kScale) {
                Test.assertMessage(!afOnly(s), where + ": " + s + " on the K scale");
            } else {
                Test.assertMessage(!kOnly(s), where + ": " + s + " on A to F");
            }
            if (!isName(s)) { continue; }
            if (kOnly(s)) { kNames++; }
            var b = boxAt(d, (t[0] + t[2]) / 2, (t[1] + t[3]) / 2);
            if (b != null) {
                inBoxes++;
                Test.assertMessage(t[0] >= b[0] - px && t[2] <= b[2] + px && t[1] >= b[1] - px && t[3] <= b[3] + px,
                    where + ": " + s + " " + t + " inside its box " + b);
                if (Widgets.kScale) {
                    Test.assertMessage(t[2] - t[0] <= Widgets.LABEL_ROOM * (b[2] - b[0]) + px,
                        where + ": " + s + " within its room, " + (t[2] - t[0]) + " of " + (b[2] - b[0]));
                }
            } else if (r > 0 && s.length() > 1) {
                Test.assertMessage(within(t[0], t[1], r) && within(t[2], t[1], r) && within(t[0], t[3], r + px)
                    && within(t[2], t[3], r + px), where + ": " + s + " " + t + " within " + r + " of the centre");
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
    // mocks' size; on the K scale a half step takes a box of its own width in the difficulty widget
    // (BOX_K) and a smaller Bold in the others.
    (:test)
    function boxesHoldTheirNames(logger as Logger) as Boolean {
        var d = draw(), ks = [1.0, Widgets.SATELLITE, Pages.BOXES_BIG, Pages.BOXES_BIG * Widgets.SATELLITE] as Array<Float>;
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
                        d.reset();
                        Widgets.bigDifficultyOf(d, g, 0.5, 0.5, big[j][0], big[j][1], big[j][2], false);
                        var where = scale + name + " in the large box " + j;
                        Test.assertEqualMessage(d.strs[0], name, where);
                        Test.assertEqualMessage(check(d, where, 0.0)[0], 1, where + ": in its box");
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
    // pages 20, 21 and 37 6 % of the width clear of it (Numbers.FIT_R), in metres and in feet.
    (:test, :noreplay)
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
                        for (var i = 0; i < Climb.count(); i += (r == 0 ? 1 : 2)) {
                            var st = GradesTest.at((Climb.dAt(i) + Climb.dAt(i + 1)) / 2.0, 1.0);
                            for (var p = 0; p < places.size(); p++) {
                                var place = places[p], rad = place == 2 || place == 3 ? group : (place < 7 || place == 10 ? 0.0 : Numbers.FIT_R);
                                d.reset();
                                Pages.draw(place, d, st);
                                var c = check(d, (s == 1 ? "K, " : "A to F, ") + "route " + r + (u == 1 ? " in feet" : "") + ", section " + i + ", place " + place, rad);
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
    (:test, :noreplay)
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

    // Page 37 chooses its size in the 416 fonts' widths (Numbers.REF_GRADE_K on the K scale): they are
    // the fonts' own, on a 416 screen.
    (:test)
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
