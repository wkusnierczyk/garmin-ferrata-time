package io.github.wkusnierczyk.ferrata.battery

import io.github.wkusnierczyk.ferrata.battery.BatterySend.Sent
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BatterySendTest {
    private val minute = 60_000L
    private val last = Sent(atMs = 100 * minute, charge = 70, plugged = false)

    @Test
    fun `the first reading goes at once`() {
        assertTrue(BatterySend.due(0, 70, plugged = false, last = null))
    }

    @Test
    fun `a changed charge goes once five minutes have passed`() {
        assertFalse(BatterySend.due(last.atMs + 4 * minute, 69, plugged = false, last = last))
        assertTrue(BatterySend.due(last.atMs + 5 * minute, 69, plugged = false, last = last))
    }

    @Test
    fun `an unchanged charge goes every quarter of an hour`() {
        assertFalse(BatterySend.due(last.atMs + 14 * minute, 70, plugged = false, last = last))
        assertTrue(BatterySend.due(last.atMs + 15 * minute, 70, plugged = false, last = last))
    }

    @Test
    fun `the cable in or out goes at once`() {
        assertTrue(BatterySend.due(last.atMs + 1, 70, plugged = true, last = last))
        assertTrue(BatterySend.due(last.atMs + 1, 70, plugged = false, last = last.copy(plugged = true)))
    }

    @Test
    fun `a clock gone back goes at once`() {
        assertTrue(BatterySend.due(last.atMs - 1, 70, plugged = false, last = last))
    }

    @Test
    fun `the watch's stale limit allows for missed sends`() {
        // The watch drops the phone's battery after an hour (Phone.STALE_MS): four sends' worth.
        assertTrue(BatterySend.EVERY_MS * 4 <= 3_600_000L)
        assertTrue(BatterySend.MIN_GAP_MS < BatterySend.EVERY_MS)
    }
}
