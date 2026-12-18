package io.github.wkusnierczyk.ferrata.watch

import io.github.wkusnierczyk.ferrata.protocol.Edition
import io.github.wkusnierczyk.ferrata.protocol.FerrataApp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * A watch Garmin Connect cannot reach (its Bluetooth off) is answered "not installed" for every app
 * (#314): the last known set stays until the watch is connected again.
 */
class DisconnectedWatchTest {
    private fun watch(connected: Boolean, vararg installed: FerrataApp) =
        Watch(1, "Watch 1", connected = connected, installedApps = installed.toSet())

    @Test
    fun `a disconnected watch keeps its Ferrata when Garmin Connect says it is not there`() {
        val premium = watch(connected = false, FerrataApp.PREMIUM)
        assertEquals(FerrataApp.PREMIUM, premium.notInstalled(FerrataApp.PREMIUM).ferrata)
        val liteAndDemo = watch(connected = false, FerrataApp.FERRATA, FerrataApp.DEMO)
        val answered = FerrataApp.entries.fold(liteAndDemo) { it, app -> it.notInstalled(app) }
        assertEquals(setOf(FerrataApp.FERRATA, FerrataApp.DEMO), answered.installedApps)
        assertEquals(Edition.DEMO, LinkState(watches = listOf(answered)).edition)
    }

    @Test
    fun `a connected watch loses an app Garmin Connect says is not there`() {
        val premium = watch(connected = true, FerrataApp.PREMIUM, FerrataApp.FERRATA)
        assertEquals(FerrataApp.FERRATA, premium.notInstalled(FerrataApp.PREMIUM).ferrata)
        assertNull(premium.notInstalled(FerrataApp.PREMIUM).notInstalled(FerrataApp.FERRATA).ferrata)
    }

    @Test
    fun `a disconnected watch still learns of an app Garmin Connect says is there`() {
        assertEquals(FerrataApp.PREMIUM, watch(connected = false).installed(FerrataApp.PREMIUM).ferrata)
    }

    @Test
    fun `the checklist still names a disconnected watch's Ferrata`() {
        val gone = watch(connected = false, FerrataApp.PREMIUM).notInstalled(FerrataApp.PREMIUM)
        assertEquals(gone, LinkState(watches = listOf(gone)).ferrataWatch)
    }
}
