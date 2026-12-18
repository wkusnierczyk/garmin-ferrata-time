import Toybox.Lang;
import Toybox.Test;

// Voice mode's answers (#232, Answers): the figures the watch works out at the climber's place, as its
// pages count them, and the words it shows, the same sentences the phone app says (its
// protocol/AnswerTest.kt checks these same figures give these same words). Premium's.
module AnswersTest {

    // Test.assertEqualMessage for a value that may be null.
    function eq(actual as Object?, want as Object, msg as String) as Void {
        Test.assertMessage(actual != null && actual.equals(want), msg + ": " + actual + ", not " + want);
    }


    function words(a as Dictionary<String, Object>) as String { return Answers.words(a)[1]; }

    function says(a as Dictionary<String, Object>, want as String) as Void {
        eq(words(a), want, "the words for " + a["q"]);
    }

    // The words for every figure, as the phone app says them.
    (:test)
    function theWordsAreThePhones(logger as Logger) as Boolean {
        says({"q" => "next", "kind" => "grade", "in" => 36, "grade" => 8, "len" => 151}, "In 40 metres: grade D to E, for 150 metres.");
        says({"q" => "next", "kind" => "grade", "in" => 36, "grade" => 8, "len" => 151, "k" => true}, "In 40 metres: grade K 4 to 5, for 150 metres.");
        says({"q" => "next", "kind" => "grade", "in" => 120, "grade" => 12, "len" => 30, "k" => true}, "In 120 metres: grade K 6 plus, for 30 metres.");
        says({"q" => "next", "kind" => "grade", "in" => 120, "grade" => 12, "len" => 30}, "In 120 metres: grade F to G, for 30 metres.");
        says({"q" => "next", "kind" => "exit", "in" => 120, "name" => "Obere Freiheit"}, "In 120 metres, the exit at Obere Freiheit.");
        says({"q" => "next", "kind" => "exit", "in" => 120}, "In 120 metres, an exit.");
        says({"q" => "next", "kind" => "rest", "in" => 31, "name" => "Meadow ledge, bench"}, "In 30 metres, a rest: Meadow ledge, bench.");
        says({"q" => "next", "kind" => "danger", "in" => 204, "name" => "Via Konst, extremely exposed"}, "In 200 metres, danger: Via Konst, extremely exposed.");
        says({"q" => "next", "kind" => "top", "in" => 3}, "In 10 metres, the top.");
        says({"q" => "next", "kind" => "head", "in" => 1234}, "In 1230 metres, the head of the ferrata.");
        says({"q" => "next", "kind" => "none"}, "Nothing ahead: you are at the top.");
        says({"q" => "time", "min" => 80, "at" => 705}, "About 1 hour 20 to the top at your pace. The top at 11:45.");
        says({"q" => "exit", "in" => 120, "min" => 9, "name" => "Obere Freiheit", "last" => true}, "The exit at Obere Freiheit: 120 metres, about 9 minutes. It is the last one.");
        says({"q" => "exit", "in" => 120, "min" => 1}, "The next exit: 120 metres, about 1 minute.");
        says({"q" => "exit", "none" => true, "min" => 125}, "No exit ahead. The only way off is the top: 2 hours 5.");
        says({"q" => "grade", "grade" => 7, "name" => "Bands", "then" => 5, "in" => 52}, "Grade D: Bands. Then grade C in 50 metres.");
        says({"q" => "grade", "grade" => 0, "name" => "Nase traverse", "then" => 3, "in" => 600}, "Walking: Nase traverse. Then grade B in 600 metres.");
        says({"q" => "grade", "grade" => 9, "name" => "Hammer", "k" => true}, "Grade K 5: Hammer.");
        says({"q" => "grade", "rest" => true, "name" => "Meadow ledge, bench"}, "A rest: Meadow ledge, bench.");
        says({"q" => "grade", "approach" => true, "in" => 2400}, "The approach: 2400 metres to the head.");
        says({"q" => "where", "name" => "Ladders", "sec" => 5, "of" => 14, "alt" => 2307, "pct" => 44}, "Ladders, section 5 of 14. 2,307 metres, 44 percent of the way.");
        says({"q" => "where", "approach" => true, "in" => 400, "alt" => 1950}, "On the approach, 400 metres to the head. 1,950 metres.");
        says({"q" => "ride", "none" => true}, "No ride down is known for this route.");
        says({"q" => "ride", "ride" => "cable", "dep" => 1050, "at" => 940, "spare" => 110}, "The last cable car leaves at 17:30. You'd be there at 15:40: 1 hour 50 to spare.");
        says({"q" => "ride", "ride" => "bus", "dep" => 1050, "at" => 1070, "spare" => -20}, "The last bus leaves at 17:30. You'd be there at 17:50: 20 minutes late.");
        says({"q" => "ride", "ride" => "car", "at" => 940}, "No last departure: you go down by car. You'd be at the car at 15:40.");
        says({"q" => "ride", "ride" => "cable", "at" => 940}, "No last cable car today. You'd be there at 15:40.");
        says({"q" => "ride", "ride" => "bus", "at" => 940}, "No last bus today. You'd be there at 15:40.");
        says({"q" => "battery", "watch" => 64, "hours" => 9, "phone" => 58}, "Watch 64 percent, about 9 hours at this rate. Phone 58 percent.");
        says({"q" => "battery", "watch" => 5, "hours" => 0}, "Watch 5 percent, under an hour at this rate.");
        says({"q" => "battery", "watch" => 64, "hours" => 1}, "Watch 64 percent, about 1 hour at this rate.");
        says({"q" => "battery", "phone" => 58}, "Phone 58 percent.");
        says({"q" => "battery"}, "No battery reading yet.");
        var on = Answers.words({"q" => "aheadOn"});
        eq(on[0], "SAY WHAT'S AHEAD", "a command's title");
        eq(on[1], "Say what's ahead: on.", "on");
        eq(words({"q" => "aheadOff"}), "Say what's ahead: off.", "off");
        eq(Answers.words({"q" => "time", "min" => 1, "at" => 0})[0], "TIME LEFT", "a question's title");
        return true;
    }

    // Durations, clock times and thousands as the words have them.
    (:test)
    function theFiguresInWords(logger as Logger) as Boolean {
        eq(Answers.dur(0), "1 minute", "never below a minute");
        eq(Answers.dur(25), "25 minutes", "minutes");
        eq(Answers.dur(60), "1 hour", "an hour");
        eq(Answers.dur(125), "2 hours 5", "hours and minutes");
        eq(Answers.clock(65), "01:05", "a clock time");
        eq(Answers.clock(1440 + 30), "00:30", "past midnight");
        eq(Answers.thousands(5), "5", "a small number");
        eq(Answers.thousands(1005), "1,005", "a comma");
        eq(Answers.thousands(12000), "12,000", "zeros kept");
        eq(Answers.tens(4), 10, "never below ten metres");
        eq(Answers.tens(155), 160, "to the nearest ten");
        eq(Answers.ofDay(1500.5), 60, "a minute of the day");
        return true;
    }

    // On the Daubenhorn's ferrata, from the meadow ledge's bench (720 m along, a rest): next the
    // Ladders' grade B/C in 40 m of path; the exit at the Obere Freiheit, the last; where; and the
    // grade, a rest. Past the exit, none: the top is the only way off. At the top, nothing ahead.
    // The guidebook's pace (1.0), the climb started at 08:00 (GradesTest.at).
    (:test)
    function theAnswersOnTheDaubenhorn(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn();
        Climb.use(r, :ferrata);
        Numbers.toHead = null;
        var st = GradesTest.at(720.0, 1.0);
        var a = Answers.figures("next", st, r, false) as Dictionary<String, Object>;
        eq(a["t"], "answer", "an answer");
        eq(a["q"], "next", "to next");
        Test.assertMessage(a["row"] == null, "asked by voice");
        eq(words(a), "In 40 metres: grade B to C, for 90 metres.", "next");
        a = Answers.figures("exit", st, r, true) as Dictionary<String, Object>;
        eq(a["row"], true, "asked by a row");
        eq(a["name"], "Obere Freiheit", "the exit's name");
        eq(a["in"], 131, "the path to it");
        eq(a["last"], true, "the last exit");
        eq(words(Answers.figures("where", st, r, false) as Dictionary<String, Object>),
            "Meadow ledge, bench, section 4 of 14. 2,210 metres, 40 percent of the way.", "where");
        eq(words(Answers.figures("grade", st, r, false) as Dictionary<String, Object>), "A rest: Meadow ledge, bench.", "a rest");
        // The altitude as the pages show it, to 10 m (Widgets.altitudeValue; the review of PR #306):
        // 2,212 m at 730 m along, shown 2,210.
        eq((Answers.figures("where", GradesTest.at(730.0, 1.0), r, false) as Dictionary<String, Object>)["alt"] as Object?, 2210, "the altitude rounded as the pages round it");
        st = GradesTest.at(770.0, 1.0);
        eq(words(Answers.figures("grade", st, r, false) as Dictionary<String, Object>),
            "Grade B to C: Ladders. Then grade C to D in 60 metres.", "the Ladders");
        st = GradesTest.at(1000.0, 1.0);
        a = Answers.figures("exit", st, r, false) as Dictionary<String, Object>;
        eq(a["none"], true, "no exit past the last");
        Test.assertMessage(words(a).find("No exit ahead. The only way off is the top: ") == 0, words(a));
        // In the Bands (grade D), the Hammer's grade C next, for the run of three sections of C.
        eq(words(Answers.figures("next", st, r, false) as Dictionary<String, Object>),
            "In 90 metres: grade C, for 460 metres.", "the next grade's run");
        st = GradesTest.at(1545.0, 1.0);
        eq(words(Answers.figures("next", st, r, false) as Dictionary<String, Object>), "Nothing ahead: you are at the top.", "at the top");
        Test.assertMessage(Answers.figures("aheadOn", st, r, false) == null, "a command has no figures");
        Test.assertMessage(Answers.figures("rain", st, r, false) == null, "nor an unknown question");
        return true;
    }

    // The time to the top at the climber's pace, as page 31 counts it, and the last ride down with
    // pages 22 and 23's margin; none without a destination (#83 gives the routes theirs).
    (:test)
    function theTimeAndTheLastRide(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn();
        Climb.use(r, :ferrata);
        Numbers.toHead = null;
        var st = GradesTest.at(720.0, 1.0);
        var w = words(Answers.figures("time", st, r, false) as Dictionary<String, Object>);
        Test.assertMessage(w.find("About 4 hours 17 to the top at your pace. The top at 13:") == 0, w);
        var dst = Numbers.destination;
        try {
            Numbers.useDestination(null);
            eq(words(Answers.figures("ride", st, r, false) as Dictionary<String, Object>),
                "No ride down is known for this route.", "no destination");
            Numbers.destination = [20.0, 900.0] as [Float, Float];
            var a = Answers.figures("ride", st, r, false) as Dictionary<String, Object>;
            eq(a["dep"], 900, "the last departure");
            eq(a["ride"], "cable", "a cable car");
            var spare = a["spare"] as Number, at = a["at"] as Number;
            Test.assertMessage(spare >= 70 && spare <= 71, "the margin, 15:00 less the arrival at about 13:50: " + spare);
            Test.assertMessage(at >= 829 && at <= 830, "the arrival: " + at);
        } finally {
            Numbers.destination = dst;
        }
        return true;
    }

    // The last ride by the routes' destinations (#83, PR #302), as pages 22 and 23 show it: the
    // Daubenhorn's cable car in season, its last departure the date's (18:00 on 1 July), and out of
    // season none, the arrival only; the Sulzfluh by the climber's own car, never a last departure. The
    // date picked as the pages pick it (Numbers.destinationFor), then held for the test.
    (:test)
    function theLastRideByTheRoutesDestinations(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn();
        Climb.use(r, :ferrata);
        Numbers.toHead = null;
        var st = GradesTest.at(720.0, 1.0);
        try {
            Numbers.useDestination(r);
            Numbers.destinationFor(Sun.jdn(2027, 7, 1));
            Numbers.lasts = null;
            var a = Answers.figures("ride", st, r, false) as Dictionary<String, Object>;
            eq(a["ride"] as Object?, "cable", "the Daubenhorn's cable car");
            eq(a["dep"] as Object?, 1080, "its last departure on 1 July, 18:00");
            var w = words(a);
            Test.assertMessage(w.find("The last cable car leaves at 18:00. You'd be there at 15:1") == 0, w);
            Numbers.useDestination(r);
            Numbers.destinationFor(Sun.jdn(2026, 12, 18));
            Numbers.lasts = null;
            a = Answers.figures("ride", st, r, false) as Dictionary<String, Object>;
            Test.assertMessage(a["dep"] == null, "none out of season");
            w = words(a);
            Test.assertMessage(w.find("No last cable car today. You'd be there at 15:1") == 0, w);
            var s = GradesTest.sulzfluh();
            Climb.use(s, :ferrata);
            Numbers.useDestination(s);
            a = Answers.figures("ride", GradesTest.at(0.0, 1.0), s, false) as Dictionary<String, Object>;
            eq(a["ride"] as Object?, "car", "the Sulzfluh by car");
            Test.assertMessage(a["dep"] == null, "no last departure by car");
            w = words(a);
            Test.assertMessage(w.find("No last departure: you go down by car. You'd be at the car at ") == 0, w);
        } finally {
            Numbers.useDestination(null);
            Climb.use(r, :ferrata);
        }
        return true;
    }

    // On the approach: next is the head, the grade and where say how far it is.
    (:test)
    function theAnswersOnTheApproach(logger as Logger) as Boolean {
        var r = GradesTest.daubenhorn();
        Climb.use(r, :approach);
        Numbers.toHead = null;
        var st = GradesTest.at(0.0, 1.0);
        var a = Answers.figures("next", st, r, false) as Dictionary<String, Object>;
        eq(a["kind"], "head", "the head");
        eq(a["in"], Climb.totalD(), "the approach's length");
        eq((Answers.figures("grade", st, r, false) as Dictionary<String, Object>)["approach"], true, "the grade: the approach");
        eq((Answers.figures("where", st, r, false) as Dictionary<String, Object>)["approach"], true, "where: the approach");
        Climb.use(r, :ferrata);
        return true;
    }
}
