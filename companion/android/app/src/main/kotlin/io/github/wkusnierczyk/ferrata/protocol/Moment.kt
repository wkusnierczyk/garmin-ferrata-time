package io.github.wkusnierczyk.ferrata.protocol

import io.github.wkusnierczyk.ferrata.audio.Tone

/**
 * The moments of a climb the watch sends the phone as cues (#122), in one place: their ids on the
 * wire (`{"t": "cue", "v": 1, "id": "<id>"}`), the words the phone speaks in Voice, and the tone it
 * plays in Sounds. **The ids are defined here** (and in `companion/android/README.md`'s table); they
 * are not the mock-up's internal names (`mocks/sound-cues` says `head`, `point`, `notsaved`,
 * `ascent`, ...), and #122's watch side sends these. The moments, words and tones are the mock-up's,
 * with the owner's picks of 2026-12-07.
 *
 * Which moments sound at all is the watch's: its Sounds setting (On, Prompts only, Off) decides
 * what it sends. The phone plays every cue it is sent.
 */
enum class Moment(
    val id: String,
    val kind: Kind,
    /** What the phone says in Voice: a fixed phrase per moment. */
    val words: String,
    /** What the phone plays in Sounds: the watch's tone for the moment, an octave lower (Tone). */
    val tone: Tone,
) {
    HEAD_OFFER("head_offer", Kind.PROMPT, "Ferrata head. Start the climb?", Tone.ASK),
    LANDMARK("landmark", Kind.PROMPT, "Landmark near. Calibrate?", Tone.ASK),
    NOT_SAVED("not_saved", Kind.PROMPT, "Not saved.", Tone.FAIL),
    AUTO_PAUSED("auto_paused", Kind.NOTICE, "Auto paused.", Tone.TICK),
    AUTO_RESUMED("auto_resumed", Kind.NOTICE, "Resumed.", Tone.TICK),
    STARTED("started", Kind.CONFIRMATION, "Climb started.", Tone.DONE),
    FROM_HEAD("from_head", Kind.CONFIRMATION, "Ferrata started.", Tone.DONE),
    PAUSED("paused", Kind.CONFIRMATION, "Paused.", Tone.TICK),
    CONTINUED("continued", Kind.CONFIRMATION, "Continued.", Tone.TICK),
    CALIBRATED("calibrated", Kind.CONFIRMATION, "Calibrated.", Tone.DONE),
    ENDED("ended", Kind.CONFIRMATION, "Ended.", Tone.DONE_CLOSING),
    SAVED("saved", Kind.CONFIRMATION, "Saved.", Tone.DONE_CLOSING),
    DISCARDED("discarded", Kind.CONFIRMATION, "Discarded.", Tone.DONE_LOW),
    ;

    /** #122's groups: a prompt asks for an action, a notice says the app acted on its own. */
    enum class Kind { PROMPT, NOTICE, CONFIRMATION }

    /** The climb is over: the phone stops listening after this one (80.3, manual). */
    val endsClimb: Boolean get() = this == SAVED || this == DISCARDED

    companion object {
        private val byId = entries.associateBy { it.id }

        /** The moment with this wire id, or null for one this version does not know. */
        fun fromId(id: String): Moment? = byId[id]
    }
}
