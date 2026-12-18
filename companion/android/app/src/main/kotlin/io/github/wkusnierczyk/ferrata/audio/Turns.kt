package io.github.wkusnierczyk.ferrata.audio

/**
 * The cues' sounds one at a time, a tone or words (#231's review): each starts once the one before has
 * finished, so a tone never plays over words, nor words over a tone. The speech engine queues its own
 * words (`QUEUE_ADD`), but not against the tones, which play at once. Each sound is given a `finished`
 * to call once it has sounded, or failed; a second call does nothing. Pure, so the JVM tests drive it;
 * used on the main thread.
 */
class Turns {
    private val queue = ArrayDeque<(() -> Unit) -> Unit>()
    private var busy = false

    /** Each [clear] starts a new one, so a sound started before it frees no turn after it. */
    private var generation = 0

    /** Sounds [start] when its turn comes: now if none sounds, else once those before have finished. */
    fun add(start: (finished: () -> Unit) -> Unit) {
        queue.addLast(start)
        if (!busy) next()
    }

    private fun next() {
        val start = queue.removeFirstOrNull() ?: return
        busy = true
        val mine = generation
        var called = false
        start {
            if (!called && mine == generation) {
                called = true
                busy = false
                next()
            }
        }
    }

    /** Drops the sounds waiting; the one sounding frees nothing when it finishes. */
    fun clear() {
        queue.clear()
        busy = false
        generation++
    }
}
