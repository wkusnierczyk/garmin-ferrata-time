plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

android {
    // The application id is permanent once the app is on Google Play (the owner's Play Console).
    namespace = "io.github.wkusnierczyk.ferrata"
    // Compose 1.12 needs API 37 to compile against; the target stays at what Play requires.
    compileSdk = 37

    defaultConfig {
        applicationId = "io.github.wkusnierczyk.ferrata"
        minSdk = 26
        // Google Play requires API 36 for new apps since 31 August 2026.
        targetSdk = 36
        versionCode = 1
        versionName = "0.3.0"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildTypes {
        // No signing config here: the release is signed by the owner (README.md, *Signing*); no key
        // is in the repository. The debug build is signed with Android's own debug key.
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
        debug {
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-debug"
        }
    }

    testOptions {
        // android.util.Log and the like return defaults in the JVM tests rather than throw.
        unitTests.isReturnDefaultValues = true
    }
}

dependencies {
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.material.icons)
    implementation(libs.androidx.compose.ui.tooling.preview)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.androidx.core.ktx)
    implementation(libs.connectiq)
    debugImplementation(libs.androidx.compose.ui.tooling)

    testImplementation(libs.junit4)
}
