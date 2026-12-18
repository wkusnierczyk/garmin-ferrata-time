package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.protocol.Moment

/**
 * Holds a cue back until the watch's own tone has sounded (#245, the owner's pick of 2026-12-08):
 * the watch plays its tone and sends the cue at once, so the phone waits [WATCH_TONE_MS] for a
 * moment with a watch tone ([Moment.watchTone]) and the word follows the tone rather than over it. A
 * moment with none sounds at once. The cues sound in the order they came: one arriving during
 * another's wait sounds after it, never before, then waits only what is left of its own time.
 *
 * Whenever a cue starts waiting, [awake] is told `true` (the phone keeps its processor awake: with
 * the screen off it could sleep through the wait and sound the word seconds late), and `false` once
 * no cue waits any more: the last one waiting has sounded, or [clear] dropped them.
 *
 * Pure, so the JVM tests drive it with their own clock: [now] in ms, [later] runs a block after a
 * delay, [cancel] drops every block [later] has not yet run. Used on the main thread.
 */
class AfterTone(
    private val now: () -> Long,
    private val later: (delayMs: Long, run: () -> Unit) -> Unit,
    private val cancel: () -> Unit = {},
    private val awake: (Boolean) -> Unit = {},
) {
    private class Cue(val due: Long, val sound: () -> Unit)

    private val queue = ArrayDeque<Cue>()
    private var timerSet = false
    private var draining = false
    private var keptAwake = false

    /** Each [clear] starts a new one, so a timer set before it sounds nothing, even if not cancelled. */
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
                    // Told at every wait, so a timeout on the phone's side runs from the latest.
                    keptAwake = true
                    awake(true)
                    return
                }
                queue.removeFirst().sound()
            }
        } finally {
            draining = false
        }
        sleepAgain()
    }

    private fun sleepAgain() {
        if (!keptAwake) return
        keptAwake = false
        awake(false)
    }

    /**
     * A silent cue: nothing sounds, but the cues after it wait [waitMs] from now as they would behind a
     * cue (#231: a moment left to the spoken cue's words, whose watch tone still sounds first).
     */
    fun hold(waitMs: Long) = add(waitMs) {}

    /** Drops the cues still waiting and their timers; they never sound. */
    fun clear() {
        queue.clear()
        timerSet = false
        generation++
        cancel()
        sleepAgain()
    }

    companion object {
        /**
         * The wait, counted from the cue's arrival on the phone: the watch's longest tone (Failed,
         * 0.48 s) rounded up. The real margin is the cue's relay from the watch through Garmin
         * Connect Mobile, which starts after the watch has started its tone; keep it at 0.5 s unless
         * a word is heard over a tone on the phone.
         */
        const val WATCH_TONE_MS = 500L

        fun waitMs(moment: Moment): Long = if (moment.watchTone) WATCH_TONE_MS else 0L
    }
}
