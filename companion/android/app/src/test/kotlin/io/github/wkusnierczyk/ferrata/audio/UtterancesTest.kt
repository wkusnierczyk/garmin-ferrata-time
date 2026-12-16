package io.github.wkusnierczyk.ferrata.audio

import org.junit.Assert.assertEquals
import org.junit.Test

/** The words given to the speech engine: each finishes once, and an engine restart fails them all (#248). */
class UtterancesTest {
    private val calls = mutableListOf<String>()
    private val focus = FocusCount(acquire = { calls += "acquire" }, abandon = { calls += "abandon" })
    private val words = Utterances()

    /**
     * A cue spoken as [id], holding the focus as [CuePlayer] does: released once it has sounded, or
     * once its fallback tone has.
     */
    private fun speak(id: String) {
        val hold = focus.hold { calls += "done $id" }
        words.add(
            id,
            onSounded = hold::release,
            onFailed = {
                calls += "tone $id"
                hold.release()
            },
        )
    }

    @Test
    fun `a word that has sounded releases its hold, once`() {
        speak("a")
        words.finish("a", failed = false)
        words.finish("a", failed = false)
        assertEquals(listOf("acquire", "abandon", "done a"), calls)
    }

    @Test
    fun `a word that failed falls back to its tone, once`() {
        speak("a")
        words.finish("a", failed = true)
        words.finish("a", failed = true)
        assertEquals(listOf("acquire", "tone a", "abandon", "done a"), calls)
    }

    @Test
    fun `an engine restart releases every word's hold, and the focus goes after the last`() {
        speak("a")
        speak("b")
        speak("c")
        assertEquals(3, focus.held)
        words.failAll()
        assertEquals(0, focus.held)
        assertEquals(
            listOf("acquire", "tone a", "done a", "tone b", "done b", "tone c", "abandon", "done c"),
            calls,
        )
    }

    @Test
    fun `a late callback after a restart releases nothing more`() {
        speak("a")
        speak("b")
        words.failAll()
        speak("c")
        calls.clear()
        words.finish("a", failed = false)
        words.finish("b", failed = true)
        assertEquals(emptyList<String>(), calls)
        assertEquals(1, focus.held)
        words.finish("c", failed = false)
        assertEquals(0, focus.held)
    }

    @Test
    fun `a word the engine refused is forgotten`() {
        speak("a")
        words.remove("a")
        words.failAll()
        assertEquals(listOf("acquire"), calls)
    }

    @Test
    fun `clearing forgets the words and runs nothing`() {
        speak("a")
        words.clear()
        words.finish("a", failed = false)
        words.failAll()
        assertEquals(listOf("acquire"), calls)
    }
}
