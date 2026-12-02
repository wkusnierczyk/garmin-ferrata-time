using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// Pages 28 to 31 (#73, design/page-28.md): what is left to the next exit, rest and danger, and to the
// top: row 1 a word on a filled box, NEXT EXIT, NEXT REST, NEXT DANGER or TOP, with none of its kind
// ahead the kind's word in a dim box beside a red TOP; then the distance, the height and the time
// left, from the place on the ferrata, from the approach's rest on the approach; in the unit the
// watch shows; one layout for the four pages, chosen once per part from the widest values, 6 % of the
// width clear of the edge.
module NextTest {

    function at(d as Float, pace as Float) as Climb.State { return GradesTest.at(d, pace); }

    // Page kind's values as text, "{words}: {distance} {unit}, {height} {unit}, {time}", the words
    // row 1 shows.
    function text(st as Climb.State, kind as Number, ft as Boolean) as String {
        var v = Numbers.nextIn(st, kind, ft), t = Numbers.nextText(v), w = Numbers.nextWords(kind, v[0] > 0.5), unit = ft ? " ft" : " m";
        var s = "";
        for (var j = 0; j < w.size(); j++) { s += (j > 0 ? " + " : "") + w[j]; }
        return s + ": " + t[0] + unit + ", " + t[1] + unit + ", " + t[2];
    }

    // Pages 28 to 31 follow page 27 (pages 26 and 27, #72), page 32P after them (#209), page 37
    // the cycle's last.
    (:test)
    function pagesFollowPageTwentyThree(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.NEXT_PAGE, Pages.BATTERY_PAGE + 2, "page 28 after page 27");
        for (var k = 0; k < 4; k++) {
            Test.assertEqualMessage(Pages.pageAt(Pages.NEXT_PAGE + k), 27 + k, "page " + (28 + k) + " at its place");
        }
        Test.assertEqualMessage(Pages.PLAIN_PAGE, Pages.NEXT_PAGE + 4, "page 32P after page 31");
        Test.assertEqualMessage(Pages.pageAt(Pages.AHEAD_PAGE), Pages.AHEAD, "page 37 at its place");
        Test.assertEqualMessage(Pages.AHEAD_PAGE, Pages.COUNT - 1, "the cycle's last");
        return true;
    }

    // The ferrata's points, whichever part is in use: the exits and the dangers where the route file
    // puts them, the rests at their stretches' starts, the top at the end, each with the path, the
    // height gained and the guidebook's minutes from the head.
    (:test)
    function theFerratasPoints(logger as Logger) as Boolean {
        Climb.use(DescentTest.dipRoute(), :ferrata);
        var p = Climb.FERRATA_POINTS, want = [190, 150, 220, 330] as Array<Number>;
        for (var k = 0; k < 4; k++) {
            Test.assertEqualMessage(p[k].size(), 1, "one of kind " + k);
            Test.assertEqualMessage(p[k][0][0], want[k].toFloat(), "kind " + k + " where the file puts it");
        }
        // The exit: S0 (50 m, 20 m down), S1 (100 m, 100 m up), S2 (the rest, 40 m flat): the path
        // 53.85 + 141.42 + 40, the height 100 (S0 gains none), 30 minutes.
        Test.assertMessage((p[0][0][1] - 235.273).abs() < 0.01, "the path to the exit " + p[0][0][1]);
        Test.assertEqualMessage(p[0][0][2], 100.0, "the height to it");
        Test.assertEqualMessage(p[0][0][3], 30.0, "the minutes to it");
        // The danger halfway along S3, which goes down: half its path and minutes, no height.
        Test.assertMessage((p[2][0][1] - 268.814).abs() < 0.01, "the path to the danger " + p[2][0][1]);
        Test.assertEqualMessage(p[2][0][2], 100.0, "no height on the way down");
        Test.assertEqualMessage(p[2][0][3], 35.0, "half S3's minutes");
        var r = GradesTest.daubenhorn();
        Climb.use(r, :approach);
        Test.assertEqualMessage(Climb.FERRATA_POINTS[0].size(), 1, "the Daubenhorn's exit, on the approach too");
        Test.assertEqualMessage(Climb.FERRATA_POINTS[0][0][0], 790.0, "Obere Freiheit");
        Test.assertEqualMessage(Climb.FERRATA_POINTS[1][0][0], 700.0, "the rest at its stretch's start");
        Test.assertEqualMessage(Climb.FERRATA_POINTS[2].size(), 2, "two dangers");
        Climb.use(GradesTest.sulzfluh(), :ferrata);
        Test.assertEqualMessage(Climb.FERRATA_POINTS[0].size(), 0, "the Sulzfluh has no exit");
        Test.assertEqualMessage(Climb.FERRATA_POINTS[1][0][0], 295.0, "its rest");
        return true;
    }

    // On the ferrata: from the place to the next point of the kind, the path, the profile's height
    // less the climbed height and the guidebook's minutes at the climber's pace; past the last of a
    // kind, the kind's word dim beside TOP and the rows to the top; page 31 always to the top.
    (:test)
    function leftToTheNextPoint(logger as Logger) as Boolean {
        Numbers.toHead = null;
        Climb.use(DescentTest.dipRoute(), :ferrata);
        var st = at(0.0, 1.0);
        Test.assertEqualMessage(text(st, 0, false), "NEXT EXIT: 235 m, 100 m, 0:30", "page 28 at the head");
        Test.assertEqualMessage(text(st, 1, false), "NEXT REST: 195 m, 100 m, 0:20", "page 29");
        Test.assertEqualMessage(text(st, 2, false), "NEXT DANGER: 269 m, 100 m, 0:35", "page 30");
        Test.assertEqualMessage(text(st, 3, false), "TOP: 385 m, 120 m, 0:50", "page 31");
        // Past the exit and the rest, on the way down to the danger.
        st = at(200.0, 1.0);
        Test.assertEqualMessage(text(st, 0, false), "EXIT + TOP: 138 m, 20 m, 0:18", "no exit ahead: to the top");
        Test.assertEqualMessage(text(st, 1, false), "REST + TOP: 138 m, 20 m, 0:18", "no rest ahead");
        Test.assertEqualMessage(text(st, 2, false), "NEXT DANGER: 22 m, 0 m, 0:03", "the danger, no height on the way down");
        Test.assertEqualMessage(text(st, 3, false), "TOP: 138 m, 20 m, 0:18", "page 31");
        // At the exit it is behind.
        Test.assertMessage(text(at(190.0, 1.0), 0, false).find("EXIT + TOP") == 0, "at the exit");
        // At the climber's pace; in feet, converted.
        Test.assertEqualMessage(text(at(0.0, 1.5), 0, false), "NEXT EXIT: 235 m, 100 m, 0:45", "at 1.5");
        Test.assertEqualMessage(text(at(0.0, 1.0), 0, true), "NEXT EXIT: 772 ft, 328 ft, 0:30", "in feet");
        // The climbed height, not the profile's (st.u, as page 16): 30 m more climbed, 30 m less to go.
        var more = Climb.State.placed(0.0, 30.0, 0.0, 1.0, 480.0, 25);
        Test.assertEqualMessage(text(more, 0, false), "NEXT EXIT: 235 m, 70 m, 0:30", "the climbed height");
        // At the top, nothing left.
        Test.assertEqualMessage(text(at(Climb.totalD().toFloat(), 1.0), 3, false), "TOP: 0 m, 0 m, 0:00", "at the top");
        // The Sulzfluh has no exit: page 28 always counts to the top.
        Climb.use(GradesTest.sulzfluh(), :ferrata);
        st = at(0.0, 1.0);
        var top = text(st, 3, false);
        Test.assertEqualMessage(text(st, 0, false), "EXIT + " + top, "the Sulzfluh: EXIT dim, TOP");
        return true;
    }

    // On the approach (#90) the whole ferrata is ahead: the distance and the time are the rest of the
    // approach and the ferrata's to the point from the head, the height the ferrata's only; with the
    // tracker's distance and time to the head (Numbers.toHead), those.
    (:test)
    function theApproachAddsItsRest(logger as Logger) as Boolean {
        Numbers.toHead = null;
        Climb.use(GradesTest.daubenhorn(), :approach);
        var st = at(0.0, 1.0);
        // 2400 m of approach (40 minutes) and 928 m of path, 232 m up, 104 minutes to the exit; the
        // approach's 278 m down never counts.
        Test.assertEqualMessage(text(st, 0, false), "NEXT EXIT: 3328 m, 232 m, 2:24", "page 28");
        Test.assertEqualMessage(text(st, 3, false), "TOP: 4391 m, 841 m, 6:10", "page 31");
        Test.assertEqualMessage(text(at(0.0, 1.2), 0, false), "NEXT EXIT: 3328 m, 232 m, 2:53", "at 1.2");
        Test.assertEqualMessage(text(st, 0, true), "NEXT EXIT: 10919 ft, 761 ft, 2:24", "five digits in feet");
        Test.assertEqualMessage(text(at(Climb.totalD().toFloat(), 1.0), 0, false), "NEXT EXIT: 928 m, 232 m, 1:44", "at the head");
        Numbers.toHead = [1000.0, 30.0];
        Test.assertEqualMessage(text(at(0.0, 1.2), 0, false), "NEXT EXIT: 1928 m, 232 m, 2:35", "the tracker's rest of the approach");
        Numbers.toHead = null;
        return true;
    }

    // What nextPoint draws for page kind at state st, in feet (ft) or metres, recorded as it draws it
    // (RecDraw): [the boxes' row, then each row's [x0, y0, x1, y1]: the number, its unit and its symbol
    // together], and, for holding still, the positions [the number's right edge, the unit's left edge,
    // the symbol's left and right edges, the baseline] of each row in turn. On the way: every box word
    // inside its box, every number within the layout's column, its unit after it and the symbol after
    // the unit. Each message built only on a failure: built on every pass they took most of the time of
    // the tests that draw the climb through (#217; playbook, reference/testing.md).
    function drawn(d as RecDraw, st as Climb.State, kind as Number, ft as Boolean, where as String) as Array<Array<Float> > {
        d.reset();
        Numbers.nextPointIn(d, st, kind, ft);
        var G = Numbers.nextGeometry(d, Numbers.cache[Numbers.NEXT_KEY] as Array<Float>), eps = 0.5 / d.w;
        var n = d.boxes.size(), row = d.boxes[0];
        if (!(n == 1 || n == 2)) { Test.assertMessage(false, where + ": " + n + " boxes"); }
        for (var j = 0; j < n; j++) {
            var b = d.boxes[j], t = d.texts[j];
            if (!(t[0] >= b[0] - eps && t[2] <= b[2] + eps && t[1] >= b[1] - eps && t[3] <= b[3] + eps)) {
                Test.assertMessage(false, where + ": the word " + d.strs[j] + " inside its box");
            }
            row = union(row, b);
        }
        var out = [row] as Array<Array<Float> >, pos = [] as Array<Float>;
        var nums = [] as Array<Array<Float> >, units = [] as Array<Array<Float> >;
        for (var j = n; j < d.texts.size(); j++) {
            if (d.justs[j] == Graphics.TEXT_JUSTIFY_RIGHT) { nums.add(d.texts[j]); } else { units.add(d.texts[j]); }
        }
        if (nums.size() != 3) { Test.assertEqualMessage(nums.size(), 3, where + ": three numbers"); }
        if (units.size() != 2) { Test.assertEqualMessage(units.size(), 2, where + ": two units"); }
        for (var k = 0; k < 3; k++) {
            var t = nums[k], box = t, sym = [2.0, 2.0, -1.0, -1.0] as Array<Float>, found = false;
            if (!(t[0] >= G[2] - eps)) { Test.assertMessage(false, where + ", row " + k + ": a number left of its column"); }
            for (var i = 0; i < d.shapes.size(); i++) {
                var sh = d.shapes[i];
                if (nearestRow(nums, (sh[1] + sh[3]) / 2) == k) { sym = union(sym, sh); found = true; }
            }
            if (!found) { Test.assertMessage(false, where + ", row " + k + ": a symbol"); }
            var ux = sym[0];
            if (k < 2) {
                var u = units[k];
                if (!(u[0] >= t[2])) { Test.assertMessage(false, where + ", row " + k + ": the unit after the number"); }
                if (!(u[2] <= sym[0] + eps)) { Test.assertMessage(false, where + ", row " + k + ": the unit into the symbol"); }
                box = union(box, u);
                ux = u[0];
            }
            if (!(t[2] <= sym[0] + eps)) { Test.assertMessage(false, where + ", row " + k + ": the number into the symbol"); }
            out.add(union(box, sym));
            pos.addAll([t[2], ux, sym[0], sym[2], t[3]] as Array<Float>);
        }
        out.add(pos);
        return out;
    }

    // The row (0 to 2) whose number's middle, of the numbers drawn, is nearest y.
    function nearestRow(nums as Array<Array<Float> >, y as Float) as Number {
        var best = 0, off = 2.0;
        for (var k = 0; k < nums.size(); k++) {
            var e = ((nums[k][1] + nums[k][3]) / 2 - y).abs();
            if (e < off) { best = k; off = e; }
        }
        return best;
    }

    function union(a as Array<Float>, b as Array<Float>) as Array<Float> {
        return [a[0] < b[0] ? a[0] : b[0], a[1] < b[1] ? a[1] : b[1], a[2] > b[2] ? a[2] : b[2], a[3] > b[3] ? a[3] : b[3]] as Array<Float>;
    }

    // Whether the boxes' row and every row drawn (drawn's first four) keep 6 % of the width clear of the
    // edge, to half a pixel. The message built only on a failure (#217).
    function allClear(d as Draw, boxes as Array<Array<Float> >, where as String) as Void {
        for (var b = 0; b < 4; b++) {
            if (!NumbersTest.boxClear(d, boxes[b], Numbers.FIT_R)) {
                Test.assertMessage(false, where + (b == 0 ? ": the boxes " : ": row " + (b - 1) + " ") + boxes[b]);
            }
        }
    }

    function recorder() as RecDraw {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new RecDraw(bitmap.getDc());
    }

    // Through the climb of every part (the demo's, the Daubenhorn's and the Sulzfluh's ferratas and
    // approaches) and on the route that dips, in metres and in feet, on all four pages: what is drawn
    // holds still, the same on the four pages (every number's right edge, every unit, every symbol and
    // every baseline where they were), every number within its column, and the boxes and the rows 6 %
    // of the width clear of the edge (at the size the tests run at, 416 in CI). Only a value outgrowing
    // its column (the states' last, a pace that puts the time past 100 hours on the demo's approach)
    // moves them, once, and the columns then stay wide: the layout's digits never fall. At
    // GradesTest.sampled's states, which keep that last state and every section's boundary (#217).
    // Ferrata's build only: the replay's and Ferrata Demo's draw these pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function pagesFitAndHoldStill(logger as Logger) as Boolean {
        Numbers.toHead = null;
        var d = recorder(), ps = GradesTest.parts();
        ps.add([DescentTest.dipRoute(), :ferrata]);
        for (var p = 0; p < ps.size(); p++) {
            for (var u = 0; u < 2; u++) {
                var ft = u == 1, where = "part " + p + (ft ? ", feet" : ", metres"), first = null as Array<Float>?, was = [0.0, 0.0] as Array<Float>;
                Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                var sts = GradesTest.sampled();
                for (var s = 0; s < sts.size(); s++) {
                    for (var kind = 0; kind < 4; kind++) {
                        var msg = where + " at state " + s + " on page " + (28 + kind), b = drawn(d, sts[s], kind, ft, msg);
                        allClear(d, b, msg);
                        var L = Numbers.cache[Numbers.NEXT_KEY] as Array<Float>;
                        if (!(L[1] >= was[0] && L[2] >= was[1])) { Test.assertMessage(false, msg + ": the columns never narrow"); }
                        if (L[1] != was[0] || L[2] != was[1]) { first = null; was = [L[1], L[2]] as Array<Float>; }
                        if (first == null) { first = b[4]; }
                        for (var i = 0; i < first.size(); i++) {
                            if (!((b[4][i] - first[i]).abs() < 0.0001)) {
                                Test.assertMessage(false, msg + ": position " + i + " moved, " + b[4][i] + " from " + first[i]);
                            }
                        }
                    }
                }
            }
        }
        return true;
    }

    // The size is chosen in the 416 px widths, so every screen chooses the same: on the bundled routes
    // 52, on both parts, in metres and in feet (the Daubenhorn's and the Sulzfluh's approaches five
    // digits in feet). The 416 widths are the 416 fonts' (checked on a 416 screen).
    (:test)
    function sizeTheSameOnEveryScreen(logger as Logger) as Boolean {
        Numbers.toHead = null;
        var ps = GradesTest.parts(), digits = [4, 4, 4, 4, 4, 4, 4, 5, 4, 4, 4, 5] as Array<Number>;
        for (var p = 0; p < ps.size(); p++) {
            for (var u = 0; u < 2; u++) {
                Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                var L = Numbers.nextLayout(at(0.0, 1.0), u == 1), where = "part " + p + (u == 1 ? ", feet" : ", metres");
                Test.assertEqualMessage(Math.round(L[0] * 416).toNumber(), 52, where + ": the size");
                Test.assertEqualMessage(L[1].toNumber(), digits[2 * p + u], where + ": the distance's digits");
            }
        }
        var d = PagesTest.draw();
        if (d.w < 415.5 || d.w > 416.5) { return true; }
        var e = 0.5 / 416;
        for (var i = 0; i < Numbers.NEXT_SIZES.size(); i++) {
            var f = Numbers.NEXT_SIZES[i], sf = d.semi(f), uf = d.semi(Numbers.unitSize(f));
            Test.assertMessage((d.width(sf, "0") - Numbers.REF_NEXT_DIGIT[i]).abs() <= e, "digit " + i);
            Test.assertMessage((d.width(sf, ":") - Numbers.REF_NEXT_COLON[i]).abs() <= e, "colon " + i);
            Test.assertMessage((d.width(uf, "m") - Numbers.REF_NEXT_M[i]).abs() <= e, "m " + i);
            Test.assertMessage((d.width(uf, "ft") - Numbers.REF_NEXT_FT[i]).abs() <= e, "ft " + i);
        }
        var bf = d.bold(Numbers.BOX_FONT);
        for (var k = 0; k < 4; k++) {
            Test.assertMessage((d.width(bf, Numbers.NEXT_WORD[k]) - Numbers.REF_WORD[k]).abs() <= e, Numbers.NEXT_WORD[k]);
        }
        for (var k = 0; k < 3; k++) {
            Test.assertMessage((d.width(bf, Numbers.NONE_WORD[k]) - Numbers.REF_WORD[4 + k]).abs() <= e, Numbers.NONE_WORD[k]);
        }
        return true;
    }

    // A route made of an approach len metres long and the dip's ferrata.
    function longApproach(len as Number) as Route {
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "far", "name" => "Far", "short" => "Far",
            "approach" => [{"len" => len, "up" => 100, "grade" => 0, "min" => 600, "name" => "Walk", "side" => 0.0}],
            "sections" => [{"len" => 100, "up" => 100, "grade" => 5, "min" => 30, "name" => "Wall", "side" => 0.0},
                {"len" => 100, "up" => 0, "grade" => -1, "min" => 10, "name" => "Rest", "side" => 0.0}],
            "points" => [{"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "exit", "at" => 100, "name" => "Exit"},
                {"kind" => "top", "at" => 200, "name" => "Top"}]}) as Route;
    }

    // Page 16's step-down: a distance too wide for 52 (seven digits) steps down to the largest size that
    // keeps the table 6 % clear, 46, and fits as drawn; a time of ten hours or more is laid out with
    // hh:mm from the part's first frame.
    (:test)
    function aWideDistanceStepsDown(logger as Logger) as Boolean {
        Numbers.toHead = null;
        var d = recorder();
        Climb.use(longApproach(1000000), :approach);
        var st = at(0.0, 1.0);
        var L = Numbers.nextLayout(st, false);
        Test.assertEqualMessage(L[1].toNumber(), 7, "seven digits");
        Test.assertEqualMessage(L[0], Numbers.NEXT_SIZES[1], "46");
        Test.assertEqualMessage(L[2].toNumber(), 2, "ten hours and more: hh:mm");
        for (var kind = 0; kind < 4; kind++) { allClear(d, drawn(d, st, kind, false, "page " + (28 + kind)), "page " + (28 + kind)); }
        Climb.use(longApproach(2000), :approach);
        Test.assertEqualMessage(Numbers.nextLayout(at(0.0, 1.0), true)[0], Numbers.F52, "a short one at 52");
        return true;
    }

    // A pace that later adds a digit to the hours widens the time's column by it for the rest of the
    // part, the size kept: as the pace comes back it stays wide, so the table does not jump back and
    // forth about ten hours.
    (:test)
    function aLongPauseWidensTheTime(logger as Logger) as Boolean {
        Numbers.toHead = null;
        var d = recorder();
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        var st = at(0.0, 1.0), narrow = drawn(d, st, 3, false, "the head"), L = Numbers.cache[Numbers.NEXT_KEY] as Array<Float>;
        Test.assertEqualMessage(L[2].toNumber(), 1, "h:mm at the head");
        var spike = drawn(d, at(Climb.totalD() / 4.0, 4.0), 3, false, "the spike");
        allClear(d, spike, "the spike");
        Test.assertMessage(Numbers.cache[Numbers.NEXT_KEY] == L, "the layout kept");
        Test.assertEqualMessage(L[0], Numbers.F52, "the size kept");
        Test.assertEqualMessage(L[2].toNumber(), 2, "hh:mm past ten hours at 4");
        Test.assertMessage(spike[4][0] != narrow[4][0], "the table moved once for the wider column");
        var back = drawn(d, at(Climb.totalD() / 4.0, 1.0), 3, false, "the pace back");
        Test.assertEqualMessage(L[2].toNumber(), 2, "hh:mm kept as the pace comes back");
        for (var i = 0; i < back[4].size(); i++) { Test.assertEqualMessage(back[4][i], spike[4][i], "position " + i + " kept"); }
        return true;
    }

    // On the approach, a GPS distance to the head longer than the approach (the climber starts before
    // it) widens the distance's column for the rest of the part, the size kept, and it fits.
    (:test)
    function aLongerWayWidensTheDistance(logger as Logger) as Boolean {
        var d = recorder();
        Numbers.toHead = null;
        Climb.use(RouteTest.demo(), :approach);
        var st = at(0.0, 1.0), L = Numbers.nextLayout(st, false);
        Test.assertEqualMessage(L[1].toNumber(), 4, "four digits on the demo's approach");
        Numbers.toHead = [20000.0, 30.0];
        allClear(d, drawn(d, st, 3, false, "20 km away"), "20 km away");
        Test.assertEqualMessage(L[1].toNumber(), 5, "five digits");
        Numbers.toHead = null;
        drawn(d, st, 3, false, "back on the approach");
        Test.assertEqualMessage(L[1].toNumber(), 5, "and kept");
        Test.assertEqualMessage(L[0], Numbers.F52, "the size kept");
        return true;
    }

    // A route with an exit and a danger on its approach, 1000 m in two 500 m walks of 300 minutes each:
    // the exit at the second walk's start, the danger 300 m before the head; on the ferrata a wall and
    // a rest.
    function approachPoints() as Route {
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "ap", "name" => "Ap", "short" => "Ap",
            "approach" => [{"len" => 500, "up" => 0, "grade" => 0, "min" => 300, "name" => "Walk 1", "side" => 0.0},
                {"len" => 500, "up" => 0, "grade" => 0, "min" => 300, "name" => "Walk 2", "side" => 0.0}],
            "sections" => [{"len" => 100, "up" => 100, "grade" => 5, "min" => 30, "name" => "Wall", "side" => 0.0},
                {"len" => 100, "up" => 0, "grade" => -1, "min" => 10, "name" => "Rest", "side" => 0.0}],
            "points" => [{"kind" => "exit", "at" => -500, "name" => "Road"},
                {"kind" => "danger", "at" => -300, "name" => "Rockfall"},
                {"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "top", "at" => 200, "name" => "Top"}]}) as Route;
    }

    // On the approach the next point is the next on the way, on the approach itself if one is ahead
    // there: its distance and time the rest of the approach less the point's to the head, no height;
    // once passed, the ferrata's next.
    (:test)
    function theApproachsOwnPointsComeFirst(logger as Logger) as Boolean {
        Numbers.toHead = null;
        Climb.use(approachPoints(), :approach);
        var st = at(0.0, 1.0);
        Test.assertEqualMessage(text(st, 0, false), "NEXT EXIT: 500 m, 0 m, 5:00", "the approach's exit");
        Test.assertEqualMessage(text(st, 2, false), "NEXT DANGER: 700 m, 0 m, 7:00", "the approach's danger");
        Test.assertEqualMessage(text(st, 1, false), "NEXT REST: 1141 m, 100 m, 10:30", "the ferrata's rest");
        st = at(800.0, 1.0);
        Test.assertMessage(text(st, 0, false).find("EXIT + TOP") == 0, "past the exit, none on the ferrata");
        Test.assertMessage(text(st, 2, false).find("DANGER + TOP") == 0, "past the danger, none on the ferrata");
        // With the tracker's distance to the head: that, less the danger's 300 m to the head.
        Numbers.toHead = [400.0, 100.0];
        Test.assertEqualMessage(text(at(600.0, 1.0), 2, false), "NEXT DANGER: 100 m, 0 m, 0:00", "by the tracker's distance");
        Numbers.toHead = null;
        return true;
    }

    // The dim box: the mock's #4a5050; on MIP (#39) one level down, 555555, never black; black words.
    (:test)
    function theDimBox(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Palette.use(PaletteTest.mip());
        var mip = d.dimmed(Pages.DIM, Numbers.NONE_DIM, 1);
        Palette.use({} as Dictionary);
        var off = d.dimmed(Pages.DIM, Numbers.NONE_DIM, 1);
        PaletteTest.restore();
        Test.assertEqualMessage(off, 0x4a5050, "the mock's");
        Test.assertEqualMessage(mip, 0x555555, "on MIP the last grey above black");
        return true;
    }

    // The four pages draw at every place, on every part checked (GradesTest.sampled's states, every
    // section's boundary among them, #217), and on the route that dips below its head; a throw fails
    // the test. Ferrata's build only: Ferrata Demo's draws these pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function pagesDrawEverywhere(logger as Logger) as Boolean {
        Numbers.toHead = null;
        var d = PagesTest.draw(), ps = GradesTest.parts();
        DescentTest.drawsEverywhere(DescentTest.dipRoute(), Pages.NEXT, Pages.NEXT + 3);
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var sts = GradesTest.sampled();
            for (var s = 0; s < sts.size(); s++) {
                for (var k = 0; k < 4; k++) { Pages.draw(Pages.NEXT_PAGE + k, d, sts[s]); }
            }
        }
        return true;
    }

    // A Draw that records what it draws, in shares of the width: each text's [left, its capitals' top,
    // right, baseline] with its string, justification and colour, the boxes (rounded rectangles as high
    // as pages 28 to 31's boxes) and every other shape's extent, [x0, y0, x1, y1] (the symbols'), with
    // its colour (pages 22 and 23, MarginTest).
    class RecDraw extends Draw {
        var texts as Array<Array<Float> > = [] as Array<Array<Float> >;
        var strs as Array<String> = [] as Array<String>;
        var justs as Array<Number> = [] as Array<Number>;
        var cols as Array<Number> = [] as Array<Number>;
        var shapeCols as Array<Number> = [] as Array<Number>;
        var boxes as Array<Array<Float> > = [] as Array<Array<Float> >;
        var shapes as Array<Array<Float> > = [] as Array<Array<Float> >;
        // The strokes (brush, seg, arc) and dots drawn in the climber's orange: the outline on the
        // route (#90: none on the approach); and the half-transparent boxes (shade), [x0, y0, x1, y1].
        var climber as Number = 0;
        var shades as Array<Array<Float> > = [] as Array<Array<Float> >;

        function initialize(target as Graphics.Dc) { Draw.initialize(target); }

        function reset() as Void {
            texts = [] as Array<Array<Float> >;
            strs = [] as Array<String>;
            justs = [] as Array<Number>;
            cols = [] as Array<Number>;
            shapeCols = [] as Array<Number>;
            boxes = [] as Array<Array<Float> >;
            shapes = [] as Array<Array<Float> >;
            climber = 0;
            shades = [] as Array<Array<Float> >;
            frames = [] as Array<Array<Float> >;
            framePens = [] as Array<Float>;
            frameCols = [] as Array<Number>;
        }

        function brush(x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric, r as Numeric, c as Number) as Void {
            if (c == Widgets.CLIMBER) { climber++; }
            Draw.brush(x1, y1, x2, y2, r, c);
        }

        function seg(x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric, pen as Numeric, c as Number, round as Boolean) as Void {
            if (c == Widgets.CLIMBER) { climber++; }
            Draw.seg(x1, y1, x2, y2, pen, c, round);
        }

        function arc(r as Numeric, a0 as Numeric, a1 as Numeric, c as Number, pen as Numeric) as Void {
            if (c == Widgets.CLIMBER) { climber++; }
            Draw.arc(r, a0, a1, c, pen);
        }

        function shade(x as Numeric, y as Numeric, wd as Numeric, h as Numeric, r as Numeric, a as Number) as Void {
            shades.add([x.toFloat(), y.toFloat(), (x + wd).toFloat(), (y + h).toFloat()] as Array<Float>);
            Draw.shade(x, y, wd, h, r, a);
        }

        function textTop(x as Numeric, y as Numeric, font as Graphics.FontType, str as String, c as Number, justify as Number) as Void {
            var wd = width(font, str), a = ascent(font), xf = x.toFloat(), yf = y.toFloat();
            var x0 = justify == Graphics.TEXT_JUSTIFY_LEFT ? xf : (justify == Graphics.TEXT_JUSTIFY_RIGHT ? xf - wd : xf - wd / 2);
            texts.add([x0, yf + a * (1 - CAP), x0 + wd, yf + a] as Array<Float>);
            strs.add(str);
            justs.add(justify);
            cols.add(c);
            Draw.textTop(x, y, font, str, c, justify);
        }

        function poly(pts as Array<Array<Float>>, c as Number) as Void {
            var b = [pts[0][0], pts[0][1], pts[0][0], pts[0][1]] as Array<Float>;
            for (var i = 1; i < pts.size(); i++) { b = NextTest.union(b, [pts[i][0], pts[i][1], pts[i][0], pts[i][1]] as Array<Float>); }
            shapes.add(b);
            shapeCols.add(c);
            Draw.poly(pts, c);
        }

        function dot(x as Numeric, y as Numeric, r as Numeric, c as Number) as Void {
            if (c == Widgets.CLIMBER) { climber++; }
            shapes.add([(x - r).toFloat(), (y - r).toFloat(), (x + r).toFloat(), (y + r).toFloat()] as Array<Float>);
            shapeCols.add(c);
            Draw.dot(x, y, r, c);
        }

        function ring(x as Numeric, y as Numeric, r as Numeric, c as Number, pen as Numeric) as Void {
            var o = (r + pen / 2).toFloat(), xf = x.toFloat(), yf = y.toFloat();
            shapes.add([xf - o, yf - o, xf + o, yf + o] as Array<Float>);
            shapeCols.add(c);
            Draw.ring(x, y, r, c, pen);
        }

        function rect(x as Numeric, y as Numeric, wd as Numeric, h as Numeric, c as Number) as Void {
            shapes.add([x.toFloat(), y.toFloat(), (x + wd).toFloat(), (y + h).toFloat()] as Array<Float>);
            shapeCols.add(c);
            Draw.rect(x, y, wd, h, c);
        }

        // The outlines drawn (Draw.frame), [x0, y0, x1, y1] of the path, their pens and colours.
        var frames as Array<Array<Float> > = [] as Array<Array<Float> >;
        var framePens as Array<Float> = [] as Array<Float>;
        var frameCols as Array<Number> = [] as Array<Number>;

        function frame(x as Numeric, y as Numeric, wd as Numeric, h as Numeric, r as Numeric, c as Number, pen as Numeric) as Void {
            frames.add([x.toFloat(), y.toFloat(), (x + wd).toFloat(), (y + h).toFloat()] as Array<Float>);
            framePens.add(pen.toFloat());
            frameCols.add(c);
            Draw.frame(x, y, wd, h, r, c, pen);
        }

        function roundRect(x as Numeric, y as Numeric, wd as Numeric, h as Numeric, r as Numeric, c as Number) as Void {
            var b = [x.toFloat(), y.toFloat(), (x + wd).toFloat(), (y + h).toFloat()] as Array<Float>;
            if ((h - Numbers.BOX_H).abs() < 0.0001) { boxes.add(b); } else { shapes.add(b); shapeCols.add(c); }
            Draw.roundRect(x, y, wd, h, r, c);
        }
    }
}
