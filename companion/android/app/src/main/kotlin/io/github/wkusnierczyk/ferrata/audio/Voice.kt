package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.CueStyle
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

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

/** Whose player a voice is: the app's, for the test buttons, or the listening service's. */
enum class VoiceOwner { TEST, LISTEN }

/**
 * The voice the Sounds card speaks of: the listening service's while the app listens and its player
 * has settled, else the test player's; null while neither has settled.
 */
fun shownVoice(test: Voice?, listen: Voice?, listening: Boolean): Voice? =
    if (listening && listen != null) listen else test

/**
 * The voice each live player last settled on, for the whole process: only [Voice.READY] and
 * [Voice.UNAVAILABLE], so the Sounds card shows the last settled state and does not flicker through
 * [Voice.STARTING] while a player looks again. Also asks every live player to look again at once
 * ([recheckAll]), as when the app comes back to the front. Used on the main thread.
 */
object VoiceStatus {
    private val mutable = MutableStateFlow<Map<VoiceOwner, Voice>>(emptyMap())
    val settled: StateFlow<Map<VoiceOwner, Voice>> = mutable.asStateFlow()

    private val rechecks = mutableSetOf<() -> Unit>()

    fun settle(owner: VoiceOwner, voice: Voice) {
        if (voice != Voice.STARTING) mutable.update { it + (owner to voice) }
    }

    fun clear(owner: VoiceOwner) = mutable.update { it - owner }

    /** Adds a player's recheck; returns what removes it. */
    fun onRecheck(recheck: () -> Unit): () -> Unit {
        rechecks += recheck
        return { rechecks -= recheck }
    }

    fun recheckAll() = rechecks.toList().forEach { it() }
}

/**
 * When to look for a voice again while there is none: at a Voice cue, which plays its tone at once,
 * the engine starts again for the next one, since a voice may have been installed meanwhile. Not
 * before [GAP_MS] after the engine last settled with no voice ([unavailable]), and at most
 * [MAX_TRIES] times, so a phone with no offline voice does not restart its engine at every cue; a
 * voice found ([reset]) starts the count again. Pure, so the JVM tests drive it with their own clock
 * ([now], in ms).
 */
class VoiceRetry(private val now: () -> Long) {
    private var tries = 0
    private var since: Long? = null

    /** The engine has settled with no voice: the next try waits [GAP_MS] from now. */
    fun unavailable() {
        since = now()
    }

    /** Whether to start the engine again now; counts the try when it says yes. */
    fun take(): Boolean {
        val settled = since ?: return false
        if (tries >= MAX_TRIES || now() - settled < GAP_MS) return false
        tries++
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
