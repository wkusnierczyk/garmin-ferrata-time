using Toybox.Graphics;
using Toybox.Math;

import Toybox.Lang;

// The climb flow's screens as the revised flow mock draws them (#121; F0 to F26), in shares of the
// screen's width: the route list (#141), the ready screen, the approach, the menus (in the watch's
// standard menu's look, #320), the altitude entry, a point's details, the summary, the CALIBRATED
// confirmation and the toasts; the pause symbol at the top of every paused screen. Sizes are the mock's, each at the size
// table's nearest (FontSizes); text that does not fit its room is drawn in a smaller size, as the mock
// shrinks it. Nothing here grows with the route, and text is measured once (widths, below).
module FlowDraw {

    const CENTRE = Graphics.TEXT_JUSTIFY_CENTER;
    const LEFT = Graphics.TEXT_JUSTIFY_LEFT;
    const RIGHT = Graphics.TEXT_JUSTIFY_RIGHT;

    // Every screen's title as F1's (owner, 2026-11-26): centred at 0.19 of the height, 0.087 of the
    // width, bold, narrowed to fit the round screen there.
    const TITLE_Y = 0.19;
    const TITLE = 0.087;

    // Draws the flow's screen when it has one, and the toast over it; false when the pages have the
    // screen.
    function draw(d as Draw, f as FlowMenus) as Boolean {
        var drew = screen(d, f);
        if (drew) { toast(d, f); }
        return drew;
    }

    // The flow's screen, under the pause symbol while paused, but not the toast: the view draws the
    // page dots over the approach's screen (F4, #244) between the two, as over the pages. A screen
    // added here over the approach's must be added to onApproachScreen too, or the dots show through it.
    function screen(d as Draw, f as FlowMenus) as Boolean {
        var drew = true;
        var dt = f.detail, e = f.entry, m = f.menu;
        if (dt != null) {
            d.clear();
            detail(d, f, dt);
        } else if (e != null) {
            d.clear();
            entry(d, f, e);
        } else if (m != null) {
            d.clear();
            if (m.id == :summary) { summary(d, f, m); } else { menu(d, m); }
        } else if (voice(d, f)) {
            // Voice mode's screen over the pages (#232).
        } else if (f.phase() == Tracker.IDLE) {
            d.clear();
            ready(d, f);
        } else if (f.onApproach() && f.approachShown) {
            d.clear();
            approach(d, f);
        } else {
            drew = false;
        }
        if (drew && banded(f)) { band(d); }
        var c = f.calibrated;
        if (c != null) {
            d.clear();
            calibrated(d, f, c);
            drew = true;
        }
        return drew;
    }

    // Whether the approach's own screen (F4) is what screen draws: no menu, entry, point's details or
    // CALIBRATED over it. Mirrors screen's branches: keep the two in step.
    function onApproachScreen(f as FlowMenus) as Boolean {
        if (f.detail != null || f.entry != null || f.menu != null || f.calibrated != null || f.voiceUp()) { return false; }
        // onApproach is a climb started, so never the ready screen (IDLE).
        return f.onApproach() && f.approachShown;
    }

    // The toast, if one shows, over the screen shaded: SAVED, DISCARDED or NOT SAVED over the flow's;
    // Auto Pause's AUTO PAUSED or RESUMED (#218) over whatever is on the screen, the pages too, which
    // the view draws first (draw then leaves the screen to them).
    function toast(d as Draw, f as FlowMenus) as Void {
        var t = f.toast;
        if (t == null) { return; }
        d.shade(0, 0, 1, 1, 0, 0xd9);
        d.textCapCentre(0.5, 0.5, font(d, true, size(true, 0.1)), t, f.toastColour);
    }

    // Whether the screen has the pause symbol at the top: every paused screen (the view draws it over
    // the pages) but the pause menu on its first row, whose title it is there (#320: further down the
    // title has scrolled away), and voice mode's, which draw their own mark there.
    function banded(f as FlowMenus) as Boolean {
        if (!f.feed.paused() || f.voiceUp()) { return false; }
        var m = f.menu;
        return !onPauseMenu(f) || (m != null && m.sel > 0);
    }

    // Whether the pause menu itself is on the screen. (One test a line: the type checker, as in
    // FlowMenus.onScreen.)
    function onPauseMenu(f as FlowMenus) as Boolean {
        if (f.detail != null) { return false; }
        if (f.entry != null) { return false; }
        var m = f.menu;
        return m != null && m.id == :paused;
    }

    // ---------------------------------------------------------------- the screens

    // F1: the route's name, then its path, ascent and guidebook time after their symbols, and a thin
    // green arc by Start.
    function ready(d as Draw, f as FlowMenus) as Void {
        title(d, f.feed.route.name.toUpper(), Flow.WHITE);
        symbolRows(d, readyRows(f, f.feet()), 0.4);
        Symbols.startArc(d, Widgets.GREEN);
    }

    // F1's rows in feet or metres (#144), each laid out as wide as in either unit.
    function readyRows(f as FlowMenus, ft as Boolean) as Array<SymRow> {
        var v = f.figures(ft), o = f.figures(!ft);
        return [new SymRow(:path, v[0], Flow.unit(ft)).inOther(o[0], Flow.unit(!ft)),
            new SymRow(:ascent, v[1], Flow.unit(ft)).inOther(o[1], Flow.unit(!ft)),
            new SymRow(:watch, v[2], "")] as Array<SymRow>;
    }

    // F4, F20: on the approach, the distance and the time left to the head (from GPS where it can,
    // Tracker.toHead, #113), then "to HEAD", HEAD green at the values' left and "to" right-aligned with
    // the symbols; the two values at F26's place.
    function approach(d as Draw, f as FlowMenus) as Void {
        var h = f.feed.tracker.toHead(), left = h[0], minutes = h[1];
        title(d, "APPROACH", Flow.WHITE);
        var to = new SymRow(null, "HEAD", "");
        to.colour = Widgets.GREEN;
        to.bold = true;
        to.word = "to";
        to.share = 0.065 * GROW;
        var ft = f.feet(), far = Flow.toHead(left, ft), other = Flow.toHead(left, !ft);
        symbolRows(d, [new SymRow(:path, far[0], far[1]).inOther(other[0], other[1]),
            new SymRow(:watch, Flow.hours(Math.round(minutes > 0 ? minutes : 0).toNumber()), ""), to] as Array<SymRow>, 0.44);
    }

    // A menu (#320; the mock-up mocks/menus, its new look, sized as the watch's standard menu, Menu2,
    // draws one): its rows (rows), the selected one in the middle, and its title as the row above the
    // first, in the menu font's smaller size, so that it scrolls away with the rows above the selected
    // one, as Menu2's does (the pause menu's title is the pause symbol).
    function menu(d as Draw, m as FlowMenu) as Void {
        var ty = 0.5 - (m.sel + 1) * ROW_H;
        if (ty > 0) {
            var id = m.id;
            if (id == :paused) {
                Symbols.pause(d, 0.5, ty, 0.055);
            } else if (id == :head) {
                menuTitle(d, [["HEAD", Widgets.GREEN], ["?", Flow.GREY]], ty);
            } else if (id == :confirm) {
                menuTitle(d, [["DISCARD", Flow.WHITE], ["?", Flow.GREY]], ty);
            } else if (id == :resume) {
                menuTitle(d, [["RESUME CLIMB", Flow.WHITE], ["?", Flow.GREY]], ty);
            } else if (id == :landmarks) {
                menuTitle(d, [["at ", Flow.GREY], ["LANDMARK", Flow.WHITE]], ty);
            } else if (id == :routes) {
                menuTitle(d, [["ROUTES", Flow.WHITE]], ty);
            } else if (id == :ask) {
                menuTitle(d, [["ASK", Flow.WHITE]], ty);
            } else {
                menuTitle(d, [[id == :start ? "START" : (id == :end ? "END" : "CALIBRATE"), Flow.WHITE],
                    [" at", Flow.GREY]], ty);
            }
        }
        rows(d, m, 0.5, true);
    }

    // The menus' sizes and places (#320), as Menu2 draws them in the simulator's device definitions
    // (simulator.json, layouts.menu2; measured on the epix Pro 47 mm, the fenix 7X and the fenix 7S):
    // the labels in the watch's own fonts, the menu font (small) for every row, selected or not, and
    // its smaller one (tiny) for the second lines and the title; a row a third of the screen tall,
    // ROW_H (131 of 416 px, 87 of 280, 80 of 240), the selected one centred on the screen; the labels'
    // left edge, ROW_X (36 of 416, 22 of 280, 20 of 240), a label with a second line SUB_UP above the
    // row's middle and the second line SUB_DOWN below it; the white bar at the selected row's left,
    // BAR_X, BAR_W and BAR_H (25 to 29 by 91 of 416, 14 to 17 by 60 of 280). No rules between rows.
    // The scroll arc's radius, the degrees it spans by three o'clock, and its pen.
    const LABEL_FONT = Graphics.FONT_SMALL;
    const SUB_FONT = Graphics.FONT_TINY;
    const ROW_H = 0.315;
    const ROW_X = 0.085;
    const SUB_UP = 0.064;
    const SUB_DOWN = 0.065;
    const BAR_X = 0.06;
    const BAR_W = 0.01;
    const BAR_H = 0.215;
    const SCROLL_R = 0.472;
    const SCROLL_SPAN = 50.0;
    const SCROLL_PEN = 0.012;

    // Voice mode's screen (#232, AskDraw), when one is up: Premium's; none in Lite.
    (:premium)
    function voice(d as Draw, f as FlowMenus) as Boolean {
        if (!Ask.up()) { return false; }
        d.clear();
        AskDraw.draw(d);
        return true;
    }

    (:lite)
    function voice(d as Draw, f as FlowMenus) as Boolean { return false; }

    // A menu's rows (#320, the owner's picks on the mock-up, sized as Menu2's): the selected one's middle
    // at fy, a white bar at its left, its label left-aligned in the row's colour; every other row white,
    // in the same font, ROW_H apart (only the selected one when beside is false: the summary's, whose
    // figures take the room above). A second line, Lite's Premium tag (#255, #295) or the row's own, grey
    // under the label, which rises to make room. A scroll arc on the right, the selected row's part of
    // it white. No pill, no rule and no row filled, Discard as any other. A label too wide for its room
    // is cut with an ellipsis, once (label).
    function rows(d as Draw, m as FlowMenu, fy as Float, beside as Boolean) as Void {
        var lf = LABEL_FONT, sf = SUB_FONT;
        for (var r = -1; r <= 1; r++) {
            if (r != 0 && !beside) { continue; }
            var i = m.sel + r;
            if (i < 0 || i >= m.items.size()) { continue; }
            var it = m.items[i], tag = it.premium ? "Premium" : it.sub;
            // Every row's label from the same left edge, as Menu2's (#320), the round screen cutting a
            // low row's first letter as it does there.
            var y = fy + r * ROW_H, ly = tag != null ? y - SUB_UP : y, x = ROW_X;
            // The selected row's bar, at BAR_X, or off the bezel where the row is low (the summary's),
            // the label then after it.
            var bx = edge(y + BAR_H / 2) + 0.01;
            if (r == 0 && bx > BAR_X) { x = bx + BAR_W + 0.015; }
            // Voice mode's rows (#232): the microphone after the selected label, in the row's colour.
            var mic = r == 0 && (it.id == :speak || it.id == :askChoice);
            var str = label(d, it, r, 1 - edge(ly) - 0.07 - x - (mic ? 0.07 : 0.0));
            if (r == 0) { d.roundRect(bx > BAR_X ? bx : BAR_X, y - BAR_H / 2, BAR_W, BAR_H, BAR_W / 2, Flow.WHITE); }
            d.textCapMiddle(x, ly, lf, str, r == 0 ? it.colour : Flow.WHITE, LEFT);
            // The microphone as tall as the label's capitals.
            if (mic) {
                var k = d.capHeight(lf) / 1.15;
                Symbols.mic(d, x + d.width(lf, str) + k, ly + 0.12 * k, k, it.colour);
            }
            if (tag != null) { d.textCapMiddle(x, y + SUB_DOWN, sf, tag, Flow.GREY, LEFT); }
        }
        scroll(d, m.sel, m.items.size());
    }

    // The scroll arc by three o'clock: SCROLL_SPAN degrees, dim, cut into a part per row, the selected
    // row's white (the first at the top), a little short of its ends, and never under 2 degrees, the
    // watch drawing arcs in whole degrees (Draw.arc).
    function scroll(d as Draw, sel as Number, n as Number) as Void {
        if (n == 0) { return; }
        d.arc(SCROLL_R, SCROLL_SPAN / 2, -SCROLL_SPAN / 2, Flow.DIM, SCROLL_PEN);
        var part = scrollPart(sel, n);
        d.arc(SCROLL_R, part[0], part[1], Flow.WHITE, SCROLL_PEN);
    }

    // The selected row's part of the arc, [from, to] in degrees (counter-clockwise from three o'clock),
    // from above.
    function scrollPart(sel as Number, n as Number) as [Float, Float] {
        var seg = SCROLL_SPAN / n, a0 = SCROLL_SPAN / 2 - seg * (sel + 1), hi = a0 + seg - 0.8, lo = a0 + 0.8;
        if (hi - lo < 2) {
            var mid = a0 + seg / 2;
            hi = mid + 1;
            lo = mid - 1;
        }
        return [hi, lo];
    }

    // The round screen's left edge at height y.
    function edge(y as Float) as Float {
        return 0.5 - chord(y) / 2;
    }

    // F3, F10: "at ALTITUDE", going on from START at and CALIBRATE at; the altitude alone in the middle,
    // in the entry's unit; beside Up and Down the step each makes (to the next 10 m or 50 ft mark, then
    // 10 m or 50 ft); a green check by Start, a red cross by Back.
    function entry(d as Draw, f as FlowMenus, e as FlowEntry) as Void {
        titleParts(d, [["at ", Flow.GREY, false], ["ALTITUDE", Flow.WHITE, true]]);
        bigAltitude(d, f, e.value, Flow.unit(e.ft), 0.5);
        var steps = Flow.steps(e.value, e.range, e.ft), big = font(d, true, size(true, STEP_SIZE));
        var up = Flow.altUp(e.value, e.range, e.ft) != e.value, down = Flow.altDown(e.value, e.range, e.ft) != e.value;
        d.textCapMiddle(STEP_X, 0.5, big, steps[0], up ? Flow.WHITE : Flow.DIM, LEFT);
        d.textCapMiddle(0.12, 0.72, big, steps[1], down ? Flow.WHITE : Flow.DIM, LEFT);
        Symbols.check(d, Widgets.GREEN);
        Symbols.cross(d, Widgets.RED);
    }

    // F18, F24, F25, F26: a point's details. Titled by its type, a grey "at" then the type in its colour
    // (a name might not fit), a landmark's or an exit's own name under it; HERE keeps its plain title.
    // Then its altitude after the peak, and how far it is after the path (here: how far along the
    // route), the first at 0.44 of the height; the check by Start, the cross by Back.
    function detail(d as Draw, f as FlowMenus, dt as FlowDetail) as Void {
        var r = f.feed.route, p = dt.point;
        if (p < 0) {
            title(d, "HERE", Flow.WHITE);
        } else {
            var pt = r.points[p], kind = pt["kind"] as String;
            titleParts(d, [["at ", Flow.GREY, false], [Flow.word(pt), Flow.colour(pt), true]]);
            if (kind.equals("landmark") || kind.equals("exit")) {
                var k = size(true, 0.055), shown = dt.shown;
                if (shown == null) {
                    shown = cut(d, font(d, true, k), (r.points[p]["name"] as String).toUpper(), chord(0.28) * 0.8);
                    dt.shown = shown;
                }
                d.textCapCentre(0.5, 0.28, font(d, true, k), shown, Flow.WHITE);
            }
        }
        symbolRows(d, detailRows(f, dt, f.feet()), 0.44);
        Symbols.check(d, Widgets.GREEN);
        Symbols.cross(d, Widgets.RED);
    }

    // The details' rows in feet or metres (#144), each laid out as wide as in either unit: the altitude,
    // and how far the point is (here: how far along the route).
    function detailRows(f as FlowMenus, dt as FlowDetail, ft as Boolean) as Array<SymRow> {
        var alt = dt.alt.toFloat();
        var rows = [new SymRow(:peak, Flow.inUnit(alt, ft).format("%d"), Flow.unit(ft))
            .inOther(Flow.inUnit(alt, !ft).format("%d"), Flow.unit(!ft))] as Array<SymRow>;
        if (dt.point < 0) {
            rows.add(new SymRow(:path, Flow.inUnit(dt.d, ft).format("%d"), Flow.unit(ft) + " along")
                .inOther(Flow.inUnit(dt.d, !ft).format("%d"), Flow.unit(!ft) + " along"));
        } else {
            var how = Flow.ahead(dt.at, dt.d, ft), other = Flow.ahead(dt.at, dt.d, !ft);
            rows.add(new SymRow(:path, how[0], how[1]).inOther(other[0], other[1]));
        }
        return rows;
    }

    // F14: the route's name, as a menu's title (#320); one line of three figures, each after its symbol
    // (the height climbed, the activity's time, the drift), in feet or metres, units grey on the
    // baseline; a rule; then the selected one of Save, Resume and Discard (SUMMARY_Y).
    function summary(d as Draw, f as FlowMenus, m as FlowMenu) as Void {
        var t = f.feed.tracker, ft = f.feet();
        menuTitle(d, [[f.feed.route.name.toUpper(), Flow.WHITE]], SUMMARY_TITLE_Y);
        var line = m.line;
        if (line == null || line.ft != ft) {
            var climbed = Climb.FERRATA ? t.state().climbed() : 0;
            line = summaryLine(d, Flow.summary(climbed, t.activeS, t.drift(), ft));
            line.ft = ft;
            m.line = line;
        }
        var syms = [:ascent, :watch, :drift] as Array<Symbol>;
        var fs = line.fs, sym = fs * 0.87, sg = fs * SG, ig = fs * IG, ug = fs * UG;
        var x = 0.5 - line.total / 2, base = LINE_Y + d.capHeight(font(d, false, line.vk)) / 2;
        for (var i = 0; i < 3; i++) {
            Symbols.row(d, syms[i], x + sym / 2, LINE_Y, sym);
            var vx = x + sym + sg;
            d.textBase(vx, base, font(d, false, line.vk), line.values[i], Flow.WHITE, LEFT);
            if (line.units[i].length() > 0) {
                d.textBase(vx + line.vw[i] + ug, base, font(d, false, line.uk), line.units[i], Flow.GREY, LEFT);
            }
            x += line.w[i] + ig;
        }
        d.line(0.18, LINE_Y + 0.11, 0.82, LINE_Y + 0.11, 0x333333, 0.0036);
        rows(d, m, SUMMARY_Y, false);
    }

    // The summary's row: the selected one alone (#320; a Menu2 row's height would put the one above on
    // the figures and the one below off the screen), its middle under the rule; the scroll arc says
    // which of the three it is.
    const SUMMARY_Y = 0.69;
    // Its title, the route's name, as a menu's, above the figures.
    const SUMMARY_TITLE_Y = 0.17;

    // The summary's line (owner, 2026-11-26): its middle at LINE_Y, the figures at 0.085 of the width,
    // the symbols 0.87 of them, the units 0.616, the gaps after a symbol, between the items and before a
    // unit 0.013, 0.045 and 0.007 at that size, in proportion to it at another.
    // Not the mock-up's 0.27 (#320): the round screen is narrower there, and the mock's own example
    // (841 m, 5:17, +19 m) would no longer fit at the size the owner approved.
    const LINE_Y = 0.34;
    const LINE = 0.085;
    const SG = 0.013 / 0.085;
    const IG = 0.045 / 0.085;
    const UG = 0.007 / 0.085;
    // The room a line may take: this share of the round screen's width at its glyphs' top and bottom,
    // enough to keep them off the edge (Codex on #124: a long climb's figures ran off the screen; the
    // owner approved the mock's size for a typical climb, which 0.95 keeps).
    const LINE_MARGIN = 0.95;

    // The line laid out: the largest SemiBold from the mock's size down whose whole block (symbols,
    // values, units and gaps, all at that size) fits its room, or the smallest; shown is the figures
    // and their units (Flow.summary), in the unit the watch shows. In that unit alone, not the wider
    // of the two (#144): feet would take the owner's metric line below the mock's size.
    // Measured as it goes, so done once, when the summary opens.
    function summaryLine(d as Draw, shown as Array<Array<String> >) as SummaryLine {
        var line = new SummaryLine(shown[0], shown[1]);
        for (var k = size(false, LINE); k >= 0; k--) {
            layLine(d, line, k);
            if (line.total <= lineRoom(d, line)) { break; }
        }
        return line;
    }

    function layLine(d as Draw, line as SummaryLine, k as Number) as Void {
        var fs = FontSizes.SEMI[k], uk = size(false, fs * 0.616);
        line.vk = k;
        line.uk = uk;
        line.fs = fs;
        line.total = 2 * fs * IG;
        for (var i = 0; i < 3; i++) {
            line.vw[i] = d.width(font(d, false, k), line.values[i]);
            line.w[i] = fs * 0.87 + fs * SG + line.vw[i]
                + (line.units[i].length() > 0 ? fs * UG + d.width(font(d, false, uk), line.units[i]) : 0.0);
            line.total += line.w[i];
        }
    }

    // The width a line may take: the narrower of the screen's widths at its top and bottom (the taller
    // of the symbols and the capitals), less the margin.
    function lineRoom(d as Draw, line as SummaryLine) as Float {
        var cap = d.capHeight(font(d, false, line.vk)), sym = line.fs * 0.87;
        var half = (cap > sym ? cap : sym) / 2;
        var top = chord(LINE_Y - half), bottom = chord(LINE_Y + half);
        return (top < bottom ? top : bottom) * LINE_MARGIN;
    }

    // F11: "CALIBRATED at", the altitude calibrated to large in the middle, and under it the point's
    // name in its colour when the calibration was at one. No mark by Back: it plainly goes back.
    function calibrated(d as Draw, f as FlowMenus, alt as Float) as Void {
        titleParts(d, [["CALIBRATED", Flow.WHITE, true], [" at", Flow.GREY, false]]);
        var ft = f.feet();
        bigAltitude(d, f, Flow.inUnit(alt, ft), Flow.unit(ft), 0.47);
        var p = f.calibratedPoint;
        if (p < 0) { return; }
        var pt = f.feed.route.points[p], name = f.calibratedName;
        if (name == null) {
            var k = shrink(d, 0.06, (pt["name"] as String).toUpper(), chord(0.66) * 0.8);
            name = k[1] as String;
            f.calibratedName = name;
            f.calibratedFont = k[0] as Number;
        }
        d.textCapCentre(0.5, 0.66, font(d, true, f.calibratedFont), name, Flow.colour(pt));
    }

    // Over the pages, the approach and the screens under the pause menu while paused: the pause symbol
    // at the top, on a black disk so it reads over a page (owner, 2026-11-26, in place of PAUSED). An
    // auto pause's too (#208): a pause, whatever started it (owner, 2026-12-03, Q89, #218, in place of
    // an outline round it); the buzz and AUTO PAUSED announce it (FlowMenus.announce).
    const PAUSE_Y = 0.085;
    const PAUSE_R = 0.045;

    function band(d as Draw) as Void {
        d.dot(0.5, PAUSE_Y, 0.055, Graphics.COLOR_BLACK);
        Symbols.pause(d, 0.5, PAUSE_Y, PAUSE_R);
    }

    // ---------------------------------------------------------------- the parts

    // A title in parts, each [text, colour, bold], together centred at F1's title place and size; the
    // whole narrowed, both weights a size down at a time, until it fits the round screen there.
    function titleParts(d as Draw, parts as Array<Array>) as Void {
        titleAt(d, parts, TITLE_Y, TITLE);
    }

    // A menu's title (#320), as Menu2's: in parts, each [text, colour], in the menu's smaller font
    // (SUB_FONT), centred at y, cut with an ellipsis where the round screen is too narrow there.
    function menuTitle(d as Draw, parts as Array<Array>, y as Float) as Void {
        var f = SUB_FONT, total = 0.0;
        for (var i = 0; i < parts.size(); i++) { total += d.width(f, parts[i][0] as String); }
        var max = chord(y) * 0.85, shown = [] as Array<String>;
        for (var i = 0; i < parts.size(); i++) { shown.add(parts[i][0] as String); }
        // Too wide: the longest part cut with an ellipsis to the room the others leave.
        if (total > max) {
            var k = 0;
            for (var i = 1; i < shown.size(); i++) { if (shown[i].length() > shown[k].length()) { k = i; } }
            var rest = total - d.width(f, shown[k]);
            shown[k] = cut(d, f, shown[k], max - rest);
            total = rest + d.width(f, shown[k]);
        }
        var x = 0.5 - total / 2;
        for (var i = 0; i < parts.size(); i++) {
            var str = shown[i];
            d.textCapMiddle(x, y, f, str, parts[i][1] as Number, LEFT);
            x += d.width(f, str);
        }
    }

    // A title in parts centred at y, its bold part at share's size or narrowed.
    function titleAt(d as Draw, parts as Array<Array>, y as Float, share as Float) as Void {
        var max = chord(y) * 0.85, b = size(true, share), s = semiAtMost(FontSizes.BOLD[b]), total = 0.0;
        while (true) {
            total = 0.0;
            for (var i = 0; i < parts.size(); i++) {
                var bold = parts[i][2] as Boolean;
                total += width(d, bold, bold ? b : s, parts[i][0] as String);
            }
            if (total <= max || b == 0) { break; }
            b--;
            s = semiAtMost(FontSizes.BOLD[b]);
        }
        var x = 0.5 - total / 2;
        for (var i = 0; i < parts.size(); i++) {
            var bold = parts[i][2] as Boolean, k = bold ? b : s, str = parts[i][0] as String;
            d.textCapMiddle(x, y, font(d, bold, k), str, parts[i][1] as Number, LEFT);
            x += width(d, bold, k, str);
        }
    }

    function title(d as Draw, text as String, colour as Number) as Void {
        titleParts(d, [[text, colour, true]]);
    }

    // Rows of a symbol and a value with its unit, as page 16 draws them: the values at page 16's and
    // 28's size, 0.125 of the width (52 px at 416; owner, 2026-11-26: 1.2 of the first 0.1, then the
    // pages' font), the symbols 0.87 of that, the units the table's 0.0769, grey, on the values'
    // baseline, rows 1.4 values apart; gaps and a word row's size GROW times the first design's. The
    // block is centred on its widest row, and its middle stays where the first design's 0.1 rows had
    // it, whose first row's middle was at y0. A row without a symbol is a word row: its value at the
    // values' left, its word grey and right-aligned with the symbols, 0.75 of a pitch under the row
    // before.
    const ROW = 0.125;
    const GROW = 1.25;

    function symbolRows(d as Draw, list as Array<SymRow>, y0 as Float) as Void {
        var sym = ROW * 0.87, gap = 0.023 * GROW, pitch = ROW * 1.4, ugap = 0.008 * GROW;
        var vk = size(false, ROW), uk = size(false, 0.0769), widest = rowsWidth(d, list);
        // The last row's offset from the first; the block scaled about its middle.
        var last = 0.0;
        for (var i = 1; i < list.size(); i++) { last += list[i].sym == null ? pitch * 0.75 : pitch; }
        var left = 0.5 - widest / 2, y = y0 + last / GROW / 2 - last / 2, half = d.capHeight(font(d, false, vk)) / 2;
        for (var i = 0; i < list.size(); i++) {
            var r = list[i], k = size(r.bold, r.share);
            if (i > 0) { y += r.sym == null ? pitch * 0.75 : pitch; }
            var vx = left + sym + gap, base = y + half;
            var s = r.sym;
            if (s != null) { Symbols.row(d, s, left + sym / 2, y, sym); }
            var word = r.word;
            if (word != null) { d.textBase(left + sym, base, font(d, false, uk), word, Flow.GREY, RIGHT); }
            d.textBase(vx, base, font(d, r.bold, k), r.value, r.colour, LEFT);
            if (r.unit.length() > 0) {
                d.textBase(vx + width(d, r.bold, k, r.value) + ugap, base, font(d, false, uk), r.unit, Flow.GREY, LEFT);
            }
        }
    }

    // The rows' block width: its widest row, each row as wide as in either unit (#144), so the block
    // stands where it would in the other.
    function rowsWidth(d as Draw, list as Array<SymRow>) as Float {
        var sym = ROW * 0.87, gap = 0.023 * GROW, ugap = 0.008 * GROW;
        var uk = size(false, 0.0769), widest = 0.0;
        for (var i = 0; i < list.size(); i++) {
            var r = list[i], k = size(r.bold, r.share), shown = [r.value, r.unit];
            var other = r.other;
            var forms = other != null ? [shown, other] : [shown];
            for (var j = 0; j < forms.size(); j++) {
                var v = forms[j][0] as String, u = forms[j][1] as String;
                var w = sym + gap + width(d, r.bold, k, v) + (u.length() > 0 ? ugap + width(d, false, uk, u) : 0.0);
                if (w > widest) { widest = w; }
            }
        }
        return widest;
    }

    // An altitude large (F3, F10, F11): the number 0.2 of the width, bold, white (the table's largest
    // bold, 0.1683), or smaller where the route's widest would not fit (bigSize), the number centred
    // across and its digits on cy; the unit, m or ft, right after it, grey, 0.07, on its baseline.
    function bigAltitude(d as Draw, f as FlowMenus, v as Number, unit as String, cy as Float) as Void {
        if (f.bigK < 0) { f.bigK = bigSize(d, f.range); }
        var vk = f.bigK, uk = size(false, BIG_UNIT), str = v.format("%d");
        // The number centred, its unit after it (owner, 2026-11-26), not the two together.
        var vw = width(d, true, vk, str);
        var vx = 0.5 - vw / 2, base = cy + d.capHeight(font(d, true, vk)) / 2;
        d.textBase(vx, base, font(d, true, vk), str, Flow.WHITE, LEFT);
        d.textBase(vx + vw + BIG_GAP, base, font(d, false, uk), unit, Flow.GREY, LEFT);
    }

    // The large altitude's sizes and gaps: the number's, its unit's, the gap between them; the steps'
    // size, at their left edge 0.06 of the width, and the least room between a step and the number.
    const BIG = 0.2;
    const BIG_UNIT = 0.07;
    const BIG_GAP = 0.01;
    const STEP_SIZE = 0.08;
    const STEP_X = 0.06;
    const STEP_ROOM = 0.02;

    // The large altitude's size (#144): the mock's, or the largest smaller one at which every altitude
    // the entry can show fits, in either unit: the route's range widened by Flow.OPEN_MARGIN (where the
    // entry may open), its ends in metres and in feet, clear of the widest step on their left (a first
    // press bringing such an altitude in, "+328" in feet) and with the unit inside the screen on their
    // right. Measured once (FlowMenus.bigK).
    function bigSize(d as Draw, range as [Number, Number]) as Number {
        for (var k = size(true, BIG); k > 0; k--) {
            if (bigFits(d, k, range)) { return k; }
        }
        return 0;
    }

    function bigFits(d as Draw, k as Number, range as [Number, Number]) as Boolean {
        var ends = [range[0] - Flow.OPEN_MARGIN, range[1] + Flow.OPEN_MARGIN] as Array<Number>;
        for (var i = 0; i < 4; i++) {
            var ft = i >= 2, far = Flow.inUnit(Flow.OPEN_MARGIN.toFloat(), ft).format("%d");
            var v = Flow.inUnit(ends[i % 2].toFloat(), ft).format("%d");
            if (!entryClear(d, k, v, Flow.unit(ft), "–" + far)) { return false; }
        }
        return true;
    }

    // Whether the entry's large altitude v, at size k with its unit, clears Up's step on its left and
    // keeps inside the screen on its right.
    function entryClear(d as Draw, k as Number, v as String, unit as String, step as String) as Boolean {
        var sk = size(true, STEP_SIZE), uk = size(false, BIG_UNIT), vw = width(d, true, k, v);
        var left = STEP_X + width(d, true, sk, step) + STEP_ROOM, right = 0.5 + chord(0.5) / 2 - 0.03;
        return 0.5 - vw / 2 >= left && 0.5 + vw / 2 + BIG_GAP + width(d, false, uk, unit) <= right;
    }

    // A name cut to max (a share of the width), with an ellipsis where it does not fit (F18's): measured
    // letter by letter, so done once, when the screen opens.
    function cut(d as Draw, f as Graphics.FontType, t as String, max as Float) as String {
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

    // A menu row's label, as written (#320: not in capitals), at row r from the selected one: in the menu
    // font, cut with an ellipsis to max, measured once and kept in the row (shown).
    function label(d as Draw, it as FlowItem, r as Number, max as Float) as String {
        var i = r + 2, shown = it.shown[i];
        if (shown == null) {
            shown = cut(d, LABEL_FONT, it.label, max);
            it.shown[i] = shown;
        }
        return shown;
    }

    // Bold text in max: at the size nearest share, or smaller down to 0.8 of it, then cut with an
    // ellipsis; [the size's index, the text]. Measured as it goes, so done once and kept.
    function shrink(d as Draw, share as Float, str as String, max as Float) as Array {
        var k = size(true, share), floor = size(true, share * 0.8);
        while (k > floor && width(d, true, k, str) > max) { k--; }
        return [k, cut(d, font(d, true, k), str, max)];
    }

    // ---------------------------------------------------------------- fonts and widths

    // The largest SemiBold no larger than share: a title's grey "at" beside its bold part.
    function semiAtMost(share as Float) as Number {
        var i = 0;
        for (var k = 0; k < FontSizes.SEMI.size(); k++) {
            if (FontSizes.SEMI[k] <= share + 0.0001) { i = k; }
        }
        return i;
    }

    // The size table's index nearest share, in a weight.
    function size(bold as Boolean, share as Float) as Number {
        return Fonts.nearest(share, bold ? FontSizes.BOLD : FontSizes.SEMI);
    }

    function font(d as Draw, bold as Boolean, k as Number) as Graphics.FontType {
        return bold ? d.bold(FontSizes.BOLD[k]) : d.semi(FontSizes.SEMI[k]);
    }

    // Text widths, measured once each and kept (a few dozen at most, then started again): a screen
    // measures its strings on its first frame, and later frames look them up.
    const KEPT = 48;
    var widths as Dictionary<String, Float> = {} as Dictionary<String, Float>;

    function width(d as Draw, bold as Boolean, k as Number, str as String) as Float {
        var key = (bold ? "b" : "s") + k.format("%d") + "~" + str;
        var w = widths[key];
        if (w == null) {
            if (widths.size() >= KEPT) { widths = {} as Dictionary<String, Float>; }
            w = d.width(font(d, bold, k), str);
            widths[key] = w;
        }
        return w;
    }

    // The width of the round screen at height y: text there must stay inside it.
    function chord(y as Float) as Float {
        var dy = y - 0.5;
        return 2 * Math.sqrt(0.25 - dy * dy).toFloat();
    }
}

// The summary's line of figures as laid out once (FlowDraw.summaryLine): the values and their units,
// whether in feet (#144), the SemiBold of the values and of the units, the values' size as a share,
// each value's and item's width, the total.
class SummaryLine {

    var values as Array<String>;
    var units as Array<String>;
    var ft as Boolean = false;
    var vk as Number = 0;
    var uk as Number = 0;
    var fs as Float = 0.0;
    var vw as Array<Float> = [0.0, 0.0, 0.0] as Array<Float>;
    var w as Array<Float> = [0.0, 0.0, 0.0] as Array<Float>;
    var total as Float = 0.0;

    function initialize(v as Array<String>, u as Array<String>) {
        values = v;
        units = u;
    }
}

// One of symbolRows' rows: its symbol (null for a word row), value and unit; the value's colour, weight
// and size; a word row's word; the value and unit in the other unit, measured, not drawn (#144).
class SymRow {

    var sym as Symbol?;
    var value as String;
    var unit as String;
    var colour as Number = Flow.WHITE;
    var bold as Boolean = false;
    var word as String? = null;
    var share as Float = FlowDraw.ROW;
    var other as [String, String]? = null;

    function initialize(s as Symbol?, v as String, u as String) {
        sym = s;
        value = v;
        unit = u;
    }

    // The row as it would read in the other unit, for its room.
    function inOther(v as String, u as String) as SymRow {
        other = [v, u];
        return self;
    }
}
