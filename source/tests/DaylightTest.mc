using Toybox.Graphics;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// Pages 24 and 25 (#71, design/page-24.md): now, the top and the destination in three rows, each with
// a daylight sign (Sun): a yellow sun in the day, an orange outlined sun at dusk (evening and morning),
// a blue moon at night; page 25 as durations from now. Without the route's destination (#83, not in
// 0.2.0) its row is dim; the tests set one to check the rest.
module DaylightTest {

    function at(d as Float, pace as Float) as Climb.State { return GradesTest.at(d, pace); }

    // The Daubenhorn's head at midsummer, the clock on CEST.
    const LAT = 46.39042;
    const LON = 7.61123;
    const OFF = 120.0;

    function june() as Number { return Sun.jdn(2026, 6, 21); }

    function name(k as Symbol?) as String {
        var ks = [:sun, :dusk, :moon] as Array<Symbol>, ns = ["sun", "dusk", "moon"] as Array<String>;
        for (var i = 0; i < ks.size(); i++) { if (ks[i] == k) { return ns[i]; } }
        return MarginTest.name(k);
    }

    // Page 24's rows (page 25's, intervals) at state st, at the Daubenhorn in June (or at no place), as
    // text, "{sign} {time} {daylight sign}" each.
    function rows(st as Climb.State, intervals as Boolean, placed as Boolean) as String {
        var t = Numbers.times(st), ph = Numbers.daylightPhases(t, placed ? [LAT, LON] as [Float, Float] : null, june(), OFF);
        var r = Numbers.daylightCells(PagesTest.draw(), t, ph, intervals), s = "";
        for (var i = 0; i < 3; i++) {
            s += (i > 0 ? ", " : "") + name(r[i][0] as Symbol) + " " + (r[i][2] as String) + " " + name(r[i][4] as Symbol);
        }
        return s;
    }

    // Pages 24 and 25 follow pages 22 and 23; pages 28 to 31 follow them (NextTest).
    (:test)
    function daylightPagesFollowPageTwentyThree(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.DAYLIGHT_PAGE, Pages.MARGIN_PAGE + 2, "page 24 after page 23");
        Test.assertEqualMessage(Pages.pageAt(Pages.DAYLIGHT_PAGE), 23, "page 24 at its place");
        Test.assertEqualMessage(Pages.pageAt(Pages.DAYLIGHT_PAGE + 1), 24, "page 25 after it");
        return true;
    }

    // An evening: now in the day, the top at dusk, the destination at night; a morning: now at night,
    // the top in the morning's dusk, the destination in the day; page 25 the same as durations; on the
    // approach now before the head and the forecasts after the rest of it.
    (:test)
    function eveningsAndMornings(logger as Logger) as Boolean {
        MarginTest.none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [40.0, 1400.0];
        // Started at 20:40: the top at 21:30 (sunset 21:25), the ride at 22:10 (civil dusk ends 22:04).
        var st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1240.0, 25);
        Test.assertEqualMessage(rows(st, false, true), "clock 20:40 sun, summit 21:30 dusk, cable 22:10 moon", "an evening");
        Test.assertEqualMessage(rows(st, true, true), "watch 0:00 sun, summit 0:50 dusk, cable 1:30 moon", "page 25");
        // Started at 4:15: civil dawn 4:57, sunrise 5:37.
        Numbers.destination = [60.0, 1400.0];
        st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 255.0, 25);
        Test.assertEqualMessage(rows(st, false, true), "clock 4:15 moon, summit 5:05 dusk, cable 6:05 sun", "a morning");
        // On the Daubenhorn's approach from 8:00: the top at 14:10, after the approach and the ferrata.
        MarginTest.none();
        Climb.use(GradesTest.daubenhorn(), :approach);
        Test.assertEqualMessage(rows(at(0.0, 1.0), false, true), "clock 8:00 sun, summit 14:10 sun, cable –:–– dusk", "the approach");
        Test.assertEqualMessage(rows(at(0.0, 1.0), true, true), "watch 0:00 sun, summit 6:10 sun, cable –:–– dusk", "page 25 on it");
        MarginTest.none();
        return true;
    }

    // The colours: the row signs green, yellow and the ride blue, the times white; the daylight signs
    // the owner's, a yellow sun, an orange outline, a blue moon. Without a destination its row dim
    // (#4a5050 the signs, #7f8a8a the dashes), and without a place every daylight sign a dim outline.
    (:test)
    function theColours(logger as Logger) as Boolean {
        MarginTest.none();
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [40.0, 1400.0];
        var d = PagesTest.draw(), st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1240.0, 25), t = Numbers.times(st);
        var r = Numbers.daylightCells(d, t, Numbers.daylightPhases(t, [LAT, LON] as [Float, Float], june(), OFF), false);
        var signs = [Widgets.GREEN, Widgets.WARNING, Widgets.REST] as Array<Number>;
        var days = [0xffd60a, 0xff8c1a, 0x3a86ff] as Array<Number>;
        for (var i = 0; i < 3; i++) {
            Test.assertEqualMessage(r[i][1] as Number, signs[i], "row " + i + "'s sign");
            Test.assertEqualMessage(r[i][3] as Number, Numbers.WHITE, "row " + i + "'s time white");
            Test.assertEqualMessage(r[i][5] as Number, days[i], "row " + i + "'s daylight sign");
        }
        Numbers.destination = null;
        r = Numbers.daylightCells(d, Numbers.times(st), Numbers.daylightPhases(Numbers.times(st), null, june(), OFF), false);
        Test.assertEqualMessage(r[2][1] as Number, 0x4a5050, "the ride dim");
        Test.assertEqualMessage(r[2][3] as Number, 0x7f8a8a, "its dashes dim");
        for (var i = 0; i < 3; i++) {
            Test.assertEqualMessage(r[i][4] as Symbol, :dusk, "row " + i + ": an outline without a place");
            Test.assertEqualMessage(r[i][5] as Number, 0x4a5050, "row " + i + ": dim");
        }
        MarginTest.none();
        return true;
    }

    // On MIP (#39) the daylight colours are the palette's (FFFF00, FFAA00, 0055FF), the dims 555555;
    // off MIP the owner's exactly.
    (:test)
    function theColoursOnMip(logger as Logger) as Boolean {
        var own = [0xffd60a, 0xff8c1a, 0x3a86ff] as Array<Number>, mip = [0xffff00, 0xffaa00, 0x0055ff] as Array<Number>;
        var d = PagesTest.draw();
        Palette.use(PaletteTest.mip());
        var got = [] as Array<Number>;
        for (var i = 0; i < 3; i++) { got.add(Palette.mapped(Numbers.DAY_COLOURS[i])); }
        var dim = d.dimmed(Pages.DIM, Numbers.NONE_DIM, 1);
        Palette.use({} as Dictionary);
        var off = [] as Array<Number>;
        for (var i = 0; i < 3; i++) { off.add(Palette.mapped(Numbers.DAY_COLOURS[i])); }
        PaletteTest.restore();
        for (var i = 0; i < 3; i++) {
            Test.assertEqualMessage(got[i], mip[i], "daylight " + i + " on MIP");
            Test.assertEqualMessage(off[i], own[i], "daylight " + i + " off MIP");
        }
        Test.assertEqualMessage(dim, 0x555555, "dim on MIP");
        return true;
    }

    // Pages 24 and 25 share one size, 52 px at 416, on every bundled part, with durations of ten hours
    // or more too: only page 25's time column widens.
    (:test)
    function bothPagesAtFiftyTwo(logger as Logger) as Boolean {
        var ps = GradesTest.parts();
        for (var p = 0; p < ps.size(); p++) {
            MarginTest.none();
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var t = Numbers.times(at(0.0, 1.0));
            Test.assertEqualMessage(Numbers.daylightLayout(t, false)[0], Numbers.F52, "part " + p + ": page 24 at 52");
            Test.assertEqualMessage(Numbers.daylightLayout(t, true)[0], Numbers.F52, "part " + p + ": page 25 at 52");
            Test.assertEqualMessage(Numbers.daylightLayout(t, false)[1].toNumber(), 2, "part " + p + ": page 24 hh:mm");
        }
        MarginTest.none();
        Climb.use(GradesTest.daubenhorn(), :approach);
        var L = Numbers.daylightLayout(Numbers.times(at(0.0, 1.7)), true);
        Test.assertEqualMessage(L[1].toNumber(), 2, "over ten hours to the top");
        Test.assertEqualMessage(L[0], Numbers.F52, "still 52");
        MarginTest.none();
        return true;
    }

    // What daylightPage draws for page 24 (page 25, intervals) at state st, recorded: everything 6 % of
    // the width clear of the edge (Numbers.FIT_R), to half a pixel; every time right-aligned at the
    // time's column and in its row's colour; the row signs left of the times in their colour (or black,
    // their cut-outs), the daylight signs right of them, centred on their column and within their box
    // (the rays' round ends a hair beyond), in their colour.
    // Returns what should hold still, by row: the time's right edge and baseline and the row sign's
    // centre across (the daylight sign's changes with its kind; its column is held by the check above).
    function drawn(d as NextTest.RecDraw, st as Climb.State, intervals as Boolean, where as String) as Array<Float> {
        var t = Numbers.times(st), day = Sun.baseDay(t[Numbers.T_NOW] as Float), off = Sun.offset();
        var want = Numbers.daylightCells(d, t, Numbers.daylightPhases(t, Numbers.sunPlace(st, day, off), day, off), intervals);
        d.reset();
        Numbers.daylightPage(d, st, intervals);
        var L = Numbers.cache[Numbers.DAYLIGHT_KEY + (intervals ? 1 : 0)] as Array<Float>;
        var G = Numbers.daylightGeometry(d, L, intervals), eps = 0.5 / d.w, fs = G[0];
        var vals = new Array<Array<Float>?>[3], signs = new Array<Array<Float>?>[3], days = new Array<Array<Float>?>[3];
        for (var i = 0; i < d.texts.size(); i++) {
            var b = d.texts[i], r = MarginTest.row([0.0, 0.0, 0.0, G[2], 0.0, 0.0, 0.0, 0.0, G[7]] as Array<Float>, b[3], 0.0);
            Test.assertMessage(NumbersTest.boxClear(d, b, Numbers.FIT_R), where + ": " + d.strs[i] + " clear of the edge");
            Test.assertMessage(b[2] <= G[4] + eps, where + ": " + d.strs[i] + " within the time's column");
            if (d.justs[i] == Graphics.TEXT_JUSTIFY_RIGHT && !d.strs[i].equals(":")) {
                Test.assertMessage((b[2] - G[4]).abs() <= eps, where + ": " + d.strs[i] + " at the column's right");
            }
            Test.assertEqualMessage(d.cols[i], want[r][3] as Number, where + ": " + d.strs[i] + "'s colour");
            vals[r] = vals[r] == null ? b : NextTest.union(vals[r] as Array<Float>, b);
        }
        for (var i = 0; i < d.shapes.size(); i++) {
            var s = d.shapes[i], sc = d.shapeCols[i];
            Test.assertMessage(NumbersTest.boxClear(d, s, Numbers.FIT_R), where + ": shape " + i + " clear of the edge");
            var r = MarginTest.row([0.0, 0.0, 0.0, G[2], 0.0, 0.0, 0.0, 0.0, G[7]] as Array<Float>, (s[1] + s[3]) / 2, Numbers.MARGIN_MID * fs);
            if ((s[0] + s[2]) / 2 > G[4]) {
                Test.assertEqualMessage(sc, want[r][5] as Number, where + ", row " + r + ": the daylight sign's colour");
                // Within its box but for the rays' round ends, 0.47 of it and half a stroke from the centre.
                var reach = G[6] * (0.47 + Symbols.DAY_PEN / 2) + eps;
                Test.assertMessage(s[0] >= G[5] - reach && s[2] <= G[5] + reach, where + ", row " + r + ": the daylight sign in its box");
                days[r] = days[r] == null ? s : NextTest.union(days[r] as Array<Float>, s);
            } else {
                Test.assertMessage(sc == (want[r][1] as Number) || sc == Graphics.COLOR_BLACK, where + ", row " + r + ": a sign's colour " + sc);
                signs[r] = signs[r] == null ? s : NextTest.union(signs[r] as Array<Float>, s);
            }
        }
        var pos = [] as Array<Float>;
        for (var r = 0; r < 3; r++) {
            var s = signs[r], v = vals[r], y = days[r];
            Test.assertMessage(s != null && v != null && y != null, where + ", row " + r + ": a sign, a time and a daylight sign");
            if (s == null || v == null || y == null) { continue; }
            Test.assertMessage(s[2] <= v[0] + eps, where + ", row " + r + ": the sign before its time");
            // The suns centred on their column; the crescent, which stands right of its box's centre, within
            // its box (checked above).
            if (want[r][4] != :moon) {
                Test.assertMessage(((y[0] + y[2]) / 2 - G[5]).abs() <= 2 * eps, where + ", row " + r + ": the daylight sign centred");
            }
            pos.addAll([v[2], v[3], (s[0] + s[2]) / 2] as Array<Float>);
        }
        return pos;
    }

    // On the demo's ferrata and the Daubenhorn's approach, pages 24 and 25, without a destination and
    // with one: what is drawn fits, keeps to its columns and is in its colours (drawn), and holds still
    // through the part but for page 25's column widening past ten hours.
    (:test, :noreplay)
    function pagesFitAndHoldStill(logger as Logger) as Boolean {
        var d = NextTest.recorder(), ps = [[RouteTest.demo(), :ferrata], [GradesTest.daubenhorn(), :approach]] as Array<Array>;
        for (var p = 0; p < ps.size(); p++) {
            for (var k = 0; k < 4; k++) {
                var intervals = k % 2 == 1, known = k >= 2, where = "part " + p + ", page " + (intervals ? 25 : 24) + (known ? ", known" : "");
                MarginTest.none();
                Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
                if (known) { Numbers.destination = [60.0, 1200.0]; }
                var sts = MarginTest.someStates(), first = null as Array<Float>?, was = -1.0;
                for (var s = 0; s < sts.size(); s++) {
                    var pos = drawn(d, sts[s], intervals, where + " at state " + s);
                    var L = Numbers.cache[Numbers.DAYLIGHT_KEY + (intervals ? 1 : 0)] as Array<Float>;
                    Test.assertEqualMessage(L[0], Numbers.F52, where + " at state " + s + ": at 52");
                    if (L[1] != was) { first = null; was = L[1]; }
                    if (first == null) { first = pos; }
                    for (var i = 0; i < pos.size() && i < first.size(); i++) {
                        Test.assertMessage((pos[i] - first[i]).abs() < 0.0001, where + " at state " + s + ": position " + i + " moved");
                    }
                }
            }
        }
        MarginTest.none();
        return true;
    }

    // A fixed evening drawn, its colours written out (not taken from the page's own functions): from
    // 20:40 on the dip at the Daubenhorn's head on 21 June 2026, CEST, the top at 21:30 (sunset 21:25),
    // the ride at 22:10 (civil dusk ends 22:04). Page 24: a green clock, a yellow summit, a blue cable
    // car; white times; a yellow filled sun (its disc 0.4 of the sign across), an orange outlined one
    // (its ring 0.49), a blue moon (neither). Page 25 without a destination: its row #4a5050 and
    // #7f8a8a, its daylight sign a #4a5050 outline.
    (:test)
    function aFixedEvening(logger as Logger) as Boolean {
        MarginTest.none();
        Palette.use({} as Dictionary);
        Climb.use(DescentTest.dipRoute(), :ferrata);
        Numbers.destination = [40.0, 1400.0];
        var d = NextTest.recorder(), st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 1240.0, 25);
        var ok = evening(d, st, false, ["20:40", "21:30", "22:10"] as Array<String>, [0xffffff, 0xffffff, 0xffffff] as Array<Number>,
            [0x3fd77f, 0xffd60a, 0x3a86ff] as Array<Number>, [0xffd60a, 0xff8c1a, 0x3a86ff] as Array<Number>, [0.4, 0.49, 0.0] as Array<Float>);
        Numbers.destination = null;
        ok = ok && evening(d, st, true, ["0:00", "0:50", "–:––"] as Array<String>, [0xffffff, 0xffffff, 0x7f8a8a] as Array<Number>,
            [0x3fd77f, 0xffd60a, 0x4a5050] as Array<Number>, [0xffd60a, 0xff8c1a, 0x4a5050] as Array<Number>, [0.4, 0.49, 0.49] as Array<Float>);
        PaletteTest.restore();
        MarginTest.none();
        return ok;
    }

    // Draws page 24 (page 25, intervals) at st on that evening and checks each row: its text, in
    // texts' colours, its sign's shapes in signs' colours (or black, the cut-outs), its daylight sign's
    // in days' colours, with a shape disc of that share of the sign across (0: none).
    function evening(d as NextTest.RecDraw, st as Climb.State, intervals as Boolean, texts as Array<String>,
            textCols as Array<Number>, signCols as Array<Number>, dayCols as Array<Number>, disc as Array<Float>) as Boolean {
        d.reset();
        Numbers.daylightPageAt(d, st, intervals, [LAT, LON] as [Float, Float], june(), OFF);
        var G = Numbers.daylightGeometry(d, Numbers.cache[Numbers.DAYLIGHT_KEY + (intervals ? 1 : 0)] as Array<Float>, intervals);
        var rowsOf = [0.0, 0.0, 0.0, G[2], 0.0, 0.0, 0.0, 0.0, G[7]] as Array<Float>, where = "page " + (intervals ? 25 : 24);
        var said = ["", "", ""] as Array<String>;
        for (var i = 0; i < d.texts.size(); i++) {
            var r = MarginTest.row(rowsOf, d.texts[i][3], 0.0);
            Test.assertEqualMessage(d.cols[i], textCols[r], where + ", row " + r + ": " + d.strs[i] + "'s colour");
            said[r] = said[r] + d.strs[i];
        }
        var found = [false, false, false] as Array<Boolean>;
        for (var i = 0; i < d.shapes.size(); i++) {
            var b = d.shapes[i], c = d.shapeCols[i], r = MarginTest.row(rowsOf, (b[1] + b[3]) / 2, Numbers.MARGIN_MID * G[0]);
            if ((b[0] + b[2]) / 2 > G[4]) {
                Test.assertEqualMessage(c, dayCols[r], where + ", row " + r + ": the daylight sign's colour");
                var w = (b[2] - b[0]) / G[6];
                if (disc[r] > 0 && (w - disc[r]).abs() < 0.03) { found[r] = true; }
                Test.assertMessage(disc[r] > 0 || w < 0.35, where + ", row " + r + ": no disc on the moon");
            } else {
                Test.assertMessage(c == signCols[r] || c == Graphics.COLOR_BLACK, where + ", row " + r + ": the sign's colour " + c);
            }
        }
        for (var r = 0; r < 3; r++) {
            // The dashes are drawn a character at a time: the colon, then the dashes.
            if (!texts[r].equals("–:––")) { Test.assertEqualMessage(said[r], texts[r], where + ", row " + r + "'s time"); }
            Test.assertEqualMessage(found[r], disc[r] > 0, where + ", row " + r + ": the sun's disc or ring");
        }
        return true;
    }

    // The climb's last fix is kept by the tracker, at every reading whatever screen is shown (Codex on
    // #200): a reading without one (the GPS lost, or its fix 30 s old) clears fix, not lastFix; the next
    // fix replaces it; a new climb, a new tracker, has none.
    (:test)
    function theLastFixIsKept(logger as Logger) as Boolean {
        var t = TrackerTest.climbing(0);
        Test.assertMessage(t.lastFix == null, "none before a fix");
        t.update(new Reading(1290.0, 46.0, 7.5, 60));
        t.update(new Reading(1290.0, null, null, 120));
        var f = t.lastFix;
        Test.assertMessage(t.fix == null, "the reading's fix gone");
        Test.assertMessage(f != null && f[0] == 46.0 && f[1] == 7.5, "the last one kept");
        t.update(new Reading(1290.0, 46.1, 7.6, 180));
        f = t.lastFix;
        Test.assertMessage(f != null && f[0] == 46.1 && f[1] == 7.6, "the next fix");
        Test.assertMessage(new Tracker(RouteTest.demo()).lastFix == null, "a new climb: none");
        MarginTest.none();
        return true;
    }

    // The sun's offset from UTC is the input's, taken as its clock is anchored at the first reading and
    // kept through the readings and the parts (Codex on #200: a change of daylight saving between the
    // climb's start and the first look at the pages moves neither the climb's clock nor the sun on it);
    // without an input's, the clock's now.
    (:test)
    function theOffsetIsTheInputs(logger as Logger) as Boolean {
        var input = new DemoInput(RouteTest.demo());
        Test.assertMessage(input.offset == null, "none before the first reading");
        input.read(0);
        Test.assertEqualMessage(input.offset as Float, Sun.offset(), "the clock's at the first reading");
        // As though the clock had changed since: the anchor's is kept.
        input.offset = 555.0;
        input.read(60000);
        input.restart();
        input.read(61000);
        Test.assertEqualMessage(input.offset as Float, 555.0, "kept through the readings and the next part");
        Numbers.clockOffset = 555.0;
        Numbers.forget();
        Test.assertEqualMessage(Numbers.climbOffset(), 555.0, "the pages' offset, through a part change");
        Numbers.clockOffset = null;
        Test.assertEqualMessage(Numbers.climbOffset(), Sun.offset(), "without an input's, the clock's");
        MarginTest.none();
        return true;
    }

    // Ferrata: the sun for the route's head, else the last GPS fix; with neither, none (the daylight
    // signs dim).
    (:test, :nodemo)
    function theAppsPlace(logger as Logger) as Boolean {
        MarginTest.none();
        Numbers.fix = null;
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        var p = Numbers.sunPlace(at(0.0, 1.0), june(), OFF);
        Test.assertMessage(p != null && (p[0] - 46.39042).abs() < 0.0001 && (p[1] - 7.61123).abs() < 0.0001, "the Daubenhorn's head");
        Climb.use(RouteTest.demo(), :ferrata);
        Test.assertMessage(Numbers.sunPlace(at(0.0, 1.0), june(), OFF) == null, "no head, no fix: none");
        Numbers.fix = [47.0, 9.5] as [Float, Float];
        p = Numbers.sunPlace(at(0.0, 1.0), june(), OFF);
        Test.assertMessage(p != null && p[0] == 47.0 && p[1] == 9.5, "the fix");
        Numbers.fix = null;
        MarginTest.none();
        return true;
    }

    // Ferrata Demo: the sun set an hour after the guidebook's arrival at the demo's destination, 12:16
    // from the head at 8:22 (154 minutes and the 20 minutes' walk), worked out by Sun at the demo's
    // place on any date and in any time zone: the destination in the day at the demo's steady pace
    // (11:28), at dusk just after sunset, at night 50 minutes on.
    (:test, :demo)
    function theDemosSunset(logger as Logger) as Boolean {
        MarginTest.none();
        Numbers.useDestination(RouteTest.demo());
        Climb.use(RouteTest.demo(), :ferrata);
        var st = Climb.State.placed(0.0, 0.0, 0.0, Climb.PACE, Climb.START_CLOCK.toFloat(), 25);
        var sunset = Numbers.demoSunset(st);
        Test.assertMessage((sunset - 736.0).abs() < 0.001, "12:16, not " + sunset);
        var days = [june(), Sun.jdn(2026, 12, 1), Sun.jdn(2027, 3, 20)] as Array<Number>;
        var offs = [OFF, 60.0, -600.0, 780.0] as Array<Float>;
        for (var i = 0; i < days.size(); i++) {
            for (var j = 0; j < offs.size(); j++) {
                var p = Numbers.sunPlace(st, days[i], offs[j]) as [Float, Float], where = "day " + i + ", offset " + offs[j];
                var t = [sunset - 3, sunset + 3, sunset + 50] as Array<Float?>;
                var ph = Numbers.daylightPhases(t, p, days[i], offs[j]);
                Test.assertEqualMessage(ph[0], Sun.DAY, where + ": day before sunset");
                Test.assertEqualMessage(ph[1], Sun.DUSK, where + ": dusk after it");
                Test.assertEqualMessage(ph[2], Sun.NIGHT, where + ": night 50 minutes on");
                Test.assertEqualMessage(Numbers.daylightPhases(Numbers.times(st), p, days[i], offs[j])[2], Sun.DAY, where + ": the demo's arrival in the day");
            }
        }
        // Worked out once for a sunset, a date and an offset, and kept.
        var k = Numbers.demoPlace;
        Numbers.sunPlace(st, days[2], offs[3]);
        Test.assertMessage(Numbers.demoPlace == k, "the demo's place kept");
        Numbers.sunPlace(st, days[0], offs[3]);
        Test.assertMessage(Numbers.demoPlace != k, "and worked out again for another date");
        MarginTest.none();
        return true;
    }
}
