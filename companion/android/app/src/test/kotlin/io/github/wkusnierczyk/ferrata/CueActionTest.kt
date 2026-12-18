package io.github.wkusnierczyk.ferrata

import io.github.wkusnierczyk.ferrata.protocol.Moment
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** What the app does with a cue (#122): a quiet one plays nothing and is not shown, but still ends listening. */
class CueActionTest {
    @Test
    fun `a quiet cue plays nothing, whatever the phone's settings`() {
        listOf(true, false).forEach { on ->
            listOf(0, 50).forEach { volume -> assertEquals(CueAction.QUIET, CueAction.of(true, on, volume)) }
        }
    }

    @Test
    fun `a cue not quiet follows the phone's settings`() {
        assertEquals(CueAction.PLAY, CueAction.of(false, true, 50))
        assertEquals(CueAction.OFF_ON_PHONE, CueAction.of(false, false, 50))
        assertEquals(CueAction.VOLUME_ZERO, CueAction.of(false, true, 0))
    }

    @Test
    fun `a quiet cue is not shown as missed or silent`() {
        assertFalse(CueAction.QUIET.shown)
        assertEquals(null, CueAction.QUIET.outcome)
        listOf(CueAction.PLAY, CueAction.OFF_ON_PHONE, CueAction.VOLUME_ZERO).forEach { assertTrue("$it", it.shown) }
    }

    @Test
    fun `the climb's end stops listening at once unless played, then after it`() {
        listOf(Moment.SAVED, Moment.DISCARDED).forEach { end ->
            assertTrue(CueAction.QUIET.stopsNow(end))
            assertTrue(CueAction.OFF_ON_PHONE.stopsNow(end))
            assertTrue(CueAction.VOLUME_ZERO.stopsNow(end))
            assertFalse(CueAction.PLAY.stopsNow(end))
        }
        CueAction.entries.forEach { assertFalse("$it", it.stopsNow(Moment.HEAD_OFFER)) }
    }

    @Test
    fun `the played line names the style, the stream and the volume`() {
        assertEquals("Played as voice, alarm at 80 %", playedOutcome(CueStyle.VOICE, Stream.ALARM, 80))
        assertEquals("Test: played as sounds, media at 40 %", playedOutcome(CueStyle.SOUNDS, Stream.MEDIA, 40, test = true))
    }

    @Test
    fun `the line follows the style the cue sounded in`() {
        val revised = mutableListOf<Pair<String, String>>()
        val line = PlayedLine({ it.label }) { from, to -> revised += from to to }
        assertEquals("Voice", line.first(CueStyle.VOICE))
        line.played(CueStyle.VOICE)
        assertEquals(emptyList<Pair<String, String>>(), revised)
        line.played(CueStyle.SOUNDS)
        assertEquals(listOf("Voice" to "Sounds"), revised)
    }

    @Test
    fun `a style reported before the first line is the first line`() {
        val revised = mutableListOf<Pair<String, String>>()
        val line = PlayedLine({ it.label }) { from, to -> revised += from to to }
        line.played(CueStyle.SOUNDS)
        assertEquals("Sounds", line.first(CueStyle.VOICE))
        assertEquals(emptyList<Pair<String, String>>(), revised)
    }

    @Test
    fun `a spoken cue plays only with Say what's ahead on, and is not shown while it is off`() {
        assertEquals(CueAction.QUIET, CueAction.ahead(sayAhead = false, playOnPhone = true, volume = 50))
        assertEquals(CueAction.PLAY, CueAction.ahead(sayAhead = true, playOnPhone = true, volume = 50))
        assertEquals(CueAction.OFF_ON_PHONE, CueAction.ahead(sayAhead = true, playOnPhone = false, volume = 50))
        assertEquals(CueAction.VOLUME_ZERO, CueAction.ahead(sayAhead = true, playOnPhone = true, volume = 0))
    }

    @Test
    fun `Say what's ahead is off by default`() {
        assertFalse(SettingsState().sayAhead)
    }

    @Test
    fun `a cue joined by a spoken cue is said in its words in Sounds, in place of its tone`() {
        assertEquals(CueAction.IN_WORDS, CueAction.of(false, true, 50, inWords = true))
        assertTrue(CueAction.IN_WORDS.shown)
        assertEquals(CueAction.OFF_ON_PHONE, CueAction.of(false, false, 50, inWords = true))
        assertEquals(CueAction.VOLUME_ZERO, CueAction.of(false, true, 0, inWords = true))
        assertEquals(CueAction.QUIET, CueAction.of(true, true, 50, inWords = true))
        assertTrue(CueAction.IN_WORDS.stopsNow(Moment.SAVED))
    }

    @Test
    fun `only in Sounds, with Say what's ahead on, is a joined cue left to the words`() {
        assertTrue(CueAction.inWords(joined = true, sayAhead = true, style = CueStyle.SOUNDS))
        assertFalse(CueAction.inWords(joined = true, sayAhead = true, style = CueStyle.VOICE))
        assertFalse(CueAction.inWords(joined = true, sayAhead = false, style = CueStyle.SOUNDS))
        assertFalse(CueAction.inWords(joined = false, sayAhead = true, style = CueStyle.SOUNDS))
    }
}
