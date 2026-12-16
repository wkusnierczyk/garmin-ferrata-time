package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.CueStyle

/**
 * Whether the phone can speak a cue: its engine still [STARTING], [READY] with an installed English
 * voice that needs no network, or [UNAVAILABLE] (no such voice, or the engine failed to start).
 */
enum class Voice { STARTING, READY, UNAVAILABLE }

/**
 * The style a cue chosen as [chosen] plays in while the voice is [voice]: Voice while the engine is
 * ready or starting (a cue waits for an engine that starts), the tone while no voice is there.
 */
fun styleFor(chosen: CueStyle, voice: Voice): CueStyle =
    if (chosen == CueStyle.VOICE && voice == Voice.UNAVAILABLE) CueStyle.SOUNDS else chosen

/**
 * When to look for a voice again while there is none: at a Voice cue, which plays its tone at once,
 * the engine starts again for the next one, since a voice may have been installed meanwhile. At most
 * [MAX_TRIES] times, [GAP_MS] apart, so a phone with no offline voice does not restart its engine at
 * every cue; a voice found ([reset]) starts the count again. Pure, so the JVM tests drive it with
 * their own clock ([now], in ms).
 */
class VoiceRetry(private val now: () -> Long) {
    private var tries = 0
    private var lastAt = 0L

    /** Whether to start the engine again now; counts the try when it says yes. */
    fun take(): Boolean {
        val time = now()
        if (tries >= MAX_TRIES || (tries > 0 && time - lastAt < GAP_MS)) return false
        tries++
        lastAt = time
        return true
    }

    fun reset() {
        tries = 0
    }

    companion object {
        const val MAX_TRIES = 3
        const val GAP_MS = 60_000L
    }
}
