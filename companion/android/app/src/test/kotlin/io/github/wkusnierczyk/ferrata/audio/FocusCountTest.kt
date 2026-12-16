package io.github.wkusnierczyk.ferrata.audio

import org.junit.Assert.assertEquals
import org.junit.Test

class FocusCountTest {
    private val calls = mutableListOf<String>()
    private val focus = FocusCount(acquire = { calls += "acquire" }, abandon = { calls += "abandon" })

    @Test
    fun `overlapping cues take the focus once and give it back after the last`() {
        val first = focus.hold()
        val second = focus.hold()
        first.release()
        assertEquals(listOf("acquire"), calls)
        second.release()
        assertEquals(listOf("acquire", "abandon"), calls)
        focus.hold().release()
        assertEquals(listOf("acquire", "abandon", "acquire", "abandon"), calls)
    }

    @Test
    fun `a release twice counts once`() {
        val first = focus.hold()
        val second = focus.hold()
        first.release()
        first.release()
        assertEquals(1, focus.held)
        assertEquals(listOf("acquire"), calls)
        second.release()
        assertEquals(0, focus.held)
    }

    @Test
    fun `shutting down gives it back, and later releases do nothing`() {
        val first = focus.hold()
        focus.hold()
        focus.releaseAll()
        assertEquals(listOf("acquire", "abandon"), calls)
        first.release()
        focus.releaseAll()
        assertEquals(listOf("acquire", "abandon"), calls)
    }

    @Test
    fun `a cue's done runs once, when its hold is released`() {
        var done = 0
        val hold = focus.hold { done++ }
        assertEquals(0, done)
        hold.release()
        hold.release()
        assertEquals(1, done)
    }

    @Test
    fun `a cue still sounding at shutdown never runs its done`() {
        var done = 0
        val hold = focus.hold { done++ }
        focus.releaseAll()
        hold.release()
        assertEquals(0, done)
        assertEquals(listOf("acquire", "abandon"), calls)
    }
}
