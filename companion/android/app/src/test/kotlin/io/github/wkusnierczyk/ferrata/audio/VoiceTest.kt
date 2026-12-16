package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.CueStyle
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class VoiceTest {
    @Test
    fun `voice plays as voice while the engine is ready or starting, as a tone with no voice`() {
        assertEquals(CueStyle.VOICE, styleFor(CueStyle.VOICE, Voice.READY))
        assertEquals(CueStyle.VOICE, styleFor(CueStyle.VOICE, Voice.STARTING))
        assertEquals(CueStyle.SOUNDS, styleFor(CueStyle.VOICE, Voice.UNAVAILABLE))
        Voice.entries.forEach { assertEquals(CueStyle.SOUNDS, styleFor(CueStyle.SOUNDS, it)) }
    }

    @Test
    fun `the engine is tried again at most three times, a minute apart`() {
        var now = 0L
        val retry = VoiceRetry { now }
        assertTrue(retry.take())
        now += VoiceRetry.GAP_MS - 1
        assertFalse("too soon", retry.take())
        now += 1
        assertTrue(retry.take())
        now += VoiceRetry.GAP_MS
        assertTrue(retry.take())
        now += 10 * VoiceRetry.GAP_MS
        assertFalse("spent", retry.take())
    }

    @Test
    fun `a voice found starts the count again`() {
        var now = 0L
        val retry = VoiceRetry { now }
        repeat(VoiceRetry.MAX_TRIES) {
            assertTrue(retry.take())
            now += VoiceRetry.GAP_MS
        }
        assertFalse(retry.take())
        retry.reset()
        assertTrue(retry.take())
    }
}
