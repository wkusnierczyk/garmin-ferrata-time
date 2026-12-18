using Toybox.Math;

import Toybox.Lang;

// One custom FIT field (FitContributor, #53): the value last set, which the tests read; the watch's
// own field (GarminField) writes it into the activity too.
class FitField {

    var value as Object? = null;

    function initialize() {
    }

    function set(v as Object) as Void {
        value = v;
    }
}

// The activity a climb is saved as (ActivityRecording.Session): start and stop its timer, a lap, save
// or discard it, and its custom fields. This one records nothing: the tests' sessions and the watch's
// own (GarminSession, in Ferrata only) extend it. type and mesg are FitContributor's DATA_TYPE_* and
// MESG_TYPE_* numbers (Recorder's own constants), so nothing outside GarminSession needs the Fit
// permissions Ferrata Demo does not ask for.
class FitSession {

    function initialize() {
    }

    function start() as Void {
    }

    function stop() as Void {
    }

    function addLap() as Void {
    }

    // True when the activity was saved (ActivityRecording's save may fail, e.g. with the storage full).
    function save() as Boolean {
        return true;
    }

    function discard() as Void {
    }

    function field(name as String, id as Number, type as Number, mesg as Number, count as Number, units as String) as FitField {
        return new FitField();
    }
}

// What a climb leaves in Garmin Connect when nothing is recorded: the demo, a replay build and the
// ready screen (Feed.records(), #57). Every call does nothing; Recorder, which records, has the same.
class NullRecorder {

    function initialize() {
    }

    // The climb started at t (the feed's clock, seconds since the epoch), calibrated there.
    // atPoint: calibrated at the point it started at (the head, the approach's start).
    function began(t as Number, atPoint as Boolean) as Void {
    }

    // The tracker's phase changed.
    function onPhase(from as Tracker.Phase, to as Tracker.Phase) as Void {
    }

    // Each tick of a started climb, after its reading.
    function sample(t as Tracker) as Void {
    }

    // The next lap waits (holdLap) until releaseLap: see Recorder.
    function holdLap() as Void {
    }

    function releaseLap() as Void {
    }

    // Whether a lap waits to be released.
    function lapWaiting() as Boolean {
        return false;
    }

    // A calibration (see Recorder).
    function calibrated(landmark as Boolean, point as Number, jump as Float, change as Float, t as Number) as Void {
    }

    // The last calibration's offset change, known only now: its reading had no altitude.
    function offsetSettled(change as Float) as Void {
    }

    // A GPS prompt at a point (#52): the head's offer, or a known point's pause.
    function prompted(point as Number) as Void {
    }

    // The climb ended at a point (-1: here).
    function ended(point as Number) as Void {
    }

    // The climber opened a menu: the pause menu (pause), or another (pages 20 and 21's, Ask).
    function menuOpened(pause as Boolean) as Void {
    }

    // ms more on a screen: its slot (Recorder.SLOT_APPROACH, or a page's number).
    function onScreen(slot as Number, ms as Number) as Void {
    }

    // True when saved, as nothing is to save here.
    function save(t as Tracker) as Boolean {
        return true;
    }

    function discard() as Void {
    }

    // The app stops with the climb not saved (#54): its activity so far saved, as it stands; the
    // save's result, null when there was nothing to save.
    function close(t as Tracker) as Boolean? {
        return null;
    }

    // What a resume keeps of the activity (#54): none here.
    function toDict() as Dictionary<String, Object>? {
        return null;
    }

    // The activity's counts kept (toDict), restored; false when anything is missing or wrong.
    function restore(k as Kept) as Boolean {
        return true;
    }
}

// The climb recorded as a Garmin activity (design/real-functionality.md, section 8; #53): a
// Mountaineering session named after the route's short name, its timer following the climb (stopped
// while paused), a lap for the approach and one for the ferrata, and custom fields for what the
// app knows and Garmin does not. Fields take numbers only in records, and an app has 256 bytes a
// message, so the layout is compact (docs/recording.md, and the PR for #53):
//
// - per record (each second; charted in Garmin Connect): the section (the ferrata's from 1; 0 on the
//   approach) and the place, metres from the head (negative on the approach, as a route's at);
//   hidden from the charts, the calibrations so far and the last one's error: how far it moved the
//   place, how much it changed the offset, and the seconds since the calibration before it (or the
//   start). A calibration is where the count steps, so each one is timed and placed by the record.
// - per lap (the approach, the ferrata; Garmin Connect's laps): the offset at the lap's end and the
//   drift during it: the approach's at the head, the ferrata's at the top or exit.
// - per session (the activity's summary): the last offset and the total drift; the calibrations at a
//   landmark (the start at a known point and the head's included) and to an altitude; the pause menus opened and the other menus
//   (pages 20 and 21's, Ask); the GPS prompts taken and
//   ignored; and, hidden, the seconds on each screen, an array: the approach's screen in slot 0, page
//   n in slot n (pages 1 to 37), by number, so it reads the same whatever the cycle; and the seconds in
//   each grade (#171, page 20's: the tracker's count), an array by grade, 0 the walk to 12 F/G.
//
// For the resume after a crash (#54), what is kept and restored (toDict, restore): atLandmark,
// atAltitude, pauseMenus, otherMenus, prompts, taken, promptedAt, screenMs, calT, part, lapDrift0 and
// lapDue, restored as a silent lap (restore: a crash before the head's calibration settled). Not
// lapHeld (onPhase turns it into lapDue at once). Not
// running (a restored climb is paused, its timer stopped), not session or fields (live objects: a
// restored climb makes a new session), and not the last* caches (a new session's fields are empty: a
// kept cache would hold back their first setData). After a restore, F_CALS is set again to atLandmark
// + atAltitude and the error fields are 0, and the restored climb enters by neither began nor
// onPhase(IDLE, ...): its timer starts at Continue, and part restored lets Start from head add the
// ferrata's lap once the new session has run on the approach; straight from the restore, the new
// session starts on the ferrata's lap, with no empty one before it (review of #185).
class Recorder extends NullRecorder {

    // FitContributor's numbers (DATA_TYPE_*, MESG_TYPE_*), not its constants: see FitSession.
    static const UINT8 = 2;
    static const SINT16 = 3;
    static const UINT16 = 4;
    static const SINT32 = 5;
    static const UINT32 = 6;
    static const FLOAT = 8;
    static const SESSION = 18;
    static const LAP = 19;
    static const RECORD = 20;

    // The fields' ids, as premium/resources-base/fit/fit.xml names them; never renumbered, so old activities read
    // the same.
    static const F_SECTION = 0;
    static const F_PLACE = 1;
    static const F_CALS = 2;
    static const F_CAL_JUMP = 3;
    static const F_CAL_CHANGE = 4;
    static const F_CAL_SINCE = 5;
    static const F_OFFSET = 6;
    static const F_DRIFT = 7;
    static const F_AT_LANDMARK = 8;
    static const F_AT_ALTITUDE = 9;
    static const F_PAUSE_MENUS = 10;
    static const F_PROMPTS_TAKEN = 11;
    static const F_PROMPTS_IGNORED = 12;
    static const F_SCREEN_TIME = 13;
    static const F_OTHER_MENUS = 14;
    static const F_LAP_OFFSET = 15;
    static const F_LAP_DRIFT = 16;
    static const F_GRADE_TIME = 17;

    // The screens' slots: the approach's own screen (F4), then the pages by number (1 to 37), then
    // pages 16L to 19L (38 to 41, #202: Pages.pageAt's LEFT to LEFT + 3, plus 1), then page 32P (42,
    // #209: Pages.PLAIN, plus 1).
    static const SLOT_APPROACH = 0;
    static const SLOTS = 43;
    // The most a UINT16 holds, less FIT's invalid value.
    static const MAX16 = 65534;

    var session as FitSession;
    var fields as Dictionary<Number, FitField> = {} as Dictionary<Number, FitField>;

    // Whether the timer runs, and the part the current lap is (APPROACH or ASCENT; IDLE before the
    // first).
    var running as Boolean = false;
    // Whether the timer has ever run: a session never started is not saved (closing).
    var started as Boolean = false;
    var part as Tracker.Phase = Tracker.IDLE;
    // The usage (#53): calibrations at a landmark and to an altitude, the menus opened (the pause menu, the others), the GPS prompts
    // and how many were taken (a calibration or an end at the prompted point before the next prompt,
    // calibration or end); the point last prompted, -1 for none; the milliseconds on each screen.
    var atLandmark as Number = 0;
    var atAltitude as Number = 0;
    var pauseMenus as Number = 0;
    var otherMenus as Number = 0;
    var prompts as Number = 0;
    var taken as Number = 0;
    var promptedAt as Number = -1;
    var screenMs as Array<Number>;
    // When the last calibration was, the start's at first: seconds since the epoch (Time.now(), the
    // feed's clock), so cal_since holds across midnight and across a relaunch (#54), which the
    // readings' time of day does not. The watch's clock set between two calibrations moves it by as
    // much; the tests drive the feed's clock.
    var calT as Number = 0;
    // The record values last set, so a field is set only when it changes (Smart Recording).
    var lastSection as Number = -1;
    var lastPlace as Number? = null;
    var lastOffset as Float? = null;
    var lastDrift as Float? = null;
    // The total drift when the current lap started: the lap's drift is what came since.
    var lapDrift0 as Float = 0.0;
    // Whether the next lap waits (lapHeld), and whether one is waiting (lapDue): see holdLap.
    var lapHeld as Boolean = false;
    var lapDue as Boolean = false;
    // Whether the lap due only restarts its drift, no lap added: Start from head as a restored
    // session's first part (#54, review of #185).
    var lapSilent as Boolean = false;

    function initialize(s as FitSession) {
        NullRecorder.initialize();
        session = s;
        screenMs = new Array<Number>[SLOTS];
        for (var i = 0; i < SLOTS; i++) { screenMs[i] = 0; }
        add(F_SECTION, "section", UINT8, RECORD, 1, "");
        add(F_PLACE, "place", SINT32, RECORD, 1, "m");
        add(F_CALS, "calibrations", UINT8, RECORD, 1, "");
        add(F_CAL_JUMP, "cal_place_jump", SINT16, RECORD, 1, "m");
        add(F_CAL_CHANGE, "cal_offset_change", FLOAT, RECORD, 1, "m");
        add(F_CAL_SINCE, "cal_since", UINT32, RECORD, 1, "s");
        add(F_OFFSET, "offset", FLOAT, SESSION, 1, "m");
        add(F_DRIFT, "drift", FLOAT, SESSION, 1, "m");
        add(F_AT_LANDMARK, "cal_at_landmark", UINT8, SESSION, 1, "");
        add(F_AT_ALTITUDE, "cal_at_altitude", UINT8, SESSION, 1, "");
        add(F_PAUSE_MENUS, "pause_menus", UINT16, SESSION, 1, "");
        add(F_OTHER_MENUS, "other_menus", UINT16, SESSION, 1, "");
        add(F_PROMPTS_TAKEN, "prompts_taken", UINT8, SESSION, 1, "");
        add(F_PROMPTS_IGNORED, "prompts_ignored", UINT8, SESSION, 1, "");
        add(F_SCREEN_TIME, "screen_time", UINT16, SESSION, SLOTS, "s");
        add(F_LAP_OFFSET, "lap_offset", FLOAT, LAP, 1, "m");
        add(F_LAP_DRIFT, "lap_drift", FLOAT, LAP, 1, "m");
        add(F_GRADE_TIME, "grade_time", UINT16, SESSION, 13, "s");
        // No calibration yet: the error fields read 0 until the first.
        set(F_CALS, 0);
        set(F_CAL_JUMP, 0);
        set(F_CAL_CHANGE, 0.0);
        set(F_CAL_SINCE, 0);
    }

    function add(id as Number, name as String, type as Number, mesg as Number, count as Number, units as String) as Void {
        fields[id] = session.field(name, id, type, mesg, count, units);
    }

    function set(id as Number, v as Object) as Void {
        var f = fields[id];
        if (f != null) { f.set(v); }
    }

    // A start at the head or the approach's start sets the offset from a known point: a calibration at
    // a landmark, as every later one is (owner, on PR #177), with no error (nothing came before it). A
    // start at an altitude entered is not counted.
    function began(t as Number, atPoint as Boolean) as Void {
        calT = t;
        if (atPoint) {
            atLandmark++;
            set(F_CALS, clamp(atLandmark + atAltitude, 254));
        }
    }

    // The timer runs on the approach and the ferrata, and stops while paused and at the end. Onto the
    // ferrata from the approach, going or paused, a new lap: the approach's ends at the head, with its
    // offset and drift as the last sample set them (the feed samples just before, the head's
    // calibration in them); the ferrata's starts with the offset as it is and no drift.
    function onPhase(from as Tracker.Phase, to as Tracker.Phase) as Void {
        if (to == Tracker.APPROACH || to == Tracker.ASCENT) {
            // A restored climb's session that has not run yet (#54): onto the ferrata it starts with the
            // ferrata's lap, not an empty one first (the approach's lap is in the first activity).
            var fresh = !started && part != Tracker.IDLE;
            if (!running) {
                session.start();
                running = true;
                started = true;
            }
            if (fresh && part != to) {
                // Its lap counts drift from after the head's calibration, which belongs to the
                // approach, in the first activity: from now, or once a waiting one settles (holdLap).
                if (lapHeld) {
                    lapHeld = false;
                    lapDue = true;
                    lapSilent = true;
                } else {
                    restartLap();
                }
            } else if (part != Tracker.IDLE && part != to) {
                if (lapHeld) {
                    lapHeld = false;
                    lapDue = true;
                } else {
                    newLap();
                }
            }
            part = to;
        } else if (running) {
            session.stop();
            running = false;
        }
    }

    // The lap ends: written with the lap fields as the last sample set them; the next starts with the
    // offset as it is and no drift.
    function newLap() as Void {
        session.addLap();
        restartLap();
    }

    // The current lap counts from here: its offset as it is, its drift from the total now.
    function restartLap() as Void {
        var dr = lastDrift;
        lapDrift0 = dr != null ? dr : 0.0;
        var o = lastOffset;
        if (o != null) { set(F_LAP_OFFSET, o); }
        set(F_LAP_DRIFT, 0.0);
    }

    // Start from head whose calibration waits for an altitude (the tracker's pending): the approach's
    // lap stays open until it settles, so it closes with the head's offset and drift, not the
    // ferrata's (review of #177). The feed releases it once the calibration settles, or at a pause or
    // an end before that, while the timer still runs.
    function holdLap() as Void {
        lapHeld = true;
    }

    function lapWaiting() as Boolean {
        return lapDue;
    }

    function releaseLap() as Void {
        lapHeld = false;
        if (lapDue) {
            lapDue = false;
            if (lapSilent) {
                lapSilent = false;
                restartLap();
            } else {
                newLap();
            }
        }
    }

    function sample(t as Tracker) as Void {
        var section = Climb.FERRATA ? t.state().cur + 1 : 0;
        if (section != lastSection) {
            set(F_SECTION, section);
            lastSection = section;
        }
        var place = Math.round(t.d - t.shift()).toNumber();
        if (place != lastPlace) {
            set(F_PLACE, place);
            lastPlace = place;
        }
        summary(t);
    }

    // The session's offset and drift, as they are now, and the lap's: the same offset, and the drift
    // since the lap started.
    function summary(t as Tracker) as Void {
        var o = t.offset, dr = t.drift();
        if (o != null && o != lastOffset) {
            set(F_OFFSET, o);
            set(F_LAP_OFFSET, o);
            lastOffset = o;
        }
        if (dr != lastDrift) {
            set(F_DRIFT, dr);
            set(F_LAP_DRIFT, dr - lapDrift0);
            lastDrift = dr;
        }
    }

    // A calibration the climber made: at a landmark (a point, the head's at Start from head included)
    // or to an altitude entered; jump, metres the place moved (the point's at less the estimate, at a
    // point); change, metres the offset moved; t, the feed's clock (calT). A calibration at the point last
    // prompted takes the prompt.
    function calibrated(landmark as Boolean, point as Number, jump as Float, change as Float, t as Number) as Void {
        if (landmark) { atLandmark++; } else { atAltitude++; }
        if (landmark && point >= 0 && point == promptedAt) { taken++; }
        promptedAt = -1;
        set(F_CALS, clamp(atLandmark + atAltitude, 254));
        var j = Math.round(jump).toNumber();
        set(F_CAL_JUMP, j > 32766 ? 32766 : (j < -32767 ? -32767 : j));
        set(F_CAL_CHANGE, change);
        set(F_CAL_SINCE, t > calT ? t - calT : 0);
        calT = t;
    }

    // A calibration whose reading had no altitude waits for the first that has one (Tracker.sync):
    // its offset change is set then, not left at 0 (review of #177).
    function offsetSettled(change as Float) as Void {
        set(F_CAL_CHANGE, change);
    }

    function prompted(point as Number) as Void {
        prompts++;
        promptedAt = point;
    }

    // An end at the point last prompted (the top, an exit) takes the prompt: the climber did what it
    // offered (review of #177).
    function ended(point as Number) as Void {
        if (point >= 0 && point == promptedAt) { taken++; }
        promptedAt = -1;
    }

    function menuOpened(pause as Boolean) as Void {
        if (pause) { pauseMenus++; } else { otherMenus++; }
    }

    function onScreen(slot as Number, ms as Number) as Void {
        if (slot >= 0 && slot < SLOTS) { screenMs[slot] += ms; }
    }

    // The summary's fields, then the activity saved; the timer stopped first if it runs (an end stops
    // it already). False when the save failed: the session is kept, to try again or discard.
    function save(t as Tracker) as Boolean {
        summary(t);
        set(F_AT_LANDMARK, clamp(atLandmark, 254));
        set(F_AT_ALTITUDE, clamp(atAltitude, 254));
        set(F_PAUSE_MENUS, clamp(pauseMenus, MAX16));
        set(F_OTHER_MENUS, clamp(otherMenus, MAX16));
        set(F_PROMPTS_TAKEN, clamp(taken, 254));
        set(F_PROMPTS_IGNORED, clamp(prompts - taken, 254));
        var secs = new Array<Number>[SLOTS];
        for (var i = 0; i < SLOTS; i++) { secs[i] = clamp(screenMs[i] / 1000, MAX16); }
        set(F_SCREEN_TIME, secs);
        // The time in each grade (#171), the tracker's count so far: a resumed climb's goes on from the
        // first activity's, as the other counts do.
        var g = new Array<Number>[13];
        for (var i = 0; i < 13; i++) { g[i] = clamp(t.gradeS[i], MAX16); }
        set(F_GRADE_TIME, g);
        stopTimer();
        return session.save();
    }

    // Nothing kept: also for a paused climb that never ended (the pause menu's Discard, #158).
    function discard() as Void {
        stopTimer();
        session.discard();
    }

    // A session whose timer never ran (a restored climb not yet continued) has nothing to save.
    function close(t as Tracker) as Boolean? {
        return started ? save(t) : null;
    }

    function toDict() as Dictionary<String, Object>? {
        return {
            "land" => atLandmark, "alt" => atAltitude, "pause" => pauseMenus, "other" => otherMenus,
            "prompts" => prompts, "taken" => taken, "promptedAt" => promptedAt, "screen" => screenMs,
            "calT" => calT, "part" => part as Number, "lap0" => lapDrift0, "due" => lapDue
        } as Dictionary<String, Object>;
    }

    // Into a new recorder, before its session starts: the counts go on from where they were, and the
    // record's calibrations field from their sum.
    function restore(k as Kept) as Boolean {
        atLandmark = k.num("land");
        atAltitude = k.num("alt");
        pauseMenus = k.num("pause");
        otherMenus = k.num("other");
        prompts = k.num("prompts");
        taken = k.num("taken");
        promptedAt = k.num("promptedAt");
        var ms = k.nums("screen", 0);
        calT = k.num("calT");
        var p = k.num("part");
        lapDrift0 = k.float("lap0");
        // A lap due (Start from head whose calibration still waits for an altitude) is restored as a
        // silent one: when the calibration settles, the ferrata's lap restarts its drift after the
        // head's correction, with no lap added (the approach's is in the first activity; Codex on
        // #185). Missing in a climb kept before it was kept: none due.
        var due = k.d.hasKey("due") ? k.bool("due") : false;
        if (!k.ok || ms.size() > SLOTS || (p != Tracker.APPROACH && p != Tracker.ASCENT)) { return false; }
        // A climb kept with fewer screens (38, before pages 16L to 19L; 42, before page 32P) has none
        // of the time on the screens added since: 0 on each.
        while (ms.size() < SLOTS) { ms.add(0); }
        if (atLandmark < 0 || atAltitude < 0 || pauseMenus < 0 || otherMenus < 0 || taken < 0 || prompts < taken) { return false; }
        screenMs = ms;
        part = p as Tracker.Phase;
        lapDue = due;
        lapSilent = due;
        set(F_CALS, clamp(atLandmark + atAltitude, 254));
        return true;
    }

    function stopTimer() as Void {
        if (running) {
            session.stop();
            running = false;
        }
    }

    function clamp(v as Number, max as Number) as Number {
        return v > max ? max : (v < 0 ? 0 : v);
    }
}
