package io.github.wkusnierczyk.ferrata.watch

import io.github.wkusnierczyk.ferrata.protocol.FerrataApp

/**
 * What [WatchLink] makes of Garmin Connect's word on a watch: its device status, a message from it,
 * and its answers on which Ferrata is installed. Pure, so the JVM tests drive it in the SDK's order.
 */
object Presence {
    /** A watch after an event, and whether to ask Garmin Connect again which Ferrata it has. */
    data class Step(val watch: Watch, val ask: Boolean)

    /** Garmin Connect's device status for [watch]: [connected] when it is `CONNECTED`. */
    fun status(watch: Watch, connected: Boolean): Step = Step(
        watch.copy(connected = connected, runningApp = watch.runningApp.takeIf { connected }),
        ask = connected && !watch.connected,
    )

    /** [app] on the watch said hello, or sent a cue or a question: it runs. */
    fun heard(watch: Watch, app: FerrataApp?): Watch = watch.copy(connected = true, runningApp = app)

    /** Garmin Connect is asked which Ferrata the watch has: the watch then, and the round asked in. */
    fun asking(watch: Watch): Pair<Watch, Int> = watch to 0

    /** Garmin Connect says [app] is on the watch, in answer to the question of [round]. */
    fun installed(watch: Watch, app: FerrataApp, round: Int): Watch = watch.installed(app)

    /**
     * Garmin Connect says [app] is not on the watch, in answer to the question of [round]; [live] is
     * the watch's device status as the answer comes (`CONNECTED` or not; null when it could not say).
     */
    fun notInstalled(watch: Watch, app: FerrataApp, round: Int, live: Boolean?): Watch =
        if (live == false) watch else watch.notInstalled(app)
}
