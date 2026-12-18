using Toybox.Communications;

import Toybox.Lang;
import Toybox.Test;

// The spoken cues (#231; mocks/spoken-cues, the owner's picks 231 A A A A A): which moments are sent
// where on a route, how close ones go in one breath, the message, when the watch sends them at all
// (the phone's switch in its hello, Sounds On, the climb going on the ferrata), and that the place
// passing a moment drops it unsaid. The phone turns the messages into words (its AheadTest).
module SpokenTest {

    // A ferrata of flat sections [grade, metres long, guidebook minutes] (flat, so the path is the
    // length) and the points [kind, metres along].
    function route(steps as Array<Array<Number> >, points as Array<Array>) as Route {
        var sections = [] as Array<Dictionary>, len = 0;
        for (var i = 0; i < steps.size(); i++) {
            sections.add({"len" => steps[i][1], "up" => 0, "grade" => steps[i][0], "min" => steps[i][2],
                "name" => "S" + i, "side" => 0.0});
            len += steps[i][1];
        }
        var pts = [{"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
            {"kind" => "top", "at" => len, "name" => "Top"}] as Array<Dictionary>;
        for (var j = 0; j < points.size(); j++) {
            pts.add({"kind" => points[j][0], "at" => points[j][1], "name" => "P" + j});
        }
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "s", "name" => "Spoken", "short" => "Spoken",
            "sections" => sections, "points" => pts}) as Route;
    }

    // One message as text: its items in turn, "next {grade} {len}" (and " first", " k"), "{kind} {in}"
    // (and " last"), "end", with ", " between.
    function text(c as Dictionary) as String {
        var list = c["list"] as Array<Dictionary>, s = "";
        for (var i = 0; i < list.size(); i++) {
            var it = list[i], k = it["kind"] as String, one = k;
            if (k.equals("next")) {
                one += " " + (it["grade"] as Number) + " " + (it["len"] as Number) + (it["first"] == true ? " first" : "")
                    + (it["k"] == true ? " k" : "");
            } else if (!k.equals("end")) {
                one += " " + (it["in"] as Number) + (it["last"] == true ? " last" : "");
            }
            s += (i > 0 ? ", " : "") + one;
        }
        return s;
    }

    // The climb from the place from (metres along) to the top, a metre of path at a time, at the
    // pace: each message as text, with "@{metres of path, whole}" where it was sent; "|" between them.
    function climb(from as Float, pace as Float, rounded as Boolean) as String {
        var top = Widgets.pathAt(Climb.count()), s = "";
        for (var p = Widgets.pathAtDistance(from); p <= top + 0.5; p += 1.0) {
            var d = Widgets.distanceAtPath(p < top ? p : top);
            var c = Spoken.check(d, pace);
            if (c == null) { continue; }
            var t = text(c as Dictionary);
            if (rounded) { t = tens(t); }
            s += (s.length() > 0 ? " | " : "") + t + (rounded ? "" : " @" + p.toNumber());
        }
        return s;
    }

    // The distances of a message's text to the nearest ten, as the phone says them (29 m is "30
    // metres"): every number after a point's kind.
    function tens(t as String) as String {
        var kinds = ["exit ", "rest ", "danger ", "top "] as Array<String>, out = "";
        while (t.length() > 0) {
            var cut = -1, k = "";
            for (var i = 0; i < kinds.size(); i++) {
                var at = t.find(kinds[i]);
                if (at != null && (cut < 0 || at < cut)) { cut = at; k = kinds[i]; }
            }
            if (cut < 0) { out += t; break; }
            out += t.substring(0, cut + k.length());
            t = t.substring(cut + k.length(), t.length()) as String;
            var n = 0, i = 0;
            while (i < t.length() && (t.substring(i, i + 1) as String).toNumber() != null) { i++; }
            n = (t.substring(0, i) as String).toNumber() as Number;
            out += ((n + 5) / 10 * 10).toString();
            t = t.substring(i, t.length()) as String;
        }
        return out;
    }

    // Only while the phone app listens and asked for them, under Sounds On (231.3 A: the watch's Sounds
    // row mutes them under Prompts only and Off, nothing new on the watch).
    (:test)
    function whenTheyGoAtAll(logger as Logger) as Boolean {
        Test.assertMessage(Spoken.wanted(true, true, Sounds.ON), "listening, asked, On");
        Test.assertMessage(!Spoken.wanted(false, true, Sounds.ON), "not listening");
        Test.assertMessage(!Spoken.wanted(true, false, Sounds.ON), "not asked: the switch is off by default");
        Test.assertMessage(!Spoken.wanted(true, true, Sounds.PROMPTS), "Prompts only");
        Test.assertMessage(!Spoken.wanted(true, true, Sounds.OFF), "Off");
        return true;
    }

    // The phone's hello says whether it asks for them ("ahead" => true); a hello without it, or a bye,
    // says no; a value not a Boolean is no.
    (:test)
    function thePhonesHelloAsks(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertMessage(!Phone.ahead, "not at first");
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1, "ahead" => true}) && Phone.ahead, "asked");
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1}) && !Phone.ahead && Phone.listening, "a hello without it");
        Phone.take({"t" => "hello", "v" => 1, "ahead" => true});
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1, "ahead" => "yes"}) && !Phone.ahead, "not a Boolean");
        Phone.take({"t" => "hello", "v" => 1, "ahead" => true});
        Test.assertMessage(Phone.take({"t" => "bye", "v" => 1}) && !Phone.ahead, "its bye");
        Phone.reset();
        return true;
    }

    // The Daubenhorn from the head to the top at the guidebook's pace and 8 % slower (the mock-up's
    // climb): the mock-up's 15 phrases (231.1 A, 231.2 A, the 60 s gap): a grade where it changes, a
    // run of one grade once (the Hammer, Via Konst and the scree ridge, 462 m of C), the rest, the last
    // exit and the dangers 30 m ahead, each with the grade change at its place, the top 30 m ahead, the
    // end at the top.
    (:test)
    function theDaubenhorn(logger as Logger) as Boolean {
        Widgets.kScale = false;
        Climb.use(GradesTest.daubenhorn(), :ferrata);
        var want = "next 1 600 first | next 3 72 | next 6 105 | rest 30 | next 4 90 | exit 30 last, next 6 72 | next 4 80"
            + " | danger 30, next 8 152 | next 7 144 | next 5 462 | danger 30 | next 3 121 | next 5 32 | top 30 | end";
        Test.assertEqualMessage(climb(0.0, 1.08, true), want, "the phrases");
        return true;
    }

    // Each moment falls due where Widgets.distanceAtPath and Climb.minuteAtDistance put its place less
    // how far ahead it is said, to the bit: build walks the sections once rather than looking each up
    // from the head (#309), on the real routes, the demo's and one that dips and climbs.
    (:test)
    function momentsFallDueAsLookedUp(logger as Logger) as Boolean {
        var routes = [GradesTest.daubenhorn(), GradesTest.sulzfluh(), RouteTest.demo(),
            RouteTest.made([[40, 30], [100, -20], [5, 60], [300, 0], [60, 45]] as Array<Array<Number> >)] as Array<Route>;
        for (var r = 0; r < routes.size(); r++) {
            Climb.use(routes[r], :ferrata);
            Spoken.build();
            var ks = Spoken.kinds as Array<Number>;
            Test.assertMessage(ks.size() > 1, "route " + r + ": moments built");
            for (var i = 0; i < ks.size(); i++) {
                var ahead = ks[i] == Spoken.NEXT ? (Spoken.mark[i] ? Spoken.at[i] : Spoken.GRADE_AHEAD)
                    : (ks[i] == Spoken.END ? 0.0 : Spoken.POINT_AHEAD);
                var due = Spoken.at[i] - ahead, d = Widgets.distanceAtPath(due > 0 ? due : 0.0);
                var where = "route " + r + ", moment " + i + " (" + Spoken.KINDS[ks[i]] + " at " + Spoken.at[i] + "): ";
                Test.assertEqualMessage(Spoken.dueD[i], d, where + "the distance");
                Test.assertEqualMessage(Spoken.dueM[i], Climb.minuteAtDistance(d), where + "the minute");
            }
        }
        return true;
    }

    // A point 30 m of path ahead, a new grade 20 m before it starts, the first section at the head, the
    // end at the top; on the K scale the grade says so. A rest stretch is a rest, no grade, and ends a
    // run: the C after it is said again.
    (:test)
    function howFarAhead(logger as Logger) as Boolean {
        Widgets.kScale = true;
        Climb.use(route([[3, 100, 10], [5, 100, 10], [-1, 100, 10], [5, 100, 10]] as Array<Array<Number> >,
            [["exit", 100], ["danger", 150]] as Array<Array>), :ferrata);
        Test.assertEqualMessage(climb(0.0, 1.0, false),
            "next 3 100 first k @0 | exit 30 last, next 5 100 k @70 | danger 30 @120 | rest 30 @170 | next 5 100 k @280"
            + " | top 30 @370 | end @400", "the places; the exit and the C at one place, one phrase");
        Widgets.kScale = false;
        return true;
    }

    // Phrases due within a minute of climbing of the first are one message; at a slower pace the same
    // places are further apart in time and go apart. Distances from the place it is sent at. The end,
    // at the top, joins the top only by time.
    (:test)
    function closeOnesInOneBreath(logger as Logger) as Boolean {
        // 100 m in 2 minutes: the exit at 100 and the danger at 140, 40 m (0.8 minutes) apart; then 100
        // m in 10: the top 30 m ahead 3 minutes before the end.
        var r = route([[3, 100, 2], [3, 100, 2], [3, 100, 10]] as Array<Array<Number> >,
            [["exit", 100], ["danger", 140]] as Array<Array>);
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(climb(0.0, 1.0, false), "next 3 300 first @0 | exit 30 last, danger 70 @70 | top 30 @270 | end @300",
            "at the guidebook's pace: together");
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(climb(0.0, 1.5, false), "next 3 300 first @0 | exit 30 last @70 | danger 30 @110 | top 30 @270 | end @300",
            "half again slower: 1.2 minutes apart");
        // The end is said at the top only, never ahead of it, even within the minute (#231's review).
        Climb.use(route([[3, 100, 2]] as Array<Array<Number> >, [] as Array<Array>), :ferrata);
        Test.assertEqualMessage(climb(0.0, 1.0, false), "next 3 100 first @0 | top 30 @70 | end @100", "a short last stretch");
        return true;
    }

    // Only a grade change joins a point at its place beyond the minute: two points 10 m apart, two
    // minutes of climbing apart, go apart (#231's review).
    (:test)
    function onlyAGradeChangeJoinsAPoint(logger as Logger) as Boolean {
        Climb.use(route([[3, 100, 20], [3, 100, 20]] as Array<Array<Number> >, [["danger", 100], ["danger", 110]] as Array<Array>), :ferrata);
        Test.assertEqualMessage(climb(0.0, 1.0, false), "next 3 200 first @0 | danger 30 @70 | danger 30 @80 | top 30 @170 | end @200",
            "two dangers");
        Climb.use(route([[3, 100, 20], [5, 100, 20]] as Array<Array<Number> >, [["danger", 100]] as Array<Array>), :ferrata);
        Test.assertEqualMessage(climb(0.0, 1.0, false), "next 3 100 first @0 | danger 30, next 5 100 @70 | top 30 @170 | end @200",
            "a danger where the grade changes: one phrase");
        return true;
    }

    // A climb resumed (#54) says nothing it said before: the moments said go with the climb kept.
    (:test)
    function aResumeSaysNothingAgain(logger as Logger) as Boolean {
        var r = route([[3, 100, 10], [5, 100, 10], [7, 100, 10]] as Array<Array<Number> >, [] as Array<Array>);
        Climb.use(r, :ferrata);
        Spoken.check(0.0, 1.0);
        Test.assertEqualMessage(text(Spoken.check(80.0, 1.0) as Dictionary), "next 5 100", "the C, 20 m before it");
        var kept = Spoken.done();
        Test.assertEqualMessage(kept.toString(), [0, 1].toString(), "the moments said");
        Climb.use(r, :ferrata);
        Spoken.restore(kept);
        Test.assertEqualMessage(Spoken.done().toString(), kept.toString(), "kept before the build too");
        Test.assertMessage(Spoken.check(85.0, 1.0) == null, "resumed at 85 m: the C not again");
        Test.assertEqualMessage(text(Spoken.check(180.0, 1.0) as Dictionary), "next 7 100", "the D in its time");
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(text(Spoken.check(85.0, 1.0) as Dictionary), "next 5 100", "without the list it would be");
        return true;
    }

    // Each once: a calibration that moves the place back says nothing again. A place past a moment by
    // more than 5 m drops it unsaid (a climb started partway, or moved on by a calibration); one within
    // reach ahead is said at once, with its distance from the place.
    (:test)
    function eachOnceAndNothingLate(logger as Logger) as Boolean {
        Climb.use(route([[3, 100, 10], [5, 100, 10], [7, 100, 10]] as Array<Array<Number> >, [["danger", 150]] as Array<Array>), :ferrata);
        var c = Spoken.check(0.0, 1.0);
        Test.assertEqualMessage(text(c as Dictionary), "next 3 100 first", "at the head");
        Test.assertMessage(Spoken.check(0.0, 1.0) == null, "once");
        Test.assertEqualMessage(text(Spoken.check(130.0, 1.0) as Dictionary), "danger 20", "moved on by a calibration: the danger 20 m ahead; the C at 100 dropped");
        Test.assertMessage(Spoken.check(90.0, 1.0) == null, "moved back: nothing again");
        Test.assertEqualMessage(text(Spoken.check(185.0, 1.0) as Dictionary), "next 7 100", "the D");
        // Started partway: what is behind dropped, the run under the place too.
        Spoken.forget();
        Test.assertEqualMessage(climb(250.0, 1.0, false), "top 30 @270 | end @300", "from 250 m");
        return true;
    }

    // Climb.use starts again: the moments rebuilt, none said; the message's form.
    (:test)
    function aPartStartsAgain(logger as Logger) as Boolean {
        var r = route([[3, 100, 10]] as Array<Array<Number> >, [] as Array<Array>);
        Climb.use(r, :ferrata);
        var c = Spoken.check(0.0, 1.0) as Dictionary;
        Test.assertMessage("cue".equals(c["t"] as Object?) && (c["v"] as Number) == 1 && "ahead".equals(c["id"] as Object?), "t, v, id");
        Test.assertEqualMessage(c.size(), 4, "and the list");
        Climb.use(r, :ferrata);
        Test.assertEqualMessage(text(Spoken.check(0.0, 1.0) as Dictionary), "next 3 100 first", "a new climb: again");
        return true;
    }

    // In the flow: sent at the tick on the ferrata while the climb goes, the phone listening and asking,
    // Sounds On; none while paused, nor under Prompts only; never through the #122 moments' sounds
    // (play), so no sound and no buzz on the watch.
    (:test)
    function sentFromTheFlow(logger as Logger) as Boolean {
        Phone.reset();
        var f = FlowTest.ascentAt(0.0) as UnitsFlow;
        var moments = f.cues.size();
        Sounds.setting = Sounds.ON;
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), 0, "the phone not asking: none");
        Phone.take({"t" => "hello", "v" => 1, "ahead" => true});
        f.feed.pause();
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), 0, "paused: none");
        f.feed.resume();
        Sounds.setting = Sounds.PROMPTS;
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), 0, "Prompts only: none");
        Sounds.setting = Sounds.ON;
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), 1, "the first section");
        Test.assertMessage(text(f.said[0]).find("first") != null, "first: " + text(f.said[0]));
        Test.assertEqualMessage(f.cues.size(), moments, "not through play: no #122 moment, no sound, no buzz");
        Phone.reset();
        return true;
    }

    // A start at the head says the first grade with its moment, which goes first, joined: the phone says
    // the words in place of its tone (231.5 A). Without the phone asking, nothing is joined.
    (:test)
    function aStartAtTheHeadJoinsTheFirstGrade(logger as Logger) as Boolean {
        Phone.reset();
        Sounds.setting = Sounds.ON;
        var f = FlowTest.flow() as UnitsFlow;
        f.press(:start);
        FlowTest.choose(f, :atHead);
        Test.assertEqualMessage(f.joined.size(), 0, "not asked: not joined");
        Test.assertEqualMessage(f.said.size(), 0, "not asked: nothing said");
        Phone.take({"t" => "hello", "v" => 1, "ahead" => true});
        f = FlowTest.flow() as UnitsFlow;
        f.press(:start);
        FlowTest.choose(f, :atHead);
        Test.assertMessage(FlowTest.same(f.joined, [Sounds.STARTED] as Array<Number>), "STARTED joined: " + f.joined);
        Test.assertEqualMessage(f.said.size(), 1, "the first grade with it");
        Test.assertMessage(text(f.said[0]).find("first") != null, "first: " + text(f.said[0]));
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), 1, "not again at the tick");
        Phone.reset();
        return true;
    }

    // End at the top, from a pause below where the place had got to: the end said with ENDED, joined,
    // once; End here below the top says no end (#231's review).
    (:test)
    function endAtTheTopSaysTheEnd(logger as Logger) as Boolean {
        Phone.reset();
        Sounds.setting = Sounds.ON;
        Phone.take({"t" => "hello", "v" => 1, "ahead" => true});
        var f = FlowTest.ascentAt(100.0) as UnitsFlow;
        f.press(:start);
        FlowTest.choose(f, :end);
        FlowTest.choose(f, :endAt);
        f.press(:start);
        Test.assertEqualMessage(f.phase(), Tracker.ENDED, "ended");
        Test.assertEqualMessage(f.feed.tracker.d, Climb.totalD().toFloat(), "at the top");
        Test.assertMessage(FlowTest.same(f.joined, [Sounds.ENDED] as Array<Number>), "ENDED joined: " + f.joined);
        Test.assertEqualMessage(text(f.said[f.said.size() - 1]), "end", "the end, alone");
        var n = f.said.size();
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), n, "once");
        // End here, below the top.
        f = FlowTest.ascentAt(100.0) as UnitsFlow;
        f.press(:start);
        FlowTest.choose(f, :end);
        var m = f.menu as FlowMenu;
        m.sel = m.items.size() - 1;
        f.press(:start);
        f.press(:start);
        Test.assertEqualMessage(f.phase(), Tracker.ENDED, "ended here");
        Test.assertEqualMessage(f.joined.size(), 0, "no end said below the top");
        Phone.reset();
        return true;
    }

    // A spoken cue said between the minute's checkpoints is kept at once, so a crash right after it
    // and a resume from what was kept say it not again (#54; Codex's second round on #284).
    (:test, :premium)
    function aCrashAfterASpokenCueSaysItNotAgain(logger as Logger) as Boolean {
        Phone.reset();
        Sounds.setting = Sounds.ON;
        Phone.take({"t" => "hello", "v" => 1, "ahead" => true});
        var f = ResumeTest.flow() as UnitsFlow;
        ResumeTest.input(f).alt = 1100.0;
        f.press(:start);
        FlowTest.choose(f, :atHead);
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), 1, "the first grade at the start");
        // 75 m along: the Gully exit, at 100, is 30 m of path ahead; within the minute of the last keep.
        f.feed.tracker.d = 75.0;
        f.tick(1000);
        Test.assertEqualMessage(f.said.size(), 2, "the exit");
        Test.assertMessage(text(f.said[1]).find("exit") != null, "exit: " + text(f.said[1]));
        // The crash: the app gone; the next launch resumes what was kept.
        var g = ResumeTest.resumedFrom(f.feed.kept as Dictionary, ResumeTest.input(f).t + 60) as UnitsFlow;
        g.press(:start);
        var m = g.menu as FlowMenu;
        m.sel = m.indexOf(:continue);
        g.press(:start);
        Test.assertEqualMessage(g.phase(), Tracker.ASCENT, "going again");
        g.tick(1000);
        Test.assertEqualMessage(g.said.size(), 0, "nothing said again: " + (g.said.size() > 0 ? text(g.said[0]) : ""));
        Phone.reset();
        return true;
    }

    // End at the top says the end only: Resume on the summary, Continue, and a danger further on is
    // still said (the second review of #284).
    (:test)
    function endAtTheTopThenResumeSaysWhatIsLeft(logger as Logger) as Boolean {
        Phone.reset();
        Sounds.setting = Sounds.ON;
        Phone.take({"t" => "hello", "v" => 1, "ahead" => true});
        var f = FlowTest.ascentAt(100.0) as UnitsFlow;
        f.press(:start);
        FlowTest.choose(f, :end);
        FlowTest.choose(f, :endAt);
        f.press(:start);
        Test.assertEqualMessage(text(f.said[f.said.size() - 1]), "end", "the end at the top");
        FlowTest.choose(f, :resume);
        f.press(:start);
        FlowTest.choose(f, :continue);
        Test.assertEqualMessage(f.phase(), Tracker.ASCENT, "going again");
        // 5 m before the danger at 520 m.
        f.feed.tracker.d = 515.0;
        f.tick(1000);
        Test.assertMessage(text(f.said[f.said.size() - 1]).find("danger") != null, "the danger: " + text(f.said[f.said.size() - 1]));
        Phone.reset();
        return true;
    }
}
