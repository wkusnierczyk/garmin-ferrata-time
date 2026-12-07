package io.github.wkusnierczyk.ferrata.protocol

/**
 * The Connect IQ apps this app listens to: Ferrata and Ferrata Demo, and their store betas, each a
 * separate app with its own id. Kept in step with `manifest.xml`, `manifest-demo.xml` and the
 * Makefile's `BETA_ID`s at the repository's root (`FerrataAppsTest` reads them).
 */
enum class FerrataApp(val id: String, val label: String) {
    FERRATA("d05650dc-a1c7-46a5-9055-4e98ac0e00d1", "Ferrata"),
    FERRATA_BETA("b4137550-01a1-442d-8aa7-aa071a4b4517", "Ferrata (beta)"),
    DEMO("63bb9612-97e7-4341-bce5-d32228087caa", "Ferrata Demo"),
    DEMO_BETA("11675b84-e77b-4984-9d82-9222aa076932", "Ferrata Demo (beta)"),
    ;

    companion object {
        fun fromId(id: String): FerrataApp? = entries.firstOrNull { it.id.equals(id, ignoreCase = true) }
    }
}
