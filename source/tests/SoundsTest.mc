import Toybox.Lang;
import Toybox.Test;

// The sound cues (#122; its mock-up, with the owner's picks of 2026-12-07): which moments
// sound under each value of the Sounds setting, each moment's tone and vibration, the cue ids on the
// wire, a cue only while the phone app listens, where in the flow each moment comes, and the pause
// menu's SOUNDS. The tone, the vibration and the transmit themselves cannot be measured: the test flow
// (UnitsFlow) counts the moments instead.
module SoundsTest {

    const ALL = [Sounds.HEAD_OFFER, Sounds.LANDMARK, Sounds.NOT_SAVED, Sounds.AUTO_PAUSED, Sounds.AUTO_RESUMED,
        Sounds.STARTED, Sounds.FROM_HEAD, Sounds.PAUSED, Sounds.CONTINUED, Sounds.CALIBRATED, Sounds.ENDED,
        Sounds.SAVED, Sounds.DISCARDED] as Array<Number>;

    function cues(f as FlowMenus) as Array<Number> { return (f as UnitsFlow).cues; }

    // The moments allowed under a value, as a string of 0 and 1 in the order of ALL.
    function allowedUnder(value as Number) as String {
        var s = "";
        for (var i = 0; i < ALL.size(); i++) { s += Sounds.allowed(ALL[i], value) ? "1" : "0"; }
        return s;
    }

    // On: every moment; Prompts only: the head's offer, a landmark and NOT SAVED; Off: none.
    (:test)
    function whichMomentsSoundUnderEachValue(logger as Logger) as Boolean {
        Test.assertEqualMessage(ALL.size(), 13, "13 moments");
        Test.assertEqualMessage(Sounds.ON, 0, "On is the list's 0");
        Test.assertEqualMessage(Sounds.PROMPTS, 1, "Prompts only its 1");
        Test.assertEqualMessage(Sounds.OFF, 2, "Off its 2");
        Test.assertEqualMessage(allowedUnder(Sounds.ON), "1111111111111", "On: every moment");
        Test.assertEqualMessage(allowedUnder(Sounds.PROMPTS), "1110000000000", "Prompts only: the prompts");
        Test.assertEqualMessage(allowedUnder(Sounds.OFF), "0000000000000", "Off: none");
        return true;
    }

    // The tones (the mock-up's, ended Done closing by the owner's pick): Ask for the two prompts, Failed
    // for NOT SAVED, none for Auto Pause and for a pause or Continue by a press, Done for a start, the
    // ferrata from the head and CALIBRATED, Done closing for the end and SAVED, Done low for DISCARDED.
    (:test)
    function theTonePerMoment(logger as Logger) as Boolean {
        var want = [Sounds.ASK, Sounds.ASK, Sounds.FAIL, Sounds.NONE, Sounds.NONE, Sounds.DONE, Sounds.DONE,
            Sounds.NONE, Sounds.NONE, Sounds.DONE, Sounds.DONE_LONG, Sounds.DONE_LONG, Sounds.DONE_LOW] as Array<Number>;
        for (var i = 0; i < ALL.size(); i++) {
            Test.assertEqualMessage(Sounds.TONES[ALL[i]], want[i], Sounds.IDS[ALL[i]] + "'s tone");
        }
        Test.assertEqualMessage(Sounds.NOTES[Sounds.ASK].toString(), [[2093, 90], [2637, 90], [3136, 220]].toString(), "Ask: up C7 E7 G7");
        Test.assertEqualMessage(Sounds.NOTES[Sounds.FAIL].toString(), [[1319, 150], [988, 330]].toString(), "Failed: down E6 B5");
        Test.assertEqualMessage(Sounds.NOTES[Sounds.DONE].toString(), [[3136, 70], [2093, 140]].toString(), "Done: down G7 C7");
        Test.assertEqualMessage(Sounds.NOTES[Sounds.DONE_LONG].toString(), [[3136, 70], [2637, 70], [2093, 200]].toString(), "Done closing: G7 E7 C7");
        Test.assertEqualMessage(Sounds.NOTES[Sounds.DONE_LOW].toString(), [[2093, 70], [1568, 170]].toString(), "Done low: C7 G6");
        return true;
    }

    // The vibrations, whatever the setting: the prompts' double, the buzz for NOT SAVED and Auto Pause,
    // none for a confirmation.
    (:test)
    function theVibrationPerMoment(logger as Logger) as Boolean {
        var want = [Sounds.DOUBLE, Sounds.DOUBLE, Sounds.BUZZ, Sounds.BUZZ, Sounds.BUZZ, Sounds.NO_VIBE,
            Sounds.NO_VIBE, Sounds.NO_VIBE, Sounds.NO_VIBE, Sounds.NO_VIBE, Sounds.NO_VIBE, Sounds.NO_VIBE,
            Sounds.NO_VIBE] as Array<Number>;
        for (var i = 0; i < ALL.size(); i++) {
            Test.assertEqualMessage(Sounds.VIBE[ALL[i]], want[i], Sounds.IDS[ALL[i]] + "'s vibration");
        }
        Test.assertEqualMessage(Sounds.VIBES[Sounds.DOUBLE].toString(), [[75, 200], [0, 120], [75, 200]].toString(), "double");
        Test.assertEqualMessage(Sounds.VIBES[Sounds.BUZZ].toString(), [[50, 300]].toString(), "the buzz as before");
        return true;
    }

    // The watch's tone: a moment with one, allowed by the setting, not in Do Not Disturb, the watch's
    // own tones on.
    (:test)
    function whenTheWatchPlaysItsTone(logger as Logger) as Boolean {
        Test.assertMessage(Sounds.toneDue(Sounds.STARTED, Sounds.ON, false, true), "a start, On");
        Test.assertMessage(!Sounds.toneDue(Sounds.STARTED, Sounds.PROMPTS, false, true), "a start, Prompts only: none");
        Test.assertMessage(Sounds.toneDue(Sounds.HEAD_OFFER, Sounds.PROMPTS, false, true), "the head's offer, Prompts only");
        Test.assertMessage(!Sounds.toneDue(Sounds.HEAD_OFFER, Sounds.OFF, false, true), "Off: none");
        Test.assertMessage(!Sounds.toneDue(Sounds.HEAD_OFFER, Sounds.ON, true, true), "Do Not Disturb: none");
        Test.assertMessage(!Sounds.toneDue(Sounds.HEAD_OFFER, Sounds.ON, false, false), "the watch's tones off: none");
        Test.assertMessage(!Sounds.toneDue(Sounds.AUTO_PAUSED, Sounds.ON, false, true), "Auto Pause: no tone");
        Test.assertMessage(!Sounds.toneDue(Sounds.PAUSED, Sounds.ON, false, true), "a pause: no tone");
        return true;
    }

    // The ids on the wire, the phone app's (PR #238), and the cue's message.
    (:test)
    function theCueIds(logger as Logger) as Boolean {
        var want = ["head_offer", "landmark", "not_saved", "auto_paused", "auto_resumed", "started", "from_head",
            "paused", "continued", "calibrated", "ended", "saved", "discarded"] as Array<String>;
        for (var i = 0; i < ALL.size(); i++) {
            Test.assertEqualMessage(Sounds.IDS[ALL[i]], want[i], "moment " + i);
        }
        var c = Sounds.cue(Sounds.FROM_HEAD, false, false);
        Test.assertEqualMessage(c.size(), 3, "t, v and id");
        Test.assertMessage("cue".equals(c["t"] as Object?), "t");
        Test.assertMessage((c["v"] as Number) == 1, "v");
        Test.assertMessage("from_head".equals(c["id"] as Object?), "id");
        c = Sounds.cue(Sounds.SAVED, true, false);
        Test.assertEqualMessage(c.size(), 4, "a quiet one: and quiet");
        Test.assertMessage((c["quiet"] as Boolean) == true, "quiet");
        c = Sounds.cue(Sounds.FROM_HEAD, false, true);
        Test.assertEqualMessage(c.size(), 4, "with a spoken cue after it (#231): and joined");
        Test.assertMessage((c["joined"] as Boolean) == true, "joined");
        return true;
    }

    // A cue only while the phone app listens, for every moment the setting allows (the phone speaks a
    // word for each of the 13); the watch's Do Not Disturb and its own tones do not matter to it (owner,
    // 2026-12-07: the phone decides by its own settings). SAVED and DISCARDED, which end the phone's
    // listening, are sent whenever it listens, quiet when the setting silences them (the review of
    // PR #239).
    (:test)
    function aCueOnlyWhileThePhoneListens(logger as Logger) as Boolean {
        for (var i = 0; i < ALL.size(); i++) {
            var m = ALL[i], id = Sounds.IDS[m], ends = m == Sounds.SAVED || m == Sounds.DISCARDED;
            Test.assertEqualMessage(Sounds.endsClimb(m), ends, id + ": ends the phone's listening");
            Test.assertMessage(Sounds.cueDue(m, Sounds.ON, true), id + ": sent, On, listening");
            Test.assertMessage(!Sounds.quiet(m, Sounds.ON), id + ": On: not quiet");
            Test.assertMessage(!Sounds.cueDue(m, Sounds.ON, false), id + ": not while the phone does not listen");
            Test.assertEqualMessage(Sounds.cueDue(m, Sounds.OFF, true), ends, id + ": Off, only the end's");
            Test.assertEqualMessage(Sounds.quiet(m, Sounds.OFF), true, id + ": Off: quiet if sent");
            Test.assertEqualMessage(Sounds.cueDue(m, Sounds.PROMPTS, true), Sounds.prompt(m) || ends, id + ": Prompts only");
            Test.assertEqualMessage(Sounds.quiet(m, Sounds.PROMPTS), !Sounds.prompt(m), id + ": Prompts only: quiet unless a prompt");
        }
        // Do Not Disturb mutes the watch's tone only: the cue's decision does not take it.
        Test.assertMessage(!Sounds.toneDue(Sounds.SAVED, Sounds.ON, true, true) && Sounds.cueDue(Sounds.SAVED, Sounds.ON, true)
            && !Sounds.quiet(Sounds.SAVED, Sounds.ON), "Do Not Disturb: no tone on the watch, the cue sent, not quiet");
        Phone.reset();
        Test.assertMessage(!Phone.listening, "the phone not listening at first");
        Phone.take({"t" => "hello", "v" => 1});
        Test.assertMessage(Sounds.cueDue(Sounds.SAVED, Sounds.ON, Phone.listening), "after its hello");
        Phone.take({"t" => "bye", "v" => 1});
        Test.assertMessage(!Sounds.cueDue(Sounds.SAVED, Sounds.ON, Phone.listening), "none after its bye");
        Phone.reset();
        return true;
    }

    // ---------------------------------------------------------------- where each comes in the flow

    // Started from the Start menu, paused by a press, continued, paused by Back; the menu reopened on
    // a paused climb makes none; ended, then saved.
    (:test)
    function aClimbsMoments(logger as Logger) as Boolean {
        var f = FlowTest.flow();
        f.press(:start);
        FlowTest.choose(f, :atHead);
        Test.assertMessage(FlowTest.same(cues(f), [Sounds.STARTED] as Array<Number>), "started: " + cues(f));
        f.press(:start);
        FlowTest.choose(f, :continue);
        f.press(:back);
        f.press(:back);
        f.press(:start);
        Test.assertMessage(FlowTest.same(cues(f), [Sounds.STARTED, Sounds.PAUSED, Sounds.CONTINUED, Sounds.PAUSED] as Array<Number>),
            "paused, continued, paused; none for the menu reopened: " + cues(f));
        FlowTest.choose(f, :end);
        FlowTest.choose(f, :endAt);
        f.press(:start);
        Test.assertEqualMessage(f.phase(), Tracker.ENDED, "ended");
        // Lite's Save is inert (#295): there the climb is discarded.
        if (Edition.isPremium()) {
            FlowTest.choose(f, :save);
        } else {
            FlowTest.choose(f, :discard);
            FlowTest.choose(f, :yes);
        }
        Test.assertMessage(FlowTest.same(cues(f), [Sounds.STARTED, Sounds.PAUSED, Sounds.CONTINUED, Sounds.PAUSED, Sounds.ENDED,
            Edition.isPremium() ? Sounds.SAVED : Sounds.DISCARDED] as Array<Number>), "ended, saved or discarded: " + cues(f));
        Test.assertEqualMessage((f as UnitsFlow).buzzes, 0, "no buzz for any of them");
        return true;
    }

    // The head's offer, the ferrata from the head, a calibration to an altitude, the climb discarded.
    (:test)
    function theApproachsMoments(logger as Logger) as Boolean {
        var f = FlowTest.flow();
        f.feed.start(:approachPoint);
        Test.assertMessage(f.offerHead(), "offered");
        Test.assertMessage(FlowTest.same(cues(f), [Sounds.HEAD_OFFER] as Array<Number>), "the head's offer: " + cues(f));
        Test.assertEqualMessage((f as UnitsFlow).buzzes, 1, "with its vibration");
        FlowTest.choose(f, :startAscent);
        Test.assertMessage(FlowTest.same(cues(f), [Sounds.HEAD_OFFER, Sounds.FROM_HEAD] as Array<Number>), "from the head: " + cues(f));
        f.press(:start);
        FlowTest.choose(f, :calibrate);
        FlowTest.choose(f, :calAltitude);
        f.press(:start);
        Test.assertMessage(f.calibrated != null, "CALIBRATED");
        var c = cues(f);
        Test.assertEqualMessage(c[c.size() - 1], Sounds.CALIBRATED, "calibrated: " + c);
        f.press(:back);
        f.press(:start);
        FlowTest.choose(f, :discard);
        FlowTest.choose(f, :yes);
        c = cues(f);
        Test.assertEqualMessage(c[c.size() - 1], Sounds.DISCARDED, "discarded: " + c);
        return true;
    }

    // The GPS near a landmark: its cue, with the prompts' vibration.
    (:test)
    function theLandmarksPrompt(logger as Logger) as Boolean {
        var f = FlowTest.belowLedge();
        Test.assertMessage(f.nearLandmark(FlowTest.LEDGE), "prompted");
        Test.assertMessage(FlowTest.same(cues(f), [Sounds.LANDMARK] as Array<Number>), "the landmark: " + cues(f));
        Test.assertEqualMessage((f as UnitsFlow).buzzes, 1, "with its vibration");
        return true;
    }

    // ---------------------------------------------------------------- the pause menu's SOUNDS

    // The pause menu's Sounds opens SOUNDS, On, Prompts only or Off, on the one in use; Start on a row
    // sets it and returns to the pause menu, the climb still paused. In Ferrata Demo too.
    (:test)
    function soundsInThePauseMenu(logger as Logger) as Boolean {
        var was = Sounds.setting;
        Sounds.setting = Sounds.ON;
        try {
            var f = FlowTest.ascentAt(120.0);
            f.press(:start);
            FlowTest.choose(f, :soundsChoice);
            var m = f.menu as FlowMenu;
            Test.assertEqualMessage(m.id, :sounds, "SOUNDS");
            Test.assertMessage(FlowTest.rows(m, [:soundsOn, :soundsPrompts, :soundsOff]), "On, Prompts only, Off: " + FlowTest.ids(m));
            Test.assertEqualMessage(m.items[1].label, "Prompts only", "Prompts only");
            Test.assertEqualMessage(m.sel, 0, "On selected, the one in use");
            Test.assertMessage(FlowDraw.draw(PagesTest.draw(), f), "drawn");
            FlowTest.choose(f, :soundsPrompts);
            Test.assertEqualMessage(Sounds.setting, Sounds.PROMPTS, "Prompts only");
            Test.assertEqualMessage((f.menu as FlowMenu).id, :paused, "back to the pause menu");
            Test.assertEqualMessage(f.phase(), Tracker.PAUSED, "still paused");
            FlowTest.choose(f, :soundsChoice);
            Test.assertEqualMessage((f.menu as FlowMenu).sel, 1, "Prompts only selected");
            f.press(:back);
            Test.assertEqualMessage((f.menu as FlowMenu).id, :paused, "Back: the pause menu");
            Test.assertEqualMessage(Sounds.setting, Sounds.PROMPTS, "as it was");
            FlowTest.choose(f, :soundsChoice);
            FlowTest.choose(f, :soundsOff);
            Test.assertEqualMessage(Sounds.setting, Sounds.OFF, "Off");

            var d = new UnitsFlow(new TestFeed(RouteTest.demo(), true, false), false);
            d.feed.start(:head);
            d.press(:start);
            FlowTest.choose(d, :soundsChoice);
            Test.assertEqualMessage((d.menu as FlowMenu).sel, 2, "in the demo too, Off selected");
        } finally {
            Sounds.setting = was;
        }
        return true;
    }

    // The pause menu's Scale (owner, 2026-12-18, on #295: the grades show on many pages, so every edition
    // changes the scale during a climb, Lite without pages 20 and 21): SCALE, A to F or K1 to K6, on the
    // one in use; Start on a row sets it for every page and returns to the pause menu, the climb still
    // paused; Back leaves it as it was.
    (:test)
    function scaleInThePauseMenu(logger as Logger) as Boolean {
        var was = Widgets.kScale;
        Widgets.kScale = false;
        try {
            var f = FlowTest.ascentAt(120.0);
            f.press(:start);
            FlowTest.choose(f, :scaleChoice);
            var m = f.menu as FlowMenu;
            Test.assertEqualMessage(m.id, :gradeScale, "SCALE");
            Test.assertMessage(FlowTest.rows(m, [:scaleAf, :scaleK]), "A to F, K1 to K6: " + FlowTest.ids(m));
            Test.assertEqualMessage(m.sel, 0, "A to F selected, the one in use");
            Test.assertMessage(FlowDraw.draw(PagesTest.draw(), f), "drawn");
            FlowTest.choose(f, :scaleK);
            Test.assertMessage(Widgets.kScale, "K1 to K6");
            Test.assertEqualMessage((f.menu as FlowMenu).id, :paused, "back to the pause menu");
            Test.assertEqualMessage(f.phase(), Tracker.PAUSED, "still paused");
            FlowTest.choose(f, :scaleChoice);
            Test.assertEqualMessage((f.menu as FlowMenu).sel, 1, "K1 to K6 selected");
            f.press(:back);
            Test.assertEqualMessage((f.menu as FlowMenu).id, :paused, "Back: the pause menu");
            Test.assertMessage(Widgets.kScale, "as it was");
        } finally {
            Widgets.kScale = was;
        }
        return true;
    }
}
