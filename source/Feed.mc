using Toybox.Application;
using Toybox.System;
using Toybox.Time;
using Toybox.WatchUi;

import Toybox.Lang;

// The input the app is built for, feeding the tracker: what the view does each tick, and what the
// climb flow's menus (FlowMenus, #51) do to the climb, kept out of the view so the tests can drive it.
// A climb waits on the ready screen until the climber starts it where they are; the demo, its climber
// tiring (#196, DemoInput), plays the part started from its start (its watch 12 m low, so the calibration shows as the
// offset) and holds at the top until the climber ends it. Ferrata reads the sensors and Ferrata Demo
// plays the demo, each built for it (#140: ferrata.jungle, demo.jungle). A replay build (make run
// REPLAY=1, replay.jungle) is the app's, and plays its recording in the sensors' place.
class Feed {

    // The demo moves fast, so it is read every 250 ms; the sensors once a second.
    static const DEMO_TICK_MS = 250;
    static const SENSOR_TICK_MS = 1000;

    var route as Route;
    var demo as Boolean = true;
    var input as Input;
    var tracker as Tracker;
    // The climb's activity (#53): a Recorder from the start to Save or Discard when the climb may be
    // recorded (records(), Ferrata Premium's alone), else one that records nothing.
    var recorder as NullRecorder = new NullRecorder();
    // The offset before the last calibration, while it waits for a reading with an altitude (the
    // tracker's pending): its change goes to the recorder when it settles.
    var settleFrom as Float? = null;
    // The demo's clock, in milliseconds: it runs only while the climb is not paused, so a pause stops
    // the demo, as in 0.1.0.
    var demoMs as Number = 0;
    // Whether the climb changed since it was last kept for a resume (#54; FlowMenus.keep): its phase,
    // a calibration, a start or an end.
    var changed as Boolean = false;
    // What Auto Pause did at the last tick (#208), for the flow to announce (#218): :paused or :resumed,
    // null when nothing, or once the flow has taken it (FlowMenus.announce). Never a manual pause or
    // resume, which a press makes, not a tick.
    var auto as Symbol? = null;
    // The climb as last kept (store), in a feed that keeps it nowhere else: a test's.
    var kept as Dictionary? = null;
    // The last saved climb on the route (#74, page 33): the ferrata's active seconds at each section
    // boundary it passed (Tracker.bounds), checked (Feed.checkPrevious); null when none was saved, in
    // Ferrata Demo (which never saves: page 33 shows demo data there, Numbers.previousDemo), or what
    // was kept does not fit the route. Read at each new climb.
    var previous as Array<Number>? = null;
    // The saved climbs' times, by route id, in a feed that keeps them nowhere else: a test's.
    (:premium)
    var previousKept as Dictionary<String, Array<Number> > = {} as Dictionary<String, Array<Number> >;

    // A feed on r, none without a route: a test's view's (the app's is an AppFeed).
    static function on(r as Route?) as Feed? {
        return r != null ? new Feed(r) : null;
    }

    function initialize(r as Route) {
        route = r;
        Numbers.useDestination(r);
        // Set by begin(); the placeholders keep the fields non-null for the type checker.
        input = new Input();
        tracker = new Tracker(r);
        begin();
    }

    // The demo in Ferrata Demo, the sensors in Ferrata: fixed when the app is built, not a setting
    // (#140). The input for it: the tests replace both.
    (:nodemo)
    function wantsDemo() as Boolean { return false; }

    (:demo)
    function wantsDemo() as Boolean { return true; }

    function newInput(isDemo as Boolean) as Input {
        return isDemo ? new DemoInput(route) as Input : sensors();
    }

    // The watch's sensors; in a replay build, the recording (resources-replay/replay.json). Ferrata Demo
    // has none (#140): wantsDemo is true there, so this is never asked for but by a test's feed.
    (:noreplay, :nodemo)
    function sensors() as Input { return new SensorInput(); }

    (:demo)
    function sensors() as Input { return new Input(); }

    (:replay)
    function sensors() as Input {
        return new ReplayInput(WatchUi.loadResource(Rez.JsonData.replay) as Array<Array>, ReplayInput.SPEED);
    }

    // Whether the climb may be recorded as a Garmin activity (the Recorder, #53, keys on this, not on
    // demo): in Ferrata Premium alone (#255, #295: Lite shows the climb live and saves nothing; by
    // Edition.isPremium, so the development build's switch reaches it; Lite has neither the session's
    // code, GarminSession, nor the Fit permissions), never in the demo, never in a replay build, whose
    // input is not the watch's.
    (:noreplay)
    function records() as Boolean { return !demo && Edition.isPremium(); }

    (:replay)
    function records() as Boolean { return false; }

    // Whether the climb is kept for a resume after a crash or a restart (#54; FlowMenus.keep): in both
    // editions (#295), never in the demo or a replay build, which neither offer nor drop a climb kept.
    (:noreplay)
    function keeps() as Boolean { return !demo; }

    (:replay)
    function keeps() as Boolean { return false; }

    // The climb's recorder, made at its start: a Recorder only when records() says so.
    function newRecorder() as NullRecorder {
        return records() ? recording() : new NullRecorder();
    }

    // A Recorder on a new session: Premium's (premium/source/Recorder.mc; none of it in Lite, #295).
    (:premium)
    function recording() as NullRecorder { return new Recorder(newSession(route.short)); }

    (:lite)
    function recording() as NullRecorder { return new NullRecorder(); }

    // Whether a climb kept for a resume carries the activity's counts whole (Recorder.restore), for a
    // feed that records; Lite has no counts to check.
    (:premium)
    function countsKept(k as Kept) as Boolean { return (new Recorder(new FitSession())).restore(k); }

    (:lite)
    function countsKept(k as Kept) as Boolean { return true; }

    // The activity a Recorder writes. This one records nothing, so a test's feed, or a test's view's,
    // never starts one in the simulator; the app's (AppFeed, which only App.getInitialView makes) is
    // the watch's.
    (:premium)
    function newSession(name as String) as FitSession { return new FitSession(); }

    function tickMs() as Number { return demo ? DEMO_TICK_MS : SENSOR_TICK_MS; }

    // The activity's clock (#53, #54): seconds since the epoch, which a relaunch and midnight leave
    // going on, as the readings' time of day does not. A test's feed drives its own.
    function clock() as Number { return Time.now().value(); }

    // The climb kept for a resume (Resume), or removed (null). This one keeps it here only, so a
    // test's feed never leaves a climb in the simulator's storage; the app's (AppFeed) keeps it in the
    // watch's.
    function store(d as Dictionary?) as Void { kept = d; }

    // ---------------------------------------------------------------- the previous climb (#74)

    // A saved climb's times kept for its route, and read back (null when none). These keep them here
    // only, so a test's feed never writes the simulator's storage; the app's (AppFeed) keeps them in
    // the watch's.
    (:premium)
    function storePrevious(id as String, times as Array<Number>) as Void { previousKept[id] = times; }

    (:premium)
    function readPrevious(id as String) as Object? { return previousKept[id]; }

    // The route's previous climb, read at each new climb, for page 33 (Premium's, #295: Lite reads none,
    // and keeps none at a save, which it never makes).
    (:premium)
    function readPreviousClimb() as Void {
        previous = demo ? null : checkPrevious(readPrevious(route.id), route.sections.size());
    }

    (:lite)
    function readPreviousClimb() as Void {}

    // The route's previous climb for page 33 (#74): this one, when it recorded and passed a section
    // boundary past the head (b, Tracker.bounds); a climb that never left the approach or the head
    // keeps the last.
    (:premium)
    function keepPrevious(b as Array<Number>) as Void {
        if (records() && b.size() >= 2) { storePrevious(route.id, b); }
    }

    (:lite)
    function keepPrevious(b as Array<Number>) as Void {}

    // Times read back, checked against a ferrata of n sections: an array of 2 to n + 1 whole seconds,
    // from 0 at the head, never decreasing; else null (storage that cannot be read, or a route file
    // changed since to fewer sections). Only the shape is checked: a route re-split into as many or
    // more sections passes, its times then against other boundaries.
    (:premium)
    static function checkPrevious(x as Object?, n as Number) as Array<Number>? {
        if (!(x instanceof Array) || x.size() < 2 || x.size() > n + 1) { return null; }
        var last = 0;
        for (var i = 0; i < x.size(); i++) {
            var v = x[i];
            if (!(v instanceof Number) || v < last || (i == 0 && v != 0)) { return null; }
            last = v;
        }
        return x as Array<Number>;
    }

    // The pace the ferrata starts with, at which the approach shows the ferrata's time (owner, PR #198,
    // Q47): the tracker's basePace, or in the demo on the approach the pace its climber would carry to
    // the head were the approach to end now (#196, Q50), so the ferrata's time does not jump there.
    function startPace() as Float {
        if (demo && !Climb.FERRATA && input instanceof DemoInput) { return (input as DemoInput).nextBase(); }
        return tracker.basePace;
    }

    // The clock the input reads: the demo's own, or the system's.
    function now() as Number { return demo ? demoMs : System.getTimer(); }

    // Another route, picked on the route list (#141): a new climb on it, not started, its destination in
    // use for pages 22 to 27 (#83), as the first route's from the feed's start. Only the demo's input
    // follows the route, so only it starts again; the sensors keep their GPS fix, and a replay its
    // recording, rewound.
    function use(r as Route) as Void {
        route = r;
        Numbers.useDestination(r);
        Climb.use(r, :ferrata);
        if (demo) {
            begin();
        } else {
            input.rewind();
            ready();
        }
    }

    // A new climb on the app's input, the old input let go.
    function begin() as Void {
        input.stop();
        demo = wantsDemo();
        input = newInput(demo);
        ready();
    }

    // A new climb, not started: the ready screen. The demo's watch reads where a start at an altitude
    // would begin (the approach's start, when the route has one).
    function ready() as Void {
        demoMs = 0;
        auto = null;
        readPreviousClimb();
        var t = new Tracker(route);
        if (demo) { t.basePace = Climb.PACE; }
        t.demoRests = demo;
        tracker = t;
        if (demo) { demoPart(!route.hasApproach()); }
    }

    // Lets go of the input (the GPS).
    function stop() as Void {
        input.stop();
    }

    function paused() as Boolean { return tracker.phase == Tracker.PAUSED; }

    // Paused by Auto Pause (#208), not by the climber.
    function autoPaused() as Boolean { return paused() && tracker.autoPaused; }

    // Auto Pause (#208): the setting (Flow.autoPause), never in Ferrata Demo, which has no sensors to
    // see a stop by.
    function autoPauseOn() as Boolean { return !demo && Flow.autoPause; }

    // On the approach or the ferrata, not paused.
    function running() as Boolean { return tracker.phase == Tracker.APPROACH || tracker.phase == Tracker.ASCENT; }

    // Between the start and the end.
    function climbing() as Boolean { return running() || paused(); }

    // One tick: the demo's clock moves on while the climb runs (it holds at the top when it gets
    // there); a started climb takes a reading. Before the start nothing is read, so a replay plays
    // from its first entry when the climb starts.
    function tick() as Void {
        if (demo && running()) { demoMs += DEMO_TICK_MS; }
        if (climbing()) {
            var waiting = tracker.pending != null, from = tracker.phase;
            tracker.autoPause = autoPauseOn();
            var rd = reading();
            // The demo's stops come with its reading (#208), from its own minute.
            if (input instanceof DemoInput) { tracker.demoRestS = (input as DemoInput).restS(); }
            tracker.update(rd);
            // A calibration that waited for an altitude settles: a change, kept at once, paused too
            // (Codex on #185), so a resume never applies it again against another altitude.
            if (waiting && tracker.pending == null) { changed = true; }
            settle();
            // Auto Pause paused or resumed the climb (#208): the activity follows, as at a manual
            // pause, a lap held closing first, while the timer still runs.
            if (tracker.phase != from) {
                if (paused()) { closeLap(); }
                follow(from);
                auto = paused() ? :paused : :resumed;
            }
            recorder.sample(tracker);
        }
    }

    function reading() as Reading { return input.read(now()); }

    // Ferrata Demo holding at the end of the part it plays (DemoInput): on the approach, at the head.
    function demoAtEnd() as Boolean { return demo && input instanceof DemoInput && (input as DemoInput).atEnd(); }

    // The watch's altitude now, for the Start menu and the altitude entry, without moving the input on
    // (a replay's clock starts with the climb, not with the menu).
    function peek() as Float? { return input.peek(); }

    // ---------------------------------------------------------------- the climb flow (#51)

    // Start at the head or at the approach's start (:head, :approachPoint), calibrated to it. Each start
    // begins the climb's activity (#53).
    function start(where as Symbol) as Void {
        if (demo) { demoPart(where == :head); }
        var rd = reading();
        tracker.start(where, rd);
        begun(rd, where == :head || where == :approachPoint);
    }

    // Start at an altitude the climber entered.
    function startAt(known as Float) as Void {
        if (demo) { demoPart(!route.hasApproach()); }
        var rd = reading();
        tracker.startAt(known, rd);
        begun(rd, false);
    }

    // The first record of a part, and the one after a calibration, carry the section and the place
    // already, not the last tick's (review of #177).
    function begun(rd as Reading, atPoint as Boolean) as Void {
        settleFrom = null;
        changed = true;
        recorder = newRecorder();
        recorder.began(clock(), atPoint);
        recorder.onPhase(Tracker.IDLE, tracker.phase);
        recorder.sample(tracker);
        Pages.prepare();
    }

    // From the approach onto the ferrata, calibrated at the head: a calibration at a landmark, its error
    // the approach's metres the estimate had left (a new lap, #53).
    function startAscent() as Void {
        if (demo) {
            demoPart(true);
            // The demo's climber reaches the head as tired as the approach left them (owner, Q50, #196):
            // the tracker's pace until it measures the ferrata's is the approach's last, as the clock's.
            if (input instanceof DemoInput) { tracker.basePace = (input as DemoInput).base; }
        }
        var rd = reading(), from = tracker.phase, at = place(), o = tracker.offset;
        changed = true;
        tracker.startAscent(rd);
        calibrated(true, route.point("head"), at, o, rd);
        // The approach's lap ends with the head's calibration in its offset and drift (onPhase); one
        // that waits for an altitude holds the lap until it settles (settle).
        recorder.sample(tracker);
        if (tracker.pending != null) { recorder.holdLap(); }
        follow(from);
        recorder.sample(tracker);
        Pages.prepare();
    }

    // A pause's readings are taken first; a resume's while still paused, as the tracker's resume wants.
    // Over an auto pause (#208) the pause becomes the climber's: a change, kept.
    function pause() as Void {
        var from = tracker.phase;
        if (tracker.autoPaused) { changed = true; }
        tracker.pause(reading());
        settle();
        closeLap();
        follow(from);
    }

    function resume() as Void {
        var from = tracker.phase;
        tracker.resume(reading());
        follow(from);
    }

    // A calibration, at a point or to an altitude entered; the climb goes on from it.
    function calibrateAt(point as Number) as Void {
        var rd = reading(), from = tracker.phase, at = place(), o = tracker.offset;
        tracker.syncAt(point, rd);
        calibrated(true, point, at, o, rd);
        tracker.resume(rd);
        follow(from);
        recorder.sample(tracker);
    }

    function calibrateTo(known as Float) as Void {
        var rd = reading(), from = tracker.phase, at = place(), o = tracker.offset;
        tracker.calibrateTo(known, rd);
        calibrated(false, -1, at, o, rd);
        tracker.resume(rd);
        follow(from);
        recorder.sample(tracker);
    }

    // The place, metres from the head (negative on the approach), as the activity records it.
    function place() as Float { return tracker.d - tracker.shift(); }

    // A calibration's error for the activity (#53): how far it moved the place from the estimate (at,
    // before it) and the offset from o (before it; none, none moved).
    // Without an altitude in the reading, the offset waits (the tracker's pending): 0 for now, and the
    // change when it settles (settle).
    function calibrated(landmark as Boolean, point as Number, at as Float, o as Float?, rd as Reading) as Void {
        var now = tracker.offset;
        var change = o != null && now != null && tracker.pending == null ? now - o : 0.0;
        settleFrom = tracker.pending != null ? o : null;
        changed = true;
        recorder.calibrated(landmark, point, place() - at, change, clock());
    }

    // A waiting calibration's offset, settled by a reading with an altitude: its change to the recorder.
    // A lap held for the head's calibration (Recorder.holdLap) closes then, with it.
    function settle() as Void {
        if (tracker.pending != null) { return; }
        var o = settleFrom, now = tracker.offset;
        if (o != null) {
            settleFrom = null;
            if (now != null) { recorder.offsetSettled(now - o); }
        }
        closeLap();
    }

    // A lap held (Recorder.holdLap) closes, with the lap fields as they are now: at the settle, or at a
    // pause or an end that comes first, while the timer still runs.
    function closeLap() as Void {
        if (!recorder.lapWaiting()) { return; }
        recorder.sample(tracker);
        recorder.releaseLap();
    }

    // The activity follows the tracker's phase (#53).
    function follow(from as Tracker.Phase) as Void {
        if (tracker.phase != from) {
            changed = true;
            recorder.onPhase(from, tracker.phase);
        }
    }

    // End at a point, or here (-1); Resume on the summary undoes it.
    function end(point as Number) as Void {
        var from = tracker.phase;
        closeLap();
        tracker.end(point, reading());
        recorder.ended(point);
        follow(from);
    }

    function unend() as Void {
        var from = tracker.phase;
        tracker.unend();
        follow(from);
    }

    // Save or discard the climb, then the ready screen, a replay rewound to its start. Save follows an
    // end; Discard may also drop a paused climb that never ended (the pause menu's Discard, #158): the
    // recorder stops the activity's timer if it runs, then saves or discards the activity (#53). A save
    // that fails leaves the climb as it was, ended, for the climber to save again or discard; false
    // then.
    function save() as Boolean {
        if (!recorder.save(tracker)) { return false; }
        keepPrevious(tracker.bounds);
        changed = true;
        recorder = new NullRecorder();
        input.rewind();
        ready();
        return true;
    }

    function discard() as Void {
        changed = true;
        recorder.discard();
        recorder = new NullRecorder();
        input.rewind();
        ready();
    }

    // A climb kept for a resume (#54), its tracker restored already (Tracker.fromDict), paused where it
    // was: the part it was on in use again, a new activity with the counts kept (rec; the climb's
    // first is saved, or lost in a crash), its timer started at Continue, and the offset a calibration
    // waits to settle from (settle).
    function restore(t as Tracker, rec as Kept, settle as Float?) as Void {
        tracker = t;
        Climb.use(route, t.pausedFrom == Tracker.ASCENT ? :ferrata : :approach);
        settleFrom = settle;
        var r = newRecorder();
        r.restore(rec);
        recorder = r;
        changed = true;
        Pages.prepare();
    }

    // The demo plays one part from its start: the ferrata from the head, or the approach from its
    // start, its clock from 0 and its time of day going on from where it was.
    function demoPart(ferrata as Boolean) as Void {
        Climb.use(route, ferrata || !route.hasApproach() ? :ferrata : :approach);
        demoMs = 0;
        if (input instanceof DemoInput) { (input as DemoInput).restart(); }
    }
}

// The app's feed, made only by App.getInitialView for the app's view: its Recorder writes the watch's own activity
// (#53), in Ferrata Premium, and the climb is kept in the watch's storage for a resume (#54). Ferrata
// (Lite) and Ferrata Demo have no session (neither records, and neither asks for the Fit permissions:
// GarminSession is Premium's, premium/source, and (:nodemo)), and Ferrata Demo keeps no climb (keeps()
// is false there).
class AppFeed extends Feed {

    function initialize(r as Route) {
        Feed.initialize(r);
    }

    (:premium, :nodemo)
    function newSession(name as String) as FitSession { return new GarminSession(name); }

    // In the watch's storage, for the next launch (#54).
    function store(d as Dictionary?) as Void { Resume.write(d); }

    // In the watch's storage, one key a route (#74): an array of at most a section and one whole
    // numbers, under 100 bytes for the bundled routes. Storage that cannot take it or be read is no
    // reason to stop: then there is no previous climb.
    (:premium)
    function storePrevious(id as String, times as Array<Number>) as Void {
        try {
            Application.Storage.setValue(PREVIOUS + id, times as Array<Application.Storage.ValueType>);
            Application.Storage.deleteValue(OLD_PREVIOUS + id);
        } catch (e) {
        }
    }

    (:premium)
    function readPrevious(id as String) as Object? {
        try {
            return Application.Storage.getValue(PREVIOUS + id);
        } catch (e) {
            return null;
        }
    }

    // On moving time since #208 (owner, Q82): the times a build before kept, on active time, are under
    // "previous." and left unread, as another clock; the route has no previous climb until the next
    // save.
    (:premium)
    static const PREVIOUS = "moving.";
    (:premium)
    static const OLD_PREVIOUS = "previous.";
}
