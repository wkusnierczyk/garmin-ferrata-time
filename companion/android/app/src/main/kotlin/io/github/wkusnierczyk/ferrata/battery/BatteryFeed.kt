package io.github.wkusnierczyk.ferrata.battery

import io.github.wkusnierczyk.ferrata.protocol.Messages

/** A reading of the phone's battery: its charge in percent, and whether it is plugged in. */
data class Reading(val charge: Int, val plugged: Boolean)

/**
 * The phone's battery for the watch (#81): what goes, and when. In answer to every hello from the
 * watch ([answer]); while the app listens, also pushed to the watches whose Ferrata said hello when
 * [BatterySend] says, at Android's battery broadcasts ([broadcast]) and on a timer that falls due a
 * quarter of an hour after the last send ([BatterySend.EVERY_MS]), so it goes even when no broadcast
 * comes; the timer is set on the elapsed clock ([Timer.at]), which runs on while the phone sleeps. With
 * no watch to take a send, the timer stops until a watch says hello ([answer]) or a broadcast's send
 * finds one: nothing to send, no alarm. Not listening, nothing is pushed: Ferrata open on the watch says hello every minute, and
 * closed it wants nothing. The answer and each timed send read the battery as it is then ([read]),
 * not the last broadcast's, which Android may have held back from an app in the background. Pure but
 * for what it is given, so the JVM tests run it; used on the main thread.
 */
class BatteryFeed(
    /** A clock in ms that never goes back in use (`elapsedRealtime`). */
    private val clock: () -> Long,
    /** The battery as it is now (the sticky broadcast); null when Android does not say. */
    private val read: () -> Reading?,
    /** Sends the message to the watches it goes to; false when there were none. */
    private val push: (Map<String, Any>) -> Boolean,
    private val timer: Timer,
) {
    /** One pending run at most, at a time on [clock]'s elapsed clock: [at] replaces it, [cancel] drops it. */
    interface Timer {
        fun at(elapsedMs: Long, run: () -> Unit)
        fun cancel()
    }

    private val drain = Drain()
    private var last: BatterySend.Sent? = null
    private var listening = false
    private var armed = false

    /** A battery broadcast: a reading, pushed if due while the app listens. */
    fun broadcast(reading: Reading) {
        val at = clock()
        drain.add(at, reading.charge, reading.plugged)
        if (listening) pushIfDue(at, reading)
    }

    /** The answer to a watch's hello, from the battery as it is now; null before any reading. Counts as a send. */
    fun answer(): Map<String, Any>? {
        val at = clock()
        val reading = readNow(at)
        val message = message() ?: return null
        val sent = reading ?: Reading(drain.now ?: return message, drain.plugged)
        last = BatterySend.Sent(at, sent.charge, sent.plugged)
        if (listening && !armed) arm(at)
        return message
    }

    /** Listening starts (a send at once, then the timer) or stops (the timer stops). */
    fun setListening(on: Boolean) {
        if (on == listening) return
        listening = on
        timer.cancel()
        armed = false
        if (on) tick()
    }

    private fun tick() {
        armed = false
        val at = clock()
        val reading = readNow(at)
        if ((reading == null || pushIfDue(at, reading)) && !armed) arm(at)
    }

    /** The timer, a quarter of an hour after the last send. */
    private fun arm(at: Long) {
        val next = last?.let { it.atMs + BatterySend.EVERY_MS - at } ?: BatterySend.EVERY_MS
        timer.at(at + next.coerceAtLeast(MIN_TICK_MS), ::tick)
        armed = true
    }

    private fun readNow(at: Long): Reading? = read()?.also { drain.add(at, it.charge, it.plugged) }

    /** Pushes the reading if due; false only when a push found no watch to take it. */
    private fun pushIfDue(at: Long, reading: Reading): Boolean {
        if (!BatterySend.due(at, reading.charge, reading.plugged, last)) return true
        val message = message() ?: return true
        if (!push(message)) return false
        last = BatterySend.Sent(at, reading.charge, reading.plugged)
        if (listening && !armed) arm(at)
        return true
    }

    private fun message(): Map<String, Any>? = drain.now?.let { Messages.battery(it, drain.rate()) }

    companion object {
        /** The shortest wait for the timer, so a clock gone back never spins it. */
        const val MIN_TICK_MS = 60_000L
    }
}
