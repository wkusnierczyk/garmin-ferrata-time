package io.github.wkusnierczyk.ferrata

import io.github.wkusnierczyk.ferrata.protocol.Moment

/**
 * What [ListenService] does with a cue the watch sent: play it, or stay silent for the phone's own
 * settings (cues off, the volume at 0), or for the watch's (a quiet cue, #122: its Sounds setting or
 * Do Not Disturb silenced it). A quiet cue is not shown on the last-cue card either: it was meant
 * to be silent, not missed.
 */
enum class CueAction(val outcome: String?) {
    PLAY(null),
    OFF_ON_PHONE("Silent: cues are off on this phone"),
    VOLUME_ZERO("Silent: the volume is at 0"),
    QUIET(null),
    ;

    /** Whether the cue is shown on the last-cue card. */
    val shown: Boolean get() = this != QUIET

    /** Whether listening stops at once: a climb's end not played (a played one stops once it has). */
    fun stopsNow(moment: Moment): Boolean = moment.endsClimb && this != PLAY

    companion object {
        fun of(quiet: Boolean, playOnPhone: Boolean, volume: Int): CueAction = when {
            quiet -> QUIET
            !playOnPhone -> OFF_ON_PHONE
            volume == 0 -> VOLUME_ZERO
            else -> PLAY
        }
    }
}
