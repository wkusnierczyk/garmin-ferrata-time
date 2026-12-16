package io.github.wkusnierczyk.ferrata.audio

/**
 * The audio focus shared by the cues sounding at once: taken when the first one starts ([acquire])
 * and given back when the last one has sounded ([abandon]). One focus for all, as Android keys the
 * focus by its listener, so a cue that gave back a focus of its own would un-duck the music under
 * a cue still playing. Each cue holds a [Hold], released once however often it is called, and
 * runs its `then` (the cue's own done) when released; never after [releaseAll] (#248). Pure, so
 * the JVM tests count it; used on the main thread.
 */
class FocusCount(private val acquire: () -> Unit, private val abandon: () -> Unit) {
    private val holds = mutableSetOf<Hold>()

    inner class Hold internal constructor(private val then: () -> Unit) {
        /** This cue has sounded (or will not); the focus goes when no other cue holds it. */
        fun release() {
            if (!holds.remove(this)) return
            if (holds.isEmpty()) abandon()
            then()
        }
    }

    val held: Int get() = holds.size

    fun hold(then: () -> Unit = {}): Hold {
        val hold = Hold(then)
        holds += hold
        if (holds.size == 1) acquire()
        return hold
    }

    /** Gives the focus back now, whatever holds it; their later releases do nothing, nor run `then`. */
    fun releaseAll() {
        if (holds.isEmpty()) return
        holds.clear()
        abandon()
    }
}
