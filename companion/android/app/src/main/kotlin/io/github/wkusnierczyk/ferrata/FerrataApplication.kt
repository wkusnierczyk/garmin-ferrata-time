package io.github.wkusnierczyk.ferrata

import android.app.Application
import android.os.Build
import io.github.wkusnierczyk.ferrata.battery.PhoneBattery
import io.github.wkusnierczyk.ferrata.pages.PageStore
import io.github.wkusnierczyk.ferrata.voice.Gemma
import io.github.wkusnierczyk.ferrata.voice.VoiceCheck
import io.github.wkusnierczyk.ferrata.watch.WatchLink
import java.io.File

/**
 * Holds the app's settings and pages for the process's life, for the activity, the service and the
 * link, and follows the phone's battery for the watch.
 */
class FerrataApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        // The optional model's process (#308, `voice/ModelService`) runs the engine only: none of this.
        if (processName().endsWith(":model")) return
        settings = Settings(this)
        pages = PageStore(this)
        // The phone's battery for the watch's pages 26 and 27 (#81), for the process's life.
        PhoneBattery.start(this)
        // Ask by voice (#232): the hello offers Speak while it can listen, and goes again when that changes.
        VoiceCheck.changed = { WatchLink.helloChanged() }
        VoiceCheck.refresh(this)
        // The optional model for Ask by voice (#308): whether one is installed, on start.
        Gemma.refresh(this)
    }

    private fun processName(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) getProcessName()
        else runCatching { File("/proc/self/cmdline").readText().trimEnd('\u0000') }.getOrDefault("")

    companion object {
        lateinit var settings: Settings
            private set

        /** The pages on the watch, in order (#235), and whether they wait to be sent. */
        lateinit var pages: PageStore
            private set
    }
}
