package io.github.wkusnierczyk.ferrata.battery

/**
 * How fast the phone's battery falls, for the watch's pages 26 and 27 (#81): the watch's own model
 * (`source/Battery.mc`, `Drain`) on the phone's readings. A fixed rate at the start, counted as
 * [PRIOR_H] hours of readings, then blended with the readings since: (START × PRIOR_H + the fall
 * since the first reading counted) ÷ (PRIOR_H + the hours since). A rise of [RISE] or more above the
 * lowest reading (a charge without a cable) or a clock gone back starts the count again from there;
 * a rise of a percent, the whole percents' jitter, does not, and as it is less than the starting
 * rate's weight the rate is never below 0. While plugged in, the rate is 0 and the count starts again
 * at the first reading unplugged. Pure, so the JVM tests check it; fed on the main thread by
 * [BatteryFeed].
 */
class Drain {
    /** The first reading counted (its time in ms and its charge in percent), and the last; null before the first. */
    private var t0: Long? = null
    private var c0 = 0
    private var t1 = 0L
    private var lo = 0

    /** The charge at the last reading, in percent; null before any. */
    var now: Int? = null
        private set

    /** Plugged in at the last reading: charging, or full on the charger. */
    var plugged = false
        private set

    /** A reading: [charge] percent at [atMs] (a clock that never goes back in use, `elapsedRealtime`), [plugged] in or not. */
    fun add(atMs: Long, charge: Int, plugged: Boolean) {
        val start = t0
        if (plugged || start == null || this.plugged || charge >= lo + RISE || atMs < start) {
            t0 = if (plugged) null else atMs
            c0 = charge
            lo = charge
        } else if (charge < lo) {
            lo = charge
        }
        t1 = atMs
        now = charge
        this.plugged = plugged
    }

    /** The rate the charge falls at, in percent an hour: [START] before any reading, 0 while plugged in. */
    fun rate(): Float {
        val start = t0
        val c = now
        if (plugged) return 0f
        if (start == null || c == null) return START
        return (START * PRIOR_H + (c0 - c)) / (PRIOR_H + (t1 - start) / 3_600_000f)
    }

    companion object {
        /**
         * The starting rate, in percent an hour: conservative, as the watch's 8 is. A phone idle in
         * a pack with Bluetooth on loses about 1 to 2 % an hour with a good signal; in the mountains,
         * searching for one, and with a photo or a look at a map now and then, several times that.
         * 6 % an hour (about 16 hours from full) errs towards orange early, which the readings
         * correct within the first hours.
         */
        const val START = 6f

        /** The starting rate's weight, in hours of readings. */
        const val PRIOR_H = 1f

        /**
         * The rise above the lowest reading, in percent, that counts as a charge: two, as Android's
         * charge is a whole percent and bounces back by one (the watch's readings are finer, its RISE 1).
         */
        const val RISE = 2

        /** The charge in percent from Android's battery extras, level of scale; null when either is missing. */
        fun percent(level: Int, scale: Int): Int? =
            if (level < 0 || scale <= 0) null else (level * 100 + scale / 2) / scale
    }
}

/**
 * Whether the phone sends its battery, while the app listens, at a reading (#81; [BatteryFeed]): the
 * first, whenever the cable goes in or out, when the charge has changed and [MIN_GAP_MS] have passed
 * since the last send, and once [EVERY_MS] have, so the watch can tell a value gone stale (an hour,
 * `Phone.STALE_MS`) from one that has not changed. Pure, so the JVM tests check it.
 */
object BatterySend {
    const val MIN_GAP_MS = 5 * 60_000L
    const val EVERY_MS = 15 * 60_000L

    /** What was last sent: when, the charge, and whether plugged in. */
    data class Sent(val atMs: Long, val charge: Int, val plugged: Boolean)

    fun due(atMs: Long, charge: Int, plugged: Boolean, last: Sent?): Boolean = when {
        last == null -> true
        atMs < last.atMs -> true
        plugged != last.plugged -> true
        atMs - last.atMs >= EVERY_MS -> true
        else -> charge != last.charge && atMs - last.atMs >= MIN_GAP_MS
    }
}
