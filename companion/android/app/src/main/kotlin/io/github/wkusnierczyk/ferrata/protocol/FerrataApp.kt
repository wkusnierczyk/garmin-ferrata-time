package io.github.wkusnierczyk.ferrata.protocol

/**
 * The Connect IQ apps this app listens to: Ferrata Premium, Ferrata (Lite) and Ferrata Demo, and the
 * store betas of the last two, each a separate app with its own id and its [edition] (#296). Kept in
 * step with `manifest-premium.xml`, `manifest.xml`, `manifest-demo.xml` and the Makefile's `BETA_ID`s
 * at the repository's root (`FerrataAppTest` reads them). A watch with several shows the one
 * [shownFirst] picks.
 */
enum class FerrataApp(val id: String, val label: String, val edition: Edition) {
    PREMIUM("ea5a762a-838b-4802-b6fc-31595110d76f", "Ferrata Premium", Edition.PREMIUM),
    FERRATA("d05650dc-a1c7-46a5-9055-4e98ac0e00d1", "Ferrata", Edition.LITE),
    FERRATA_BETA("b4137550-01a1-442d-8aa7-aa071a4b4517", "Ferrata (beta)", Edition.LITE),
    DEMO("63bb9612-97e7-4341-bce5-d32228087caa", "Ferrata Demo", Edition.DEMO),
    DEMO_BETA("11675b84-e77b-4984-9d82-9222aa076932", "Ferrata Demo (beta)", Edition.DEMO),
    ;

    companion object {
        /**
         * The app with [id], in either form: the manifest's (lower case, with hyphens) or the SDK's,
         * which `IQApp` keeps upper-cased with white space and hyphens taken out, and hands back so
         * with every message (SDK 2.4.0).
         */
        fun fromId(id: String): FerrataApp? = key(id).let { k -> entries.firstOrNull { key(it.id) == k } }

        private fun key(id: String) = id.replace(SEPARATORS, "").lowercase()

        private val SEPARATORS = Regex("""[\s-]""")

        /**
         * Of the apps installed on a watch, the one shown: its edition's [Edition.shownRank] first
         * (Premium, the Demo, Lite), then the public app before its beta.
         */
        fun shownFirst(apps: Collection<FerrataApp>): FerrataApp? =
            apps.minWithOrNull(compareBy({ it.edition.shownRank }, { it.ordinal }))
    }
}
