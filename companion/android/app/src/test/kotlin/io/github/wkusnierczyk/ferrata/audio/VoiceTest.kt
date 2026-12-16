package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.CueStyle
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VoiceTest {
    @After
    fun clearStatus() = VoiceOwner.entries.forEach(VoiceStatus::clear)

    @Test
    fun `voice plays as voice while the engine is ready or starting, as a tone with no voice`() {
        assertEquals(CueStyle.VOICE, styleFor(CueStyle.VOICE, Voice.READY))
        assertEquals(CueStyle.VOICE, styleFor(CueStyle.VOICE, Voice.STARTING))
        assertEquals(CueStyle.SOUNDS, styleFor(CueStyle.VOICE, Voice.UNAVAILABLE))
        Voice.entries.forEach { assertEquals(CueStyle.SOUNDS, styleFor(CueStyle.SOUNDS, it)) }
    }

    @Test
    fun `no try before the engine has settled with no voice`() {
        val retry = VoiceRetry { 10 * VoiceRetry.GAP_MS }
        assertFalse(retry.take())
    }

    @Test
    fun `the first try waits a minute after the engine settled with no voice, three at most`() {
        var now = 0L
        val retry = VoiceRetry { now }
        repeat(VoiceRetry.MAX_TRIES) {
            retry.unavailable()
            now += VoiceRetry.GAP_MS - 1
            assertFalse("too soon", retry.take())
            now += 1
            assertTrue(retry.take())
        }
        retry.unavailable()
        now += 10 * VoiceRetry.GAP_MS
        assertFalse("spent", retry.take())
    }

    @Test
    fun `a voice found starts the count again`() {
        var now = 0L
        val retry = VoiceRetry { now }
        repeat(VoiceRetry.MAX_TRIES) {
            retry.unavailable()
            now += VoiceRetry.GAP_MS
            assertTrue(retry.take())
        }
        retry.unavailable()
        now += VoiceRetry.GAP_MS
        assertFalse(retry.take())
        retry.reset()
        assertTrue(retry.take())
    }

    @Test
    fun `the card shows the listening service's voice while it listens, the test player's otherwise`() {
        assertEquals(Voice.UNAVAILABLE, shownVoice(Voice.READY, Voice.UNAVAILABLE, listening = true))
        assertEquals(Voice.READY, shownVoice(Voice.READY, Voice.UNAVAILABLE, listening = false))
        assertEquals(Voice.READY, shownVoice(Voice.READY, null, listening = true))
        assertNull(shownVoice(null, null, listening = true))
    }

    @Test
    fun `only settled states are published, so a recheck does not flicker`() {
        VoiceStatus.settle(VoiceOwner.LISTEN, Voice.UNAVAILABLE)
        VoiceStatus.settle(VoiceOwner.LISTEN, Voice.STARTING)
        assertEquals(Voice.UNAVAILABLE, VoiceStatus.settled.value[VoiceOwner.LISTEN])
        VoiceStatus.settle(VoiceOwner.LISTEN, Voice.READY)
        assertEquals(Voice.READY, VoiceStatus.settled.value[VoiceOwner.LISTEN])
        VoiceStatus.clear(VoiceOwner.LISTEN)
        assertNull(VoiceStatus.settled.value[VoiceOwner.LISTEN])
    }

    @Test
    fun `a recheck reaches every live player, and none once removed`() {
        var test = 0
        var listen = 0
        val stopTest = VoiceStatus.onRecheck { test++ }
        val stopListen = VoiceStatus.onRecheck { listen++ }
        VoiceStatus.recheckAll()
        assertEquals(1 to 1, test to listen)
        stopListen()
        VoiceStatus.recheckAll()
        assertEquals(2 to 1, test to listen)
        stopTest()
    }
}
