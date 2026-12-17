package io.github.wkusnierczyk.ferrata.battery

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class DrainTest {
    private val hour = 3_600_000L

    @Test
    fun `the starting rate before any reading and at the first`() {
        val drain = Drain()
        assertEquals(Drain.START, drain.rate(), 0.0001f)
        assertNull(drain.now)
        drain.add(1_000, 80, plugged = false)
        assertEquals(Drain.START, drain.rate(), 0.0001f)
        assertEquals(80, drain.now)
    }

    @Test
    fun `the starting rate counts as an hour of readings beside the phone's own`() {
        val drain = Drain()
        drain.add(0, 80, plugged = false)
        drain.add(hour, 76, plugged = false)
        assertEquals((Drain.START + 4) / 2, drain.rate(), 0.0001f)
        drain.add(3 * hour, 68, plugged = false)
        assertEquals((Drain.START + 12) / 4, drain.rate(), 0.0001f)
        assertEquals(68, drain.now)
    }

    @Test
    fun `plugged in, the rate is 0 and the count starts again unplugged`() {
        val drain = Drain()
        drain.add(0, 80, plugged = false)
        drain.add(hour, 70, plugged = false)
        drain.add(hour + 60_000, 71, plugged = true)
        assertTrue(drain.plugged)
        assertEquals(0f, drain.rate(), 0f)
        drain.add(2 * hour, 90, plugged = false)
        assertFalse(drain.plugged)
        assertEquals(Drain.START, drain.rate(), 0.0001f)
        drain.add(3 * hour, 88, plugged = false)
        assertEquals((Drain.START + 2) / 2, drain.rate(), 0.0001f)
    }

    @Test
    fun `a rise of two percent above the lowest starts the count again`() {
        val drain = Drain()
        drain.add(0, 90, plugged = false)
        drain.add(3 * hour, 50, plugged = false)
        drain.add(3 * hour + 60_000, 70, plugged = false)
        drain.add(4 * hour + 60_000, 60, plugged = false)
        assertEquals((Drain.START + 10) / 2, drain.rate(), 0.0001f)
        val two = Drain()
        two.add(0, 80, plugged = false)
        two.add(hour, 78, plugged = false)
        two.add(hour + 60_000, 80, plugged = false)
        two.add(2 * hour + 60_000, 79, plugged = false)
        assertEquals((Drain.START + 1) / 2, two.rate(), 0.0001f)
    }

    @Test
    fun `a bounce of a percent, the whole percents' jitter, does not`() {
        // 80 at the start, 79 half an hour on, back to 80 a minute later, 78 at the hour: counted from
        // the start, (6 + 2) / 2, not again from the bounce, (6 + 2) / (1 + 29 / 60).
        val drain = Drain()
        drain.add(0, 80, plugged = false)
        drain.add(hour / 2, 79, plugged = false)
        drain.add(hour / 2 + 60_000, 80, plugged = false)
        drain.add(hour, 78, plugged = false)
        assertEquals((Drain.START + 2) / 2, drain.rate(), 0.0001f)
        val steady = Drain()
        steady.add(0, 80, plugged = false)
        steady.add(hour, 80, plugged = false)
        steady.add(2 * hour, 80, plugged = false)
        assertEquals(Drain.START / 3, steady.rate(), 0.0001f)
    }

    @Test
    fun `a clock gone back starts the count again`() {
        val drain = Drain()
        drain.add(hour, 80, plugged = false)
        drain.add(2 * hour, 70, plugged = false)
        drain.add(10, 69, plugged = false)
        assertEquals(Drain.START, drain.rate(), 0.0001f)
    }

    @Test
    fun `a bounce above the first reading gives a rate below the starting one, never below 0`() {
        // 80, 81 an hour on (a bounce, not a charge): (6 - 1) / 2.
        val drain = Drain()
        drain.add(0, 80, plugged = false)
        drain.add(hour, 81, plugged = false)
        assertEquals((Drain.START - 1) / 2, drain.rate(), 0.0001f)
    }

    @Test
    fun `a percent from the level and its scale`() {
        assertEquals(57, Drain.percent(57, 100))
        assertEquals(50, Drain.percent(128, 255))
        assertEquals(100, Drain.percent(255, 255))
        assertNull(Drain.percent(-1, 100))
        assertNull(Drain.percent(50, -1))
        assertNull(Drain.percent(50, 0))
    }
}
