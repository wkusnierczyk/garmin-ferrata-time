using Toybox.Math;

import Toybox.Lang;

// One reading from an input (the watch's sensors, or the demo): the watch's altitude in metres, null
// when it has none yet; the position, null without a fix; t in seconds since the local midnight of
// the day the input started, monotonic (it keeps counting past midnight), so it gives the clock too.
class Reading {
    var alt as Float?;
    var lat as Float?;
    var lon as Float?;
    var t as Number;

    function initialize(a as Float?, la as Float?, lo as Float?, time as Number) {
        alt = a;
        lat = la;
        lon = lo;
        t = time;
    }
}

// The climb (design/real-functionality.md, sections 6 and 7): its phase, the app's own altitude offset
// (the watch's calibration is never touched), the place on the route and the pace. Fed readings; the
// pages draw the state() it builds. The place is in metres along the part in use (Climb.use): the
// approach, or the ferrata from its head.
class Tracker {

    enum Phase { IDLE, APPROACH, ASCENT, PAUSED, ENDED }

    var route as Route;
    var phase as Phase = IDLE;
    // The phase a pause came from, to resume to.
    var pausedFrom as Phase? = null;
    // Known altitude less the watch's, from the last sync; null until the first.
    var offset as Float? = null;
    // The change in offset at each sync after the first.
    var drifts as Array<Float> = [] as Array<Float>;
    // The place, metres along the part, and the synced altitude less the part's start altitude (net).
    var d as Float = 0.0;
    var u as Float = 0.0;
    // Own pace against the guidebook: moving minutes taken (the part's active time, pauses left out as
    // the stopwatch's, owner, #195, less the part's resting, standing still detected, owner, Q72, #208;
    // movingS) per guidebook minute, counted from the guidebook minute the part started at (m0: 0 from
    // its start, more after an At altitude start partway). The forecasts project it from the clock, so
    // a rest already taken counts once, in the clock, never again for every minute ahead.
    var pace as Float = 1.0;
    var m0 as Float = 0.0;
    // The pace assumed until enough is done to trust the climber's own: 1, or the demo's (#50), so the
    // demo's time left reads as 0.1.0's from the first minute.
    var basePace as Float = 1.0;

    // When the part started, the last sync, the last reading, and up to when the place has been moved
    // by time (active time only: a pause never moves it), in reading seconds; the watch's last
    // altitude (null when the last reading had none); the clock at the start of the part, in minutes.
    var partT as Number = 0;
    var syncT as Number = 0;
    var lastT as Number = 0;
    var moveT as Number = 0;
    var alt as Float? = null;
    var startClock as Float = 0.0;
    // A known altitude confirmed while the watch had none: synced at the first reading that has one;
    // pendingGuess when it is an altitude the climber entered.
    var pending as Float? = null;
    var pendingGuess as Boolean = false;
    // Whether the offset came from a known point, else from an altitude the climber entered (a guess,
    // design section 6): only the change from one known point's offset to the next is drift.
    var fromKnown as Boolean = false;
    // The points calibrated at in this climb (indices into the route's points): Calibrate does not
    // suggest them again (#51).
    var calibratedAt as Array<Number> = [] as Array<Number>;
    // The activity's time, in seconds: the approach and the ferrata while not paused, as Garmin's timer.
    var activeS as Number = 0;
    // activeS when the part started: the pace counts the part's active time only (#195).
    var partActiveS as Number = 0;
    // As the climb was before the end, for Resume on the summary to undo it: the phase, the place, the
    // height and how many drifts there were.
    var endedFrom as Phase? = null;
    var endD as Float = 0.0;
    var endU as Float = 0.0;
    var endDrifts as Number = 0;
    // On the approach, the metres to the head the last reading's GPS fix gave (#113), kept through a
    // pause; null when it had none, or the route no coordinates to measure it by. The route's track and the head's position,
    // looked up once.
    var headLeft as Float? = null;
    // Metres the climber still has to go before the place, beyond the approach's start: from a straight
    // line to the head longer than the approach, carried when the fix goes, and taken off first by
    // time (Codex on #139). 0 at the next fix and on the ferrata.
    var beyond as Float = 0.0;
    // Whether the part has had a fix on the approach's track yet.
    var fixed as Boolean = false;
    // Whether the last reading's fix was more than OFF_TRACK from the file's track (#143): headLeft is
    // then the straight line to the head, and toHead shows the larger of it and the path left.
    var offTrack as Boolean = false;
    var track as Array<[Float, Float, Float]>;
    // Whether track is the file's (#143), a path, which a fix can be off; a track of the points is a
    // straight line between them, so the cutoff is not applied to it.
    var fileTrack as Boolean = false;
    var headAt as [Float, Float]?;
    // The last reading's GPS fix, [lat, lon], null without one (#52): the prompts and Calibrate's
    // suggestion measure from it. Kept through a pause, as the readings go on.
    var fix as [Float, Float]? = null;
    // The climb's last GPS fix, kept through the readings without one (fix goes null once a fix is 30 s
    // old or poor): where pages 24 and 25 work the sun out on a route whose head has no position (#71).
    // Every reading updates it, whatever screen is shown; a new climb has a new tracker, with none.
    var lastFix as [Float, Float]? = null;
    // Pages 32P and 32 to 34 (#209, #74). Whether the part is the ferrata (begin). The ferrata's active seconds
    // (activeS less partActiveS: pauses left out) at each section boundary the place has passed, from
    // the head's 0 on: what a saved climb keeps as the route's previous climb (Feed.save, page 33);
    // empty on the approach. How many there were before the end, for Resume on the summary.
    // A climb started partway up the ferrata (At altitude on a route without an approach, startAt)
    // passed no boundary below its start in time: it takes none (bounds empty), so it is never kept
    // as a previous climb. Where the part started, metres along it: page 32P and 32 to 34's average counts
    // from there (Numbers.startD).
    // Page 33's (#295: Premium's, as the page is; Lite neither counts nor keeps them).
    (:premium)
    var onFerrata as Boolean = false;
    (:premium)
    var bounds as Array<Number> = [] as Array<Number>;
    var startD as Float = 0.0;
    (:premium)
    var endBounds as Number = 0;
    // The climb rate now (rate): the watch's own altitude, not the offset's (a calibration moves no
    // height climbed), against the ferrata's active seconds, a sample every RATE_STEP of them, the
    // oldest one before RATE_WINDOW kept to interpolate at its start; and the last reading's.
    var rateT as Array<Number> = [] as Array<Number>;
    var rateA as Array<Float> = [] as Array<Float>;
    var nowT as Number = 0;
    var nowA as Float = 0.0;
    // The watch's battery through the climb (#72): every reading adds the charge, whatever screen is
    // shown, for pages 26 and 27's rate of fall; a new climb has a new tracker, counting from its first.
    // Premium's, as the pages are (#295): Lite reads no battery.
    (:premium)
    var drain as Drain = new Drain();
    // Standing still (#75, pages 35 and 36): the activity's resting time and its stops, from Start (the
    // approach too, as the activity's time) and pauses left out, as the activity's: samples of the
    // watch's altitude and the GPS fix every STILL_STEP of the activity's time (activeS), the oldest one
    // at or before STILL_WINDOW kept; the closed stops' seconds and how many stops (the open one
    // counted); the open stop's start (a resume keeps a stop going on open from the moment kept, so a
    // stop standing on through the resume, or several, is the same one), and the last closed one's end.
    var stillT as Array<Number> = [] as Array<Number>;
    var stillA as Array<Float> = [] as Array<Float>;
    var stillP as Array<[Float, Float]?> = [] as Array<[Float, Float]?>;
    var restS as Number = 0;
    var stops as Number = 0;
    var stillFrom as Number? = null;
    var stillEnd as Number? = null;
    // Standing still and Auto Pause (#208) count on the activity's clock (actS): activeS and the time
    // auto-paused (autoS), so a stop runs on through an auto pause and its time is resting; a manual
    // pause adds to neither. The part's own resting, for its pace (movingS): resting() less partRestS,
    // what it was when the part started, the window counted before the part's start added to it when
    // a stop is first seen after it (the detection counts back to the window's start); autoS when the
    // part started (partAutoS).
    var autoS as Number = 0;
    var partAutoS as Number = 0;
    var partRestS as Number = 0;
    // Auto Pause (#208): the setting (the feed sets it, never in the demo), and whether the pause is
    // one it made: a stop seen pauses the climb as a manual pause does, and the first sample that does
    // not stand still, or Start, resumes it. Whether the last sample opened or closed a stop.
    var autoPause as Boolean = false;
    var autoPaused as Boolean = false;
    var opened as Boolean = false;
    var closed as Boolean = false;
    // Ferrata Demo (#208): no standing still detected (no sensors, no Auto Pause); the part's resting
    // is the demo's stops (demoRestS, seconds), which its clock has in it, as its input gives them with
    // each reading (DemoInput.restS): from the demo's own minute, not from the place, which the rests
    // themselves hold back.
    var demoRests as Boolean = false;
    var demoRestS as Number = 0;
    // The part's resting at the last reading, in seconds of its active time (restNow): time moves the
    // place by moving time, so what it grew by since is taken off (#208); and what is still to take off
    // (restDebt): a stop seen counts back to its window's start, 2 minutes at once, more than the
    // seconds since the last reading, so the rest is taken off the time that comes after. Cleared when
    // the place is set (a fix on the approach's track, a calibration at a point, a new part) and not
    // kept for a resume (#54): the place is kept as it was.
    var lastRest as Number = 0;
    var restDebt as Number = 0;
    // Page 20 (#171): the ferrata's active seconds in each grade, by grade (Climb.GRADE: 0 the walk to
    // 12 F/G), counted as the climb goes: each reading's active time (pauses left out, an auto pause's
    // too, as the activity's timer) to the grade of the section the place was in until it, so the rows
    // and the rests' time add up to the ferrata's active time (page 16's stopwatch). A rest's time and the
    // approach's count in none. Kept for a resume (#54) and written to the activity (Recorder,
    // F_GRADE_TIME). Premium's, as page 20 and the recording are (#295): Lite counts none.
    (:premium)
    var gradeS as Array<Number> = noGrades();

    // Guidebook minutes done before the pace is trusted; until then it is basePace (my call, the plan).
    static const PACE_AFTER = 10;
    // The band: 10 m at a sync, 5 m more every 30 minutes since, at most 50 (my call, the plan; to be
    // set by the ground-truth data).
    const BAND = 10;
    const BAND_STEP = 5;
    const BAND_EVERY = 30;
    const BAND_MAX = 50;
    // Metres from the approach's track beyond which a fix is off it, not snapped (owner, #143).
    const OFF_TRACK = 200.0;
    // "Current" on pages 32P and 32 to 34 (owner, 2026-11-30, #74): the height gained over the last 3 minutes
    // of active time (Garmin's own is a 30 s average, within the barometer's noise and the belay stops
    // at a ferrata's rates); a sample every 10 s of it, and a rate only once a minute of it is there.
    static const RATE_WINDOW = 180;
    static const RATE_STEP = 10;
    static const RATE_MIN = 60;
    // Standing still (owner, 2026-11-30, #75): the altitude within STILL_ALT metres (highest less
    // lowest) and the GPS fixes within STILL_MOVE metres (the first and last with one; the altitude
    // alone with fewer than two) over
    // STILL_WINDOW seconds of the activity, sampled every STILL_STEP; the whole window then counts as
    // resting. A stop that starts again within STILL_MERGE of the last one's end is that stop going on
    // (a shuffle on a ledge), the moment between counted as resting. Tuned on the owner's Daubenhorn
    // recording (2025-08-07, 8 h 28 without a pause) through the replay input at a reading a second: 24
    // stops of 2 to 24 minutes, 2 h 20 resting (design/page-35.md).
    static const STILL_WINDOW = 120;
    static const STILL_STEP = 10;
    static const STILL_ALT = 2.0;
    static const STILL_MOVE = 30.0;
    static const STILL_MERGE = 60;

    function initialize(r as Route) {
        route = r;
        headAt = r.headPosition();
        // A track that does not cover the whole approach is no track (Codex on #139): snapped to one that
        // stops short of the head, the distance could never fall below its last point's; to one that
        // starts partway, a climber before its first point would be put there. It covers it when the
        // head (at 0, the last point) and the approach's start (at 0 along, the first) have coordinates.
        var tr = r.approachTrack();
        track = headAt != null && tr.size() >= 2 && tr[0][2] <= 0.0 ? tr : [] as Array<[Float, Float, Float]>;
        fileTrack = track.size() > 0 && r.track != null;
    }

    // Start the climb where the climber says: :head (the ferrata, synced to the head),
    // :approachPoint (the approach, synced to its start) or :elsewhere (the approach when the route
    // has one, else the ferrata; unsynced).
    function start(where as Symbol, rd as Reading) as Void {
        fresh();
        var ferrata = where == :head || where == :elsewhere && !route.hasApproach();
        begin(ferrata, rd);
        if (where != :elsewhere) { sync(Climb.START_ALT.toFloat(), rd); }
        if (where == :head) { calibratedAt.add(route.point("head")); }
        var s = synced(rd);
        if (s != null) { u = s; }
    }

    // Start at an altitude the climber entered (At altitude, #51): on the approach when the route has
    // one, else on the ferrata; calibrated to it, a guess, so no drift; the place the point at that
    // altitude nearest the part's start.
    function startAt(known as Float, rd as Reading) as Void {
        fresh();
        begin(!route.hasApproach(), rd);
        guess(known, rd);
        d = Climb.distanceAtNet(known - Climb.START_ALT, 0.0);
        m0 = Climb.minuteAtDistance(d);
        startD = d;
        if (d > 0) { clearBounds(); }
        var s = synced(rd);
        if (s != null) { u = s; }
    }

    // Leave the approach for the ferrata: synced to the head, the change in offset a drift.
    function startAscent(rd as Reading) as Void {
        takeTime(rd);
        begin(true, rd);
        pausedFrom = null;
        sync(Climb.START_ALT.toFloat(), rd);
        calibratedAt.add(route.point("head"));
        var s = synced(rd);
        if (s != null) { u = s; }
    }

    // A manual pause. Over an auto pause (#208), one made before or at this reading, the pause becomes
    // the climber's: its time so far stays resting, from here nothing counts.
    function pause(rd as Reading) as Void {
        if (phase != APPROACH && phase != ASCENT && !autoPaused) { return; }
        update(rd);
        if (phase == PAUSED) {
            autoPaused = false;
            return;
        }
        moveT = rd.t;
        pausedFrom = phase;
        phase = PAUSED;
    }

    // The resume reading is taken while still paused, so the pause up to it is never counted as
    // moving, whether or not a paused reading came just before (Codex on #89). An auto pause (#208)
    // resumes so at Start; one its own reading resumes already is resumed.
    function resume(rd as Reading) as Void {
        if (phase != PAUSED) { return; }
        update(rd);
        if (phase != PAUSED) { return; }
        phase = pausedFrom as Phase;
        pausedFrom = null;
        autoPaused = false;
    }

    // Calibrate at a known point (an index into the route's points) the climber confirms. A point in
    // the part in use (the head, a landmark, an exit, the top: Calibrate's list, #51) also sets the
    // place to it, even behind: the climber said where they are.
    function syncAt(point as Number, rd as Reading) as Void {
        if (phase == IDLE || phase == ENDED) { return; }
        var p = route.points[point];
        takeTime(rd);
        alt = rd.alt;
        var known = p["alt"];
        if (known != null) { sync((known as Number).toFloat(), rd); }
        if (calibratedAt.indexOf(point) < 0) { calibratedAt.add(point); }
        if (["head", "landmark", "exit", "top"].indexOf(p["kind"] as String) >= 0) {
            var at = (p["at"] as Number) + shift();
            // The place is known now: time moves it on from here, and the band starts again.
            // The pace follows the corrected place at once (Codex on #89).
            if (at >= 0 && at <= Climb.totalD()) { moveTo(at.toFloat(), rd); }
        }
        var s = synced(rd);
        if (s != null) { u = s; }
        passBounds();
    }

    // Calibrate to an altitude the climber entered (At altitude, #51): a guess, so the offset changes
    // without a drift; the place moves to the point at that altitude nearest the estimate, back or on.
    function calibrateTo(known as Float, rd as Reading) as Void {
        if (phase == IDLE || phase == ENDED) { return; }
        takeTime(rd);
        alt = rd.alt;
        guess(known, rd);
        moveTo(Climb.distanceAtNet(known - Climb.START_ALT, d), rd);
        var s = synced(rd);
        if (s != null) { u = s; }
        passBounds();
    }

    // End at a point (-1: here, no check): its altitude, when known, is checked against the watch's
    // and the drift kept, not applied to the climb done; the place is set to the point, as the climber
    // says they are there (#51). Resume undoes it (unend).
    function end(point as Number, rd as Reading) as Void {
        if (phase == IDLE || phase == ENDED) { return; }
        takeTime(rd);
        endedFrom = phase;
        endD = d;
        endU = u;
        endDrifts = drifts.size();
        markEndBounds();
        if (point >= 0) {
            var p = route.points[point];
            var known = p["alt"];
            var a = rd.alt, o = offset;
            if (known != null && a != null && o != null && fromKnown) { drifts.add((known as Number) - a - o); }
            var at = (p["at"] as Number) + shift();
            if (at >= 0 && at <= Climb.totalD()) {
                d = at.toFloat();
                u = Climb.netAtDistance(d);
            }
        }
        passBounds();
        phase = ENDED;
    }

    // Resume from the summary: the climb paused as it was before the end, the end's check undone.
    function unend() as Void {
        if (phase != ENDED) { return; }
        d = endD;
        u = endU;
        drifts = drifts.slice(0, endDrifts);
        unendBounds();
        if (endedFrom != PAUSED) { pausedFrom = endedFrom; }
        endedFrom = null;
        phase = PAUSED;
    }

    // The sum of the drifts, in metres.
    function drift() as Float {
        var sum = 0.0;
        for (var i = 0; i < drifts.size(); i++) { sum += drifts[i]; }
        return sum;
    }

    // A new reading: the height maps to a stretch of the route ahead (Climb.stretchAhead), time moves
    // the place within it at the climber's pace, and the place never goes back. Time moves it on from
    // where it is by the moving time since the last reading (active time less the resting seen, #208),
    // so a pause, a rest or a landmark sync is never undone. Unsynced, time alone moves it; with no
    // altitude, it holds (the time waits for the next reading with one). Paused, nothing moves, the
    // pace included: it counts moving time only.
    function update(rd as Reading) as Void {
        if (phase == IDLE || phase == ENDED) { return; }
        takeTime(rd);
        addCharge(rd.t);
        alt = rd.alt;
        var la = rd.lat, lo = rd.lon;
        fix = la != null && lo != null ? [la, lo] as [Float, Float] : null;
        if (fix != null) { lastFix = fix; }
        sampleStill(rd);
        // Time moves the place by moving time (#208), as the pace counts it: the resting since the last
        // reading is no time on the route (a stop seen counts back to its window's start, taking
        // that much off at once).
        var rest = restNow(), grew = rest - lastRest;
        lastRest = rest;
        if (grew > 0) { restDebt += grew; }
        var known = pending;
        if (known != null) {
            if (pendingGuess) { guess(known, rd); } else { sync(known, rd); }
        }
        // A fix on the approach's track sets the place (its rest debt cleared there): the auto pause's
        // step still follows (Codex on PR #212), as on every other reading.
        if (approachByGps(rd)) {
            autoStep(rd);
            return;
        }
        if (phase == APPROACH && rd.alt != null) { walkBeyond(rd); }
        // While metres beyond the approach's start are carried, the place holds at the start: neither
        // time nor height moves it (Codex on #139).
        if (phase == PAUSED) {
            moveT = rd.t;
        } else if (rd.alt != null && !(phase == APPROACH && beyond > 0)) {
            var dt = rd.t - moveT, off = dt <= 0 ? 0 : (restDebt < dt ? restDebt : dt);
            restDebt -= off;
            var active = (dt - off) / 60.0;
            moveT = rd.t;
            var timeD = Climb.distanceAtMinute(Climb.minuteAtDistance(d) + active / pace);
            var s = synced(rd);
            var to = timeD;
            if (s != null) {
                u = s;
                var stretch = Climb.stretchAhead(d, u);
                to = timeD < stretch[0] ? stretch[0] : (timeD > stretch[1] ? stretch[1] : timeD);
            }
            if (to > d) { d = to; }
        }
        // A reading without altitude moves nothing, so it leaves the pace as it was: the time it
        // skipped is caught up at the next reading at that pace (Codex on #89).
        if (rd.alt != null) { repace(); }
        passBounds();
        sampleRate(rd);
        autoStep(rd);
    }

    // ---------------------------------------------------------------- Auto Pause (#208)

    // After a reading: a stop seen on the approach or the ferrata pauses the climb when Auto Pause is
    // on, as a manual pause does (the activity's timer stops: the feed follows the phase), the place
    // and the pace held; the first sample after it that does not stand still resumes it, as does the
    // setting turned off. The 2 minutes before a stop is seen stay in the activity's timer (a timer is
    // not paused back in time), counted as resting all the same.
    function autoStep(rd as Reading) as Void {
        if (autoPaused) {
            if (closed || !autoPause) {
                phase = pausedFrom as Phase;
                pausedFrom = null;
                autoPaused = false;
            }
        } else if (opened && autoPause && !demoRests && (phase == APPROACH || phase == ASCENT)) {
            moveT = rd.t;
            pausedFrom = phase;
            phase = PAUSED;
            autoPaused = true;
        }
        opened = false;
        closed = false;
    }

    // The activity's clock, in seconds: its active time and the time auto-paused (#208).
    function actS() as Number { return activeS + autoS; }

    // ---------------------------------------------------------------- pages 32P and 32 to 34 (#209, #74)

    // The boundaries the place has reached since the last: each takes the ferrata's moving seconds now
    // (movingS: the clock of the pace, rests left out, so climbs with Auto Pause on and off compare on
    // one clock; owner, Q82, #208; a jump over several, at a landmark, gives them all the same). Never
    // on the approach; a place moved back (a landmark behind) keeps the boundaries passed.
    (:premium)
    function passBounds() as Void {
        if (!onFerrata || bounds.size() == 0) { return; }
        var n = Climb.count(), t = movingS();
        // Never before the last: a stop seen counts back 2 minutes, which may reach behind a boundary
        // already passed (Codex on PR #212); the times must not go down (Feed.checkPrevious).
        var last = bounds[bounds.size() - 1];
        if (t < last) { t = last; }
        while (bounds.size() <= n && d >= Climb.dAt(bounds.size()) - 0.5) { bounds.add(t); }
    }

    // A reading on the ferrata, not paused, with an altitude: the rate's last, and a sample once
    // RATE_STEP of active time has passed since the one before; samples older than the window go,
    // but the last one before it.
    function sampleRate(rd as Reading) as Void {
        var a = rd.alt;
        if (phase != ASCENT || a == null) { return; }
        var t = activeS - partActiveS, n = rateT.size();
        nowT = t;
        nowA = a;
        if (n == 0 || t - rateT[n - 1] >= RATE_STEP) {
            rateT.add(t);
            rateA.add(a);
        }
        while (rateT.size() >= 2 && rateT[1] <= t - RATE_WINDOW) {
            rateT = rateT.slice(1, null);
            rateA = rateA.slice(1, null);
        }
    }

    // The climb rate now, metres an hour: the height gained over the last RATE_WINDOW seconds of the
    // ferrata's active time (the altitude then interpolated between the samples either side), or over
    // as much as there is from RATE_MIN on; null before (and after a resume, #54, which keeps no
    // samples). A descent gains nothing: 0.
    function rate() as Float? {
        var n = rateT.size();
        if (n == 0) { return null; }
        var from = nowT - RATE_WINDOW, t0 = rateT[0], a0 = rateA[0];
        if (t0 < from) {
            var t1 = n >= 2 ? rateT[1] : nowT, a1 = n >= 2 ? rateA[1] : nowA;
            if (t1 > t0) { a0 += (a1 - a0) * (from - t0) / (t1 - t0); }
            t0 = from;
        }
        if (nowT - t0 < RATE_MIN) { return null; }
        var r = (nowA - a0) * 3600 / (nowT - t0);
        return r > 0 ? r.toFloat() : 0.0;
    }

    // ---------------------------------------------------------------- standing still (#75)

    // A reading on the approach or the ferrata, not paused, with an altitude: a sample once STILL_STEP
    // of the activity's time has passed since the last, then whether the climber stood still over the
    // window that ends at it. A pause adds no time, so a stop goes on across one, if the climber is
    // still where the pause began. A stop runs to the activity's time now (resting) and ends at the
    // first sample that does not stand still: the movement came within the last STILL_STEP. Readings
    // without an altitude add no sample, so a long stretch of them (the barometer gone) is one gap in
    // the window, judged by the samples either side of it. A stop going on is judged on the samples
    // there are before they span the window: after a resume, which keeps none, it goes on while they
    // stand still and ends at the first that moves.
    function sampleStill(rd as Reading) as Void {
        var a = rd.alt;
        if ((phase != APPROACH && phase != ASCENT && !autoPaused) || a == null || demoRests) { return; }
        var t = actS(), n = stillT.size();
        if (n > 0 && t - stillT[n - 1] < STILL_STEP) { return; }
        stillT.add(t);
        stillA.add(a);
        stillP.add(fix);
        while (stillT.size() >= 2 && stillT[1] <= t - STILL_WINDOW) {
            stillT = stillT.slice(1, null);
            stillA = stillA.slice(1, null);
            stillP = stillP.slice(1, null);
        }
        var open = stillFrom;
        if ((stillT[0] <= t - STILL_WINDOW || open != null) && still()) {
            if (open == null) {
                var from = stillT[0], e = stillEnd;
                if (e != null && from - e <= STILL_MERGE) {
                    if (from > e) {
                        restS += from - e;
                        partRestS += beforePart(e, from);
                    }
                    if (from < e) { from = e; }
                } else {
                    stops++;
                }
                partRestS += beforePart(from, t);
                stillFrom = from;
                opened = true;
            }
        } else if (open != null) {
            restS += t - (open as Number);
            stillEnd = t;
            stillFrom = null;
            closed = true;
        }
    }

    // Seconds of the activity's clock from a to b that came before the part started: resting counted
    // back to a window's start belongs to the part before (the approach's), not to this one's pace.
    function beforePart(a as Number, b as Number) as Number {
        var p = partActiveS + partAutoS, hi = b < p ? b : p;
        return hi > a ? hi - a : 0;
    }

    // Whether the samples stand still: the altitude within STILL_ALT, and the first and the last
    // samples that have a fix within STILL_MOVE of each other; the altitude alone with fewer than two
    // fixes in the window (on the wall, where the GPS has none). The first to the last fix misses a
    // walk out and back within the window, and a traverse slower than STILL_MOVE in it (a quarter of a
    // metre a second): both read as standing still (design/page-35.md).
    function still() as Boolean {
        var lo = stillA[0], hi = lo;
        for (var i = 1; i < stillA.size(); i++) {
            var a = stillA[i];
            if (a < lo) { lo = a; }
            if (a > hi) { hi = a; }
        }
        if (hi - lo >= STILL_ALT) { return false; }
        var n = stillP.size(), i = 0, j = n - 1;
        while (i < n && stillP[i] == null) { i++; }
        while (j > i && stillP[j] == null) { j--; }
        if (j <= i) { return true; }
        var p = stillP[i] as [Float, Float], q = stillP[j] as [Float, Float];
        return Geo.distance(p[0], p[1], q[0], q[1]) < STILL_MOVE;
    }

    // The activity's resting time, in seconds: the stops closed and the one going on, to now, so it
    // grows with the total while the climber stands.
    function resting() as Number {
        var f = stillFrom;
        return restS + (f != null ? actS() - f : 0);
    }

    // The part's resting within its active time, in seconds (#208): what the pace leaves out.
    function restNow() as Number { return activeS - partActiveS - movingS(); }

    // The part's moving time, in seconds (#208): its active time less its resting, the time auto-paused
    // taken off that (it is resting, and not active time); in Ferrata Demo the demo's stops at the place
    // on the ferrata. What the pace counts.
    function movingS() as Number {
        var active = activeS - partActiveS;
        var rest = demoRests ? demoRestS : resting() - partRestS - (autoS - partAutoS);
        var m = active - rest;
        return m < 0 ? 0 : (m > active ? active : m);
    }

    // On the approach, a reading with a position (the input gives one only for a fix at most 30 s old,
    // of usable accuracy or better; owner, #113). Snapped to the approach's track, it puts the place
    // where GPS says, back as well as on: walking the wrong way shows as a longer way to the head. The
    // part's first such fix moves m0 by what time had not explained, so a stretch skipped by a start
    // in the wrong place (an ALTITUDE start on a flat) never counts as walked, as startAt does; later
    // fixes set the pace. A fix more than OFF_TRACK from the file's track is not snapped, as with only
    // the head's position, and toHead shows the larger of the line and the path left. With only the
    // head's position, the straight line is the distance shown, not a place on the route; only when it is
    // longer than the whole approach is the place its start, with the rest carried (beyond). True
    // when GPS set the place; else time and height move it, as on the ferrata, from where it is. A
    // paused reading leaves the distance as it was.
    function approachByGps(rd as Reading) as Boolean {
        if (phase != APPROACH) { return false; }
        headLeft = null;
        offTrack = false;
        var lat = rd.lat, lon = rd.lon;
        if (lat == null || lon == null) { return false; }
        beyond = 0.0;
        var snapped = Geo.snap(lat, lon, track);
        // Off the file's track (owner, #143): not snapped, so a wild fix cannot jump the place. As with
        // no track, the straight line to the head, and time and height move the place; toHead shows the
        // larger of the line and the path left from the place, so the figure does not jump at the
        // cutoff and a wrong turn grows it (owner, on PR #166).
        if (snapped != null && fileTrack && snapped[1] > OFF_TRACK) {
            offTrack = true;
            snapped = null;
        }
        if (snapped == null) {
            var h = headAt;
            if (h == null) { return false; }
            var left = Geo.distance(lat, lon, h[0], h[1]), total = Climb.totalD().toFloat();
            headLeft = left;
            // Further than the whole approach: not on it yet, and the rest is carried should the fix go.
            if (left > total) {
                d = 0.0;
                beyond = left - total;
                moveT = rd.t;
            }
            return false;
        }
        var along = snapped[0];
        if (!fixed) {
            var explained = Climb.minuteAtDistance(d) + (rd.t - moveT) / 60.0 / pace;
            if (explained > Climb.totalM()) { explained = Climb.totalM().toFloat(); }
            m0 += Climb.minuteAtDistance(along) - explained;
            fixed = true;
        }
        d = along;
        headLeft = Climb.totalD() - along;
        moveT = rd.t;
        restDebt = 0;
        var s = synced(rd);
        if (s != null) { u = s; }
        repace();
        return true;
    }

    // Time takes the metres beyond the approach's start off first, at the approach's average metres a
    // guidebook minute and the climber's pace; what is left of the time moves the place, as usual.
    function walkBeyond(rd as Reading) as Void {
        if (beyond <= 0) { return; }
        var total = Climb.totalD().toFloat(), mins = Climb.totalM();
        if (total <= 0 || mins <= 0) { beyond = 0.0; return; }
        // Moving time only (#208; Codex on PR #212): the rest owed is taken off the time first, as the
        // place's is, so a rest holds the metres carried and the time to the head where it happens.
        var dt = rd.t - moveT, off = dt <= 0 ? 0 : (restDebt < dt ? restDebt : dt);
        restDebt -= off;
        moveT += off;
        var perMin = total / mins / pace;
        var walked = (rd.t - moveT) / 60.0 * perMin;
        if (walked <= beyond) {
            beyond -= walked;
            moveT = rd.t;
        } else {
            moveT = rd.t - Math.round((walked - beyond) / perMin * 60).toNumber();
            beyond = 0.0;
        }
    }

    // On the approach, the metres and the minutes to the head (#113): the distance from the last
    // reading's GPS fix (along the track, or straight to the head; off the file's track, the larger of
    // the line and the path left from the place), or else from the place and what is carried beyond
    // the approach's start; the minutes are the guidebook's from there at the climber's pace, the
    // carried metres at the approach's average. On the ferrata, to the top.
    function toHead() as [Float, Float] {
        var g = headLeft, total = Climb.totalD().toFloat();
        var path = total - d + beyond;
        var left = g == null ? path : (offTrack && path > g ? path : g);
        var m = Climb.totalM() - Climb.minuteAtDistance(d) + (total > 0 ? beyond * Climb.totalM() / total : 0.0);
        return [left > 0 ? left : 0.0, m * pace];
    }

    // The point the GPS is near (#52, #113), an index into the route's points, -1 for none; never one
    // in done (prompted already). On the approach, the head, when both the distance to it the approach
    // shows (toHead: along the track where there is one, so a switchback below the head does not count)
    // and the straight line from the fix (so a fix past the track's end, snapped to the head, does not
    // count) are within Flow.GPS. On the ferrata, the nearest known point with coordinates (a landmark,
    // an exit or the top, with an altitude to calibrate to; owner, PR #172) within Flow.GPS of the fix,
    // not calibrated at already, and within the band of the place's height, above or below (owner, PR
    // #172): a point far up or down a wall may be as near on the map. Paused, none.
    function nearPoint(done as Array<Number>) as Number {
        if (fix == null) { return -1; }
        if (phase == APPROACH) {
            var h = route.point("head");
            if (headLeft == null || done.indexOf(h) >= 0) { return -1; }
            return toHead()[0] <= Flow.GPS && fixNear(h) ? h : -1;
        }
        if (phase != ASCENT) { return -1; }
        var around = Climb.stretchAround(d, band());
        var best = -1, bestM = 0.0, pts = route.points;
        for (var i = 0; i < pts.size(); i++) {
            var p = pts[i];
            if (!Flow.prompts(p["kind"] as Object?) || (p["alt"] as Object?) == null) { continue; }
            var at = p["at"] as Number;
            if (at < around[0] || at > around[1] || done.indexOf(i) >= 0 || calibratedAt.indexOf(i) >= 0) { continue; }
            var m = fixTo(i);
            if (m != null && m <= Flow.GPS && (best < 0 || m < bestM)) {
                best = i;
                bestM = m;
            }
        }
        return best;
    }

    // Whether the last fix is within Flow.GPS of the point (it needs lat and lon).
    function fixNear(point as Number) as Boolean {
        var m = fixTo(point);
        return m != null && m <= Flow.GPS;
    }

    // Metres from the last fix to the point, null without a fix or the point's coordinates.
    function fixTo(point as Number) as Float? {
        var f = fix, p = route.points[point];
        var la = p["lat"], lo = p["lon"];
        if (f == null || la == null || lo == null) { return null; }
        return Geo.distance(f[0], f[1], (la as Numeric).toFloat(), (lo as Numeric).toFloat());
    }

    // The pace from the place and the time taken: the part's moving minutes (pauses and rests left
    // out, #195, #208) per guidebook minute done, once enough is done to trust it. A stop is seen 2
    // minutes after it began and counted from then: the pace may step down when it is seen.
    function repace() as Void {
        var m = Climb.minuteAtDistance(d) - m0, moving = movingS() / 60.0;
        pace = m >= PACE_AFTER && moving > 0 ? moving / m : basePace;
    }

    // What the pages draw: the place, the height gained there, the time and the band.
    function state() as Climb.State {
        return Climb.State.placed(d, Climb.heightAtDistance(d), elapsedAt(lastT), pace, startClock, band());
    }

    // The altitude shown: the watch's plus the offset, the watch's own when unsynced, null when the
    // watch has none.
    function altitude() as Float? {
        var a = alt, o = offset;
        if (a == null) { return null; }
        return o != null ? a + o : a;
    }

    // Metres up or down the place may be off: grows with the time since the last sync.
    function band() as Number {
        var b = BAND + BAND_STEP * ((lastT - syncT) / 60 / BAND_EVERY);
        return b < BAND_MAX ? b : BAND_MAX;
    }

    // ---------------------------------------------------------------- kept for a resume (#54)

    // A day in reading seconds: the readings count from the local midnight of the day their input
    // started, so a climb kept with a time past it would not compare with the next run's (Resume).
    static const DAY = 86400;

    // The climb going or paused, as kept for a resume (Resume): what the place, the pace, the time,
    // the offset and the calibrations need to go on exactly as they were. Not the last reading's
    // (alt, fix, headLeft, offTrack: the next reading sets them), nor the end's undo (an ended climb is
    // not kept). Null values left out (pausedFrom, offset, pending). The battery's first reading counted
    // and the lowest since (drain), so its rate goes on from the climb's readings, not the starting rate
    // again, and a charge while the app was stopped starts it again. The resting time to now, whether a stop
    // was going on, and the stops (#75); not the samples. The time auto-paused, and when the part
    // started, it and the resting (#208); not whether it was auto-paused: a climb kept so resumes
    // paused, as any. The time in each grade (#171), so page 20 and the activity go on from it.
    function toDict() as Dictionary<String, Object> {
        var k = {
            "phase" => phase as Number, "drifts" => drifts, "d" => d, "u" => u, "pace" => pace, "m0" => m0,
            "base" => basePace, "partT" => partT, "syncT" => syncT, "lastT" => lastT, "moveT" => moveT,
            "clock" => startClock, "guess" => pendingGuess, "known" => fromKnown, "cal" => calibratedAt,
            "active" => activeS, "active0" => partActiveS, "beyond" => beyond, "fixed" => fixed,
            "d0" => startD,
            "rest" => resting(), "stops" => stops, "still" => stillFrom != null,
            "auto" => autoS, "auto0" => partAutoS, "rest0" => partRestS
        } as Dictionary<String, Object>;
        var from = pausedFrom, o = offset, p = pending;
        if (from != null) { k["from"] = from as Number; }
        if (o != null) { k["offset"] = o; }
        if (p != null) { k["pending"] = p; }
        keepPremium(k);
        return k;
    }

    // Premium's in what is kept (#295): the boundaries passed (page 33), the time in each grade (page 20
    // and the activity) and the battery's first reading and lowest (pages 26 and 27). Lite keeps none.
    (:premium)
    function keepPremium(k as Dictionary<String, Object>) as Void {
        k["bounds"] = bounds;
        k["grades"] = gradeS;
        var bt = drain.t0;
        if (bt != null) {
            k["bt0"] = bt.toFloat();
            k["bc0"] = drain.c0;
            k["blo"] = drain.lo;
        }
    }

    (:lite)
    function keepPremium(k as Dictionary<String, Object>) as Void {}

    // The climb kept (toDict) on route r, paused where it was: one kept going is paused at the
    // restore, and its activity starts again at Continue. Null when anything is missing, of another
    // type or out of its range, or the climb's clock had passed midnight (DAY): the caller drops it.
    static function fromDict(r as Route, k as Kept) as Tracker? {
        var t = new Tracker(r);
        var p = k.num("phase"), from = p == PAUSED ? k.num("from") : p;
        t.phase = PAUSED;
        t.pausedFrom = from as Phase;
        t.offset = k.maybeFloat("offset");
        t.drifts = k.floats("drifts");
        t.d = k.float("d");
        t.u = k.float("u");
        t.pace = k.float("pace");
        t.m0 = k.float("m0");
        t.basePace = k.float("base");
        t.partT = k.num("partT");
        t.syncT = k.num("syncT");
        t.lastT = k.num("lastT");
        t.moveT = k.num("moveT");
        t.startClock = k.float("clock");
        t.pending = k.maybeFloat("pending");
        t.pendingGuess = k.bool("guess");
        t.fromKnown = k.bool("known");
        t.calibratedAt = k.nums("cal", r.points.size());
        t.activeS = k.num("active");
        t.partActiveS = k.num("active0");
        t.beyond = k.float("beyond");
        t.fixed = k.bool("fixed");
        t.startD = k.d.hasKey("d0") ? k.float("d0") : 0.0;
        // The resting time and the stops (#75); a resume keeps no samples, so a new stop is seen only
        // after STILL_WINDOW (one going on goes on, below). A climb kept before pages 35 and 36 has neither,
        // and one with counts out of range (resting longer than the activity, or a stop shorter than
        // the window) has them dropped: both start from 0.
        // The time auto-paused, and when the part started (#208): a climb kept before Auto Pause has
        // none; out of range (negative, or the part's above the whole), none either.
        var au = k.d.hasKey("auto") ? k.num("auto") : 0, au0 = k.d.hasKey("auto0") ? k.num("auto0") : 0;
        if (au >= 0 && au0 >= 0 && au0 <= au) {
            t.autoS = au;
            t.partAutoS = au0;
        }
        if (k.d.hasKey("rest") || k.d.hasKey("stops")) {
            var rs = k.num("rest"), n = k.num("stops");
            if (rs >= 0 && n >= 0 && rs <= t.actS() && n * STILL_WINDOW <= rs) {
                t.restS = rs;
                t.stops = n;
                // A stop going on when kept goes on open from there (Codex on PR #207: kept again
                // before a sample, it is kept going on again), until a sample after the resume moves.
                if (k.d.hasKey("still") && k.bool("still") && n > 0) { t.stillFrom = t.actS(); }
                // The part's resting when it started (#208). A climb kept before has none: all the
                // resting so far is taken as before the part, so its pace goes on as that build had
                // it, from active time, and leaves out the rests from here. Out of range, the same.
                var r0 = k.d.hasKey("rest0") ? k.num("rest0") : rs;
                t.partRestS = r0 >= 0 && r0 <= rs ? r0 : rs;
            }
        }
        t.restorePremium(k, from);
        t.lastRest = t.restNow();
        if (!k.ok || (from != APPROACH && from != ASCENT)) { return null; }
        if (t.d < 0 || t.pace <= 0 || t.basePace <= 0 || t.partActiveS < 0 || t.partActiveS > t.activeS
                || t.lastT >= DAY) { return null; }
        return t;
    }

    // Premium's in what was kept (keepPremium), into this tracker: Lite reads none of it, and a climb kept
    // by a build that kept it (the development build as Premium) resumes in Lite without it (#295).
    (:premium)
    function restorePremium(k as Kept, from as Number) as Void {
        // The battery's first reading counted and the lowest since (Drain), so a watch charged while the
        // app was stopped starts the count again at the next reading (Codex on #204). Dropped, all
        // three, when out of range (a charge outside 0 to 100, the lowest above the first, or a time
        // after the last reading): the count then starts again at the next reading. A climb kept by an
        // older build has no lowest: the first reading's.
        var bt = k.maybeFloat("bt0"), bc = k.maybeFloat("bc0"), bl = k.maybeFloat("blo");
        if (bl == null) { bl = bc; }
        if (bt != null && bc != null && bl != null && bc >= 0.0 && bc <= 100.0 && bl >= 0.0 && bl <= bc
                && bt.toNumber() <= lastT) {
            drain.t0 = bt.toNumber();
            drain.c0 = bc;
            drain.lo = bl;
        }
        // The boundaries passed (#74), kept since pages 32 to 34: a climb kept before has none.
        var kept = k.d.hasKey("bounds");
        onFerrata = from == ASCENT && kept;
        bounds = kept ? k.nums("bounds", 0) : [] as Array<Number>;
        // The time in each grade (#171): a climb kept before has none, and one out of range (keptGrades)
        // has it dropped, the climb kept: both count from the resume on.
        gradeS = keptGrades(k.d["grades"] as Object?, activeS - partActiveS);
    }

    (:lite)
    function restorePremium(k as Kept, from as Number) as Void {}

    // ---------------------------------------------------------------- helpers

    // A new climb: no offset, drift or calibration yet, the activity's time from 0.
    function fresh() as Void {
        offset = null;
        pending = null;
        pendingGuess = false;
        fromKnown = false;
        drifts = [] as Array<Float>;
        pausedFrom = null;
        endedFrom = null;
        calibratedAt = [] as Array<Number>;
        activeS = 0;
        stillT = [] as Array<Number>;
        stillA = [] as Array<Float>;
        stillP = [] as Array<[Float, Float]?>;
        restS = 0;
        stops = 0;
        stillFrom = null;
        stillEnd = null;
        autoS = 0;
        autoPaused = false;
        resetGrades();
    }

    // The time of reading rd: the activity's time runs on while not paused, and the time auto-paused
    // while auto-paused (#208).
    function takeTime(rd as Reading) as Void {
        if ((phase == APPROACH || phase == ASCENT) && rd.t > lastT) {
            activeS += rd.t - lastT;
            if (phase == ASCENT) { countGrade(rd.t - lastT); }
        }
        if (phase == PAUSED && autoPaused && rd.t > lastT) { autoS += rd.t - lastT; }
        lastT = rd.t;
    }

    // Premium's producers (#295): pages 20, 26, 27 and 33 and the activity read them; Lite has none of
    // them and does none of this.
    (:premium)
    function resetGrades() as Void { gradeS = noGrades(); }

    (:lite)
    function resetGrades() as Void {}

    (:premium)
    function addCharge(t as Number) as Void { drain.add(t, Drain.charge()); }

    (:lite)
    function addCharge(t as Number) as Void {}

    (:premium)
    function clearBounds() as Void { bounds = [] as Array<Number>; }

    (:lite)
    function clearBounds() as Void {}

    (:premium)
    function markEndBounds() as Void { endBounds = bounds.size(); }

    (:lite)
    function markEndBounds() as Void {}

    (:premium)
    function unendBounds() as Void { bounds = bounds.slice(0, endBounds); }

    (:lite)
    function unendBounds() as Void {}

    (:premium)
    function beginBounds(ferrata as Boolean) as Void {
        onFerrata = ferrata;
        bounds = ferrata ? [0] as Array<Number> : [] as Array<Number>;
    }

    (:lite)
    function beginBounds(ferrata as Boolean) as Void {}

    (:lite)
    function countGrade(s as Number) as Void {}

    (:lite)
    function passBounds() as Void {}

    // Page 20's count (#171): s seconds of the ferrata's active time to the grade of the section the
    // place is in, the one the pages show as current (Climb.State.placed: at a boundary, the section it
    // starts); none on a rest.
    (:premium)
    function countGrade(s as Number) as Void {
        var n = Climb.count();
        if (!Climb.FERRATA || n == 0) { return; }
        var i = n - 1;
        for (var k = 0; k < n; k++) { if (d < Climb.dAt(k + 1)) { i = k; break; } }
        var g = Climb.GRADE[i];
        if (g >= 0 && g <= 12) { gradeS[g] += s; }
    }

    // No time in any grade: 13 zeros.
    (:premium)
    static function noGrades() as Array<Number> {
        var z = new Array<Number>[13];
        for (var g = 0; g < 13; g++) { z[g] = 0; }
        return z;
    }

    // The time in each grade kept (toDict's grades), checked: 13 whole seconds, none negative, together
    // at most the ferrata's active time (most); else none, the count starting again from the resume.
    // Each is checked against what is left of most before it is added, so a sum never wraps a 32-bit
    // Number past it (Codex on PR #300).
    (:premium)
    static function keptGrades(x as Object?, most as Number) as Array<Number> {
        if (!(x instanceof Array) || x.size() != 13) { return noGrades(); }
        var out = noGrades(), sum = 0;
        for (var g = 0; g < 13; g++) {
            var v = x[g];
            if (!(v instanceof Number) || v < 0 || v > most - sum) { return noGrades(); }
            out[g] = v;
            sum += v;
        }
        return out;
    }

    // The place set by the climber: time moves it on from here, the band starts again, and the pace
    // follows it at once.
    function moveTo(at as Float, rd as Reading) as Void {
        d = at;
        moveT = rd.t;
        restDebt = 0;
        syncT = rd.t;
        repace();
    }

    // A new part from rd: the approach or the ferrata, at its start, the clocks restarted.
    function begin(ferrata as Boolean, rd as Reading) as Void {
        Climb.use(route, ferrata ? :ferrata : :approach);
        phase = ferrata ? ASCENT : APPROACH;
        d = 0.0;
        u = 0.0;
        m0 = 0.0;
        pace = basePace;
        partT = rd.t;
        partActiveS = activeS;
        partAutoS = autoS;
        partRestS = resting();
        lastRest = 0;
        restDebt = 0;
        demoRestS = 0;
        autoPaused = false;
        syncT = rd.t;
        lastT = rd.t;
        moveT = rd.t;
        pending = null;
        headLeft = null;
        offTrack = false;
        beyond = 0.0;
        fixed = false;
        fix = null;
        alt = rd.alt;
        startClock = rd.t / 60.0;
        beginBounds(ferrata);
        startD = 0.0;
        rateT = [] as Array<Number>;
        rateA = [] as Array<Float>;
        // The part's first reading starts the rate's window, at 0 s.
        sampleRate(rd);
    }

    // The offset becomes known less the watch's; a change from an earlier one is a drift. Without a
    // watch reading, it waits for the first one with an altitude.
    function sync(known as Float, rd as Reading) as Void {
        var a = rd.alt;
        if (a == null) { pending = known; pendingGuess = false; return; }
        pending = null;
        var next = known - a, o = offset;
        if (o != null && fromKnown) { drifts.add(next - o); }
        offset = next;
        fromKnown = true;
        syncT = rd.t;
    }

    // The offset from an altitude the climber entered: no drift, and the next known point's change
    // from it is none either. Without a watch reading, it waits for the first one with an altitude.
    function guess(known as Float, rd as Reading) as Void {
        var a = rd.alt;
        if (a == null) { pending = known; pendingGuess = true; return; }
        pending = null;
        pendingGuess = false;
        offset = known - a;
        fromKnown = false;
        syncT = rd.t;
    }

    // The synced altitude less the part's start, or null (unsynced, or no reading).
    function synced(rd as Reading) as Float? {
        var a = rd.alt, o = offset;
        if (a == null || o == null) { return null; }
        return a + o - Climb.START_ALT;
    }

    // Points are in metres from the head; the approach part counts from its own start.
    function shift() as Number {
        return phase == APPROACH || phase == PAUSED && pausedFrom == APPROACH ? Route.lengthOf(route.approach) : 0;
    }

    // Minutes since the part started, pauses included.
    function elapsedAt(t as Number) as Float {
        return (t - partT) / 60.0;
    }
}
