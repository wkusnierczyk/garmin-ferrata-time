package io.github.wkusnierczyk.ferrata.protocol

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class MomentTest {
    /** #122's phone moments (owner's picks, 2026-12-07), in the mock-up's order. */
    private val picked = listOf(
        "head_offer", "landmark", "not_saved", "auto_paused", "auto_resumed", "started", "from_head",
        "paused", "continued", "calibrated", "ended", "saved", "discarded",
    )

    @Test
    fun `the moments are #122's, in its order`() {
        assertEquals(picked, Moment.entries.map { it.id })
    }

    @Test
    fun `ids are snake case and look up their moment`() {
        Moment.entries.forEach {
            assertTrue(it.id, it.id.matches(Regex("[a-z]+(_[a-z]+)*")))
            assertEquals(it, Moment.fromId(it.id))
        }
        assertNull(Moment.fromId("HEAD"))
    }

    @Test
    fun `every moment has words to speak`() {
        Moment.entries.forEach { assertTrue(it.id, it.words.isNotBlank()) }
    }

    @Test
    fun `listening ends with saved or discarded only`() {
        assertEquals(setOf(Moment.SAVED, Moment.DISCARDED), Moment.entries.filter { it.endsClimb }.toSet())
    }
}
