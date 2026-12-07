package io.github.wkusnierczyk.ferrata.pages

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** The app's pages are the watch's (`source/PageSet.mc`), and the site has a picture of each. */
class PagesTest {
    // The tests run in companion/android/app; the repository's root is three levels up.
    private val root = generateSequence(File("").absoluteFile) { it.parentFile }
        .first { File(it, "manifest.xml").isFile && File(it, "Makefile").isFile }
    private val pageSet = File(root, "source/PageSet.mc").readText()

    private fun ids(name: String): List<String> {
        val body = Regex("""const $name = \[([^\]]*)\]""").find(pageSet)!!.groupValues[1]
        return Regex(""""([^"]+)"""").findAll(body).map { it.groupValues[1] }.toList()
    }

    @Test
    fun `the pages are F4 and the watch's cycle, in its order`() {
        assertEquals(listOf(Pages.F4) + ids("IDS"), Pages.APP)
    }

    @Test
    fun `the default set is the watch's`() {
        assertEquals(ids("DEFAULT"), Pages.DEFAULT)
    }

    @Test
    fun `the site has a still and an animation of every page but F4`() {
        Pages.APP.filter { it != Pages.F4 }.forEach { id ->
            assertTrue("still of $id", File(root, "docs/${Pages.still(id)}").isFile)
            assertTrue("animation of $id", File(root, "docs/${Pages.animation(id)}").isFile)
        }
    }

    @Test
    fun `every page has a title, a description and a group`() {
        Pages.ALL.forEach {
            assertTrue(it.id, it.title.isNotBlank() && it.summary.isNotBlank() && it.full.isNotBlank())
            assertTrue(it.id, it.group in Pages.GROUPS.indices)
        }
    }
}
