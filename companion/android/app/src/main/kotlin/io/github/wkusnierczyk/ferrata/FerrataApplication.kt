package io.github.wkusnierczyk.ferrata

import android.app.Application
import io.github.wkusnierczyk.ferrata.pages.PageStore

/** Holds the app's settings and pages for the process's life, for the activity, the service and the link. */
class FerrataApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        settings = Settings(this)
        pages = PageStore(this)
    }

    companion object {
        lateinit var settings: Settings
            private set

        /** The pages on the watch, in order (#235), and whether they wait to be sent. */
        lateinit var pages: PageStore
            private set
    }
}
