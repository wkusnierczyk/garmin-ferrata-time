using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// Ferrata Demo's Premium mark (#297; the owner's picks 297.1 A and 297.2 A on the mock-up, the
// workspace's mocks/demo-premium): PREMIUM in rust at the bottom edge on every page only Ferrata
// Premium has (PageSet.PREMIUM), clear of each of them as the demo plays it, and on no other page;
// none in Ferrata. Here at the screen the tests run on (416 in CI); the mark's box at every screen
// size, from each one's bitmap fonts, is tools/tests/test_premium_mark.py's.
module MarkTest {

    // The mock-up's check: a page is clear of the mark when nothing of it comes within GAP of the
    // word's box (5 px at 416).
    const GAP = 0.012;
    const RUST = 0xc24e22;
    // The step along lines, brushes, arcs' radii and polygons' sides, about a pixel at 416.
    const STEP = 0.002;

    // A Draw that sorts what it draws: the mark's letters, the text in its rust, each [x0, the
    // capitals' top, x1, the baseline] with its string; and, once given the box the page must keep
    // clear of (near), everything else drawn that comes into it, named, as hits. Shapes in black are
    // left out, as the mock-up's check left the black ground out: they only cut into what is drawn.
    // A text's box is its capitals' and, where one of its letters goes below the baseline, its
    // font's descent; a centred one's (text, textRight) its font's whole height. The ascent gauge's
    // arc (page 13), drawn on the Dc itself, is checked apart (theMarkSitsAtTheBottomEdge).
    class MarkDraw extends Draw {
        var mark as Array<Array<Float> > = [] as Array<Array<Float> >;
        var letters as Array<String> = [] as Array<String>;
        var near as Array<Float>? = null;
        var hits as Array<String> = [] as Array<String>;
        // How many things were drawn but the mark's letters, near or not.
        var drawn as Number = 0;

        function initialize(target as Graphics.Dc) { Draw.initialize(target); }

        function reset() as Void {
            mark = [] as Array<Array<Float> >;
            letters = [] as Array<String>;
            hits = [] as Array<String>;
            drawn = 0;
        }

        // Whether [x0, y0, x1, y1] grown by r comes into near.
        function into(x0 as Float, y0 as Float, x1 as Float, y1 as Float, r as Float) as Boolean {
            var n = near;
            return n != null && x1 + r > n[0] && x0 - r < n[2] && y1 + r > n[1] && y0 - r < n[3];
        }

        // A box drawn in c, a hit named what if it comes into near.
        function box(x0 as Float, y0 as Float, x1 as Float, y1 as Float, r as Float, c as Number, what as String) as Void {
            drawn++;
            if (c != Graphics.COLOR_BLACK && into(x0, y0, x1, y1, r)) {
                hits.add(what + " at [" + x0.format("%.3f") + ", " + y0.format("%.3f") + ", " + x1.format("%.3f") + ", " + y1.format("%.3f") + "]");
            }
        }

        // A stroke r wide either side from (x1, y1) to (x2, y2), point by point where it could be near.
        function along(x1 as Float, y1 as Float, x2 as Float, y2 as Float, r as Float, c as Number, what as String) as Void {
            drawn++;
            if (c == Graphics.COLOR_BLACK || !into(x1 < x2 ? x1 : x2, y1 < y2 ? y1 : y2, x1 > x2 ? x1 : x2, y1 > y2 ? y1 : y2, r)) { return; }
            var dx = x2 - x1, dy = y2 - y1, n = (Math.sqrt(dx * dx + dy * dy) / STEP).toNumber() + 1;
            for (var i = 0; i <= n; i++) {
                var f = i.toFloat() / n, x = x1 + dx * f, y = y1 + dy * f;
                box(x, y, x, y, r, c, what);
            }
        }

        // An arc of radius r around (x, y), from degree a0 down to a1, pen wide.
        function around(x as Float, y as Float, r as Float, a0 as Float, a1 as Float, pen as Float, c as Number, what as String) as Void {
            drawn++;
            if (c == Graphics.COLOR_BLACK || !into(x - r, y - r, x + r, y + r, pen / 2)) { return; }
            for (var a = a0; a >= a1; a -= 0.5) {
                var t = Math.toRadians(a), px = (x + r * Math.cos(t)).toFloat(), py = (y - r * Math.sin(t)).toFloat();
                box(px, py, px, py, pen / 2, c, what);
            }
        }

        // A filled polygon, grown by r: its sides as strokes, and near's middle inside it (even-odd).
        function polygon(pts as Array<Array<Float>>, r as Float, c as Number, what as String) as Void {
            drawn++;
            if (c == Graphics.COLOR_BLACK) { return; }
            var x0 = pts[0][0], y0 = pts[0][1], x1 = x0, y1 = y0;
            for (var i = 1; i < pts.size(); i++) {
                if (pts[i][0] < x0) { x0 = pts[i][0]; }
                if (pts[i][0] > x1) { x1 = pts[i][0]; }
                if (pts[i][1] < y0) { y0 = pts[i][1]; }
                if (pts[i][1] > y1) { y1 = pts[i][1]; }
            }
            if (!into(x0, y0, x1, y1, r)) { return; }
            var n = near as Array<Float>, mx = (n[0] + n[2]) / 2, my = (n[1] + n[3]) / 2, inside = false;
            for (var i = 0; i < pts.size(); i++) {
                var p = pts[i], q = pts[(i + 1) % pts.size()];
                along(p[0], p[1], q[0], q[1], r, c, what);
                if ((p[1] > my) != (q[1] > my) && mx < p[0] + (my - p[1]) * (q[0] - p[0]) / (q[1] - p[1])) { inside = !inside; }
            }
            if (inside) { hits.add(what + " around the mark"); }
        }

        // Letters that reach below the baseline.
        function descends(str as String) as Boolean {
            var a = str.toCharArray();
            for (var i = 0; i < a.size(); i++) {
                if ("gjpqy,;()".find(a[i].toString()) != null) { return true; }
            }
            return false;
        }

        function line(x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric, c as Number, pen as Numeric) as Void {
            var r = (pen / 2).toFloat();
            along(x1.toFloat(), y1.toFloat(), x2.toFloat(), y2.toFloat(), r < 0.5 / w ? 0.5 / w : r, c, "line");
            Draw.line(x1, y1, x2, y2, c, pen);
        }

        function brush(x1 as Numeric, y1 as Numeric, x2 as Numeric, y2 as Numeric, r as Numeric, c as Number) as Void {
            along(x1.toFloat(), y1.toFloat(), x2.toFloat(), y2.toFloat(), r.toFloat(), c, "brush");
            Draw.brush(x1, y1, x2, y2, r, c);
        }

        function poly(pts as Array<Array<Float>>, c as Number) as Void {
            polygon(pts, 0.0, c, "polygon");
            Draw.poly(pts, c);
        }

        function roundPoly(pts as Array<Array<Float>>, r as Numeric, c as Number) as Void {
            polygon(pts, r.toFloat(), c, "rounded polygon");
            Draw.roundPoly(pts, r, c);
        }

        function rect(x as Numeric, y as Numeric, wd as Numeric, h as Numeric, c as Number) as Void {
            box(x.toFloat(), y.toFloat(), (x + wd).toFloat(), (y + h).toFloat(), 0.0, c, "rectangle");
            Draw.rect(x, y, wd, h, c);
        }

        function roundRect(x as Numeric, y as Numeric, wd as Numeric, h as Numeric, r as Numeric, c as Number) as Void {
            box(x.toFloat(), y.toFloat(), (x + wd).toFloat(), (y + h).toFloat(), 0.0, c, "rounded rectangle");
            Draw.roundRect(x, y, wd, h, r, c);
        }

        function dot(x as Numeric, y as Numeric, r as Numeric, c as Number) as Void {
            box(x.toFloat(), y.toFloat(), x.toFloat(), y.toFloat(), r.toFloat(), c, "dot");
            Draw.dot(x, y, r, c);
        }

        function ring(x as Numeric, y as Numeric, r as Numeric, c as Number, pen as Numeric) as Void {
            around(x.toFloat(), y.toFloat(), r.toFloat(), 360.0, 0.0, pen.toFloat(), c, "ring");
            Draw.ring(x, y, r, c, pen);
        }

        // As Draw.arc rounds its ends to whole degrees and leaves out one under a degree.
        function arc(r as Numeric, a0 as Numeric, a1 as Numeric, c as Number, pen as Numeric) as Void {
            var i0 = Math.round(a0).toNumber(), i1 = Math.round(a1).toNumber();
            if (i0 - i1 >= 1) { around(0.5, 0.5, r.toFloat(), i0.toFloat(), i1.toFloat(), pen.toFloat(), c, "arc"); }
            Draw.arc(r, a0, a1, c, pen);
        }

        function text(x as Numeric, y as Numeric, font as Graphics.FontType, str as String, c as Number) as Void {
            var wd = width(font, str), h = Graphics.getFontHeight(font) / w, xf = x.toFloat(), yf = y.toFloat();
            box(xf - wd / 2, yf - h / 2, xf + wd / 2, yf + h / 2, 0.0, c, str);
            Draw.text(x, y, font, str, c);
        }

        function textRight(x as Numeric, y as Numeric, font as Graphics.FontType, str as String, c as Number) as Void {
            var wd = width(font, str), h = Graphics.getFontHeight(font) / w, xf = x.toFloat(), yf = y.toFloat();
            box(xf - wd, yf - h / 2, xf, yf + h / 2, 0.0, c, str);
            Draw.textRight(x, y, font, str, c);
        }

        function textTop(x as Numeric, y as Numeric, font as Graphics.FontType, str as String, c as Number, justify as Number) as Void {
            var wd = width(font, str), a = ascent(font), xf = x.toFloat(), yf = y.toFloat();
            var x0 = justify == Graphics.TEXT_JUSTIFY_LEFT ? xf : (justify == Graphics.TEXT_JUSTIFY_RIGHT ? xf - wd : xf - wd / 2);
            if (c == RUST) {
                mark.add([x0, yf + a * (1 - CAP), x0 + wd, yf + a] as Array<Float>);
                letters.add(str);
            } else {
                var foot = yf + a + (descends(str) ? Graphics.getFontDescent(font) / w : 0.0);
                box(x0, yf + a * (1 - CAP), x0 + wd, foot, 0.0, c, str);
            }
            Draw.textTop(x, y, font, str, c, justify);
        }
    }

    function recorder() as MarkDraw {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new MarkDraw(bitmap.getDc());
    }

    // The letters drawn, as one word.
    function word(d as MarkDraw) as String {
        var s = "";
        for (var i = 0; i < d.letters.size(); i++) { s += d.letters[i]; }
        return s;
    }

    // The letters' extent, [x0, the capitals' top, x1, the baseline].
    function extent(d as MarkDraw) as Array<Float> {
        var b = d.mark[0], e = [b[0], b[1], b[2], b[3]] as Array<Float>;
        for (var i = 1; i < d.mark.size(); i++) {
            b = d.mark[i];
            if (b[0] < e[0]) { e[0] = b[0]; }
            if (b[1] < e[1]) { e[1] = b[1]; }
            if (b[2] > e[2]) { e[2] = b[2]; }
            if (b[3] > e[3]) { e[3] = b[3]; }
        }
        return e;
    }

    // The mark alone, as a Premium page has it: the box a page keeps clear of, the mark's grown by GAP.
    function nearMark(d as MarkDraw) as Array<Float> {
        d.reset();
        Pages.premiumMark(d, PageSet.placeOf("20"));
        var e = extent(d);
        return [e[0] - GAP, e[1] - GAP, e[2] + GAP, e[3] + GAP] as Array<Float>;
    }

    // The word, PREMIUM, letter by letter in rust and nothing else; on MIP the palette's AA5500.
    (:test, :demo)
    function theMarkIsPremiumInRust(logger as Logger) as Boolean {
        var d = recorder();
        Pages.premiumMark(d, PageSet.placeOf("20"));
        Test.assertEqualMessage(word(d), "PREMIUM", "the word, every letter in rust");
        Test.assertEqualMessage(d.drawn, 0, "nothing else drawn");
        Test.assertEqualMessage(Pages.MARK_COLOUR, RUST, "rust, #C24E22");
        Palette.use(PaletteTest.mip());
        var mip = Palette.mapped(Pages.MARK_COLOUR);
        PaletteTest.restore();
        Test.assertEqualMessage(mip, 0xaa5500, "on MIP, AA5500");
        return true;
    }

    // Its box at this screen's size, to a pixel: the capitals from 0.910 down to the baseline at
    // 0.944, the letters MARK_TRACK apart and centred; within the round screen by GAP, and in the gap
    // at the bottom of the ascent gauge's arc (page 13; Widgets.ascentGauge), with GAP all round.
    (:test, :demo)
    function theMarkSitsAtTheBottomEdge(logger as Logger) as Boolean {
        var d = recorder(), px = 1.0 / d.w;
        Pages.premiumMark(d, PageSet.placeOf("20"));
        var e = extent(d);
        logger.debug("the mark at " + e + ", " + (e[2] - e[0]) * d.w + " px wide");
        Test.assertMessage((e[1] - 0.910).abs() <= px, "the capitals' top at " + e[1] + ", not 0.910");
        Test.assertMessage((e[3] - Pages.MARK_BASE).abs() <= px, "the baseline at " + e[3] + ", not 0.944");
        Test.assertMessage(((e[0] + e[2]) / 2 - 0.5).abs() <= px, "centred: " + e);
        for (var i = 1; i < d.mark.size(); i++) {
            var gap = d.mark[i][0] - d.mark[i - 1][2];
            Test.assertMessage((gap - Pages.MARK_TRACK).abs() <= px, "letter " + i + " " + gap + " after the one before");
        }
        var n = nearMark(d), xs = [n[0], n[2]] as Array<Float>, ys = [n[1], n[3]] as Array<Float>;
        var from = Widgets.AG_FROM.toFloat(), to = (Widgets.AG_FROM - Widgets.AG_SPAN + 360).toFloat();
        for (var i = 0; i < 2; i++) {
            for (var j = 0; j < 2; j++) {
                var dx = xs[i] - 0.5, dy = 0.5 - ys[j], r = Math.sqrt(dx * dx + dy * dy);
                Test.assertMessage(r <= 0.5, "the mark's margin within the screen: " + r);
                var a = Math.toDegrees(Math.atan2(dy, dx));
                if (a < 0) { a += 360; }
                Test.assertMessage(a > from && a < to, "in the gauge's gap: corner at " + a + " degrees");
            }
        }
        return true;
    }

    // The mock-up's check in the app: every Premium page as the demo plays it, at the start of the
    // part, midway and near its end, drawn through the view with its mark; nothing of the page within
    // GAP of the mark. On the ferrata in metres with A to F, on the approach (the ferrata's pages not
    // started yet), and on the ferrata in feet with the K scale, whose figures and names are others
    // (review of #316); page 15 near the end with the first and the last section picked too.
    (:test, :demo)
    function theMarkClearsEveryPremiumPage(logger as Logger) as Boolean {
        clears(:head, "on the ferrata");
        clears(:approachPoint, "on the approach");
        try {
            Widgets.feetSet = true;
            Widgets.kScale = true;
            clears(:head, "in feet, on K");
        } catch (e) {
            Widgets.feetSet = null;
            Widgets.kScale = false;
            throw e;
        }
        Widgets.feetSet = null;
        Widgets.kScale = false;
        return true;
    }

    // The check, the demo started where given (:head or :approachPoint).
    // Ferrata Demo's, as the test that calls it: page 15 is Premium's, not in Lite (#295).
    (:premium)
    function clears(where as Symbol, part as String) as Void {
        var v = PageSetTest.view(), f = v.feed as Feed, fl = v.flow as FlowMenus, d = recorder();
        var near = nearMark(d);
        var frames = DemoInput.LOOP_MS / Feed.DEMO_TICK_MS, frame = 0;
        var at = [0, frames / 2, frames - frames / 20] as Array<Number>, names = ["at its start", "midway", "near its end"] as Array<String>;
        f.start(where);
        // The pages, not the approach's own screen (F4) over them.
        fl.approachShown = false;
        for (var s = 0; s < at.size(); s++) {
            for (; frame < at[s]; frame++) { f.tick(); }
            for (var k = 0; k < PageSet.PREMIUM.size(); k++) {
                checkPage(v, d, near, PageSet.PREMIUM[k], -1, part + ", " + names[s]);
            }
        }
        var last = Pages.sectionCount() - 1;
        checkPage(v, d, near, "15", 0, part + ", the first section picked");
        checkPage(v, d, near, "15", last, part + ", the last section picked");
        // The check sees a page: the same box over page 20's rows comes into them.
        v.page = PageSet.placeOf("20");
        d.reset();
        d.near = [0.3, 0.4, 0.7, 0.6] as Array<Float>;
        v.draw(d, f, fl);
        d.near = null;
        Test.assertMessage(d.hits.size() > 0, part + ": page 20's rows seen through a box over them");
    }

    // Page id drawn through the view, section sel picked on page 15 (-1: the climber's), marked and clear
    // of the mark.
    function checkPage(v as View, d as MarkDraw, near as Array<Float>, id as String, sel as Number, where as String) as Void {
        v.page = PageSet.placeOf(id);
        v.dotsMs = 0;
        v.sel = sel;
        d.reset();
        d.near = near;
        v.draw(d, v.feed as Feed, v.flow as FlowMenus);
        Test.assertMessage(d.drawn > 0, "page " + id + " drawn, " + where);
        Test.assertEqualMessage(word(d), "PREMIUM", "page " + id + " marked, " + where);
        if (sel >= 0) { Test.assertEqualMessage(Pages.selected, sel, "page 15's section picked, " + where); }
        if (d.hits.size() > 0) { Test.assertMessage(false, "page " + id + ", " + where + ", within the mark's margin: " + d.hits); }
    }

    // The pages in both editions carry no mark, nor does a place off the cycle.
    (:test, :demo)
    function noMarkOnTheOtherPages(logger as Logger) as Boolean {
        var d = recorder(), n = 0;
        for (var p = -1; p <= PageSet.IDS.size(); p++) {
            if (PageSet.premium(p)) { continue; }
            n++;
            d.reset();
            Pages.premiumMark(d, p);
            Test.assertMessage(d.letters.size() == 0 && d.drawn == 0, "no mark at place " + p);
        }
        Test.assertEqualMessage(n, PageSet.IDS.size() - PageSet.PREMIUM.size() + 2, "the sixteen pages in both editions, and two places off the cycle");
        return true;
    }

    // Ferrata, in either edition, marks nothing.
    (:test, :nodemo)
    function ferrataShowsNoMark(logger as Logger) as Boolean {
        var d = recorder();
        for (var p = 0; p < PageSet.IDS.size(); p++) {
            d.reset();
            Pages.premiumMark(d, p);
            Test.assertMessage(d.letters.size() == 0 && d.drawn == 0, "no mark on page " + PageSet.IDS[p]);
        }
        return true;
    }
}
