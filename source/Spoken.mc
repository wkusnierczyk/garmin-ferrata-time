using Toybox.Communications;
using Toybox.Math;

import Toybox.Lang;

// The spoken cues (#231; its mock-up, mocks/spoken-cues, with the owner's picks of 2026-12-17, 231 A A A
// A A): the phone app says what is ahead on the ferrata, "Next: 100 metres of grade D", "Exit in 30
// metres", "Rest in 30 metres", "Danger in 30 metres", "Top in 30 metres", and "The top. End of the
// ferrata." The watch knows the sections, the points and the climber's place, so it decides when and
// sends each moment with its figures; the phone turns them into words (its protocol/Ahead.kt).
//
// The moments (231.1 A): where the grade changes (a run of sections of one grade is one phrase, a rest
// stretch ends a run), each exit (the last one says so), rest and danger of the ferrata
// (Climb.FERRATA_POINTS), the top, and the end at the top. How far ahead (231.2 A): once each, a point
// POINT_AHEAD metres of path ahead, a new grade GRADE_AHEAD metres before it starts, the first section
// at the head; phrases due within GAP minutes of climbing of the first (at the climber's pace) are said
// in one breath, one message, and so is a grade change within SAME metres of a point said by time (no
// chains: only with one that fell due by time). The end is said at the top only, never ahead of it; an
// end confirmed at the top (End at the top) says it then (atTop).
// Distances are along the path (each section's length and height combined, as pages 28 to 31 count
// them). A moment the place has passed by more than PASSED metres (a calibration moved it on, a climb
// started partway) is dropped unsaid; one already said is never said again, even after the place moves
// back, nor after a resume (#54): the climb kept carries the moments said (done, restore).
//
// Only while the phone app listens and has asked for them (its Say what's ahead switch, the hello's
// "ahead", Phone.ahead; 231.3 A), on the ferrata while the climb goes (not paused), and under Sounds On:
// Prompts only and Off silence them, as the rest (231.3 A: nothing new on the watch). The watch plays
// no tone or vibration of its own for them. The message, one a breath:
//
//   {"t" => "cue", "v" => 1, "id" => "ahead", "list" => [item, ...]}
//
// each item one of {"kind" => "next", "grade" => half steps, "len" => metres of path, "first" => true
// at the head, "k" => true on the K scale}, {"kind" => "exit" | "rest" | "danger" | "top", "in" =>
// metres of path, "last" => true for the last exit}, {"kind" => "end"}, in the order said: by place,
// and at one place danger, exit, rest, top, next, end. A phone app that does not know the id ignores it.
//
// A #122 moment cued at the same time (FlowMenus.cue) goes first, marked "joined" (Sounds.cue): the
// phone says the words in place of its tone (231.5 A).
//
// Its cost per update (pages draw every second): the check is a comparison of the place with the next
// moment's, worked out once a part (build); only when one is due does it measure the path and the
// minutes, about 15 times a climb.
module Spoken {

    // The kinds, in the order a breath says those at one place.
    enum { DANGER, EXIT, REST, TOP, NEXT, END }
    const KINDS = ["danger", "exit", "rest", "top", "next", "end"] as Array<String>;

    // How far ahead, in metres of path: a point, and a new grade (231.2 A).
    const POINT_AHEAD = 30.0;
    const GRADE_AHEAD = 20.0;
    // Phrases due within this many minutes of climbing of the first are said with it (the mock's 60 s).
    const GAP = 1.0;
    // A point and a grade change this close, in metres of path, are one phrase.
    const SAME = 10.0;
    // A moment the place is past by more than this is dropped, unsaid.
    const PASSED = 5.0;

    // The moments of the part in use, in the order they fall due, built once a part (build), null until
    // then and after Climb.use (forget). Each: its kind; where it is (metres of path from the head);
    // where it falls due (metres along the part, and the guidebook minute there); for NEXT its grade
    // and its run's length (metres of path), else 0; first (NEXT at the head) or last (the last exit);
    // and whether it has been said, or dropped.
    var kinds as Array<Number>? = null;
    var at as Array<Float> = [] as Array<Float>;
    var dueD as Array<Float> = [] as Array<Float>;
    var dueM as Array<Float> = [] as Array<Float>;
    var grade as Array<Number> = [] as Array<Number>;
    var len as Array<Float> = [] as Array<Float>;
    var mark as Array<Boolean> = [] as Array<Boolean>;
    var said as Array<Boolean> = [] as Array<Boolean>;
    // The first moment not yet said or dropped.
    var next as Number = 0;
    // The moments said or dropped before the last build, from a climb resumed (restore), marked at it.
    var kept as Array<Number>? = null;

    // Another part, route or climb (Climb.use): the moments are built again at the next check, none said.
    function forget() as Void {
        kinds = null;
        kept = null;
    }

    // The moments said or dropped, by their place in the order they fall due, for the climb kept (#54).
    function done() as Array<Number> {
        var out = [] as Array<Number>;
        if (kinds == null) {
            var k = kept;
            return k != null ? k : out;
        }
        for (var i = 0; i < said.size(); i++) { if (said[i]) { out.add(i); } }
        return out;
    }

    // A climb resumed (after Climb.use): the moments it had said or dropped, marked at the next build.
    function restore(list as Array<Number>) as Void {
        kinds = null;
        kept = list;
    }

    // Whether spoken cues go now: the phone app listens and asked for them, and Sounds is On.
    function wanted(listening as Boolean, ahead as Boolean, sounds as Number) as Boolean {
        return listening && ahead && sounds == Sounds.ON;
    }

    // The moments of the ferrata in use (Climb), sorted by where they fall due.
    function build() as Void {
        var k = [] as Array<Number>, p = [] as Array<Float>, due = [] as Array<Float>;
        var g = [] as Array<Number>, l = [] as Array<Float>, f = [] as Array<Boolean>;
        // The path, distance and minutes at each section's start (Widgets.pathAt, Climb.dAt, Climb.mAt),
        // built if not yet, read here directly: the look-ups, a few hundred calls, came with the Start
        // on Head near the watchdog (#309).
        var cnt = Climb.count();
        Widgets.pathAt(0);
        Climb.dAt(0);
        Climb.mAt(0);
        var pc = Widgets.pathCum as Array<Float>, cd = Climb.cumD as Array<Number>, cm = Climb.cumM as Array<Number>;
        // The runs of one grade: a rest ends one, and is no run.
        var run = -1;
        for (var i = 0; i < cnt; i++) {
            var gi = Climb.GRADE[i], span = pc[i + 1] - pc[i];
            if (gi < 0) { run = -1; continue; }
            if (run >= 0 && g[run] == gi) { l[run] += span; continue; }
            var s = pc[i];
            k.add(NEXT); p.add(s); due.add(i == 0 ? 0.0 : s - GRADE_AHEAD); g.add(gi); l.add(span); f.add(i == 0);
            run = k.size() - 1;
        }
        // The points: the exits (the last says so), the rests, the dangers, the top; and the end.
        var pts = Climb.FERRATA_POINTS, of = [EXIT, REST, DANGER, TOP] as Array<Number>;
        for (var j = 0; j < 4; j++) {
            for (var q = 0; q < pts[j].size(); q++) {
                var s = pts[j][q][1];
                k.add(of[j]); p.add(s); due.add(s - POINT_AHEAD); g.add(0); l.add(0.0);
                f.add(j == 0 && q == pts[j].size() - 1);
            }
        }
        var top = pc[cnt];
        k.add(END); p.add(top); due.add(top); g.add(0); l.add(0.0); f.add(false);
        // Into the order they fall due (a few dozen, once a part): an insertion sort, stable.
        var n = k.size(), order = new Array<Number>[n];
        for (var i = 0; i < n; i++) {
            var j = i;
            while (j > 0 && due[order[j - 1]] > due[i]) { order[j] = order[j - 1]; j--; }
            order[j] = i;
        }
        kinds = new Array<Number>[n];
        at = new Array<Float>[n];
        dueD = new Array<Float>[n];
        dueM = new Array<Float>[n];
        grade = new Array<Number>[n];
        len = new Array<Float>[n];
        mark = new Array<Boolean>[n];
        said = new Array<Boolean>[n];
        // Where each falls due, along the part and in guidebook minutes, as Widgets.distanceAtPath and
        // Climb.minuteAtDistance work them out: in this order neither goes back, so one walk along the
        // sections finds each (ps the section of the path, ds of the distance).
        var totalD = cd[cnt], ps = 0, ds = 0;
        for (var i = 0; i < n; i++) {
            var o = order[i], pa = due[o] > 0 ? due[o] : 0.0, d = totalD.toFloat();
            while (ps < cnt && pa > pc[ps + 1]) { ps++; }
            if (ps < cnt) {
                var span = pc[ps + 1] - pc[ps];
                d = cd[ps] + (span > 0 ? (pa - pc[ps]) / span : 0.0) * Climb.LEN[ps];
            }
            var dm = cm[cnt].toFloat();
            if (d <= 0) {
                dm = 0.0;
            } else if (d < totalD) {
                while (ds < cnt - 1 && d > cd[ds + 1]) { ds++; }
                dm = cm[ds] + (d - cd[ds]) / Climb.LEN[ds].toFloat() * Climb.MIN[ds];
            }
            (kinds as Array<Number>)[i] = k[o];
            at[i] = p[o];
            dueD[i] = d;
            dueM[i] = dm;
            grade[i] = g[o];
            len[i] = l[o];
            mark[i] = f[o];
            said[i] = false;
        }
        var was = kept;
        if (was != null) {
            for (var i = 0; i < was.size(); i++) { if (was[i] >= 0 && was[i] < n) { said[was[i]] = true; } }
        }
        kept = null;
        next = 0;
    }

    // At the place d (metres along the ferrata) and the climber's pace: the message for the moments due
    // now, marked said; null when none is. Cheap until one is due.
    function check(d as Float, pace as Float) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>? {
        if (kinds == null) { build(); }
        var n = (kinds as Array<Number>).size();
        while (next < n && said[next]) { next++; }
        if (next >= n || d + 0.01 < dueD[next]) { return null; }
        var pc = Widgets.pathAtDistance(d), m = Climb.minuteAtDistance(d), ks = kinds as Array<Number>;
        var pick = [] as Array<Number>;
        for (var j = next; j < n; j++) {
            if (said[j]) { continue; }
            if (at[j] < pc - PASSED) {
                said[j] = true;
                continue;
            }
            var due = d + 0.01 >= dueD[j];
            // The end at the top only, never ahead of it.
            if (due || (ks[j] != END && (dueM[j] - m) * pace <= GAP)) { pick.add(j); }
        }
        // A grade change and a point at one place are one phrase, whenever the second falls due: each
        // with one said by time, so no chain, and never two points or two grades.
        var timed = pick.size();
        for (var j = next; j < n; j++) {
            if (said[j] || ks[j] == END || pick.indexOf(j) >= 0) { continue; }
            for (var q = 0; q < timed; q++) {
                var o = ks[pick[q]];
                if (o != END && (o == NEXT) != (ks[j] == NEXT) && (at[j] - at[pick[q]]).abs() <= SAME) { pick.add(j); break; }
            }
        }
        if (pick.size() == 0) { return null; }
        for (var q = 0; q < pick.size(); q++) { said[pick[q]] = true; }
        return message(ordered(pick), pc);
    }

    // The end confirmed at the top (End at the top, #231's review): the end alone said, if it has not
    // been; the other moments left as they are, for a Resume on the summary that goes back below the top.
    // Null below the top, or with the end said.
    function atTop(d as Float) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>? {
        if (kinds == null) { build(); }
        var e = (kinds as Array<Number>).indexOf(END);
        if (e < 0 || said[e] || d + 0.01 < dueD[e]) { return null; }
        said[e] = true;
        return message([e] as Array<Number>, Widgets.pathAtDistance(d));
    }

    // The moments of a breath in the order said: by place, and within SAME metres by kind.
    function ordered(pick as Array<Number>) as Array<Number> {
        for (var i = 1; i < pick.size(); i++) {
            for (var j = i; j > 0 && before(pick[j], pick[j - 1]); j--) {
                var t = pick[j]; pick[j] = pick[j - 1]; pick[j - 1] = t;
            }
        }
        return pick;
    }

    function before(a as Number, b as Number) as Boolean {
        var gap = at[a] - at[b];
        if (gap.abs() > SAME) { return gap < 0; }
        return (kinds as Array<Number>)[a] < (kinds as Array<Number>)[b];
    }

    // The message for the moments in, said at pc metres of path.
    function message(pick as Array<Number>, pc as Float) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType> {
        var list = [] as Array<Dictionary>;
        for (var q = 0; q < pick.size(); q++) {
            var j = pick[q], k = (kinds as Array<Number>)[j];
            var item = {"kind" => KINDS[k]} as Dictionary<String, String or Number or Boolean>;
            if (k == NEXT) {
                item["grade"] = grade[j];
                item["len"] = Math.round(len[j]).toNumber();
                if (mark[j]) { item["first"] = true; }
                if (Widgets.kScale) { item["k"] = true; }
            } else if (k != END) {
                var ahead = at[j] - pc;
                item["in"] = ahead > 0 ? Math.round(ahead).toNumber() : 0;
                if (mark[j]) { item["last"] = true; }
            }
            list.add(item);
        }
        return {"t" => "cue", "v" => 1, "id" => "ahead", "list" => list}
            as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>;
    }
}
