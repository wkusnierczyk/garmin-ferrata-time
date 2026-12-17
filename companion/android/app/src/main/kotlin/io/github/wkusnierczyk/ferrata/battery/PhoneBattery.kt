package io.github.wkusnierczyk.ferrata.battery

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.SystemClock
import androidx.core.content.ContextCompat
import io.github.wkusnierczyk.ferrata.protocol.Messages
import io.github.wkusnierczyk.ferrata.watch.WatchLink

/**
 * The phone's battery for the watch's pages 26 and 27 (#81): its charge and the rate it falls at
 * ([Drain]), from Android's battery broadcast (`ACTION_BATTERY_CHANGED`), which Android sends as the
 * charge, the cable or the battery's state changes, for as long as the app's process runs; no
 * permission, and no timer or wake-up of the app's own. Sent to the watches whose Ferrata said hello
 * when [BatterySend] says, and by [WatchLink] in answer to each hello. While the app listens (its
 * foreground service) the process runs throughout the climb; otherwise Android stops or freezes it
 * soon after the app leaves the screen, the phone's battery stops coming, and the watch dims the
 * phone's signs an hour after the last.
 */
object PhoneBattery {
    private val drain = Drain()
    private var started = false
    private var last: BatterySend.Sent? = null

    /** Starts listening to the battery, once for the process's life. */
    fun start(context: Context) {
        if (started) return
        started = true
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = read(intent)
        }
        // The broadcast is sticky: registering hands over the battery as it is now.
        ContextCompat.registerReceiver(
            context.applicationContext, receiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED), ContextCompat.RECEIVER_NOT_EXPORTED,
        )?.let(::read)
    }

    private fun read(intent: Intent) {
        val charge = Drain.percent(
            intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1),
            intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1),
        ) ?: return
        val plugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0
        val at = SystemClock.elapsedRealtime()
        drain.add(at, charge, plugged)
        if (!BatterySend.due(at, charge, plugged, last)) return
        if (WatchLink.sendBattery()) last = BatterySend.Sent(at, charge, plugged)
    }

    /** The message for the watch, `{"t": "battery", ...}`, or null before the first reading. */
    fun message(): Map<String, Any>? = drain.now?.let { Messages.battery(it, drain.rate()) }
}
