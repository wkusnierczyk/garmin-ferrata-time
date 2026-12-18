import Toybox.Lang;
import Toybox.Test;

// Page 20's time per grade counted by the tracker (#171; design/page-20.md): each reading's active time
// to the grade of the section the place was in, a rest's and the approach's in none, pauses (an auto
// pause too) in none; kept through a resume (#54), written to the activity (#53), read by the page
// (Numbers.timeIn), and in Ferrata Demo the tiring climber's own.
module GradeTimeTest {

    // B (10 guidebook minutes), a rest (5), C (20), B (10): 100 m each, 50 m up, the head at 1000 m.
    function route() as Route {
        return GradesTest.graded([[3, 10], [-1, 5], [5, 20], [3, 10]] as Array<Array<Number> >);
    }

    // The watch's altitude at guidebook minute m, at the guidebook's pace: true, so the place follows.
    function altAt(m as Float) as Float {
        return 1000.0 + Climb.netAtDistance(Climb.distanceAtMinute(m));
    }

    function reading(s as Number) as Reading {
        return new Reading(altAt(s / 60.0), null, null, s);
    }

    // The section the place is in, as the pages have it current (Climb.State.placed).
    function sectionOf(d as Float) as Number {
        for (var i = 0; i < Climb.count(); i++) { if (d < Climb.dAt(i + 1)) { return i; } }
        return Climb.count() - 1;
    }

    function sum(a as Array<Number>) as Number {
        var s = 0;
        for (var g = 0; g < a.size(); g++) { s += a[g]; }
        return s;
    }

    function near(a as Number, b as Number, e as Number) as Boolean {
        return a - b <= e && b - a <= e;
    }

    // Readings every 30 s from second s0 to s1 (both in), at the guidebook's pace; each reading's time
    // added to want, by the grade of the place before it (a rest's to none), and to rest on a rest.
    // Returns the rests' seconds.
    function climb(t as Tracker, s0 as Number, s1 as Number, want as Array<Number>) as Number {
        var rest = 0;
        for (var s = s0; s <= s1; s += 30) {
            var g = Climb.GRADE[sectionOf(t.d)], dt = s - t.lastT;
            if (g >= 0) { want[g] += dt; } else { rest += dt; }
            t.update(reading(s));
        }
        return rest;
    }

    // Through the climb, each reading's time goes to the grade of the section the place was in: B's
    // two sections together, C's, none to the rest; the rows and the rest's time add up to the
    // ferrata's active time, page 16's stopwatch. At the guidebook's pace about 20 minutes in B and
    // 20 in C, to a reading at each boundary.
    (:premium, :test)
    function eachReadingCountsInTheGradeOfThePlace(logger as Logger) as Boolean {
        var t = new Tracker(route()), want = Tracker.noGrades();
        t.start(:head, reading(0));
        var rest = climb(t, 30, 47 * 60, want);
        Test.assertEqualMessage(t.gradeS.toString(), want.toString(), "each reading to the place's grade");
        Test.assertEqualMessage(sum(t.gradeS) + rest, t.activeS - t.partActiveS, "the rows and the rest: the active time");
        Test.assertMessage(near(t.gradeS[3], 1320, 60), "B, its 20 minutes and the 2 at the top: " + t.gradeS[3]);
        Test.assertMessage(near(t.gradeS[5], 1200, 60), "C, 20 minutes: " + t.gradeS[5]);
        Test.assertMessage(near(rest, 300, 60), "the rest's 5 minutes in none: " + rest);
        Test.assertEqualMessage(sum(t.gradeS), t.gradeS[3] + t.gradeS[5], "no other grade");
        return true;
    }

    // A pause counts in no grade, nor does an auto pause (#208), whose time is not the activity's: the
    // count grows by the active time only, the place's grade's, the time standing before the stop is
    // seen included (the timer is not paused back in time).
    (:premium, :test)
    function pausesCountInNone(logger as Logger) as Boolean {
        var t = new Tracker(route()), want = Tracker.noGrades();
        t.start(:head, reading(0));
        climb(t, 30, 25 * 60, want);
        var before = t.gradeS[5], active = t.activeS;
        Test.assertEqualMessage(Climb.GRADE[sectionOf(t.d)], 5, "in C");
        t.pause(reading(25 * 60 + 30));
        var a = altAt(25.5);
        for (var s = 26 * 60; s <= 46 * 60; s += 30) { t.update(new Reading(a, null, null, s)); }
        t.resume(new Reading(a, null, null, 46 * 60 + 30));
        Test.assertEqualMessage(t.gradeS[5] - before, t.activeS - active, "the pause in none: only the time before it");
        Test.assertEqualMessage(t.gradeS[5] - before, 30, "the half minute to the pause");
        // Auto Pause on, standing still in C: paused once the stop is seen, 2 minutes in.
        t.autoPause = true;
        before = t.gradeS[5];
        active = t.activeS;
        for (var s = 47 * 60; s <= 67 * 60; s += 10) { t.update(new Reading(a, null, null, s)); }
        Test.assertMessage(t.autoPaused, "auto-paused");
        Test.assertEqualMessage(t.gradeS[5] - before, t.activeS - active, "the auto pause in none: the active time only");
        Test.assertMessage(t.autoS > 900, "most of it auto-paused: " + t.autoS);
        Test.assertMessage(t.gradeS[5] - before < 300, "C: the minutes before it was seen, " + (t.gradeS[5] - before));
        return true;
    }

    // The approach counts in no grade (page 20 shows the ferrata's, none started, #90); the ferrata from
    // the head, its first section's grade while the place holds there (no altitude, so time does not
    // move it either; the time is active all the same).
    (:premium, :test)
    function theApproachCountsInNone(logger as Logger) as Boolean {
        var t = new Tracker(RouteTest.demo());
        t.start(:approachPoint, new Reading(1270.0, null, null, 0));
        for (var s = 60; s <= 600; s += 60) { t.update(new Reading(1270.0 + s / 60, null, null, s)); }
        Test.assertEqualMessage(t.activeS, 600, "ten minutes on the approach");
        Test.assertEqualMessage(sum(t.gradeS), 0, "none counted");
        t.startAscent(new Reading(1290.0, null, null, 660));
        Test.assertEqualMessage(sum(t.gradeS), 0, "none at the head: the minute to it was the approach's");
        for (var s = 720; s <= 1260; s += 60) { t.update(new Reading(null, null, null, s)); }
        var g = Climb.GRADE[0];
        Test.assertMessage(g >= 0 && g <= 12, "the demo's first section is graded: " + g);
        Test.assertEqualMessage(t.gradeS[g], 600, "ten minutes in the first section's grade");
        Test.assertEqualMessage(sum(t.gradeS), 600, "and in no other");
        return true;
    }

    // Kept through a resume (#54): the totals restored exactly, and counting on from them. A climb kept
    // before them resumes with none, and one with them out of range (not 13, a negative, not a whole
    // number, more than the ferrata's active time in all, a sum that would wrap a 32-bit Number past
    // it) with none either: the climb kept, the count starting again from the resume.
    (:premium, :test)
    function keptThroughAResume(logger as Logger) as Boolean {
        var r = route(), t = new Tracker(r), want = Tracker.noGrades();
        t.start(:head, reading(0));
        climb(t, 30, 25 * 60, want);
        var k = t.toDict(), kept = t.gradeS.toString(), b = t.gradeS[3], c = t.gradeS[5];
        var u = Tracker.fromDict(r, new Kept(k)) as Tracker;
        Test.assertEqualMessage(u.gradeS.toString(), kept, "restored");
        u.resume(reading(25 * 60 + 30));
        u.update(reading(26 * 60));
        Test.assertEqualMessage(u.gradeS[5], c + 30, "counting on in C");
        Test.assertEqualMessage(u.gradeS[3], b, "B as it was");
        var bad = [null, [1, 2, 3], [0, 0, 0, -1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            [0, 0, 0, 1.5, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, t.activeS + 1, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            [0, 0, 0, 2147483647, 0, 1, 0, 0, 0, 0, 0, 0, 0]] as Array;
        for (var i = 0; i < bad.size(); i++) {
            var x = bad[i];
            if (x == null) { k.remove("grades"); } else { k["grades"] = x as Object; }
            var v = Tracker.fromDict(r, new Kept(k));
            Test.assertMessage(v != null, "the climb kept, case " + i);
            Test.assertEqualMessage((v as Tracker).gradeS.toString(), Tracker.noGrades().toString(), "none, case " + i);
        }
        return true;
    }

    // Page 20 reads the tracker's count (the view's fromTracker): its seconds in minutes, h:mm; on the
    // approach none, the ferrata not started.
    (:premium, :test)
    function thePageReadsTheCount(logger as Logger) as Boolean {
        var t = new Tracker(route()), want = Tracker.noGrades();
        t.start(:head, reading(0));
        climb(t, 30, 25 * 60, want);
        Numbers.fromTracker(t, 1.0);
        var m = Numbers.timeIn(t.state());
        for (var g = 0; g < 13; g++) { Test.assertEqualMessage(m[g], t.gradeS[g] / 60.0, "grade " + g); }
        var st = Climb.State.placed(0.0, 0.0, 0.0, 1.0, 480.0, 25);
        st.toHead = [100.0, 10.0] as [Float, Float];
        Test.assertEqualMessage(Numbers.timeIn(st)[3], 0.0, "on the approach, none");
        return true;
    }

    // Written to the activity (#53): the session's grade_time, an array of 13, each grade's seconds,
    // as the tracker counted them at the save; a whole number of seconds a slot, at most a UINT16's.
    // Premium's (Lite records nothing, #295).
    (:test, :premium)
    function writtenToTheActivity(logger as Logger) as Boolean {
        var f = RecorderTest.feed();
        f.start(:head);
        for (var k = 1; k <= 10; k++) {
            f.set.t += 60;
            f.tick();
        }
        f.end(-1);
        var counted = f.tracker.gradeS.toString();
        Test.assertMessage(sum(f.tracker.gradeS) > 0, "counted: " + counted);
        f.save();
        var v = RecorderTest.value(f, Recorder.F_GRADE_TIME) as Array<Number>;
        Test.assertEqualMessage(v.toString(), counted, "the session's grade_time");
        var s = new FakeSession(), rec = new Recorder(s), t = new Tracker(route());
        t.gradeS[5] = 70000;
        rec.save(t);
        var w = (s.made[Recorder.F_GRADE_TIME] as FitField).value as Array<Number>;
        Test.assertEqualMessage(w.size(), 13, "a slot a grade");
        Test.assertEqualMessage(w[5], Recorder.MAX16, "clamped to a UINT16");
        return true;
    }

    // Ferrata Demo (DemoInput): its tiring climber's own time, counted from the demo's clock as on the
    // watch, its stops in it. Halfway up the ferrata: the rows and the rest stretches add up to the
    // active time; only the grades of the sections reached have time, the first section's among them;
    // and the grades together have at least the guidebook's minutes done in them, the climber being
    // slower than the guidebook (#196), to a minute (the readings at the boundaries).
    (:test, :premium)
    function theDemoCountsItsClimber(logger as Logger) as Boolean {
        var f = new RecFeed(RouteTest.demo(), true);
        f.start(:head);
        var rest = 0;
        for (var k = 0; k < 480; k++) {
            var before = f.tracker.lastT, g = Climb.GRADE[sectionOf(f.tracker.d)];
            f.tick();
            if (g < 0) { rest += f.tracker.lastT - before; }
        }
        var t = f.tracker, st = t.state(), guide = Numbers.spent(st), reached = Tracker.noGrades();
        for (var i = 0; i <= st.cur; i++) { if (Climb.GRADE[i] >= 0) { reached[Climb.GRADE[i]] = 1; } }
        Test.assertMessage(st.cur > 2, "a few sections in: " + st.cur);
        Test.assertEqualMessage(sum(t.gradeS) + rest, t.activeS - t.partActiveS, "the rows and the rests: the active time");
        var counted = 0.0, done = 0.0;
        for (var g = 0; g < 13; g++) {
            Test.assertMessage(t.gradeS[g] == 0 || reached[g] == 1, "grade " + g + " not reached, yet " + t.gradeS[g] + " s");
            counted += t.gradeS[g] / 60.0;
            done += guide[g] / st.pace;
        }
        Test.assertMessage(t.gradeS[Climb.GRADE[0]] > 0, "the first section's grade");
        Test.assertMessage(counted >= done - 1.0, "counted " + counted + " min, the guidebook's " + done);
        logger.debug("the demo, section " + st.cur + ": " + t.gradeS + " s, rests " + rest + " s, the guidebook's " + done + " min");
        f.stop();
        return true;
    }
}
