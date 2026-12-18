using Toybox.Math;
using Toybox.WatchUi;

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

    // The lap fields (offset, drift) each lap was written with: at each addLap, and the last at save.
    var laps as Array<Array<Float> > = [] as Array<Array<Float> >;

    function addLap() as Void {
        log.add("lap");
        laps.add(lapFields());
    }

    function lapFields() as Array<Float> {
        var o = made[Recorder.F_LAP_OFFSET], dr = made[Recorder.F_LAP_DRIFT];
        var ov = o != null ? o.value : null, dv = dr != null ? dr.value : null;
        return [ov instanceof Float ? ov : -9999.0, dv instanceof Float ? dv : -9999.0] as Array<Float>;
    }

    // Whether a save succeeds.
    var saves as Boolean = true;

    function save() as Boolean {
        log.add("save");
        laps.add(lapFields());
        return saves;
    }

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
    // Whether it records as a feed on the sensors outside a replay, in every build, so the recording's
    // tests run in the replay build too; false leaves it to Feed.records.
    var forced as Boolean = true;

    function initialize(r as Route, isDemo as Boolean) {
        set = new SetInput();
        wants = isDemo;
        Feed.initialize(r);
    }

    function wantsDemo() as Boolean { return wants; }

    function newInput(isDemo as Boolean) as Input { return isDemo ? Feed.newInput(isDemo) : set; }

    function records() as Boolean { return forced ? !demo : Feed.records(); }

    // The activity's clock: the test's input's time, which the tests move on.
    function clock() as Number { return set.t; }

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

    // A view whose feed is a RecFeed, recording to a fake session.
    function recView() as View {
        var r = RouteTest.demo();
        return new View([Routes.entry(r)] as Array<RouteEntry>, 0, new RecFeed(r, false));
    }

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

    // The feed records (RecFeed forces it, in every build): its recorder is a Recorder on a session.
    function records(f as RecFeed) as Void {
        Test.assertMessage(f.recorder instanceof Recorder, "a recorder");
        Test.assertEqualMessage(f.sessions, 1, "one session");
    }

    // The approach and the ferrata, a lap each: the timer starts at the start, a lap at the head.
    (:test)
    function approachThenAscentMakesTwoLaps(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        records(f);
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
        records(f);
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
        records(f);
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
        records(f);
        f.pause();
        f.discard();
        Test.assertEqualMessage(log(f), ["start", "stop", "discard"].toString(), "the session");
        return true;
    }

    // The demo never makes a session, whatever it does.
    (:test)
    function demoNeverCreatesSession(logger as Logger) as Boolean {
        var f = new RecFeed(RouteTest.demo(), true);
        f.forced = false;
        f.start(:approachPoint);
        Test.assertMessage(!(f.recorder instanceof Recorder), "the demo's recorder records nothing");
        f.startAscent();
        for (var k = 0; k < 10; k++) { f.tick(); }
        f.end(-1);
        f.save();
        Test.assertEqualMessage(f.sessions, 0, "no session");
        return true;
    }

    // Ferrata Premium's feed on the sensors records (Feed.records, not RecFeed's): a Recorder and one
    // session from the start, none before.
    (:test, :premium, :noreplay)
    function sensorsRecord(logger as Logger) as Boolean {
        var f = new RecFeed(RouteTest.demo(), false);
        f.forced = false;
        Test.assertMessage(f.records(), "the sensors record");
        Test.assertMessage(!(f.recorder instanceof Recorder), "nothing before the start");
        f.start(:head);
        Test.assertMessage(f.recorder instanceof Recorder, "a recorder");
        Test.assertEqualMessage(f.sessions, 1, "one session");
        return true;
    }

    // Lite's feed on the sensors records nothing (#255, #295): no Recorder, no session, from the start
    // to the end; the summary's Save is tagged Premium and inert (FlowTest), so nothing is ever saved.
    (:test, :lite, :noreplay)
    function liteNeverRecords(logger as Logger) as Boolean {
        var f = new RecFeed(RouteTest.demo(), false);
        f.forced = false;
        Test.assertMessage(!f.records(), "Lite does not record");
        f.start(:head);
        Test.assertMessage(!(f.recorder instanceof Recorder), "no recorder");
        for (var k = 0; k < 5; k++) { f.tick(); }
        f.pause();
        f.resume();
        f.end(-1);
        f.discard();
        Test.assertEqualMessage(f.sessions, 0, "no session");
        return true;
    }

    // A replay build never records, though its input is on the sensors' path (#57).
    (:test, :replay)
    function aReplayNeverRecords(logger as Logger) as Boolean {
        var f = new RecFeed(RouteTest.demo(), false);
        f.forced = false;
        Test.assertMessage(!f.records(), "a replay does not record");
        f.start(:head);
        Test.assertMessage(!(f.recorder instanceof Recorder), "no recorder");
        Test.assertEqualMessage(f.sessions, 0, "no session");
        return true;
    }

    // Each tick, the section (0 on the approach, the ferrata's from 1) and the place, metres from the
    // head: negative on the approach.
    (:test)
    function sampleWritesSectionAndPlace(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        records(f);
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
        records(f);
        f.set.t += 600;
        f.set.alt = 1300.0;
        f.pause();
        f.tracker.d = 350.0;
        f.calibrateAt(BENCH);
        Test.assertEqualMessage(num(f, Recorder.F_CALS), 2, "the head's at the start, then the Bench");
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
        records(f);
        f.tracker.d = 100.0;
        f.set.t += 300;
        f.startAscent();
        Test.assertEqualMessage(num(f, Recorder.F_CAL_JUMP), 20, "20 m of the approach left");
        Test.assertEqualMessage(num(f, Recorder.F_CAL_SINCE), 300, "5 minutes on the approach");
        f.set.t += 120;
        f.pause();
        f.calibrateTo(1310.0);
        Test.assertEqualMessage(num(f, Recorder.F_CALS), 3, "the approach's start, the head, the altitude");
        Test.assertMessage(near(value(f, Recorder.F_CAL_CHANGE) as Float, 20.0, 0.01), "offset change " + value(f, Recorder.F_CAL_CHANGE));
        Test.assertEqualMessage(num(f, Recorder.F_CAL_SINCE), 120, "2 minutes since the head");
        f.end(-1);
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_AT_LANDMARK), 2, "at a landmark: the approach's start and the head");
        Test.assertEqualMessage(num(f, Recorder.F_AT_ALTITUDE), 1, "to an altitude");
        return true;
    }

    // A GPS prompt is taken when the climber calibrates at its point, else ignored; menus opened and
    // the time on each screen are counted, and all reach the summary at Save.
    (:test)
    function usageReachesTheSummary(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        records(f);
        var r = f.recorder;
        r.prompted(BENCH);
        f.pause();
        f.calibrateAt(BENCH);
        r.prompted(TOP);
        f.pause();
        f.resume();
        r.menuOpened(true);
        r.menuOpened(true);
        r.menuOpened(false);
        r.onScreen(1, 61000);
        r.onScreen(1, 1000);
        r.onScreen(Recorder.SLOT_APPROACH, 5000);
        r.onScreen(99, 1000);
        f.end(-1);
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_PROMPTS_TAKEN), 1, "taken");
        Test.assertEqualMessage(num(f, Recorder.F_PROMPTS_IGNORED), 1, "ignored");
        Test.assertEqualMessage(num(f, Recorder.F_PAUSE_MENUS), 2, "pause menus");
        Test.assertEqualMessage(num(f, Recorder.F_OTHER_MENUS), 1, "other menus");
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
        records(f);
        // Start pauses and opens the menu, Back closes it, Start opens it again, Continue resumes.
        fl.press(:start);
        fl.press(:back);
        fl.press(:start);
        fl.press(:start);
        Test.assertMessage(fl.openPageMenu(Pages.GRADES_PAGE), "page 20's menu");
        fl.press(:back);
        Test.assertMessage(fl.nearLandmark(BENCH), "the Bench prompts");
        var r = f.recorder as Recorder;
        Test.assertEqualMessage(r.pauseMenus, 2, "the pause menu, and again");
        Test.assertEqualMessage(r.otherMenus, 1, "page 20's");
        Test.assertEqualMessage(r.prompts, 1, "one prompt");
        Test.assertEqualMessage(r.promptedAt, BENCH, "at the Bench");
        return true;
    }

    // A test's view has a feed whose sessions record nothing (Feed.newSession): only the app's view,
    // AppView, makes the app's feed, so no test leaves a real activity running in the simulator.
    (:test)
    function aTestsViewNeverRecordsForReal(logger as Logger) as Boolean {
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r));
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

    // A prompt at the top, the climber ending there: taken, not ignored (review of #177).
    (:test)
    function anEndAtThePromptedPointTakesThePrompt(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        var r = f.recorder as Recorder;
        r.prompted(TOP);
        f.pause();
        f.end(TOP);
        Test.assertEqualMessage(r.taken, 1, "taken");
        r.prompted(BENCH);
        f.unend();
        f.end(-1);
        Test.assertEqualMessage(r.taken, 1, "an end here takes no prompt");
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_PROMPTS_IGNORED), 1, "the Bench's ignored");
        return true;
    }

    // The time on each screen goes to the screen the view shows (View.timeScreen): the approach's own
    // in slot 0, a page in its number's slot; nothing while a menu covers it, nor before the start.
    (:test)
    function timeGoesToTheScreenShown(logger as Logger) as Boolean {
        var v = recView();
        var f = v.feed as RecFeed, fl = v.flow as FlowMenus;
        v.tick();
        f.start(:approachPoint);
        var r = f.recorder as Recorder, ms = v.tickMs();
        Test.assertEqualMessage(r.screenMs[Recorder.SLOT_APPROACH], 0, "nothing before the start");
        v.tick();
        Test.assertEqualMessage(r.screenMs[Recorder.SLOT_APPROACH], ms, "the approach's screen");
        v.nextPage(1);
        v.tick();
        var slot = Pages.pageAt(v.page) + 1;
        Test.assertEqualMessage(r.screenMs[slot], ms, "page " + slot);
        v.press(:start);
        v.tick();
        Test.assertEqualMessage(r.screenMs[slot], ms, "nothing under the pause menu");
        Test.assertEqualMessage(r.screenMs[Recorder.SLOT_APPROACH], ms, "nor to the approach's screen");
        fl.press(:back);
        v.tick();
        Test.assertEqualMessage(r.screenMs[slot], 2 * ms, "paused, the page again");
        f.discard();
        f.stop();
        return true;
    }

    // Pages 16L to 19L (#202): their time in slots 38 to 41, after page 37's.
    (:test)
    function leftPagesTimeInTheirSlots(logger as Logger) as Boolean {
        var v = recView();
        var f = v.feed as RecFeed;
        v.tick();
        f.start(:approachPoint);
        var r = f.recorder as Recorder, ms = v.tickMs();
        // From the approach's own screen to the pages, as the climber pages.
        v.nextPage(1);
        for (var k = 0; k < 4; k++) {
            v.page = Pages.LEFT_PAGE + k;
            v.tick();
            Test.assertEqualMessage(r.screenMs[38 + k], ms, "page " + (16 + k) + "L in slot " + (38 + k));
        }
        Test.assertEqualMessage(Recorder.SLOTS, 43, "four slots more, and page 32P's");
        f.discard();
        f.stop();
        return true;
    }

    // Page 32P (#209): its time in slot 42, after pages 16L to 19L's.
    (:test)
    function plainPageTimeInItsSlot(logger as Logger) as Boolean {
        var v = recView();
        var f = v.feed as RecFeed;
        v.tick();
        f.start(:approachPoint);
        var r = f.recorder as Recorder, ms = v.tickMs();
        v.nextPage(1);
        v.page = Pages.PLAIN_PAGE;
        v.tick();
        Test.assertEqualMessage(r.screenMs[42], ms, "page 32P in slot 42");
        Test.assertEqualMessage(Pages.PLAIN + 1, 42, "Pages.PLAIN, plus 1");
        f.discard();
        f.stop();
        return true;
    }

    // The head's offer counts as a prompt (FlowMenus.offerHead), taken by Start from head; holding Up
    // off page 20 opens the Ask list (#232), a menu opened (Delegate.onMenu).
    (:test)
    function headOfferAndAskAreCounted(logger as Logger) as Boolean {
        var v = recView();
        var f = v.feed as RecFeed, fl = v.flow as FlowMenus, del = new Delegate(v);
        f.start(:approachPoint);
        var r = f.recorder as Recorder;
        Test.assertMessage(fl.offerHead(), "the head offered");
        Test.assertEqualMessage(r.prompts, 1, "a prompt");
        Test.assertEqualMessage(r.promptedAt, f.route.point("head"), "at the head");
        fl.menu = null;
        f.startAscent();
        Test.assertEqualMessage(r.taken, 1, "taken by Start from head");
        v.page = 0;
        Test.assertMessage(del.onMenu(), "Ask");
        Test.assertEqualMessage((fl.menu as FlowMenu).id, :ask, "the Ask list shown");
        Test.assertEqualMessage(r.otherMenus, 1, "another menu opened");
        Test.assertEqualMessage(r.pauseMenus, 0, "no pause menu");
        f.discard();
        f.stop();
        return true;
    }

    // A calibration while the watch has no altitude: its offset change is set when the first reading
    // with one settles it, not left at 0 (review of #177).
    (:test)
    function offsetChangeSettlesWithTheAltitude(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        records(f);
        f.set.alt = null;
        f.pause();
        f.calibrateAt(BENCH);
        Test.assertMessage(near(value(f, Recorder.F_CAL_CHANGE) as Float, 0.0, 0.01), "not known yet");
        f.set.alt = 1300.0;
        f.set.t += 1;
        f.tick();
        Test.assertMessage(near(value(f, Recorder.F_CAL_CHANGE) as Float, 10.0, 0.01), "settled: " + value(f, Recorder.F_CAL_CHANGE));
        return true;
    }

    // The section and the place are set at the start and at the head, before any tick (review of
    // #177): the ferrata lap's first record is on the ferrata.
    (:test)
    function sampledAtTheStartAndTheHead(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        records(f);
        Test.assertEqualMessage(num(f, Recorder.F_PLACE), -120, "at the approach's start");
        Test.assertEqualMessage(num(f, Recorder.F_SECTION), 0, "on the approach");
        f.startAscent();
        Test.assertEqualMessage(num(f, Recorder.F_PLACE), 0, "at the head");
        Test.assertEqualMessage(num(f, Recorder.F_SECTION), 1, "the ferrata's first section");
        return true;
    }

    // A save that fails keeps the climb and the summary under NOT SAVED; Save again saves it, or
    // Discard drops it (review of #177). Premium's: Lite's Save is tagged and inert (#295).
    (:test, :premium)
    function aFailedSaveKeepsTheClimb(logger as Logger) as Boolean {
        var f = feed();
        var fl = new UnitsFlow(f, false);
        f.start(:head);
        records(f);
        var s = f.session as FakeSession;
        s.saves = false;
        f.end(-1);
        fl.open(fl.summaryMenu(), null);
        fl.press(:start);
        FlowTest.text(fl.toast, "NOT SAVED", "NOT SAVED shows");
        Test.assertEqualMessage(fl.cues[fl.cues.size() - 1], Sounds.NOT_SAVED, "its cue (#122)");
        Test.assertEqualMessage(f.tracker.phase, Tracker.ENDED, "the climb kept");
        Test.assertMessage(fl.menu != null && (fl.menu as FlowMenu).id == :summary, "the summary kept");
        fl.press(:back);
        s.saves = true;
        fl.press(:start);
        FlowTest.text(fl.toast, "SAVED", "saved the second time");
        Test.assertEqualMessage(fl.cues[fl.cues.size() - 1], Sounds.SAVED, "its cue");
        Test.assertEqualMessage(f.tracker.phase, Tracker.IDLE, "the ready screen");
        Test.assertEqualMessage(s.log.toString(), ["start", "stop", "save", "save"].toString(), "the session");
        return true;
    }

    // Each lap has its offset and its own drift (owner, on PR #177): the approach's with the head's
    // calibration in it, the ferrata's from 0, with the end's check.
    (:test)
    function eachLapHasItsOffsetAndDrift(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        records(f);
        // Calibrated at the car park (1270 m) with the watch at 1290 m: offset -20.
        Test.assertMessage(near(value(f, Recorder.F_LAP_OFFSET) as Float, -20.0, 0.01), "approach offset " + value(f, Recorder.F_LAP_OFFSET));
        var lap = f.session as FakeSession;
        // The head at 1290 m with the watch at 1280 m: offset +10, a drift of +30 on the approach.
        f.set.alt = 1280.0;
        f.startAscent();
        Test.assertEqualMessage(lap.log.toString(), ["start", "lap"].toString(), "a lap at the head");
        Test.assertMessage(near(value(f, Recorder.F_LAP_DRIFT) as Float, 0.0, 0.01), "the ferrata's lap starts with no drift");
        Test.assertMessage(near(value(f, Recorder.F_LAP_OFFSET) as Float, 10.0, 0.01), "ferrata offset " + value(f, Recorder.F_LAP_OFFSET));
        Test.assertMessage(near((f.recorder as Recorder).lapDrift0, 30.0, 0.01), "the approach's drift " + (f.recorder as Recorder).lapDrift0);
        // The Bench (1310 m) with the watch at 1305 m: offset +5, a drift of -5 on the ferrata.
        f.set.alt = 1305.0;
        f.pause();
        f.calibrateAt(BENCH);
        f.tick();
        Test.assertMessage(near(value(f, Recorder.F_LAP_DRIFT) as Float, -5.0, 0.01), "ferrata drift " + value(f, Recorder.F_LAP_DRIFT));
        Test.assertMessage(near(value(f, Recorder.F_DRIFT) as Float, 25.0, 0.01), "the session's drift " + value(f, Recorder.F_DRIFT));
        // The approach's lap was written with the head's offset and the approach's drift.
        var laps = (f.session as FakeSession).laps;
        Test.assertMessage(sameLap(laps[0], 10.0, 30.0), "the approach's lap " + laps[0]);
        // The end at the top (1580 m) with the watch at 1570 m: a check of +5 against the offset, +5, so
        // the ferrata's drift is -5 + 5 = 0; the end leaves the offset as it is.
        f.set.alt = 1570.0;
        f.pause();
        f.end(TOP);
        f.save();
        Test.assertEqualMessage(laps.size(), 2, "two laps written");
        Test.assertMessage(sameLap(laps[1], 5.0, 0.0), "the ferrata's lap, with the end's check " + laps[1]);
        return true;
    }

    // A lap's offset and drift are these.
    function sameLap(lap as Array<Float>, offset as Float, drift as Float) as Boolean {
        return near(lap[0], offset, 0.01) && near(lap[1], drift, 0.01);
    }

    // Start from head while the watch has no altitude: the approach's lap waits for the head's
    // calibration, and closes with its offset and drift when the altitude comes (review of #177).
    (:test)
    function aHeadCalibrationWaitingForTheAltitudeClosesTheApproachLap(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        records(f);
        var s = f.session as FakeSession;
        f.set.alt = null;
        f.startAscent();
        Test.assertEqualMessage(s.log.toString(), ["start"].toString(), "no lap yet");
        f.set.alt = 1280.0;
        f.set.t += 1;
        f.tick();
        Test.assertEqualMessage(s.log.toString(), ["start", "lap"].toString(), "the lap when it settles");
        Test.assertMessage(sameLap(s.laps[0], 10.0, 30.0), "the approach's lap " + s.laps[0]);
        Test.assertMessage(near(value(f, Recorder.F_LAP_DRIFT) as Float, 0.0, 0.01), "the ferrata's lap from 0");
        // Never settled, a pause closes it as it is.
        var g = feed();
        g.start(:approachPoint);
        g.set.alt = null;
        g.startAscent();
        g.pause();
        Test.assertEqualMessage((g.session as FakeSession).log.toString(), ["start", "lap", "stop"].toString(), "closed at the pause");
        return true;
    }

    // The start at the head calibrates there: a calibration at a landmark (owner, on PR #177), no drift.
    (:test)
    function aStartAtTheHeadCountsAsALandmark(logger as Logger) as Boolean {
        var f = feed();
        f.start(:head);
        records(f);
        f.end(-1);
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_AT_LANDMARK), 1, "the head");
        Test.assertEqualMessage(num(f, Recorder.F_AT_ALTITUDE), 0, "no altitude");
        Test.assertMessage(near(value(f, Recorder.F_DRIFT) as Float, 0.0, 0.01), "no drift");
        Test.assertEqualMessage((f.session as FakeSession).laps.size(), 1, "one lap");
        return true;
    }

    // The approach's start, then Start from head: two calibrations at a landmark; laps as before.
    (:test)
    function aStartAtTheApproachThenTheHeadCountsTwo(logger as Logger) as Boolean {
        var f = feed();
        f.start(:approachPoint);
        records(f);
        Test.assertEqualMessage(num(f, Recorder.F_CALS), 1, "the approach's start");
        f.startAscent();
        f.end(-1);
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_AT_LANDMARK), 2, "the approach's start and the head");
        Test.assertEqualMessage((f.session as FakeSession).laps.size(), 2, "two laps");
        return true;
    }

    // A start at an altitude entered is no landmark, and no calibration counted.
    (:test)
    function aStartAtAnAltitudeIsNotCounted(logger as Logger) as Boolean {
        var f = feed();
        f.startAt(1300.0);
        records(f);
        f.end(-1);
        f.save();
        Test.assertEqualMessage(num(f, Recorder.F_AT_LANDMARK), 0, "no landmark");
        Test.assertEqualMessage(num(f, Recorder.F_AT_ALTITUDE), 0, "no altitude counted");
        return true;
    }
}
