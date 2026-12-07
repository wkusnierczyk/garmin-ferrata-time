package io.github.wkusnierczyk.ferrata

import android.app.Application

/** Holds the app's settings for the process's life, for the activity and the service alike. */
class FerrataApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        settings = Settings(this)
    }

    companion object {
        lateinit var settings: Settings
            private set
    }
}
