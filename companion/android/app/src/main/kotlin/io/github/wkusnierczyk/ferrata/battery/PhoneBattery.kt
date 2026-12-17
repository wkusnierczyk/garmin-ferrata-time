package io.github.wkusnierczyk.ferrata.battery

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.core.content.ContextCompat
import io.github.wkusnierczyk.ferrata.watch.WatchLink

/**
 * The phone's battery for the watch's pages 26 and 27 (#81), on Android: [BatteryFeed] fed by
 * Android's battery broadcast (`ACTION_BATTERY_CHANGED`), which comes as the charge, the cable or the
 * battery's state changes while the app's process runs, and by the same broadcast's sticky intent,
 * read when a hello is answered and at each timed send; no permission. Its timer is a main-thread
 * `Handler`, running only while the app listens ([setListening], from [WatchLink.setListening]); the
 * listening service keeps the process running through the climb.
 */
object PhoneBattery {
    private val filter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
    private var feed: BatteryFeed? = null

    /** Starts following the battery, once for the process's life. */
    fun start(context: Context) {
        if (feed != null) return
        val app = context.applicationContext
        val main = Handler(Looper.getMainLooper())
        val f = BatteryFeed(
            clock = SystemClock::elapsedRealtime,
            read = { ContextCompat.registerReceiver(app, null, filter, ContextCompat.RECEIVER_NOT_EXPORTED)?.let(::reading) },
            push = WatchLink::sendBattery,
            timer = object : BatteryFeed.Timer {
                private var pending: Runnable? = null
                override fun after(delayMs: Long, run: () -> Unit) {
                    cancel()
                    pending = Runnable(run).also { main.postDelayed(it, delayMs) }
                }

                override fun cancel() {
                    pending?.let(main::removeCallbacks)
                    pending = null
                }
            },
        )
        feed = f
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                reading(intent)?.let(f::broadcast)
            }
        }
        // The broadcast is sticky: registering hands over the battery as it is now.
        ContextCompat.registerReceiver(app, receiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED)
            ?.let(::reading)?.let(f::broadcast)
    }

    /** The answer to a watch's hello, `{"t": "battery", ...}`, or null before the first reading. */
    fun answer(): Map<String, Any>? = feed?.answer()

    /** The app starts or stops listening: the battery is pushed only while it does. */
    fun setListening(listening: Boolean) {
        feed?.setListening(listening)
    }

    private fun reading(intent: Intent): Reading? {
        val charge = Drain.percent(
            intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1),
            intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1),
        ) ?: return null
        return Reading(charge, intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0)
    }
}
