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
        val file = generateSequence(File("").absoluteFile) { it.parentFile }
            .map { File(it, "source/Sounds.mc") }
            .firstOrNull { it.isFile }
        requireNotNull(file) { "source/Sounds.mc not found above ${File("").absolutePath}" }
        // Comments out first, so a note inside a list is not read as an entry.
        val source = file.readText().replace(Regex("//[^\n]*"), "")
        fun list(name: String): List<String> {
            val found = requireNotNull(Regex("""const $name = \[([^\]]*)\]""").find(source)) {
                "no const $name in Sounds.mc"
            }
            return found.groupValues[1].split(',').map { it.trim().trim('"') }.filter { it.isNotEmpty() }
        }
        val ids = list("IDS")
        val tones = list("TONES")
        assertEquals("Sounds.mc's IDS are not the phone's moments", Moment.entries.map { it.id }, ids)
        assertEquals("Sounds.mc's TONES and IDS differ in length", ids.size, tones.size)
        Moment.entries.forEachIndexed { i, m ->
            val says = "${m.id}: Sounds.mc's TONES says ${tones[i]}, Moment.watchTone ${m.watchTone}"
            assertEquals(says, tones[i] != "NONE", m.watchTone)
        }
    }
}
