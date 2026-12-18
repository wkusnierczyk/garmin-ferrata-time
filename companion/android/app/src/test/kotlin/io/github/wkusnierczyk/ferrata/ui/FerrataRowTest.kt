package io.github.wkusnierczyk.ferrata.ui

import io.github.wkusnierczyk.ferrata.protocol.FerrataApp
import io.github.wkusnierczyk.ferrata.watch.Watch
import org.junit.Assert.assertEquals
import org.junit.Test

/** The setup checklist's *Ferrata on the watch* row; a disconnected watch's Ferrata as last seen (#314). */
class FerrataRowTest {
    private fun watch(connected: Boolean = true, app: FerrataApp? = null) =
        Watch(1, "Fenix 8", connected = connected, installedApps = setOfNotNull(app))

    @Test
    fun `without Garmin Connect or a watch the row waits`() {
        val waits = FerrataRow(ok = false, unknown = true, detail = "Needs a watch first", getIt = false)
        assertEquals(waits, FerrataRow.of(ready = false, watch = watch(), ferrata = null))
        assertEquals(waits, FerrataRow.of(ready = true, watch = null, ferrata = null))
    }

    @Test
    fun `a connected watch's Ferrata is named`() {
        val premium = watch(app = FerrataApp.PREMIUM)
        assertEquals(
            FerrataRow(ok = true, unknown = false, detail = "Ferrata Premium on Fenix 8", getIt = false),
            FerrataRow.of(ready = true, watch = premium, ferrata = premium),
        )
        val lite = watch(app = FerrataApp.FERRATA)
        assertEquals(
            FerrataRow(
                ok = true, unknown = false, getIt = false,
                detail = "Ferrata on Fenix 8: its cues play here. The rest needs Ferrata Premium",
            ),
            FerrataRow.of(ready = true, watch = lite, ferrata = lite),
        )
    }

    @Test
    fun `a connected watch without Ferrata offers it`() {
        assertEquals(
            FerrataRow(ok = false, unknown = false, detail = "Not on Fenix 8 yet", getIt = true),
            FerrataRow.of(ready = true, watch = watch(), ferrata = null),
        )
    }

    @Test
    fun `a disconnected watch's Ferrata is named as last seen, greyed`() {
        val premium = watch(connected = false, app = FerrataApp.PREMIUM)
        assertEquals(
            FerrataRow(ok = true, unknown = true, detail = "Ferrata Premium on Fenix 8, last seen: not connected", getIt = false),
            FerrataRow.of(ready = true, watch = premium, ferrata = premium),
        )
        val lite = watch(connected = false, app = FerrataApp.FERRATA)
        assertEquals(
            FerrataRow(
                ok = true, unknown = true, getIt = false,
                detail = "Ferrata on Fenix 8, last seen: not connected. Its cues play here; the rest needs Ferrata Premium",
            ),
            FerrataRow.of(ready = true, watch = lite, ferrata = lite),
        )
    }

    @Test
    fun `a disconnected watch with no Ferrata known is not called without it`() {
        assertEquals(
            FerrataRow(ok = false, unknown = true, detail = "Not known while Fenix 8 is not connected", getIt = false),
            FerrataRow.of(ready = true, watch = watch(connected = false), ferrata = null),
        )
    }
}
