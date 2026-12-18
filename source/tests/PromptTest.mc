using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// An input whose readings the test sets, with a GPS fix: the watch's altitude, the position and the
// time of day, in seconds.
class FixInput extends Input {

    var alt as Float? = 1000.0;
    var lat as Float? = null;
    var lon as Float? = null;
    var t as Number = 30000;

    function initialize() {
        Input.initialize();
    }

    function read(now as Number) as Reading {
        return new Reading(alt, lat, lon, t);
    }

    function peek() as Float? {
        return alt;
    }
}

// A feed on the sensors' path with the test's input.
class FixFeed extends Feed {

    var set as FixInput;

    function initialize(r as Route) {
        set = new FixInput();
        Feed.initialize(r);
    }

    function wantsDemo() as Boolean { return false; }

    function newInput(isDemo as Boolean) as Input { return set; }
}

// A feed playing the demo, as Ferrata Demo's.
class DemoFeed extends Feed {

    function initialize(r as Route) { Feed.initialize(r); }

    function wantsDemo() as Boolean { return true; }

    function newInput(isDemo as Boolean) as Input { return new DemoInput(route); }
}

// The GPS prompts (#52, #113), driven as the view drives them, a reading then the flow's tick, with
// synthetic fixes: within 50 m of the head on the approach, its offer without pausing; within 50 m of
// a known point on the ferrata (a landmark, an exit or the top; owner, PR #172), the pause menu with
// Calibrate selected, which offers that point first; only while the estimate is within the band of the
// point's height, above or below (owner, PR #172); each once a climb, never one calibrated at, none
// within 50 m right after a calibration (owner, #51), none without a fix. On a route running due
// north: the car park (46.0, 7.0), 1000 m to the head (46.009, 7.0) at 1100 m, then the ferrata, half
// a metre up for each metre along: the Gully exit at 100 m along (1150 m), the Bench at 200 m (1200 m),
// the Bridge at 250 m (1225 m) and the top at 300 m (1250 m), each as far north of the head as it is
// along. 0.001 degrees of latitude are 111 m. The band is 10 m of height at a calibration: 20 m along.
module PromptTest {

    const HEAD = 1;
    const GULLY = 2;
    const BENCH = 3;
    const BRIDGE = 4;
    const TOP = 5;
    const SIGN = 6;
    const LEDGE = 7;

    const HEAD_LAT = 46.009;
    const BENCH_LAT = 46.0108;
    const BRIDGE_LAT = 46.01125;
    const GULLY_LAT = 46.0099;
    const TOP_LAT = 46.0117;
    // 11 m short of the Bench and 61 m from the Bridge: the Bench's own coordinates are 50 m from the
    // Bridge's, the prompt's very reach, where single-precision degrees may put the Bridge inside it.
    const AT_BENCH = 46.0107;

    function route() as Route {
        return routeWith(null);
    }

    // The route, with a point added after the Sign when extra is one.
    function routeWith(extra as Dictionary?) as Route {
        var r = Route.fromJson({"format" => 1, "units" => "m", "id" => "p", "name" => "Prompts", "short" => "Prompts",
            "approach" => [{"len" => 1000, "up" => 100, "grade" => 0, "min" => 20, "name" => "Path", "side" => 0.0}],
            "sections" => [
                {"len" => 100, "up" => 50, "grade" => 1, "min" => 10, "name" => "S0", "side" => 0.0},
                {"len" => 100, "up" => 50, "grade" => 1, "min" => 10, "name" => "S1", "side" => 0.0},
                {"len" => 50, "up" => 25, "grade" => 1, "min" => 5, "name" => "S2", "side" => 0.0},
                {"len" => 50, "up" => 25, "grade" => 1, "min" => 5, "name" => "S3", "side" => 0.0}],
            "points" => [
                {"kind" => "approach", "at" => -1000, "alt" => 1000, "type" => "Car park", "lat" => 46.0, "lon" => 7.0, "name" => "Car park"},
                {"kind" => "head", "at" => 0, "alt" => 1100, "lat" => HEAD_LAT, "lon" => 7.0, "name" => "Head"},
                {"kind" => "exit", "at" => 100, "alt" => 1150, "lat" => GULLY_LAT, "lon" => 7.0, "name" => "Gully"},
                {"kind" => "landmark", "at" => 200, "alt" => 1200, "type" => "rest", "lat" => BENCH_LAT, "lon" => 7.0, "name" => "Bench"},
                {"kind" => "landmark", "at" => 250, "alt" => 1225, "type" => "bridge", "lat" => BRIDGE_LAT, "lon" => 7.0, "name" => "Bridge"},
                {"kind" => "top", "at" => 300, "alt" => 1250, "lat" => TOP_LAT, "lon" => 7.0, "name" => "Top"},
                // Known, but with no coordinates: it never prompts.
                {"kind" => "landmark", "at" => 150, "alt" => 1175, "type" => "sign", "name" => "Sign"}]}) as Route;
        if (extra != null) { r.points.add(extra); }
        return r;
    }

    // The Ledge, 10 m along from the head and 5 m up, within the prompt's reach of it and the band.
    function ledge() as Dictionary {
        return {"kind" => "landmark", "at" => 10, "alt" => 1105, "type" => "rest", "lat" => HEAD_LAT + 0.00009,
            "lon" => 7.0, "name" => "Ledge"};
    }

    function flow() as FlowMenus {
        return new UnitsFlow(new FixFeed(route()), false);
    }

    function input(f as FlowMenus) as FixInput {
        return (f.feed as FixFeed).set;
    }

    // On the approach from the car park, the watch reading true.
    function walking() as FlowMenus {
        var f = flow();
        f.feed.start(:approachPoint);
        return f;
    }

    // On the ferrata from the head, the estimate at d, the watch reading the altitude there, so a
    // reading leaves the place where it is.
    function climbingAt(d as Float) as FlowMenus {
        var f = flow();
        input(f).alt = 1100.0;
        f.feed.start(:head);
        placeAt(f, d);
        return f;
    }

    function placeAt(f as FlowMenus, d as Float) as Void {
        f.feed.tracker.d = d;
        input(f).alt = Climb.START_ALT + Climb.netAtDistance(d);
    }

    // A reading with this fix (lat null: none), then the flow's tick, as the view does.
    function fixAt(f as FlowMenus, lat as Float?) as Void {
        fixAtLatLon(f, lat, lat != null ? 7.0 : null);
    }

    function fixAtLatLon(f as FlowMenus, lat as Float?, lon as Float?) as Void {
        var i = input(f);
        i.lat = lat;
        i.lon = lon;
        f.feed.tick();
        f.tick(1000);
    }

    function menuIs(f as FlowMenus, id as Symbol) as Boolean {
        var m = f.menu;
        return m != null && m.id == id;
    }

    // ---------------------------------------------------------------- the head

    (:test)
    function nearHeadOnceOnly(logger as Logger) as Boolean {
        var f = walking();
        // 100 m short of the head: nothing.
        fixAt(f, HEAD_LAT - 0.0009);
        Test.assertMessage(f.menu == null, "100 m off: no offer");
        // 40 m short: the offer, the approach going on.
        fixAt(f, HEAD_LAT - 0.00036);
        Test.assertMessage(menuIs(f, :head), "40 m off: the head's offer");
        Test.assertEqualMessage((f.menu as FlowMenu).sel, 0, "Continue approach selected");
        Test.assertEqualMessage(f.phase(), Tracker.APPROACH, "not paused");
        f.press(:back);
        // Still near, then away and back: once a climb.
        fixAt(f, HEAD_LAT - 0.00036);
        fixAt(f, HEAD_LAT - 0.0009);
        fixAt(f, HEAD_LAT - 0.0001);
        Test.assertMessage(f.menu == null, "once");
        Test.assertEqualMessage(f.phase(), Tracker.APPROACH, "the approach goes on");
        return true;
    }

    // A fix past the head, off the end of the approach's track, snaps to the head (0 m along) but is
    // 200 m from it: no offer.
    (:test)
    function pastTrackEndNoHeadOffer(logger as Logger) as Boolean {
        var f = walking();
        fixAt(f, BENCH_LAT);
        Test.assertMessage(f.menu == null, "200 m from the head: no offer");
        return true;
    }

    // ---------------------------------------------------------------- the landmarks

    (:test)
    function noPromptWithoutPosition(logger as Logger) as Boolean {
        var f = walking();
        f.feed.tracker.d = 990.0;
        fixAt(f, null);
        Test.assertMessage(f.menu == null, "no fix on the approach: no offer");
        f = climbingAt(195.0);
        fixAt(f, null);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "no fix at the Bench: no prompt");
        Test.assertEqualMessage(f.feed.tracker.nearPoint([] as Array<Number>), -1, "nothing near");
        return true;
    }

    // At the Bench's coordinates on the approach (past the head): neither the landmark, which is the
    // ferrata's, nor the head, 200 m away.
    (:test)
    function landmarkNotPromptedDuringApproach(logger as Logger) as Boolean {
        var f = walking();
        fixAt(f, BENCH_LAT);
        Test.assertMessage(f.menu == null, "no menu: " + f.menu);
        Test.assertEqualMessage(f.phase(), Tracker.APPROACH, "not paused");
        Test.assertEqualMessage(f.feed.tracker.nearPoint([] as Array<Number>), -1, "nothing near");
        return true;
    }

    // The estimate 15 m short of the Bench, the fix 30 m from it: the climb pauses, the pause menu
    // opens on Calibrate, and Calibrate offers the Bench first.
    (:test)
    function landmarkPromptSelectsCalibrate(logger as Logger) as Boolean {
        return promptsFirst(185.0, BENCH_LAT - 0.00027, BENCH);
    }

    // The exits and the top prompt as the landmarks do (owner, PR #172).
    (:test)
    function exitPrompts(logger as Logger) as Boolean {
        return promptsFirst(95.0, GULLY_LAT, GULLY);
    }

    (:test)
    function topPrompts(logger as Logger) as Boolean {
        return promptsFirst(290.0, TOP_LAT, TOP);
    }

    // Just inside the band below the Bench (9.5 m of height): it prompts.
    (:test)
    function justInsideBandPrompts(logger as Logger) as Boolean {
        return promptsFirst(181.0, AT_BENCH, BENCH);
    }

    // The estimate at d, a fix at lat: paused, the pause menu on Calibrate, which offers point first.
    function promptsFirst(d as Float, lat as Float, point as Number) as Boolean {
        var f = climbingAt(d);
        fixAt(f, lat);
        Test.assertEqualMessage(f.phase(), Tracker.PAUSED, "paused");
        Test.assertMessage(menuIs(f, :paused), "the pause menu");
        var m = f.menu as FlowMenu;
        Test.assertEqualMessage(m.items[m.sel].id, :calibrate, "Calibrate selected");
        f.press(:start);
        var c = f.menu as FlowMenu;
        Test.assertEqualMessage(c.id, :calibrate, "CALIBRATE at");
        Test.assertEqualMessage(c.items[0].point, point, "the point first");
        return true;
    }

    // Within 50 m on the map but out of the band of its height, above or below (15 m of height either
    // way): silent, as a point far up or down the wall may be as near on the map (owner, PR #172).
    (:test)
    function outOfBandSilent(logger as Logger) as Boolean {
        var f = climbingAt(170.0);
        fixAt(f, AT_BENCH);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "the Bench above the band");
        f = climbingAt(230.0);
        fixAt(f, AT_BENCH);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "the Bench below the band");
        return true;
    }

    // Continue after the prompt, still near it, then away and back: once a climb.
    (:test)
    function landmarkOncePerClimb(logger as Logger) as Boolean {
        var f = climbingAt(195.0);
        fixAt(f, AT_BENCH);
        Test.assertMessage(menuIs(f, :paused), "prompted");
        FlowTest.choose(f, :continue);
        fixAt(f, AT_BENCH);
        fixAt(f, BENCH_LAT - 0.001);
        fixAt(f, AT_BENCH);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "once");
        return true;
    }

    // The head does not prompt on the ferrata: the ferrata starts there.
    (:test)
    function headNotPromptedOnFerrata(logger as Logger) as Boolean {
        var f = climbingAt(0.0);
        f.feed.tracker.calibratedAt = [] as Array<Number>;
        fixAt(f, HEAD_LAT);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "not the head");
        return true;
    }

    // While the climb is paused (the pause menu opened before the fix came near), the prompt waits: when
    // Continue resumes it, a fix still near prompts.
    (:test)
    function promptWaitsForPauseToEnd(logger as Logger) as Boolean {
        var f = climbingAt(195.0);
        f.press(:start);
        fixAt(f, AT_BENCH);
        var m = f.menu as FlowMenu;
        Test.assertEqualMessage(m.items[m.sel].id, :continue, "the pause menu as opened");
        FlowTest.choose(f, :continue);
        fixAt(f, AT_BENCH);
        m = f.menu as FlowMenu;
        Test.assertEqualMessage(f.phase(), Tracker.PAUSED, "prompted once the menu closed");
        Test.assertEqualMessage(m.items[m.sel].id, :calibrate, "Calibrate selected");
        return true;
    }

    // Calibrated at the Bench after its prompt: no prompt for the Bridge, 50 m on, right after (owner,
    // #51), nor for the Bench again.
    (:test)
    function noPromptRightAfterCalibration(logger as Logger) as Boolean {
        var f = climbingAt(195.0);
        fixAt(f, AT_BENCH);
        f.press(:start);
        FlowTest.choose(f, :calAt);
        f.press(:start);
        Test.assertMessage(f.calibrated != null, "CALIBRATED at");
        f.press(:back);
        Test.assertMessage(f.feed.tracker.calibratedAt.indexOf(BENCH) >= 0, "calibrated at the Bench");
        fixAt(f, BRIDGE_LAT);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "no prompt at the Bridge");
        fixAt(f, AT_BENCH);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "nor at the Bench");
        return true;
    }

    // A landmark calibrated at by hand, never prompted, does not prompt.
    (:test)
    function calibratedAtNotPrompted(logger as Logger) as Boolean {
        var f = climbingAt(195.0);
        f.feed.tracker.calibratedAt.add(BENCH);
        fixAt(f, AT_BENCH);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "no prompt");
        return true;
    }

    // ---------------------------------------------------------------- the review of PR #172

    // The Sulzfluh: Deichmann-Steg (475 m along, 2706 m) and the Bridge (515 m, 2764 m) are 23 m apart
    // on the map, 58 m apart in height. At Deichmann-Steg only it prompts; the Bridge waits for the
    // estimate to come within the band of its height, then prompts at its own place.
    (:test)
    function sulzfluhStackedPoints(logger as Logger) as Boolean {
        var f = sulzfluhAt(475.0);
        fixAtLatLon(f, 47.01192, 9.84085);
        Test.assertMessage(menuIs(f, :paused), "Deichmann-Steg prompts");
        f.press(:start);
        Test.assertEqualMessage((f.menu as FlowMenu).items[0].point, DEICHMANN, "Deichmann-Steg first");
        f.press(:back);
        FlowTest.choose(f, :continue);
        fixAtLatLon(f, 47.01211, 9.84072);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "not the Bridge, 58 m higher");
        placeAt(f, 515.0);
        fixAtLatLon(f, 47.01211, 9.84072);
        Test.assertMessage(menuIs(f, :paused), "the Bridge at its own height");
        return true;
    }

    // A point quieted by a calibration (#51) never prompted: Calibrate does not put it first because
    // the fix is near it (the review's finding 2). Calibrated at Deichmann-Steg, the Bridge, 40 m along,
    // is quieted; at its coordinates, 58 m higher than the place, it is not suggested.
    (:test)
    function quietedNotSuggested(logger as Logger) as Boolean {
        var f = sulzfluhAt(475.0);
        fixAtLatLon(f, 47.01192, 9.84085);
        f.press(:start);
        FlowTest.choose(f, :calAt);
        f.press(:start);
        f.press(:back);
        Test.assertMessage(f.feed.tracker.calibratedAt.indexOf(DEICHMANN) >= 0, "calibrated at Deichmann-Steg");
        fixAtLatLon(f, 47.01211, 9.84072);
        Test.assertMessage(f.menu == null, "the Bridge quieted");
        f.press(:start);
        FlowTest.choose(f, :calibrate);
        var c = f.menu as FlowMenu;
        Test.assertMessage(c.items[0].id != :calAt || c.items[0].point != SULZ_BRIDGE, "the Bridge not first: " + FlowTest.ids(c));
        return true;
    }

    const DEICHMANN = 4;
    const SULZ_BRIDGE = 6;

    // On the Sulzfluh's ferrata from its head, the estimate at d.
    (:nophone)
    function sulzfluhAt(d as Float) as FlowMenus {
        var r = Route.fromJson(WatchUi.loadResource(Rez.JsonData.sulzfluh) as Dictionary) as Route;
        var f = new UnitsFlow(new FixFeed(r), false);
        input(f).alt = 2366.0;
        f.feed.start(:head);
        placeAt(f, d);
        return f;
    }

    // Starting at the head, and Start from head, calibrate at the head: no prompt within 50 m of it
    // right after (owner, #51; the review's finding 3).
    (:test)
    function noPromptRightAfterHeadStart(logger as Logger) as Boolean {
        var f = new UnitsFlow(new FixFeed(routeWith(ledge())), false);
        input(f).alt = 1100.0;
        f.press(:start);
        FlowTest.choose(f, :atHead);
        fixAt(f, HEAD_LAT + 0.00009);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "started at the head: no prompt");
        f = new UnitsFlow(new FixFeed(routeWith(ledge())), false);
        f.feed.start(:approachPoint);
        f.press(:start);
        FlowTest.choose(f, :startAscent);
        // The watch read 1000 m at the car park, calibrated to the head's 1100 m: 1005 m is the Ledge's.
        input(f).alt = 1005.0;
        f.feed.tracker.d = 10.0;
        fixAt(f, HEAD_LAT + 0.00009);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "Start from head: no prompt");
        Test.assertEqualMessage(f.feed.tracker.nearPoint([] as Array<Number>), LEDGE, "the Ledge is near");
        return true;
    }

    // A file track switching back below the head (the review's finding 4): a fix on the bend 30 m
    // straight below the head but 250 m from it along the path (324 m on the map, the track's 1295 m
    // stretched to the approach's 1000 m) is no offer; at the head it is.
    (:test)
    function switchbackBelowHeadNoOffer(logger as Logger) as Boolean {
        var r = route();
        r.track = [[46.0, 7.0], [46.00873, 7.0], [46.00873, 7.0019], [HEAD_LAT, 7.0019], [HEAD_LAT, 7.0]];
        var f = new UnitsFlow(new FixFeed(r), false);
        f.feed.start(:approachPoint);
        fixAt(f, 46.00873);
        Test.assertMessage(f.feed.tracker.toHead()[0] > 200, "along the path: " + f.feed.tracker.toHead()[0]);
        Test.assertMessage(f.menu == null, "30 m straight, 250 m along: no offer");
        fixAt(f, HEAD_LAT);
        Test.assertMessage(menuIs(f, :head), "at the head: the offer");
        return true;
    }

    // The climber pausing near a point on their own: it counts as prompted, Calibrate selected, so
    // Continue does not buzz and pause again a second later (the review's finding 6).
    (:test)
    function ownPauseNearPointCounts(logger as Logger) as Boolean {
        var f = climbingAt(195.0);
        input(f).lat = AT_BENCH;
        input(f).lon = 7.0;
        f.feed.tick();
        f.press(:start);
        var m = f.menu as FlowMenu;
        Test.assertEqualMessage(m.items[m.sel].id, :calibrate, "Calibrate selected");
        FlowTest.choose(f, :continue);
        fixAt(f, AT_BENCH);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "no second pause");
        return true;
    }

    // The demo never prompts, whatever its route (the review's finding 7).
    (:test)
    function demoNeverPrompts(logger as Logger) as Boolean {
        var f = climbingAt(195.0);
        f.feed.demo = true;
        fixAt(f, AT_BENCH);
        Test.assertMessage(f.menu == null, "no prompt in the demo");
        return true;
    }

    // The demo emulates a hike (owner, 2026-11-30, Q27): where its approach ends, holding at the head,
    // the head's offer, as the GPS makes it, without pausing, once a climb. Continue approach leaves
    // it holding there, with no second offer; Start from head goes onto the ferrata.
    (:test)
    function demoOffersTheHeadAtTheApproachEnd(logger as Logger) as Boolean {
        for (var pick = 0; pick < 2; pick++) {
            var f = new UnitsFlow(new DemoFeed(RouteTest.demo()), false);
            f.feed.start(:approachPoint);
            f.feed.tick();
            f.tick(Feed.DEMO_TICK_MS);
            Test.assertMessage(f.menu == null && f.phase() == Tracker.APPROACH, "on the approach: no offer");
            // At the approach's end: the demo holds at the head.
            f.feed.demoMs += DemoInput.LOOP_MS;
            f.feed.tick();
            Test.assertMessage(f.feed.demoAtEnd(), "holding at the head");
            f.tick(Feed.DEMO_TICK_MS);
            Test.assertMessage(menuIs(f, :head), "the head's offer");
            Test.assertMessage(f.phase() == Tracker.APPROACH, "not paused");
            if (pick == 0) {
                FlowTest.choose(f, :continue);
                f.feed.tick();
                f.tick(Feed.DEMO_TICK_MS);
                Test.assertMessage(f.menu == null && f.phase() == Tracker.APPROACH, "once a climb: still holding");
            } else {
                FlowTest.choose(f, :startAscent);
                Test.assertMessage(f.phase() == Tracker.ASCENT && Climb.FERRATA, "onto the ferrata");
            }
        }
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // A known point without coordinates never prompts (the review's finding 9).
    (:test)
    function pointWithoutCoordinatesSilent(logger as Logger) as Boolean {
        var f = climbingAt(150.0);
        fixAt(f, 46.01035);
        Test.assertMessage(f.menu == null && f.phase() == Tracker.ASCENT, "the Sign has no coordinates");
        Test.assertMessage(f.feed.tracker.fixTo(SIGN) == null, "no distance to it");
        return true;
    }

    // Two points in the fix's reach (Codex on PR #172): the Bench prompts, Continue; the Peg, 22 m on
    // and 5 m along from it, prompts next, and Calibrate offers the Peg, the point that paused the climb,
    // not the Bench, which the estimate puts nearer.
    (:test)
    function latestPromptFirst(logger as Logger) as Boolean {
        var f = new UnitsFlow(new FixFeed(routeWith({"kind" => "landmark", "at" => 205, "alt" => 1202,
            "type" => "rest", "lat" => BENCH_LAT + 0.0002, "lon" => 7.0, "name" => "Peg"})), false);
        input(f).alt = 1100.0;
        f.feed.start(:head);
        placeAt(f, 200.0);
        fixAt(f, BENCH_LAT);
        Test.assertMessage(menuIs(f, :paused), "the Bench prompts");
        FlowTest.choose(f, :continue);
        fixAt(f, BENCH_LAT + 0.0002);
        Test.assertMessage(menuIs(f, :paused), "the Peg prompts");
        f.press(:start);
        var c = f.menu as FlowMenu;
        Test.assertEqualMessage(c.items[0].point, LEDGE, "the Peg first: " + FlowTest.ids(c));
        return true;
    }
}
