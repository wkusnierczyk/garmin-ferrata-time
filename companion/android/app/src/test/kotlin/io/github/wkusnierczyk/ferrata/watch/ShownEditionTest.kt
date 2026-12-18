package io.github.wkusnierczyk.ferrata.watch

import io.github.wkusnierczyk.ferrata.protocol.Edition
import io.github.wkusnierczyk.ferrata.protocol.FerrataApp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Which edition's features the screens show (#296): the Ferrata running, else the one installed. */
class ShownEditionTest {
    private fun watch(id: Long, installed: FerrataApp? = null, running: FerrataApp? = null, connected: Boolean = true) =
        Watch(id, "Watch $id", connected = connected, installedApps = setOfNotNull(installed), runningApp = running)

    private fun shown(vararg watches: Watch) = LinkState(watches = watches.toList()).edition

    @Test
    fun `no Ferrata known shows none`() {
        assertNull(shown())
        assertNull(shown(watch(1)))
    }

    @Test
    fun `an installed Ferrata shows its edition`() {
        assertEquals(Edition.LITE, shown(watch(1, installed = FerrataApp.FERRATA)))
        assertEquals(Edition.PREMIUM, shown(watch(1, installed = FerrataApp.FERRATA_BETA)))
        assertEquals(Edition.PREMIUM, shown(watch(1, installed = FerrataApp.FERRATA_DEV)))
        assertEquals(Edition.PREMIUM, shown(watch(1, installed = FerrataApp.PREMIUM)))
        assertEquals(Edition.DEMO, shown(watch(1, installed = FerrataApp.DEMO_BETA)))
    }

    @Test
    fun `the Ferrata running wins over the one installed`() {
        assertEquals(Edition.LITE, shown(watch(1, installed = FerrataApp.PREMIUM, running = FerrataApp.FERRATA)))
        assertEquals(
            Edition.LITE,
            shown(watch(1, installed = FerrataApp.PREMIUM), watch(2, running = FerrataApp.FERRATA)),
        )
    }

    @Test
    fun `of two watches, Premium wins, then the Demo, then Lite`() {
        assertEquals(
            Edition.PREMIUM,
            shown(watch(1, running = FerrataApp.FERRATA), watch(2, running = FerrataApp.DEMO), watch(3, running = FerrataApp.PREMIUM)),
        )
        assertEquals(Edition.DEMO, shown(watch(1, installed = FerrataApp.FERRATA), watch(2, installed = FerrataApp.DEMO)))
    }

    @Test
    fun `an app removed gives way to the one still installed`() {
        val demoThenLite = watch(1).installed(FerrataApp.DEMO).installed(FerrataApp.FERRATA)
        assertEquals(Edition.DEMO, shown(demoThenLite))
        assertEquals(Edition.LITE, shown(demoThenLite.notInstalled(FerrataApp.DEMO)))
        val premiumAndLite = watch(1).installed(FerrataApp.FERRATA).installed(FerrataApp.PREMIUM)
        assertEquals(Edition.PREMIUM, shown(premiumAndLite))
        assertEquals(Edition.LITE, shown(premiumAndLite.notInstalled(FerrataApp.PREMIUM)))
        assertEquals(FerrataApp.FERRATA, premiumAndLite.notInstalled(FerrataApp.PREMIUM).ferrata)
    }

    @Test
    fun `the last app removed leaves none`() {
        assertNull(watch(1).installed(FerrataApp.FERRATA).notInstalled(FerrataApp.FERRATA).ferrata)
    }

    @Test
    fun `an app not installed, never seen, changes nothing`() {
        val lite = watch(1).installed(FerrataApp.FERRATA)
        assertEquals(FerrataApp.FERRATA, lite.notInstalled(FerrataApp.PREMIUM).ferrata)
    }

    @Test
    fun `the checklist names the watch whose Ferrata is the edition shown`() {
        val lite = watch(1, installed = FerrataApp.FERRATA)
        val premium = watch(2, installed = FerrataApp.PREMIUM)
        assertEquals(premium, LinkState(watches = listOf(lite, premium)).ferrataWatch)
        val running = watch(3, installed = FerrataApp.PREMIUM, running = FerrataApp.FERRATA)
        assertEquals(running, LinkState(watches = listOf(premium, running)).ferrataWatch)
        assertNull(LinkState(watches = listOf(watch(4))).ferrataWatch)
    }

    @Test
    fun `a connected watch's Ferrata wins over one last seen on a watch not connected`() {
        val away = watch(1, installed = FerrataApp.PREMIUM, connected = false)
        val lite = watch(2, installed = FerrataApp.FERRATA)
        assertEquals(Edition.LITE, shown(away, lite))
        assertEquals(lite, LinkState(watches = listOf(away, lite)).ferrataWatch)
    }

    @Test
    fun `of two watches with the edition shown, the checklist names the connected one`() {
        val away = watch(1, installed = FerrataApp.PREMIUM, connected = false)
        val here = watch(2, installed = FerrataApp.PREMIUM)
        assertEquals(here, LinkState(watches = listOf(away, here)).ferrataWatch)
        val running = watch(3, installed = FerrataApp.PREMIUM, running = FerrataApp.PREMIUM)
        assertEquals(running, LinkState(watches = listOf(away, here, running)).ferrataWatch)
    }

    @Test
    fun `with no watch connected, the Ferrata last seen is shown`() {
        val away = watch(1, installed = FerrataApp.DEMO, connected = false)
        assertEquals(Edition.DEMO, shown(away, watch(2, connected = false)))
        assertEquals(away, LinkState(watches = listOf(watch(2, connected = false), away)).ferrataWatch)
    }

    @Test
    fun `a watch runs Ferrata while it has the app that said hello`() {
        assertEquals(false, watch(1, installed = FerrataApp.FERRATA).running)
        assertEquals(true, watch(1, running = FerrataApp.FERRATA).running)
    }
}
