package io.github.wkusnierczyk.ferrata.audio

import io.github.wkusnierczyk.ferrata.protocol.Moment
import org.junit.Assert.assertEquals
import org.junit.Test

/** The phone sounds after the watch's tone (#245): a wait for the moments with one, order kept. */
class AfterToneTest {
    private var clock = 0L
    private val timers = mutableListOf<Pair<Long, () -> Unit>>()
    private val sounded = mutableListOf<String>()
    private val after = AfterTone(now = { clock }, later = { ms, run -> timers += (clock + ms) to run })

    /** Moves the clock to [t], running the timers due by then in their order. */
    private fun advanceTo(t: Long) {
        while (true) {
            val next = timers.filter { it.first <= t }.minByOrNull { it.first } ?: break
            timers.remove(next)
            clock = next.first
            next.second()
        }
        clock = t
    }

    private fun add(moment: Moment) = after.add(AfterTone.waitMs(moment)) { sounded += "${moment.id}@$clock" }

    @Test
    fun `a moment with a watch tone waits half a second, one without plays at once`() {
        assertEquals(500L, AfterTone.waitMs(Moment.HEAD_OFFER))
        assertEquals(0L, AfterTone.waitMs(Moment.AUTO_PAUSED))
        Moment.entries.forEach { assertEquals(it.id, if (it.watchTone) 500L else 0L, AfterTone.waitMs(it)) }
    }

    @Test
    fun `a cue with no wait sounds at once`() {
        add(Moment.PAUSED)
        assertEquals(listOf("paused@0"), sounded)
        assertEquals(0, timers.size)
    }

    @Test
    fun `a cue with a wait sounds after it`() {
        add(Moment.SAVED)
        advanceTo(499)
        assertEquals(emptyList<String>(), sounded)
        advanceTo(500)
        assertEquals(listOf("saved@500"), sounded)
    }

    @Test
    fun `a cue arriving during another's wait sounds after it, never before`() {
        add(Moment.NOT_SAVED)
        advanceTo(100)
        add(Moment.AUTO_PAUSED)
        assertEquals(emptyList<String>(), sounded)
        advanceTo(500)
        assertEquals(listOf("not_saved@500", "auto_paused@500"), sounded)
    }

    @Test
    fun `two waiting cues each wait their own half second, in order`() {
        add(Moment.STARTED)
        advanceTo(200)
        add(Moment.CALIBRATED)
        advanceTo(1_000)
        assertEquals(listOf("started@500", "calibrated@700"), sounded)
    }

    @Test
    fun `a cue after the queue has emptied waits only its own time`() {
        add(Moment.STARTED)
        advanceTo(600)
        add(Moment.CONTINUED)
        add(Moment.ENDED)
        advanceTo(2_000)
        assertEquals(listOf("started@500", "continued@600", "ended@1100"), sounded)
    }

    @Test
    fun `clearing drops the waiting cues, and their timers sound nothing`() {
        add(Moment.LANDMARK)
        after.clear()
        advanceTo(1_000)
        assertEquals(emptyList<String>(), sounded)
        add(Moment.PAUSED)
        add(Moment.DISCARDED)
        advanceTo(2_000)
        assertEquals(listOf("paused@1000", "discarded@1500"), sounded)
    }

    @Test
    fun `a cue added while one sounds keeps its place`() {
        val nested = AfterTone(now = { clock }, later = { ms, run -> timers += (clock + ms) to run })
        nested.add(0) {
            sounded += "first"
            nested.add(0) { sounded += "nested" }
        }
        nested.add(0) { sounded += "later" }
        assertEquals(listOf("first", "nested", "later"), sounded)
    }
}
