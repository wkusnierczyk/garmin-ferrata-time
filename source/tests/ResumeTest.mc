using Toybox.Application;

import Toybox.Lang;
import Toybox.Test;

// A feed on the sensors' path with the test's input (a fix too), recording to a fake session in every
// build, the replay's included, so the resume's tests run there too; the activity's clock is the
// input's time.
class ResumeFeed extends Feed {

    var set as FixInput;
    var session as FakeSession? = null;
    // Whether it records, and whether it keeps the climb for a resume: rec false and keep true plays
    // Lite's (#295), both false a feed that does neither (the demo's, a replay build's).
    var rec as Boolean = true;
    var keep as Boolean = true;

    function initialize(r as Route) {
        set = new FixInput();
        Feed.initialize(r);
    }

    function wantsDemo() as Boolean { return false; }

    function newInput(isDemo as Boolean) as Input { return set; }

    function records() as Boolean { return rec; }

    function keeps() as Boolean { return keep; }

    function newSession(name as String) as FitSession {
        var s = new FakeSession();
        session = s;
        return s;
    }

    function clock() as Number { return set.t; }
}

// The resume after a crash or a restart (#54): the climb kept (FlowMenus.kept) and restored by RESUME
// CLIMB? exactly, paused where it was, its prompts not made again, its activity's counts going on in a
// new activity whose Start from head still adds the ferrata's lap; and a kept climb that is stale (12
// hours, or another date), foreign (another route, another format) or corrupt dropped without a word.
// On PromptTest's route: the car park (1000 m) 1000 m before the head (1100 m), the Gully exit at 100 m
// along, the Bench at 200 m, the Bridge at 250 m and the top at 300 m.
module ResumeTest {

    const HEAD = 1;
    const GULLY = 2;
    const BENCH = 3;
    const BRIDGE = 4;

    function flow() as FlowMenus {
        return new UnitsFlow(new ResumeFeed(PromptTest.route()), false);
    }

    function feedOf(f as FlowMenus) as ResumeFeed {
        return f.feed as ResumeFeed;
    }

    function input(f as FlowMenus) as FixInput {
        return feedOf(f).set;
    }

    // A reading with this fix, then the flow's tick, as the view does.
    function fixAt(f as FlowMenus, lat as Float) as Void {
        var i = input(f);
        i.lat = lat;
        i.lon = 7.0;
        f.feed.tick();
        f.tick(1000);
    }

    function menuIs(f as FlowMenus, id as Symbol) as Boolean {
        var m = f.menu;
        return m != null && m.id == id;
    }

    // On the approach from the car park, ten minutes on, then the climb kept.
    function walked() as FlowMenus {
        var f = flow();
        input(f).alt = 1000.0;
        f.feed.start(:approachPoint);
        input(f).t += 600;
        input(f).alt = 1040.0;
        fixAt(f, 46.004);
        return f;
    }

    // The climb f keeps, offered and resumed on a new launch: a new flow on a new feed, the input an
    // hour on (the climber restarted the app later).
    function resumed(f as FlowMenus) as FlowMenus {
        return resumedFrom(f.kept() as Dictionary, input(f).t + 3600);
    }

    function resumedFrom(d as Dictionary, t as Number) as FlowMenus {
        var g = flow();
        input(g).t = t;
        g.offerResume(d);
        Test.assertMessage(menuIs(g, :resume), "RESUME CLIMB? asks");
        Test.assertEqualMessage((g.menu as FlowMenu).sel, 0, "Resume selected");
        g.press(:start);
        return g;
    }

    // Whether the kept climb d, offered, is dropped: no question, and nothing kept.
    function dropped(d as Dictionary) as Boolean {
        var g = flow();
        g.feed.store(d);
        g.offerResume(d);
        return g.menu == null && g.feed.kept == null;
    }

    // A kept climb's part, to spoil.
    function part(d as Dictionary, k as String) as Dictionary {
        return d[k] as Dictionary;
    }

    function same(a as Object, b as Object) as Boolean {
        return a.toString().equals(b.toString());
    }

    // Equal, null included.
    function is(a as Object?, b as Object?) as Boolean {
        if (a == null || b == null) { return a == null && b == null; }
        return a.equals(b);
    }

    // ---------------------------------------------------------------- the round trip

    // Everything kept comes back as it was, through the watch's storage as the app keeps it: the
    // tracker (a climb going restored paused), the activity's counts, the prompts' state and a
    // calibration waiting for an altitude.
    (:test)
    function roundTripRestoresExactly(logger as Logger) as Boolean {
        var f = walked();
        var t = f.feed.tracker, r = f.feed.recorder as Recorder;
        t.drifts = [1.5, -0.25] as Array<Float>;
        t.pending = 1050.0;
        // A part begun after some active time (as the ferrata after the approach), not the default 0.
        t.partActiveS = 137;
        t.pendingGuess = true;
        t.calibratedAt = [GULLY] as Array<Number>;
        f.feed.settleFrom = 3.0;
        f.headOffered = true;
        f.prompted = [BENCH] as Array<Number>;
        f.quieted = [BRIDGE] as Array<Number>;
        r.menuOpened(true);
        r.menuOpened(false);
        r.prompted(HEAD);
        r.onScreen(5, 4000);
        var key = "resumeTest";
        Application.Storage.setValue(key, f.kept() as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
        var back = Application.Storage.getValue(key) as Dictionary;
        Application.Storage.deleteValue(key);
        var g = resumedFrom(back, input(f).t + 3600);

        var u = g.feed.tracker;
        Test.assertEqualMessage(u.phase, Tracker.PAUSED, "paused");
        Test.assertMessage(is(u.pausedFrom, Tracker.APPROACH), "on the approach");
        Test.assertMessage(!Climb.FERRATA, "the approach in use");
        Test.assertEqualMessage(u.d, t.d, "place");
        Test.assertEqualMessage(u.u, t.u, "height");
        Test.assertMessage(is(u.offset, t.offset), "offset " + u.offset);
        Test.assertMessage(same(u.drifts, t.drifts), "drifts " + u.drifts);
        Test.assertEqualMessage(u.pace, t.pace, "pace");
        Test.assertEqualMessage(u.m0, t.m0, "m0");
        Test.assertEqualMessage(u.basePace, t.basePace, "base pace");
        Test.assertEqualMessage(u.partT, t.partT, "partT");
        Test.assertEqualMessage(u.syncT, t.syncT, "syncT");
        Test.assertEqualMessage(u.lastT, t.lastT, "lastT");
        Test.assertEqualMessage(u.moveT, t.moveT, "moveT");
        Test.assertEqualMessage(u.startClock, t.startClock, "clock");
        Test.assertMessage(is(u.pending, 1050.0), "pending calibration " + u.pending);
        Test.assertMessage(u.pendingGuess, "a guess");
        Test.assertEqualMessage(u.fromKnown, t.fromKnown, "from a known point");
        Test.assertMessage(same(u.calibratedAt, [GULLY]), "calibrated at " + u.calibratedAt);
        Test.assertEqualMessage(u.activeS, t.activeS, "active time");
        Test.assertEqualMessage(u.partActiveS, t.partActiveS, "the part's start in active time");
        Test.assertEqualMessage(u.beyond, t.beyond, "beyond");
        Test.assertEqualMessage(u.fixed, t.fixed, "fixed");
        Test.assertMessage(is(g.feed.settleFrom, 3.0), "the offset a calibration settles from");

        Test.assertMessage(g.headOffered, "head offered");
        Test.assertMessage(same(g.prompted, [BENCH]), "prompted " + g.prompted);
        Test.assertMessage(same(g.quieted, [BRIDGE]), "quieted " + g.quieted);

        var s = g.feed.recorder as Recorder;
        Test.assertEqualMessage(s.atLandmark, r.atLandmark, "at a landmark");
        Test.assertEqualMessage(s.atAltitude, r.atAltitude, "to an altitude");
        Test.assertEqualMessage(s.pauseMenus, 1, "pause menus");
        Test.assertEqualMessage(s.otherMenus, 1, "other menus");
        Test.assertEqualMessage(s.prompts, 1, "prompts");
        Test.assertEqualMessage(s.taken, r.taken, "taken");
        Test.assertEqualMessage(s.promptedAt, HEAD, "prompted at");
        Test.assertEqualMessage(s.screenMs[5], 4000, "screen time");
        Test.assertMessage(same(s.screenMs, r.screenMs), "every screen's time");
        Test.assertEqualMessage(s.calT, r.calT, "the last calibration's time");
        Test.assertEqualMessage(s.part, Tracker.APPROACH, "the lap's part");
        Test.assertEqualMessage(s.lapDrift0, r.lapDrift0, "the lap's drift from");
        var cals = (feedOf(g).session as FakeSession).made[Recorder.F_CALS] as FitField;
        Test.assertMessage(is(cals.value, r.atLandmark + r.atAltitude), "calibrations on the new activity: " + cals.value);
        Test.assertMessage(!s.running, "the new activity's timer waits for Continue");
        return true;
    }

    // A climb with no offset and nothing pending (started elsewhere, the watch with no altitude yet)
    // comes back so: the values left out read as null.
    (:test)
    function roundTripWithoutOffset(logger as Logger) as Boolean {
        var f = flow();
        input(f).alt = null;
        f.feed.start(:elsewhere);
        Test.assertMessage(f.feed.tracker.offset == null && f.feed.tracker.pending == null, "unsynced");
        var g = resumed(f);
        var u = g.feed.tracker;
        Test.assertEqualMessage(u.phase, Tracker.PAUSED, "paused");
        Test.assertMessage(u.offset == null, "no offset");
        Test.assertMessage(u.pending == null, "nothing pending");
        Test.assertMessage(g.feed.settleFrom == null, "nothing to settle");
        Test.assertEqualMessage(u.d, f.feed.tracker.d, "place");
        return true;
    }

    // The climb keeps the activity's timer stopped until Continue, then goes on with the same clocks.
    (:test)
    function continueStartsTheNewActivity(logger as Logger) as Boolean {
        var g = resumed(walked());
        var s = feedOf(g).session as FakeSession;
        Test.assertEqualMessage(s.log.size(), 0, "nothing yet: " + s.log);
        g.press(:start);
        Test.assertMessage(menuIs(g, :paused), "the pause menu");
        g.press(:start);
        Test.assertEqualMessage(g.phase(), Tracker.APPROACH, "the approach again");
        Test.assertEqualMessage(s.log.toString(), ["start"].toString(), "the timer started");
        return true;
    }

    // ---------------------------------------------------------------- stale, foreign, corrupt

    function keptAt(at as Number, day as Number) as Dictionary {
        return {"v" => Resume.VERSION, "route" => "p", "at" => at, "day" => day};
    }

    (:test)
    function staleByAge(logger as Logger) as Boolean {
        var d = keptAt(1000000, 20261130);
        Test.assertMessage(Resume.check(d, 1000000 + 60, 20261130) != null, "a minute on: kept");
        Test.assertMessage(Resume.check(d, 1000000 + 12 * 3600, 20261130) != null, "12 hours on: kept");
        Test.assertMessage(Resume.check(d, 1000000 + 12 * 3600 + 1, 20261130) == null, "past 12 hours: stale");
        Test.assertMessage(Resume.check(d, 1000000 - 60, 20261130) == null, "written in the future: stale");
        return true;
    }

    // Another date is stale however near; so is a climb whose own clock had passed midnight.
    (:test)
    function staleByDate(logger as Logger) as Boolean {
        var d = keptAt(1000000, 20261130);
        Test.assertMessage(Resume.check(d, 1000000 + 60, 20261201) == null, "the next day: stale");
        var f = walked();
        var k = f.kept() as Dictionary;
        part(k, "t")["lastT"] = Tracker.DAY;
        Test.assertMessage(dropped(k), "the climb's clock past midnight: dropped");
        return true;
    }

    (:test)
    function foreignDropped(logger as Logger) as Boolean {
        var f = walked();
        var d = f.kept() as Dictionary;
        d["route"] = "elsewhere";
        Test.assertMessage(dropped(d), "another route: dropped");
        d = f.kept() as Dictionary;
        d["v"] = Resume.VERSION + 1;
        Test.assertMessage(dropped(d), "another format: dropped");
        Test.assertMessage(Resume.check(d, d["at"] as Number, d["day"] as Number) == null, "another format: not offered");
        Test.assertMessage(!dropped(f.kept() as Dictionary), "as kept: offered");
        return true;
    }

    // A climb kept before pages 16L to 19L (#202), its screens' time 38 slots long, or before page 32P
    // (#209), 42 long, resumes into the 43 slots: every screen's time as kept, the new ones at 0.
    (:test)
    function olderScreensPadded(logger as Logger) as Boolean {
        var lens = [38, 42] as Array<Number>;
        for (var k = 0; k < lens.size(); k++) {
            var f = walked(), d = f.kept() as Dictionary, old = [] as Array<Number>, n = lens[k];
            for (var i = 0; i < n; i++) { old.add(i * 1000); }
            part(d, "r")["screen"] = old;
            var g = resumedFrom(d, input(f).t + 3600), s = g.feed.recorder as Recorder;
            Test.assertEqualMessage(s.screenMs.size(), Recorder.SLOTS, "a slot a screen");
            for (var i = 0; i < Recorder.SLOTS; i++) {
                Test.assertEqualMessage(s.screenMs[i], i < n ? i * 1000 : 0, n + " kept: slot " + i);
            }
        }
        return true;
    }

    (:test)
    function corruptDropped(logger as Logger) as Boolean {
        var f = walked();
        Test.assertMessage(Resume.check("climb", 0, 0) == null, "not a dictionary");
        var d = f.kept() as Dictionary;
        part(d, "t")["d"] = "far";
        Test.assertMessage(dropped(d), "a string for the place");
        d = f.kept() as Dictionary;
        part(d, "t").remove("pace");
        Test.assertMessage(dropped(d), "no pace");
        d = f.kept() as Dictionary;
        part(d, "t")["pace"] = 0.0;
        Test.assertMessage(dropped(d), "a pace of 0");
        d = f.kept() as Dictionary;
        part(d, "t")["active0"] = (part(d, "t")["active"] as Number) + 1;
        Test.assertMessage(dropped(d), "the part started after the activity's time");
        d = f.kept() as Dictionary;
        part(d, "t")["active0"] = -1;
        Test.assertMessage(dropped(d), "the part started before the activity");
        d = f.kept() as Dictionary;
        part(d, "t")["drifts"] = [1.0, "x"];
        Test.assertMessage(dropped(d), "a string among the drifts");
        d = f.kept() as Dictionary;
        part(d, "t")["phase"] = Tracker.ENDED;
        Test.assertMessage(dropped(d), "ended");
        d = f.kept() as Dictionary;
        d.remove("r");
        Test.assertMessage(dropped(d), "no activity counts");
        d = f.kept() as Dictionary;
        var many = [] as Array<Number>;
        for (var i = 0; i <= Recorder.SLOTS; i++) { many.add(0); }
        part(d, "r")["screen"] = many;
        Test.assertMessage(dropped(d), "too many screens");
        d = f.kept() as Dictionary;
        part(d, "r")["screen"] = [1, 2, 3];
        Test.assertMessage(!dropped(d), "too few screens: the rest at 0, kept");
        d = f.kept() as Dictionary;
        part(d, "f")["prompted"] = [99];
        Test.assertMessage(dropped(d), "a point not on the route");
        d = f.kept() as Dictionary;
        d["f"] = 7;
        Test.assertMessage(dropped(d), "a number for the prompts");
        return true;
    }

    // Discard drops the climb kept and opens the app as it opens: the ready screen, with one route.
    (:test)
    function discardDrops(logger as Logger) as Boolean {
        var d = walked().kept() as Dictionary;
        var g = flow();
        g.feed.store(d);
        g.offerResume(d);
        g.press(:back);
        Test.assertMessage(menuIs(g, :resume), "Back leaves the question");
        g.press(:down);
        g.press(:start);
        Test.assertMessage(g.menu == null && g.phase() == Tracker.IDLE, "the ready screen");
        Test.assertMessage(g.feed.kept == null, "dropped");
        return true;
    }

    // ---------------------------------------------------------------- after the restore

    function startFromHead(g as FlowMenus) as Void {
        g.press(:start);
        var m = g.menu as FlowMenu;
        m.sel = m.indexOf(:startAscent);
        g.press(:start);
    }

    // Ended and saved: one lap, written with the head's offset and no drift.
    function ferrataLapAfterHead(g as FlowMenus, s as FakeSession, when as String) as Void {
        Test.assertMessage(is(g.feed.tracker.drift(), 100.0), when + ": the head's correction " + g.feed.tracker.drift());
        g.feed.end(-1);
        g.feed.save();
        Test.assertEqualMessage(s.laps.size(), 1, when + ": one lap " + s.laps);
        Test.assertMessage(is(s.laps[0][0], 100.0), when + ": lap offset " + s.laps[0][0]);
        Test.assertMessage(is(s.laps[0][1], 0.0), when + ": lap drift " + s.laps[0][1]);
    }

    // A crash after Start from head while the head's calibration still waits for an altitude: restored,
    // the calibration settles and the ferrata's lap restarts its drift after the head's correction,
    // with no lap added (Codex on #185).
    (:test)
    function pendingHeadLapAfterRestore(logger as Logger) as Boolean {
        var f = walked();
        input(f).alt = null;
        startFromHead(f);
        Test.assertMessage(f.feed.tracker.pending != null && f.feed.recorder.lapWaiting(), "the head's lap waits");
        var g = resumed(f);
        var s = feedOf(g).session as FakeSession;
        Test.assertMessage(g.feed.recorder.lapWaiting(), "still waiting after the restore");
        input(g).alt = 1000.0;
        g.feed.tick();
        Test.assertMessage(!g.feed.recorder.lapWaiting(), "settled");
        g.press(:start);
        g.press(:start);
        Test.assertEqualMessage(g.phase(), Tracker.ASCENT, "on the ferrata");
        ferrataLapAfterHead(g, s, "restored pending");
        Test.assertMessage(s.log.indexOf("lap") < 0, "no lap added: " + s.log);
        return true;
    }

    // Start from head on a restored approach: straight from the restore, the new activity starts on
    // the ferrata's lap, no empty lap before it (review of #185); after Continue, a lap at the head,
    // as the lap's part is restored.
    (:test)
    function startFromHeadAfterRestoreAddsLap(logger as Logger) as Boolean {
        var g = resumed(walked());
        var s = feedOf(g).session as FakeSession;
        startFromHead(g);
        Test.assertEqualMessage(g.phase(), Tracker.ASCENT, "on the ferrata");
        Test.assertEqualMessage(s.log.toString(), ["start"].toString(), "no empty lap");
        // Its one lap, the ferrata's, has the head's offset and no drift: the head's correction (100 m,
        // the approach synced at 1000 m and the watch reading 1000 m at the head, 1100 m) is the
        // approach's, in the first activity (review of #185).
        ferrataLapAfterHead(g, s, "at once");
        // So too when the head's calibration waits for an altitude and settles later.
        g = resumed(walked());
        s = feedOf(g).session as FakeSession;
        input(g).alt = null;
        startFromHead(g);
        Test.assertMessage(g.feed.tracker.pending != null, "the head's calibration waits");
        input(g).alt = 1000.0;
        g.feed.tick();
        ferrataLapAfterHead(g, s, "settled");
        g = resumed(walked());
        s = feedOf(g).session as FakeSession;
        g.press(:start);
        g.press(:start);
        Test.assertEqualMessage(g.phase(), Tracker.APPROACH, "the approach again");
        startFromHead(g);
        Test.assertEqualMessage(g.phase(), Tracker.ASCENT, "on the ferrata");
        Test.assertEqualMessage(s.log.toString(), ["start", "stop", "start", "lap"].toString(), "a lap at the head");
        return true;
    }

    // The head offered before the restart is not offered again, nor a landmark prompted.
    (:test)
    function promptsNotRepeatedAfterRestore(logger as Logger) as Boolean {
        var f = flow();
        input(f).alt = 1000.0;
        f.feed.start(:approachPoint);
        f.feed.tracker.d = 980.0;
        fixAt(f, PromptTest.HEAD_LAT - 0.00036);
        Test.assertMessage(menuIs(f, :head), "the head's offer");
        f.press(:back);
        var g = resumed(f);
        g.press(:start);
        g.press(:start);
        Test.assertEqualMessage(g.phase(), Tracker.APPROACH, "the approach again");
        fixAt(g, PromptTest.HEAD_LAT - 0.0001);
        Test.assertMessage(g.menu == null, "the head not offered again");

        f = flow();
        input(f).alt = 1100.0;
        f.feed.start(:head);
        f.feed.tracker.d = 195.0;
        input(f).alt = Climb.START_ALT + Climb.netAtDistance(195.0);
        fixAt(f, PromptTest.AT_BENCH);
        Test.assertMessage(menuIs(f, :paused), "the Bench prompts");
        g = resumed(f);
        g.press(:start);
        var m = g.menu as FlowMenu;
        m.sel = m.indexOf(:continue);
        g.press(:start);
        Test.assertEqualMessage(g.phase(), Tracker.ASCENT, "climbing again");
        input(g).alt = Climb.START_ALT + Climb.netAtDistance(195.0);
        fixAt(g, PromptTest.AT_BENCH);
        Test.assertMessage(g.menu == null && g.phase() == Tracker.ASCENT, "the Bench does not prompt again");
        return true;
    }

    // ---------------------------------------------------------------- when it is kept

    // The spoken cues said (#231), from 0.5.0: a climb kept before, without them, resumes; a value
    // that is not a list of moments drops the climb, as any corrupt one.
    (:test)
    function spokenCuesKeptOrNot(logger as Logger) as Boolean {
        var d = walked().kept() as Dictionary;
        Test.assertMessage(part(d, "f").hasKey("spoken"), "kept from 0.5.0");
        part(d, "f").remove("spoken");
        var g = resumedFrom(d, 1000000);
        Test.assertEqualMessage(g.phase(), Tracker.PAUSED, "without it: resumed");
        d = walked().kept() as Dictionary;
        part(d, "f")["spoken"] = "x";
        Test.assertMessage(dropped(d), "not a list: dropped");
        d = walked().kept() as Dictionary;
        part(d, "f")["spoken"] = [-1];
        Test.assertMessage(dropped(d), "a negative moment: dropped");
        return true;
    }

    // Kept at the start and each change, again after a minute, removed at the end; never in the demo.
    (:test)
    function keptAtChangesAndRemovedAtEnd(logger as Logger) as Boolean {
        var f = flow();
        input(f).alt = 1000.0;
        f.press(:start);
        Test.assertMessage(f.feed.kept == null, "nothing before the start");
        var m = f.menu as FlowMenu;
        m.sel = m.indexOf(:atApproach);
        f.press(:start);
        Test.assertMessage(f.feed.kept != null, "kept at the start");
        f.feed.kept = null;
        f.tick(30000);
        Test.assertMessage(f.feed.kept == null, "not again within the minute");
        f.tick(30000);
        Test.assertMessage(f.feed.kept != null, "again after a minute");
        f.feed.kept = null;
        f.press(:start);
        Test.assertMessage(f.feed.kept != null, "kept at the pause");
        Test.assertMessage(is(part(f.feed.kept as Dictionary, "t")["phase"] as Object?, Tracker.PAUSED), "paused");
        f.press(:back);
        f.feed.kept = null;
        f.tick(60000);
        Test.assertMessage(f.feed.kept == null, "not each minute while paused");
        f.press(:start);
        m = f.menu as FlowMenu;
        m.sel = m.indexOf(:endHere);
        f.press(:start);
        Test.assertMessage(f.feed.kept == null && f.phase() == Tracker.ENDED, "removed at the end");
        return true;
    }

    // A calibration waiting for an altitude that settles while paused is kept at once: no pending one
    // to apply again after a crash, and the new offset (Codex on #185).
    (:test)
    function settledWhilePausedIsKept(logger as Logger) as Boolean {
        var f = walked();
        f.press(:start);
        f.press(:back);
        f.feed.tracker.pending = 1050.0;
        f.feed.tracker.pendingGuess = false;
        input(f).alt = 1000.0;
        f.feed.kept = null;
        f.feed.tick();
        f.tick(1000);
        Test.assertEqualMessage(f.phase(), Tracker.PAUSED, "still paused");
        var k = f.feed.kept;
        Test.assertMessage(k != null, "kept at the settle");
        var t = part(k as Dictionary, "t");
        Test.assertMessage(!t.hasKey("pending"), "nothing pending");
        var o = t["offset"] as Object?;
        Test.assertMessage(is(o, 50.0), "the new offset " + o);
        return true;
    }

    // A feed that keeps nothing (the demo's, a replay build's) neither offers nor drops a climb kept
    // (review of #185).
    (:test)
    function notRecordingKeepsNothing(logger as Logger) as Boolean {
        var d = walked().kept() as Dictionary;
        var f = flow();
        feedOf(f).rec = false;
        feedOf(f).keep = false;
        input(f).alt = 1000.0;
        f.feed.start(:approachPoint);
        f.tick(60000);
        f.press(:start);
        f.closing();
        Test.assertMessage(f.feed.kept == null, "nothing kept");
        var g = flow();
        feedOf(g).rec = false;
        feedOf(g).keep = false;
        g.feed.store(d);
        g.offerResume(d);
        Test.assertMessage(g.menu == null, "not offered");
        Test.assertMessage(g.feed.kept == d, "not dropped");
        return true;
    }

    // Lite records nothing but keeps the climb for a resume all the same (#255, #295): the climb kept,
    // without the activity's counts, offered at the next launch and restored paused where it was, with
    // no session, then closed with nothing to save.
    (:test)
    function liteResumesWithoutRecording(logger as Logger) as Boolean {
        var f = flow();
        feedOf(f).rec = false;
        input(f).alt = 1000.0;
        f.feed.start(:approachPoint);
        input(f).t += 600;
        input(f).alt = 1040.0;
        fixAt(f, 46.004);
        Test.assertMessage(!(f.feed.recorder instanceof Recorder) && feedOf(f).session == null, "nothing recorded");
        var d = f.feed.kept;
        Test.assertMessage(d != null, "the climb kept");
        var g = flow();
        feedOf(g).rec = false;
        input(g).t = input(f).t + 3600;
        g.offerResume(d as Dictionary);
        Test.assertMessage(menuIs(g, :resume), "RESUME CLIMB? asks");
        g.press(:start);
        Test.assertMessage(g.menu == null && g.feed.paused(), "resumed, paused");
        Test.assertEqualMessage(g.feed.tracker.d, f.feed.tracker.d, "where it was");
        Test.assertMessage(!(g.feed.recorder instanceof Recorder) && feedOf(g).session == null, "still nothing recorded");
        g.closing();
        Test.assertMessage(feedOf(g).session == null, "nothing to save");
        return true;
    }

    // A climb kept on a route Lite only lists by name, tagged Premium (the development build's switch
    // turned to Lite after a climb on the Sulzfluh, #295), is not on the watch for Lite: dropped, as
    // one on a route gone.
    (:test, :lite)
    function liteDropsAClimbOnAPremiumRoute(logger as Logger) as Boolean {
        var d = walked().kept() as Dictionary, list = Routes.load();
        Test.assertEqualMessage(Resume.offered(d, list, Resume.now(), Resume.today()), -1, "its route is not on the watch");
        d["route"] = "daubenhorn";
        Test.assertEqualMessage(Resume.offered(d, list, Resume.now(), Resume.today()), 0, "the Daubenhorn's is offered");
        d["route"] = "sulzfluh";
        Test.assertEqualMessage(Resume.offered(d, list, Resume.now(), Resume.today()), -1, "the Sulzfluh's is not");
        return true;
    }

    // An ended climb is not kept, and closing the app then saves its activity.
    (:test)
    function closingAnEndedClimb(logger as Logger) as Boolean {
        var f = walked();
        f.press(:start);
        var m = f.menu as FlowMenu;
        m.sel = m.indexOf(:endHere);
        f.press(:start);
        Test.assertEqualMessage(f.phase(), Tracker.ENDED, "ended");
        f.closing();
        Test.assertMessage(f.feed.kept == null, "not kept");
        var s = feedOf(f).session as FakeSession;
        Test.assertEqualMessage(s.log[s.log.size() - 1], "save", "saved: " + s.log);
        return true;
    }

    // A climb gone stale while RESUME CLIMB? was up is dropped when Resume is chosen (review of #185).
    (:test)
    function staleAtResumeDropped(logger as Logger) as Boolean {
        var d = walked().kept() as Dictionary;
        var g = flow();
        g.feed.store(d);
        g.offerResume(d);
        Test.assertMessage(menuIs(g, :resume), "asked");
        d["day"] = (d["day"] as Number) + 1;
        g.press(:start);
        Test.assertMessage(g.menu == null && g.phase() == Tracker.IDLE, "the ready screen");
        Test.assertMessage(g.feed.kept == null, "dropped");
        return true;
    }

    // At launch (App.keptClimb), the climb's route among those on the watch; none when it is gone.
    (:test)
    function launchFindsTheRoute(logger as Logger) as Boolean {
        var d = walked().kept() as Dictionary;
        var at = d["at"] as Number, day = d["day"] as Number;
        var routes = [Routes.entry(RouteTest.demo()), Routes.entry(PromptTest.route())] as Array<RouteEntry>;
        Test.assertEqualMessage(Resume.offered(d, routes, at, day), 1, "its route, second");
        routes = [Routes.entry(RouteTest.demo())] as Array<RouteEntry>;
        Test.assertEqualMessage(Resume.offered(d, routes, at, day), -1, "its route gone");
        Test.assertEqualMessage(Resume.offered(null, routes, at, day), -1, "none kept");
        return true;
    }

    // The app stopping mid-climb keeps it and saves its activity so far; a restored climb not
    // continued has no activity to save.
    (:test)
    function closingSavesTheActivity(logger as Logger) as Boolean {
        var f = walked();
        f.feed.kept = null;
        f.closing();
        Test.assertMessage(f.feed.kept != null, "kept");
        var s = feedOf(f).session as FakeSession;
        Test.assertEqualMessage(s.log[s.log.size() - 1], "save", "saved: " + s.log);
        var g = resumed(f);
        g.closing();
        Test.assertEqualMessage((feedOf(g).session as FakeSession).log.size(), 0, "nothing to save");
        Test.assertMessage(g.feed.kept != null, "still kept");
        return true;
    }
}
