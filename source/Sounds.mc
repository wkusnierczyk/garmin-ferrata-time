using Toybox.Application;
using Toybox.Attention;
using Toybox.Communications;
using Toybox.System;

import Toybox.Lang;

// The sound cues (#122; its mock-up, with the owner's picks of 2026-12-07): the moments of a
// climb the watch marks with a tone, a vibration or both, and the cue it sends the phone app (#80),
// which speaks a word for it. Two families of tones, custom notes the same on every watch (Garmin's
// own TONE_* differ by model and could pass for a lap or an alert): the prompts rise (they ask), the
// confirmations fall (done). The prompts keep a vibration, a double one, felt apart from Auto Pause's
// single buzz; Auto Pause vibrates only (it fires at every stop); a confirmation follows the
// climber's own press, so it is a short tone and no buzz.
//
// The Sounds setting (the sounds property; the settings menu's Sounds row, #320, and the phone's setting): On,
// every tone and cue; Prompts only, the prompts' (the head's offer, a landmark, NOT SAVED); Off, none.
// It never mutes a vibration, which is the watch's own setting. Do Not Disturb, the watch's own tones
// off (tonesOn) and a watch without a speaker (no playTone: the Venu 2 and 2S) silence only the
// watch: the phone decides by its own settings (owner, 2026-12-07). The phone gets a cue only while its app listens
// (Phone.listening); the watch plays its own tone too (the mock-up plays both).
module Sounds {

    // The moments, in the mock-up's order.
    enum {
        HEAD_OFFER, LANDMARK, NOT_SAVED, AUTO_PAUSED, AUTO_RESUMED, STARTED, FROM_HEAD, PAUSED, CONTINUED,
        CALIBRATED, ENDED, SAVED, DISCARDED
    }

    // Each moment's id on the wire, the phone app's (companion/android/.../protocol/Moment.kt, PR #238).
    const IDS = ["head_offer", "landmark", "not_saved", "auto_paused", "auto_resumed", "started", "from_head",
        "paused", "continued", "calibrated", "ended", "saved", "discarded"] as Array<String>;

    // The tones: Ask (up C7 E7 G7), Failed (down E6 B5), Done (down G7 C7), Done closing (G7 E7 C7) and
    // Done low (C7 G6), each note [Hz, ms], played one after the other.
    enum { NONE = -1, ASK, FAIL, DONE, DONE_LONG, DONE_LOW }
    const NOTES = [
        [[2093, 90], [2637, 90], [3136, 220]],
        [[1319, 150], [988, 330]],
        [[3136, 70], [2093, 140]],
        [[3136, 70], [2637, 70], [2093, 200]],
        [[2093, 70], [1568, 170]]
    ] as Array<Array<[Number, Number]> >;

    // Each moment's tone: Ask for the two prompts, Failed for NOT SAVED; none for Auto Pause, nor for a
    // pause or Continue by a press (frequent, and the menu is the answer); Done for a start, the
    // ferrata from the head and CALIBRATED; Done closing for the end (owner, 2026-12-07) and SAVED;
    // Done low for DISCARDED.
    const TONES = [ASK, ASK, FAIL, NONE, NONE, DONE, DONE, NONE, NONE, DONE, DONE_LONG, DONE_LONG, DONE_LOW]
        as Array<Number>;

    // The vibrations, [duty %, ms] in turn as VibeProfile takes them: the prompts' double (75 % 200 ms,
    // a gap, 200 ms), and the buzz the app had (50 % 300 ms) for NOT SAVED and Auto Pause.
    enum { NO_VIBE = -1, DOUBLE, BUZZ }
    const VIBES = [
        [[75, 200], [0, 120], [75, 200]],
        [[50, 300]]
    ] as Array<Array<[Number, Number]> >;
    const VIBE = [DOUBLE, DOUBLE, BUZZ, BUZZ, BUZZ, NO_VIBE, NO_VIBE, NO_VIBE, NO_VIBE, NO_VIBE, NO_VIBE, NO_VIBE,
        NO_VIBE] as Array<Number>;

    // The setting's values, as the phone's list has them.
    enum { ON, PROMPTS, OFF }
    const SOUNDS = "sounds";
    var setting as Number = ON;

    // Read as the app starts and when the settings change; a value out of the list leaves it On.
    function load() as Void {
        var v = Application.Properties.getValue(SOUNDS);
        setting = v instanceof Number && v >= ON && v <= OFF ? v : ON;
    }

    // The watch menu's choice, written to the property, so the phone shows it too.
    function keep(v as Number) as Void {
        setting = v;
        Application.Properties.setValue(SOUNDS, v);
    }

    // The prompts: they ask for an action, so they sound under Prompts only too.
    function prompt(m as Number) as Boolean {
        return m == HEAD_OFFER || m == LANDMARK || m == NOT_SAVED;
    }

    // Whether the setting lets the moment sound, on the watch or the phone.
    function allowed(m as Number, value as Number) as Boolean {
        return value == ON || (value == PROMPTS && prompt(m));
    }

    // Whether the watch plays the moment's tone: one it has, the setting allows, not in Do Not Disturb,
    // the watch's own tones on.
    function toneDue(m as Number, value as Number, dnd as Boolean, tonesOn as Boolean) as Boolean {
        return TONES[m] != NONE && allowed(m, value) && !dnd && tonesOn;
    }

    // Whether the phone app is sent the moment's cue: every moment has a word on the phone (owner,
    // 2026-12-07), sent while it listens and the setting allows. The watch's Do Not Disturb mutes the
    // watch's tones only; the phone decides by its own settings (owner, 2026-12-07). SAVED and
    // DISCARDED are sent whenever it listens: they end its listening (its Moment.endsClimb), so one
    // the setting silences goes as quiet (quiet), which the phone plays not.
    function cueDue(m as Number, value as Number, listening as Boolean) as Boolean {
        return listening && (endsClimb(m) || allowed(m, value));
    }

    // Whether a cue sent goes quiet: one the setting silences (SAVED or DISCARDED).
    function quiet(m as Number, value as Number) as Boolean {
        return !allowed(m, value);
    }

    // The moments after which the phone app stops listening.
    function endsClimb(m as Number) as Boolean {
        return m == SAVED || m == DISCARDED;
    }

    // The cue the phone app is sent, "quiet" => true when it is to play nothing; "joined" => true when a
    // spoken cue (#231, Spoken) follows it for the same moment, whose words the phone says in place of
    // its tone (231.5 A).
    function cue(m as Number, isQuiet as Boolean, joined as Boolean) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType> {
        var d = {"t" => "cue", "v" => 1, "id" => IDS[m]} as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>;
        if (isQuiet) { d["quiet"] = true; }
        if (joined) { d["joined"] = true; }
        return d;
    }

    // The moment on the watch and the phone: the vibration (the watch's vibration setting decides it),
    // the tone, the cue; joined when a spoken cue follows it (cue).
    function play(m as Number, joined as Boolean) as Void {
        var s = System.getDeviceSettings();
        var dnd = (s has :doNotDisturb) ? s.doNotDisturb : false;
        var v = VIBE[m];
        if (v != NO_VIBE && Attention has :vibrate) {
            var pattern = VIBES[v], profiles = [] as Array<Attention.VibeProfile>;
            for (var i = 0; i < pattern.size(); i++) {
                profiles.add(new Attention.VibeProfile(pattern[i][0], pattern[i][1]));
            }
            Attention.vibrate(profiles);
        }
        if (toneDue(m, setting, dnd, s.tonesOn) && Attention has :playTone && Attention has :ToneProfile) {
            var notes = NOTES[TONES[m]], profiles = [] as Array<Attention.ToneProfile>;
            for (var i = 0; i < notes.size(); i++) {
                profiles.add(new Attention.ToneProfile(notes[i][0], notes[i][1]));
            }
            Attention.playTone({:toneProfile => profiles});
        }
        if (cueDue(m, setting, Phone.listening)) { send(cue(m, quiet(m, setting), joined)); }
    }

    // The cue's transmit: not in the unit tests' build (test.jungle), whose runner hangs on a transmit
    // (#125); there the twin below sends nothing. A failed send is not retried: a late cue would be
    // wrong.
    (:phone)
    function send(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
        Communications.transmit(c, null, new Hello());
    }

    (:nophone)
    function send(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
    }
}
