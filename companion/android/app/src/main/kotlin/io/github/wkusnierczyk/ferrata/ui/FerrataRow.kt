package io.github.wkusnierczyk.ferrata.ui

import io.github.wkusnierczyk.ferrata.protocol.Edition
import io.github.wkusnierczyk.ferrata.watch.Watch

/**
 * The setup checklist's *Ferrata on the watch* row: whether it is ticked, greyed as not known, its
 * line, and whether it offers *Get it*. Pure, so the JVM tests cover it.
 */
data class FerrataRow(val ok: Boolean, val unknown: Boolean, val detail: String, val getIt: Boolean) {
    companion object {
        /**
         * The row, from whether Garmin Connect is [ready], the [watch] the checklist's watch row names,
         * and the watch whose Ferrata it names ([io.github.wkusnierczyk.ferrata.watch.LinkState.ferrataWatch]).
         */
        fun of(ready: Boolean, watch: Watch?, ferrata: Watch?): FerrataRow {
            if (!ready || watch == null) return FerrataRow(ok = false, unknown = true, detail = "Needs a watch first", getIt = false)
            val app = ferrata?.app
                ?: return FerrataRow(ok = false, unknown = false, detail = "Not on ${watch.name} yet", getIt = true)
            // #296: Lite's cues play here; what else the phone does needs Premium.
            val detail = if (app.edition == Edition.LITE) "${app.label} on ${ferrata.name}: its cues play here. The rest needs Ferrata Premium"
            else "${app.label} on ${ferrata.name}"
            return FerrataRow(ok = true, unknown = false, detail = detail, getIt = false)
        }
    }
}
