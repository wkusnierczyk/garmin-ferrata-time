using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The route file into Climb (#48): parts, counting from the head, gained against net height, and the
// lookups the tracker uses.
module RouteTest {

    // The bundled route, as App loads it.
    function demo() as Route {
        return Route.fromJson(WatchUi.loadResource(Rez.JsonData.route) as Dictionary) as Route;
    }

    // A route of the given sections, each [len, up], with only a head and a top.
    function made(steps as Array<Array<Number> >) as Route {
        var sections = [] as Array<Dictionary>;
        var len = 0;
        for (var i = 0; i < steps.size(); i++) {
            sections.add({"len" => steps[i][0], "up" => steps[i][1], "grade" => 1, "min" => 10,
                "name" => "S" + i, "side" => 0.0});
            len += steps[i][0];
        }
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "t", "name" => "Test", "short" => "Test",
            "sections" => sections, "points" => [
                {"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "top", "at" => len, "name" => "Top"}]}) as Route;
    }

    function near(a as Float, b as Float) as Boolean {
        var e = a - b;
        return e < 0.001 && e > -0.001;
    }

    (:test)
    function fromJsonRejectsWrongFormat(logger as Logger) as Boolean {
        var data = WatchUi.loadResource(Rez.JsonData.route) as Dictionary;
        data["format"] = 2;
        return Route.fromJson(data) == null;
    }

    // A route declares its units, never assumed, and the app reads metres: the route tool converts a
    // source in feet (owner, #143).
    (:test)
    function fromJsonRejectsUnitsOtherThanMetres(logger as Logger) as Boolean {
        var data = source();
        data["units"] = "ft";
        Test.assertMessage(Route.fromJson(data) == null, "feet");
        data.remove("units");
        Test.assertMessage(Route.fromJson(data) == null, "no units");
        return true;
    }

    // The file's track (#143): at least two [lat, lon], each a number.
    (:test)
    function fromJsonRejectsMalformedTrack(logger as Logger) as Boolean {
        var data = source();
        data["track"] = [[46.0, 7.0], [46.001, 7]];
        Test.assertMessage(Route.fromJson(data) != null, "a track of two");
        var bad = [1, [[46.0, 7.0]], [[46.0, 7.0], [46.001]], [[46.0, 7.0], [46.001, "7"]], [[46.0, 7.0], 3]] as Array;
        for (var i = 0; i < bad.size(); i++) {
            data = source();
            data["track"] = bad[i];
            Test.assertMessage(Route.fromJson(data) == null, "track " + i);
        }
        return true;
    }

    // The file's track takes the points' place (#143): its vertices in order, the metres along the
    // map stretched to the approach's 150 m. 0.001 degrees of latitude north, then as far again.
    (:test)
    function approachTrackFromTheFile(logger as Logger) as Boolean {
        var data = source();
        point(data, "approach")["lat"] = 46.0; point(data, "approach")["lon"] = 7.0;
        point(data, "head")["lat"] = 46.002; point(data, "head")["lon"] = 7.0;
        data["track"] = [[46.0, 7.0], [46.001, 7.0], [46.002, 7.0]];
        var track = (Route.fromJson(data) as Route).approachTrack();
        Test.assertEqualMessage(track.size(), 3, "the file's three vertices");
        Test.assertMessage(near(track[0][2], 0.0) && near(track[1][2], 75.0) && near(track[2][2], 150.0), "along " + track);
        Test.assertMessage(near(track[1][0], 46.001) && near(track[1][1], 7.0), "the middle vertex");
        return true;
    }

    (:test)
    function fromJsonRejectsMissingHead(logger as Logger) as Boolean {
        var data = WatchUi.loadResource(Rez.JsonData.route) as Dictionary;
        var kept = [] as Array<Dictionary>;
        var points = data["points"] as Array<Dictionary>;
        for (var i = 0; i < points.size(); i++) {
            if (!"head".equals(points[i]["kind"] as Object?)) { kept.add(points[i]); }
        }
        data["points"] = kept;
        return Route.fromJson(data) == null;
    }

    (:test)
    function demoRouteParts(logger as Logger) as Boolean {
        var r = demo();
        Test.assertEqualMessage(r.short, "Demo", "short");
        Test.assertMessage(r.hasApproach(), "has an approach");
        Test.assertMessage(r.approachKnown(), "the approach point has an altitude");
        // Car park, head, Bench, top.
        Test.assertEqualMessage(r.knownPoints().toString(), [0, 1, 4, 7].toString(), "known points");
        return true;
    }

    (:test)
    function usingAnotherPartForgetsWidgetLayouts(logger as Logger) as Boolean {
        // A layout measured on one part must not survive into another (Codex on #88).
        Climb.use(demo(), :approach);
        Widgets.gaugeStarts = [[0.0, 1.0] as Array<Float>, null] as Array<Array<Float>?>;
        Widgets.ascentWidest = 0.25;
        Climb.use(demo(), :ferrata);
        Test.assertMessage(Widgets.gaugeStarts[0] == null, "gauge layout forgotten");
        Test.assertMessage(Widgets.ascentWidest == null, "ascent width forgotten");
        Test.assertMessage(Widgets.front == null && Widgets.frontScreen == null, "front view forgotten");
        return true;
    }

    (:test)
    function useFerrataDropsApproach(logger as Logger) as Boolean {
        Climb.use(demo(), :ferrata);
        Test.assertEqualMessage(Climb.count(), 12, "sections");
        Test.assertEqualMessage(Climb.totalU(), 400, "gained height");
        Test.assertEqualMessage(Climb.totalD(), 640, "length");
        Test.assertEqualMessage(Climb.START_ALT, 1290, "start altitude");
        Test.assertEqualMessage(Climb.EXIT_AT.toString(), [4, 8].toString(), "exits");
        Test.assertEqualMessage(Climb.EXIT_NAME.toString(), ["Band exit", "Last exit"].toString(), "exit names");
        Test.assertEqualMessage(Climb.DANGER_AT.toString(), [55, 520].toString(), "dangers");
        // The half steps the pages draw (#95): 5 is C, 9 is E.
        Test.assertEqualMessage(Climb.GRADE[0], 5, "first wall");
        Test.assertEqualMessage(Climb.GRADE[8], 9, "overhang");
        return true;
    }

    // The demo route descends at the Dihedral (#100), the route's fifth section counting the approach,
    // the mocks' section 5: by its height, so the altitudes chain 1380 to 1410, down to 1300, then 1310.
    (:test)
    function demoDescendsAtTheDihedral(logger as Logger) as Boolean {
        Climb.use(demo(), :ferrata);
        for (var i = 0; i < Climb.count(); i++) {
            Test.assertEqualMessage(Climb.descends(i), i == 3, "section " + i + " " + Climb.NAME[i]);
        }
        Test.assertEqualMessage(Climb.NAME[3], "Dihedral", "the Dihedral");
        Test.assertEqualMessage(Climb.UP[3], -110, "down by its height");
        var alts = [] as Array<Number>;
        for (var b = 3; b <= 5; b++) { alts.add(Climb.START_ALT + Climb.netAt(b)); }
        Test.assertEqualMessage(alts.toString(), [1410, 1300, 1310].toString(), "the altitudes chain");
        Test.assertEqualMessage(Climb.START_ALT + Climb.netAt(Climb.count()), 1580, "the top");
        return true;
    }

    (:test)
    function useApproachIsItsOwnPart(logger as Logger) as Boolean {
        Climb.use(demo(), :approach);
        Test.assertEqualMessage(Climb.count(), 1, "sections");
        Test.assertEqualMessage(Climb.totalD(), 120, "length");
        Test.assertEqualMessage(Climb.START_ALT, 1270, "start altitude");
        Test.assertEqualMessage(Climb.EXIT_AT.size(), 0, "no exits");
        Test.assertEqualMessage(Climb.DANGER_AT.size(), 0, "no dangers");
        return true;
    }

    (:test)
    function missingMinutesAreEstimated(logger as Logger) as Boolean {
        var data = WatchUi.loadResource(Rez.JsonData.route) as Dictionary;
        var sections = data["sections"] as Array<Dictionary>;
        sections[0].remove("min");
        Climb.use(Route.fromJson(data) as Route, :ferrata);
        // First wall, 35 m long and 90 m up: 18 minutes at 300 m an hour, plus half of the half minute
        // its length takes at 4 km an hour.
        Test.assertEqualMessage(Climb.MIN[0], 18, "estimated");
        Test.assertEqualMessage(Climb.MIN[1], 10, "kept");
        return true;
    }

    function stretch(fromD as Float, u as Float, lo as Float, hi as Float) as Void {
        var s = Climb.stretchAhead(fromD, u);
        Test.assertMessage(near(s[0], lo) && near(s[1], hi),
            "stretchAhead(" + fromD + ", " + u + ") is " + s + ", not [" + lo + ", " + hi + "]");
    }

    (:test)
    function stretchAheadOnClimb(logger as Logger) as Boolean {
        Climb.use(made([[100, 100]]), :ferrata);
        stretch(0.0, 50.0, 50.0, 50.0);
        return true;
    }

    (:test)
    function stretchAheadOnTraverse(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [200, 0], [100, 100]]), :ferrata);
        stretch(0.0, 100.0, 100.0, 300.0);
        return true;
    }

    (:test)
    function stretchAheadNeverBehind(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [200, 0], [100, 100]]), :ferrata);
        stretch(250.0, 100.0, 250.0, 300.0);
        // Below, on a traverse that then climbs: the place stays, over the rest of the traverse.
        stretch(250.0, 40.0, 250.0, 300.0);
        return true;
    }

    (:test)
    function stretchAheadAcrossDescent(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [50, -50], [100, 100]]), :ferrata);
        // At 160 the route is 60 m up, climbing the third section: 75 m is 15 m further.
        stretch(160.0, 75.0, 175.0, 175.0);
        return true;
    }

    // A reading above the next high point stops there, before the dip: not past it, not at the top.
    (:test)
    function stretchAheadOvershootStopsAtHighPoint(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [100, -50], [100, 0]]), :ferrata);
        stretch(90.0, 105.0, 100.0, 100.0);
        Climb.use(made([[100, 100], [100, -50], [100, 100]]), :ferrata);
        stretch(100.0, 101.0, 100.0, 100.0);
        // Above the top: the top.
        Climb.use(made([[100, 100]]), :ferrata);
        stretch(50.0, 150.0, 100.0, 100.0);
        return true;
    }

    // A reading falling on a climb does not move the place, even with lower ground further on.
    (:test)
    function stretchAheadFallOnClimbStays(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [100, -100], [100, 100]]), :ferrata);
        stretch(50.0, 49.0, 50.0, 50.0);
        return true;
    }

    // A reading below the place, the route ahead rising a few metres to a crest and then going down:
    // the climber may have passed the crest between two readings (#100: the demo's Dihedral, after the
    // Ledge traverse), so the stretch runs on down the descent and time carries the place over; the
    // place itself stays (the review of #101). A longer rise keeps the stretch at the place, as on a
    // climb; and the same for a trough.
    (:test)
    function stretchAheadOverACrestJustAhead(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [100, -100], [100, 100]]), :ferrata);
        // 2 m below the crest; the reading 90: on to 10 m down the other side.
        stretch(98.0, 90.0, 98.0, 110.0);
        // Past the low point it stops there.
        stretch(98.0, -10.0, 98.0, 200.0);
        // 10 m below the crest: a reading falling on a climb.
        stretch(90.0, 80.0, 90.0, 90.0);
        // A flat stretch between the rise and the crest is crossed too.
        Climb.use(made([[100, 100], [20, 0], [10, 3], [100, -100]]), :ferrata);
        stretch(99.0, 50.0, 99.0, 183.0);
        // No descent after the crest: the place stays.
        Climb.use(made([[100, 100], [100, 0]]), :ferrata);
        stretch(98.0, 90.0, 98.0, 98.0);
        // The same for a trough: a reading above the place, the route ahead going down 2 m before it
        // climbs, runs on to 8 m up the climb after it; 10 m down, the place stays.
        Climb.use(made([[100, 100], [100, -100], [100, 100]]), :ferrata);
        stretch(198.0, 10.0, 198.0, 210.0);
        stretch(190.0, 20.0, 190.0, 190.0);
        return true;
    }

    // A reading a little off near a crest never moves the place over it (the review of #101: a reading
    // 0.5 m low, 2 m under a gentle crest 30 m ahead, jumped the place 33 m down the far side, and a
    // 20 m drop of the weather near a crest of at most CREST put it 20 m down). The stretch runs over
    // the crest, so time alone carries the place on.
    (:test)
    function stretchAheadNoJumpOverACrest(logger as Logger) as Boolean {
        // Up 4 m in 60 to a crest at 160 m, 104 m up, then down 40 m in 50.
        Climb.use(made([[100, 100], [60, 4], [50, -40], [100, 100]]), :ferrata);
        // At 130 m, 102 m up; the reading 101.5: the place stays, the stretch to 101.5 m beyond.
        stretch(130.0, 101.5, 130.0, 163.125);
        // A 20 m drop 2 m under a crest.
        Climb.use(made([[100, 100], [100, -100]]), :ferrata);
        stretch(98.0, 78.0, 98.0, 122.0);
        // Through the tracker: the place moves on only by time, at the climber's pace.
        var t = new Tracker(made([[100, 100], [60, 4], [50, -40], [100, 100]]));
        t.start(:head, new Reading(1000.0, null, null, 0));
        t.d = 130.0;
        t.update(new Reading(1101.5, null, null, 6));
        Test.assertMessage(t.d > 130.0 && t.d < 133.0, "moved by time only, d " + t.d);
        return true;
    }

    // A reading that reads the same either side of a trough or crest just ahead: the stretch runs over
    // it to where the route is back at that height, so time moves the place past it (#100: the demo's
    // whole-metre readings read 11 m on the Dihedral's last metre down and on the Band's first 15 m, a
    // metre in 15, and the place stayed a metre above the foot while the demo went 17 m up the Band).
    // A deeper turn, or one the route never comes back from, keeps it.
    (:test)
    function stretchAheadOverATurnAtTheSameHeight(logger as Logger) as Boolean {
        // Down 64 m in 64, then up 10 m in 160, a metre in 16.
        Climb.use(made([[64, 64], [64, -64], [160, 10]]), :ferrata);
        // A metre above the foot, reading the same: up to a metre up the climb after it, 16 m on.
        stretch(127.0, 1.0, 127.0, 144.0);
        // Followed down to 2 m above the foot: on to 2 m up the climb.
        stretch(64.0, 2.0, 126.0, 160.0);
        // 6 m above the foot: more than CREST, the place stays.
        stretch(122.0, 6.0, 122.0, 122.0);
        // A crest 2 m above, over a flat top, down to the same height.
        Climb.use(made([[64, 64], [16, 0], [64, -64]]), :ferrata);
        stretch(62.0, 62.0, 62.0, 82.0);
        // No way down after the crest: the place stays.
        Climb.use(made([[64, 64], [64, 0]]), :ferrata);
        stretch(62.0, 62.0, 62.0, 62.0);
        // Back at the height onto a flat stretch: over it too.
        Climb.use(made([[32, -2], [32, 2], [64, 0], [64, 64]]), :ferrata);
        stretch(0.0, 0.0, 0.0, 128.0);
        return true;
    }

    // On a real descent the place follows the reading down, and no further than the low point.
    (:test)
    function stretchAheadFollowsDescent(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [100, -100], [100, 100]]), :ferrata);
        stretch(100.0, 70.0, 130.0, 130.0);
        stretch(130.0, 40.0, 160.0, 160.0);
        stretch(160.0, -10.0, 200.0, 200.0);
        stretch(200.0, 30.0, 230.0, 230.0);
        // A flat start, then down: followed down.
        Climb.use(made([[100, 0], [100, -100]]), :ferrata);
        stretch(50.0, -20.0, 120.0, 120.0);
        return true;
    }

    (:test)
    function stretchAheadAtTheEnd(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [100, -100], [100, 100]]), :ferrata);
        stretch(300.0, 50.0, 300.0, 300.0);
        stretch(300.0, 150.0, 300.0, 300.0);
        return true;
    }

    (:test)
    function gainedIgnoresDescent(logger as Logger) as Boolean {
        Climb.use(made([[100, 100], [50, -50], [100, 100]]), :ferrata);
        Test.assertEqualMessage(Climb.totalU(), 200, "gained");
        Test.assertEqualMessage(Climb.netAt(3), 150, "net");
        Test.assertMessage(near(Climb.netAtDistance(125.0), 75.0), "net mid-descent");
        return true;
    }

    (:test)
    function minuteAtDistanceMidSection(logger as Logger) as Boolean {
        Climb.use(demo(), :ferrata);
        // First wall: 35 m in 20 minutes; Ledge: 10 m in 10.
        Test.assertMessage(near(Climb.minuteAtDistance(17.5), 10.0), "first wall");
        Test.assertMessage(near(Climb.minuteAtDistance(40.0), 25.0), "ledge");
        Test.assertMessage(near(Climb.minuteAtDistance(640.0), Climb.totalM().toFloat()), "top");
        return true;
    }

    // A fresh, valid route source with an approach, for the shape and fallback tests to change.
    function source() as Dictionary {
        return {"format" => 1, "units" => "m", "id" => "t", "name" => "Test", "short" => "Test",
            "approach" => [
                {"len" => 100, "up" => 10, "grade" => 0, "min" => 10, "name" => "A1", "side" => 0.0},
                {"len" => 50, "up" => 10, "grade" => 0, "name" => "A2", "side" => 0.0}],
            "sections" => [
                {"len" => 40, "up" => 30, "grade" => 6, "min" => 10, "name" => "S1", "side" => 0.5},
                {"len" => 60, "up" => 50, "grade" => 7, "min" => 10, "name" => "S2", "side" => -0.5}],
            "points" => [
                {"kind" => "approach", "at" => -150, "alt" => 1000, "type" => "Top station", "name" => "Start"},
                {"kind" => "exit", "at" => -50, "name" => "Approach exit"},
                {"kind" => "danger", "at" => -60, "name" => "Approach danger"},
                {"kind" => "head", "at" => 0, "alt" => 1020, "name" => "Head"},
                {"kind" => "danger", "at" => 70, "name" => "Danger"},
                {"kind" => "top", "at" => 100, "alt" => 1100, "name" => "Top"},
                {"kind" => "hut", "alt" => 1050}]};
    }

    function point(data as Dictionary, kind as String) as Dictionary {
        var points = data["points"] as Array<Dictionary>;
        for (var i = 0; i < points.size(); i++) {
            if (kind.equals(points[i]["kind"] as Object?)) { return points[i]; }
        }
        return {};
    }

    (:test)
    function approachPointsAreShifted(logger as Logger) as Boolean {
        var r = Route.fromJson(source()) as Route;
        Climb.use(r, :approach);
        Test.assertEqualMessage(Climb.EXIT_AT.toString(), [1].toString(), "approach exit");
        Test.assertEqualMessage(Climb.EXIT_NAME.toString(), ["Approach exit"].toString(), "approach exit name");
        Test.assertEqualMessage(Climb.DANGER_AT.toString(), [90].toString(), "approach danger");
        Test.assertEqualMessage(Climb.START_ALT, 1000, "approach start");
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(Climb.EXIT_AT.size(), 0, "no exit on the ferrata");
        Test.assertEqualMessage(Climb.DANGER_AT.toString(), [70].toString(), "ferrata danger");
        Test.assertEqualMessage(Climb.START_ALT, 1020, "head");
        return true;
    }

    (:test)
    function unknownKindsAreIgnored(logger as Logger) as Boolean {
        // The hut has an alt but no at and no name: accepted, not a known point, not read by use.
        var r = Route.fromJson(source()) as Route;
        Test.assertEqualMessage(r.knownPoints().toString(), [0, 3, 5].toString(), "known points");
        Climb.use(r, :ferrata);
        return true;
    }

    (:test)
    function startAltitudeFallbacks(logger as Logger) as Boolean {
        // No head alt: the top's less the ferrata's net 80 m.
        var data = source();
        point(data, "head").remove("alt");
        var r = Route.fromJson(data) as Route;
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(Climb.START_ALT, 1020, "from the top");
        // Neither: the approach start's plus the approach's 20 m.
        point(data, "top").remove("alt");
        r = Route.fromJson(data) as Route;
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(Climb.START_ALT, 1020, "from the approach start");
        // No altitude anywhere: 0.
        point(data, "approach").remove("alt");
        r = Route.fromJson(data) as Route;
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(Climb.START_ALT, 0, "none");
        // The approach without its start's alt: the head's less the approach's 20 m.
        data = source();
        point(data, "approach").remove("alt");
        r = Route.fromJson(data) as Route;
        Test.assertMessage(!r.approachKnown(), "approach not known");
        Climb.use(r, :approach);
        Test.assertEqualMessage(Climb.START_ALT, 1000, "approach from the head");
        return true;
    }

    (:test)
    function minutesEstimateDownAndAlong(logger as Logger) as Boolean {
        // 100 m down at 500 m an hour, 12 minutes, plus half of 1.5 along: 12.75.
        Test.assertEqualMessage(Route.minutes({"len" => 100, "up" => -100}), 13, "down");
        // 400 m along at 4 km an hour.
        Test.assertEqualMessage(Route.minutes({"len" => 400, "up" => 0}), 6, "along");
        Test.assertEqualMessage(Route.minutes({"len" => 10, "up" => 0}), 1, "at least a minute");
        Test.assertEqualMessage(Route.minutes({"len" => 10, "up" => 0, "min" => 7}), 7, "given");
        return true;
    }

    (:test)
    function hardIsDAndAbove(logger as Logger) as Boolean {
        // S1 is C/D (6), not hard; S2 is D (7).
        Climb.use(Route.fromJson(source()) as Route, :ferrata);
        Test.assertEqualMessage(Climb.GRADE[0], 6, "C/D drawn as such");
        var st = new Climb.State(0.0);
        Test.assertEqualMessage(st.nextHard(), 1, "D is the next hard section");
        var data = source();
        var s2 = (data["sections"] as Array<Dictionary>)[1];
        s2["grade"] = 6;
        Climb.use(Route.fromJson(data) as Route, :ferrata);
        Test.assertEqualMessage(new Climb.State(0.0).nextHard(), -1, "C/D is not hard");
        return true;
    }

    // Each malformed shape returns null rather than crashing.
    (:test)
    function fromJsonRejectsMalformed(logger as Logger) as Boolean {
        Test.assertMessage(Route.fromJson(source()) != null, "the source is valid");
        var data, s;
        data = source(); data["points"] = [1]; Test.assertMessage(Route.fromJson(data) == null, "a point not a dictionary");
        data = source(); data["sections"] = [1]; Test.assertMessage(Route.fromJson(data) == null, "a section not a dictionary");
        data = source(); data["sections"] = []; Test.assertMessage(Route.fromJson(data) == null, "no sections");
        var grades = [13, -2, 12] as Array<Number>;
        for (var g = 0; g < grades.size(); g++) {
            data = source();
            var first = (data["sections"] as Array<Dictionary>)[0];
            first["grade"] = grades[g];
            Test.assertMessage((Route.fromJson(data) == null) == (g < 2), "grade " + grades[g] + ": only -1 to 12");
        }
        data = source(); data["approach"] = 1; Test.assertMessage(Route.fromJson(data) == null, "approach not a list");
        data = source(); ((data["sections"] as Array<Dictionary>)[0]).remove("grade");
        Test.assertMessage(Route.fromJson(data) == null, "a section without grade");
        data = source(); s = (data["sections"] as Array<Dictionary>)[0]; s["len"] = 10.5;
        Test.assertMessage(Route.fromJson(data) == null, "a fractional len");
        data = source(); s = (data["sections"] as Array<Dictionary>)[0]; s["min"] = "10";
        Test.assertMessage(Route.fromJson(data) == null, "min a string");
        data = source(); ((data["approach"] as Array<Dictionary>)[0]).remove("up");
        Test.assertMessage(Route.fromJson(data) == null, "an approach section without up");
        data = source(); point(data, "danger").remove("at");
        Test.assertMessage(Route.fromJson(data) == null, "a point without at");
        data = source(); point(data, "head")["alt"] = "1020";
        Test.assertMessage(Route.fromJson(data) == null, "alt a string");
        data = source(); point(data, "top")["lat"] = "46";
        Test.assertMessage(Route.fromJson(data) == null, "lat a string");
        data = source(); (data["points"] as Array<Dictionary>).add({"kind" => 3, "at" => 0});
        Test.assertMessage(Route.fromJson(data) == null, "kind not a string");
        data = source(); point(data, "approach").remove("type");
        Test.assertMessage(Route.fromJson(data) == null, "an approach point without its type");
        data = source(); point(data, "approach")["type"] = 3;
        Test.assertMessage(Route.fromJson(data) == null, "type not a string");
        data = source(); (data["points"] as Array<Dictionary>).add({"kind" => "landmark", "at" => 40, "alt" => 1050, "name" => "Ledge"});
        Test.assertMessage(Route.fromJson(data) == null, "a landmark without its type");
        point(data, "landmark")["type"] = "";
        Test.assertMessage(Route.fromJson(data) == null, "a landmark's type empty");
        point(data, "landmark")["type"] = "bridge";
        Test.assertMessage(Route.fromJson(data) != null, "a landmark with one");
        data = source(); point(data, "approach")["type"] = "";
        Test.assertMessage(Route.fromJson(data) == null, "the approach's type empty");
        return true;
    }

    // The approach's start by what it is (#121): the Start menu's row reads its type.
    (:test)
    function approachStartType(logger as Logger) as Boolean {
        Test.assertEqualMessage((Route.fromJson(source()) as Route).approachType(), "Top station", "its type");
        Test.assertEqualMessage(demo().approachType(), "Car park", "the demo's");
        return true;
    }

    // The types of a route's landmarks, in order.
    function landmarkTypes(r as Route) as Array<String> {
        var out = [] as Array<String>;
        for (var i = 0; i < r.points.size(); i++) {
            if ("landmark".equals(r.points[i]["kind"] as Object?)) { out.add(r.points[i]["type"] as String); }
        }
        return out;
    }

    // The bundled routes for the picker (#55, #141), from the owner's recordings: each loads, with its
    // source's totals. The Daubenhorn is the real route: 841 m gained, no section going down.
    (:test)
    function daubenhornLoads(logger as Logger) as Boolean {
        var loaded = Route.fromJson(WatchUi.loadResource(Rez.JsonData.daubenhorn) as Dictionary);
        Test.assertMessage(loaded != null, "loads");
        var r = loaded as Route;
        Test.assertEqualMessage(r.short, "Daubenhorn", "short");
        Test.assertEqualMessage(r.ascent(), 841, "gained height");
        Test.assertEqualMessage(r.guideMinutes(), 330, "guidebook minutes");
        Test.assertEqualMessage(r.approachType(), "Top station", "the approach's start");
        // Gemmi, head, bench, Obere Freiheit, bridge, Via Konst board, route book.
        Test.assertEqualMessage(r.knownPoints().toString(), [0, 1, 2, 3, 4, 6, 8].toString(), "known points");
        // The approach's start and the head have coordinates, so the approach has a track (#113).
        Test.assertEqualMessage(landmarkTypes(r).toString(), ["rest", "bridge", "sign"].toString(), "landmark types");
        // Neither the 2-rope bridge nor the Via Konst board has coordinates until a climb places them
        // (owner, 2026-11-28); the bench has.
        Test.assertMessage((r.points[4]["lat"] as Object?) == null && (r.points[6]["lat"] as Object?) == null, "bridge and board unplaced");
        Test.assertMessage((r.points[2]["lat"] as Object?) != null, "the bench placed");
        // The approach's track from the owner's recording (#143), thinned: from the Gemmi top station,
        // 0 m along it, to the head, 2400 m, the approach's length.
        var track = r.approachTrack();
        var n = track.size();
        Test.assertEqualMessage(n, 50, "approach track");
        Test.assertMessage(near(track[0][2], 0.0) && near(track[n - 1][2], 2400.0), "along " + track);
        Test.assertMessage(near(track[0][0], 46.39775) && near(track[0][1], 7.61545), "starts at the Gemmi");
        Test.assertMessage(near(track[n - 1][0], 46.39042) && near(track[n - 1][1], 7.61123), "ends at the head");
        for (var i = 1; i < n; i++) {
            Test.assertMessage(track[i][2] > track[i - 1][2], "along grows at " + i);
        }
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(Climb.count(), 14, "sections");
        Test.assertEqualMessage(Climb.totalU(), 841, "gained");
        Test.assertEqualMessage(Climb.totalD(), 1545, "length");
        Test.assertEqualMessage(Climb.START_ALT, 2070, "head");
        // Net as much as gained: nothing goes down. The route book's own altitude is 2912, a metre
        // above the head's 2070 and the sections' 841 (the tool allows 15).
        Test.assertEqualMessage(Climb.netAt(Climb.count()), 841, "net");
        Test.assertEqualMessage(r.points[r.point("top")]["alt"] as Number, 2912, "the route book");
        for (var i = 0; i < Climb.count(); i++) {
            Test.assertMessage(!Climb.descends(i), "section " + i + " " + Climb.NAME[i] + " climbs");
        }
        Test.assertEqualMessage(Climb.EXIT_AT.toString(), [5].toString(), "exits");
        Test.assertEqualMessage(Climb.EXIT_NAME.toString(), ["Obere Freiheit"].toString(), "exit names");
        Test.assertEqualMessage(Climb.DANGER_AT.toString(), [895, 1115].toString(), "dangers");
        Climb.use(r, :approach);
        Test.assertEqualMessage(Climb.totalD(), 2400, "approach length");
        Test.assertEqualMessage(Climb.START_ALT, 2348, "Gemmi top station");
        return true;
    }

    // The Sulzfluh: no exit, only climbing, and an approach from the Partnun car park P6.
    (:test)
    function sulzfluhLoads(logger as Logger) as Boolean {
        var loaded = Route.fromJson(WatchUi.loadResource(Rez.JsonData.sulzfluh) as Dictionary);
        Test.assertMessage(loaded != null, "loads");
        var r = loaded as Route;
        Test.assertEqualMessage(r.short, "Sulzfluh", "short");
        Test.assertEqualMessage(r.ascent(), 451, "gained height");
        Test.assertEqualMessage(r.guideMinutes(), 150, "guidebook minutes");
        Test.assertEqualMessage(r.approachType(), "Car park", "the approach's start");
        Test.assertEqualMessage(landmarkTypes(r).toString(), ["rest", "bridge", "bridge"].toString(), "landmark types");
        // No track in the file (its source has none, #143): the car park P6 and the head, 0 and 2778 m
        // along it.
        var track = r.approachTrack();
        Test.assertEqualMessage(track.size(), 2, "approach track");
        Test.assertMessage(near(track[0][2], 0.0) && near(track[1][2], 2778.0), "along " + track);
        Test.assertMessage(r.headPosition() != null, "the head's coordinates");
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(Climb.count(), 16, "sections");
        Test.assertEqualMessage(Climb.totalU(), 451, "gained");
        Test.assertEqualMessage(Climb.totalD(), 595, "length");
        Test.assertEqualMessage(Climb.START_ALT, 2366, "head");
        Test.assertEqualMessage(Climb.netAt(Climb.count()), 451, "net");
        Test.assertEqualMessage(r.points[r.point("top")]["alt"] as Number, 2817, "the summit");
        Test.assertEqualMessage(Climb.EXIT_AT.size(), 0, "no exits");
        Test.assertEqualMessage(Climb.DANGER_AT.toString(), [395, 500].toString(), "dangers");
        Climb.use(r, :approach);
        Test.assertEqualMessage(Climb.totalD(), 2778, "approach length");
        Test.assertEqualMessage(Climb.START_ALT, 1700, "Partnun");
        return true;
    }

    // The destination (#83), as the route tool writes it: [the walk in minutes, the ride, the emergency
    // number, the last departures by date range, [from, to, the minute of the day], from and to as
    // month * 100 + day]. The Daubenhorn's the Gemmi's cable car, by season; the Sulzfluh's the car at
    // Garstett P6, with no last departure; the demo's 13:30 all year.
    (:premium, :test)
    function theBundledDestinations(logger as Logger) as Boolean {
        var d = GradesTest.daubenhorn().destination as Array;
        Test.assertEqualMessage(d[0] as Float, 105.0, "the Daubenhorn's walk");
        Test.assertEqualMessage(d[1] as Symbol, :cable, "the cable car");
        Test.assertEqualMessage(d[2] as String, "144", "144");
        Test.assertEqualMessage((d[3] as Array).toString(), [[515, 625, 1020], [626, 912, 1080], [913, 1114, 1020]].toString(), "by season");
        d = GradesTest.sulzfluh().destination as Array;
        Test.assertEqualMessage(d[0] as Float, 150.0, "the Sulzfluh's walk");
        Test.assertEqualMessage(d[1] as Symbol, :car, "the car");
        Test.assertEqualMessage(d[2] as String, "1414", "1414");
        Test.assertMessage((d[3] as Object?) == null, "no last departure");
        d = demo().destination as Array;
        Test.assertEqualMessage(d[0] as Float, 20.0, "the demo's walk");
        Test.assertEqualMessage(d[1] as Symbol, :cable, "its cable car");
        Test.assertEqualMessage(d[2] as String, "112", "112");
        Test.assertEqualMessage((d[3] as Array).toString(), [[101, 1231, 810]].toString(), "13:30 all year");
        Test.assertMessage((source()["destination"] as Object?) == null && (Route.fromJson(source()) as Route).destination == null, "none without one");
        return true;
    }

    // A destination the app cannot read is left out, the route climbed without it (it feeds only pages
    // 22 to 27); one with only the walk and the ride is read, a bus too. An emergency number the page
    // cannot draw (more than four digits, a "+" the fonts lack; Codex on PR #302) is one it cannot read.
    (:premium, :test)
    function aBadDestinationIsLeftOut(logger as Logger) as Boolean {
        var good = {"name" => "Bus stop", "ride" => "bus", "walk" => 30} as Dictionary;
        var data = source();
        data["destination"] = good;
        var d = (Route.fromJson(data) as Route).destination as Array;
        Test.assertMessage((d[0] as Float) == 30.0 && (d[1] as Symbol) == :bus && (d[2] as Object?) == null && (d[3] as Object?) == null, "a bus, 30 minutes");
        var last = {"from" => "12-01", "to" => "02-28", "time" => "16:05"} as Dictionary;
        data["destination"] = {"name" => "Top station", "ride" => "cable car", "walk" => 5, "last" => [last], "sos" => "1414"};
        d = (Route.fromJson(data) as Route).destination as Array;
        Test.assertEqualMessage((d[3] as Array).toString(), [[1201, 228, 965]].toString(), "across the year end, 16:05");
        Test.assertEqualMessage(d[2] as String, "1414", "the number as written");
        var bad = [
            "Gemmi",
            {"ride" => "train", "walk" => 30},
            {"ride" => "bus"},
            {"ride" => "bus", "walk" => 0},
            {"ride" => "bus", "walk" => "30"},
            {"ride" => "bus", "walk" => 30, "sos" => 144},
            {"ride" => "bus", "walk" => 30, "sos" => "+41144"},
            {"ride" => "bus", "walk" => 30, "sos" => "12345"},
            {"ride" => "bus", "walk" => 30, "sos" => "1"},
            {"ride" => "bus", "walk" => 30, "sos" => "14 4"},
            {"ride" => "bus", "walk" => 30, "last" => "16:05"},
            {"ride" => "bus", "walk" => 30, "last" => ["16:05"]},
            {"ride" => "bus", "walk" => 30, "last" => [{"from" => "13-01", "to" => "02-28", "time" => "16:05"}]},
            {"ride" => "bus", "walk" => 30, "last" => [{"from" => "12-01", "to" => "02-0", "time" => "16:05"}]},
            {"ride" => "bus", "walk" => 30, "last" => [{"from" => "12-01", "to" => "02-28", "time" => "24:00"}]},
            {"ride" => "bus", "walk" => 30, "last" => [{"from" => "12-01", "to" => "02-28"}]},
            {"ride" => "bus", "walk" => 30, "last" => [{"from" => 1201, "to" => "02-28", "time" => "16:05"}]}] as Array;
        for (var i = 0; i < bad.size(); i++) {
            data = source();
            data["destination"] = bad[i];
            var r = Route.fromJson(data);
            Test.assertMessage(r != null, "destination " + i + ": the route still read");
            Test.assertMessage((r as Route).destination == null, "destination " + i + " left out");
        }
        return true;
    }
}
