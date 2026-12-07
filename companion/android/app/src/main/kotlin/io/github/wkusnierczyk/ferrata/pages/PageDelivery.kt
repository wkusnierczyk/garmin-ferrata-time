package io.github.wkusnierczyk.ferrata.pages

/** What the Pages screen says of the list: on the watch, being sent, or waiting for Ferrata. */
enum class PagesStatus {
    ON_WATCH, SENDING, WAITING;

    companion object {
        /** From whether the list waits, and whether a watch's Ferrata has said hello to take it. */
        fun of(pending: Boolean, greeted: Boolean): PagesStatus = when {
            !pending -> ON_WATCH
            greeted -> SENDING
            else -> WAITING
        }
    }
}

/**
 * When a failed send of the list is tried again: a few times, each wait longer. After the last,
 * the next message from that watch (a hello or a cue) sends it.
 */
object PageRetry {
    val DELAYS_MS = listOf(2_000L, 8_000L, 30_000L)

    /** The wait before try [attempt] + 1 after [attempt] failed (0 the first send), or null: give up. */
    fun delay(attempt: Int): Long? = DELAYS_MS.getOrNull(attempt)
}
