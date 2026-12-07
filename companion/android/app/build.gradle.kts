plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

android {
    // The code's namespace; the application id below is the one on Google Play.
    namespace = "io.github.wkusnierczyk.ferrata"
    // Compose 1.12 needs API 37 to compile against; the target stays at what Play requires.
    compileSdk = 37

    defaultConfig {
        // Google Play's id for the app (the owner's Play Console), permanent once a bundle is uploaded.
        applicationId = "app.ferrata"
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

    // The owner's upload key, from four properties in ~/.gradle/gradle.properties (README.md,
    // *Signing*); no key or password is in the repository. Without them the release is unsigned.
    val upload = listOf("STORE_FILE", "STORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD")
        .associateWith { providers.gradleProperty("FERRATA_UPLOAD_$it").orNull }
    val missing = upload.filterValues { it == null }.keys
    if (missing.size in 1 until upload.size) {
        throw GradleException("Upload signing: set all four FERRATA_UPLOAD_* properties; missing " +
            missing.joinToString { "FERRATA_UPLOAD_$it" })
    }
    signingConfigs {
        if (missing.isEmpty()) {
            create("upload") {
                storeFile = file(upload.getValue("STORE_FILE")!!)
                storePassword = upload.getValue("STORE_PASSWORD")
                keyAlias = upload.getValue("KEY_ALIAS")
                keyPassword = upload.getValue("KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        // The debug build is signed with Android's own debug key.
        release {
            signingConfig = signingConfigs.findByName("upload")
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
