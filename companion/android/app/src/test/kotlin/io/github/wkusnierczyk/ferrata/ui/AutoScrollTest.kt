package io.github.wkusnierczyk.ferrata.ui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AutoScrollTest {
    // A list 0 to 1000 px, an edge of 100 px.
    private fun step(finger: Float, moved: Boolean = true, canUp: Boolean = true, canDown: Boolean = true) =
        AutoScroll.step(finger, 0f, 1000f, 100f, moved, canUp, canDown)

    @Test
    fun `nothing scrolls until the finger has moved`() {
        assertEquals(0f, step(10f, moved = false))
        assertEquals(0f, step(990f, moved = false))
    }

    @Test
    fun `the finger near an edge scrolls that way, faster the closer`() {
        assertTrue(step(50f) < 0f)
        assertTrue(step(950f) > 0f)
        assertTrue(step(10f) < step(90f))
        assertTrue(step(990f) > step(910f))
    }

    @Test
    fun `the finger away from the edges scrolls nothing`() {
        assertEquals(0f, step(500f))
        assertEquals(0f, step(100f))
        assertEquals(0f, step(900f))
    }

    @Test
    fun `it stops at the ends of the pages on`() {
        assertEquals(0f, step(10f, canUp = false))
        assertEquals(0f, step(990f, canDown = false))
    }

    @Test
    fun `a finger past the edge scrolls no faster than at it`() {
        assertEquals(step(0f), step(-200f))
        assertEquals(step(1000f), step(1300f))
    }
}
