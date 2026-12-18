package io.github.wkusnierczyk.ferrata.watch

import io.github.wkusnierczyk.ferrata.protocol.FerrataApp

/**
 * What [WatchLink] makes of Garmin Connect's word on a watch: its device status, a message from it,
 * and its answers on which Ferrata is installed. Pure, so the JVM tests drive it in the SDK's order.
 *
 * Of a watch it cannot reach, Garmin Connect says every app is "not installed" (SDK 2.4.0 has no
 * other answer, #314), and the SDK keeps one answer listener per watch and app, which a new question
 * replaces, so a late answer reaches the listener of a later question. So a "not installed" removes
 * an app only when the device status says, now and as the answer comes, that the watch is connected,
 * the answer is to the latest round of questions, and that round has not already said the app is
 * there; otherwise the last set seen stays. The questions are asked again when the device status
 * (never a message from the watch) says it is back.
 */
object Presence {
    /** A watch after an event, and whether to ask Garmin Connect again which Ferrata it has. */
    data class Step(val watch: Watch, val ask: Boolean)

    /** Garmin Connect's device status for [watch]: [connected] when it is `CONNECTED`. */
    fun status(watch: Watch, connected: Boolean): Step = Step(
        watch.copy(connected = connected, linked = connected, runningApp = watch.runningApp.takeIf { connected }),
        ask = connected && !watch.linked,
    )

    /** [app] on the watch said hello, or sent a cue or a question: it runs. Not its device status. */
    fun heard(watch: Watch, app: FerrataApp?): Watch = watch.copy(connected = true, runningApp = app)

    /** Garmin Connect is asked which Ferrata the watch has: the watch then, and the round asked in. */
    fun asking(watch: Watch): Pair<Watch, Int> =
        (watch.round + 1).let { round -> watch.copy(round = round, confirmed = emptySet()) to round }

    /** Garmin Connect says [app] is on the watch, in answer to the question of [round]. */
    fun installed(watch: Watch, app: FerrataApp, round: Int): Watch =
        watch.installed(app).let { if (round == it.round) it.copy(confirmed = it.confirmed + app) else it }

    /**
     * Garmin Connect says [app] is not on the watch, in answer to the question of [round]; [live] is
     * the watch's device status as the answer comes (`CONNECTED` or not; null when it could not say).
     */
    fun notInstalled(watch: Watch, app: FerrataApp, round: Int, live: Boolean?): Watch =
        if (live == true && watch.linked && round == watch.round && app !in watch.confirmed) watch.notInstalled(app) else watch
}
