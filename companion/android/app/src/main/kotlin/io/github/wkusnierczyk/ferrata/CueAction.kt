package io.github.wkusnierczyk.ferrata

import io.github.wkusnierczyk.ferrata.protocol.Moment

/**
 * What [ListenService] does with a cue the watch sent: play it, or stay silent for the phone's own
 * settings (cues off, the volume at 0), or for the watch's (a quiet cue, #122: its Sounds setting
 * silenced it). A quiet cue is not shown on the last-cue card either: it was meant
 * to be silent, not missed.
 */
enum class CueAction(val outcome: String?) {
    PLAY(null),
    OFF_ON_PHONE("Silent: cues are off on this phone"),
    VOLUME_ZERO("Silent: the volume is at 0"),
    QUIET(null),
    /** Joined by a spoken cue (#231) in Sounds: its words follow, in place of its tone (231.5 A). */
    IN_WORDS("In words, with what's ahead"),
    ;

    /** Whether the cue is shown on the last-cue card. */
    val shown: Boolean get() = this != QUIET

    /** Whether listening stops at once: a climb's end not played (a played one stops once it has). */
    fun stopsNow(moment: Moment): Boolean = moment.endsClimb && this != PLAY

    companion object {
        fun of(quiet: Boolean, playOnPhone: Boolean, volume: Int, inWords: Boolean = false): CueAction = when {
            quiet -> QUIET
            !playOnPhone -> OFF_ON_PHONE
            volume == 0 -> VOLUME_ZERO
            inWords -> IN_WORDS
            else -> PLAY
        }

        /**
         * Whether a cue's tone gives way to the spoken cue that follows it for the same moment ([joined],
         * the watch's mark; 231.5 A): in Sounds, with Say what's ahead on. In Voice its words come first,
         * then the spoken cue's, as the mock-up says them ("Ferrata started. First: ...").
         */
        fun inWords(joined: Boolean, sayAhead: Boolean, style: CueStyle): Boolean =
            joined && sayAhead && style == CueStyle.SOUNDS

        /**
         * A spoken cue (#231): as a cue, quiet while Say what's ahead is off (a watch that has not had
         * the hello since it was turned off may still send one): neither played nor shown.
         */
        fun ahead(sayAhead: Boolean, playOnPhone: Boolean, volume: Int): CueAction = of(!sayAhead, playOnPhone, volume)
    }
}

/** The last-cue card's line for a cue played in [style] on [stream] at [volume] %; [test] for the test buttons. */
fun playedOutcome(style: CueStyle, stream: Stream, volume: Int, test: Boolean = false): String {
    val line = "played as ${style.label.lowercase()}, ${stream.label.lowercase()} at $volume %"
    return if (test) "Test: $line" else line.replaceFirstChar { it.uppercase() }
}

/**
 * Keeps the last-cue card's line for one played cue true to the style it sounded in: [first] is the
 * line shown at once, from the style expected; each style the player reports ([played]) that reads
 * otherwise revises it through [revise] (the line shown, the new one), as when Voice has no voice or a
 * word fails and the tone plays. A report that comes before [first] (a cue with no wait) is the first
 * line. Pure, so the JVM tests cover it.
 */
class PlayedLine(private val describe: (CueStyle) -> String, private val revise: (String, String) -> Unit) {
    private var shown: String? = null
    private var early: String? = null

    fun played(style: CueStyle) {
        val line = describe(style)
        val was = shown
        when {
            was == null -> early = line
            line != was -> {
                revise(was, line)
                shown = line
            }
        }
    }

    fun first(expected: CueStyle): String = (early ?: describe(expected)).also { shown = it }
}
