import com.android.build.api.artifact.SingleArtifact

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
        // The release workflow passes both from the tag (FERRATA_VERSION_NAME, FERRATA_VERSION_CODE;
        // README.md, *Signing*). Any other build has versionCode 1 and the version of the watch app's
        // manifest.xml, at the repository's root, so it follows the releases with nothing to bump
        // (#269); after a tooling-only release, which leaves the manifest as it was, it is the
        // version before it.
        versionCode = providers.gradleProperty("FERRATA_VERSION_CODE").orNull?.let {
            it.toIntOrNull()?.takeIf { code -> code > 0 }
                ?: throw GradleException("FERRATA_VERSION_CODE must be a positive whole number, not '$it'")
        } ?: 1
        versionName = providers.gradleProperty("FERRATA_VERSION_NAME").orNull ?: run {
            val manifest = rootProject.layout.projectDirectory.file("../../manifest.xml")
            val text = providers.fileContents(manifest).asText.orNull
                ?: throw GradleException("No FERRATA_VERSION_NAME, and no ${manifest.asFile} to read the version from")
            Regex("""<iq:application\b[^>]*\sversion="([^"]+)"""").find(text)?.groupValues?.get(1)
                ?: throw GradleException("No version on <iq:application> in ${manifest.asFile}")
        }
    }

    buildFeatures {
        compose = true
        buildConfig = true
        // A PR's test build's own name (-PdevName, below).
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // The owner's upload key, from properties in ~/.gradle/gradle.properties (README.md, *Signing*);
    // no key or password is in the repository. All four: the bundle is signed. The keystore and alias
    // without the passwords: the bundle stays unsigned, for the owner to sign with jarsigner, which
    // asks for the password. None: unsigned, as in CI. A blank value counts as not set.
    val upload = listOf("STORE_FILE", "STORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD")
        .associateWith { providers.gradleProperty("FERRATA_UPLOAD_$it").orNull?.takeIf(String::isNotBlank) }
    val missing = upload.filterValues { it == null }.keys
    val keyOnly = missing == setOf("STORE_PASSWORD", "KEY_PASSWORD")
    if (missing.size in 1 until upload.size && !keyOnly) {
        throw GradleException("Upload signing: set all four FERRATA_UPLOAD_* properties, or only the " +
            "store file and key alias; missing " + missing.joinToString { "FERRATA_UPLOAD_$it" })
    }
    if (keyOnly) {
        logger.lifecycle("Upload signing: no passwords set, so the bundle is unsigned. Sign it with: " +
            "jarsigner -keystore ${upload.getValue("STORE_FILE")} " +
            "app/build/outputs/bundle/release/app-release.aab ${upload.getValue("KEY_ALIAS")}")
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
            // "Ferrata Dev" (src/debug/res), or a PR's test build's own name: -PdevName="Ferrata Dev 319".
            providers.gradleProperty("devName").orNull?.let { name ->
                if (!name.startsWith("Ferrata Dev")) throw GradleException("devName must start with \"Ferrata Dev\", not '$name'")
                resValue("string", "app_name", name)
            }
        }
    }

    packaging {
        jniLibs {
            // LiteRT-LM's own library is for 64-bit phones only (#308), so LiteRT's 32-bit ARM libraries
            // would be dead weight there (the owner, 2026-12-18): left out, and the app still installs on
            // a 32-bit phone, where the import says the model can't load.
            excludes += listOf("lib/armeabi-v7a/libLiteRt*.so", "lib/armeabi-v7a/liblitert*.so")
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
    // The CPU only (#308; the owner, 2026-12-18): LiteRT's GPU accelerator, 4 MB a phone, is left out.
    implementation(libs.litertlm) {
        exclude(group = "com.google.ai.edge.litert", module = "litert-gpu")
    }
    // Page 34's partner (#82): Nearby Connections, phone to phone, with no server and no internet.
    implementation(libs.play.services.nearby)
    debugImplementation(libs.androidx.compose.ui.tooling)

    testImplementation(libs.junit4)
}

// The JVM tests read files at the repository's root: the manifests and the Makefile's BETA_IDs
// (FerrataAppTest), source/PageSet.mc and the site's stills and animations (PagesTest), and
// source/Sounds.mc (MomentTest). Declared as the test task's inputs, so that a change there reruns the
// tests instead of taking their result from the build cache (as CI did for #294's Makefile).
tasks.withType<Test>().configureEach {
    val repo = rootProject.layout.projectDirectory.dir("../..")
    inputs.files(
        repo.file("Makefile"),
        repo.file("manifest.xml"),
        repo.file("manifest-demo.xml"),
        repo.file("manifest-premium.xml"),
        repo.file("manifest-dev.xml"),
        repo.file("source/PageSet.mc"),
        repo.file("source/Sounds.mc"),
    ).withPropertyName("repositoryFiles").withPathSensitivity(PathSensitivity.RELATIVE)
    // The app's names, for AppNameTest.
    inputs.files(
        layout.projectDirectory.file("src/main/res/values/strings.xml"),
        layout.projectDirectory.file("src/debug/res/values/strings.xml"),
    ).withPropertyName("appNames").withPathSensitivity(PathSensitivity.RELATIVE)
    inputs.dir(repo.dir("docs/stills")).withPropertyName("stills").withPathSensitivity(PathSensitivity.RELATIVE)
    inputs.dir(repo.dir("docs/gifs")).withPropertyName("animations").withPathSensitivity(PathSensitivity.RELATIVE)
}

// No internet permission (#308; the owner, 2026-12-18): the privacy policy and Play's Data safety
// answers rest on it (store/android/play-console.md). LiteRT-LM and the libraries it brings declare
// none; should a library ever bring INTERNET into the merged manifest, assembling or bundling fails
// here, so it is seen and decided, not shipped.
abstract class NoInternet : DefaultTask() {
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val manifest: RegularFileProperty

    @TaskAction
    fun check() {
        val text = manifest.get().asFile.readText()
        if (Regex("""android\.permission\.INTERNET\b""").containsMatchIn(text)) {
            throw GradleException("The merged manifest ${manifest.get().asFile} asks for INTERNET; the app must not (#308)")
        }
    }
}

androidComponents {
    onVariants { variant ->
        val name = variant.name.replaceFirstChar(Char::uppercase)
        val check = tasks.register<NoInternet>("noInternet$name") {
            manifest.set(variant.artifacts.get(SingleArtifact.MERGED_MANIFEST))
        }
        tasks.matching { it.name == "assemble$name" || it.name == "bundle$name" }.configureEach { dependsOn(check) }
    }
}
