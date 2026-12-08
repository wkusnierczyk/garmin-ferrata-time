package io.github.wkusnierczyk.ferrata.protocol

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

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

    @Test
    fun `the moments with a watch tone are #245's`() {
        val toned = setOf(
            "head_offer", "landmark", "not_saved", "started", "from_head", "calibrated", "ended", "saved",
            "discarded",
        )
        assertEquals(toned, Moment.entries.filter { it.watchTone }.map { it.id }.toSet())
    }

    /** The watch's source/Sounds.mc: TONES gives each moment's tone, NONE for none, in IDS' order. */
    @Test
    fun `watchTone is in step with the watch's TONES`() {
        val source = generateSequence(File("").absoluteFile) { it.parentFile }
            .map { File(it, "source/Sounds.mc") }
            .first { it.isFile }
            .readText()
        fun list(name: String) = Regex("""const $name = \[([^\]]*)\]""").find(source)!!.groupValues[1]
            .split(',').map { it.trim().trim('"') }
        val ids = list("IDS")
        val tones = list("TONES")
        assertEquals(Moment.entries.map { it.id }, ids)
        Moment.entries.forEachIndexed { i, m -> assertEquals(m.id, tones[i] != "NONE", m.watchTone) }
    }
}
