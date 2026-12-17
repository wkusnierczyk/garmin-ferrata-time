package io.github.wkusnierczyk.ferrata.battery

import android.app.AlarmManager
import android.content.Context
import android.os.Handler

/**
 * [BatteryFeed]'s timer on Android: an `AlarmManager` alarm on the elapsed clock that wakes the
 * phone (`ELAPSED_REALTIME_WAKEUP`), so it falls due while the phone sleeps, as a `Handler`'s
 * uptime does not. A listener alarm, run on [handler]: no `PendingIntent`, no receiver, no
 * permission, and gone with the process. Inexact, within [WINDOW_MS] of its time, which lets Android
 * batch it with others; a Doze idle may still defer it to its next window.
 */
class AlarmTimer(context: Context, private val handler: Handler) : BatteryFeed.Timer {
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private var pending: AlarmManager.OnAlarmListener? = null

    override fun at(elapsedMs: Long, run: () -> Unit) {
        cancel()
        val listener = AlarmManager.OnAlarmListener {
            pending = null
            run()
        }
        pending = listener
        alarms.setWindow(AlarmManager.ELAPSED_REALTIME_WAKEUP, elapsedMs, WINDOW_MS, TAG, listener, handler)
    }

    override fun cancel() {
        pending?.let(alarms::cancel)
        pending = null
    }

    private companion object {
        const val TAG = "ferrata:battery"
        const val WINDOW_MS = 2 * 60_000L
    }
}
