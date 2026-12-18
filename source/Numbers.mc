using Toybox.Application;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;

import Toybox.Lang;

// The number pages, 16 to 37 of the pages mock (design/demo/page-16.html and on; the Daubenhorn and
// Sulzfluh grids), one issue each (#67 on), ported from the demo the owner checked on the watch
// (2026-11-27): so far pages 16 to 19 (#67), progress as done and total (design/page-16.md), and
// pages 16L to 19L (#202), what is left of the total, page 20 (#68), the time per grade
// (design/page-20.md), page 21 (#69), the ascent per grade, in page 20's layout (design/page-21.md),
// pages 22 and 23 (#70), the margin to the last cable car or bus (design/page-22.md), pages 24 and 25
// (#71), daylight at the top and at the destination (design/page-24.md), pages 26 and 27 (#72), the
// battery at the top and at the destination (design/page-26.md), pages 28 to 31 (#73), what
// is left to the next exit, rest and danger and to
// the top (design/page-28.md), pages 32P and 32 to 34 (#209, #74), the vertical speed plain and
// against the guidebook, the previous climb and a partner (design/page-32.md), pages 35 and 36 (#75), moving and resting time
// (design/page-35.md), and page 37 (#76), the hard climbing ahead (design/page-37.md). Sizes are
// shares of the screen's width, the mocks' px at 416 divided by 416. A size that depends on the route is
// chosen once per part: the page's own, or the largest below it in the size table (FontSizes.SEMI) at
// which the page fits (pages 17 to 19 6 % of the width clear of the edge, page 16's rows 4 %),
// measured in the fonts drawn. The number fonts are
// tabular, and a value's space is laid out from the widest it can get, so nothing moves as it changes.
module Numbers {

    const WHITE = Graphics.COLOR_WHITE;
    const GREY = 0x99aaaa;
    const TOTAL_GREY = 0xc8d0d0;

    // Font sizes (shares): SemiBold 104, 84, 52, 40 and 32 px at 416.
    const F104 = 0.25;
    const F84 = 0.2019;
    const F64 = 0.1538;
    const F52 = 0.125;
    const F40 = 0.0962;
    const F32 = 0.0769;
    // Capitals and digits stand 0.71 of the size above the baseline (the mocks' CAP).
    const CAP = 0.71;
    // Pages 17 to 19 keep 6 % of the width clear of the edge; page 16's rows 4 % (owner, 2026-11-28:
    // its 52 px leave about that beside four-digit totals).
    const FIT_R = 0.44;
    const ROWS_CLEAR = 0.04;

    // ---------------------------------------------------------------- per part

    // Sizes worked out once per part, by page (0 for page 16, 1 to 3 for pages 17 to 19; pages 16L to
    // 19L share them: the same totals, and what is left never wider than its total): [the size, 1 if
    // the time's estimate was ten hours or more]; page 20's layout (GRADES_KEY, gradesLayout); pages 22
    // and 23's (MARGIN_KEY, marginLayout); pages 24 and 25's (DAYLIGHT_KEY, daylightLayout); pages 26
    // and 27's (BATTERY_KEY, batteryLayout); pages 28 to 31's (NEXT_KEY, nextLayout); page 37's
    // (AHEAD_KEY, aheadLayout); pages 32P and 32 to 34's size in metres and in feet (SPEED_KEY and
    // SPEED_KEY + 1, speedSize); pages 35 and 36's values' size (ACTIVITY_KEY and ACTIVITY_KEY + 1, activitySize).
    var cache as Dictionary<Number, Array<Float>> = {} as Dictionary<Number, Array<Float>>;

    // Climb.use calls this, through Widgets.forgetRoute, on every change of route or part.
    function forget() as Void {
        cache = {} as Dictionary<Number, Array<Float>>;
        nextDrawn = null;
        forgetPremium();
    }

    // The Premium pages' own (#295: not in Lite).
    (:premium)
    function forgetPremium() as Void {
        grades = null;
        hard = null;
        aheadDrawn = [null, null] as Array<Array<Float>?>;
        marginDrawn = [null, null] as Array<Array<Float>?>;
        daylightDrawn = [null, null] as Array<Array<Float>?>;
        batteryDrawn = [null, null] as Array<Array<Float>?>;
    }

    (:lite)
    function forgetPremium() as Void {}

    // Pages 20 and 21's setting, and pages 22 to 27's destination, are Premium's (#295); Lite reads and
    // uses neither.
    (:lite)
    function loadShowZero() as Void {}

    (:lite)
    function useDestination(r as Route?) as Void {}

    // Whether the box [x0, y0, x1, y1] keeps clear of the edge: every corner within r of the centre.
    function fits(b as Array<Float>, r as Float) as Boolean {
        return corner(b[0], b[1], r) && corner(b[2], b[1], r) && corner(b[0], b[3], r) && corner(b[2], b[3], r);
    }

    function corner(x as Float, y as Float, r as Float) as Boolean {
        var dx = x - 0.5, dy = y - 0.5;
        return dx * dx + dy * dy <= r * r;
    }

    // The table's SemiBold size at or below f, i places further down (from 0); -1.0 past the smallest.
    function sizeBelow(f as Float, i as Number) as Float {
        var sizes = FontSizes.SEMI, top = Fonts.nearest(f, sizes);
        return top - i >= 0 ? sizes[top - i] : -1.0;
    }

    // ---------------------------------------------------------------- formats

    function hmm(m as Float) as String {
        var r = Math.round(m < 0 ? 0 : m).toNumber();
        return (r / 60).format("%d") + ":" + (r % 60).format("%02d");
    }

    function int(v as Float) as String { return Math.round(v).toNumber().format("%d"); }

    // ---------------------------------------------------------------- text

    function left(d as Draw, x as Float, y as Float, f as Graphics.FontType, s as String, c as Number) as Void {
        d.textBase(x, y, f, s, c, Graphics.TEXT_JUSTIFY_LEFT);
    }

    function right(d as Draw, x as Float, y as Float, f as Graphics.FontType, s as String, c as Number) as Void {
        d.textBase(x, y, f, s, c, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // ---------------------------------------------------------------- pages 16 to 19: done of total

    // The part's active time in minutes, pauses left out (the tracker's activeS less partActiveS): on
    // the ferrata its own, from 0:00 at the head, not the whole activity's, which counts the approach
    // too (owner, PR #198, Q48: that is for pages 35 and 36). What the stopwatch always means: active
    // time (owner, 2026-11-27). Set by the view before each frame (fromTracker); Climb.State carries
    // only the part's clock.
    var activeMin as Float = 0.0;
    // The part's moving time in minutes (Tracker.movingS: rests left out, the pace's clock, #208): what
    // pages 32P and 32 to 34's average counts, on the clock of the previous climb's times (owner, Q82).
    var movingMin as Float = 0.0;
    // The pace the ferrata starts with (Feed.startPace: the guidebook's on the watch, in Ferrata Demo
    // the pace its tiring climber would carry to the head), at which the approach shows the ferrata's time (owner, PR #198, Q47).
    var startPace as Float = 1.0;

    // Pages 35 and 36 (#75): the activity's time from Start, the approach's too, manual pauses left out
    // and auto pauses in (the tracker's actS: activeS and autoS, #208), its resting time
    // (Tracker.resting, the time auto-paused in it) and its stops, in minutes; set by the view before
    // each frame (fromTracker).
    var totalMin as Float = 0.0;
    var restMin as Float = 0.0;
    var stopCount as Number = 0;

    // What the number pages read from the tracker, set by the view before each frame: the part's
    // active time, and on the approach the rest of it (toHead); the whole activity's time, resting time
    // and stops (pages 35 and 36); the time counted in each grade (page 20, #171); and the ferrata's
    // starting pace.
    // Page 20's count, the tracker's (Premium's, #295).
    (:premium)
    function gradesFrom(t as Tracker) as Void { gradeS = t.gradeS; }

    (:lite)
    function gradesFrom(t as Tracker) as Void {}

    function fromTracker(t as Tracker, pace as Float) as Void {
        activeMin = (t.activeS - t.partActiveS) / 60.0;
        gradesFrom(t);
        movingMin = t.movingS() / 60.0;
        totalMin = t.actS() / 60.0;
        restMin = t.resting() / 60.0;
        stopCount = t.stops;
        startPace = pace;
        toHead = Climb.FERRATA ? null : t.toHead();
        climbRate = Climb.FERRATA ? t.rate() : null;
        startD = Climb.FERRATA ? t.startD : 0.0;
    }

    // The active time the pages count: on the approach (#90) none, the ferrata not started (owner,
    // 2026-11-25: page 16 reads 0 of the ferrata's distance, ascent and time, page 19 "0:00 of").
    function active(st as Climb.State) as Float { return st.toHead != null ? 0.0 : activeMin; }

    // The time's estimate: the active time and what is left of the guidebook's at the pace so far; on
    // the approach the ferrata's whole at the pace it starts with (startPace), not the approach's, so
    // the total holds at the head, where the ferrata's pace starts there (Tracker.begin; owner, PR #198,
    // Q47).
    function estimate(st as Climb.State) as Float {
        return st.toHead != null ? (Climb.totalM() - st.m) * startPace : activeMin + st.left();
    }

    // The rows' symbols, Symbols.row's (the flow's figures stand after the same): the path (blue), the
    // ascent (orange) and the stopwatch (green).
    const ROW_SYMBOL = [:path, :ascent, :watch] as Array<Symbol>;

    // A row's value done and total: [done, total, unit], in the watch's elevation units (Widgets.feet,
    // as pages 1 to 15; owner, 2026-11-27): the app never overrides them.
    function row(st as Climb.State, kind as Number) as Array<String> {
        return rowIn(st, kind, Widgets.feet());
    }

    // A row in metres or feet (ft): 0 the distance along the path (each section's length and height
    // combined), 1 the height gained of the part's (0 on a part that gains none), each to the metre or
    // foot; 2 the part's active time (activeMin, pauses left out) of the estimate: the active time and what is
    // left of the guidebook's at the pace so far, the same in either unit. Done never passes the total.
    // On the approach (#90) the pages draw the ferrata at its head (Pages.approachState): 0 of each of
    // the ferrata's totals.
    function rowIn(st as Climb.State, kind as Number, ft as Boolean) as Array<String> {
        var k = ft ? FEET : 1.0, unit = ft ? "ft" : "m";
        if (kind == 0) {
            return [int(Widgets.pathAtDistance(st.d) * k), int(Widgets.pathAt(Climb.count()) * k), unit] as Array<String>;
        }
        if (kind == 1) { return [int(st.u * k), int(Climb.uAt(Climb.count()) * k), unit] as Array<String>; }
        return [hmm(active(st)), hmm(estimate(st)), ""] as Array<String>;
    }

    const FEET = 3.28084;

    // A row as pages 16L to 19L show it (#202): [left, total, unit], in the watch's elevation units.
    function leftRow(st as Climb.State, kind as Number) as Array<String> {
        return leftIn(st, kind, Widgets.feet());
    }

    // A row with what is left in place of what is done, in metres or feet (ft): the total less the
    // done, each rounded as rowIn draws it, so left and done always add up to the total drawn (owner,
    // 2026-12-01, Q56). The distance and the ascent to the metre or foot; the time the estimate less
    // the active time, in the whole minutes h:mm shows: the time left at the climber's pace, page 31's
    // figure (nextIn's to the top: Climb.State.left), which may round a minute apart from it. On the
    // approach (#90) nothing is done, so the ferrata's whole totals, the time at the pace it starts
    // with. Never below 0.
    function leftIn(st as Climb.State, kind as Number, ft as Boolean) as Array<String> {
        var k = ft ? FEET : 1.0, done = active(st), total = estimate(st);
        if (kind == 0) {
            done = (Widgets.pathAtDistance(st.d) * k).toFloat();
            total = (Widgets.pathAt(Climb.count()) * k).toFloat();
        } else if (kind == 1) {
            done = (st.u * k).toFloat();
            total = (Climb.uAt(Climb.count()) * k).toFloat();
        }
        var t = whole(total), l = t - whole(done);
        if (l < 0) { l = 0; }
        if (kind == 2) { return [hmm(l.toFloat()), hmm(t.toFloat()), ""] as Array<String>; }
        return [l.format("%d"), t.format("%d"), ft ? "ft" : "m"] as Array<String>;
    }

    // A figure as int and hmm draw it, never below 0: rounded to the whole.
    function whole(v as Float) as Number {
        return Math.round(v < 0 ? 0.0 : v).toNumber();
    }

    // Whether the time's estimate is ten hours or more, when h:mm gains a digit: the one change in width
    // a total can make within a part, so the sizes are chosen again then (and back).
    function longTime(st as Climb.State) as Boolean {
        return estimate(st) >= 599.5;
    }

    // A size chosen once per part for page key, again only when the estimate crosses ten hours.
    function cached(key as Number, st as Climb.State) as Float? {
        var L = cache[key];
        return L != null && (L[1] > 0.5) == longTime(st) ? L[0] : null;
    }

    function keep(key as Number, st as Climb.State, f as Float) as Float {
        cache[key] = [f, longTime(st) ? 1.0 : 0.0] as Array<Float>;
        return f;
    }

    // ---------------------------------------------------------------- the titles (#202)

    // Pages 16 to 19 titled DONE, pages 16L to 19L LEFT (owner, 2026-12-01, Q56), in page 37's AHEAD
    // style: SemiBold 0.0962 (AHEAD_TITLE, 40 px at 416), white, centred; its baseline at one height on
    // all eight pages (Q60): 0.2127 of the width from the top (88.5 px at 416), 0.0673 above the top of
    // page 16's first row's digits at 52. On pages 17 to 19, and on page 16 at a smaller size (a long
    // route), the gap to the numbers is larger; nothing else moves.
    const TITLE_BASE = 0.212740;
    const TITLES = ["DONE", "LEFT"] as Array<String>;

    function title(d as Draw, isLeft as Boolean) as Void {
        d.textBase(0.5, TITLE_BASE, d.semi(AHEAD_TITLE), TITLES[isLeft ? 1 : 0], d.dimmed(WHITE, 1.0, 0), Graphics.TEXT_JUSTIFY_CENTER);
    }

    // How near page 16's rows come to the edge at size f, as a share of the width (0.04: 4 % clear),
    // in metres and in feet: each row measured on its own, where it is drawn: its numbers from the value
    // done (as wide as its total at most) to the total, from the digits' top to the baseline; the unit
    // after them at its own size, from its capitals' top (CAP of 32) to the baseline; and its symbol's
    // box. The unit stands far lower than the digits, so a box from the digits' top out to the unit
    // overstated the corner, and on the screens whose digits round wider than at 416 (280, 360, 390
    // and 454) took four-digit totals below 52 (#169). Done never passes the total, so the totals set
    // the extent wherever the climber is.
    function progressClearance(d as Draw, st as Climb.State, f as Float) as Float {
        var font = d.semi(f), uf = d.semi(F32), ofW = d.whole(f * 0.87), gap = 0.028846;
        var pitch = d.whole(f * 1.4), top = 0.5 + CAP * f / 2 - pitch, worst = 0.0;
        for (var u = 0; u < 2; u++) {
            for (var k = 0; k < 3; k++) {
                var r = rowIn(st, k, u == 1), wt = d.width(font, r[1]), y = top + k * pitch, sy = y - f * 0.36;
                var xt = 0.5 + ofW / 2 + gap + wt, uw = r[2].length() > 0 ? 0.009615 + d.width(uf, r[2]) : 0.0;
                var pts = [0.5 - ofW / 2 - gap - wt, y - CAP * f, xt, y, xt, y - CAP * F32, xt + uw, y,
                    0.5 - ofW / 2, sy - ofW / 2, 0.5 + ofW / 2, sy + ofW / 2] as Array<Float>;
                for (var a = 0; a < 12; a += 4) {
                    for (var c = 0; c < 4; c++) {
                        var dx = pts[a + (c % 2 == 0 ? 0 : 2)] - 0.5, dy = pts[a + (c < 2 ? 1 : 3)] - 0.5;
                        var q = dx * dx + dy * dy;
                        if (q > worst) { worst = q; }
                    }
                }
            }
        }
        return (0.5 - Math.sqrt(worst)).toFloat();
    }

    // Page 16's size: 52, as the demo and the later pages' rows of figures (owner, 2026-11-28), or,
    // only where a row would come closer than 4 % of the width to the edge (a five-digit total, such as
    // a path of more than 3048 m in feet), the largest below it in the table at which none does, in metres and in
    // feet, so nothing moves through the climb; the smallest if none does.
    function progressSize(d as Draw, st as Climb.State) as Float {
        var f = cached(0, st);
        if (f != null) { return f; }
        var last = F52;
        for (var i = 0; sizeBelow(F52, i) > 0; i++) {
            last = sizeBelow(F52, i);
            if (progressClearance(d, st, last) >= ROWS_CLEAR) { break; }
        }
        return keep(0, st, last);
    }

    // Page 16: three rows, "{done} {symbol} {total} m", the symbol in place of "of", 0.87 of the size
    // across, the rows 1.4 of it apart and centred on the screen by their digits: the values done
    // right-aligned before the symbol, the totals left-aligned after it, so the rows align on the
    // symbols; titled DONE. Page 16L (isLeft): the same with what is left (leftRow), titled LEFT, at
    // page 16's size.
    function progress(d as Draw, st as Climb.State, isLeft as Boolean) as Void {
        var fs = progressSize(d, st), font = d.semi(fs), uf = d.semi(F32), ofW = d.whole(fs * 0.87), gap = 0.028846;
        var pitch = d.whole(fs * 1.4), top = 0.5 + CAP * fs / 2 - pitch;
        title(d, isLeft);
        for (var k = 0; k < 3; k++) {
            var r = isLeft ? leftRow(st, k) : row(st, k), y = top + k * pitch;
            right(d, 0.5 - ofW / 2 - gap, y, font, r[0], WHITE);
            Symbols.row(d, ROW_SYMBOL[k], 0.5, y - fs * 0.36, ofW);
            var x = 0.5 + ofW / 2 + gap;
            left(d, x, y, font, r[1], TOTAL_GREY);
            if (r[2].length() > 0) { left(d, x + d.width(font, r[1]) + 0.009615, y, uf, r[2], GREY); }
        }
    }

    // Pages 17 to 19's layout for a row r at the value's size f1 (104 in the mock; the total's 84 and the
    // gaps in proportion): [the right edge, the symbol's centre across, the first line's baseline, the
    // second's, the symbol's size, the unit's width and gap, f1, the total's size, the left edge]. The
    // right edge is set by the widest the value done can get (the total, at f1), so it stays put as the
    // value grows and only the symbol moves; the group is centred on the screen, the lines by their
    // digits' height.
    (:premium)
    function oneLayout(d as Draw, r as Array<String>, f1 as Float) as Array<Float> {
        var f2 = FontSizes.SEMI[Fonts.nearest(f1 * F84 / F104, FontSizes.SEMI)], k = f1 / F104;
        var big = d.semi(f1), mid = d.semi(f2), uf = d.semi(F32);
        var sym = d.whole(f1 * 0.7), gap = 0.038462 * k, lineGap = 0.057692 * k;
        var uw = r[2].length() > 0 ? 0.012019 + d.width(uf, r[2]) : 0.0;
        var vw = d.width(big, r[0]), tw1 = d.width(big, r[1]), vmax = vw > tw1 ? vw : tw1;
        var w2 = d.width(d.semi(F40), "of ") + d.width(mid, r[1]) + uw;
        var a = sym + gap + vmax + uw, wide = a > w2 ? a : w2, xr = 0.5 + d.half(wide);
        var y1 = 0.5 - (lineGap + CAP * f2 - CAP * f1) / 2, y2 = y1 + lineGap + CAP * f2;
        return [xr, xr - (sym + gap + vw + uw) + sym / 2, y1, y2, sym, uw, f1, f2, xr - wide] as Array<Float>;
    }

    // The extent of a layout L, [x0, y0, x1, y1]: the symbol stands no higher than the digits.
    (:premium)
    function oneBox(L as Array<Float>) as Array<Float> {
        return [L[8], L[2] - CAP * L[6], L[0], L[3]] as Array<Float>;
    }

    // Pages 17 to 19's layout: at 104, the mock's size, or the largest below it at which the group fits
    // in metres and in feet, so the size is the same in either unit.
    (:premium)
    function oneFitted(d as Draw, st as Climb.State, kind as Number) as Array<Float> {
        return oneLayout(d, row(st, kind), oneSize(d, st, kind));
    }

    // Pages 17 to 19's size, chosen once per part, and pages 17L to 19L's: what is left is never wider
    // than its total, which sets the layout.
    (:premium)
    function oneSize(d as Draw, st as Climb.State, kind as Number) as Float {
        var f = cached(1 + kind, st);
        if (f == null) {
            var m = rowIn(st, kind, false), ft = rowIn(st, kind, true);
            f = F104;
            for (var i = 1; !(fits(oneBox(oneLayout(d, m, f)), FIT_R) && fits(oneBox(oneLayout(d, ft, f)), FIT_R)) && sizeBelow(F104, i) > 0; i++) {
                f = sizeBelow(F104, i);
            }
            keep(1 + kind, st, f);
        }
        return f;
    }

    // Pages 17, 18 and 19: the distance, the ascent or the time alone, large: the symbol and the value
    // done (104) above, "of" (40) and the total (84) below, right-aligned together, the units after both;
    // titled DONE. Pages 17L to 19L (isLeft): the same with what is left (leftRow), titled LEFT.
    (:premium)
    function progressOne(d as Draw, st as Climb.State, kind as Number, isLeft as Boolean) as Void {
        var r = isLeft ? leftRow(st, kind) : row(st, kind), L = oneLayout(d, r, oneSize(d, st, kind));
        var f2 = d.semi(L[7]), uf = d.semi(F32), xr = L[0], y1 = L[2], y2 = L[3], uw = L[5];
        title(d, isLeft);
        Symbols.row(d, ROW_SYMBOL[kind], L[1], y1 - L[6] * CAP / 2, L[4]);
        right(d, xr - uw, y1, d.semi(L[6]), r[0], WHITE);
        right(d, xr - uw, y2, f2, r[1], TOTAL_GREY);
        right(d, xr - uw - d.width(f2, r[1]), y2, d.semi(F40), "of ", GREY);
        if (uw > 0) {
            right(d, xr, y1, uf, r[2], GREY);
            right(d, xr, y2, uf, r[2], GREY);
        }
    }

    // ---------------------------------------------------------------- pages 20 and 21: per grade

    // Whether pages 20 and 21 show the grades still at 0:00 or 0 m: the showZeroRows property, a
    // setting on the phone (premium/resources-pages/settings) and on the watch in either page's menu
    // (FlowMenus.openPageMenu), one choice for both; Show by default, as the mocks. Premium's, as the
    // pages are (#295): Lite has not the property, so it neither reads nor writes it (by
    // Edition.isPremium, so the development build's switch reaches it).
    (:premium)
    var showZero as Boolean = true;
    (:premium)
    const SHOW_ZERO = "showZeroRows";

    // Read as the app starts and when the settings change; a value of another type leaves Show.
    (:premium)
    function loadShowZero() as Void {
        var v = Edition.isPremium() ? Application.Properties.getValue(SHOW_ZERO) : null;
        showZero = v instanceof Boolean ? v : true;
    }

    // The menu's choice, written to the property, so the phone shows it too.
    (:premium)
    function keepShowZero(show as Boolean) as Void {
        showZero = show;
        if (Edition.isPremium()) { Application.Properties.setValue(SHOW_ZERO, show); }
    }

    // The rows 1.05 of the size apart (digits and capitals only, so a third of the size between them),
    // the gap either side of "in", page 21's between its ascent and "m" (pages 20 and 21 share one
    // size, the mock), and page 20's place in the cache.
    (:premium)
    const GRADES_PITCH = 1.05;
    (:premium)
    const IN_GAP = 0.024038;
    (:premium)
    const UNIT_GAP = 0.004808;
    const GRADES_KEY = 4;

    // The grades the part has, hardest first, a walk (W) the last; a rest is no row (the mock: owner,
    // 2026-11-22). Worked out once per part.
    var grades as Array<Number>? = null;

    (:premium)
    function partGrades() as Array<Number> {
        var g = grades;
        if (g == null) {
            g = [] as Array<Number>;
            for (var h = 12; h >= 0; h--) {
                for (var i = 0; i < Climb.count(); i++) { if (Climb.GRADE[i] == h) { g.add(h); break; } }
            }
            grades = g;
        }
        return g;
    }

    // The tracker's seconds in each grade (Tracker.gradeS, #171), set by fromTracker; null before.
    (:premium)
    var gradeS as Array<Number>? = null;

    // Page 20: the minutes spent in each grade so far, by grade (0 the walk to 12 F/G), as the tracker
    // counted them (Tracker.gradeS, #171): the ferrata's active time, each reading's to the grade the
    // place was in, pauses left out; a rest's time counts in none. A grade done keeps its time whatever
    // the pace does after. On the approach (#90) none, the ferrata not started.
    (:premium)
    function timeIn(st as Climb.State) as Array<Float> {
        var t = new Array<Float>[13], s = st.toHead == null ? gradeS : null;
        for (var g = 0; g < 13; g++) { t[g] = s != null ? s[g] / 60.0 : 0.0; }
        return t;
    }

    // The guidebook's minutes done in each grade, by grade, at the climber's pace (the tracker's, as the
    // time left): of its sections done and of the current one up to the place; a rest counts in none.
    // Page 37 takes it off the ferrata's whole for the time still ahead (aheadIn): the forecast's
    // measure, where page 20 shows the time counted (timeIn).
(:premium)
    function spent(st as Climb.State) as Array<Float> {
        var t = new Array<Float>[13];
        for (var g = 0; g < 13; g++) { t[g] = 0.0; }
        for (var i = 0; i <= st.cur; i++) {
            var g = Climb.GRADE[i];
            if (g < 0 || g > 12) { continue; }
            var m = i < st.cur ? Climb.MIN[i].toFloat() : st.m - Climb.mAt(i);
            t[g] += m > 0 ? m : 0.0;
        }
        for (var g = 0; g < 13; g++) { t[g] *= st.pace; }
        return t;
    }

    // The height gained in each grade so far, by grade, in feet (ft) or metres: the route's profile up
    // to the place, so exact where the place is: the height its sections done gain, and the current
    // one's up to the place (Climb.heightAtDistance, the gain in proportion to the distance along it).
    // A descent gains none; a rest counts in none. Not the tracker's climbed height (st.u, pages 16
    // and 18), which the altimeter moves: with the rests' height, the rows add up to the profile's
    // height at the place.
    (:premium)
    function gained(st as Climb.State, ft as Boolean) as Array<Float> {
        var t = new Array<Float>[13], k = ft ? FEET : 1.0;
        for (var g = 0; g < 13; g++) { t[g] = 0.0; }
        for (var i = 0; i <= st.cur; i++) {
            var g = Climb.GRADE[i];
            if (g < 0 || g > 12) { continue; }
            var u = i < st.cur ? Climb.gain(i).toFloat() : Climb.heightAtDistance(st.d) - Climb.uAt(i);
            t[g] += u > 0 ? u * k : 0.0;
        }
        return t;
    }

    // The current section's grade, -1 on a rest or on the approach (no row is current then: the
    // ferrata not started, its grades are drawn as at the head, and the approach's walk is none of them,
    // #90; owner, 2026-11-25).
    (:premium)
    function currentGrade(st as Climb.State) as Number {
        if (st.toHead != null) { return -1; }
        var g = Climb.GRADE[st.cur];
        return g >= 0 && g <= 12 ? g : -1;
    }

    // The rows shown, top to bottom, the same on pages 20 and 21, so paging between them moves no row:
    // every grade of the part, or with Hide the grades reached, those with time (at least the half
    // minute 0:01 rounds from) or height (the half metre or foot 1 rounds from) and the current one;
    // every grade when none is (on a rest before any grade has either, or on the approach, #90), so the
    // page is never blank. A walk with time and no height shows on page 21 too, at 0 m, dimmed as a
    // zero (gradeTone).
    (:premium)
    function shownGrades(st as Climb.State) as Array<Number> {
        var all = partGrades();
        if (showZero) { return all; }
        var t = timeIn(st), h = gained(st, Widgets.feet());
        var cur = currentGrade(st), out = [] as Array<Number>;
        for (var k = 0; k < all.size(); k++) {
            var g = all[k];
            if (t[g] >= 0.5 || h[g] >= 0.5 || g == cur) { out.add(g); }
        }
        return out.size() > 0 ? out : all;
    }

    // The largest Bold size not above f: the grades never outgrow the times beside them (the mock's
    // atMost; the large Bold sizes hold the grades' letters, W and the slash).
    (:premium)
    function boldAtMost(f as Float) as Float {
        var b = FontSizes.BOLD, best = b[0];
        for (var i = 1; i < b.size(); i++) { if (b[i] <= f + 0.0001) { best = b[i]; } }
        return best;
    }

    // The two columns' widths at size f, the grades at gf: [the left, as wide as the widest time (h:mm,
    // or hh:mm past ten hours) and page 21's widest ascent in the unit shown, feet (ft) or metres (as
    // many digits as the most the part climbs in one grade, with its unit; the mock's, in metres), the
    // right, the widest grade name]. Digits are tabular, so one string stands for every value of its
    // length.
    (:premium)
    function gradeColumns(d as Draw, f as Float, gf as Float, long as Boolean, ft as Boolean) as Array<Float> {
        var font = Fonts.semiOnce(Fonts.nearest(f, FontSizes.SEMI)), uf = d.semi(F32), gfont = d.bold(gf);
        var all = partGrades(), up = 1;
        for (var k = 0; k < all.size(); k++) {
            var s = 0;
            for (var i = 0; i < Climb.count(); i++) { if (Climb.GRADE[i] == all[k]) { s += Climb.gain(i); } }
            if (s > up) { up = s; }
        }
        var lw = d.width(font, long ? "00:00" : "0:00");
        var aw = d.width(font, zeros(int(up * (ft ? FEET : 1.0)).length())) + UNIT_GAP + d.width(uf, ft ? "ft" : "m");
        if (aw > lw) { lw = aw; }
        var rw = 0.0;
        for (var k = 0; k < all.size(); k++) {
            var w = d.width(gfont, Widgets.gradeName(all[k]));
            if (w > rw) { rw = w; }
        }
        return [lw, rw] as Array<Float>;
    }

    function zeros(n as Number) as String {
        var s = "";
        for (var i = 0; i < n; i++) { s += "0"; }
        return s;
    }

    // Whether a grade has ten hours or more (h:mm a digit wider): the one change in width a time can
    // make within a part, so the layout is chosen again then.
    (:premium)
    function longGrade(t as Array<Float>) as Boolean {
        for (var g = 0; g < 13; g++) { if (t[g] >= 599.5) { return true; } }
        return false;
    }

    // Page 20's layout, once per part (again once when a grade passes ten hours, then kept for the part,
    // a safeguard: the time counted never comes back under within a part, and a resume or a new climb
    // lays the page out afresh, Climb.use): [the size, the grades'
    // size, the "in" column's centre across, 1 past ten hours, 1 in feet, 1 on the K scale]. The size the largest from 64 down the
    // table (64, 58, 52 ... 32, the mock's STEPS) at which a row for every grade of the part keeps 6 % of
    // the width clear of the edge, each row's own box (from the widest time to the widest grade name,
    // from the digits' top to the baseline), the middle rows having more room than the top and bottom
    // ones on the round screen; 32 if none does. The rows are centred as a block, the "in" column off
    // the middle by half the difference of the columns' widths. Hidden rows do not change it, so the
    // columns stay put as rows come in. In the unit the watch shows (Widgets.feet) and the grade scale
    // in use (Widgets.kScale, #58: the K names are wider), again should either change.
    (:premium)
    function gradesLayout(d as Draw, st as Climb.State) as Array<Float> {
        return gradesLayoutIn(d, st, Widgets.feet());
    }

    (:premium)
    function gradesLayoutIn(d as Draw, st as Climb.State, ft as Boolean) as Array<Float> {
        var L = cache[GRADES_KEY];
        if (L != null && ((L[4] > 0.5) != ft || L[5] != Widgets.scaleKey())) { L = null; }
        if (L != null && L[3] > 0.5) { return L; }
        var long = longGrade(timeIn(st));
        if (L != null && !long) { return L; }
        var n = partGrades().size(), inW = d.width(d.semi(F32), "in"), size = F32, cx = 0.5;
        for (var i = 0; sizeBelow(F64, i) >= F32 - 0.0001; i++) {
            var f = sizeBelow(F64, i), cols = gradeColumns(d, f, boldAtMost(f), long, ft), lw = cols[0], rw = cols[1];
            var x = 0.5 + (lw - rw) / 2, p = d.whole(f * GRADES_PITCH), top = 0.5 - (n - 1) * p / 2 + CAP * f / 2, ok = true;
            for (var k = 0; k < n && ok; k++) {
                var y = top + k * p;
                ok = fits([x - inW / 2 - IN_GAP - lw, y - CAP * f, x + inW / 2 + IN_GAP + rw, y] as Array<Float>, FIT_R);
            }
            size = f;
            cx = x;
            if (ok) { break; }
        }
        L = [size, boldAtMost(size), cx, long ? 1.0 : 0.0, ft ? 1.0 : 0.0, Widgets.scaleKey()] as Array<Float>;
        cache[GRADES_KEY] = L;
        return L;
    }

    // Page 20: the time spent in each grade, as the tracker counted it (timeIn, #171), "{time} in
    // {grade}", aligned on "in": the times white,
    // right-aligned before it, "in" grey, the grades Bold in their colours after it, hardest at the top.
    // Page 21 (ascent): the height gained in each, "{m} in {grade}" in page 20's layout, the unit (m or
    // ft) grey at "in"'s size, UNIT_GAP after the digits, the two right-aligned together where the
    // times end. On the approach (#90) the ferrata's grades, every one at 0:00 or 0 m and none current,
    // with no row for the head or the approach (owner, 2026-11-25).
    // A grade at 0:00 or 0 m that is not the current one is dimmed to 0.4, the current one at full brightness,
    // the others at 0.85 (the mock). On a MIP screen's four levels a channel (#39), 0.85 would draw as
    // full and 0.4 as one level down: there the others are one level down and the rows at 0:00 two
    // (GRADE_TONE's steps). A dim never goes to black (Palette.down), so a colour whose brightest
    // channel is AA has only one level below it: the times read three apart (FFFFFF, AAAAAA, 555555),
    // but W's name and the grey "in" are 555555 on both the others and the rows at 0:00, and only the
    // times tell those two apart (the owner judges it on the fenix 7X). With Hide, the rows still at
    // 0:00 are left out and the rest centred.
    (:premium)
    function perGrade(d as Draw, st as Climb.State, ascent as Boolean) as Void {
        var L = gradesLayout(d, st), ft = L[4] > 0.5, t = ascent ? gained(st, ft) : timeIn(st);
        var rows = shownGrades(st), n = rows.size();
        if (n == 0) { return; }
        var fs = L[0], font = d.semi(fs), gfont = d.bold(L[1]), inF = d.semi(F32);
        var inW = d.width(inF, "in"), cx = L[2], pitch = d.whole(fs * GRADES_PITCH), cur = currentGrade(st);
        var y0 = 0.5 - (n - 1) * pitch / 2 + CAP * fs / 2, xr = cx - inW / 2 - IN_GAP;
        for (var k = 0; k < n; k++) {
            var g = rows[k], y = y0 + k * pitch, tone = gradeTone(g == cur, t[g]), op = GRADE_TONE[tone];
            var r = gradeText(t[g], ascent, ft), uw = r[1].length() > 0 ? UNIT_GAP + d.width(inF, r[1]) : 0.0;
            right(d, xr - uw, y, font, r[0], d.dimmed(WHITE, op, tone));
            if (uw > 0) { right(d, xr, y, inF, r[1], d.dimmed(GREY, op, tone)); }
            d.textBase(cx, y, inF, "in", d.dimmed(GREY, op, tone), Graphics.TEXT_JUSTIFY_CENTER);
            left(d, cx + inW / 2 + IN_GAP, y, gfont, Widgets.gradeName(g), d.dimmed(d.grade(g, false), op, tone));
        }
    }

    // A row's value as [the figure, its unit]: page 20's time (h:mm, no unit); page 21's height to
    // the metre or foot (ft), "m" or "ft".
    (:premium)
    function gradeText(v as Float, ascent as Boolean, ft as Boolean) as Array<String> {
        return (ascent ? [int(v), ft ? "ft" : "m"] : [hmm(v), ""]) as Array<String>;
    }

    // Pages 20 and 21's row brightness by tone: the current grade, another, one still at 0:00 or 0 m
    // (under the half a figure rounds up from). The tone is also
    // the number of levels down on MIP (Draw.dimmed).
    (:premium)
    const GRADE_TONE = [1.0, 0.85, 0.4] as Array<Float>;

    (:premium)
    function gradeTone(current as Boolean, v as Float) as Number {
        return current ? 0 : (v < 0.5 ? 2 : 1);
    }

    // ---------------------------------------------------------------- pages 22 to 27: the times ahead

    // Pages 22 to 27 share one model of the times ahead (times) and the signs drawn beside them
    // (Symbols.sign): pages 22 and 23 the margin to the last ride down (design/page-22.md), pages 24 and
    // 25 the daylight (#71), pages 26 and 27 the battery (#72), each as clock times and as durations from now.

    // The route's destination (#83; Route.destination), put in use with its route (useDestination):
    // [the walk from the top to the ride, in minutes; the last departure, in minutes of the day, or
    // null without one]; null when the route has none, when what needs it is drawn dim (owner,
    // 2026-11-22). With it, the ride (:cable a cable car, :bus, :car the climber's own) and the
    // emergency number to call once the last departure is missed (null: none). The tests set them.
    (:premium)
    var destination as [Float, Float?]? = null;
    (:premium)
    var ride as Symbol = :cable;
    (:premium)
    var sos as String? = null;

    // The route's last departures by date range (Route.destination: [from, to, the minute of the day],
    // from and to month * 100 + day), null without them; and the date (a Julian day number) the
    // destination's last departure was picked for, -1 before one was (destinationFor).
    (:premium)
    var lasts as Array<Array<Number> >? = null;
    (:premium)
    var lastsDay as Number = -1;

    // The destination of the route r (null: none) in use, as the feed puts the route in use (Feed): its
    // walk, its ride, its emergency number and its last departures by date, picked for a date once the
    // times ahead are worked out (times, destinationFor). Ferrata Demo's route carries the mock's example
    // (owner, 2026-11-30, Q42): a cable car 20 minutes' walk from the top, its last departure 13:30 all
    // year, 112. 13:30 is the mock's two hours after the arrival at the demo's first pace (11:28 from
    // the head, Climb.PACE): as the demo's climber tires (Climb.TIRING, #196) the arrival moves later and
    // the margin falls through green, yellow with a walker and red with a runner, to missed with the
    // call sign near the top (from the head at about 87 % of the climb, from the approach at 77 %).
    (:premium)
    function useDestination(r as Route?) as Void {
        var d = r != null ? r.destination : null;
        lastsDay = -1;
        if (d == null) {
            destination = null;
            ride = :cable;
            sos = null;
            lasts = null;
            return;
        }
        destination = [d[0] as Float, null] as [Float, Float?];
        ride = d[1] as Symbol;
        sos = d[2] as String?;
        lasts = d[3] as Array<Array<Number> >?;
    }

    // The destination with its last departure picked for the date day (a Julian day number): the entry
    // of the route's lasts whose range holds the date (lastOn), none outside every range. Picked once a
    // date and kept in destination; without lasts the destination as it is (the tests' own).
    (:premium)
    function destinationFor(day as Number) as [Float, Float?]? {
        var dst = destination, l = lasts;
        if (dst == null || l == null || day == lastsDay) { return dst; }
        dst = [dst[0], lastOn(l, monthDay(day))] as [Float, Float?];
        destination = dst;
        lastsDay = day;
        return dst;
    }

    // The last departure (minutes of the day) on the date md (month * 100 + day) from the ranges l
    // ([from, to, minutes], from and to as md, both included): the first whose range holds it, a range
    // whose to comes before its from wrapping the year end; null outside every range (owner, #83).
    (:premium)
    function lastOn(l as Array<Array<Number> >, md as Number) as Float? {
        for (var i = 0; i < l.size(); i++) {
            var f = l[i][0], t = l[i][1];
            if (f <= t ? md >= f && md <= t : md >= f || md <= t) { return l[i][2].toFloat(); }
        }
        return null;
    }

    // The date (a Julian day number) the part of state st started, from base, the date of the times'
    // base (Sun.baseDay). That base is the midnight of the climb's first part: a ferrata started after
    // midnight following its approach has a start clock past 1440, and its own date is a day on (Codex
    // on PR #302), so its last departure is that day's.
    (:premium)
    function partDay(base as Number, st as Climb.State) as Number {
        return base + Math.floor(st.startClock / 1440.0).toNumber();
    }

    // The date of the Julian day number j as month * 100 + day, Sun.jdn's inverse (Fliegel and Van
    // Flandern's).
    (:premium)
    function monthDay(j as Number) as Number {
        var l = j + 68569, n = 4 * l / 146097;
        l = l - (146097 * n + 3) / 4;
        var i = 4000 * (l + 1) / 1461001;
        l = l - 1461 * i / 4 + 31;
        var k = 80 * l / 2447, d = l - 2447 * k / 80;
        return (k + 2 - 12 * (k / 11)) * 100 + d;
    }

    // The times ahead, by index: now (T_NOW), the top (T_TOP), the destination (T_DEST, null without
    // one), and the rest of the approach (T_REST). The first three are minutes from midnight of the day
    // the part started (the tracker's startClock and its time since, Climb.State.clock), never wrapped:
    // past midnight they go on above 1440 (clk shows them as times of day), so they can be subtracted
    // and compared. A departure given as a time of day is put on the same base by departureNear. The
    // rest of the approach is in minutes. Now is the part's clock. The top is now and what is left to it
    // at the climber's pace, as page 31 counts it (nextIn): on the approach the rest of the approach
    // (approachLeft) and the ferrata's whole, so now reads before the head and every forecast adds the
    // rest of the approach (#90). The destination is the top and the walk to the ride; its last
    // departure the one of the date the part started (destinationFor, partDay).
    (:premium)
    const T_NOW = 0;
    (:premium)
    const T_TOP = 1;
    (:premium)
    const T_DEST = 2;
    (:premium)
    const T_REST = 3;

    (:premium)
    function times(st as Climb.State) as Array<Float?> {
        var now = st.clock(), top = now + nextIn(st, NEXT_TOP, false)[3];
        var dst = lasts != null ? destinationFor(partDay(Sun.baseDay(now), st)) : destination;
        return [now, top, dst != null ? top + dst[0] : null, Climb.FERRATA ? 0.0 : approachLeft(st)[1]] as Array<Float?>;
    }

    // A departure dep given as a time of day (minutes, 0 to 1440) on times' base: the day's occurrence
    // nearest the arrival at arrival (on that base), so a 0:30 departure after a 23:50 arrival is 40
    // minutes later, not 23 hours 20 earlier, and one missed by minutes reads as missed.
    (:premium)
    function departureNear(dep as Float, arrival as Float) as Float {
        return dep + 1440 * Math.round((arrival - dep) / 1440.0).toNumber();
    }

    // A time on times' base cut to the whole minute, as a clock shows it: the minutes shown, so a
    // duration or margin from them agrees with the times beside it.
    (:premium)
    function minute(m as Float) as Float { return Math.floor(m).toFloat(); }

    // The margin at times t for the last departure dep (a time of day; null: none known): the departure
    // (departureNear) less the arrival at the destination as shown (minute), in whole minutes, so its
    // sign, colour and figure agree with the times shown; negative once missed; null without a
    // destination.
    (:premium)
    function margin(t as Array<Float?>, dep as Float?) as Float? {
        var dest = t[T_DEST];
        if (dep == null || dest == null) { return null; }
        var a = minute(dest);
        return minute(departureNear(dep, a)) - a;
    }

    // The margin's colour: green an hour or more, yellow 30 to 60 minutes, red under 30 and once missed
    // (owner).
    (:premium)
    function marginColour(m as Float) as Number {
        return m >= 60 ? Widgets.GREEN : (m >= 30 ? Widgets.WARNING : Widgets.RED);
    }

    // The figure beside the margin: a walker at 30 to 60 minutes, a runner under 30, none with an hour or
    // more or once missed.
    (:premium)
    function marginFigure(m as Float) as Symbol? {
        return m < 0 || m >= 60 ? null : (m < 30 ? :runner : :walker);
    }

    // A time on times' base as a time of day, h:mm, cut to the minute as a clock (8:00:40 is 8:00), past
    // midnight from 0:00 again, before it from 23:59 back.
    (:premium)
    function clk(m as Float) as String {
        var t = ((minute(m).toNumber() % 1440) + 1440) % 1440;
        return (t / 60).format("%d") + ":" + (t % 60).format("%02d");
    }

    // A time m shown: a time of day, or (intervals) the duration from now, between the minutes shown,
    // never below 0:00.
    (:premium)
    function timeAt(m as Float, now as Float, intervals as Boolean) as String {
        return intervals ? hmm(minute(m) - minute(now)) : clk(m);
    }

    // A time not known yet: "–:––", en dashes (owner, 2026-11-23), its colon on the x of the colons of
    // the times right-aligned at xr above and below it, each dash centred in a digit's width: two under
    // the minutes, one under the hours' last digit. The digits are tabular. dW and cW are a digit's and
    // the colon's widths in f, measured once with the layout.
    (:premium)
    const DASHES = "–:––";

    (:premium)
    function dashTime(d as Draw, xr as Float, y as Float, f as Graphics.FontType, c as Number, dW as Float, cW as Float) as Void {
        var cx = xr - 2 * dW;
        d.textBase(xr - dW / 2, y, f, "–", c, Graphics.TEXT_JUSTIFY_CENTER);
        d.textBase(xr - 1.5 * dW, y, f, "–", c, Graphics.TEXT_JUSTIFY_CENTER);
        right(d, cx, y, f, ":", c);
        d.textBase(cx - cW - dW / 2, y, f, "–", c, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Pages 22 and 23's places in the cache (MARGIN_KEY + 1 for page 23), the colours the mock draws them
    // in (the call sign orange, the dim line #444), and in proportion to the size f: the signs 0.55 of it
    // across, their centres 0.36 above the baseline, 0.15 from a sign to its value, 0.35 between the
    // columns, the rows 1.4 apart (owner, 2026-11-22), the dim line 2 px at 416 thick. Without a
    // destination the hint reads "---" (the mock's, with no emergency number).
    const MARGIN_KEY = 7;
    (:premium)
    const SOS = 0xff8c1a;
    (:premium)
    const RULE = 0x444444;
    (:premium)
    const MARGIN_SYM = 0.55;
    (:premium)
    const MARGIN_MID = 0.36;
    (:premium)
    const MARGIN_GAP = 0.15;
    (:premium)
    const MARGIN_COLS = 0.35;
    (:premium)
    const MARGIN_PITCH = 1.4;
    (:premium)
    const RULE_W = 0.004808;
    // The digits' height the mock places the line by: 0.72 of the size.
    (:premium)
    const RULE_AT = 0.72;
    (:premium)
    const NO_SOS = "---";
    // The "?" glyph is in the text sizes, 46 px at 416 at most (NEXT_SIZES[QUESTION]): larger, it is
    // drawn at 46.
    (:premium)
    const QUESTION = 1;

    // The tables drawn (marginGeometry), by page, worked out once per part and again when a column widens.
    (:premium)
    var marginDrawn as Array<Array<Float>?> = [null, null] as Array<Array<Float>?>;

    // The cells of page 22 (page 23, intervals: durations from now), row by row, left then right: [the
    // sign (null: none), its colour, the text ("" none, DASHES not known yet), its colour, 1 if the sign
    // stands a gap before the text rather than at the column's left]. Row 1 now (a green clock, page 23
    // a green stopwatch at 0:00) and the arrival at the destination (the ride, blue); row 2 the top (a
    // yellow summit) and the last departure (the ride, red); row 3 the hint and the margin in its colour
    // with its figure, clipped at 0:00 once missed, the hint then the orange call sign and the emergency
    // number, or "?" without one. Without a destination (a route without one) the ride, the hint and
    // the margin keep their places, their signs dim (#4a5050, the walker for the margin's, the call sign
    // the hint's) and dim dashes for their values (#7f8a8a, Pages.DIM); on MIP both 555555
    // (Draw.dimmed). With a destination but no last departure (#83: the climber's own car, or a cable car
    // out of season) the arrival is shown and the rest dim, the hint with the route's number.
    (:premium)
    function marginCells(d as Draw, t as Array<Float?>, intervals as Boolean) as Array<Array> {
        var now = t[T_NOW] as Float, white = d.dimmed(WHITE, 1.0, 0), dimSign = d.dimmed(Pages.DIM, NONE_DIM, 1);
        var dimText = d.dimmed(Pages.DIM, 1.0, 0), dst = destination, dest = t[T_DEST], m = margin(t, dst != null ? dst[1] : null);
        var cells = [[intervals ? :watch : :clock, Widgets.GREEN, timeAt(now, now, intervals), white, false],
            null, [:summit, Widgets.WARNING, timeAt(t[T_TOP] as Float, now, intervals), white, false], null, null, null] as Array<Array?>;
        if (dst == null || dest == null || m == null) {
            cells[1] = dst != null && dest != null ? [ride, Widgets.REST, timeAt(dest, now, intervals), white, false]
                : [ride, dimSign, DASHES, dimText, false];
            cells[3] = [ride, dimSign, DASHES, dimText, false];
            var s = sos;
            cells[4] = [:phone, dimSign, s != null ? s : NO_SOS, dimText, true];
            cells[5] = [:walker, dimSign, DASHES, dimText, false];
            return cells as Array<Array>;
        }
        var s = sos, c = marginColour(m);
        cells[1] = [ride, Widgets.REST, timeAt(dest, now, intervals), white, false];
        cells[3] = [ride, Widgets.RED, timeAt(departureNear(dst[1] as Float, minute(dest)), now, intervals), white, false];
        cells[4] = m < 0 ? [:phone, SOS, s != null ? s : "?", SOS, true] : [null, 0, "", 0, false];
        cells[5] = [marginFigure(m), c, hmm(m), c, false];
        return cells as Array<Array>;
    }

    // The digits of the hours page 23's durations need (h:mm 1, hh:mm 2): the longest of the top, the
    // destination and the last departure from now. Page 22's times of day are laid out as hh:mm.
    (:premium)
    function marginHours(t as Array<Float?>, intervals as Boolean) as Number {
        if (!intervals) { return 2; }
        var now = minute(t[T_NOW] as Float), most = minute(t[T_TOP] as Float) - now, dst = destination, dest = t[T_DEST];
        if (dest != null) {
            var a = minute(dest), l = dst != null ? dst[1] : null, dep = l != null ? minute(departureNear(l, a)) : a;
            if (a - now > most) { most = a - now; }
            if (dep - now > most) { most = dep - now; }
        }
        return (Math.round(most > 0 ? most : 0.0).toNumber() / 60).format("%d").length();
    }

    // The digits the hint's column is laid out for: the emergency number's, at least three ("---" and
    // "?" are narrower).
    (:premium)
    function hintDigits() as Number {
        var s = sos, n = s != null ? s.length() : 0;
        return n > 3 ? n : 3;
    }

    // Pages 22 and 23's size, the same on both and on every screen, 0.125 (52 px at 416), the mock's
    // page 23 and the pages' value size (owner, 2026-12-01: the two pages at different sizes looked
    // bad). With hh:mm, page 22 always and page 23 past ten hours, the table comes within about 4.5 %
    // of the width of the edge rather than 6 %, which the owner accepts, as on pages 28 to 31.
    (:premium)
    const MARGIN_SIZE = F52;

    // Page 22's or 23's layout (intervals), chosen once per part (from the page's first frame in the
    // part) and kept: [the size, MARGIN_SIZE; the hours' digits, the hint's]. Should a duration later
    // need another hours digit (page 23, a long pause), the columns widen by it for the rest of the
    // part, the size kept: the columns never narrow.
    (:premium)
    function marginLayout(t as Array<Float?>, intervals as Boolean) as Array<Float> {
        var key = MARGIN_KEY + (intervals ? 1 : 0), L = cache[key], hd = marginHours(t, intervals);
        if (L == null) {
            L = [MARGIN_SIZE, hd.toFloat(), hintDigits().toFloat()] as Array<Float>;
            cache[key] = L;
            marginDrawn[intervals ? 1 : 0] = null;
        } else if (hd > L[1]) {
            L[1] = hd.toFloat();
            marginDrawn[intervals ? 1 : 0] = null;
        }
        return L;
    }

    // The table as drawn at layout L, in the screen's fonts, its columns from the widest values: [the
    // size, the signs' size, the gap from a sign to its value, the pitch, the left column's left and
    // right edges, the right column's, the first baseline, a digit's width and the colon's]. The
    // columns each as wide as a sign, the gap and the widest time (hours of L's digits and ":00"), the
    // left one at least the hint's digits; the table centred across the screen, its rows on it by their
    // digits.
    (:premium)
    function marginGeometry(d as Draw, L as Array<Float>, intervals as Boolean) as Array<Float> {
        var G = marginDrawn[intervals ? 1 : 0];
        if (G != null) { return G; }
        var fs = L[0], font = d.semi(fs), sym = d.whole(fs * MARGIN_SYM), gap = MARGIN_GAP * fs, p = d.whole(fs * MARGIN_PITCH);
        var time = d.width(font, zeros(L[1].toNumber()) + ":00"), hint = d.width(font, zeros(L[2].toNumber()));
        var c0 = sym + gap + (hint > time ? hint : time), c1 = sym + gap + time, cg = MARGIN_COLS * fs;
        var x0 = 0.5 - d.half(c0 + cg + c1);
        G = [fs, sym, gap, p, x0, x0 + c0, x0 + c0 + cg, x0 + c0 + cg + c1, 0.5 - p + CAP * fs / 2,
            d.width(font, "0"), d.width(font, ":")] as Array<Float>;
        marginDrawn[intervals ? 1 : 0] = G;
        return G;
    }

    // Pages 22 and 23 (design/page-22.md): a table of two columns and three rows (marginCells), each cell
    // a sign at its column's left and a value right-aligned at its right, the values SemiBold; a dim
    // line between rows 2 and 3, midway between row 2's baseline and the top of row 3's digits, across
    // the table. Page 23 (intervals) the same with durations from now.
    (:premium)
    function marginPage(d as Draw, st as Climb.State, intervals as Boolean) as Void {
        var t = times(st), L = marginLayout(t, intervals), G = marginGeometry(d, L, intervals), cells = marginCells(d, t, intervals);
        var fs = G[0], font = d.semi(fs), sym = G[1], p = G[3];
        for (var c = 0; c < 6; c++) {
            var cell = cells[c], j = c % 2, y = G[8] + (c / 2) * p, xl = G[4 + 2 * j], xr = G[5 + 2 * j];
            var q = NEXT_SIZES[QUESTION], s = cell[2] as String, f = s.equals("?") && fs > q ? d.semi(q) : font, sx = xl + sym / 2;
            if (cell[4] as Boolean) { sx = xr - d.width(f, s) - G[2] - sym / 2; }
            var kind = cell[0] as Symbol?;
            if (kind == :watch) {
                Symbols.row(d, :watch, sx, y - MARGIN_MID * fs, sym);
            } else if (kind != null) {
                Symbols.sign(d, kind, sx, y - MARGIN_MID * fs, sym, cell[1] as Number);
            }
            if (s.equals(DASHES)) {
                dashTime(d, xr, y, font, cell[3] as Number, G[9], G[10]);
            } else if (s.length() > 0) {
                right(d, xr, y, f, s, cell[3] as Number);
            }
        }
        var ly = G[8] + p + (p - RULE_AT * fs) / 2;
        d.rect(G[4], ly - RULE_W / 2, G[7] - G[4], RULE_W, d.dimmed(RULE, 1.0, 0));
    }

    // ---------------------------------------------------------------- pages 24 and 25: daylight

    // Pages 24 and 25 (design/page-24.md): now, the top and the destination in three rows (times), each
    // with whether it falls in daylight, worked out on the watch (Sun): a yellow filled sun in the day,
    // an orange outlined sun from sunset to the end of civil twilight and from civil dawn to sunrise, a
    // blue moon at night (owner, 2026-11-21 and 2026-11-30). Their places in the cache (DAYLIGHT_KEY + 1
    // for page 25), the size, the same on both pages and every screen, and in proportion to it the
    // mock's (36, 12, 40 and a pitch of 64 at 44): the row signs 0.82 of it across, 0.27 from a sign to
    // its time, 1.5 of that from the time to the daylight sign, the daylight sign 0.91 across, the rows
    // 1.45 apart; the signs' centres MARGIN_MID above the baseline, as on pages 22 and 23.
    const DAYLIGHT_KEY = 9;
    (:premium)
    const DAYLIGHT_SIZE = F52;
    (:premium)
    const DAY_SYM = 0.82;
    (:premium)
    const DAY_GAP = 0.27;
    (:premium)
    const DAY_SIGN_GAP = 1.5;
    (:premium)
    const DAY_SIGN = 0.91;
    (:premium)
    const DAY_PITCH = 1.45;
    // The daylight signs and their colours by Sun's phase (DAY, DUSK, NIGHT).
    (:premium)
    const DAY_SIGNS = [:sun, :dusk, :moon] as Array<Symbol>;
    (:premium)
    const DAY_COLOURS = [Widgets.WARNING, SOS, Widgets.REST] as Array<Number>;

    // The climb's last GPS fix, [lat, lon] (Tracker.lastFix, kept by every reading through the GPS's
    // gaps, whatever screen is shown, so the daylight signs do not go dim and back as it drops), set by
    // the view before each frame: where the sun is worked out for when the route's head has no
    // position. Null before the climb's first fix.
    var fix as [Float, Float]? = null;

    // The clock's offset from UTC when the input's clock was anchored (Input.offset), set by the view
    // before each frame; null where no input gives one (the tests), when it is the clock's now.
    var clockOffset as Float? = null;

    // The rows drawn (daylightGeometry), by page, worked out once per part and again when page 25's
    // column widens.
    (:premium)
    var daylightDrawn as Array<Array<Float>?> = [null, null] as Array<Array<Float>?>;

    // Where the sun is worked out for (owner, 2026-11-30): the route's head, else the last GPS fix; null
    // with neither, when the daylight signs are drawn dim. day and off are the date of times' base and
    // the clock's offset from UTC (Sun.baseDay, Sun.offset); the app needs neither.
    (:premium, :nodemo)
    function sunPlace(st as Climb.State, day as Number, off as Float) as [Float, Float]? {
        var r = Climb.route, h = r != null ? r.headPosition() : null;
        return h != null ? h : fix;
    }

    // Ferrata Demo's route has no position, and its clock runs in the morning: it puts the sun where it
    // sets an hour after the guidebook's arrival at the destination (demoSunset), so the destination,
    // as the climber falls behind (the tiring climber, #196), passes from day to dusk to night, as in
    // the mock; at a steady pace it stays in the day. The place is worked out once for each sunset,
    // date and offset (demoPlace) and kept. The watch then
    // works it out as the app does (Sun), at a place on the Daubenhorn's latitude, so dusk lasts about
    // as long as in the Alps (34 to 39 minutes over the year), its longitude chosen for the date and
    // the watch's time zone (demoSunPlace).
    (:premium, :demo)
    var demoPlace as Array<Float>? = null;

    (:premium, :demo)
    function sunPlace(st as Climb.State, day as Number, off as Float) as [Float, Float]? {
        var set = demoSunset(st), k = demoPlace;
        if (k == null || k[0] != set || k[1] != day.toFloat() || k[2] != off) {
            var p = demoSunPlace(set, day, off);
            k = [set, day.toFloat(), off, p[0], p[1]] as Array<Float>;
            demoPlace = k;
        }
        return [k[3], k[4]];
    }

    (:premium)
    const DEMO_LAT = 46.39;
    (:premium)
    const DEMO_SUNSET_AFTER = 60.0;

    // The demo's sunset, on times' base: the part's start, the guidebook's minutes from it to the top
    // (on the approach the approach's and the ferrata's), the walk to the destination, and an hour.
    (:premium, :demo)
    function demoSunset(st as Climb.State) as Float {
        var r = Climb.route, dst = destination, ferrata = r != null ? r.guideMinutes() : Climb.totalM();
        return st.startClock + (Climb.FERRATA ? 0 : Climb.totalM()) + ferrata + (dst != null ? dst[0] : 0.0) + DEMO_SUNSET_AFTER;
    }

    // A place on DEMO_LAT where the sun sets at sunset (minutes on the local date day, the clock off
    // minutes from UTC): its longitude moves the sunset 4 minutes a degree from where it sets at 0
    // degrees, taken within 12 hours so it stays between -180 and 180 (the day before's or after's
    // sunset then falls there: Sun.phase looks at all three). Once more from there, as that day's
    // sunset is a minute or two from this one's.
    (:premium, :demo)
    function demoSunPlace(sunset as Float, day as Number, off as Float) as [Float, Float] {
        var d = Sun.span(day, DEMO_LAT, 0.0, off, Sun.RISE)[1] - sunset;
        var lon = ((d - 1440 * Math.round(d / 1440.0)) / 4).toFloat();
        for (var j = -1; j <= 1; j++) {
            var s = Sun.span(day + j, DEMO_LAT, lon, off, Sun.RISE)[1] + 1440 * j - sunset;
            if (s.abs() < 720) { return [DEMO_LAT, lon + s / 4]; }
        }
        return [DEMO_LAT, lon];
    }

    // The daylight of each row's time t (times: now, the top, the destination), Sun's phase, at the
    // place on the date day0 with the clock off minutes from UTC; -1 where it is not known: the
    // destination without one (#83), every row without a place.
    (:premium)
    function daylightPhases(t as Array<Float?>, place as [Float, Float]?, day0 as Number, off as Float) as Array<Number> {
        var out = [-1, -1, -1] as Array<Number>;
        if (place == null) { return out; }
        for (var i = 0; i < 3; i++) {
            var m = t[i];
            if (m != null) { out[i] = Sun.phase(m, day0, place[0], place[1], off); }
        }
        return out;
    }

    // The rows of page 24 (page 25, intervals: durations from now) at times t with the daylight ph
    // (daylightPhases): [the sign, its colour, the text (DASHES not known), its colour, the daylight
    // sign, its colour]. Now a green clock (page 25 a green stopwatch at 0:00), the top a yellow summit,
    // the destination the ride in blue, the times white; the daylight sign by its phase. Without a
    // destination (#83) its row dim, as on pages 22 and 23: the ride's sign and an outlined sun #4a5050,
    // dashes #7f8a8a (on MIP both 555555, Draw.dimmed); a daylight not known (no place) the dim
    // outlined sun too.
    (:premium)
    function daylightCells(d as Draw, t as Array<Float?>, ph as Array<Number>, intervals as Boolean) as Array<Array> {
        var now = t[T_NOW] as Float, white = d.dimmed(WHITE, 1.0, 0), dimSign = d.dimmed(Pages.DIM, NONE_DIM, 1);
        var dest = t[T_DEST], rows = new Array<Array>[3];
        rows[0] = [intervals ? :watch : :clock, Widgets.GREEN, timeAt(now, now, intervals), white] as Array;
        rows[1] = [:summit, Widgets.WARNING, timeAt(t[T_TOP] as Float, now, intervals), white] as Array;
        rows[2] = (dest != null ? [ride, Widgets.REST, timeAt(dest, now, intervals), white]
            : [ride, dimSign, DASHES, d.dimmed(Pages.DIM, 1.0, 0)]) as Array;
        for (var i = 0; i < 3; i++) {
            var p = ph[i];
            rows[i].addAll((p >= 0 ? [DAY_SIGNS[p], DAY_COLOURS[p]] : [:dusk, dimSign]) as Array);
        }
        return rows;
    }

    // The digits of the hours pages 25's and 27's durations need (h:mm 1, hh:mm 2): the longer of the
    // top and the destination from now. Pages 24's and 26's times of day are laid out as hh:mm.
    (:premium)
    function rowsHours(t as Array<Float?>, intervals as Boolean) as Number {
        if (!intervals) { return 2; }
        var now = minute(t[T_NOW] as Float), most = minute(t[T_TOP] as Float) - now, dest = t[T_DEST];
        if (dest != null && minute(dest) - now > most) { most = minute(dest) - now; }
        return (Math.round(most > 0 ? most : 0.0).toNumber() / 60).format("%d").length();
    }

    // Page 24's or 25's layout (intervals), chosen once per part and kept (rowsLayout).
    (:premium)
    function daylightLayout(t as Array<Float?>, intervals as Boolean) as Array<Float> {
        return rowsLayout(DAYLIGHT_KEY, daylightDrawn, DAYLIGHT_SIZE, t, intervals);
    }

    // The layout of pages 24 to 27 at their place in the cache (key, key + 1 for the durations' page),
    // chosen once per part and kept: [the size fs, the same on both pages of a pair (the owner's rule
    // for pages that pair up, from #194), the hours' digits]. A duration that later needs another hours
    // digit (page 25 or 27, a long pause) widens the time's column by it for the rest of the part, the
    // rows as drawn (drawn, by page) worked out again; it never narrows.
    (:premium)
    function rowsLayout(key as Number, drawn as Array<Array<Float>?>, fs as Float, t as Array<Float?>, intervals as Boolean) as Array<Float> {
        var k = key + (intervals ? 1 : 0), L = cache[k], hd = rowsHours(t, intervals);
        if (L == null) {
            L = [fs, hd.toFloat()] as Array<Float>;
            cache[k] = L;
            drawn[intervals ? 1 : 0] = null;
        } else if (hd > L[1]) {
            L[1] = hd.toFloat();
            drawn[intervals ? 1 : 0] = null;
        }
        return L;
    }

    // The rows as drawn at layout L, in the screen's fonts: [the size, the row signs' size, the pitch,
    // the rows' left, the times' right edge, the daylight signs' centre across, their size, the first
    // baseline, a digit's width and the colon's]. The time's column as wide as the widest time (L's
    // hours digits and ":00"); the rows centred across the screen, the middle row's digits on its
    // centre.
    (:premium)
    function daylightGeometry(d as Draw, L as Array<Float>, intervals as Boolean) as Array<Float> {
        var G = daylightDrawn[intervals ? 1 : 0];
        if (G != null) { return G; }
        var fs = L[0], font = d.semi(fs), sym = d.whole(fs * DAY_SYM), gap = DAY_GAP * fs, sign = d.whole(fs * DAY_SIGN);
        var p = d.whole(fs * DAY_PITCH), time = d.width(font, zeros(L[1].toNumber()) + ":00");
        var x0 = 0.5 - d.half(sym + gap + time + DAY_SIGN_GAP * gap + sign), xr = x0 + sym + gap + time;
        G = [fs, sym, p, x0, xr, xr + DAY_SIGN_GAP * gap + sign / 2, sign, 0.5 - p + CAP * fs / 2,
            d.width(font, "0"), d.width(font, ":")] as Array<Float>;
        daylightDrawn[intervals ? 1 : 0] = G;
        return G;
    }

    // Pages 24 and 25 (design/page-24.md): three rows (daylightCells), each the sign at the rows' left,
    // the time right-aligned at the time's column, SemiBold, and the daylight sign centred after it.
    // Page 25 (intervals) the same with durations from now. On the approach as pages 22 and 23 (#90):
    // now before the head, every forecast after the rest of the approach.
    (:premium)
    function daylightPage(d as Draw, st as Climb.State, intervals as Boolean) as Void {
        var day = Sun.baseDay(st.clock()), off = climbOffset();
        daylightPageAt(d, st, intervals, sunPlace(st, day, off), day, off);
    }

    // The offset the sun is worked out on: the input's, taken as its clock was anchored and kept
    // through the parts (the climb's clock counts on from then and does not jump when daylight saving
    // starts or ends, so neither does the sun on its count; Codex on #200); the clock's now without one.
    (:premium)
    function climbOffset() as Float {
        var o = clockOffset;
        return o != null ? o : Sun.offset();
    }

    // Page 24 or 25 with the sun at place on the date day, the clock off minutes from UTC (the tests
    // draw a fixed evening with it).
    (:premium)
    function daylightPageAt(d as Draw, st as Climb.State, intervals as Boolean, place as [Float, Float]?, day as Number,
            off as Float) as Void {
        var t = times(st), ph = daylightPhases(t, place, day, off);
        var L = daylightLayout(t, intervals), G = daylightGeometry(d, L, intervals), rows = daylightCells(d, t, ph, intervals);
        for (var i = 0; i < 3; i++) {
            var row = rows[i], y = G[7] + i * G[2];
            timeRow(d, row, G[3] + G[1] / 2, G[1], G[4], y, G[0], G[8], G[9]);
            Symbols.sign(d, row[4] as Symbol, G[5], y - MARGIN_MID * G[0], G[6], row[5] as Number);
        }
    }

    // A row of pages 24 to 27 on the baseline y at size fs: its sign (row[0], in row[1]; the stopwatch
    // in its own colours) sym across, centred at x, its centre MARGIN_MID of fs above the baseline;
    // its time (row[2], in row[3]) SemiBold, right-aligned at xr, or the dashes (dashTime, a digit's
    // width dW and the colon's cW).
    (:premium)
    function timeRow(d as Draw, row as Array, x as Float, sym as Float, xr as Float, y as Float, fs as Float, dW as Float,
            cW as Float) as Void {
        var font = d.semi(fs), mid = y - MARGIN_MID * fs, kind = row[0] as Symbol, s = row[2] as String;
        if (kind == :watch) {
            Symbols.row(d, :watch, x, mid, sym);
        } else {
            Symbols.sign(d, kind, x, mid, sym, row[1] as Number);
        }
        if (s.equals(DASHES)) {
            dashTime(d, xr, y, font, row[3] as Number, dW, cW);
        } else {
            right(d, xr, y, font, s, row[3] as Number);
        }
    }

    // ---------------------------------------------------------------- pages 26 and 27: the battery

    // Pages 26 and 27 (design/page-26.md): pages 24 and 25's rows with, after each time, the watch's and
    // the phone's signs in the colour of the charge expected then: green above 25 %, the call sign's
    // orange from 10 to 25 %, red under 10 % (the mock's); colour only, no percentage (owner,
    // 2026-11-30). Their places in the cache (BATTERY_KEY + 1 for page 27), the size, as pages 24 and
    // 25's, and in proportion to it the mock's (34 at 44): the device signs 0.77 of it across, DAY_GAP
    // apart, the first DAY_SIGN_GAP of DAY_GAP after the time.
    const BATTERY_KEY = 11;
    (:premium)
    const BATTERY_SIZE = F52;
    (:premium)
    const DEVICE = 0.77;
    (:premium)
    const LOW = 25.0;
    (:premium)
    const EMPTY = 10.0;

    // The tracker's battery readings (Tracker.drain), set by the view before each frame; null where
    // there are none (the tests), when the watch's charge now and the starting rate are taken.
    (:premium)
    var drain as Drain? = null;

    // The rows drawn (batteryGeometry), by page, worked out once per part and again when page 27's
    // column widens.
    (:premium)
    var batteryDrawn as Array<Array<Float>?> = [null, null] as Array<Array<Float>?>;

    // The colour of a charge c, in percent.
    (:premium)
    function chargeColour(c as Float) as Number {
        return c > LOW ? Widgets.GREEN : (c >= EMPTY ? SOS : Widgets.RED);
    }

    // The charges expected at times t (times: now, the top, the destination) from charge c at time m0
    // (on times' base), falling rate percent an hour; null where the time is not known (the destination
    // without one, #83). Before m0, the charge reads higher.
    (:premium)
    function project(t as Array<Float?>, c as Float, m0 as Float, rate as Float) as Array<Float?> {
        var out = [null, null, null] as Array<Float?>;
        for (var i = 0; i < 3; i++) {
            var m = t[i];
            if (m != null) { out[i] = c - rate * (m - m0) / 60; }
        }
        return out;
    }

    // Whether the phone is connected, for the phone's battery (charges); null, as in the app: the
    // watch's own (System.getDeviceSettings). A test sets it.
    (:premium)
    var phoneConnected as Boolean? = null;

    // The charges expected at times t, [the watch's, the phone's], each by row (project). Ferrata: the
    // watch's charge now (the tracker's last reading, else the watch's own now) at its rate (Drain);
    // the phone's as the phone app last sent it (#81, Phone.charge), from the time it came, at the
    // rate the app sent; none (its signs dim) without the app, before its first, from the frame the
    // phone disconnects, or once it is stale.
    (:premium, :nodemo)
    function charges(st as Climb.State, t as Array<Float?>) as Array<Array<Float?> > {
        var dr = drain, c = dr != null ? dr.now() : null, rate = dr != null ? dr.rate() : Drain.START;
        if (c == null) { c = Drain.charge(); }
        var none = [null, null, null] as Array<Float?>, now = t[T_NOW] as Float, phone = none;
        if (Phone.battery != null) {
            // The link read only with a value to show (getDeviceSettings on every frame otherwise).
            var link = phoneConnected;
            if (link == null) { link = System.getDeviceSettings().phoneConnected; }
            var p = Phone.charge(System.getTimer(), link);
            if (p != null) { phone = project(t, p[0], now - p[2], p[1]); }
        }
        return [c != null ? project(t, c, now, rate) : none, phone] as Array<Array<Float?> >;
    }

    // Ferrata Demo's example charges (the mock's, Q42: the demo shows what the page shows), with or
    // without a phone (the phone app's battery is the app's only, #81): the watch 80 % and the phone
    // 60 % at the head, each falling 7 % an hour (an activity with GPS, and a phone searching for a
    // signal on a wall). The head is the ferrata's start (st.startClock), on the approach the arrival
    // there at the climber's pace (now and the rest of the approach), so before it the charges read
    // higher. As the demo's climber tires (#196) the top and the destination move later and their
    // signs turn orange, then red.
    (:premium)
    const DEMO_WATCH = 80.0;
    (:premium)
    const DEMO_PHONE = 60.0;
    (:premium)
    const DEMO_DRAIN = 7.0;

    (:premium, :demo)
    function charges(st as Climb.State, t as Array<Float?>) as Array<Array<Float?> > {
        var head = Climb.FERRATA ? st.startClock : (t[T_NOW] as Float) + (t[T_REST] as Float);
        return [project(t, DEMO_WATCH, head, DEMO_DRAIN), project(t, DEMO_PHONE, head, DEMO_DRAIN)] as Array<Array<Float?> >;
    }

    // The rows of page 26 (page 27, intervals: durations from now) at times t with the charges ch
    // (charges): [the sign, its colour, the text (DASHES not known), its colour, the watch's colour,
    // the phone's]. The sign and the time as pages 24 and 25's (daylightCells); a device's colour by
    // its charge (chargeColour), dim (#4a5050; on MIP 555555, Draw.dimmed) where it is not known: the
    // phone's in the app without the phone app's battery (charges), and both on the destination's row
    // without a destination (#83), which is dim as on pages 22 to 25.
    (:premium)
    function batteryCells(d as Draw, t as Array<Float?>, ch as Array<Array<Float?> >, intervals as Boolean) as Array<Array> {
        var now = t[T_NOW] as Float, white = d.dimmed(WHITE, 1.0, 0), dimSign = d.dimmed(Pages.DIM, NONE_DIM, 1);
        var dest = t[T_DEST], rows = new Array<Array>[3];
        rows[0] = [intervals ? :watch : :clock, Widgets.GREEN, timeAt(now, now, intervals), white] as Array;
        rows[1] = [:summit, Widgets.WARNING, timeAt(t[T_TOP] as Float, now, intervals), white] as Array;
        rows[2] = (dest != null ? [ride, Widgets.REST, timeAt(dest, now, intervals), white]
            : [ride, dimSign, DASHES, d.dimmed(Pages.DIM, 1.0, 0)]) as Array;
        for (var i = 0; i < 3; i++) {
            for (var k = 0; k < 2; k++) {
                var c = ch[k][i];
                rows[i].add(c != null ? chargeColour(c) : dimSign);
            }
        }
        return rows;
    }

    // Page 26's or 27's layout (intervals), chosen once per part and kept (rowsLayout).
    (:premium)
    function batteryLayout(t as Array<Float?>, intervals as Boolean) as Array<Float> {
        return rowsLayout(BATTERY_KEY, batteryDrawn, BATTERY_SIZE, t, intervals);
    }

    // The rows as drawn at layout L, in the screen's fonts: [the size, the row signs' size, the pitch,
    // the rows' left, the times' right edge, the watch's centre across, the phone's, the device signs'
    // size, the first baseline, a digit's width and the colon's]. The time's column as wide as the
    // widest time (L's hours digits and ":00"); the rows centred across the screen, the middle row's
    // digits on its centre, as on pages 24 and 25.
    (:premium)
    function batteryGeometry(d as Draw, L as Array<Float>, intervals as Boolean) as Array<Float> {
        var G = batteryDrawn[intervals ? 1 : 0];
        if (G != null) { return G; }
        var fs = L[0], font = d.semi(fs), sym = d.whole(fs * DAY_SYM), gap = DAY_GAP * fs, dev = d.whole(fs * DEVICE);
        var p = d.whole(fs * DAY_PITCH), time = d.width(font, zeros(L[1].toNumber()) + ":00");
        var x0 = 0.5 - d.half(sym + gap + time + DAY_SIGN_GAP * gap + 2 * dev + gap), xr = x0 + sym + gap + time;
        var xw = xr + DAY_SIGN_GAP * gap + dev / 2;
        G = [fs, sym, p, x0, xr, xw, xw + dev + gap, dev, 0.5 - p + CAP * fs / 2, d.width(font, "0"), d.width(font, ":")] as Array<Float>;
        batteryDrawn[intervals ? 1 : 0] = G;
        return G;
    }

    // Pages 26 and 27 (design/page-26.md): three rows (batteryCells), each the sign at the rows' left,
    // the time right-aligned at the time's column, SemiBold, then the watch and the phone. Page 27
    // (intervals) the same with durations from now. On the approach as pages 22 to 25 (#90): now
    // before the head, every forecast after the rest of the approach.
    (:premium)
    function batteryPage(d as Draw, st as Climb.State, intervals as Boolean) as Void {
        var t = times(st), L = batteryLayout(t, intervals), G = batteryGeometry(d, L, intervals);
        var rows = batteryCells(d, t, charges(st, t), intervals);
        for (var i = 0; i < 3; i++) {
            var row = rows[i], y = G[8] + i * G[2], mid = y - MARGIN_MID * G[0];
            timeRow(d, row, G[3] + G[1] / 2, G[1], G[4], y, G[0], G[9], G[10]);
            Symbols.device(d, false, G[5], mid, G[7], row[4] as Number);
            Symbols.device(d, true, G[6], mid, G[7], row[5] as Number);
        }
    }

    // ---------------------------------------------------------------- pages 28 to 31: to the next point

    // Pages 28 to 31 (design/page-28.md): what is left to the next exit (28), rest (29) or danger (30),
    // or to the top (31), by kind as Climb.FERRATA_POINTS: the top's kind, and the pages' place in the
    // cache.
    const NEXT_TOP = 3;
    const NEXT_KEY = 6;
    // Row 1, black words on a filled rounded box: by kind, in green, the rest's blue, the warning's
    // yellow (Widgets.GREEN, REST, WARNING) and the top's red (Widgets.RED); with none of its kind
    // ahead, the kind's word in a dim box beside a red TOP (owner, 2026-11-22).
    const NEXT_WORD = ["NEXT EXIT", "NEXT REST", "NEXT DANGER", "TOP"] as Array<String>;
    const NONE_WORD = ["EXIT", "REST", "DANGER"] as Array<String>;
    const NEXT_FILL = [Widgets.GREEN, Widgets.REST, Widgets.WARNING, Widgets.RED] as Array<Number>;
    // The boxes' words Bold 36 px at 416 on all four pages in every state (owner), the boxes 49 px
    // high, the words 0.41 of their size from the box's sides, two boxes 0.3 of it apart, the corners
    // rounded 10/34 of it (the mock's).
    const BOX_FONT = 0.0865;
    const BOX_H = 0.117788;
    const BOX_PAD = 0.035481;
    const BOX_GAP = 0.025962;
    const BOX_R = 0.025452;
    // The dim box: the pages' dim grey (Pages.DIM) at 0.583, the mock's #4a5050; on MIP one level down,
    // which leaves 555555, the last grey above black (Draw.dimmed).
    const NONE_DIM = 0.583;
    // The values' sizes tried, the mock's steps from 52 px at 416 down: 52, 46, 44, 40, 36 and 32. The
    // symbols 0.82 of the size, the gap before them 0.32, the rows 1.41 apart; the unit 4 px after the
    // numbers, at the largest size not above half the values'.
    const NEXT_SIZES = [F52, 0.1106, 0.1058, F40, 0.0865, F32] as Array<Float>;
    const NEXT_SYM = 0.82;
    const NEXT_SYM_GAP = 0.32;
    const NEXT_PITCH = 1.41;
    const NEXT_UNIT_GAP = 0.009615;
    // The symbols' centres stand 0.36 of the size above the baseline (page 16's).
    const NEXT_MID = 0.36;
    // The size is chosen from the glyphs' widths at 416 px, as shares of the width (the 416 fonts',
    // which NextTest checks on a 416 screen), not each screen's own, so every screen chooses the same
    // (design/page-37.md). By the size in NEXT_SIZES: a tabular digit and the colon in SemiBold, "m"
    // and "ft" at the unit's size; the box words in Bold 36: NEXT_WORD, then NONE_WORD.
    const REF_NEXT_DIGIT = [0.0625, 0.055288, 0.052885, 0.048077, 0.043269, 0.038462] as Array<Float>;
    const REF_NEXT_COLON = [0.038462, 0.033654, 0.03125, 0.028846, 0.026442, 0.024038] as Array<Float>;
    const REF_NEXT_M = [0.043269, 0.038462, 0.038462, 0.036058, 0.03125, 0.028846] as Array<Float>;
    const REF_NEXT_FT = [0.038462, 0.033654, 0.033654, 0.033654, 0.028846, 0.024038] as Array<Float>;
    const REF_WORD = [0.362981, 0.387019, 0.490385, 0.139423, 0.158654, 0.182692, 0.286058] as Array<Float>;

    // The rest of the approach as the approach shows it, [metres, minutes at the climber's pace]
    // (Tracker.toHead: by GPS where there is a fix), set by the view before each frame on the
    // approach; null on the ferrata, or where no tracker gives it (the tests), when the place's own:
    // the approach's metres left and its guidebook minutes left at the pace.
    var toHead as [Float, Float]? = null;

    function approachLeft(st as Climb.State) as [Float, Float] {
        var h = toHead;
        return h != null ? h : [Climb.totalD() - st.d, st.left()];
    }

    // The table drawn (nextGeometry), worked out once per part and again when its columns widen.
    var nextDrawn as Array<Float>? = null;

    // What is left to the next point of a kind (0 exit, 1 rest, 2 danger) or to the top (NEXT_TOP), in
    // feet (ft) or metres: [1 if one of the kind is ahead (the top always), else 0, when the rows count
    // down to the top instead; the distance; the height to gain; the minutes at the climber's pace].
    // On the ferrata the next is the first beyond the place, the distance the path from the place to it
    // (each section's length and height combined), the height the profile's to it less what the
    // climber has climbed (st.u, as page 16 counts it), the time the guidebook's minutes from the place
    // at the pace. On the approach (#90) the next is the first on the way: one on the approach itself
    // ahead of the place (approachNext), else the ferrata's first. The distance and the time are the
    // rest of the approach (approachLeft) and, for a point on the ferrata, the ferrata's from the head;
    // the height the ferrata's only, from the head (the approach's own, up or down, never counts: 0 to
    // a point on the approach). The approach's share of the distance is the approach screen's, along
    // the ground or by GPS, not a path with the height combined. Never below 0.
    function nextIn(st as Climb.State, kind as Number, ft as Boolean) as Array<Float> {
        var pts = Climb.FERRATA_POINTS, p = pts[NEXT_TOP][0], some = kind == NEXT_TOP ? 1.0 : 0.0;
        var dist = 0.0, up = 0.0, min = 0.0, k = ft ? FEET : 1.0;
        var on = Climb.FERRATA || kind == NEXT_TOP ? -1.0 : approachNext(st, kind);
        if (on >= 0) {
            var h = approachLeft(st);
            dist = h[0] - (Climb.totalD() - on);
            min = h[1] - (Climb.totalM() - Climb.minuteAtDistance(on)) * st.pace;
            return [1.0, (dist > 0 ? dist : 0.0) * k, 0.0, min > 0 ? min : 0.0] as Array<Float>;
        }
        if (kind != NEXT_TOP) {
            var a = pts[kind];
            for (var j = 0; j < a.size(); j++) {
                if (!Climb.FERRATA || a[j][0] > st.d + 0.01) { p = a[j]; some = 1.0; break; }
            }
        }
        if (Climb.FERRATA) {
            dist = p[1] - Widgets.pathAtDistance(st.d);
            up = p[2] - st.u;
            min = (p[3] - st.m) * st.pace;
        } else {
            var h = approachLeft(st);
            dist = h[0] + p[1];
            up = p[2];
            min = h[1] + p[3] * st.pace;
        }
        return [some, (dist > 0 ? dist : 0.0) * k, (up > 0 ? up : 0.0) * k, min > 0 ? min : 0.0] as Array<Float>;
    }

    // On the approach, the next point of a kind on the approach itself beyond the place, in metres
    // along it (Climb.EXIT_AT, the start of a stretch of rest sections, Climb.DANGER_AT), or -1 when
    // none is.
    function approachNext(st as Climb.State, kind as Number) as Float {
        var from = st.d + 0.01;
        if (kind == 0) {
            for (var j = 0; j < Climb.EXIT_AT.size(); j++) {
                var e = Climb.dAt(Climb.EXIT_AT[j]);
                if (e > from) { return e.toFloat(); }
            }
        } else if (kind == 1) {
            for (var i = 0; i < Climb.count(); i++) {
                if (Climb.GRADE[i] < 0 && (i == 0 || Climb.GRADE[i - 1] >= 0) && Climb.dAt(i) > from) { return Climb.dAt(i).toFloat(); }
            }
        } else {
            for (var j = 0; j < Climb.DANGER_AT.size(); j++) {
                if (Climb.DANGER_AT[j] > from) { return Climb.DANGER_AT[j].toFloat(); }
            }
        }
        return -1.0;
    }

    // The rows' text: [the distance, the height, the time], to the metre or foot and as h:mm.
    function nextText(v as Array<Float>) as Array<String> {
        return [int(v[1]), int(v[2]), hmm(v[3])] as Array<String>;
    }

    // The digits of the widest distance the part can show, at least four (the mock's column): the whole
    // part's to the top from its start, on the approach the whole approach's and the ferrata's.
    function nextDigits(ft as Boolean) as Number {
        var w = Climb.FERRATA_POINTS[NEXT_TOP][0][1] + (Climb.FERRATA ? 0.0 : Climb.totalD().toFloat());
        var n = int(w * (ft ? FEET : 1.0)).length();
        return n > 4 ? n : 4;
    }

    // The digits of the hours in the time to the top, the longest any of the four pages shows: 1 for
    // h:mm, 2 for hh:mm (ten hours or more) and so on.
    function nextHours(st as Climb.State) as Number {
        return (Math.round(nextIn(st, NEXT_TOP, false)[3]).toNumber() / 60).format("%d").length();
    }

    // The largest size not above half of f, the unit's.
    function unitSize(f as Float) as Float {
        var t = FontSizes.SEMI, best = t[0];
        for (var i = 1; i < t.size(); i++) { if (t[i] <= f / 2 + 0.0001) { best = t[i]; } }
        return best;
    }

    // The widest row of boxes on any of the four pages, in the 416 widths: a word alone, or a kind's
    // beside TOP.
    function refBoxRow() as Float {
        var w = 0.0;
        for (var k = 0; k < 4; k++) {
            var b = REF_WORD[k] + 2 * BOX_PAD;
            if (b > w) { w = b; }
        }
        for (var k = 0; k < 3; k++) {
            var b = REF_WORD[4 + k] + REF_WORD[3] + 4 * BOX_PAD + BOX_GAP;
            if (b > w) { w = b; }
        }
        return w;
    }

    // The boxes of a table at size f, [the box row's, then each row's], [x0, y0, x1, y1]: the box row bw
    // wide; each row w wide, from the digits' or the symbol's top, whichever stands higher, to the
    // baseline or the symbol's bottom, the symbol sym across; the box row and the rows pitch p apart,
    // centred on the screen by the boxes' and the symbols' middles.
    function nextBoxes(f as Float, w as Float, bw as Float, sym as Float, p as Float, x0 as Float) as Array<Array<Float> > {
        var y0 = 0.5 - 1.5 * p + NEXT_MID * f, by = y0 - NEXT_MID * f - BOX_H / 2;
        var out = [[0.5 - bw / 2, by, 0.5 + bw / 2, by + BOX_H] as Array<Float>] as Array<Array<Float> >;
        for (var k = 1; k <= 3; k++) {
            var y = y0 + k * p, mid = y - NEXT_MID * f, top = y - CAP * f, bottom = mid + sym / 2;
            if (mid - sym / 2 < top) { top = mid - sym / 2; }
            out.add([x0, top, x0 + w, bottom > y ? bottom : y] as Array<Float>);
        }
        return out;
    }

    // Whether the table fits at NEXT_SIZES[i], its distances nd digits wide, its times' hours hd, in
    // feet (ft) or metres: the box row and every row 6 % of the width clear of the edge, in the 416
    // widths. The same on every screen.
    function nextRefFits(i as Number, nd as Number, hd as Number, ft as Boolean) as Boolean {
        var f = NEXT_SIZES[i], col = nd * REF_NEXT_DIGIT[i], c2 = (hd + 2) * REF_NEXT_DIGIT[i] + REF_NEXT_COLON[i];
        if (c2 > col) { col = c2; }
        var sym = (Math.round(f * NEXT_SYM * 416) / 416.0).toFloat(), p = (Math.round(f * NEXT_PITCH * 416) / 416.0).toFloat();
        var w = (col + NEXT_UNIT_GAP + (ft ? REF_NEXT_FT[i] : REF_NEXT_M[i]) + NEXT_SYM_GAP * f + sym).toFloat();
        var b = nextBoxes(f, w, refBoxRow(), sym, p, 0.5 - w / 2);
        for (var k = 0; k < b.size(); k++) { if (!fits(b[k], FIT_R)) { return false; } }
        return true;
    }

    // Pages 28 to 31's layout, one for all four, chosen once per part (from its first frame) and kept,
    // in the unit the watch shows (Widgets.feet), again should it change: [the size, the distances'
    // digits, the digits of the hours in the times, 1 in feet]. The columns from the widest the part
    // can show: the distance to the top from the part's start, the time to the top at its first frame
    // (the time to the top only falls through a part at a steady pace, and in the demo, whose climber
    // tires, #196, too: its largest is at the start). The size the mock's, 52, or, where the
    // table would come nearer the edge than 6 % of the width (a distance of many digits), the largest
    // below it that keeps it clear (page 16's step-down), in the 416 widths; the smallest if none
    // does. Should a value later outgrow its column (slow going adds a digit to the hours, or on the
    // approach a GPS distance to the head longer than the approach), nextWiden widens it for the rest
    // of the part, the size kept: the columns never narrow and the size never drops within a part.
    function nextLayout(st as Climb.State, ft as Boolean) as Array<Float> {
        var L = cache[NEXT_KEY];
        if (L != null && (L[3] > 0.5) == ft) { return L; }
        var nd = nextDigits(ft), hd = nextHours(st), i = 0;
        while (i < NEXT_SIZES.size() - 1 && !nextRefFits(i, nd, hd, ft)) { i++; }
        L = [NEXT_SIZES[i], nd.toFloat(), hd.toFloat(), ft ? 1.0 : 0.0] as Array<Float>;
        cache[NEXT_KEY] = L;
        nextDrawn = null;
        return L;
    }

    // Widens layout L's columns, kept for the part, to what the four pages show at state st, should it
    // be wider: the distance and the time to the top, the widest of them (on the approach, a point on
    // the approach is nearer).
    function nextWiden(L as Array<Float>, st as Climb.State) as Void {
        var v = nextIn(st, NEXT_TOP, L[3] > 0.5), nd = int(v[1]).length(), hd = nextHours(st);
        if (nd > L[1]) { L[1] = nd.toFloat(); nextDrawn = null; }
        if (hd > L[2]) { L[2] = hd.toFloat(); nextDrawn = null; }
    }

    // The table as drawn at layout L, in the screen's fonts, its column from the widest values: [the
    // size, the unit's size, the left edge, the numbers' right edge, the symbols' centre across, the
    // symbols' size, the pitch, the box row's top, the width]. Worked out once per part and again when
    // the columns widen.
    function nextGeometry(d as Draw, L as Array<Float>) as Array<Float> {
        var G = nextDrawn;
        if (G != null) { return G; }
        var fs = L[0], us = unitSize(fs), font = d.semi(fs), ft = L[3] > 0.5;
        var col = d.width(font, zeros(L[1].toNumber())), c2 = d.width(font, zeros(L[2].toNumber()) + ":00");
        if (c2 > col) { col = c2; }
        var uw = NEXT_UNIT_GAP + d.width(d.semi(us), ft ? "ft" : "m"), sym = d.whole(fs * NEXT_SYM), p = d.whole(fs * NEXT_PITCH);
        var w = col + uw + NEXT_SYM_GAP * fs + sym, x0 = 0.5 - d.half(w);
        var by = 0.5 - 1.5 * p - BOX_H / 2;
        G = [fs, us, x0, x0 + col, x0 + w - sym / 2, sym, p, by, w] as Array<Float>;
        nextDrawn = G;
        return G;
    }

    // The words of row 1 on a page of kind with or without one of the kind ahead (some).
    function nextWords(kind as Number, some as Boolean) as Array<String> {
        return (some ? [NEXT_WORD[kind]] : [NONE_WORD[kind], "TOP"]) as Array<String>;
    }

    // Pages 28 to 31: row 1, what the rows count down to, black Bold words on filled rounded boxes,
    // centred: NEXT EXIT green, NEXT REST blue, NEXT DANGER yellow, TOP red; with none of its kind
    // ahead, the kind's word in a dim box beside a red TOP. Below it three rows, the distance, the height
    // and the time left (nextIn): the numbers white, right-aligned at one edge, "m" (or "ft") grey after
    // the first two, then page 16's symbols (path, stairs, stopwatch). The four pages share one layout.
    function nextPoint(d as Draw, st as Climb.State, kind as Number) as Void {
        nextPointIn(d, st, kind, Widgets.feet());
    }

    // nextPoint in feet (ft) or metres.
    function nextPointIn(d as Draw, st as Climb.State, kind as Number, ft as Boolean) as Void {
        var v = nextIn(st, kind, ft), L = nextLayout(st, ft);
        nextWiden(L, st);
        var G = nextGeometry(d, L), fs = G[0], p = G[6];
        var bf = d.bold(BOX_FONT), words = nextWords(kind, v[0] > 0.5), n = words.size();
        var ws = new Array<Float>[n], total = BOX_GAP * (n - 1);
        for (var j = 0; j < n; j++) {
            ws[j] = d.width(bf, words[j]) + 2 * BOX_PAD;
            total += ws[j];
        }
        var bx = 0.5 - d.half(total);
        for (var j = 0; j < n; j++) {
            var fill = n == 1 ? NEXT_FILL[kind] : (j == 0 ? d.dimmed(Pages.DIM, NONE_DIM, 1) : NEXT_FILL[NEXT_TOP]);
            d.roundRect(bx, G[7], ws[j], BOX_H, BOX_R, fill);
            d.textCapCentre(bx + ws[j] / 2, G[7] + BOX_H / 2, bf, words[j], Graphics.COLOR_BLACK);
            bx += ws[j] + BOX_GAP;
        }
        var font = d.semi(fs), uf = d.semi(G[1]), t = nextText(v), unit = ft ? "ft" : "m";
        for (var k = 0; k < 3; k++) {
            var y = 0.5 + (k - 0.5) * p + NEXT_MID * fs;
            right(d, G[3], y, font, t[k], WHITE);
            if (k < 2) { left(d, G[3] + NEXT_UNIT_GAP, y, uf, unit, GREY); }
            Symbols.row(d, ROW_SYMBOL[k], G[4], y - NEXT_MID * fs, G[5]);
        }
    }

    // ---------------------------------------------------------------- pages 35 and 36: moving and resting

    // Pages 35 and 36's places in the cache: their values' size, chosen again when the total gains an
    // hour's digit. The sizes are the mock's: the title 40 px at 416 (F40), the names 32 (F32), the
    // values 52 on page 35 and 84 on page 36, page 35's stops 40 and page 36's last line 32; the gaps
    // between the lines' capitals 32, 14 and 30 px at 416, the stack centred on the screen; page 35's
    // columns 20 px from the middle one, page 36's 16 from the middle.
    const ACTIVITY_KEY = 15;
    const ACTIVITY_SIZES = [F52, F84] as Array<Float>;
    const ACTIVITY_LAST = [F40, F32] as Array<Float>;
    const ACTIVITY_COL = [0.048077, 0.038462] as Array<Float>;
    const ACTIVITY_GAPS = [0.076923, 0.033654, 0.072115] as Array<Float>;
    const TITLE_GAP = 0.024038;
    // The title's baseline on both pages (owner, 2026-12-01: at one height): page 36's in the mock,
    // 0.3165 of the width (131.7 px at 416), its stack at 84 centred on the screen. Page 35's stack is
    // lower (its values 52), so its title sits 8.5 px at 416 higher than its own stack would put it, its
    // values still centred, 40 px under it in place of 32. TITLE_BASE (pages 16 to 19's) is too high
    // for this title, wider than DONE: its corners would come within 6 % of the edge.
    const ACTIVITY_TITLE = 0.316531;

    // The resting time and the stops the pages show, [minutes, stops]: in Ferrata the tracker's
    // standing still (Tracker.sampleStill); in Ferrata Demo, which has no sensors, its demo data
    // (demoRested).
    (:nodemo)
    function rested(st as Climb.State) as [Float, Number] { return [restMin, stopCount]; }

    (:demo)
    function rested(st as Climb.State) as [Float, Number] { return demoRested(st); }

    // Ferrata Demo's stops at the state's place (Climb.demoRested), from the pace the ferrata started
    // at (startPace), as the demo's clock adds them (DemoInput).
    function demoRested(st as Climb.State) as [Float, Number] { return Climb.demoRested(st.m, startPace); }

    // [moving, total, resting] in whole minutes and the stops: the total the activity's; moving the
    // total less resting, rounded on its own, so it holds while the climber stands (resting grows with
    // the total then) and never flickers a minute either way; resting the rest, so the two always add
    // up to the total shown.
    function activityTimes(st as Climb.State) as Array<Numeric> {
        var r = rested(st), total = Math.round(totalMin).toFloat(), moving = Math.round(totalMin - r[0]).toFloat();
        if (moving > total) { moving = total; }
        if (moving < 0) { moving = 0.0; }
        return [moving, total, total - moving, r[1]] as Array<Numeric>;
    }

    // The lines' baselines at the values' size fs and the last line's lf, the stack centred on the
    // screen: [the title's place in it, the values, their names, the last line]. The title is drawn at
    // ACTIVITY_TITLE on both pages.
    function activityLines(fs as Float, lf as Float) as Array<Float> {
        var g = ACTIVITY_GAPS;
        var stack = CAP * F40 + g[0] + CAP * fs + g[1] + CAP * F32 + g[2] + CAP * lf;
        var yt = 0.5 - stack / 2 + CAP * F40, y1 = yt + g[0] + CAP * fs, y2 = y1 + g[1] + CAP * F32;
        return [yt, y1, y2, y2 + g[2] + CAP * lf] as Array<Float>;
    }

    // The values' extent at size fs on page two (36) or not (35), [x0, y0, x1, y1], with hd hours'
    // digits: each value as wide as the widest it can get (tabular digits, so "0:00", or "00:00" from
    // ten hours), page 35's middle column as wide as one.
    function activityBox(d as Draw, fs as Float, two as Boolean, hd as Number) as Array<Float> {
        var font = d.semi(fs), w = d.width(font, zeros(hd) + ":00"), col = ACTIVITY_COL[two ? 1 : 0];
        var half = two ? col + w : w / 2 + col + w, y1 = activityLines(fs, ACTIVITY_LAST[two ? 1 : 0])[1];
        return [0.5 - half, y1 - CAP * fs, 0.5 + half, y1] as Array<Float>;
    }

    // The values' size on page 35 or 36: the mock's, or, only when the widest values would come closer
    // than 6 % of the width to the edge (ten hours or more on a small screen), the largest below it in
    // the table at which they do not; chosen once per part and again when the total gains an hour's
    // digit.
    function activitySize(d as Draw, two as Boolean, hd as Number) as Float {
        var key = ACTIVITY_KEY + (two ? 1 : 0), L = cache[key];
        if (L != null && L[1].toNumber() == hd) { return L[0]; }
        var top = ACTIVITY_SIZES[two ? 1 : 0], f = top;
        for (var i = 1; !fits(activityBox(d, f, two, hd), FIT_R) && sizeBelow(top, i) > 0; i++) {
            f = sizeBelow(top, i);
        }
        cache[key] = [f, hd.toFloat()] as Array<Float>;
        return f;
    }

    // Pages 35 and 36 (design/page-35.md): titled "ACTIVITY" (white) and "time" (grey), centred as one.
    // Page 35: moving (orange, the climber's), the total (white) and resting (blue, the rests'), the
    // moving right-aligned and resting left-aligned either side of the total, centred in a column as
    // wide as the widest time, so nothing moves; each name centred under its time, small and dim; "{n}
    // stops" underneath, white. Page 36 (two): moving and resting meeting in the middle, their names
    // under them, then "Total {time} · {n} stops", the words and the dot dim, the numbers white. The
    // same on the approach: the activity runs from Start (#90), the walk is moving time.
    function activityPage(d as Draw, st as Climb.State, two as Boolean) as Void {
        var v = activityTimes(st), moving = hmm(v[0] as Float), total = hmm(v[1] as Float);
        var resting = hmm(v[2] as Float), n = v[3] as Number;
        var hd = total.length() - 3, fs = activitySize(d, two, hd), lf = ACTIVITY_LAST[two ? 1 : 0];
        var y = activityLines(fs, lf), font = d.semi(fs), small = d.semi(F32), col = ACTIVITY_COL[two ? 1 : 0];
        var white = d.dimmed(WHITE, 1.0, 0), dim = d.dimmed(Pages.DIM, 1.0, 0);
        var stopWord = n == 1 ? " stop" : " stops";
        activityTitle(d, ACTIVITY_TITLE);
        var xl = 0.5 - col, xr = 0.5 + col;
        if (!two) {
            var mid = d.half(d.width(font, zeros(hd) + ":00"));
            xl -= mid;
            xr += mid;
        }
        right(d, xl, y[1], font, moving, Widgets.CLIMBER);
        left(d, xr, y[1], font, resting, Widgets.REST);
        if (two) {
            right(d, xl, y[2], small, "Moving", dim);
            left(d, xr, y[2], small, "Resting", dim);
            var parts = ["Total ", total, " · ", n.format("%d"), stopWord] as Array<String>;
            var cols = [dim, white, dim, white, dim] as Array<Number>, w = 0.0;
            for (var j = 0; j < parts.size(); j++) { w += d.width(small, parts[j]); }
            var x = 0.5 - d.half(w);
            for (var j = 0; j < parts.size(); j++) {
                left(d, x, y[3], small, parts[j], cols[j]);
                x += d.width(small, parts[j]);
            }
            return;
        }
        d.textBase(0.5, y[1], font, total, white, Graphics.TEXT_JUSTIFY_CENTER);
        d.textBase(xl - d.width(font, moving) / 2, y[2], small, "Moving", dim, Graphics.TEXT_JUSTIFY_CENTER);
        d.textBase(0.5, y[2], small, "Total", dim, Graphics.TEXT_JUSTIFY_CENTER);
        d.textBase(xr + d.width(font, resting) / 2, y[2], small, "Resting", dim, Graphics.TEXT_JUSTIFY_CENTER);
        d.textBase(0.5, y[3], d.semi(F40), n.format("%d") + stopWord, white, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // "ACTIVITY" white and "time" grey, TITLE_GAP apart (10 px at 416), centred as one on the baseline y.
    function activityTitle(d as Draw, y as Float) as Void {
        var f = d.semi(F40), a = "ACTIVITY", b = "time", wa = d.width(f, a);
        var x = 0.5 - d.half(wa + TITLE_GAP + d.width(f, b));
        left(d, x, y, f, a, d.dimmed(WHITE, 1.0, 0));
        left(d, x + wa + TITLE_GAP, y, f, b, d.dimmed(GREY, 1.0, 0));
    }

    // ---------------------------------------------------------------- page 37: ahead

    // Page 37's place in the cache, its title's size and gap to the first row's digits, the rows'
    // pitch, the unit's gap after the ascent (4 px at 416), and a row with nothing left ahead at 0.35
    // (the mock), two levels down on MIP, as page 20's rows at 0:00 (Draw.dimmed). "m" and "in" are
    // the pages' dim grey (Pages.DIM, the mock's #7f8a8a).
    const AHEAD_KEY = 5;
    const AHEAD_TITLE = F40;
    (:premium)
    const AHEAD_TITLE_GAP = 0.067308;
    (:premium)
    const AHEAD_PITCH = 1.3;
    (:premium)
    const AHEAD_UNIT_GAP = 0.009615;
    (:premium)
    const AHEAD_DIM = 0.35;
    (:premium)
    const AHEAD_DIM_STEPS = 2;
    // The columns' gaps: 14 px at 416, narrowed 2 at a time down to 6 (#109; owner, 2026-11-25).
    (:premium)
    const AHEAD_GAP = 0.033654;
    (:premium)
    const AHEAD_GAP_MIN = 0.014423;
    (:premium)
    const AHEAD_GAP_STEP = 0.004808;
    // The two sizes, 52 and 40 px at 416 (the mock's ml and s).
    (:premium)
    const AHEAD_SIZES = [F52, F40] as Array<Float>;
    // The size is chosen in Barlow Condensed (owner, 2026-11-25, #109: page 37 keeps the size it has
    // there), which the watch does not carry: its widths are Semi Condensed's times the ratio of the
    // two faces' advances: the tabular digits 0.937 and the colon 0.829 (measured in the mock's
    // browser at 52 and 40 px), "m" 0.890, "ft" 0.867, "AHEAD" 0.844 (the SemiBold fonts' advance
    // widths, which give the browser's "m", colon and "AHEAD" to the third place), the Bold grades
    // 0.88; "in" is Semi Condensed in the mock either way.
    (:premium)
    const C_DIGIT = 0.937;
    (:premium)
    const C_COLON = 0.829;
    (:premium)
    const C_M = 0.890;
    (:premium)
    const C_FT = 0.867;
    (:premium)
    const C_TITLE = 0.844;
    (:premium)
    const C_BOLD = 0.88;
    // The size and the gaps are chosen from the glyphs' widths at 416 px, as shares of the width (the
    // advances of the 416 fonts, resources/fonts, which AheadTest checks against the fonts on a 416
    // screen), not from the screen's own fonts: their widths round differently at each resolution,
    // and on the bundled routes the choice is within a pixel of the edge, so each screen would choose
    // its own size. By the size (52, 40): a tabular digit and the colon in SemiBold; "m", "ft" and
    // "in" in SemiBold 32; "AHEAD" in SemiBold 40; the grades' names, W to F/G, in Bold 52 and 36 (the
    // largest Bold not above 40).
    (:premium)
    const REF_DIGIT = [0.0625, 0.048077] as Array<Float>;
    (:premium)
    const REF_COLON = [0.038462, 0.028846] as Array<Float>;
    (:premium)
    const REF_M = 0.057692;
    (:premium)
    const REF_FT = 0.050481;
    (:premium)
    const REF_IN = 0.057692;
    (:premium)
    const REF_TITLE = 0.262019;
    (:premium)
    const REF_GRADE = [
        [0.098558, 0.072115, 0.194712, 0.067308, 0.189904, 0.067308, 0.189904, 0.067308, 0.1875, 0.064904,
            0.180288, 0.060096, 0.182692] as Array<Float>,
        [0.067308, 0.050481, 0.137019, 0.048077, 0.132212, 0.045673, 0.132212, 0.048077, 0.129808, 0.043269,
            0.125, 0.043269, 0.127404] as Array<Float>] as Array<Array<Float> >;
    // The same on the K scale (#58), W to K6+, in the same fonts.
    (:premium)
    const REF_GRADE_K = [
        [0.098558, 0.134615, 0.254808, 0.134615, 0.254808, 0.134615, 0.254808, 0.134615, 0.254808, 0.134615,
            0.254808, 0.134615, 0.192308] as Array<Float>,
        [0.067308, 0.09375, 0.177885, 0.09375, 0.177885, 0.09375, 0.177885, 0.09375, 0.177885, 0.09375,
            0.177885, 0.09375, 0.134615] as Array<Float>] as Array<Array<Float> >;

    // The rows, worked out once per part: the three hardest grades the ferrata has, hardest first
    // (owner, 2026-11-22: no fixed cutoff, the third hardest is the cutoff), fewer on a ferrata with
    // fewer; a walk and a rest never. The ferrata's whichever part is in use, so the approach shows the
    // rows of the head.
    (:premium)
    var hard as Array<Number>? = null;
    // The table drawn, by whether its times have hh:mm (aheadGeometry), worked out once per part.
    (:premium)
    var aheadDrawn as Array<Array<Float>?> = [null, null] as Array<Array<Float>?>;

    (:premium)
    function hardest() as Array<Number> {
        var out = hard;
        if (out == null) {
            out = [] as Array<Number>;
            for (var g = 12; g > 0 && out.size() < 3; g--) { if (Climb.FERRATA_HAS[g]) { out.add(g); } }
            hard = out;
        }
        return out;
    }

    // What is left ahead in each grade, by grade: [the height still to gain, in feet (ft) or metres;
    // the guidebook's minutes still to go at the climber's pace (the tracker's, pauses left out)]. The
    // ferrata's whole, less what is done (gained, and spent, the guidebook's minutes done at that pace,
    // not page 20's time counted: the sections done and the current one up to the place); on the
    // approach (#90) the whole ferrata, as at the head.
    (:premium)
    function aheadIn(st as Climb.State, ft as Boolean) as Array<Array<Float> > {
        var k = ft ? FEET : 1.0, up = new Array<Float>[13], min = new Array<Float>[13];
        var doneUp = Climb.FERRATA ? gained(st, ft) : null, doneMin = Climb.FERRATA ? spent(st) : null;
        for (var g = 0; g < 13; g++) {
            var u = Climb.FERRATA_UP[g] * k, m = Climb.FERRATA_MIN[g] * st.pace;
            if (doneUp != null && doneMin != null) {
                u -= doneUp[g];
                m -= doneMin[g];
            }
            up[g] = u > 0 ? u : 0.0;
            min[g] = m > 0 ? m : 0.0;
        }
        return [up, min] as Array<Array<Float> >;
    }

    // Whether a row has nothing left ahead: no height and no time that would show (under the half a
    // figure rounds up from); it is dimmed, and kept, so the table does not jump.
    (:premium)
    function aheadDone(up as Float, min as Float) as Boolean {
        return up < 0.5 && min < 0.5;
    }

    // Whether a row's time ahead, of the minutes by grade min, is ten hours or more (hh:mm, a digit
    // wider).
    (:premium)
    function longAhead(min as Array<Float>) as Boolean {
        var rows = hardest();
        for (var k = 0; k < rows.size(); k++) { if (min[rows[k]] >= 599.5) { return true; } }
        return false;
    }

    // The most height the ferrata gains in one of the rows' grades, in feet (ft) or metres, at least
    // 1: the ascent column is as many digits wide (ahead never exceeds it).
    (:premium)
    function aheadMostUp(ft as Boolean) as Float {
        var rows = hardest(), up = 1.0;
        for (var k = 0; k < rows.size(); k++) {
            var u = Climb.FERRATA_UP[rows[k]] * (ft ? FEET : 1.0);
            if (u > up) { up = u; }
        }
        return up;
    }

    // Whether a table w wide at size f, its rows pitch apart, its title tw wide, keeps 6 % of the width
    // clear of the edge: the rows in the mock's three slots, centred on the screen by their digits'
    // height as three rows, the first n of them drawn (fewer rows keep the top slots, as the mock lays
    // them out), the title above.
    (:premium)
    function aheadFits(w as Float, f as Float, p as Float, n as Number, tw as Float) as Boolean {
        var yr = 0.5 - p + CAP * f / 2, yt = yr - CAP * f - AHEAD_TITLE_GAP;
        var rows = n == 0 || fits([0.5 - w / 2, yr - CAP * f, 0.5 + w / 2, yr + (n - 1) * p] as Array<Float>, FIT_R);
        return rows && fits([0.5 - tw / 2, yt - CAP * AHEAD_TITLE, 0.5 + tw / 2, yt] as Array<Float>, FIT_R);
    }

    // Whether the table fits at the size AHEAD_SIZES[i] with gaps gap, in the unit shown (ft) and with
    // times past ten hours (long), in the 416 px widths (REF_), in Semi Condensed or (condensed)
    // Condensed's widths. The same on every screen.
    (:premium)
    function aheadRefFits(i as Number, gap as Float, ft as Boolean, long as Boolean, condensed as Boolean) as Boolean {
        var rows = hardest(), f = AHEAD_SIZES[i];
        var kd = condensed ? C_DIGIT : 1.0, kc = condensed ? C_COLON : 1.0, kt = condensed ? C_TITLE : 1.0;
        var kb = condensed ? C_BOLD : 1.0, unit = ft ? REF_FT * (condensed ? C_FT : 1.0) : REF_M * (condensed ? C_M : 1.0);
        var c1 = int(aheadMostUp(ft)).length() * REF_DIGIT[i] * kd + AHEAD_UNIT_GAP + unit;
        var c2 = (long ? 4 : 3) * REF_DIGIT[i] * kd + REF_COLON[i] * kc, c4 = 0.0;
        for (var k = 0; k < rows.size(); k++) {
            var nw = (Widgets.kScale ? REF_GRADE_K : REF_GRADE)[i][rows[k]] * kb;
            if (nw > c4) { c4 = nw; }
        }
        var w = c1 + gap + c2 + gap + REF_IN + gap + c4, p = Math.round(f * AHEAD_PITCH * 416) / 416.0;
        return aheadFits(w, f, p.toFloat(), rows.size(), REF_TITLE * kt);
    }

    // Page 37's size and gaps, [the size, the gaps]: the mock's, 52 where the table at 52 would keep
    // 6 % of the width clear of the edge in Barlow Condensed with 14 px gaps, else 40 (owner,
    // 2026-11-25, #109); drawn in Semi Condensed, the gaps narrowing from 14 px at 416 to 6, 2 at a
    // time, until it fits, and at 6 if it never does (no bundled route's case). All in the 416 widths,
    // so every screen chooses the same.
    (:premium)
    function aheadChoice(ft as Boolean, long as Boolean) as Array<Float> {
        var i = aheadRefFits(0, AHEAD_GAP, ft, long, true) ? 0 : 1, gap = AHEAD_GAP;
        while (!aheadRefFits(i, gap, ft, long, false) && gap > AHEAD_GAP_MIN + 0.0001) { gap -= AHEAD_GAP_STEP; }
        return [AHEAD_SIZES[i], gap] as Array<Float>;
    }

    // Page 37's layout, chosen once per part (from the times at its first frame, the largest the part's
    // times are as they only fall) and kept for the part, in the unit the watch shows (Widgets.feet) and
    // the grade scale in use (Widgets.kScale, #58), again should either change: [the size, the gaps, 1
    // if the times had hh:mm then, 1 in feet, 1 on the K scale]. A pace
    // that later puts a row past ten hours widens the time column by a digit (aheadGeometry), the size
    // and the gaps kept.
    (:premium)
    function aheadLayout(ft as Boolean, long as Boolean) as Array<Float> {
        var L = cache[AHEAD_KEY];
        if (L != null && (L[3] > 0.5) == ft && L[4] == Widgets.scaleKey()) { return L; }
        var c = aheadChoice(ft, long);
        L = [c[0], c[1], long ? 1.0 : 0.0, ft ? 1.0 : 0.0, Widgets.scaleKey()] as Array<Float>;
        cache[AHEAD_KEY] = L;
        aheadDrawn = [null, null] as Array<Array<Float>?>;
        return L;
    }

    // The table as drawn at layout L, with hh:mm (long) or h:mm times, in the screen's fonts, its
    // columns from the widest values: [the size, the gaps, the left edge, the ascent column's right
    // edge (the unit's), the time's, "in"'s centre, the grades' left edge, the width, the pitch, the
    // title's baseline, the first row's]. Worked out once per part and kind of time.
    (:premium)
    function aheadGeometry(d as Draw, L as Array<Float>, long as Boolean) as Array<Float> {
        var G = aheadDrawn[long ? 1 : 0];
        if (G != null) { return G; }
        var fs = L[0], gap = L[1], ft = L[3] > 0.5, rows = hardest();
        var font = d.semi(fs), uf = d.semi(F32), gfont = d.bold(boldAtMost(fs)), inW = d.width(uf, "in");
        var c1 = d.width(font, zeros(int(aheadMostUp(ft)).length())) + AHEAD_UNIT_GAP + d.width(uf, ft ? "ft" : "m");
        var c2 = d.width(font, long ? "00:00" : "0:00"), c4 = 0.0;
        for (var k = 0; k < rows.size(); k++) {
            var nw = d.width(gfont, Widgets.gradeName(rows[k]));
            if (nw > c4) { c4 = nw; }
        }
        var w = c1 + gap + c2 + gap + inW + gap + c4, p = d.whole(fs * AHEAD_PITCH);
        var x0 = 0.5 - d.half(w), x1 = x0 + c1, x2 = x1 + gap + c2;
        var yr = 0.5 - p + CAP * fs / 2;
        G = [fs, gap, x0, x1, x2, x2 + gap + inW / 2, x2 + gap + inW + gap, w, p, yr - CAP * fs - AHEAD_TITLE_GAP, yr] as Array<Float>;
        aheadDrawn[long ? 1 : 0] = G;
        return G;
    }

    // Page 37: AHEAD, and a row for each of the ferrata's three hardest grades, "{ascent} m  {time} in
    // {grade}": the height still to gain in it and the time still to go at the climber's pace, white,
    // right-aligned in their columns; "m" (or "ft") and "in" dim, "in" centred in its column; the grade
    // Bold in its colour, left-aligned. A grade with nothing left ahead is dimmed, its row kept. On the
    // approach the whole ferrata is ahead, as at the head: no approach row and no head line (#90;
    // owner, 2026-11-25). The sums once a frame.
    (:premium)
    function ahead(d as Draw, st as Climb.State) as Void {
        var ft = Widgets.feet(), v = aheadIn(st, ft), long = longAhead(v[1]), L = aheadLayout(ft, long);
        var G = aheadGeometry(d, L, long || L[2] > 0.5), rows = hardest();
        var font = d.semi(G[0]), gfont = d.bold(boldAtMost(G[0])), uf = d.semi(F32), unit = ft ? "ft" : "m";
        var uw = d.width(uf, unit);
        d.textBase(0.5, G[9], d.semi(AHEAD_TITLE), "AHEAD", d.dimmed(WHITE, 1.0, 0), Graphics.TEXT_JUSTIFY_CENTER);
        for (var k = 0; k < rows.size(); k++) {
            var g = rows[k], up = v[0][g], min = v[1][g], y = G[10] + k * G[8];
            var done = aheadDone(up, min), op = done ? AHEAD_DIM : 1.0, steps = done ? AHEAD_DIM_STEPS : 0;
            right(d, G[3], y, uf, unit, d.dimmed(Pages.DIM, op, steps));
            right(d, G[3] - uw - AHEAD_UNIT_GAP, y, font, int(up), d.dimmed(WHITE, op, steps));
            right(d, G[4], y, font, hmm(min), d.dimmed(WHITE, op, steps));
            d.textBase(G[5], y, uf, "in", d.dimmed(Pages.DIM, op, steps), Graphics.TEXT_JUSTIFY_CENTER);
            left(d, G[6], y, gfont, Widgets.gradeName(g), d.dimmed(d.grade(g, false), op, steps));
        }
    }

    // ---------------------------------------------------------------- pages 32P, 32 to 34: vertical speed

    // Pages 32 and 33 always colour their values against the reference (owner, 2026-12-01, #209: the
    // speedColours setting of #74 is gone, a value kept from a build that had it is ignored); page 32P
    // is the plain one, white values and no reference.

    // The climb rate now, metres an hour (Tracker.rate: the height gained over the last 3 minutes of
    // active time), null without one yet or on the approach; set by fromTracker.
    var climbRate as Float? = null;
    // The route's previous climb (page 33): the ferrata's active seconds at each section boundary the
    // last saved climb passed (Feed.previous), null without one; in Ferrata Demo, which never saves,
    // demo data instead (previousDemo): a steady 1.15 of the guidebook's time, as the mock. Set by the
    // view before each frame.
    (:premium)
    var previous as Array<Number>? = null;
    (:premium)
    var previousDemo as Boolean = false;
    (:premium)
    const PREVIOUS_DEMO = 1.15;

    // The references, what the box under the table names: the guidebook (page 32), the previous climb
    // (33), a partner climbing now (34, Premium's: relayed by the phone app, #82, partnerRef); none on
    // page 32P, which has no box (#209).
    const REF_GUIDE = 0;
    const REF_PREVIOUS = 1;
    const REF_PARTNER = 2;
    const REF_NONE = 3;
    (:premium)
    const REF_NAME = ["guidebook", "previous", "partner"] as Array<String>;
    // Green faster than the reference by more than 5 %, blue within 5 %, yellow up to a quarter
    // slower, red slower still, grey on a flat stretch (the reference under 1 m/h), as the mock and
    // the demo's scratch port.
    const FLAT = 0x9aa3ad;
    // The mock's sizes at 416 as shares: the values 84 (or the largest below at which the widest
    // keeps 6 % of the width clear, speedSize), the title and the box's word 40, the names 32; the gap
    // either side of the middle 16, the title's two words 10 apart; the stack's gaps 32, 14 and 22
    // and the box 54 high, its word padded 17 either side, its corners 12; the largest value drawn.
    const SPEED_KEY = 13;
    const SPEED_GAP = 0.038462;
    const SPEED_TITLE_GAP = 0.024038;
    const SPEED_G1 = 0.076923;
    const SPEED_G2 = 0.033654;
    const SPEED_G3 = 0.052885;
    const SPEED_BOX_H = 0.129808;
    const SPEED_BOX_PAD = 0.040865;
    const SPEED_BOX_R = 0.028846;
    const SPEED_MAX = 9999.0;
    const EN_DASH = "–";

    // Pages 32P and 32 to 34's values, metres an hour: [current, average, the current's reference, the
    // average's]. Current the tracker's rate (null before a minute of it); average the height gained
    // from where the part started (startD: the head, or partway up after an At altitude start) over
    // the ferrata's moving time (pauses left out, owner, 2026-11-30, and rests, Q82, #208: the clock the
    // previous climb's times are on), null before its first minute. A
    // reference is null when there is nothing to compare with (the value white), under 1 on a flat
    // stretch (grey). The guidebook's: the current section's height over its minutes, and the height
    // from the start to the place over the minutes between them. The previous climb's: the same over
    // its times, a place's between its section's boundaries in proportion; null past where it ended,
    // and on a climbing section it passed in no time (a jump at the end or a calibration).
    function speedIn(st as Climb.State, ref as Number) as Array<Float?> {
        var mins = st.toHead != null ? 0.0 : movingMin, up = st.u - Climb.heightAtDistance(startD);
        if (up < 0) { up = 0.0; }
        var avg = mins >= 1 ? up / mins * 60 : null;
        var r = references(st, ref, up);
        return [climbRate, avg, r[0], r[1]] as Array<Float?>;
    }

    // The current's and the average's references (speedIn), for pages 32 to 34: Premium's (#295; Lite
    // has page 32P alone, REF_NONE, which has none).
    (:premium)
    function references(st as Climb.State, ref as Number, up as Float) as [Float?, Float?] {
        var rc = null, ra = null;
        if (ref == REF_PARTNER) {
            var p = partnerRef(st);
            if (p != null) {
                rc = p[0];
                ra = p[1];
            }
        } else if (hasReference(ref)) {
            var a = refAt(ref, st.cur), b = refAt(ref, st.cur + 1), gain = Climb.gain(st.cur);
            if (a != null && b != null) {
                rc = gain == 0 ? 0.0 : (b > a ? gain * 60 / (b - a) : null);
            }
            var p0 = refAtPlace(ref, startD), p1 = refAtPlace(ref, st.d);
            // Any time the reference took counts (Codex on #206: under a minute was taken for flat);
            // none, at the start or over a stretch it passed in no time, is nothing to compare with.
            if (p0 != null && p1 != null && p1 > p0) { ra = up * 60 / (p1 - p0); }
        }
        return [rc, ra];
    }

    (:lite)
    function references(st as Climb.State, ref as Number, up as Float) as [Float?, Float?] { return [null, null]; }

    // Where the part started, metres along it (Tracker.startD), set by fromTracker.
    var startD as Float = 0.0;

    // The reference's minutes from the head to the place d, between its section's boundaries in
    // proportion; null where they are not known.
    (:premium)
    function refAtPlace(ref as Number, d as Float) as Float? {
        var i = Climb.sectionAt(d), a = refAt(ref, i), b = refAt(ref, i + 1);
        if (a == null || b == null) { return null; }
        var len = Climb.LEN[i], f = len > 0 ? (d - Climb.dAt(i)) / len : 1.0;
        if (f < 0) { f = 0.0; }
        if (f > 1) { f = 1.0; }
        return a + (b - a) * f;
    }

    // Whether the page has its reference: the route's guidebook times (Route.hasTimes), a previous
    // climb saved on the route (or the demo's); a partner's is partnerRef's, which needs the place.
    // Without, the box under the table is dim and the values white.
    (:premium)
    function hasReference(ref as Number) as Boolean {
        if (ref == REF_GUIDE) {
            var r = Climb.route;
            return r != null && r.hasTimes();
        }
        return ref == REF_PREVIOUS && (previousDemo || previous != null);
    }

    // Page 34's partner (#82, Premium's): [their current, their average], either null while they have
    // none (on the approach, or in their first minute); null with no partner linked, or once their
    // values are 2 minutes old (Partner.rates, 82.5 A). In Ferrata Demo, which links no one, a partner
    // at a steady PARTNER_DEMO of the guidebook's time (the demo's, as the mock's and the scratch port's
    // page 34 had it), with the route's times; none without them.
    (:premium)
    function partnerRef(st as Climb.State) as Array<Float?>? {
        if (previousDemo) {
            if (!hasReference(REF_GUIDE)) { return null; }
            var g = speedIn(st, REF_GUIDE), c = g[2], a = g[3];
            return [c != null ? c / PARTNER_DEMO : null, a != null ? a / PARTNER_DEMO : null] as Array<Float?>;
        }
        return Edition.isPremium() ? Partner.rates(System.getTimer()) : null;
    }

    // The demo's partner, a steady 1.2 of the guidebook's time.
    (:premium)
    const PARTNER_DEMO = 1.2;

    // The reference's minutes from the head to boundary i: the guidebook's, or the previous climb's
    // (null past where it ended).
    (:premium)
    function refAt(ref as Number, i as Number) as Float? {
        if (ref == REF_GUIDE) { return Climb.mAt(i).toFloat(); }
        if (previousDemo) { return Climb.mAt(i) * PREVIOUS_DEMO; }
        var p = previous;
        return p != null && i < p.size() ? p[i] / 60.0 : null;
    }

    // A value's colour against its reference g: white when there is none.
    (:premium)
    function speedColour(v as Float, g as Float?) as Number {
        if (g == null) { return WHITE; }
        if (g < 1) { return FLAT; }
        // In whole per cents, so the bounds compare exactly (1.05 is no float).
        if (v * 100 > g * 105) { return Widgets.GREEN; }
        if (v * 100 >= g * 95) { return Widgets.REST; }
        if (v * 100 >= g * 75) { return Widgets.WARNING; }
        return Widgets.RED;
    }

    // Lite's values are never against a reference (page 32P): white.
    (:lite)
    function speedColour(v as Float, g as Float?) as Number { return WHITE; }

    // A value as drawn, in the watch's unit, never past SPEED_MAX (the widest laid out).
    function speedText(v as Float, ft as Boolean) as String {
        var x = v * (ft ? FEET : 1.0);
        return int(x > SPEED_MAX ? SPEED_MAX : x);
    }

    // The stack at value size fs, centred on the screen by the capitals' heights: [the title's
    // baseline, the values', the names', the box's top], as the mock. Without the box (page 32P,
    // #209) the stack ends at the names' descent and is centred on its own; the box's top is then
    // where it would start.
    function speedLayout(fs as Float, box as Boolean) as Array<Float> {
        var stack = CAP * F40 + SPEED_G1 + CAP * fs + SPEED_G2 + CAP * F32 + 0.2 * F32 + (box ? SPEED_G3 + SPEED_BOX_H : 0.0);
        var yt = 0.5 - stack / 2 + CAP * F40, y1 = yt + SPEED_G1 + CAP * fs, y2 = y1 + SPEED_G2 + CAP * F32;
        return [yt, y1, y2, y2 + 0.2 * F32 + SPEED_G3] as Array<Float>;
    }

    // The values' size in the unit shown (ft): 84, or the largest below it at which the widest value
    // either side keeps 6 % of the width clear of the edge; worked out once per part. The widest is
    // SPEED_WIDEST: three digits in metres an hour (a climb of 1000 m an hour is a vertical-kilometre
    // runner's, not a via ferrata's; one would be drawn, only nearer the edge), four in feet an hour.
    // "8888" at 84 comes within about 3 % of the edge, so in feet the values are smaller. Page 32P
    // shares the size (#209): laid out with the box, whose values sit higher, further from the
    // middle; its own stack, without the box, has them nearer it, so they fit there too.
    const SPEED_WIDEST = ["888", "8888"] as Array<String>;

    function speedSize(d as Draw, ft as Boolean) as Float {
        var key = SPEED_KEY + (ft ? 1 : 0), L = cache[key];
        if (L != null) { return L[0]; }
        var f = F84;
        for (var i = 0; sizeBelow(F84, i) > 0; i++) {
            f = sizeBelow(F84, i);
            if (speedFits(d, f, ft)) { break; }
        }
        cache[key] = [f] as Array<Float>;
        return f;
    }

    function speedFits(d as Draw, f as Float, ft as Boolean) as Boolean {
        var w = d.width(d.semi(f), SPEED_WIDEST[ft ? 1 : 0]), y = speedLayout(f, true)[1];
        return fits([0.5 - SPEED_GAP - w, y - CAP * f, 0.5 + SPEED_GAP + w, y] as Array<Float>, FIT_R);
    }

    // Pages 32, 33 and 34 (design/page-32.md, the mock design/demo/page-32.html): VERTICAL, white, and
    // the unit, m/h or ft/h as the watch shows, grey, centred together; a two by two table meeting in
    // the middle, the left column right-aligned and the right one left-aligned: current and average
    // large, coloured against the reference (or white), "Current" and "Average" small and dim below;
    // under it the reference's word, black in a box filled white when the page has its reference, dim
    // when not (page 34: a partner linked and heard from in the last 2 minutes, 82.4 A, 82.5 A). On the approach (#90) not started: en dashes in the flat stretch's grey, as before the
    // climb's first minute; the box as on the ferrata. Page 32P (ref REF_NONE, #209): the same at the
    // same sizes, the values white, no box, the stack centred without it.
    function speed(d as Draw, st as Climb.State, ref as Number, approach as Boolean) as Void {
        var box = ref != REF_NONE, ft = Widgets.feet(), fs = speedSize(d, ft), L = speedLayout(fs, box);
        var tf = d.semi(F40), unit = ft ? "ft/h" : "m/h", wa = d.width(tf, "VERTICAL");
        var x = 0.5 - d.half(wa + SPEED_TITLE_GAP + d.width(tf, unit));
        left(d, x, L[0], tf, "VERTICAL", WHITE);
        left(d, x + wa + SPEED_TITLE_GAP, L[0], tf, unit, GREY);
        var font = d.semi(fs), xl = 0.5 - SPEED_GAP, xr = 0.5 + SPEED_GAP;
        var v = approach ? [null, null, null, null] as Array<Float?> : speedIn(st, ref);
        for (var k = 0; k < 2; k++) {
            var val = v[k], text = val != null ? speedText(val, ft) : EN_DASH;
            var c = val != null ? speedColour(val, v[k + 2]) : FLAT;
            d.textBase(k == 0 ? xl : xr, L[1], font, text, c, k == 0 ? Graphics.TEXT_JUSTIFY_RIGHT : Graphics.TEXT_JUSTIFY_LEFT);
        }
        var small = d.semi(F32);
        right(d, xl, L[2], small, "Current", Pages.DIM);
        left(d, xr, L[2], small, "Average", Pages.DIM);
        if (box) { referenceBox(d, ref, L[3], tf, st); }
    }

    // Pages 32 to 34's box naming the reference, at top: Premium's (#295).
    (:premium)
    function referenceBox(d as Draw, ref as Number, top as Float, tf as Graphics.FontType, st as Climb.State) as Void {
        var bw = d.width(tf, REF_NAME[ref]) + 2 * SPEED_BOX_PAD;
        var lit = ref == REF_PARTNER ? partnerRef(st) != null : hasReference(ref);
        d.roundRect(0.5 - d.half(bw), top, bw, SPEED_BOX_H, SPEED_BOX_R, lit ? WHITE : d.dimmed(Pages.DIM, NONE_DIM, 1));
        d.textCapCentre(0.5, top + SPEED_BOX_H / 2, tf, REF_NAME[ref], Graphics.COLOR_BLACK);
    }

    (:lite)
    function referenceBox(d as Draw, ref as Number, top as Float, tf as Graphics.FontType, st as Climb.State) as Void {}
}
