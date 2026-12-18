package io.github.wkusnierczyk.ferrata.audio

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs

class ToneTest {
    @Test
    fun `the phone plays an octave lower`() {
        Tone.entries.forEach { tone ->
            tone.notes.zip(tone.phoneNotes).forEach { (watch, phone) ->
                assertEquals(watch.first / 2, phone.first)
                assertEquals(watch.second, phone.second)
            }
        }
    }

    @Test
    fun `a rendering lasts the tone's length`() {
        Tone.entries.forEach { tone ->
            val pcm = ToneSynth.render(tone.phoneNotes)
            val expected = tone.notes.sumOf { it.second * ToneSynth.SAMPLE_RATE / 1000 }
            assertEquals(tone.name, expected, pcm.size)
        }
    }

    @Test
    fun `a rendering does not clip and is not silent`() {
        Tone.entries.forEach { tone ->
            val pcm = ToneSynth.render(tone.phoneNotes)
            val peak = pcm.maxOf { abs(it.toInt()) }
            assertTrue("${tone.name} peak $peak", peak in 8_000 until Short.MAX_VALUE.toInt())
        }
    }

    @Test
    fun `each note starts and ends near silence, so notes do not click`() {
        val pcm = ToneSynth.render(listOf(1000 to 100))
        assertTrue(abs(pcm.first().toInt()) < 100)
        assertTrue(abs(pcm.last().toInt()) < 100)
    }

    @Test
    fun `the spoken cues' Heads-up, for want of a voice, rises E6 A6 on the phone`() {
        assertEquals(listOf(1318 to 70, 1760 to 140), Tone.HEADS_UP.phoneNotes)
    }
}
