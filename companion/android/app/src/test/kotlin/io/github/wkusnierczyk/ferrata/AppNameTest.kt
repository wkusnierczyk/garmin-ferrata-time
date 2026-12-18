package io.github.wkusnierczyk.ferrata

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * The app's name on the phone (the owner, 2026-12-18): the release build is "Ferrata", a debug build
 * never carries the plain product name, but "Ferrata Dev" (`src/debug/res`), or a PR's test build's own
 * name from `-PdevName`, which the build refuses unless it starts with "Ferrata Dev".
 */
class AppNameTest {
    private val app = generateSequence(File("").absoluteFile) { it.parentFile }
        .flatMap { sequenceOf(it, File(it, "app")) }
        .first { File(it, "src/main/res/values/strings.xml").isFile }

    private fun appName(sourceSet: String): String? =
        Regex("""<string name="app_name">([^<]*)</string>""")
            .find(File(app, "src/$sourceSet/res/values/strings.xml").readText())?.groupValues?.get(1)

    @Test
    fun `the release build is Ferrata, a debug build Ferrata Dev`() {
        assertEquals("Ferrata", appName("main"))
        assertTrue(appName("debug").orEmpty().startsWith("Ferrata Dev"))
        // No other build type or flavour gives a name of its own.
        val named = File(app, "src").listFiles().orEmpty().filter { File(it, "res/values/strings.xml").isFile }.map { it.name }.sorted()
        assertEquals(listOf("debug", "main"), named)
    }

    @Test
    fun `a PR's test build's name must start with Ferrata Dev`() {
        val gradle = File(app, "build.gradle.kts").readText()
        assertTrue(Regex("""gradleProperty\("devName"\)""").containsMatchIn(gradle))
        assertTrue(gradle.contains("""if (!name.startsWith("Ferrata Dev")) throw GradleException"""))
    }
}
