package io.github.wkusnierczyk.ferrata.partner

/** Where the partner's link is (the mock-up's steps). */
enum class Phase {
    /** No partner: Find a partner. */
    OFF,

    /** Advertising and discovering: the phones nearby with Find a partner on, to pick from. */
    LOOKING,

    /** Linked: the values go both ways. */
    LINKED,

    /** Linked, out of reach: looking for the partner's phone, to link again by itself (82.5 A). */
    LOST,
}

/** A request to link (#82): asked about, accepted at once (the partner, back), or turned down. */
enum class Incoming { ASK, ACCEPT, REJECT }

/**
 * The partner's last values: [current] and [average] in metres an hour (null while they have none),
 * [at] the partner's phone's clock when it sent them, and [heardAt] this phone's
 * `SystemClock.elapsedRealtime` when they came.
 */
data class Heard(val current: Int?, val average: Int?, val at: Long, val heardAt: Long)

/** The partner's link's rules (#82, the owner's picks 82.1 to 82.7 all A), pure, for the tests. */
object PartnerRules {
    /** 82.5 A: page 34 compares for 2 minutes after the last update, four missed ones. */
    const val LIVE_MS = 120_000L

    /**
     * The partner's [values], come at [now]: kept, or null (the last kept) when they were sent before
     * the last, a late delivery. Their age counts from when they came, not from the other phone's
     * clock, which may differ from this one's.
     */
    fun take(last: Heard?, values: Payload.Values, now: Long): Heard? {
        if (last != null && values.at < last.at) return null
        return Heard(values.current, values.average, values.at, now)
    }

    /** Their age at [now], whole seconds, for the watch. */
    fun age(heard: Heard, now: Long): Int = ((now - heard.heardAt) / 1000).coerceAtLeast(0).toInt()

    /** Whether page 34 still compares with them at [now]. */
    fun live(heard: Heard?, now: Long): Boolean = heard != null && now - heard.heardAt < LIVE_MS

    /** The card's line: how fresh the values are, or that the partner is out of reach ([lost]). */
    fun freshness(heard: Heard?, lost: Boolean, now: Long): String {
        if (heard == null) return if (lost) "Out of reach" else "Linked · waiting for the first values"
        val s = age(heard, now)
        val ago = if (s < 60) "$s s" else "${s / 60} min"
        return when {
            lost -> "Out of reach · last heard $ago ago"
            live(heard, now) -> "Live · $ago ago"
            else -> "No update for ${s / 60} min"
        }
    }

    /**
     * A request to link from [from] while in [phase]: asked about while looking (82.2 A: both phones
     * show the same four digits, both accept); accepted at once from the partner ([partnerToken]) when
     * out of reach, back; turned down otherwise (one partner, 82.7 A).
     */
    fun incoming(phase: Phase, partnerToken: String?, from: Advert?): Incoming = when (phase) {
        Phase.LOOKING -> Incoming.ASK
        Phase.LOST -> if (from != null && from.token == partnerToken) Incoming.ACCEPT else Incoming.REJECT
        else -> Incoming.REJECT
    }

    /**
     * Out of reach, both phones look for each other, and only the one whose token sorts first asks to
     * link again, so their two requests never cross.
     */
    fun asksAgain(mine: String, theirs: String): Boolean = mine < theirs
}

/**
 * The permissions Nearby Connections asks for (#82; Google's list for Nearby Connections, asked at the
 * first Find a partner): the Nearby devices ones on Android 12 and later (Nearby Wi-Fi devices on 13
 * and later), and location up to Android 12L, which Bluetooth and Wi-Fi scans need there; the app
 * reads no location.
 */
object PartnerPermissions {
    fun needed(sdk: Int): List<String> = buildList {
        if (sdk < 29) add("android.permission.ACCESS_COARSE_LOCATION")
        if (sdk in 29..32) add("android.permission.ACCESS_FINE_LOCATION")
        if (sdk >= 31) {
            add("android.permission.BLUETOOTH_SCAN")
            add("android.permission.BLUETOOTH_ADVERTISE")
            add("android.permission.BLUETOOTH_CONNECT")
        }
        if (sdk >= 33) add("android.permission.NEARBY_WIFI_DEVICES")
    }

    /** Whether location is among them, which the card then explains. */
    fun location(sdk: Int): Boolean = sdk <= 32
}
