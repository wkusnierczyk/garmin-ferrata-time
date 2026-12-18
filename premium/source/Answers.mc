using Toybox.Communications;
using Toybox.Math;

import Toybox.Lang;

// Voice mode's answers (#232; the mock-up mocks/voice-mode, the owner's picks of 2026-12-18): the
// watch works out each answer from what its pages show (232.6 A), so the numbers always match them,
// and sends the figures to the phone app, which turns them into words and says them, as it says the
// spoken cues (its protocol/Answer.kt). The watch shows the same words itself (232.2 A), from the same
// figures (words): with no phone a question row still answers, on the screen alone. Premium's (and
// Ferrata Demo's): not on Lite's source path.
//
// The questions (232.5 B), in the Ask list's order (Flow.ASK_ROWS): what's next, the next exit, the
// time left to the top, the grade here, where am I, the last ride down (#83's destination) and the
// batteries; and the phone's two commands, Say what's ahead on and off, which the phone acts on and
// the watch only shows. The answer, one message:
//
//   {"t" => "answer", "v" => 1, "q" => <question>, <its figures>, "row" => true when asked by a row}
//
// Distances are metres of path, as the spoken cues' and pages 28 to 31's; times in minutes at the
// climber's pace; clock times in minutes of the day.
module Answers {

    // The questions, by the Ask list's rows (Flow.ASK_ROWS), and the phone's commands.
    const QUESTIONS = ["next", "exit", "time", "grade", "where", "ride", "battery"] as Array<String>;
    const AHEAD_ON = "aheadOn";
    const AHEAD_OFF = "aheadOff";
    // The words' titles, by QUESTIONS.
    const TITLES = ["NEXT", "EXIT", "TIME LEFT", "GRADE", "WHERE", "LAST RIDE", "BATTERY"] as Array<String>;

    // Nothing closer than this, in metres of path, is ahead: the climber is at it (the mock's 5 m).
    const HERE = 5.0;

    // Whether q is one the watch answers or shows.
    function known(q as String) as Boolean {
        return QUESTIONS.indexOf(q) >= 0 || AHEAD_ON.equals(q) || AHEAD_OFF.equals(q);
    }

    // The answer to q at the climb's state st on the route r, as the figures sent to the phone; row,
    // asked by a row of the Ask list rather than by voice. A command has no figures: null.
    function figures(q as String, st as Climb.State, r as Route, row as Boolean) as Dictionary<String, Object>? {
        if (!known(q) || AHEAD_ON.equals(q) || AHEAD_OFF.equals(q)) { return null; }
        var a = {"t" => "answer", "v" => 1, "q" => q} as Dictionary<String, Object>;
        if (row) { a["row"] = true; }
        if (q.equals("next")) {
            next(a, st, r);
        } else if (q.equals("exit")) {
            exit(a, st, r);
        } else if (q.equals("time")) {
            var t = Numbers.times(st);
            a["min"] = whole(Numbers.nextIn(st, Numbers.NEXT_TOP, false)[3]);
            a["at"] = ofDay(t[Numbers.T_TOP] as Float);
        } else if (q.equals("grade")) {
            grade(a, st);
        } else if (q.equals("where")) {
            where(a, st);
        } else if (q.equals("ride")) {
            ride(a, st);
        } else {
            battery(a, st);
        }
        return a;
    }

    // The figures as a message for Communications.transmit.
    function message(a as Dictionary<String, Object>) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType> {
        return a as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>;
    }

    // What's next along the path: a new grade (a run of one grade, a rest ending a run, as the spoken
    // cues count them), an exit, a rest, a danger or the top, whichever comes first, more than HERE
    // ahead; on the approach, the head.
    function next(a as Dictionary<String, Object>, st as Climb.State, r as Route) as Void {
        if (!Climb.FERRATA) {
            a["kind"] = "head";
            a["in"] = whole(Numbers.approachLeft(st)[0]);
            return;
        }
        var pc = Widgets.pathAtDistance(st.d), best = -1.0, n = Climb.count();
        // The top, always; then anything nearer.
        var top = Widgets.pathAt(n) - pc;
        if (top > HERE) {
            best = top;
            a["kind"] = "top";
        }
        var run = runAfter(st.cur);
        if (run[0] >= 0) {
            var d = Widgets.pathAt(run[0]) - pc;
            if (d > HERE && (best < 0 || d < best)) {
                best = d;
                a["kind"] = "grade";
                a["grade"] = Climb.GRADE[run[0]];
                a["len"] = whole(Widgets.pathAt(run[1]) - Widgets.pathAt(run[0]));
                if (Widgets.kScale) { a["k"] = true; }
            }
        }
        var kinds = ["exit", "rest", "danger"] as Array<String>;
        for (var k = 0; k < 3; k++) {
            var pts = Climb.FERRATA_POINTS[k];
            for (var j = 0; j < pts.size(); j++) {
                var d = pts[j][1] - pc;
                if (d <= HERE) { continue; }
                if (best < 0 || d < best) {
                    best = d;
                    a["kind"] = kinds[k];
                    a.remove("grade");
                    a.remove("len");
                    a.remove("k");
                    var name = k == 1 ? sectionName(r, pts[j][0]) : pointName(r, kinds[k], pts[j][0]);
                    if (name != null) { a["name"] = name; } else { a.remove("name"); }
                }
                break;
            }
        }
        if (best < 0) {
            a["kind"] = "none";
            return;
        }
        a["in"] = whole(best);
    }

    // The next run of one grade after section i: [its first section, the section after its last];
    // [-1, -1] when none starts after i. A rest ends a run, and is none.
    function runAfter(i as Number) as [Number, Number] {
        var n = Climb.count(), prev = Climb.GRADE[i];
        for (var j = i + 1; j < n; j++) {
            var g = Climb.GRADE[j];
            if (g >= 0 && g != prev) {
                var e = j;
                while (e < n && Climb.GRADE[e] == g) { e++; }
                return [j, e];
            }
            prev = g;
        }
        return [-1, -1];
    }

    // The next exit, as page 28 counts it (Numbers.nextIn): its name on the ferrata, the distance, the
    // minutes, and whether it is the last; with none ahead, the time to the top, the only way off.
    function exit(a as Dictionary<String, Object>, st as Climb.State, r as Route) as Void {
        var v = Numbers.nextIn(st, 0, false);
        if (v[0] < 0.5) {
            a["none"] = true;
            a["min"] = whole(Numbers.nextIn(st, Numbers.NEXT_TOP, false)[3]);
            return;
        }
        a["in"] = whole(v[1]);
        a["min"] = whole(v[3]);
        if (!Climb.FERRATA) { return; }
        var pts = Climb.FERRATA_POINTS[0];
        for (var j = 0; j < pts.size(); j++) {
            if (pts[j][0] > st.d + 0.01) {
                var name = pointName(r, "exit", pts[j][0]);
                if (name != null) { a["name"] = name; }
                if (j == pts.size() - 1) { a["last"] = true; }
                return;
            }
        }
    }

    // The grade of the section the climber is on, its name, and the next grade's distance; a rest; on
    // the approach, the distance to the head.
    function grade(a as Dictionary<String, Object>, st as Climb.State) as Void {
        if (!Climb.FERRATA) {
            a["approach"] = true;
            a["in"] = whole(Numbers.approachLeft(st)[0]);
            return;
        }
        var i = st.cur, g = Climb.GRADE[i];
        a["name"] = Climb.NAME[i];
        if (g < 0) {
            a["rest"] = true;
            return;
        }
        a["grade"] = g;
        if (Widgets.kScale) { a["k"] = true; }
        var run = runAfter(i);
        if (run[0] >= 0) {
            a["then"] = Climb.GRADE[run[0]];
            a["in"] = whole(Widgets.pathAt(run[0]) - Widgets.pathAtDistance(st.d));
        }
    }

    // The section and its place among the ferrata's, the altitude, and the share of the path climbed;
    // on the approach, the distance to the head and the altitude.
    function where(a as Dictionary<String, Object>, st as Climb.State) as Void {
        // As the pages show it, to 10 m (the review of PR #306); in metres, as every answer.
        a["alt"] = Widgets.altitudeValue(st.net(), false);
        if (!Climb.FERRATA) {
            a["approach"] = true;
            a["in"] = whole(Numbers.approachLeft(st)[0]);
            return;
        }
        var n = Climb.count(), total = Widgets.pathAt(n);
        a["name"] = Climb.NAME[st.cur];
        a["sec"] = st.cur + 1;
        a["of"] = n;
        a["pct"] = total > 0 ? whole(Widgets.pathAtDistance(st.d) / total * 100) : 0;
    }

    // The last ride down, as pages 22 and 23 count it: the ride, the arrival at it, its last departure
    // for the date and the margin to it (negative once missed); by the climber's own car, or a cable
    // car or bus out of season, no last departure, the arrival only; with no destination known for the
    // route, none. The destination comes with the route (#83); Ferrata Demo's has its example.
    function ride(a as Dictionary<String, Object>, st as Climb.State) as Void {
        var t = Numbers.times(st), dst = Numbers.destination, at = t[Numbers.T_DEST];
        if (dst == null || at == null) {
            a["none"] = true;
            return;
        }
        a["ride"] = rideName(Numbers.ride);
        a["at"] = ofDay(at);
        var dep = dst[1] as Float?;
        var m = Numbers.margin(t, dep);
        if (dep != null && m != null) {
            a["dep"] = ofDay(dep);
            a["spare"] = whole(m);
        }
    }

    // The ride's name on the wire, from the route's destination (#83, Route.destinationOf): :cable a
    // cable car, :bus, :car the climber's own.
    function rideName(s as Symbol) as String {
        return s == :bus ? "bus" : (s == :car ? "car" : "cable");
    }

    // The batteries, as pages 26 and 27 count them: the watch's charge now and the hours it lasts at
    // its rate, and the phone's charge when the phone app has sent it (#81).
    function battery(a as Dictionary<String, Object>, st as Climb.State) as Void {
        var t = Numbers.times(st), ch = Numbers.charges(st, t);
        var w = ch[0][Numbers.T_NOW], p = ch[1][Numbers.T_NOW], rate = watchRate();
        if (w != null) {
            a["watch"] = whole(w);
            if (rate > 0.1) { a["hours"] = Math.floor(w / rate).toNumber(); }
        }
        if (p != null) { a["phone"] = whole(p); }
    }

    // The watch's rate of fall, percent an hour: the tracker's (Numbers.drain), else the start's.
    (:nodemo)
    function watchRate() as Float {
        var dr = Numbers.drain;
        return dr != null ? dr.rate() : Drain.START;
    }

    // Ferrata Demo's example rate (Numbers.charges).
    (:demo)
    function watchRate() as Float {
        return Numbers.DEMO_DRAIN;
    }

    // The name of the route's point of kind at metres along the ferrata; null when it has none there.
    function pointName(r as Route, kind as String, at as Float) as String? {
        for (var p = 0; p < r.points.size(); p++) {
            var pt = r.points[p], pa = pt["at"] as Number?;
            if (pa != null && kind.equals(pt["kind"] as Object?) && (pa - at).abs() < 0.5) { return pt["name"] as String?; }
        }
        return null;
    }

    // The name of the ferrata's section starting at metres along it (a rest stretch's first).
    function sectionName(r as Route, at as Float) as String? {
        var d = 0;
        for (var i = 0; i < r.sections.size(); i++) {
            if ((d - at).abs() < 0.5) { return r.sections[i]["name"] as String?; }
            d += r.sections[i]["len"] as Number;
        }
        return null;
    }

    function whole(v as Float) as Number { return Math.round(v).toNumber(); }

    // A time on Numbers.times' base as a minute of the day.
    function ofDay(m as Float) as Number {
        var v = Math.floor(m).toNumber() % 1440;
        return v < 0 ? v + 1440 : v;
    }

    // ---------------------------------------------------------------- the words

    // The answer in words, [its title, the sentence], as the phone says it (its protocol/Answer.kt,
    // whose tests hold the same sentences); for a command, what it set.
    function words(a as Dictionary<String, Object>) as [String, String] {
        var q = a["q"] as String;
        if (AHEAD_ON.equals(q) || AHEAD_OFF.equals(q)) {
            return ["SAY WHAT'S AHEAD", "Say what's ahead: " + (AHEAD_ON.equals(q) ? "on." : "off.")];
        }
        var i = QUESTIONS.indexOf(q);
        var s = "";
        if (i == 0) {
            s = nextWords(a);
        } else if (i == 1) {
            s = exitWords(a);
        } else if (i == 2) {
            s = "About " + dur(num(a, "min")) + " to the top at your pace. The top at " + clock(num(a, "at")) + ".";
        } else if (i == 3) {
            s = gradeWords(a);
        } else if (i == 4) {
            s = whereWords(a);
        } else if (i == 5) {
            s = rideWords(a);
        } else {
            s = batteryWords(a);
        }
        return [i >= 0 ? TITLES[i] : q.toUpper(), s];
    }

    function nextWords(a as Dictionary<String, Object>) as String {
        var kind = a["kind"] as String, name = a["name"] as String?;
        if (kind.equals("none")) { return "Nothing ahead: you are at the top."; }
        var s = "In " + tens(num(a, "in")) + " metres";
        if (kind.equals("grade")) {
            return s + ": " + said(num(a, "grade"), flag(a, "k")) + ", for " + tens(num(a, "len")) + " metres.";
        }
        if (kind.equals("exit")) { return s + (name != null ? ", the exit at " + name + "." : ", an exit."); }
        if (kind.equals("rest")) { return s + (name != null ? ", a rest: " + name + "." : ", a rest."); }
        if (kind.equals("danger")) { return s + (name != null ? ", danger: " + name + "." : ", danger."); }
        if (kind.equals("head")) { return s + ", the head of the ferrata."; }
        return s + ", the top.";
    }

    function exitWords(a as Dictionary<String, Object>) as String {
        if (flag(a, "none")) { return "No exit ahead. The only way off is the top: " + dur(num(a, "min")) + "."; }
        var name = a["name"] as String?;
        var s = (name != null ? "The exit at " + name : "The next exit") + ": " + tens(num(a, "in")) + " metres, about " + dur(num(a, "min")) + ".";
        return flag(a, "last") ? s + " It is the last one." : s;
    }

    function gradeWords(a as Dictionary<String, Object>) as String {
        if (flag(a, "approach")) { return "The approach: " + tens(num(a, "in")) + " metres to the head."; }
        var name = a["name"] as String;
        if (flag(a, "rest")) { return "A rest: " + name + "."; }
        var g = num(a, "grade"), k = flag(a, "k");
        var s = (g == 0 ? "Walking" : "Grade " + scale(g, k)) + ": " + name + ".";
        if (a["then"] != null) {
            var t = num(a, "then");
            s += (t == 0 ? " Then walking" : " Then grade " + scale(t, k)) + " in " + tens(num(a, "in")) + " metres.";
        }
        return s;
    }

    function whereWords(a as Dictionary<String, Object>) as String {
        var alt = thousands(num(a, "alt")) + " metres.";
        if (flag(a, "approach")) { return "On the approach, " + tens(num(a, "in")) + " metres to the head. " + alt; }
        return (a["name"] as String) + ", section " + num(a, "sec") + " of " + num(a, "of") + ". " +
            thousands(num(a, "alt")) + " metres, " + num(a, "pct") + " percent of the way.";
    }

    function rideWords(a as Dictionary<String, Object>) as String {
        if (flag(a, "none")) { return "No ride down is known for this route."; }
        var r = a["ride"] as String, at = clock(num(a, "at"));
        if (r.equals("car")) { return "No last departure: you go down by car. You'd be at the car at " + at + "."; }
        var what = r.equals("bus") ? "bus" : "cable car";
        // Out of season: no last departure today.
        if (a["dep"] == null) { return "No last " + what + " today. You'd be there at " + at + "."; }
        var m = num(a, "spare");
        return "The last " + what + " leaves at " + clock(num(a, "dep")) + ". You'd be there at " + at + ": " +
            (m >= 0 ? dur(m) + " to spare." : dur(-m) + " late.");
    }

    function batteryWords(a as Dictionary<String, Object>) as String {
        var s = "";
        if (a["watch"] != null) {
            s = "Watch " + num(a, "watch") + " percent";
            if (a["hours"] != null) {
                var h = num(a, "hours");
                s += h < 1 ? ", under an hour at this rate" : ", about " + h + (h == 1 ? " hour" : " hours") + " at this rate";
            }
            s += ".";
        }
        if (a["phone"] != null) { s += (s.length() > 0 ? " " : "") + "Phone " + num(a, "phone") + " percent."; }
        return s.length() > 0 ? s : "No battery reading yet.";
    }

    // A grade said: "grade D to E", "grade K 4 to 5", "walking" (the spoken cues' words, Ahead.grade).
    function said(g as Number, k as Boolean) as String {
        return g <= 0 ? "walking" : "grade " + scale(g, k);
    }

    // A grade's name in words, 1 A to 12 F/G: "C", "D to E"; on the K scale "K 3", "K 4 to 5", "K 6 plus".
    function scale(g as Number, k as Boolean) as String {
        var low = (g - 1) / 2, letters = "ABCDEFG";
        if (k) {
            if (g >= 12) { return "K 6 plus"; }
            return g % 2 == 1 ? "K " + (low + 1) : "K " + (low + 1) + " to " + (low + 2);
        }
        var a = letters.substring(low, low + 1) as String;
        return g % 2 == 1 ? a : a + " to " + (letters.substring(low + 1, low + 2) as String);
    }

    // Metres said to the nearest ten, never below ten (the spoken cues', Ahead.tens).
    function tens(m as Number) as Number {
        var t = Math.round(m / 10.0).toNumber() * 10;
        return t < 10 ? 10 : t;
    }

    // A duration in words: "1 minute", "25 minutes", "1 hour", "2 hours 5"; never below a minute.
    function dur(min as Number) as String {
        var m = min < 1 ? 1 : min, h = m / 60, r = m % 60;
        if (h == 0) { return r + (r == 1 ? " minute" : " minutes"); }
        var hs = h + (h == 1 ? " hour" : " hours");
        return r > 0 ? hs + " " + r : hs;
    }

    // A minute of the day as the clock shows it, 24 hours: "09:05".
    function clock(m as Number) as String {
        var v = m % 1440;
        if (v < 0) { v += 1440; }
        return (v / 60).format("%02d") + ":" + (v % 60).format("%02d");
    }

    // A whole number with a comma between thousands: "2,912".
    function thousands(n as Number) as String {
        var a = n < 0 ? -n : n, s = (a % 1000).format(a >= 1000 ? "%03d" : "%d");
        if (a >= 1000) { s = thousands(a / 1000) + "," + s; }
        return n < 0 ? "-" + s : s;
    }

    function num(a as Dictionary<String, Object>, key as String) as Number {
        var v = a[key];
        return v instanceof Number ? v : 0;
    }

    function flag(a as Dictionary<String, Object>, key as String) as Boolean {
        var v = a[key];
        return v instanceof Boolean && v;
    }
}
