package io.github.wkusnierczyk.ferrata.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DragStopTest {
    // The lifted row may go from -200 px (just below F4) to 300 px; contact ends 10 px back down.
    private fun stop(offset: Float, against: Boolean = false, pinned: Boolean = true, top: Float? = -200f, bottom: Float? = 300f) =
        DragStop.stop(offset, top, bottom, pinned, against, release = 10f)

    @Test
    fun `the row stays between the first and the last page that can move`() {
        assertEquals(-200f, stop(-260f).offset)
        assertEquals(300f, stop(350f).offset)
        assertEquals(40f, stop(40f).offset)
    }

    @Test
    fun `an end off the screen does not hold the row`() {
        assertEquals(-900f, stop(-900f, top = null).offset)
        assertEquals(900f, stop(900f, bottom = null).offset)
    }

    @Test
    fun `reaching F4 ticks once`() {
        val first = stop(-200f)
        assertTrue(first.against)
        assertTrue(first.tick)
        val pushed = stop(-250f, against = first.against)
        assertTrue(pushed.against)
        assertFalse(pushed.tick)
    }

    @Test
    fun `a finger shaking at F4 does not tick again`() {
        val shaken = stop(-195f, against = true)
        assertTrue(shaken.against)
        assertFalse(shaken.tick)
        assertFalse(stop(-195f, against = false).tick)
    }

    @Test
    fun `moving back down ends the contact, and the next one ticks again`() {
        val away = stop(-180f, against = true)
        assertFalse(away.against)
        assertTrue(stop(-210f, against = away.against).tick)
    }

    @Test
    fun `the top of the list without F4 stops the row silently`() {
        val s = stop(-260f, pinned = false)
        assertEquals(-200f, s.offset)
        assertFalse(s.against)
        assertFalse(s.tick)
    }

    @Test
    fun `the bottom of the list never ticks`() {
        assertFalse(stop(350f).tick)
        assertFalse(stop(350f).against)
    }

    @Test
    fun `with F4 off the screen there is nothing to touch`() {
        assertFalse(stop(-900f, top = null).against)
        assertFalse(stop(-900f, against = true, top = null).against)
    }
}
