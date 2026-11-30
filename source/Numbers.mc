using Toybox.Application;
using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;

// The number pages, 16 to 37 of the pages mock (design/demo/page-16.html and on; the Daubenhorn and
// Sulzfluh grids), one issue each (#67 on), ported from the demo the owner checked on the watch
// (2026-11-27): so far pages 16 to 19 (#67), progress as done and total (design/page-16.md), and page
// 20 (#68), the time per grade (design/page-20.md), page 21 (#69), the ascent per grade, in page
// 20's layout (design/page-21.md), and page 37 (#76), the hard climbing ahead (design/page-37.md). Sizes are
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

    // Sizes worked out once per part, by page (0 for page 16, 1 to 3 for pages 17 to 19): [the size,
    // 1 if the time's estimate was ten hours or more]; page 20's layout (GRADES_KEY, gradesLayout);
    // page 37's (AHEAD_KEY, aheadLayout).
    var cache as Dictionary<Number, Array<Float>> = {} as Dictionary<Number, Array<Float>>;

    // Climb.use calls this, through Widgets.forgetRoute, on every change of route or part.
    function forget() as Void {
        cache = {} as Dictionary<Number, Array<Float>>;
        grades = null;
    }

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

    // The activity's active time in minutes, the approach and the ferrata, pauses left out (the tracker's
    // activeS, as the summary shows it): what the stopwatch always means (owner, 2026-11-27). Set by the
    // view before each frame; Climb.State carries only the part's clock.
    var activeMin as Float = 0.0;

    // The time's estimate: the active time and what is left of the guidebook's at the pace so far.
    function estimate(st as Climb.State) as Float { return activeMin + st.left(); }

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
    // foot; 2 the active time (activeMin, pauses left out) of the estimate: the active time and what is
    // left of the guidebook's at the pace so far, the same in either unit. Done never passes the total.
    function rowIn(st as Climb.State, kind as Number, ft as Boolean) as Array<String> {
        var k = ft ? FEET : 1.0, unit = ft ? "ft" : "m";
        if (kind == 0) {
            return [int(Widgets.pathAtDistance(st.d) * k), int(Widgets.pathAt(Climb.count()) * k), unit] as Array<String>;
        }
        if (kind == 1) { return [int(st.u * k), int(Climb.uAt(Climb.count()) * k), unit] as Array<String>; }
        return [hmm(activeMin), hmm(estimate(st)), ""] as Array<String>;
    }

    const FEET = 3.28084;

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
    // a 12 km approach's path), the largest below it in the table at which none does, in metres and in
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
    // symbols.
    function progress(d as Draw, st as Climb.State) as Void {
        var fs = progressSize(d, st), font = d.semi(fs), uf = d.semi(F32), ofW = d.whole(fs * 0.87), gap = 0.028846;
        var pitch = d.whole(fs * 1.4), top = 0.5 + CAP * fs / 2 - pitch;
        for (var k = 0; k < 3; k++) {
            var r = row(st, k), y = top + k * pitch;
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
    function oneBox(L as Array<Float>) as Array<Float> {
        return [L[8], L[2] - CAP * L[6], L[0], L[3]] as Array<Float>;
    }

    // Pages 17 to 19's layout: at 104, the mock's size, or the largest below it at which the group fits
    // in metres and in feet, so the size is the same in either unit.
    function oneFitted(d as Draw, st as Climb.State, kind as Number) as Array<Float> {
        var r = row(st, kind), f = cached(1 + kind, st);
        if (f == null) {
            var m = rowIn(st, kind, false), ft = rowIn(st, kind, true);
            f = F104;
            for (var i = 1; !(fits(oneBox(oneLayout(d, m, f)), FIT_R) && fits(oneBox(oneLayout(d, ft, f)), FIT_R)) && sizeBelow(F104, i) > 0; i++) {
                f = sizeBelow(F104, i);
            }
            keep(1 + kind, st, f);
        }
        return oneLayout(d, r, f);
    }

    // Pages 17, 18 and 19: the distance, the ascent or the time alone, large: the symbol and the value
    // done (104) above, "of" (40) and the total (84) below, right-aligned together, the units after both.
    function progressOne(d as Draw, st as Climb.State, kind as Number) as Void {
        var r = row(st, kind), L = oneFitted(d, st, kind), f2 = d.semi(L[7]), uf = d.semi(F32);
        var xr = L[0], y1 = L[2], y2 = L[3], uw = L[5];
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
    // setting on the phone (resources/settings/settings.xml) and on the watch in either page's menu
    // (FlowMenus.openPageMenu), one choice for both; Show by default, as the mocks.
    var showZero as Boolean = true;
    const SHOW_ZERO = "showZeroRows";

    // Read as the app starts and when the settings change; a value of another type leaves Show.
    function loadShowZero() as Void {
        var v = Application.Properties.getValue(SHOW_ZERO);
        showZero = v instanceof Boolean ? v : true;
    }

    // The menu's choice, written to the property, so the phone shows it too.
    function keepShowZero(show as Boolean) as Void {
        showZero = show;
        Application.Properties.setValue(SHOW_ZERO, show);
    }

    // The rows 1.05 of the size apart (digits and capitals only, so a third of the size between them),
    // the gap either side of "in", page 21's between its ascent and "m" (pages 20 and 21 share one
    // size, the mock), and page 20's place in the cache.
    const GRADES_PITCH = 1.05;
    const IN_GAP = 0.024038;
    const UNIT_GAP = 0.004808;
    const GRADES_KEY = 4;

    // The grades the part has, hardest first, a walk (W) the last; a rest is no row (the mock: owner,
    // 2026-11-22). Worked out once per part.
    var grades as Array<Number>? = null;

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

    // The minutes spent in each grade so far, by grade (0 the walk to 12 F/G): the guidebook's minutes
    // of its sections done and of the current one up to the place, at the climber's pace (the tracker's,
    // as the time left). A rest counts in none.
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

    // The current section's grade, -1 on a rest (no row is current then).
    function currentGrade(st as Climb.State) as Number {
        var g = Climb.GRADE[st.cur];
        return g >= 0 && g <= 12 ? g : -1;
    }

    // The rows shown, top to bottom, the same on pages 20 and 21, so paging between them moves no row:
    // every grade of the part, or with Hide the grades reached, those with time (at least the half
    // minute 0:01 rounds from) or height (the half metre or foot 1 rounds from; on the ferrata, as the
    // approach shows no height, #90) and the current one; every grade when none is (on a rest before
    // any grade has either), so the page is never blank. A walk with time and no height shows on page
    // 21 too, at 0 m, dimmed as a zero (gradeTone).
    function shownGrades(st as Climb.State) as Array<Number> {
        var all = partGrades();
        if (showZero) { return all; }
        var t = spent(st), h = Climb.FERRATA ? gained(st, Widgets.feet()) : null;
        var cur = currentGrade(st), out = [] as Array<Number>;
        for (var k = 0; k < all.size(); k++) {
            var g = all[k];
            if (t[g] >= 0.5 || (h != null && h[g] >= 0.5) || g == cur) { out.add(g); }
        }
        return out.size() > 0 ? out : all;
    }

    // The largest Bold size not above f: the grades never outgrow the times beside them (the mock's
    // atMost; the large Bold sizes hold the grades' letters, W and the slash).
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
            var w = d.width(gfont, Widgets.BOX_NAME[all[k]]);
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
    function longGrade(t as Array<Float>) as Boolean {
        for (var g = 0; g < 13; g++) { if (t[g] >= 599.5) { return true; } }
        return false;
    }

    // Page 20's layout, once per part (again once when a grade passes ten hours, then kept for the part,
    // so a pace that brings the time back under does not switch it back): [the size, the grades'
    // size, the "in" column's centre across, 1 past ten hours, 1 in feet]. The size the largest from 64 down the
    // table (64, 58, 52 ... 32, the mock's STEPS) at which a row for every grade of the part keeps 6 % of
    // the width clear of the edge, each row's own box (from the widest time to the widest grade name,
    // from the digits' top to the baseline), the middle rows having more room than the top and bottom
    // ones on the round screen; 32 if none does. The rows are centred as a block, the "in" column off
    // the middle by half the difference of the columns' widths. Hidden rows do not change it, so the
    // columns stay put as rows come in. In the unit the watch shows (Widgets.feet), again should it
    // change.
    function gradesLayout(d as Draw, st as Climb.State) as Array<Float> {
        return gradesLayoutIn(d, st, Widgets.feet());
    }

    function gradesLayoutIn(d as Draw, st as Climb.State, ft as Boolean) as Array<Float> {
        var L = cache[GRADES_KEY];
        if (L != null && (L[4] > 0.5) != ft) { L = null; }
        if (L != null && L[3] > 0.5) { return L; }
        var long = longGrade(spent(st));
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
        L = [size, boldAtMost(size), cx, long ? 1.0 : 0.0, ft ? 1.0 : 0.0] as Array<Float>;
        cache[GRADES_KEY] = L;
        return L;
    }

    // Page 20: the time spent in each grade, "{time} in {grade}", aligned on "in": the times white,
    // right-aligned before it, "in" grey, the grades Bold in their colours after it, hardest at the top.
    // Page 21 (ascent): the height gained in each, "{m} in {grade}" in page 20's layout, the unit (m or
    // ft) grey at "in"'s size, UNIT_GAP after the digits, the two right-aligned together where the
    // times end; on the approach, which shows no height figures (#90), a dash in place of the height.
    // A grade at 0:00 or 0 m that is not the current one is dimmed to 0.4, the current one at full brightness,
    // the others at 0.85 (the mock). On a MIP screen's four levels a channel (#39), 0.85 would draw as
    // full and 0.4 as one level down: there the others are one level down and the rows at 0:00 two
    // (GRADE_TONE's steps). A dim never goes to black (Palette.down), so a colour whose brightest
    // channel is AA has only one level below it: the times read three apart (FFFFFF, AAAAAA, 555555),
    // but W's name and the grey "in" are 555555 on both the others and the rows at 0:00, and only the
    // times tell those two apart (the owner judges it on the fenix 7X). With Hide, the rows still at
    // 0:00 are left out and the rest centred.
    function perGrade(d as Draw, st as Climb.State, ascent as Boolean) as Void {
        var L = gradesLayout(d, st), ft = L[4] > 0.5, t = ascent ? gained(st, ft) : spent(st);
        var tv = toneValues(st, ascent, t), rows = shownGrades(st), n = rows.size();
        if (n == 0) { return; }
        var fs = L[0], font = d.semi(fs), gfont = d.bold(L[1]), inF = d.semi(F32);
        var inW = d.width(inF, "in"), cx = L[2], pitch = d.whole(fs * GRADES_PITCH), cur = currentGrade(st);
        var y0 = 0.5 - (n - 1) * pitch / 2 + CAP * fs / 2, xr = cx - inW / 2 - IN_GAP;
        for (var k = 0; k < n; k++) {
            var g = rows[k], y = y0 + k * pitch, tone = gradeTone(g == cur, tv[g]), op = GRADE_TONE[tone];
            var r = gradeText(t[g], ascent, ft), uw = r[1].length() > 0 ? UNIT_GAP + d.width(inF, r[1]) : 0.0;
            right(d, xr - uw, y, font, r[0], d.dimmed(WHITE, op, tone));
            if (uw > 0) { right(d, xr, y, inF, r[1], d.dimmed(GREY, op, tone)); }
            d.textBase(cx, y, inF, "in", d.dimmed(GREY, op, tone), Graphics.TEXT_JUSTIFY_CENTER);
            left(d, cx + inW / 2 + IN_GAP, y, gfont, Widgets.BOX_NAME[g], d.dimmed(d.grade(g, false), op, tone));
        }
    }

    // A row's value as [the figure, its unit]: page 20's time (h:mm, no unit); page 21's height to
    // the metre or foot (ft), "m" or "ft"; on the approach, whose pages show no height figures (#90),
    // a dash and no unit: an approach's grade is a walk's, and its height says nothing of the ferrata.
    function gradeText(v as Float, ascent as Boolean, ft as Boolean) as Array<String> {
        if (!ascent) { return [hmm(v), ""] as Array<String>; }
        return (Climb.FERRATA ? [int(v), ft ? "ft" : "m"] : ["–", ""]) as Array<String>;
    }

    // The values a row's tone is judged by, for the page's values t: its own (page 20's times, page
    // 21's heights on the ferrata), but on the approach, where page 21 shows a dash for the height
    // (#90), page 20's times, so the dash row dims as page 20's row does.
    function toneValues(st as Climb.State, ascent as Boolean, t as Array<Float>) as Array<Float> {
        return ascent && !Climb.FERRATA ? spent(st) : t;
    }

    // Pages 20 and 21's row brightness by tone: the current grade, another, one still at 0:00 or 0 m
    // (under the half a figure rounds up from). The tone is also
    // the number of levels down on MIP (Draw.dimmed).
    const GRADE_TONE = [1.0, 0.85, 0.4] as Array<Float>;

    function gradeTone(current as Boolean, v as Float) as Number {
        return current ? 0 : (v < 0.5 ? 2 : 1);
    }

    // ---------------------------------------------------------------- page 37: ahead

    // Page 37's place in the cache, its title's size and gap to the first row's digits, the rows'
    // pitch, the unit's gap after the ascent (4 px at 416), the dim grey of "m" and "in" (the mock's
    // #7f8a8a), and a row with nothing left ahead at 0.35 (the mock), two levels down on MIP, as page
    // 20's rows at 0:00 (Draw.dimmed).
    const AHEAD_KEY = 5;
    const AHEAD_TITLE = F40;
    const AHEAD_TITLE_GAP = 0.067308;
    const AHEAD_PITCH = 1.3;
    const AHEAD_UNIT_GAP = 0.009615;
    const DIM = 0x7f8a8a;
    const AHEAD_DIM = 0.35;
    const AHEAD_DIM_STEPS = 2;
    // The columns' gaps: 14 px at 416, narrowed 2 at a time down to 6 (#109; owner, 2026-11-25).
    const AHEAD_GAP = 0.033654;
    const AHEAD_GAP_MIN = 0.014423;
    const AHEAD_GAP_STEP = 0.004808;
    // The size is chosen in Barlow Condensed (owner, 2026-11-25, #109: page 37 keeps the size it has
    // there), which the watch does not carry: its widths are Semi Condensed's times the ratio of the
    // two faces' advances, measured in the mock's browser at 52 and 40 px: the digits 0.937, the colon
    // 0.829, the unit 0.890, "AHEAD" 0.844, the Bold grades 0.88; "in" is Semi Condensed in the mock
    // either way.
    const C_DIGIT = 0.937;
    const C_COLON = 0.829;
    const C_UNIT = 0.890;
    const C_TITLE = 0.844;
    const C_BOLD = 0.88;

    // The rows: the three hardest grades the ferrata has, hardest first (owner, 2026-11-22: no fixed
    // cutoff, the third hardest is the cutoff), fewer on a ferrata with fewer; a walk and a rest never.
    // The ferrata's whichever part is in use, so the approach shows the rows of the head.
    function hardest() as Array<Number> {
        var out = [] as Array<Number>;
        for (var g = 12; g > 0 && out.size() < 3; g--) { if (Climb.FERRATA_HAS[g]) { out.add(g); } }
        return out;
    }

    // What is left ahead in each grade, by grade: [the height still to gain, in feet (ft) or metres;
    // the guidebook's minutes still to go at the climber's pace]. The ferrata's whole, less what
    // pages 20 and 21 count done (spent, gained: the sections done and the current one up to the
    // place); on the approach (#90) the whole ferrata, as at the head.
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
    function aheadDone(up as Float, min as Float) as Boolean {
        return up < 0.5 && min < 0.5;
    }

    // Page 37's table at size f with gaps gap, for the rows hard, in the unit shown (ft) and with
    // times past ten hours (long), in Semi Condensed or (condensed) Condensed's widths: [f, gap, the
    // ascent's column (as many digits as the most the ferrata climbs in one of the rows' grades, and
    // the unit), the time's (h:mm, or hh:mm), the grades' (the widest name), the width, the pitch, the
    // title's baseline, the first row's, 1 if the table and the title keep 6 % of the width clear of
    // the edge]. Digits are tabular: one digit's width stands for each. The rows are centred on the
    // screen by their digits' height, the title above them.
    function aheadTable(d as Draw, hard as Array<Number>, f as Float, gap as Float, ft as Boolean, long as Boolean,
            condensed as Boolean) as Array<Float> {
        var font = d.semi(f), uf = d.semi(F32), gfont = d.bold(boldAtMost(f)), n = hard.size();
        var kd = condensed ? C_DIGIT : 1.0, kc = condensed ? C_COLON : 1.0, ku = condensed ? C_UNIT : 1.0;
        var kt = condensed ? C_TITLE : 1.0, kb = condensed ? C_BOLD : 1.0;
        var up = 1.0;
        for (var k = 0; k < n; k++) {
            var u = Climb.FERRATA_UP[hard[k]] * (ft ? FEET : 1.0);
            if (u > up) { up = u; }
        }
        var digit = d.width(font, "0") * kd;
        var c1 = int(up).length() * digit + AHEAD_UNIT_GAP + d.width(uf, ft ? "ft" : "m") * ku;
        var c2 = (long ? 4 : 3) * digit + d.width(font, ":") * kc, c4 = 0.0;
        for (var k = 0; k < n; k++) {
            var nw = d.width(gfont, Widgets.BOX_NAME[hard[k]]) * kb;
            if (nw > c4) { c4 = nw; }
        }
        var w = c1 + gap + c2 + gap + d.width(uf, "in") + gap + c4, p = d.whole(f * AHEAD_PITCH);
        var yr = 0.5 - (n > 0 ? n - 1 : 0) * p / 2 + CAP * f / 2, yt = yr - CAP * f - AHEAD_TITLE_GAP;
        var tw = d.width(d.semi(AHEAD_TITLE), "AHEAD") * kt;
        var ok = fits([0.5 - w / 2, yr - CAP * f, 0.5 + w / 2, yr + (n > 0 ? n - 1 : 0) * p] as Array<Float>, FIT_R)
            && fits([0.5 - tw / 2, yt - CAP * AHEAD_TITLE, 0.5 + tw / 2, yt] as Array<Float>, FIT_R);
        return [f, gap, c1, c2, c4, w, p, yt, yr, ok ? 1.0 : 0.0] as Array<Float>;
    }

    // Whether a row's time ahead is ten hours or more (hh:mm, a digit wider).
    function longAhead(st as Climb.State, hard as Array<Number>) as Boolean {
        var min = aheadIn(st, false)[1];
        for (var k = 0; k < hard.size(); k++) { if (min[hard[k]] >= 599.5) { return true; } }
        return false;
    }

    // Page 37's layout, once per part (again once when a row's time passes ten hours, then kept for the
    // part, as page 20's), in the unit the watch shows (Widgets.feet), again should it change:
    // aheadTable's, with [1 past ten hours, 1 in feet] after it. The size the mock's: 52, or 40 where
    // the table at 52 would not fit in Barlow Condensed with 14 px gaps (owner, 2026-11-25, #109);
    // drawn in Semi Condensed, the gaps narrowing from 14 px at 416 to 6, 2 at a time, until it fits.
    // On a screen where it does not at 6, the size goes down the table until it does (the smallest if
    // none does): not the mock's case at 416. Laid out from the ferrata's own sums, whichever part is
    // in use, so the approach's layout is the head's.
    function aheadLayout(d as Draw, st as Climb.State) as Array<Float> {
        return aheadLayoutIn(d, st, Widgets.feet());
    }

    function aheadLayoutIn(d as Draw, st as Climb.State, ft as Boolean) as Array<Float> {
        var L = cache[AHEAD_KEY];
        if (L != null && (L[11] > 0.5) != ft) { L = null; }
        if (L != null && L[10] > 0.5) { return L; }
        var hard = hardest(), long = longAhead(st, hard);
        if (L != null && !long) { return L; }
        var size = aheadTable(d, hard, F52, AHEAD_GAP, ft, long, true)[9] > 0.5 ? F52 : F40, gap = AHEAD_GAP;
        var T = aheadTable(d, hard, size, gap, ft, long, false);
        while (T[9] < 0.5 && gap > AHEAD_GAP_MIN + 0.0001) {
            gap -= AHEAD_GAP_STEP;
            T = aheadTable(d, hard, size, gap, ft, long, false);
        }
        for (var i = 1; T[9] < 0.5 && sizeBelow(size, i) > 0; i++) {
            T = aheadTable(d, hard, sizeBelow(size, i), gap, ft, long, false);
        }
        T.add(long ? 1.0 : 0.0);
        T.add(ft ? 1.0 : 0.0);
        cache[AHEAD_KEY] = T;
        return T;
    }

    // Page 37: AHEAD, and a row for each of the ferrata's three hardest grades, "{ascent} m  {time} in
    // {grade}": the height still to gain in it and the time still to go (the stopwatch's: at the
    // climber's pace), white, right-aligned in their columns; "m" (or "ft") and "in" dim, "in" centred
    // in its column; the grade Bold in its colour, left-aligned. A grade with nothing left ahead is
    // dimmed, its row kept. On the approach the whole ferrata is ahead, as at the head: no approach
    // row and no head line (#90; owner, 2026-11-25).
    function ahead(d as Draw, st as Climb.State) as Void {
        var L = aheadLayout(d, st), ft = L[11] > 0.5, v = aheadIn(st, ft), hard = hardest();
        var fs = L[0], gap = L[1], font = d.semi(fs), gfont = d.bold(boldAtMost(fs)), uf = d.semi(F32);
        var unit = ft ? "ft" : "m", uw = d.width(uf, unit), inW = d.width(uf, "in"), pitch = L[6];
        var x1 = 0.5 - d.half(L[5]) + L[2], x2 = x1 + gap + L[3], x3 = x2 + gap + inW / 2, x4 = x2 + gap + inW + gap;
        d.textBase(0.5, L[7], d.semi(AHEAD_TITLE), "AHEAD", d.dimmed(WHITE, 1.0, 0), Graphics.TEXT_JUSTIFY_CENTER);
        for (var k = 0; k < hard.size(); k++) {
            var g = hard[k], up = v[0][g], min = v[1][g], y = L[8] + k * pitch;
            var done = aheadDone(up, min), op = done ? AHEAD_DIM : 1.0, steps = done ? AHEAD_DIM_STEPS : 0;
            right(d, x1, y, uf, unit, d.dimmed(DIM, op, steps));
            right(d, x1 - uw - AHEAD_UNIT_GAP, y, font, int(up), d.dimmed(WHITE, op, steps));
            right(d, x2, y, font, hmm(min), d.dimmed(WHITE, op, steps));
            d.textBase(x3, y, uf, "in", d.dimmed(DIM, op, steps), Graphics.TEXT_JUSTIFY_CENTER);
            left(d, x4, y, gfont, Widgets.BOX_NAME[g], d.dimmed(d.grade(g, false), op, steps));
        }
    }
}
