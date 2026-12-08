package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.protocol.Moment

/**
 * Holds a cue back until the watch's own tone has sounded (#245, the owner's pick of 2026-12-08):
 * the watch plays its tone and sends the cue at once, so the phone waits [WATCH_TONE_MS] for a
 * moment with a watch tone ([Moment.watchTone]) and the word follows the tone rather than over it. A
 * moment with none sounds at once. The cues sound in the order they came: one arriving during
 * another's wait sounds after it, never before, then waits only what is left of its own time.
 *
 * Pure, so the JVM tests drive it with their own clock: [now] in ms, [later] runs a block after a
 * delay. Used on the main thread.
 */
class AfterTone(private val now: () -> Long, private val later: (delayMs: Long, run: () -> Unit) -> Unit) {
    private class Cue(val due: Long, val sound: () -> Unit)

    private val queue = ArrayDeque<Cue>()
    private var timerSet = false
    private var draining = false

    /** Each [clear] starts a new one, so a timer set before it sounds nothing. */
    private var generation = 0

    /** Sounds [sound] [waitMs] from now, and not before the cues added before it. */
    fun add(waitMs: Long, sound: () -> Unit) {
        queue.addLast(Cue(now() + waitMs, sound))
        if (!timerSet && !draining) drain()
    }

    private fun drain() {
        draining = true
        try {
            while (queue.isNotEmpty()) {
                val wait = queue.first().due - now()
                if (wait > 0) {
                    timerSet = true
                    val set = generation
                    later(wait) {
                        if (set == generation) {
                            timerSet = false
                            drain()
                        }
                    }
                    return
                }
                queue.removeFirst().sound()
            }
        } finally {
            draining = false
        }
    }

    /** Drops the cues still waiting; they never sound. */
    fun clear() {
        queue.clear()
        timerSet = false
        generation++
    }

    companion object {
        /** The wait after the watch's tone: its longest (Failed, 0.48 s) and a little margin. */
        const val WATCH_TONE_MS = 500L

        fun waitMs(moment: Moment): Long = if (moment.watchTone) WATCH_TONE_MS else 0L
    }
}
