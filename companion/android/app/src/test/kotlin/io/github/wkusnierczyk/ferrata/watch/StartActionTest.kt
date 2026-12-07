package io.github.wkusnierczyk.ferrata.watch

import org.junit.Assert.assertEquals
import org.junit.Test

/** A start never stacks a second receiver or binding: every re-initialise shuts the old one down. */
class StartActionTest {
    @Test
    fun `the first start initialises`() {
        GarminConnect.entries.forEach { assertEquals(StartAction.INITIALIZE, StartAction.of(false, it, force = false)) }
    }

    @Test
    fun `a ready SDK only refreshes`() {
        assertEquals(StartAction.REFRESH, StartAction.of(true, GarminConnect.READY, force = false))
        assertEquals(StartAction.REFRESH, StartAction.of(true, GarminConnect.READY, force = true))
    }

    @Test
    fun `a start under way, or Garmin Connect restarting, is waited for`() {
        assertEquals(StartAction.WAIT, StartAction.of(true, GarminConnect.CHECKING, force = false))
        assertEquals(StartAction.WAIT, StartAction.of(true, GarminConnect.RECONNECTING, force = false))
    }

    @Test
    fun `the setup's check restarts a reconnect that does not come`() {
        assertEquals(StartAction.REINITIALIZE, StartAction.of(true, GarminConnect.RECONNECTING, force = true))
    }

    @Test
    fun `after an error the SDK is shut down and started again`() {
        listOf(GarminConnect.NOT_INSTALLED, GarminConnect.UPGRADE_NEEDED, GarminConnect.ERROR).forEach {
            assertEquals(StartAction.REINITIALIZE, StartAction.of(true, it, force = false))
        }
    }
}
