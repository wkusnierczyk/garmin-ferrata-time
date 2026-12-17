package io.github.wkusnierczyk.ferrata.battery

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BatteryFeedTest {
    private val minute = 60_000L
    private var now = 0L
    private var battery: Reading? = Reading(80, plugged = false)
    private val pushed = mutableListOf<Pair<Long, Map<String, Any>>>()
    private var watches = true

    /** An alarm run by [advance] on the elapsed clock: one pending at most. */
    private val timer = object : BatteryFeed.Timer {
        var due: Long? = null
        var run: (() -> Unit)? = null
        override fun at(elapsedMs: Long, run: () -> Unit) {
            due = elapsedMs
            this.run = run
        }

        override fun cancel() {
            due = null
            run = null
        }
    }

    private val feed = BatteryFeed(
        clock = { now },
        read = { battery },
        push = { message -> watches.also { if (it) pushed += now to message } },
        timer = timer,
    )

    /** Moves the clock on by [ms], running the timer when it falls due. */
    private fun advance(ms: Long) {
        val end = now + ms
        while (true) {
            val at = timer.due ?: break
            if (at > end) break
            now = at
            val run = timer.run
            timer.cancel()
            run?.invoke()
        }
        now = end
    }

    private fun charges() = pushed.map { it.second["charge"] }

    @Test
    fun `not listening, the battery goes only in answer to a hello`() {
        feed.broadcast(Reading(79, plugged = false))
        advance(60 * minute)
        feed.broadcast(Reading(70, plugged = true))
        assertTrue(pushed.isEmpty())
        assertEquals(null, timer.due)
        battery = Reading(70, plugged = true)
        assertEquals(70, feed.answer()?.get("charge"))
    }

    @Test
    fun `listening, it goes at once and every quarter of an hour with no broadcast at all`() {
        feed.setListening(true)
        advance(60 * minute)
        assertEquals(listOf(0L, 15 * minute, 30 * minute, 45 * minute, 60 * minute), pushed.map { it.first })
    }

    @Test
    fun `the timer is set at a time on the feed's elapsed clock, not after a delay`() {
        now = 7 * minute
        feed.setListening(true)
        assertEquals(22 * minute, timer.due)
        advance(60 * minute)
        assertEquals(listOf(7L, 22L, 37L, 52L, 67L).map { it * minute }, pushed.map { it.first })
    }

    @Test
    fun `with no watch left, the timer stops until one says hello`() {
        feed.setListening(true)
        assertEquals(1, pushed.size)
        watches = false
        advance(15 * minute)
        assertEquals(null, timer.due)
        advance(3 * 60 * minute)
        assertEquals(1, pushed.size)
        watches = true
        assertEquals(80, feed.answer()?.get("charge"))
        assertEquals(now + 15 * minute, timer.due)
        advance(15 * minute)
        assertEquals(2, pushed.size)
    }

    @Test
    fun `each send reads the battery as it is then`() {
        feed.setListening(true)
        battery = Reading(77, plugged = false)
        advance(15 * minute)
        assertEquals(listOf(80, 77), charges())
    }

    @Test
    fun `listening, a changed charge goes after five minutes, the cable at once`() {
        feed.setListening(true)
        now += 4 * minute
        feed.broadcast(Reading(79, plugged = false))
        assertEquals(1, pushed.size)
        now += minute
        feed.broadcast(Reading(79, plugged = false))
        assertEquals(listOf(80, 79), charges())
        now += 10_000
        feed.broadcast(Reading(79, plugged = true))
        assertEquals(3, pushed.size)
        assertEquals(0f, pushed.last().second["rate"])
    }

    @Test
    fun `a broadcast's send moves the quarter of an hour on`() {
        feed.setListening(true)
        now += 5 * minute
        feed.broadcast(Reading(79, plugged = false))
        battery = Reading(79, plugged = false)
        advance(10 * minute)
        assertEquals(2, pushed.size)
        advance(5 * minute)
        assertEquals(listOf(0L, 5 * minute, 20 * minute), pushed.map { it.first })
    }

    @Test
    fun `the answer to a hello counts as a send`() {
        now = 10 * minute
        assertEquals(80, feed.answer()?.get("charge"))
        feed.setListening(true)
        assertTrue("just answered: nothing more", pushed.isEmpty())
        advance(14 * minute)
        assertTrue(pushed.isEmpty())
        advance(minute)
        assertEquals(listOf(25 * minute), pushed.map { it.first })
    }

    @Test
    fun `the answer carries the battery as it is, not the last broadcast's`() {
        feed.broadcast(Reading(80, plugged = false))
        battery = Reading(40, plugged = false)
        now = 3 * 60 * minute
        assertEquals(40, feed.answer()?.get("charge"))
    }

    @Test
    fun `with no watch to take it, the next send is not held back`() {
        watches = false
        feed.setListening(true)
        assertTrue(pushed.isEmpty())
        assertEquals(null, timer.due)
        watches = true
        now += minute
        feed.broadcast(Reading(80, plugged = false))
        assertEquals(listOf(minute), pushed.map { it.first })
        assertEquals(16 * minute, timer.due)
    }

    @Test
    fun `stopping listening stops the timer`() {
        feed.setListening(true)
        feed.setListening(false)
        assertEquals(null, timer.due)
        advance(60 * minute)
        assertEquals(1, pushed.size)
    }

    @Test
    fun `no battery read yet, nothing to answer or send`() {
        battery = null
        assertEquals(null, feed.answer())
        feed.setListening(true)
        advance(30 * minute)
        assertTrue(pushed.isEmpty())
    }
}
