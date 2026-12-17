package io.github.wkusnierczyk.ferrata.watch

/**
 * The watches the phone's battery is pushed to while the app listens (#81): those heard from (a hello
 * or a cue) within [LEASE_MS]. Ferrata on the watch renews it with a hello every ten minutes while the
 * app listens (`Phone.RENEW_MS`) and says bye when it stops ([gone]); a lost bye, or an older Ferrata
 * that neither renews nor reads the battery, ends with the lease. Times on the elapsed clock. Pure, so
 * the JVM tests check it; used on the main thread.
 */
class Subscribers {
    private val heard = mutableMapOf<Long, Long>()

    /** Watch [id] was heard from at [atMs]. */
    fun heard(id: Long, atMs: Long) {
        heard[id] = atMs
    }

    /** Watch [id]'s Ferrata said bye, or the watch disconnected. */
    fun gone(id: Long) {
        heard.remove(id)
    }

    /** The watches subscribed at [nowMs]. */
    fun open(nowMs: Long): Set<Long> = heard.filterValues { nowMs >= it && nowMs - it <= LEASE_MS }.keys

    companion object {
        /** Two renewals and a half: a watch that missed one stays. */
        const val LEASE_MS = 25 * 60_000L
    }
}
