package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.audio.VoicePick.Candidate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.util.Locale

class VoicePickTest {
    private fun voice(locale: Locale, network: Boolean = false, notInstalled: Boolean = false) =
        Candidate(locale, network, notInstalled)

    @Test
    fun `only English voices that are offline and installed will do`() {
        val voices = listOf(
            voice(Locale.GERMANY),
            voice(Locale.US, network = true),
            voice(Locale.UK, notInstalled = true),
        )
        assertNull(VoicePick.best(voices, Locale.US))
    }

    @Test
    fun `no voice listed, or only voices that need the network, leaves Voice unavailable`() {
        // configureVoice() then reports the engine unavailable and every cue plays its tone: it never
        // falls back to the engine's default for a language, which may synthesise over the network.
        assertNull(VoicePick.best(emptyList(), Locale.US))
        assertNull(VoicePick.best(listOf(voice(Locale.US, network = true), voice(Locale.UK, network = true)), Locale.US))
        assertNull(VoicePick.best(listOf(voice(Locale.US, network = true, notInstalled = true)), Locale.UK))
    }

    @Test
    fun `the phone's own English comes first`() {
        val voices = listOf(voice(Locale.US), voice(Locale.of("en", "AU")), voice(Locale.UK))
        assertEquals(1, VoicePick.best(voices, Locale.of("en", "AU")))
    }

    @Test
    fun `on a phone in another language, US then UK English`() {
        assertEquals(1, VoicePick.best(listOf(voice(Locale.of("en", "IN")), voice(Locale.US), voice(Locale.UK)), Locale.GERMANY))
        assertEquals(1, VoicePick.best(listOf(voice(Locale.of("en", "IN")), voice(Locale.UK)), Locale.FRANCE))
        assertEquals(0, VoicePick.best(listOf(voice(Locale.of("en", "IN")), voice(Locale.GERMANY)), Locale.FRANCE))
    }
}
