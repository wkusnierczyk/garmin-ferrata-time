package io.github.wkusnierczyk.ferrata.protocol

/**
 * Ferrata's editions on the watch (#255, #296): Ferrata, the free Lite, and Ferrata Premium, paid in
 * Garmin's Connect IQ store, two apps with their own ids; Ferrata Demo is treated as Premium. The split
 * is the two watch apps and nothing else: this app has no unlock, key or licence check, and shows what
 * the watch app offers. An app's edition is its id's ([FerrataApp]), which Garmin Connect hands over
 * with every message, so no message says it.
 */
enum class Edition {
    LITE, PREMIUM, DEMO;

    /** Whether this edition has [feature] on the phone. */
    fun offers(feature: PhoneFeature): Boolean = !feature.premium || this != LITE

    /**
     * [make]'s message, made only when this edition has [feature]; null, and [make] not run, when it
     * has not: so a reply Lite would not take is never made (the battery's records its send, #81).
     */
    fun <T> only(feature: PhoneFeature, make: () -> T?): T? = if (offers(feature)) make() else null

    /** Of several, the edition the screens show first: Premium, then the Demo, then Lite (#296). */
    val shownRank: Int
        get() = when (this) {
            PREMIUM -> 0
            DEMO -> 1
            LITE -> 2
        }

    companion object {
        /** The edition of the app with [id]: Lite for an id not Ferrata's, so it is never given more. */
        fun of(id: String): Edition = FerrataApp.fromId(id)?.edition ?: LITE
    }
}

/**
 * What the phone app does with the watch (#296's table): Lite sends its cues; Say what's ahead (#231),
 * the Pages screen (#235), the phone's battery on pages 26 and 27 (#81), voice mode (#232) and page
 * 34's partner (#82) need
 * Ferrata Premium, whose watch side only it has. Route uploads (#224) come in both editions.
 */
enum class PhoneFeature(val premium: Boolean) {
    CUES(false),
    SAY_AHEAD(true),
    PAGES(true),
    BATTERY(true),
    /** Voice mode (#232): Speak and the answers said, from the watch's Ask list. */
    VOICE(true),
    /** Page 34's partner (#82): the two phones linked, each watch's vertical speed to the other. */
    PARTNER(true),
    ;

    /**
     * Whether the screens show this feature live, for the [edition] shown
     * ([io.github.wkusnierczyk.ferrata.watch.LinkState.edition]): with none known, every one is; with
     * Lite, Premium's are tagged "Premium" and inert.
     */
    fun shownFor(edition: Edition?): Boolean = edition?.offers(this) ?: true
}

/**
 * What the phone may send an app of each edition (#296): Premium and the Demo take every message; Lite
 * only the handshake, its hello's answer (never asking for what's ahead, nor offering Speak, nor asking
 * for the rates a partner gets) and the bye, so nothing the phone sends changes Lite; nothing of voice
 * mode, nor of the partner (#82). With #224, routes too.
 */
object Outgoing {
    /** [message] as it goes to an app of [edition], or null when that edition takes no such message. */
    fun to(edition: Edition, message: Map<String, Any>): Map<String, Any>? {
        if (edition != Edition.LITE) return message
        return when (message["t"]) {
            "hello", "bye" -> message.filterKeys { it == "t" || it == "v" }
            else -> null
        }
    }
}
