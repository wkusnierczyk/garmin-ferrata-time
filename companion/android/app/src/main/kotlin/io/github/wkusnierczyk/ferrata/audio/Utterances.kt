package io.github.wkusnierczyk.ferrata.audio

/**
 * The words given to the speech engine and not yet finished, by utterance id: what to do once each
 * has sounded, or has failed. Each runs once: a callback for a word already finished, or ended by
 * [failAll] or [clear], does nothing. Pure, so the JVM tests drive it; used on the main thread.
 */
class Utterances {
    private class Words(val onSounded: () -> Unit, val onFailed: () -> Unit)

    private val words = linkedMapOf<String, Words>()

    fun add(id: String, onSounded: () -> Unit, onFailed: () -> Unit) {
        words[id] = Words(onSounded, onFailed)
    }

    /** The engine refused [id]: the caller falls back itself. */
    fun remove(id: String) {
        words.remove(id)
    }

    fun finish(id: String, failed: Boolean) {
        val word = words.remove(id) ?: return
        if (failed) word.onFailed() else word.onSounded()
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

    /** Forgets every word; nothing runs. */
    fun clear() {
        words.clear()
    }
}
