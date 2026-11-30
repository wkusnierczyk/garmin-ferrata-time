using Toybox.Math;

import Toybox.Lang;
import Toybox.Test;

// A session that records what it was asked, in order ("start", "stop", "lap", "save", "discard"),
// and its fields by id.
class FakeSession extends FitSession {

    var log as Array<String> = [] as Array<String>;
    var made as Dictionary<Number, FitField> = {} as Dictionary<Number, FitField>;

    function initialize() {
        FitSession.initialize();
    }

    function start() as Void { log.add("start"); }

    function stop() as Void { log.add("stop"); }

    function addLap() as Void { log.add("lap"); }

    function save() as Void { log.add("save"); }

    function discard() as Void { log.add("discard"); }

    function field(name as String, id as Number, type as Number, mesg as Number, count as Number, units as String) as FitField {
        var f = new FitField();
        made[id] = f;
        return f;
    }
}

// A feed on the sensors' path with the test's input, whose recorder writes a fake session; or the
// demo's, which records nothing. sessions counts the sessions made.
class RecFeed extends Feed {

    var set as SetInput;
    var wants as Boolean;
    var session as FakeSession? = null;
    var sessions as Number = 0;

    function initialize(r as Route, isDemo as Boolean) {
        set = new SetInput();
        wants = isDemo;
        Feed.initialize(r);
    }

    function wantsDemo() as Boolean { return wants; }

    function newInput(isDemo as Boolean) as Input { return isDemo ? Feed.newInput(isDemo) : set; }

    function newSession(name as String) as FitSession {
        var s = new FakeSession();
        session = s;
        sessions++;
        return s;
    }
}

// The climb recorded as a Garmin activity (#53): the session's timer follows the climb, a lap at the
// head, Save and Discard reach it, never in the demo or a replay build; and the custom fields: the
// section and the place each tick, the calibrations' error, and the usage. On the demo route, as
// FlowTest: the approach from the Car park (1270 m, 120 m before the head), the head at 1290 m, the
// Bench at 390 m and 1310 m, the top at 640 m and 1580 m; the watch reads 1290 m unless a test says
// otherwise.
module RecorderTest {

    const HEAD = 1;
    const BENCH = 4;
    const TOP = 7;

    function feed() as RecFeed {
        return new RecFeed(RouteTest.demo(), false);
    }

    function log(f as RecFeed) as String {
        var s = f.session;
        return s != null ? s.log.toString() : "no session";
    }

    function value(f as RecFeed, id as Number) as Object? {
        var s = f.session;
        if (s == null) { return null; }
        var field = s.made[id];
        return field != null ? field.value : null;
    }

    // A whole number field's value; -99999 when it has none.
    function num(f as RecFeed, id as Number) as Number {
        var v = value(f, id);
        return v instanceof Number ? v : -99999;
    }

    function near(a as Float, b as Float, e as Float) as Boolean {
        var x = a - b;
        return x <= e && x >= -e;
    }

    // Only a feed that may record (the sensors, outside a replay build) records.
    function records(f as RecFeed) as Boolean {
        if (!f.records()) { return false; }
        Test.assertMessage(f.recorder instanceof Recorder, "a recorder");
        return true;
    }

    // The approach and the ferrata, a lap each: the timer starts at the start, a lap at the head.
    (:test)
    function approachThenAscentMakesTwoLaps(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        if (!records(f)) { return true; }
        f.startAscent();
        f.end(-1);
        f.save();
        Test.assertEqualMessage(log(f), ["start", "lap", "stop", "save"].toString(), "the session");
        Test.assertMessage(!(f.recorder instanceof Recorder), "nothing recorded on the ready screen");
        return true;
    }

    // Start from head in the pause menu: the timer runs again, and the ferrata's lap follows.
    (:test)
    function startAscentWhilePausedStartsTheTimerThenTheLap(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        if (!records(f)) { return true; }
        f.pause();
        f.startAscent();
        Test.assertEqualMessage(log(f), ["start", "stop", "start", "lap"].toString(), "the session");
        return true;
    }

    // A pause stops the activity's timer, Continue starts it again; an end stops it, Resume on the
    // summary leaves it stopped (the climb is paused).
    (:test)
    function pauseStopsTimer(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        if (!records(f)) { return true; }
        f.pause();
        f.resume();
        f.end(-1);
        f.unend();
        Test.assertEqualMessage(log(f), ["start", "stop", "start", "stop"].toString(), "the session");
        f.resume();
        f.end(TOP);
        f.save();
        Test.assertEqualMessage(log(f), ["start", "stop", "start", "stop", "start", "stop", "save"].toString(), "saved");
        return true;
    }

    // The pause menu's Discard (#158) drops a climb that never ended: the timer is already stopped,
    // the session discarded, never saved.
    (:test)
    function discardWhilePausedDiscards(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        if (!records(f)) { return true; }
        f.pause();
        f.discard();
        Test.assertEqualMessage(log(f), ["start", "stop", "discard"].toString(), "the session");
        return true;
    }

    // The demo never makes a session, whatever it does.
    (:test)
    function demoNeverCreatesSession(logger as Logger) as Boolean {
        var f = new RecFeed(RouteTest.demo(), true);
        f.start(:approachPoint);
        Test.assertMessage(!(f.recorder instanceof Recorder), "the demo's recorder records nothing");
        f.startAscent();
        for (var k = 0; k < 10; k++) { f.tick(); }
        f.end(-1);
        f.save();
        Test.assertEqualMessage(f.sessions, 0, "no session");
        return true;
    }

    // A feed on the sensors records unless the build is a replay (Feed.records); nothing is recorded
    // before the start.
    (:test)
    function sensorsRecordOutsideAReplay(logger as Logger) as Boolean {
        var f = feed();
        Test.assertMessage(!(f.recorder instanceof Recorder), "nothing before the start");
        f.start(:head);
        Test.assertEqualMessage(f.recorder instanceof Recorder, f.records(), "a recorder as records() says");
        Test.assertEqualMessage(f.sessions, f.records() ? 1 : 0, "sessions");
        return true;
    }

    // Each tick, the section (0 on the approach, the ferrata's from 1) and the place, metres from the
    // head: negative on the approach.
    (:test)
    function sampleWritesSectionAndPlace(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        if (!records(f)) { return true; }
        f.tick();
        Test.assertEqualMessage(num(f, Recorder.F_SECTION), 0, "section on the approach");
        Test.assertEqualMessage(num(f, Recorder.F_PLACE), -120, "place at the approach's start");
        f.startAscent();
        f.tracker.d = 390.0;
        f.tick();
        Test.assertMessage((value(f, Recorder.F_SECTION) as Number) >= 1, "a ferrata section: " + value(f, Recorder.F_SECTION));
        Test.assertEqualMessage(num(f, Recorder.F_PLACE), Math.round(f.tracker.d).toNumber(), "place on the ferrata");
        Test.assertMessage(near(value(f, Recorder.F_OFFSET) as Float, 0.0, 0.01), "offset " + value(f, Recorder.F_OFFSET));
        return true;
    }

    // At a landmark the error: the landmark's at less the estimate, the offset's change, and the time
    // since the start's calibration.
    (:test)
    function calibrationAtALandmarkRecordsItsError(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        if (!records(f)) { return true; }
        f.set.t += 600;
        f.set.alt = 1300.0;
        f.pause();
        f.tracker.d = 350.0;
        f.calibrateAt(BENCH);
        Test.assertEqualMessage(num(f, Recorder.F_CALS), 1, "one calibration");
        Test.assertEqualMessage(num(f, Recorder.F_CAL_JUMP), 40, "the place moved 40 m on");
        Test.assertMessage(near(value(f, Recorder.F_CAL_CHANGE) as Float, 10.0, 0.01), "offset change " + value(f, Recorder.F_CAL_CHANGE));
        Test.assertEqualMessage(num(f, Recorder.F_CAL_SINCE), 600, "10 minutes since the start");
        return true;
    }

    // At the head from the approach, the error is the approach's metres the estimate had left; to an
    // altitude, the place's move and the offset's change, timed from the calibration before.
    (:test)
    function headAndAltitudeCalibrations(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        if (!records(f)) { return true; }
        f.tracker.d = 100.0;
        f.set.t += 300;
        f.startAscent();
        Test.assertEqualMessage(num(f, Recorder.F_CAL_JUMP), 20, "20 m of the approach left");
        Test.assertEqualMessage(num(f, Recorder.F_CAL_SINCE), 300, "5 minutes on the approach");
        f.set.t += 120;
        f.pause();
        f.calibrateTo(1310.0);
        Test.assertEqualMessage(num(f, Recorder.F_CALS), 2, "two calibrations");
        Test.assertMessage(near(value(f, Recorder.F_CAL_CHANGE) as Float, 20.0, 0.01), "offset change " + value(f, Recorder.F_CAL_CHANGE));
        Test.assertEqualMessage(num(f, Recorder.F_CAL_SINCE), 120, "2 minutes since the head");
        f.end(-1);
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_AT_LANDMARK), 1, "at a landmark: the head");
        Test.assertEqualMessage(num(f, Recorder.F_AT_ALTITUDE), 1, "to an altitude");
        return true;
    }

    // A GPS prompt is taken when the climber calibrates at its point, else ignored; menus opened and
    // the time on each screen are counted, and all reach the summary at Save.
    (:test)
    function usageReachesTheSummary(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        if (!records(f)) { return true; }
        var r = f.recorder;
        r.prompted(BENCH);
        f.pause();
        f.calibrateAt(BENCH);
        r.prompted(TOP);
        f.pause();
        f.resume();
        r.menuOpened();
        r.menuOpened();
        r.onScreen(1, 61000);
        r.onScreen(1, 1000);
        r.onScreen(Recorder.SLOT_APPROACH, 5000);
        r.onScreen(99, 1000);
        f.end(-1);
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_PROMPTS_TAKEN), 1, "taken");
        Test.assertEqualMessage(num(f, Recorder.F_PROMPTS_IGNORED), 1, "ignored");
        Test.assertEqualMessage(num(f, Recorder.F_MENUS), 2, "menus");
        var secs = value(f, Recorder.F_SCREEN_TIME) as Array<Number>;
        Test.assertEqualMessage(secs.size(), Recorder.SLOTS, "a slot a screen");
        Test.assertEqualMessage(secs[1], 62, "page 1");
        Test.assertEqualMessage(secs[0], 5, "the approach's screen");
        return true;
    }

    // The flow counts the menus the climber opens (the pause menu, page 20's) and the GPS prompts, not
    // the menus a prompt opens.
    (:test)
    function flowCountsMenusAndPrompts(logger as Logger) as Boolean {
        var f = new RecFeed(RouteTest.demo(), false);
        var fl = new UnitsFlow(f, false);
        f.start(:head);
        if (!records(f)) { return true; }
        // Start pauses and opens the menu, Back closes it, Start opens it again, Continue resumes.
        fl.press(:start);
        fl.press(:back);
        fl.press(:start);
        fl.press(:start);
        Test.assertMessage(fl.openPageMenu(Pages.GRADES_PAGE), "page 20's menu");
        fl.press(:back);
        Test.assertMessage(fl.nearLandmark(BENCH), "the Bench prompts");
        var r = f.recorder as Recorder;
        Test.assertEqualMessage(r.menus, 3, "the pause menu, again, and page 20's");
        Test.assertEqualMessage(r.prompts, 1, "one prompt");
        Test.assertEqualMessage(r.promptedAt, BENCH, "at the Bench");
        return true;
    }

    // A test's view has a feed whose sessions record nothing (Feed.newSession): only the app's view,
    // AppView, makes the app's feed, so no test leaves a real activity running in the simulator.
    (:test)
    function aTestsViewNeverRecordsForReal(logger as Logger) as Boolean {
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, r);
        var f = v.feed as Feed;
        Test.assertMessage(!(f instanceof AppFeed), "not the app's feed");
        f.start(:head);
        var rec = f.recorder;
        if (rec instanceof Recorder) {
            Test.assertMessage(!(rec.session instanceof FakeSession), "the base session");
        }
        f.discard();
        f.stop();
        return true;
    }
}
