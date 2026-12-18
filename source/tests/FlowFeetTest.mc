using Toybox.Communications;
using Toybox.Math;

import Toybox.Lang;
import Toybox.Test;

// The flow on a watch set to feet or to metres: the setting the system's (FlowMenus.feet), forced
// here, so the tests do not hang on the simulator's.
class UnitsFlow extends FlowMenus {

    var ft as Boolean;

    function initialize(f as Feed, inFeet as Boolean) {
        ft = inFeet;
        FlowMenus.initialize(f);
    }

    function feet() as Boolean { return ft; }

    // About's page (#311), counted: a test cannot push a view.
    var abouts as Number = 0;

    function showAbout() as Void { abouts++; }

    // The grade scale (#58), not kept in the watch's storage.
    function keepGradeScale(k as Boolean) as Void { Widgets.kScale = k; }

    // Page 20's choice, not kept in the watch's storage. Premium's, as the page is (#295).
    (:premium)
    function keepShowZero(show as Boolean) as Void { Numbers.showZero = show; }

    // Auto Pause's (#208), the same.
    function keepAutoPause(on as Boolean) as Void { Flow.autoPause = on; }

    // Sounds' (#122), the same.
    function keepSounds(v as Number) as Void { Sounds.setting = v; }

    // The cues (FlowMenus.cue, #122), the moments in turn, and the buzzes among them, counted, not
    // felt or heard: neither the vibration nor the tone can be measured (#218).
    var cues as Array<Number> = [] as Array<Number>;
    var buzzes as Number = 0;

    // Those a spoken cue followed (joined, #231), in turn.
    var joined as Array<Number> = [] as Array<Number>;

    function play(m as Number, j as Boolean) as Void {
        cues.add(m);
        if (j) { joined.add(m); }
        if (Sounds.VIBE[m] != Sounds.NO_VIBE) { buzzes++; }
    }

    // The spoken cues' messages (FlowMenus.say, #231), kept, not sent.
    var said as Array<Dictionary> = [] as Array<Dictionary>;

    function say(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void { said.add(c); }
}

// The climb flow follows the watch's units (#144): in feet every value it shows is converted, never
// relabelled (100 m shows as 328 ft, at the pages' 3.28084), the route and the tracker staying in
// metres; an altitude entered in feet goes back to metres, and the entry steps 50 ft (owner,
// 2026-11-27). The rows and the large altitude are laid out from their widest in either unit; the
// summary's line in the unit shown, so the metric one keeps the mock's size (FlowDraw.summaryLine). On the demo route, as
// FlowTest: the head at 1290 m, the Bench at 390 m and 1310 m, the top at 640 m and 1580 m, the
// route's altitudes 1270 to 1580 m (4167 to 5184 ft), its ascent 400 m.
module FlowFeetTest {

    function flow() as FlowMenus {
        return new UnitsFlow(new FlowFeed(RouteTest.demo()), true);
    }

    function ascentAt(d as Float) as FlowMenus {
        var f = flow();
        f.feed.start(:head);
        f.feed.tracker.d = d;
        return f;
    }

    function row(r as SymRow, value as String, unit as String, what as String) as Void {
        Test.assertMessage(value.equals(r.value) && unit.equals(r.unit), what + ": " + r.value + " " + r.unit);
    }

    function near(a as Float, b as Float, e as Float) as Boolean { return FlowTest.near(a, b, e); }

    // F1: the path and the ascent in feet, the guidebook time as it is.
    (:test)
    function readyInFeet(logger as Logger) as Boolean {
        var f = flow();
        Test.assertMessage(f.feet(), "the watch in feet");
        var ft = FlowDraw.readyRows(f, true), m = FlowDraw.readyRows(f, false);
        row(ft[0], Math.round(f.path * 3.28084).toNumber().format("%d"), "ft", "the path");
        row(ft[1], "1312", "ft", "400 m of ascent");
        row(ft[2], m[2].value, "", "the guidebook time");
        row(m[1], "400", "m", "in metres");
        // Laid out from the wider unit: the metric block keeps the room the feet take, more than its own.
        var d = PagesTest.draw();
        var wm = FlowDraw.rowsWidth(d, m), feetAlone = FlowDraw.rowsWidth(d, alone(ft)), metresAlone = FlowDraw.rowsWidth(d, alone(m));
        Test.assertMessage(wm >= feetAlone - 0.0001, "the feet's room in metres: " + wm + ", " + feetAlone);
        Test.assertMessage(wm > metresAlone, "more than the metres alone: " + wm + ", " + metresAlone);
        Test.assertMessage(feetAlone <= FlowDraw.chord(0.6), "within the screen: " + feetAlone);
        return true;
    }

    // A point's details: its altitude in feet, how far it is in feet; HERE how far along in feet.
    (:test)
    function detailInFeet(logger as Logger) as Boolean {
        var f = ascentAt(380.0);
        f.press(:start);
        FlowTest.choose(f, :calibrate);
        FlowTest.choose(f, :calAt);
        var dt = f.detail as FlowDetail;
        Test.assertEqualMessage(dt.point, FlowTest.BENCH, "the Bench's details");
        var ft = FlowDraw.detailRows(f, dt, true), m = FlowDraw.detailRows(f, dt, false);
        row(ft[0], "4298", "ft", "1310 m");
        row(ft[1], "33", "ft ahead", "10 m ahead");
        row(m[0], "1310", "m", "in metres");
        var d = PagesTest.draw();
        Test.assertMessage(FlowDraw.rowsWidth(d, m) >= FlowDraw.rowsWidth(d, alone(ft)) - 0.0001, "the feet's room in metres");
        f.openDetail(-1, true);
        var here = f.detail as FlowDetail;
        ft = FlowDraw.detailRows(f, here, true);
        row(ft[0], Flow.inUnit(here.alt.toFloat(), true).format("%d"), "ft", "here's altitude");
        row(ft[1], "1247", "ft along", "380 m along");
        return true;
    }

    // The details' rows fit the round screen in either unit, at their widest: a high point far along
    // (5 digits of feet, "ft along"), and one most of a mile back. The rows' block is centred, its two
    // rows at 0.44 and 0.615 of the height, so it must fit the narrower chord, at the second row's foot.
    (:test)
    function detailRowsFit(logger as Logger) as Boolean {
        var f = ascentAt(380.0), d = PagesTest.draw();
        var cases = [new FlowDetail(-1, true, 3999, 4999.0, 4999.0), new FlowDetail(1, true, 3999, 0.0, 1500.0),
            new FlowDetail(1, true, 3999, 1299.0, 0.0)] as Array<FlowDetail>;
        var room = FlowDraw.chord(0.68);
        for (var i = 0; i < cases.size(); i++) {
            var both = [true, false] as Array<Boolean>;
            for (var j = 0; j < 2; j++) {
                var w = FlowDraw.rowsWidth(d, FlowDraw.detailRows(f, cases[i], both[j]));
                Test.assertMessage(w <= room, "case " + i + (both[j] ? " ft" : " m") + ": " + w + " in " + room);
            }
        }
        return true;
    }

    // The rows as they read in their own unit alone, not laid out for the other.
    function alone(list as Array<SymRow>) as Array<SymRow> {
        var out = [] as Array<SymRow>;
        for (var i = 0; i < list.size(); i++) { out.add(new SymRow(list[i].sym, list[i].value, list[i].unit)); }
        return out;
    }

    // How far a point is, as the details show it: feet under 1000 ft, else miles to one place.
    (:test)
    function aheadInFeet(logger as Logger) as Boolean {
        var a = Flow.ahead(420.0, 400.0, true);
        Test.assertMessage("66".equals(a[0]) && "ft ahead".equals(a[1]), "20 m ahead: " + a);
        a = Flow.ahead(100.0, 400.0, true);
        Test.assertMessage("984".equals(a[0]) && "ft back".equals(a[1]), "300 m back: " + a);
        a = Flow.ahead(402.0, 400.0, true);
        Test.assertMessage("here".equals(a[0]) && "".equals(a[1]), "here: " + a);
        a = Flow.ahead(705.0, 400.0, true);
        Test.assertMessage("0.2".equals(a[0]) && "mi ahead".equals(a[1]), "305 m, 1001 ft: " + a);
        a = Flow.ahead(1660.0, 400.0, true);
        Test.assertMessage("0.8".equals(a[0]) && "mi ahead".equals(a[1]), "1260 m ahead: " + a);
        // The approach's distance to the head, on its screen (F4) as on the pages (Q25): feet to 10 ft
        // under 995 ft, then miles; metres to 10 m under 995 m, then kilometres.
        a = Flow.toHead(1500.0, true);
        Test.assertMessage("0.9".equals(a[0]) && "mi".equals(a[1]), "1.5 km: " + a);
        a = Flow.toHead(100.0, true);
        Test.assertMessage("330".equals(a[0]) && "ft".equals(a[1]), "100 m: " + a);
        a = Flow.toHead(1500.0, false);
        Test.assertMessage("1.5".equals(a[0]) && "km".equals(a[1]), "in kilometres: " + a);
        a = Flow.toHead(84.0, false);
        Test.assertMessage("80".equals(a[0]) && "m".equals(a[1]), "under a kilometre, to 10 m: " + a);
        return true;
    }

    // The summary: the height climbed and the drift in feet, signed; the line fits in feet too.
    (:test)
    function summaryInFeet(logger as Logger) as Boolean {
        var s = Flow.summary(374, 360, 19.4, true);
        Test.assertEqualMessage(s[0].toString(), ["1227", "0:06", "+64"].toString(), "the figures");
        Test.assertEqualMessage(s[1].toString(), ["ft", "", "ft"].toString(), "the units");
        s = Flow.summary(374, 360, -20.0, true);
        Test.assertEqualMessage(s[0][2], "-66", "a drift down");
        var m = Flow.summary(374, 360, 19.4, false);
        Test.assertEqualMessage(m[0].toString(), ["374", "0:06", "+19"].toString(), "in metres");
        var d = PagesTest.draw();
        var cases = [[841, 19020, 19.0], [1500, 36000, 100.0], [12345, 360000, -1234.0]] as Array<Array>;
        for (var i = 0; i < cases.size(); i++) {
            var c = cases[i];
            var lf = FlowDraw.summaryLine(d, Flow.summary(c[0] as Number, c[1] as Number, c[2] as Float, true));
            Test.assertMessage(lf.total <= FlowDraw.lineRoom(d, lf), lf.values + " within the screen");
            Test.assertEqualMessage(lf.units[0], "ft", "in feet");
        }
        return true;
    }

    // The altitude entry in feet: from the barometer converted, the route's range in feet, the first
    // press to the next 50 ft mark, then 50 ft; Start sets the altitude in metres.
    (:test)
    function entryInFeet(logger as Logger) as Boolean {
        var f = flow();
        FlowTest.watchReads(f, 1283.4);
        f.press(:start);
        FlowTest.choose(f, :atAltitude);
        var e = f.entry as FlowEntry;
        Test.assertMessage(e.ft && e.est == 4211 && e.value == 4211, "1283.4 m, " + e.value);
        Test.assertMessage(e.range[0] == 4167 && e.range[1] == 5184, "range " + e.range);
        var s = Flow.steps(e.value, e.range, true);
        Test.assertMessage("+39".equals(s[0]) && "–11".equals(s[1]), "to the marks: " + s);
        f.press(:up);
        Test.assertEqualMessage(e.value, 4250, "up to the mark");
        f.press(:up);
        Test.assertEqualMessage(e.value, 4300, "then 50 ft");
        f.press(:down);
        f.press(:down);
        Test.assertEqualMessage(e.value, 4200, "down 50 ft a press");
        Test.assertEqualMessage(Flow.altUp(5180, e.range, true), 5184, "not above the top");
        Test.assertEqualMessage(Flow.altDown(5184, e.range, true), 5150, "down to the mark");
        Test.assertEqualMessage(Flow.altDown(4180, e.range, true), 4167, "not below the Car park");
        f.press(:start);
        Test.assertEqualMessage(f.phase(), Tracker.APPROACH, "on the approach");
        var want = 4200 / 3.28084 - 1283.4;
        Test.assertMessage(near(f.feed.tracker.offset as Float, want, 0.01), "offset " + f.feed.tracker.offset + ", " + want);
        return true;
    }

    // Calibrating to an altitude entered in feet: the tracker gets metres, CALIBRATED at shows the feet
    // entered.
    (:test)
    function calibrateInFeet(logger as Logger) as Boolean {
        var f = ascentAt(120.0);
        f.press(:start);
        FlowTest.choose(f, :calibrate);
        FlowTest.choose(f, :calAltitude);
        var e = f.entry as FlowEntry;
        Test.assertMessage(!e.start && e.est == 4580, "1396 m: " + e.est);
        f.press(:up);
        Test.assertEqualMessage(e.value, 4600, "to the mark");
        f.press(:start);
        var c = f.calibrated as Float;
        Test.assertMessage(near(c, 4600 / 3.28084, 0.01), "in metres: " + c);
        Test.assertEqualMessage(Flow.inUnit(c, true), 4600, "shown as entered");
        Test.assertMessage(near(f.feed.tracker.offset as Float, 4600 / 3.28084 - 1290, 0.01), "offset " + f.feed.tracker.offset);
        return true;
    }

    // The entry opens no further than 100 m outside the route's altitudes: a reading 30 m low opens as
    // it is, in feet, its first press "+99"; one 290 m low opens 100 m low.
    (:test)
    function entryOpensNearTheRoute(logger as Logger) as Boolean {
        var f = flow();
        FlowTest.watchReads(f, 1240.0);
        f.press(:start);
        FlowTest.choose(f, :atAltitude);
        var e = f.entry as FlowEntry;
        Test.assertEqualMessage(e.value, 4068, "1240 m as it is");
        var s = Flow.steps(e.value, e.range, true);
        Test.assertMessage("+99".equals(s[0]) && "+99".equals(s[1]), "both bring it in: " + s);
        var d = PagesTest.draw(), k = FlowDraw.bigSize(d, f.range);
        Test.assertMessage(FlowDraw.entryClear(d, k, "4068", "ft", s[0]), "clear of its step");
        f.press(:back);
        FlowTest.watchReads(f, 980.0);
        FlowTest.choose(f, :atAltitude);
        e = f.entry as FlowEntry;
        Test.assertEqualMessage(e.value, Flow.inUnit(1170.0, true), "100 m under the Car park");
        s = Flow.steps(e.value, e.range, true);
        Test.assertMessage(FlowDraw.entryClear(d, k, e.value.format("%d"), "ft", s[0]), "clear of its step: " + s);
        f.press(:back);
        FlowTest.watchReads(f, 2000.0);
        FlowTest.choose(f, :atAltitude);
        Test.assertEqualMessage((f.entry as FlowEntry).value, Flow.inUnit(1680.0, true), "100 m over the top");
        return true;
    }

    // The large altitude: the demo's at the mock's size, and a route near 3000 m too: its highest entry,
    // "10171 ft" (3100 m with the margin), fits there beside a 100 m first press ("–328"), measured.
    // Only a wider value takes a smaller size: a route reaching below sea level by 10 km, "-33136 ft".
    (:test)
    function bigAltitudeFits(logger as Logger) as Boolean {
        var d = PagesTest.draw(), mock = FlowDraw.size(true, 0.2);
        Test.assertEqualMessage(FlowDraw.bigSize(d, [1270, 1580]), mock, "the demo's at the mock's size");
        Test.assertEqualMessage(FlowDraw.bigSize(d, [2800, 3000]), mock, "five digits of feet too");
        Test.assertMessage(FlowDraw.entryClear(d, mock, "10171", "ft", "–328"), "10171 ft clear of its step");
        Test.assertMessage(FlowDraw.entryClear(d, mock, "3100", "m", "–100"), "and 3100 m");
        var k = FlowDraw.bigSize(d, [-10000, 1000]);
        Test.assertMessage(k < mock, "six characters smaller: " + k + ", mock " + mock);
        Test.assertMessage(!FlowDraw.entryClear(d, mock, "-33136", "ft", "–328"), "not at the mock's size");
        Test.assertMessage(FlowDraw.entryClear(d, k, "-33136", "ft", "–328"), "at its own");
        return true;
    }
}
