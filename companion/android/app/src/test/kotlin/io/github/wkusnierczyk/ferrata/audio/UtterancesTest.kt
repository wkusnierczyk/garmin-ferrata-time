package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.protocol.Moment
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** The words given to the speech engine: each finishes once, and an engine restart fails them all (#248). */
class UtterancesTest {
    private val calls = mutableListOf<String>()
    private val focus = FocusCount(acquire = { calls += "acquire" }, abandon = { calls += "abandon" })
    private var clock = 0L
    private val words = Utterances(now = { clock })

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

    @Test
    fun `a watchdog after the word has sounded does nothing`() {
        speak("a")
        words.finish("a", failed = false)
        words.finish("a", failed = true)
        assertEquals(listOf("acquire", "abandon", "done a"), calls)
    }

    @Test
    fun `a watchdog for a word the engine never finished plays its tone and gives the focus back`() {
        speak("a")
        words.finish("a", failed = true)
        assertEquals(0, focus.held)
        assertEquals(listOf("acquire", "tone a", "abandon", "done a"), calls)
    }

    @Test
    fun `the watchdog waits 10 s and a fifth of a second per character`() {
        assertEquals(10_000L, Utterances.watchdogMs(""))
        assertEquals(12_000L, Utterances.watchdogMs("Calibrated"))
        Moment.entries.forEach {
            val ms = Utterances.watchdogMs(it.words)
            assertTrue(it.id, ms in 10_000L..20_000L)
        }
    }

    @Test
    fun `a watchdog that fails a word says so, one for a word already finished does not`() {
        speak("a")
        speak("b")
        words.finish("a", failed = false)
        assertFalse(words.finish("a", failed = true))
        assertTrue(words.finish("b", failed = true))
    }

    @Test
    fun `the watchdogs count along the engine's queue`() {
        speak("a")
        assertEquals(10_000L, words.watchdogIn(""))
        speak("b")
        assertEquals(20_600L, words.watchdogIn("abc"))
        clock = 5_000
        speak("c")
        assertEquals(25_600L, words.watchdogIn(""))
        clock = 40_000
        speak("d")
        assertEquals(10_000L, words.watchdogIn(""))
    }

    @Test
    fun `the watchdogs count afresh once the engine's queue is empty, restarted or cleared`() {
        speak("a")
        words.watchdogIn("")
        words.finish("a", failed = false)
        speak("b")
        assertEquals(10_000L, words.watchdogIn(""))
        words.failAll()
        speak("c")
        assertEquals(10_000L, words.watchdogIn(""))
        words.clear()
        speak("d")
        assertEquals(10_000L, words.watchdogIn(""))
    }

    @Test
    fun `a spent restart comes back after a minute, not before, and once`() {
        clock = 1_000
        assertTrue(words.takeRestart())
        clock = 1_000 + Utterances.RESTART_GAP_MS - 1
        assertFalse(words.takeRestart())
        clock = 1_000 + Utterances.RESTART_GAP_MS
        assertTrue(words.takeRestart())
        assertFalse(words.takeRestart())
        clock += Utterances.RESTART_GAP_MS - 1
        assertFalse(words.takeRestart())
    }

    @Test
    fun `the engine restarts once, and again only after a word has sounded`() {
        assertTrue(words.takeRestart())
        assertFalse(words.takeRestart())
        speak("a")
        words.finish("a", failed = true)
        speak("b")
        words.failAll()
        assertFalse(words.takeRestart())
        speak("c")
        words.finish("c", failed = false)
        assertTrue(words.takeRestart())
        assertFalse(words.takeRestart())
    }

    @Test
    fun `a late callback does not count as a word sounded`() {
        assertTrue(words.takeRestart())
        words.finish("gone", failed = false)
        assertFalse(words.takeRestart())
    }
}
