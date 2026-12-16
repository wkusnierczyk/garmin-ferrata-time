package io.github.wkusnierczyk.ferrata.audio

/**
 * The words given to the speech engine and not yet finished, by utterance id: what to do once each
 * has sounded, or has failed. Each runs once: a callback for a word already finished, or ended by
 * [failAll] or [clear], does nothing. A word the engine never finishes (its process killed, with no
 * callback) fails at its watchdog ([watchdogMs]); one already finished makes that a no-op. Also
 * decides when the engine may restart ([takeRestart]). Pure, so the JVM tests drive it; used on the
 * main thread.
 */
class Utterances {
    private class Words(val onSounded: () -> Unit, val onFailed: () -> Unit)

    private val words = linkedMapOf<String, Words>()

    /** A restart is spent until a word has sounded again, so an engine that keeps failing is not restarted in a loop. */
    private var mayRestart = true

    fun add(id: String, onSounded: () -> Unit, onFailed: () -> Unit) {
        words[id] = Words(onSounded, onFailed)
    }

    /** The engine refused [id]: the caller falls back itself. */
    fun remove(id: String) {
        words.remove(id)
    }

    fun finish(id: String, failed: Boolean) {
        val word = words.remove(id) ?: return
        if (failed) {
            word.onFailed()
        } else {
            mayRestart = true
            word.onSounded()
        }
    }

    /**
     * The engine restarted and its words are gone, with no callback to come: each fails, so it falls
     * back to its tone, which then gives back the focus it holds (#248).
     */
    fun failAll() {
        val failed = words.values.toList()
        words.clear()
        failed.forEach { it.onFailed() }
    }

    /** Whether the engine may be restarted now: once, then not again until a word has sounded. */
    fun takeRestart(): Boolean {
        if (!mayRestart) return false
        mayRestart = false
        return true
    }

    /** Forgets every word; nothing runs. */
    fun clear() {
        words.clear()
    }

    companion object {
        /** A word's watchdog: [WATCHDOG_MS], enough for the words queued before it, plus its own. */
        const val WATCHDOG_MS = 10_000L

        /** A slow voice speaks some 10 characters a second; this is half that pace. */
        const val WATCHDOG_PER_CHAR_MS = 200L

        /** How long after it is given to the engine a word fails, if the engine has not finished it. */
        fun watchdogMs(words: String): Long = WATCHDOG_MS + words.length * WATCHDOG_PER_CHAR_MS
    }
}
