package io.github.wkusnierczyk.ferrata

import android.app.Application
import io.github.wkusnierczyk.ferrata.battery.PhoneBattery
import io.github.wkusnierczyk.ferrata.pages.PageStore

/**
 * Holds the app's settings and pages for the process's life, for the activity, the service and the
 * link, and follows the phone's battery for the watch.
 */
class FerrataApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        settings = Settings(this)
        pages = PageStore(this)
        // The phone's battery for the watch's pages 26 and 27 (#81), for the process's life.
        PhoneBattery.start(this)
    }

    companion object {
        lateinit var settings: Settings
            private set

        /** The pages on the watch, in order (#235), and whether they wait to be sent. */
        lateinit var pages: PageStore
            private set
    }
}
