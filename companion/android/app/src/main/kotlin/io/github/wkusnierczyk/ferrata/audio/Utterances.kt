package io.github.wkusnierczyk.ferrata.audio

/**
 * The words given to the speech engine and not yet finished, by utterance id: what to do once each
 * has sounded, or has failed. Each runs once: a callback for a word already finished, or ended by
 * [failAll] or [clear], does nothing. A word the engine never finishes (its process killed, with no
 * callback) fails at its watchdog ([watchdogIn]); one already finished makes that a no-op. Also
 * decides when the engine may restart ([takeRestart]). Pure, so the JVM tests drive it with their own
 * clock ([now], in ms); used on the main thread.
 */
class Utterances(private val now: () -> Long) {
    private class Words(val onSounded: () -> Unit, val onFailed: () -> Unit)

    private val words = linkedMapOf<String, Words>()

    /**
     * A restart is spent until a word has sounded again, or [RESTART_GAP_MS] after it, so an engine
     * that keeps failing is not restarted in a loop, and Voice comes back at the next one allowed.
     */
    private var mayRestart = true
    private var restartedAt = 0L

    /** When the last word's watchdog fires: the engine speaks its words in turn (`QUEUE_ADD`). */
    private var lastDue = 0L

    fun add(id: String, onSounded: () -> Unit, onFailed: () -> Unit) {
        words[id] = Words(onSounded, onFailed)
    }

    /** The engine refused [id]: the caller falls back itself. */
    fun remove(id: String) {
        words.remove(id)
    }

    /** Runs [id]'s callback, if it is still waiting for one; says whether it did. */
    fun finish(id: String, failed: Boolean): Boolean {
        val word = words.remove(id) ?: return false
        if (words.isEmpty()) lastDue = 0L
        if (failed) {
            word.onFailed()
        } else {
            mayRestart = true
            word.onSounded()
        }
        return true
    }

    /**
     * The engine restarted and its words are gone, with no callback to come: each fails, so it falls
     * back to its tone, which then gives back the focus it holds (#248).
     */
    fun failAll() {
        val failed = words.values.toList()
        words.clear()
        lastDue = 0L
        failed.forEach { it.onFailed() }
    }

    /**
     * Whether the engine may be restarted now: once, then not again until a word has sounded or
     * [RESTART_GAP_MS] has passed.
     */
    fun takeRestart(): Boolean {
        val time = now()
        if (!mayRestart && time - restartedAt < RESTART_GAP_MS) return false
        mayRestart = false
        restartedAt = time
        return true
    }

    /**
     * In how many ms the watchdog of words just given to the engine fires: [watchdogMs] after the
     * watchdog of the word queued before it, as the engine speaks them in turn.
     */
    fun watchdogIn(words: String): Long {
        val time = now()
        lastDue = maxOf(time, lastDue) + watchdogMs(words)
        return lastDue - time
    }

    /** Forgets every word; nothing runs. */
    fun clear() {
        words.clear()
        lastDue = 0L
    }

    companion object {
        /** A word's watchdog: [WATCHDOG_MS] from its turn in the engine's queue, plus its own length. */
        const val WATCHDOG_MS = 10_000L

        /** A slow voice speaks some 10 characters a second; this is half that pace. */
        const val WATCHDOG_PER_CHAR_MS = 200L

        /** How long after its turn comes a word fails, if the engine has not finished it. */
        fun watchdogMs(words: String): Long = WATCHDOG_MS + words.length * WATCHDOG_PER_CHAR_MS

        /** A spent restart comes back this long after it, should no word have sounded since. */
        const val RESTART_GAP_MS = 60_000L
    }
}
