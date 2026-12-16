// Ferrata's companion app for Android (#80): plays the watch's cues (#122) on the phone.
pluginManagement {
    // tools/android-dependency-verification.py's PLUGIN_REPOSITORIES lists these, in this order, to
    // check each plugin marker's copies (#257): keep the two in step.
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS
    repositories {
        google()
        // The Connect IQ Mobile SDK (com.garmin.connectiq:ciq-companion-app-sdk) is on Maven Central.
        mavenCentral()
    }
}

rootProject.name = "ferrata-companion"

include(":app")
