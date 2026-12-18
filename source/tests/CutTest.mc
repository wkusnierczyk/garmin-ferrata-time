using Toybox.Graphics;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// A name cut to its room with an ellipsis (FlowDraw.cut, #98): the cut found by halving gives the text
// cut letter by letter gave, to the letter, for every name in the bundled routes, in every font the
// flow screens draw names in and at every room where the cut changes; and it measures the text fewer
// times on a long name.
module CutTest {

    // A drawing that counts the texts measured.
    class CutCount extends Draw {
        var widths as Number = 0;

        function initialize(target as Graphics.Dc) { Draw.initialize(target); }

        function width(font as Graphics.FontType, str as String) as Float {
            widths++;
            return Draw.width(font, str);
        }
    }

    function draw() as CutCount {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new CutCount(bitmap.getDc());
    }

    // FlowDraw.cut as it was before #98: shortened a letter at a time, past any spaces, measured each
    // time, down to the first letter.
    function cutBefore98(d as Draw, f as Graphics.FontType, t as String, max as Float) as String {
        if (d.width(f, t) <= max) { return t; }
        var n = t.length();
        while (n > 1) {
            n--;
            while (n > 1 && " ".equals(t.substring(n - 1, n))) { n--; }
            var u = (t.substring(0, n) as String) + "…";
            if (d.width(f, u) <= max) { return u; }
        }
        return (t.substring(0, 1) as String) + "…";
    }

    // Every name in the routes Ferrata bundles and the demo's, in capitals as the flow draws them, once
    // each: the routes' and the points'.
    function names() as Array<String> {
        var routes = RoutesTest.real();
        routes.add(RouteTest.demo());
        var out = [] as Array<String>;
        for (var r = 0; r < routes.size(); r++) {
            var list = [routes[r].name] as Array<String>;
            for (var p = 0; p < routes[r].points.size(); p++) { list.add(routes[r].points[p]["name"] as String); }
            for (var i = 0; i < list.size(); i++) {
                var s = list[i].toUpper();
                if (out.indexOf(s) < 0) { out.add(s); }
            }
        }
        return out;
    }

    // Names the routes do not have: a letter, spaces inside, before and at the end, and long ones.
    const MADE = ["A", "A B", "AB  CD", " LEADING", "TRAILING  ", "VIA FERRATA DEL LAGO DI GARDA, ALTA VARIANTE",
        "XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX"] as Array<String>;

    // The Bold sizes the flow draws names at (FlowDraw.label, detail, calibrated): from 0.085 down to
    // 0.8 of 0.044.
    const FONTS = 8;

    // The same text as before #98 for every name and font, at every room where the cut lands on another
    // letter (each shortened text's own width) and a pixel short of it, and at none and the whole name.
    (:test, :nodemo)
    function cutAsBefore(logger as Logger) as Boolean {
        var d = draw(), list = names();
        list.addAll(MADE);
        var px = 1.0 / d.w;
        for (var k = 0; k < FONTS; k++) {
            var f = FlowDraw.font(d, true, k);
            for (var i = 0; i < list.size(); i++) {
                var t = list[i], rooms = [0.0, d.width(f, t), d.width(f, t) - px] as Array<Float>;
                for (var n = 1; n < t.length(); n++) {
                    var w = d.width(f, (t.substring(0, n) as String) + "…");
                    rooms.add(w);
                    rooms.add(w - px);
                }
                for (var r = 0; r < rooms.size(); r++) {
                    var now = FlowDraw.cut(d, f, t, rooms[r]), before = cutBefore98(d, f, t, rooms[r]);
                    Test.assertMessage(now.equals(before), "font " + k + ", " + t + " in " + rooms[r] * d.w + " px: " + now + ", before " + before);
                }
            }
        }
        return true;
    }

    // The rooms the flow screens give a name: F18's detail at 0.055, F11's calibrated at 0.06 (smaller
    // down to 0.8 of it first), and a menu's rows at 0.53, the selected one at 0.085 in 0.72 of the
    // width, the ones above and below at 0.055 and the one two below at 0.044, each in 0.8 of the
    // chord at its line; [share, room, whether it is drawn smaller before it is cut].
    function screens() as Array<Array> {
        return [[0.055, FlowDraw.chord(0.28) * 0.8, false], [0.06, FlowDraw.chord(0.66) * 0.8, true],
            [0.085, 0.72, true], [0.055, FlowDraw.chord(0.33) * 0.8, true], [0.055, FlowDraw.chord(0.73) * 0.8, true],
            [0.044, FlowDraw.chord(0.91) * 0.8, true]] as Array<Array>;
    }

    // The texts measured to fit t in a screen's room, cut by halving (now) or letter by letter.
    function measured(d as CutCount, sc as Array, t as String, now as Boolean) as Number {
        d.widths = 0;
        var share = sc[0] as Float, max = sc[1] as Float;
        if (sc[2] as Boolean) {
            if (now) {
                FlowDraw.shrink(d, share, t, max);
            } else {
                var k = FlowDraw.size(true, share), floor = FlowDraw.size(true, share * 0.8);
                while (k > floor && FlowDraw.width(d, true, k, t) > max) { k--; }
                cutBefore98(d, FlowDraw.font(d, true, k), t, max);
            }
        } else if (now) {
            FlowDraw.cut(d, FlowDraw.font(d, true, FlowDraw.size(true, share)), t, max);
        } else {
            cutBefore98(d, FlowDraw.font(d, true, FlowDraw.size(true, share)), t, max);
        }
        return d.widths;
    }

    // Halving measures a name of n letters at most 1 + log2(n) times (rounded up) to cut it, after the
    // sizes it was tried at: on every screen, for every name the routes have and the long ones made
    // up, which measured up to one text a letter before. The counts before and after, summed over the
    // screens, are logged.
    (:test, :nodemo)
    function cutMeasuresLess(logger as Logger) as Boolean {
        var d = draw(), list = names(), sc = screens(), most = [0, 0] as Array<Number>, total = [0, 0] as Array<Number>;
        list.addAll(MADE);
        for (var i = 0; i < list.size(); i++) {
            var t = list[i], steps = 0;
            while ((1 << steps) < t.length()) { steps++; }
            for (var s = 0; s < sc.size(); s++) {
                var now = measured(d, sc[s], t, true), before = measured(d, sc[s], t, false);
                // The sizes tried before the cut, as many as before #98.
                var bound = ((sc[s][2] as Boolean) ? sizesTried(d, sc[s], t) : 0) + 1 + steps;
                Test.assertMessage(now <= bound, t + " on screen " + s + ": " + now + " texts measured, at most " + bound + " (" + before + " before #98)");
                total[0] += before;
                total[1] += now;
                if (before > most[0]) { most[0] = before; }
                if (now > most[1]) { most[1] = now; }
            }
        }
        logger.debug(list.size() + " names on " + sc.size() + " screens: " + total[0] + " texts measured before #98, "
            + total[1] + " now; at most " + most[0] + " for one name before, " + most[1] + " now");
        return true;
    }

    // The sizes FlowDraw.shrink measures t at before it cuts it.
    function sizesTried(d as CutCount, sc as Array, t as String) as Number {
        var share = sc[0] as Float, max = sc[1] as Float, n = 0;
        var k = FlowDraw.size(true, share), floor = FlowDraw.size(true, share * 0.8);
        while (k > floor) {
            n++;
            if (FlowDraw.width(d, true, k, t) <= max) { break; }
            k--;
        }
        return n;
    }
}
