using Toybox.Math;
import Toybox.Lang;

// The route the pages show and the climber's place on it. The route is one part of the loaded route
// file at a time (use: the approach, or the ferrata from its head), so the pages count from the start
// of the part shown. In the demo everything the pages show is derived from one value, the guidebook
// minute `m` the climber has reached, so all pages agree.
module Climb {

    // One entry per section of the part: metres along the route, metres up (negative going down),
    // grade, guidebook minutes, name. The grade is the route file's, in half steps: 1 A, 2 A/B ... 7 D
    // ... 12 F/G; 0 is walking, and -1 marks a rest stretch.
    var LEN as Array<Number> = [] as Array<Number>;
    var UP as Array<Number> = [] as Array<Number>;
    var GRADE as Array<Number> = [] as Array<Number>;
    var MIN as Array<Number> = [] as Array<Number>;
    var NAME as Array<String> = [] as Array<String>;
    // The grades as the route file has them: the pages draw these too (A to F, #95), so GRADE is HALF
    // until the K setting (#58) lets the pages draw K grades instead.
    var HALF as Array<Number> = [] as Array<Number>;
    // Hard is D and above (design, section 5).
    const HARD = 7;

    // Exits leave at the start of these sections.
    var EXIT_AT as Array<Number> = [] as Array<Number>;
    var EXIT_NAME as Array<String> = [] as Array<String>;
    // A front view, as on a topo photo of the face: each section moves sideways by this share of its
    // length (the sign is left or right; the rest goes into the face) while it rises by its height.
    // A real route needs a frontal track traced from a topo; a GPS track gives the map view.
    var SIDE as Array<Float> = [] as Array<Float>;
    // Danger points, in metres along the part.
    var DANGER_AT as Array<Number> = [] as Array<Number>;

    // Whether the part is the ferrata (else the approach): only the ferrata starts at its head and ends
    // at the route's top.
    var FERRATA as Boolean = true;
    // The route the part is from: on the approach, pages 1 to 21 draw its ferrata (Pages.ferrataIn, #90).
    var route as Route? = null;

    // The ferrata's height gained and guidebook minutes in each grade (0 the walk to 12 F/G), and
    // whether it has the grade, whichever part is in use: page 37 shows the hard climbing still ahead,
    // and on the approach that is the whole ferrata (#76). A rest counts in none.
    (:premium)
    var FERRATA_UP as Array<Number> = [] as Array<Number>;
    (:premium)
    var FERRATA_MIN as Array<Number> = [] as Array<Number>;
    (:premium)
    var FERRATA_HAS as Array<Boolean> = [] as Array<Boolean>;
    // The ferrata's points pages 28 to 31 count down to, whichever part is in use (on the approach the
    // whole ferrata is ahead, #90), by kind: 0 the exits, 1 the rests (the start of each rest stretch),
    // 2 the dangers, each where the route file puts them on the ferrata, in order along it, and 3 the
    // top (Numbers.NEXT_TOP). Each [metres along the ferrata from its head, the path to it from the
    // head (each section's length and height combined, as Widgets.pathAt), the height gained to it (a
    // descent gains none), the guidebook's minutes to it].
    var FERRATA_POINTS as Array<Array<Array<Float> > > = [] as Array<Array<Array<Float> > >;

    // Altitude at the start of the part.
    var START_ALT as Number = 0;
    // Own pace against the guidebook: 8 percent slower.
    const PACE = 1.08;
    // Ferrata Demo's climber tires (#196; the mocks' tiring climber), from the guidebook minute the
    // tracker first measures a pace at (Tracker.PACE_AFTER, A), so the forecasts never step there: at
    // guidebook minute m of a part, with T the ferrata's guidebook minutes and B the pace the part
    // starts at (PACE, or on the ferrata after the approach the approach's last, as tiredness carries
    // over: owner, Q50), the part's clock has run m (B + TIRING (m - A) / T) (demoElapsed; m B up to
    // A), so its pace so far, which the tracker measures (Tracker.repace), is B + TIRING (m - A) / T,
    // up from B at A to about 2 at the top.
    // Every forecast at that pace then grows as a real tired climber's would, and the margin to the
    // demo's last car (its route's destination, #83) falls by TIRING a guidebook minute from A: the
    // mock's, two hours at the head and none at 85 % of the climb, 120 / (0.85 x 154 - 10) for the
    // demo route's 154 minutes.
    const TIRING = 0.99;
    // The demo clock reads 08:22 at the start.
    const START_CLOCK = 8 * 60 + 22;
    // How sure the position is, in metres up or down.
    const UNCERTAINTY = 25;

    function count() as Number { return LEN.size(); }

    // Cumulative distance, height and minutes at the start of each section, and at the top: built
    // once, since the pages look them up many times a frame.
    var cumD as Array<Number>? = null;
    var cumU as Array<Number>? = null;
    var cumM as Array<Number>? = null;
    // Net height at each boundary: up and down, where cumU counts only the metres gained.
    var cumN as Array<Number>? = null;
    // The lowest and the highest net height at a boundary: the profile's range.
    var netRange as [Number, Number]? = null;

    // Fill the route's variables from one part of r: :approach or :ferrata.
    function use(r as Route, part as Symbol) as Void {
        var ferrata = part == :ferrata;
        FERRATA = ferrata;
        route = r;
        Pages.ferrataPart = null;
        var list = ferrata ? r.sections : r.approach;
        var n = list.size();
        LEN = new [n] as Array<Number>;
        UP = new [n] as Array<Number>;
        GRADE = new [n] as Array<Number>;
        MIN = new [n] as Array<Number>;
        NAME = new [n] as Array<String>;
        HALF = new [n] as Array<Number>;
        SIDE = new [n] as Array<Float>;
        for (var i = 0; i < n; i++) {
            var s = list[i];
            LEN[i] = s["len"] as Number;
            UP[i] = s["up"] as Number;
            HALF[i] = s["grade"] as Number;
            GRADE[i] = gradeOf(HALF[i]);
            MIN[i] = Route.minutes(s);
            NAME[i] = s["name"] as String;
            SIDE[i] = (s["side"] as Numeric).toFloat();
        }
        cumD = null; cumU = null; cumM = null; cumN = null; cumW = null; netRange = null;
        premiumSums(r.sections);
        ferrataPoints(r);
        Widgets.forgetRoute();
        forgetSpoken();

        // Points: at is metres from the head, so the approach's are shifted by its length.
        var shift = ferrata ? 0 : Route.lengthOf(r.approach);
        var lo = ferrata ? 0 : -shift, hi = ferrata ? Route.lengthOf(r.sections) : -1;
        EXIT_AT = [] as Array<Number>;
        EXIT_NAME = [] as Array<String>;
        DANGER_AT = [] as Array<Number>;
        for (var p = 0; p < r.points.size(); p++) {
            var pt = r.points[p];
            if (!Route.isKnownKind(pt["kind"] as String)) { continue; }
            var at = pt["at"] as Number;
            if (at < lo || at > hi) { continue; }
            if ("danger".equals(pt["kind"] as Object?)) {
                DANGER_AT.add(at + shift);
            } else if ("exit".equals(pt["kind"] as Object?)) {
                for (var i = 0; i < n; i++) {
                    if (dAt(i) == at + shift) { EXIT_AT.add(i); EXIT_NAME.add(pt["name"] as String); break; }
                }
            }
        }
        sortExits();
        sortUp(DANGER_AT);

        var head = r.headAlt();
        START_ALT = head;
        if (!ferrata) {
            var a = r.point("approach");
            START_ALT = a >= 0 && r.points[a]["alt"] != null ? r.points[a]["alt"] as Number : head - Route.net(r.approach);
        }
    }

    // Page 37's sums (#295: Premium's, as the page is; Lite works none out).
    (:premium)
    function premiumSums(list as Array<Dictionary>) as Void { ferrataSums(list); }

    (:lite)
    function premiumSums(list as Array<Dictionary>) as Void {}

    // FERRATA_UP, FERRATA_MIN and FERRATA_HAS from the ferrata's sections, keyed as GRADE (gradeOf),
    // so page 37 subtracts what pages 20 and 21 count done, keyed by GRADE, grade for grade.
    (:premium)
    function ferrataSums(list as Array<Dictionary>) as Void {
        FERRATA_UP = new Array<Number>[13];
        FERRATA_MIN = new Array<Number>[13];
        FERRATA_HAS = new Array<Boolean>[13];
        for (var g = 0; g < 13; g++) { FERRATA_UP[g] = 0; FERRATA_MIN[g] = 0; FERRATA_HAS[g] = false; }
        for (var i = 0; i < list.size(); i++) {
            var s = list[i], g = gradeOf(s["grade"] as Number), up = s["up"] as Number;
            if (g < 0 || g > 12) { continue; }
            FERRATA_UP[g] += up > 0 ? up : 0;
            FERRATA_MIN[g] += Route.minutes(s);
            FERRATA_HAS[g] = true;
        }
    }

    // FERRATA_POINTS from the route's ferrata and its points. An exit only where a section starts, as
    // EXIT_AT keeps it for the other pages; a rest where a stretch of rest sections starts, so two rest
    // sections in a row are one rest.
    function ferrataPoints(r as Route) as Void {
        var list = r.sections, len = Route.lengthOf(list), starts = [] as Array<Number>;
        var at = [[] as Array<Number>, [] as Array<Number>, [] as Array<Number>, [len] as Array<Number>] as Array<Array<Number> >;
        var d = 0, wasRest = false;
        for (var i = 0; i < list.size(); i++) {
            var rest = gradeOf(list[i]["grade"] as Number) < 0;
            if (rest && !wasRest) { at[1].add(d); }
            wasRest = rest;
            starts.add(d);
            d += list[i]["len"] as Number;
        }
        for (var p = 0; p < r.points.size(); p++) {
            // Only an exit or a danger is read: a point of another kind need not have a place (at).
            var pt = r.points[p], kind = pt["kind"] as Object?, k = "exit".equals(kind) ? 0 : ("danger".equals(kind) ? 2 : -1);
            if (k < 0) { continue; }
            var a = pt["at"] as Number;
            if (a >= 0 && a <= len && (k == 2 || starts.indexOf(a) >= 0)) { at[k].add(a); }
        }
        FERRATA_POINTS = new Array<Array<Array<Float> > >[4];
        for (var k = 0; k < 4; k++) {
            sortUp(at[k]);
            var out = [] as Array<Array<Float> >;
            for (var j = 0; j < at[k].size(); j++) { out.add(ferrataAt(list, at[k][j].toFloat())); }
            FERRATA_POINTS[k] = out;
        }
    }

    // The entry of FERRATA_POINTS for metres at along the ferrata's sections list: within a section in
    // proportion to the distance along it.
    function ferrataAt(list as Array<Dictionary>, at as Float) as Array<Float> {
        var d = 0.0, path = 0.0, up = 0.0, m = 0.0;
        for (var i = 0; i < list.size(); i++) {
            var s = list[i], l = (s["len"] as Number).toFloat(), h = (s["up"] as Number).toFloat();
            var p = Math.sqrt(l * l + h * h).toFloat(), g = h > 0 ? h : 0.0, mi = Route.minutes(s).toFloat();
            if (at <= d + l) {
                var f = l > 0 ? (at - d) / l : 0.0;
                if (f < 0) { f = 0.0; }
                return [at, path + f * p, up + f * g, m + f * mi] as Array<Float>;
            }
            d += l;
            path += p;
            up += g;
            m += mi;
        }
        return [at, path, up, m] as Array<Float>;
    }

    // Exits in the order they come, their names with them; the route file need not list them so.
    // a in ascending order, in place: Array.sort is API 4.0, and the fēnix 6 has Connect IQ 3.4 (#325).
    // The lists are a route's few points.
    function sortUp(a as Array<Number>) as Void {
        for (var i = 1; i < a.size(); i++) {
            for (var j = i; j > 0 && a[j - 1] > a[j]; j--) {
                var t = a[j]; a[j] = a[j - 1]; a[j - 1] = t;
            }
        }
    }

    function sortExits() as Void {
        for (var i = 1; i < EXIT_AT.size(); i++) {
            for (var j = i; j > 0 && EXIT_AT[j - 1] > EXIT_AT[j]; j--) {
                var e = EXIT_AT[j]; EXIT_AT[j] = EXIT_AT[j - 1]; EXIT_AT[j - 1] = e;
                var t = EXIT_NAME[j]; EXIT_NAME[j] = EXIT_NAME[j - 1]; EXIT_NAME[j - 1] = t;
            }
        }
    }

    // The grade the pages key by (GRADE) for a half step h of the route file: h itself, on either
    // scale. The K scale (#58) names the same half steps (A K1 to F K6, C/D K3/4, F/G K6+:
    // Widgets.gradeName), so GRADE and the ferrata's sums are the same on both.
    function gradeOf(h as Number) as Number { return h; }

    function cumulative(steps as Array<Number>) as Array<Number> {
        var out = new [steps.size() + 1] as Array<Number>;
        out[0] = 0;
        for (var k = 0; k < steps.size(); k++) { out[k + 1] = out[k] + steps[k]; }
        return out;
    }

    function dAt(i as Number) as Number {
        var c = cumD;
        if (c == null) { c = cumulative(LEN); cumD = c; }
        return c[i];
    }
    // The height section i gains: its UP, or 0 for a section that loses height.
    function gain(i as Number) as Number { return UP[i] > 0 ? UP[i] : 0; }
    // Whether section i loses height (#100): its grade box is a trapezium, narrower at its foot.
    function descends(i as Number) as Boolean { return UP[i] < 0; }

    // Height gained up to boundary i: the sum of the positive UP, as "climbed" and the route's total
    // count it, so the pages that stack sections by height draw a descent as flat.
    function uAt(i as Number) as Number {
        var c = cumU;
        if (c == null) {
            c = new [count() + 1] as Array<Number>;
            c[0] = 0;
            for (var k = 0; k < count(); k++) { c[k + 1] = c[k] + gain(k); }
            cumU = c;
        }
        return c[i];
    }
    // Net height at boundary i, up and down: the real height above the start of the part.
    function netAt(i as Number) as Number {
        var c = cumN;
        if (c == null) { c = cumulative(UP); cumN = c; }
        return c[i];
    }

    // The lowest and the highest net height of the part, at its boundaries: below 0 when the part dips
    // under its start, above the top's when it goes higher before coming down to it.
    function netLow() as Number { return netRangeOf()[0]; }
    function netHigh() as Number { return netRangeOf()[1]; }

    function netRangeOf() as [Number, Number] {
        var r = netRange;
        if (r == null) {
            var lo = 0, hi = 0;
            for (var i = 1; i <= count(); i++) {
                var n = netAt(i);
                if (n < lo) { lo = n; }
                if (n > hi) { hi = n; }
            }
            r = [lo, hi];
            netRange = r;
        }
        return r;
    }

    function mAt(i as Number) as Number {
        var c = cumM;
        if (c == null) { c = cumulative(MIN); cumM = c; }
        return c[i];
    }

    function totalD() as Number { return dAt(count()); }
    // The height the part gains: 0 on an approach that runs flat or goes down, or on a ferrata that
    // gains none (#90: no longer at least 1). Read for the height past the part's end
    // (heightAtDistance) and the parked stacks' scale (Widgets.stack), neither a divisor; the drawings
    // by height divide by their own spans, each guarded where it is 0 (Widgets.shareAt, numbersAt,
    // gaugeLayout, profileNetY).
    function totalU() as Number { return uAt(count()); }
    function totalM() as Number { return mAt(count()); }

    // The demo plays the climb at a vertical pace: each section takes as long as the metres it climbs
    // or descends (a flat one as long as 5 m), so walks pass quickly and walls slowly, up or down, and
    // 10 % longer for each full grade above walking, 1.1 to the power of half the half steps, as the
    // mocks (rests count as walking; a descent weighs its height, as the mocks', the review of #101).
    // The guidebook minute reached at fraction f.
    function demoWeight(i as Number) as Float {
        var h = UP[i] < 0 ? -UP[i] : UP[i];
        var w = (h > 5 ? h : 5).toFloat();
        return w * Math.pow(1.1, (GRADE[i] > 0 ? GRADE[i] : 0) / 2.0).toFloat();
    }

    // The weights summed up to each boundary, worked out once.
    var cumW as Array<Float>? = null;

    function demoMinute(f as Float) as Float {
        // The end exactly, whatever the Float sums leave over.
        if (f >= 1.0) { return totalM().toFloat(); }
        var c = cumW;
        if (c == null) {
            c = new [count() + 1] as Array<Float>;
            c[0] = 0.0;
            for (var i = 0; i < count(); i++) { c[i + 1] = c[i] + demoWeight(i); }
            cumW = c;
        }
        var t = f * c[count()];
        for (var i = 0; i < count(); i++) {
            if (t <= c[i + 1]) { return mAt(i) + (t - c[i]) / demoWeight(i) * MIN[i]; }
        }
        return totalM().toFloat();
    }

    // The demo's clock at guidebook minute m of a part, in minutes from its start, for a ferrata of
    // total guidebook minutes and a part started at pace base (TIRING).
    function demoElapsed(m as Float, total as Float, base as Float) as Float {
        var tired = m - Tracker.PACE_AFTER;
        return m * (base + (tired > 0 ? TIRING * tired / total : 0.0));
    }

    // Ferrata Demo's stops at guidebook minute m of the ferrata (the scratch demo's and the mock's demo
    // data), [minutes resting, stops]: each rest stretch passed or begun, a stop each, and a stop past
    // every 40 guidebook minutes (k = 1, 2, ... while 40 k is behind), of 9, 13 and 5 minutes in turn
    // (5 + 4 (k mod 3)). They are measured on the tiring climber's moving clock (demoElapsed, from the
    // pace base the ferrata started at): a rest stretch counts the moving clock's minutes spent in it,
    // and a 40-minute stop that clock's minutes since its mark outside the rest stretches, up to its
    // length, so resting never goes back nor grows faster than the clock (the review of PR #207). The
    // demo's clock is the moving clock plus these (DemoInput, #208): rests are out of the pace (owner,
    // Q72), so the pace the tracker measures from the clock less them is the tiring climber's, as
    // before, and the rests make the clock later, as on a real climb. None on the approach: the demo's
    // stops are the ferrata's.
    function demoRested(m as Float, base as Float) as [Float, Number] {
        if (!FERRATA) { return [0.0, 0] as [Float, Number]; }
        var rest = 0.0, n = 0;
        for (var i = 0; i < count(); i++) {
            if (GRADE[i] < 0 && mAt(i) < m) { n++; }
        }
        rest += demoRestClock(0.0, m, base);
        for (var k = 1; k * 40 < m; k++) {
            var len = 5 + 4 * (k % 3), out = demoClock(k * 40.0, m, base) - demoRestClock(k * 40.0, m, base);
            rest += out < len ? out : len;
            n++;
        }
        return [rest, n] as [Float, Number];
    }

    // The demo's moving clock, in minutes, from guidebook minute a to b on the ferrata (0 when b is not
    // past a).
    function demoClock(a as Float, b as Float, base as Float) as Float {
        if (b <= a) { return 0.0; }
        var total = totalM().toFloat();
        return demoElapsed(b, total, base) - demoElapsed(a, total, base);
    }

    // The demo's moving clock spent in rest stretches between guidebook minutes a and b.
    function demoRestClock(a as Float, b as Float, base as Float) as Float {
        var c = 0.0;
        for (var i = 0; i < count(); i++) {
            if (GRADE[i] >= 0) { continue; }
            var m0 = mAt(i).toFloat(), m1 = mAt(i + 1).toFloat();
            c += demoClock(m0 > a ? m0 : a, m1 < b ? m1 : b, base);
        }
        return c;
    }

    // Height climbed (gained) at a distance along the route.
    function heightAtDistance(d as Float) as Float {
        for (var i = 0; i < count(); i++) {
            var d1 = dAt(i + 1);
            if (d <= d1) {
                var d0 = dAt(i);
                return uAt(i) + (d - d0) / LEN[i].toFloat() * gain(i);
            }
        }
        return totalU().toFloat();
    }

    // The section a distance falls in: the first that ends at or after it, the last past the top.
    function sectionAt(d as Float) as Number {
        for (var i = 0; i < count(); i++) { if (d <= dAt(i + 1)) { return i; } }
        return count() - 1;
    }

    // Net height, up and down, at a distance along the route; the start's before it, the top's past it.
    function netAtDistance(d as Float) as Float {
        if (d <= 0) { return 0.0; }
        if (d >= totalD()) { return netAt(count()).toFloat(); }
        var i = sectionAt(d);
        return netAt(i) + (d - dAt(i)) / LEN[i].toFloat() * UP[i];
    }

    // Guidebook minutes to reach a distance along the route.
    function minuteAtDistance(d as Float) as Float {
        if (d <= 0) { return 0.0; }
        if (d >= totalD()) { return totalM().toFloat(); }
        var i = sectionAt(d);
        return mAt(i) + (d - dAt(i)) / LEN[i].toFloat() * MIN[i];
    }

    // The distance at which the guidebook minutes reach m: the start's before it, the end's past it.
    function distanceAtMinute(m as Float) as Float {
        if (m <= 0) { return 0.0; }
        for (var i = 0; i < count(); i++) {
            if (m <= mAt(i + 1)) {
                return MIN[i] > 0 ? dAt(i) + (m - mAt(i)) / MIN[i].toFloat() * LEN[i] : dAt(i + 1).toFloat();
            }
        }
        return totalD().toFloat();
    }

    // Where the climber is when the height since the start of the part reads u (net), having been
    // at fromD: [lo, hi], never behind fromD. The route is followed from fromD only as far as it keeps
    // going towards u:
    // - u above the height at fromD: up to the next high point ahead (where the route first turns
    //   down, or the end). lo is where it first reaches u there; when it does not (a reading above
    //   that high point: noise, or a sync off), lo is where it first reaches that high point.
    // - u below: if the route ahead goes down (after any flat), down to the next low point, likewise;
    //   if it goes up, lo is fromD: a reading falling on a climb does not move the place.
    // - u equal: lo is fromD.
    // hi extends lo over a flat stretch at lo's height (a traverse), and then past a crest or trough
    // just ahead (turnAhead): when the route first goes away from u by at most CREST metres (over any
    // flats; either way when u is lo's height), then turns, hi is where it reaches u beyond, or as far
    // as it goes that way. The climber may have passed that turn between two readings, or since a
    // reading that reads the same either side, so time carries the place over it at the climber's
    // pace; lo never moves past it, so a reading a little off near a crest does not jump the place
    // over (#100: the demo's readings step over the top of the Dihedral and over its foot, whose
    // whole-metre reading is also the Band's first 15 m, and the place stayed before each; the review
    // of #101: moving lo over a gentle crest on a reading 0.5 m low jumped it 33 m). Else hi is lo.
    // (Coordinator's definition, replacing the plan's, after the review of #88: the plan's searched
    // the whole route ahead, so a reading a few metres off jumped past a dip or to the top.)
    // A crest or trough no more than this from the place may have been passed between two readings:
    // more than a reading's climb (a metre or two, at a reading a second or the demo's every 250 ms),
    // less than a reading falling on a climb is taken for (a sync, a weather drop: tens of metres).
    const CREST = 5;

    function stretchAhead(fromD as Float, u as Float) as [Float, Float] {
        var total = totalD().toFloat();
        if (fromD >= total) { return [total, total]; }
        if (fromD < 0) { fromD = 0.0; }
        var h = netAtDistance(fromD);
        var lo = fromD;
        if (u != h) {
            // dir: 1 searching up, -1 down. A route going the other way first keeps lo at fromD.
            var dir = u > h ? 1 : -1;
            var turn = fromD;
            for (var i = sectionAt(fromD); i < count(); i++) {
                var d0 = fromD > dAt(i) ? fromD : dAt(i).toFloat(), d1 = dAt(i + 1).toFloat();
                if (d1 <= d0 || UP[i] == 0) { continue; }
                if ((UP[i] > 0 ? 1 : -1) != dir) { break; }
                var a = netAtDistance(d0), b = netAt(i + 1).toFloat();
                if (dir > 0 ? b >= u : b <= u) {
                    turn = d0 + crossing(dir * a, dir * b, dir * u) * (d1 - d0);
                    break;
                }
                turn = d1;
            }
            lo = turn;
        }
        // Over the flat stretch lo is on, if any, then over a turn just ahead to u, and over a flat
        // stretch there.
        var hi = flatAhead(lo);
        var past = turnAhead(hi, u);
        if (past > hi) { hi = flatAhead(past); }
        return [lo, hi];
    }

    // The end of the flat stretch from d, or d when the route does not run flat there.
    function flatAhead(d as Float) as Float {
        var end = d;
        for (var i = sectionAt(d); i < count(); i++) {
            var d0 = d > dAt(i) ? d : dAt(i).toFloat(), d1 = dAt(i + 1).toFloat();
            if (d1 <= d0) { continue; }
            if (UP[i] != 0) { break; }
            end = d1;
        }
        return end;
    }

    // Past a crest or trough just ahead of d, towards u: when the route ahead first goes away from u
    // (either way when u is d's height) by at most CREST, over any flats, and then turns, where it
    // then reaches u, or, short of it, where it turns again or ends; d when there is no such turn.
    function turnAhead(d as Float, u as Float) as Float {
        var h = netAtDistance(d);
        // s: the way the route goes first, 0 until known; turned once it goes the other way.
        var s = 0, turned = false, far = d;
        for (var i = sectionAt(d); i < count(); i++) {
            var d0 = d > dAt(i) ? d : dAt(i).toFloat(), d1 = dAt(i + 1).toFloat();
            if (d1 <= d0 || UP[i] == 0) { continue; }
            var slope = UP[i] > 0 ? 1 : -1;
            if (s == 0) {
                // Towards u from the start: no turn to pass. Within a centimetre u is d's height (lo
                // found where the route reaches u, but for the Float sums).
                if (slope * (u - h) > 0.01) { return d; }
                s = slope;
            }
            if (!turned) {
                if (slope == s) {
                    if (s * (netAt(i + 1) - h) > CREST) { return d; }
                    continue;
                }
                turned = true;
            }
            if (slope == s) { break; }
            var a = netAtDistance(d0), b = netAt(i + 1).toFloat();
            if (s < 0 ? b >= u : b <= u) { return d0 + crossing(-s * a, -s * b, -s * u) * (d1 - d0); }
            far = d1;
        }
        return far;
    }

    // The stretch around distance d the climber may be on when the altitude is sure to band metres up
    // or down: [lo, hi], the route followed back and ahead from d while its real (net) height stays
    // within band of d's, over flat stretches too, to where it first leaves that band each way. A
    // descent is followed down like a climb up. On a route without descents this is the stretch
    // around the height gained (DescentTest.firstDistanceAt and lastDistanceAt).
    function stretchAround(d as Float, band as Number) as [Float, Float] {
        var total = totalD().toFloat();
        if (d < 0) { d = 0.0; }
        if (d > total) { d = total; }
        var n = netAtDistance(d), up = n + band, down = n - band;
        // Ahead: from d to the first point out of the band.
        var hi = total;
        for (var i = sectionAt(d); i < count(); i++) {
            var x0 = d > dAt(i) ? d : dAt(i).toFloat(), x1 = dAt(i + 1).toFloat();
            if (x1 <= x0) { continue; }
            var a = netAtDistance(x0), b = netAt(i + 1).toFloat();
            if (b > up || b < down) {
                var edge = b > up ? up : down;
                hi = x0 + (edge - a) / (b - a) * (x1 - x0);
                break;
            }
        }
        // Back: from d to the first point out of the band.
        var lo = 0.0;
        for (var i = sectionAt(d); i >= 0; i--) {
            var x0 = dAt(i).toFloat(), x1 = d < dAt(i + 1) ? d : dAt(i + 1).toFloat();
            if (x1 <= x0) { continue; }
            var a = netAtDistance(x1), b = netAt(i).toFloat();
            if (b > up || b < down) {
                var edge = b > up ? up : down;
                lo = x1 - (edge - a) / (b - a) * (x1 - x0);
                break;
            }
        }
        return [lo, hi];
    }

    // The share of a section rising from a to b at which it reaches u, kept within the section.
    function crossing(a as Float, b as Float, u as Float) as Float {
        if (b <= a) { return 0.0; }
        var f = (u - a) / (b - a);
        return f < 0 ? 0.0 : (f > 1 ? 1.0 : f);
    }

    // The point at net height n (above the start of the part, up and down) nearest distance d0: where
    // an altitude the climber enters puts them (#51). n is kept within the part's range; on a flat
    // stretch at that height, its point nearest d0. Goes through every section: for a calibration,
    // never for a frame.
    function distanceAtNet(n as Float, d0 as Float) as Float {
        if (n < netLow()) { n = netLow().toFloat(); }
        if (n > netHigh()) { n = netHigh().toFloat(); }
        var best = d0, off = -1.0;
        for (var i = 0; i < count(); i++) {
            var a = netAt(i), b = netAt(i + 1);
            if (n < (a < b ? a : b) || n > (a > b ? a : b)) { continue; }
            var x0 = dAt(i).toFloat(), x1 = dAt(i + 1).toFloat(), x = 0.0;
            if (UP[i] == 0) {
                x = d0 < x0 ? x0 : (d0 > x1 ? x1 : d0);
            } else {
                x = x0 + (n - a) / UP[i] * LEN[i];
            }
            var e = (x - d0).abs();
            if (off < 0 || e < off) { best = x; off = e; }
        }
        return best;
    }

    function clockText(minutes as Float) as String {
        var t = minutes.toNumber() % 1440;
        return (t / 60).format("%d") + ":" + (t % 60).format("%02d");
    }

    // The climber's state at guidebook minute m (the demo), or at a place the tracker worked out
    // (placed).
    class State {
        var m as Float;
        var cur as Number = 0;
        var d as Float = 0.0;
        var u as Float = 0.0;
        // How sure the place is, in metres up or down.
        var band as Number = UNCERTAINTY;
        // Own pace against the guidebook, and the clock at the start of the part.
        var pace as Float = PACE;
        var startClock as Float = START_CLOCK.toFloat();
        // Minutes since the start of the part, when the tracker gives them; else the demo's, m at pace.
        var given as Float? = null;
        // On the approach (#90), the state pages 1 to 21 draw: the ferrata not started, at its head, with
        // the rest of the approach, [metres to the head, minutes at the climber's pace]; null elsewhere.
        var toHead as [Float, Float]? = null;

        function initialize(minute as Float) {
            m = minute;
            var total = totalM();
            if (m > total) { m = total.toFloat(); }
            cur = count() - 1;
            for (var i = 0; i < count(); i++) {
                if (m < mAt(i + 1)) { cur = i; break; }
            }
            var f = (m - mAt(cur)) / MIN[cur].toFloat();
            if (f > 1.0) { f = 1.0; }
            d = dAt(cur) + f * LEN[cur];
            u = uAt(cur) + f * gain(cur);
        }

        // The state at distance d along the part, u the height gained there, elapsed minutes since the
        // part started (pauses included) at pace against the guidebook, the part started at
        // startClock (minutes of the day), the place sure to band metres.
        static function placed(d as Float, u as Float, elapsed as Float, pace as Float, startClock as Float,
                band as Number) as State {
            var st = new State(0.0);
            var td = totalD().toFloat();
            st.d = d < 0 ? 0.0 : (d > td ? td : d);
            st.u = u;
            st.m = minuteAtDistance(st.d);
            st.cur = count() - 1;
            for (var i = 0; i < count(); i++) {
                if (st.d < dAt(i + 1)) { st.cur = i; break; }
            }
            st.given = elapsed;
            st.pace = pace;
            st.startClock = startClock;
            st.band = band;
            return st;
        }

        // The real height above the start of the part (net, up and down), where u is the height gained;
        // and the real altitude.
        function net() as Float { return netAtDistance(d); }
        function altitude() as Number { return START_ALT + net().toNumber(); }
        // The stretch the climber may be on, from how sure the altitude is (stretchAround).
        function stretch() as [Float, Float] { return stretchAround(d, band); }
        function climbed() as Number { return Math.round(u).toNumber(); }
        function elapsed() as Float { var e = given; return e != null ? e : m * pace; }
        function left() as Float { return (totalM() - m) * pace; }
        function clock() as Float { return startClock + elapsed(); }

        // The next section ahead that is D or harder, by its half-step grade; -1 if none.
        function nextHard() as Number {
            for (var i = cur + 1; i < count(); i++) { if (HALF[i] >= HARD) { return i; } }
            return -1;
        }
    }

    // The spoken cues worked out for the route (#231, Spoken): Premium's (premium/source/Spoken.mc; Say
    // what's ahead is not in Lite, #295).
    (:premium)
    function forgetSpoken() as Void { Spoken.forget(); }

    (:lite)
    function forgetSpoken() as Void {}
}
