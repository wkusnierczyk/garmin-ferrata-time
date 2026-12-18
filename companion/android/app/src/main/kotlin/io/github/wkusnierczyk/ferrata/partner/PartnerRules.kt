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

/**
 * A request to link (#82): asked about (looking: the digits on both phones), accepted and then
 * authenticated before anything flows (out of reach: [PartnerAuth]), or turned down.
 */
enum class Incoming { ASK, AUTHENTICATE, REJECT }

/** A phone found nearby with Find a partner on: its Nearby [endpoint], and the [tag] its card shows. */
data class Found(val endpoint: String, val tag: String)

/**
 * The partner's last values: [current] and [average] in metres an hour (null while they have none),
 * their [seq] on the link, and [heardAt] this phone's `SystemClock.elapsedRealtime` when they came.
 */
data class Heard(val current: Int?, val average: Int?, val seq: Long, val heardAt: Long)

/** The partner's link's rules (#82, the owner's picks 82.1 to 82.7 all A), pure, for the tests. */
object PartnerRules {
    /** 82.5 A: page 34 compares for 2 minutes after the last update, four missed ones. */
    const val LIVE_MS = 120_000L

    /** The partner's values go to the watch at most this often, the latest kept (the reviews of PR #321). */
    const val WATCH_MS = 10_000L

    /** Looking for a partner stops after this long: the card then has Look again. */
    const val LOOK_MS = 3 * 60_000L

    /** Out of reach, the phone looks for this long, then rests for [REST_MS], and again. */
    const val BURST_MS = 2 * 60_000L
    const val REST_MS = 3 * 60_000L

    /**
     * A reconnect's proof must come within this long from the request, or the connection's start on
     * the phone asked, or it ends: a half-open request holds the advertising phone no longer.
     */
    const val PROOF_MS = 8_000L

    /** At most this many payloads that came before this phone's own connection result are kept for it. */
    const val EARLY_MAX = 4

    /** At most this many phones found are listed. */
    const val FOUND_MAX = 8

    /**
     * The partner's [values], come at [now]: kept, or null (the last kept) when their sequence number is
     * not past the last's, a late or repeated delivery. Their age counts from when they came; no
     * phone's clock is read.
     */
    fun take(last: Heard?, values: Payload.Values, now: Long): Heard? {
        if (last != null && values.seq <= last.seq) return null
        return Heard(values.current, values.average, values.seq, now)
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
     * A request to link, its requester's advert [from], while in [phase]: asked about while looking, from
     * a phone that is looking too (82.2 A: both phones show the same four digits, both accept); out of
     * reach, accepted and then authenticated before anything flows ([PartnerAuth]), whatever its name
     * says; turned down otherwise (one partner, 82.7 A).
     */
    fun incoming(phase: Phase, from: Advert?): Incoming = when (phase) {
        Phase.LOOKING -> if (from is Advert.Looking) Incoming.ASK else Incoming.REJECT
        Phase.LOST -> Incoming.AUTHENTICATE
        else -> Incoming.REJECT
    }

    /** The list of phones found with [found] in it: once per endpoint, at most [FOUND_MAX]. */
    fun found(list: List<Found>, found: Found): List<Found> =
        (list.filterNot { it.endpoint == found.endpoint } + found).take(FOUND_MAX)

    /** Out of reach, [elapsed] ms after it began: whether the phone looks now, or rests. */
    fun burst(elapsed: Long): Boolean = elapsed % (BURST_MS + REST_MS) < BURST_MS
}

/**
 * The permissions Nearby Connections asks for (#82; Google's list for Nearby Connections, asked at the
 * first Find a partner): the Nearby devices ones on Android 12 and later (Nearby Wi-Fi devices on 13
 * and later), and location up to Android 12L, which Bluetooth and Wi-Fi scans need there; the app
 * reads no location.
 */
object PartnerPermissions {
    fun needed(sdk: Int): List<String> = buildList {
        // Android 12 grants fine location only with coarse asked in the same request.
        if (sdk < 29 || sdk in 31..32) add("android.permission.ACCESS_COARSE_LOCATION")
        if (sdk in 29..32) add("android.permission.ACCESS_FINE_LOCATION")
        if (sdk >= 31) {
            add("android.permission.BLUETOOTH_SCAN")
            add("android.permission.BLUETOOTH_ADVERTISE")
            add("android.permission.BLUETOOTH_CONNECT")
        }
        if (sdk >= 33) add("android.permission.NEARBY_WIFI_DEVICES")
    }

    /**
     * What to ask for, with [granted] already allowed: the rest of [needed], and on Android 12 coarse
     * location again with fine whenever fine is missing, as Android requires for an upgrade to precise.
     */
    fun toAsk(sdk: Int, granted: Set<String>): List<String> {
        val all = needed(sdk)
        val missing = all.filterNot { it in granted }
        val fine = "android.permission.ACCESS_FINE_LOCATION"
        val coarse = "android.permission.ACCESS_COARSE_LOCATION"
        return if (sdk in 31..32 && fine in missing) all.filter { it == coarse || it in missing } else missing
    }

    /** Whether location is among them, which the card then explains. */
    fun location(sdk: Int): Boolean = sdk <= 32
}
