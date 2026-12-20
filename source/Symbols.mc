using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;

// The climb flow's symbols as the flow mock draws them (#121), with Dc primitives in proportion: the
// rows' symbols (page 16's path, ascent and stopwatch, the peak and the drift's arrow), the pause
// symbol, pages 22 to 27's signs (sign, the daylight's too; device, the battery's), and the marks beside the buttons on the right (play, check,
// cross) on their half-transparent squares. A row symbol is drawn in a unit box of size k centred on
// (cx, cy), its strokes 0.1 of k wide with round ends and joints. The curves' points are worked out
// once.
module Symbols {

    const PATH = 0x3a86ff;
    const PAUSE = 0x3a86ff;
    const STROKE = 0.1;

    // A unit-box coordinate (0 to 1 across a symbol of size k centred on c).
    function u(c as Float, k as Float, v as Float) as Float { return c + (v - 0.5) * k; }

    // A round-ended stroke through unit-box points [x0, y0, x1, y1 ...], pen a share of k.
    function stroke(d as Draw, cx as Float, cy as Float, k as Float, pts as Array<Float>, pen as Float, c as Number) as Void {
        for (var i = 2; i + 1 < pts.size(); i += 2) {
            d.seg(u(cx, k, pts[i - 2]), u(cy, k, pts[i - 1]), u(cx, k, pts[i]), u(cy, k, pts[i + 1]), pen * k, c, false);
        }
        for (var i = 0; i + 1 < pts.size(); i += 2) { d.dot(u(cx, k, pts[i]), u(cy, k, pts[i + 1]), pen * k / 2, c); }
    }

    // A filled polygon through unit-box points.
    function fill(d as Draw, cx as Float, cy as Float, k as Float, pts as Array<Float>, c as Number) as Void {
        var a = new Array<Array<Float>>[pts.size() / 2];
        for (var i = 0; i < a.size(); i++) { a[i] = [u(cx, k, pts[2 * i]), u(cy, k, pts[2 * i + 1])] as Array<Float>; }
        d.poly(a, c);
    }

    // Points on a circle around (x, y), radius r, from screen degree a0 to a1 (y down), added to out.
    function arcPts(out as Array<Float>, x as Float, y as Float, r as Float, a0 as Float, a1 as Float, n as Number) as Void {
        for (var i = 0; i <= n; i++) {
            var a = Math.toRadians(a0 + (a1 - a0) * i / n.toFloat());
            out.add((x + r * Math.cos(a)).toFloat());
            out.add((y + r * Math.sin(a)).toFloat());
        }
    }

    // A cubic Bezier from p0 through controls p1, p2 to p3 (unit box), its points after p0 added to out.
    function cubic(out as Array<Float>, p as Array<Float>, n as Number) as Void {
        for (var i = 1; i <= n; i++) {
            var t = i / n.toFloat(), s = 1 - t;
            var a = s * s * s, b = 3 * s * s * t, c = 3 * s * t * t, e = t * t * t;
            out.add(a * p[0] + b * p[2] + c * p[4] + e * p[6]);
            out.add(a * p[1] + b * p[3] + c * p[5] + e * p[7]);
        }
    }

    // The path's winding line and the stopwatch's filled part, worked out once.
    var pathLine as Array<Float>? = null;
    var watchPie as Array<Float>? = null;

    function shapes() as Void {
        if (pathLine != null) { return; }
        var p = [0.3, 0.18, 0.6, 0.18] as Array<Float>;
        cubic(p, [0.6, 0.18, 0.86, 0.18, 0.86, 0.5, 0.6, 0.5] as Array<Float>, 6);
        p.addAll([0.4, 0.5] as Array<Float>);
        cubic(p, [0.4, 0.5, 0.14, 0.5, 0.14, 0.82, 0.4, 0.82] as Array<Float>, 6);
        p.addAll([0.72, 0.82] as Array<Float>);
        pathLine = p;
        // From twelve o'clock clockwise to (0.33, 0.68), radius 0.2 round (0.5, 0.58).
        var w = [0.5, 0.58] as Array<Float>;
        arcPts(w, 0.5, 0.58, 0.2, -90.0, 149.53, 12);
        watchPie = w;
    }

    // A row's symbol: :path (blue: an open start, a winding line, a filled end), :ascent (orange: stairs
    // and an arrow up to the right), :watch (a green stopwatch), :peak (white: a mountain's outline over
    // its base) or :drift (calibration's light blue: a vertical double-headed arrow).
    function row(d as Draw, kind as Symbol, cx as Float, cy as Float, k as Float) as Void {
        shapes();
        if (kind == :path) {
            stroke(d, cx, cy, k, pathLine as Array<Float>, STROKE, PATH);
            d.dot(u(cx, k, 0.18), u(cy, k, 0.18), 0.15 * k, PATH);
            d.dot(u(cx, k, 0.18), u(cy, k, 0.18), 0.05 * k, Graphics.COLOR_BLACK);
            d.dot(u(cx, k, 0.82), u(cy, k, 0.82), 0.14 * k, PATH);
        } else if (kind == :ascent) {
            stroke(d, cx, cy, k, [0.08, 0.9, 0.36, 0.9, 0.36, 0.7, 0.58, 0.7, 0.58, 0.5, 0.86, 0.5] as Array<Float>, STROKE, Widgets.CLIMBER);
            stroke(d, cx, cy, k, [0.22, 0.52, 0.84, 0.1] as Array<Float>, STROKE, Widgets.CLIMBER);
            stroke(d, cx, cy, k, [0.56, 0.1, 0.84, 0.1, 0.84, 0.36] as Array<Float>, STROKE, Widgets.CLIMBER);
        } else if (kind == :peak) {
            stroke(d, cx, cy, k, [0.06, 0.86, 0.38, 0.26, 0.56, 0.56, 0.7, 0.4, 0.94, 0.86, 0.06, 0.86] as Array<Float>,
                STROKE, Flow.WHITE);
        } else if (kind == :drift) {
            stroke(d, cx, cy, k, [0.5, 0.12, 0.5, 0.88] as Array<Float>, STROKE, Flow.SYNC);
            stroke(d, cx, cy, k, [0.28, 0.32, 0.5, 0.1, 0.72, 0.32] as Array<Float>, STROKE, Flow.SYNC);
            stroke(d, cx, cy, k, [0.28, 0.68, 0.5, 0.9, 0.72, 0.68] as Array<Float>, STROKE, Flow.SYNC);
        } else {
            var c = Widgets.GREEN;
            d.ring(u(cx, k, 0.5), u(cy, k, 0.58), 0.32 * k, c, STROKE * k);
            // The crown's corners rounded only where their radius makes a pixel (the 280 px screens'
            // smaller sizes do not), as the demo drew it (#67).
            if (0.03 * k * d.w >= 1) {
                d.roundRect(u(cx, k, 0.4), u(cy, k, 0.04), 0.2 * k, 0.1 * k, 0.03 * k, c);
            } else {
                d.rect(u(cx, k, 0.4), u(cy, k, 0.04), 0.2 * k, 0.1 * k, c);
            }
            stroke(d, cx, cy, k, [0.5, 0.14, 0.5, 0.24] as Array<Float>, STROKE, c);
            stroke(d, cx, cy, k, [0.79, 0.27, 0.86, 0.2] as Array<Float>, STROKE, c);
            fill(d, cx, cy, k, watchPie as Array<Float>, c);
        }
    }

    // ---------------------------------------------------------------- the times' signs

    // Pages 22 to 27's signs (the pages mock's symbol22, as the demo port drew them on the watch), in a
    // unit box of size k centred on (cx, cy), in the colour c: :clock (a clock face, its hands at three
    // o'clock: a point in time; the stopwatch, row's :watch, is a duration), :summit (a peak with a
    // flag), :cable (a cable car on its cable), :bus (a bus from the front), :car (the climber's own car,
    // from the front as the bus: a low body under a narrower cabin, #83), :phone (a handset in a filled
    // disc), :walker and :runner (after Garmin's activity figures, filled, the limbs tapering). The
    // figures are drawn PACE_K times the box, as a thin figure reads smaller than the clock or the cable
    // car beside it, and centred on their own extent, not their box: the runner leans (owner,
    // 2026-11-23). Pages 24 and 25's daylight signs (the mock's daylightSign, owner, 2026-11-21): :sun a
    // filled sun, :dusk an outlined one, eight rays round each, :moon an outlined crescent, their
    // strokes 0.09 of the box.
    (:premium)
    const PACE_K = 1.4;
    (:premium)
    const DAY_PEN = 0.09;
    // The walker and the runner in a 100-unit box: the head [x, y, r], then the limbs, each circles
    // [x, y, r ...] joined by their outer tangents.
    (:premium)
    const WALKER = [[55, 11, 9.5], [53, 26, 9, 49, 51, 8], [54, 29, 5, 59, 43, 3.6, 61, 56, 2.6],
        [49, 29, 5, 43, 42, 3.6, 38, 53, 2.6], [51, 54, 6.6, 57, 72, 4.6, 61, 91, 2.8],
        [47, 54, 6.6, 41, 71, 4.6, 30, 88, 2.8]] as Array<Array<Numeric> >;
    (:premium)
    const RUNNER = [[65, 11, 9.5], [59, 26, 9, 49, 49, 8], [60, 29, 5, 72, 37, 3.6, 80, 27, 2.6],
        [55, 29, 5, 42, 33, 3.6, 33, 43, 2.6], [52, 53, 6.6, 67, 60, 4.6, 62, 80, 2.8],
        [47, 53, 6.6, 34, 66, 4.6, 12, 67, 2.8]] as Array<Array<Numeric> >;

    // The cable car's cabin, the moon's outline and the two figures in the unit box, worked out once.
    (:premium)
    var cabin as Array<Float>? = null;
    (:premium)
    var moon as Array<Float>? = null;
    (:premium)
    var figures as Array<Array<Array<Float> > >? = null;

    (:premium)
    function signShapes() as Void {
        if (cabin != null) { return; }
        // A box with a half-ellipse bottom, radii 0.28 across and 0.26 down round (0.5, 0.7).
        var c = [0.22, 0.36, 0.78, 0.36] as Array<Float>;
        for (var i = 0; i <= 10; i++) {
            var a = Math.PI * i / 10;
            c.add((0.5 + 0.28 * Math.cos(a)).toFloat());
            c.add((0.7 + 0.26 * Math.sin(a)).toFloat());
        }
        cabin = c;
        // The moon, a crescent outlined (the mock's two arcs): the outer, radius 0.38 round (0.5578,
        // 0.4949), from (0.62, 0.12) the long way round to (0.9, 0.66), and the inner back, radius
        // 0.3041 round (0.76, 0.39).
        var m = [] as Array<Float>;
        arcPts(m, 0.5578, 0.4949, 0.38, -80.6, -334.2, 16);
        arcPts(m, 0.76, 0.39, 0.3041, 62.6, 242.6, 10);
        moon = m;
        figures = [figure(WALKER), figure(RUNNER)] as Array<Array<Array<Float> > >;
    }

    // A figure in the unit box, PACE_K of it, centred on its own extent: [its circles x, y, r ...], then
    // the polygon joining each pair of circles along a limb, [x0, y0 ... x3, y3].
    (:premium)
    function figure(f as Array<Array<Numeric> >) as Array<Array<Float> > {
        var lo = [999.0, 999.0] as Array<Float>, hi = [-999.0, -999.0] as Array<Float>;
        for (var i = 0; i < f.size(); i++) {
            for (var j = 0; j + 2 < f[i].size(); j += 3) {
                for (var a = 0; a < 2; a++) {
                    var v = f[i][j + a].toFloat(), r = f[i][j + 2].toFloat();
                    if (v - r < lo[a]) { lo[a] = v - r; }
                    if (v + r > hi[a]) { hi[a] = v + r; }
                }
            }
        }
        var mx = (lo[0] + hi[0]) / 2, my = (lo[1] + hi[1]) / 2, k = PACE_K / 100;
        var circles = [] as Array<Float>, out = [circles] as Array<Array<Float> >;
        for (var i = 0; i < f.size(); i++) {
            var l = f[i];
            for (var j = 0; j + 2 < l.size(); j += 3) {
                circles.addAll([0.5 + (l[j] - mx) * k, 0.5 + (l[j + 1] - my) * k, l[j + 2] * k] as Array<Float>);
                if (j == 0) { continue; }
                var x1 = 0.5 + (l[j - 3] - mx) * k, y1 = 0.5 + (l[j - 2] - my) * k, r1 = l[j - 1] * k;
                var x2 = 0.5 + (l[j] - mx) * k, y2 = 0.5 + (l[j + 1] - my) * k, r2 = l[j + 2] * k;
                var dx = x2 - x1, dy = y2 - y1, dd = Math.sqrt(dx * dx + dy * dy);
                if (dd <= (r1 - r2).abs()) { continue; }
                var t = Math.atan2(dy, dx), g = Math.acos((r1 - r2) / dd);
                out.add([(x1 + r1 * Math.cos(t + g)).toFloat(), (y1 + r1 * Math.sin(t + g)).toFloat(),
                    (x2 + r2 * Math.cos(t + g)).toFloat(), (y2 + r2 * Math.sin(t + g)).toFloat(),
                    (x2 + r2 * Math.cos(t - g)).toFloat(), (y2 + r2 * Math.sin(t - g)).toFloat(),
                    (x1 + r1 * Math.cos(t - g)).toFloat(), (y1 + r1 * Math.sin(t - g)).toFloat()] as Array<Float>);
            }
        }
        return out;
    }

    // A rectangle in the unit box, its corners rounded r (a share of k) only where that makes a pixel,
    // as the stopwatch's crown.
    (:premium)
    // The box b is [x, y, w, h]: the fēnix 6's Connect IQ 3.4 takes at most 9 arguments a method.
    function unitRect(d as Draw, cx as Float, cy as Float, k as Float, b as Array<Float>, r as Float, c as Number) as Void {
        var x = b[0], y = b[1], w = b[2], h = b[3];
        if (r * k * d.w >= 1) {
            d.roundRect(u(cx, k, x), u(cy, k, y), w * k, h * k, r * k, c);
        } else {
            d.rect(u(cx, k, x), u(cy, k, y), w * k, h * k, c);
        }
    }

    (:premium)
    function sign(d as Draw, kind as Symbol, cx as Float, cy as Float, k as Float, c as Number) as Void {
        signShapes();
        var black = Graphics.COLOR_BLACK;
        if (kind == :clock) {
            d.ring(cx, cy, 0.44 * k, c, STROKE * k);
            stroke(d, cx, cy, k, [0.5, 0.22, 0.5, 0.52, 0.74, 0.52] as Array<Float>, STROKE, c);
        } else if (kind == :walker || kind == :runner) {
            var f = (figures as Array<Array<Array<Float> > >)[kind == :walker ? 0 : 1], circles = f[0];
            for (var i = 0; i + 2 < circles.size(); i += 3) { d.dot(u(cx, k, circles[i]), u(cy, k, circles[i + 1]), circles[i + 2] * k, c); }
            for (var i = 1; i < f.size(); i++) { fill(d, cx, cy, k, f[i], c); }
        } else if (kind == :cable) {
            stroke(d, cx, cy, k, [0.04, 0.2, 0.96, 0.06] as Array<Float>, STROKE, c);
            stroke(d, cx, cy, k, [0.5, 0.13, 0.5, 0.32] as Array<Float>, STROKE, c);
            stroke(d, cx, cy, k, [0.38, 0.18, 0.62, 0.18] as Array<Float>, STROKE, c);
            fill(d, cx, cy, k, cabin as Array<Float>, c);
            unitRect(d, cx, cy, k, [0.27, 0.44, 0.46, 0.18], 0.0, black);
            unitRect(d, cx, cy, k, [0.395, 0.44, 0.05, 0.18], 0.0, c);
            unitRect(d, cx, cy, k, [0.555, 0.44, 0.05, 0.18], 0.0, c);
        } else if (kind == :car) {
            // The cabin, the body, the windscreen cut out, the lights and the wheels.
            fill(d, cx, cy, k, [0.27, 0.16, 0.73, 0.16, 0.84, 0.46, 0.16, 0.46] as Array<Float>, c);
            unitRect(d, cx, cy, k, [0.06, 0.42, 0.88, 0.36], 0.1, c);
            fill(d, cx, cy, k, [0.32, 0.23, 0.68, 0.23, 0.74, 0.4, 0.26, 0.4] as Array<Float>, black);
            d.dot(u(cx, k, 0.22), u(cy, k, 0.58), 0.07 * k, black);
            d.dot(u(cx, k, 0.78), u(cy, k, 0.58), 0.07 * k, black);
            unitRect(d, cx, cy, k, [0.12, 0.78, 0.18, 0.14], 0.04, c);
            unitRect(d, cx, cy, k, [0.7, 0.78, 0.18, 0.14], 0.04, c);
        } else if (kind == :sun || kind == :dusk) {
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4, co = Math.cos(a), si = Math.sin(a);
                d.seg(cx + co * 0.33 * k, cy + si * 0.33 * k, cx + co * 0.47 * k, cy + si * 0.47 * k, DAY_PEN * k, c, true);
            }
            if (kind == :sun) { d.dot(cx, cy, 0.2 * k, c); } else { d.ring(cx, cy, 0.2 * k, c, DAY_PEN * k); }
        } else if (kind == :moon) {
            var m = moon as Array<Float>, n = m.size();
            stroke(d, cx, cy, k, m, DAY_PEN, c);
            stroke(d, cx, cy, k, [m[n - 2], m[n - 1], m[0], m[1]] as Array<Float>, DAY_PEN, c);
        } else if (kind == :phone) {
            d.dot(cx, cy, 0.5 * k, c);
            stroke(d, cx, cy, k, [0.34, 0.26, 0.28, 0.38, 0.36, 0.56, 0.5, 0.69, 0.66, 0.75, 0.74, 0.69] as Array<Float>, 0.13, black);
        } else if (kind == :summit) {
            fill(d, cx, cy, k, [0.04, 0.92, 0.42, 0.34, 0.56, 0.54, 0.68, 0.42, 0.96, 0.92] as Array<Float>, c);
            stroke(d, cx, cy, k, [0.42, 0.36, 0.42, 0.04] as Array<Float>, STROKE, c);
            fill(d, cx, cy, k, [0.42, 0.04, 0.66, 0.12, 0.42, 0.2] as Array<Float>, c);
        } else {
            // :bus, the body, the windscreen cut out, the lights and the wheels.
            unitRect(d, cx, cy, k, [0.12, 0.06, 0.76, 0.74], 0.12, c);
            unitRect(d, cx, cy, k, [0.22, 0.18, 0.56, 0.3], 0.04, black);
            d.dot(u(cx, k, 0.3), u(cy, k, 0.64), 0.06 * k, black);
            d.dot(u(cx, k, 0.7), u(cy, k, 0.64), 0.06 * k, black);
            unitRect(d, cx, cy, k, [0.18, 0.8, 0.16, 0.14], 0.04, c);
            unitRect(d, cx, cy, k, [0.66, 0.8, 0.16, 0.14], 0.04, c);
        }
    }

    // Pages 26 and 27's device signs (the pages mock's deviceSign, as the demo port drew them on the
    // watch), in a unit box of size k centred on (cx, cy), in the colour c: the watch (phone false), a
    // round face with two straps, its hands at three o'clock and the crown; the phone, an old mobile
    // with its aerial, a black screen and a keypad of nine black keys. Strokes 0.1 of the box.
    (:premium)
    function device(d as Draw, phone as Boolean, cx as Float, cy as Float, k as Float, c as Number) as Void {
        if (!phone) {
            unitRect(d, cx, cy, k, [0.34, 0.02, 0.32, 0.2], 0.04, c);
            unitRect(d, cx, cy, k, [0.34, 0.78, 0.32, 0.2], 0.04, c);
            d.ring(cx, cy, 0.33 * k, c, STROKE * k);
            stroke(d, cx, cy, k, [0.5, 0.3, 0.5, 0.5, 0.66, 0.5] as Array<Float>, STROKE, c);
            stroke(d, cx, cy, k, [0.86, 0.5, 0.9, 0.5] as Array<Float>, STROKE, c);
            return;
        }
        var black = Graphics.COLOR_BLACK;
        unitRect(d, cx, cy, k, [0.33, 0.02, 0.08, 0.2], 0.0, c);
        unitRect(d, cx, cy, k, [0.27, 0.18, 0.46, 0.8], 0.08, c);
        unitRect(d, cx, cy, k, [0.33, 0.26, 0.34, 0.18], 0.0, black);
        for (var i = 0; i < 3; i++) {
            for (var j = 0; j < 3; j++) { unitRect(d, cx, cy, k, [0.33 + j * 0.13, 0.52 + i * 0.13, 0.09, 0.09], 0.0, black); }
        }
    }

    // The pause symbol (owner, 2026-11-26, in place of the word PAUSED): two blue bars spanning what a
    // disk of radius r would, 1.4 r tall, each 0.42 r wide, 0.36 r apart. No disk: on the watch the
    // bars, rounded to pixels apart from it, stood a pixel off its middle (owner, 2026-11-26).
    function pause(d as Draw, cx as Float, cy as Float, r as Float) as Void {
        var bw = r * 0.42, bh = r * 1.4, g = r * 0.18;
        d.roundRect(cx - g - bw, cy - bh / 2, bw, bh, bw * 0.25, PAUSE);
        d.roundRect(cx + g, cy - bh / 2, bw, bh, bw * 0.25, PAUSE);
    }

    // ---------------------------------------------------------------- the button marks

    // Where a mark beside a button on the right stands (owner, 2026-11-26): as near the button as the
    // round screen allows, at its angle (Start 30 degrees above three o'clock, Back 30 below), 0.435 of
    // the width from the centre, on a half-transparent black square 0.085 wide, 60 % opaque, so what runs
    // under it shows dimmed.
    const MARK_R = 0.435;
    const MARK_BOX = 0.085;

    function markX() as Float { return 0.5 + MARK_R * Math.cos(Math.PI / 6).toFloat(); }

    function markY(start as Boolean) as Float { return 0.5 + (start ? -1 : 1) * MARK_R * 0.5; }

    function box(d as Draw, cx as Float, cy as Float) as Void {
        d.shade(cx - MARK_BOX / 2, cy - MARK_BOX / 2, MARK_BOX, MARK_BOX, 0.018, 0x99);
    }

    // A thin arc along the edge by Start, as Garmin's own activities mark Start before one begins (the
    // ready screen's; owner, 2026-11-26, in place of a play symbol): centred on the button's 30
    // degrees, 24 degrees long, 0.012 thick with round ends, its outer edge 0.02 in from the screen's.
    function startArc(d as Draw, c as Number) as Void {
        var pen = 0.012, r = 0.5 - 0.02 - pen / 2;
        d.arc(r, 42, 18, c, pen);
        var p0 = d.onCircle(r, 42), p1 = d.onCircle(r, 18);
        d.dot(p0[0], p0[1], pen / 2, c);
        d.dot(p1[0], p1[1], pen / 2, c);
    }

    // A check by Start (set, calibrate or end there).
    function check(d as Draw, c as Number) as Void {
        var cx = markX(), cy = markY(true), r = 0.028, pen = 0.012;
        box(d, cx, cy);
        d.seg(cx - r, cy, cx - r * 0.3, cy + r * 0.7, pen, c, true);
        d.seg(cx - r * 0.3, cy + r * 0.7, cx + r, cy - r * 0.7, pen, c, true);
    }

    // A cross by Back (cancel).
    function cross(d as Draw, c as Number) as Void {
        var cx = markX(), cy = markY(false), r = 0.023, pen = 0.012;
        box(d, cx, cy);
        d.seg(cx - r, cy - r, cx + r, cy + r, pen, c, true);
        d.seg(cx + r, cy - r, cx - r, cy + r, pen, c, true);
    }

    // Voice mode's microphone (#232; the mock-up mocks/voice-mode's): a capsule, the cradle under it and
    // its stem, in a box of size k centred on (cx, cy). On the Speak and Ask rows, and over LISTENING
    // and HEARD.
    function mic(d as Draw, cx as Float, cy as Float, k as Float, c as Number) as Void {
        d.roundRect(cx - k * 0.28, cy - k * 0.9, k * 0.56, k * 1.15, k * 0.28, c);
        var pen = k * 0.13, r = k * 0.55;
        d.ink(c);
        d.dc.setPenWidth(d.s(pen) < 1 ? 1 : d.s(pen));
        d.dc.drawArc(d.s(cx), d.s(cy - k * 0.1), d.s(r), Graphics.ARC_COUNTER_CLOCKWISE, 180, 360);
        d.seg(cx, cy + k * 0.45, cx, cy + k * 0.75, pen, c, true);
    }
}
