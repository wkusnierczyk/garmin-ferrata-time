package io.github.wkusnierczyk.ferrata.protocol

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

/** The app ids listened to match the watch apps' manifests and the Makefile's store betas. */
class FerrataAppTest {
    // The tests run in companion/android/app; the repository's root is three levels up.
    private val root = generateSequence(File("").absoluteFile) { it.parentFile }
        .first { File(it, "manifest.xml").isFile && File(it, "Makefile").isFile }

    private fun manifestId(name: String): String =
        Regex("""<iq:application id="([^"]+)"""").find(File(root, name).readText())!!.groupValues[1]

    @Test
    fun `Ferrata and Ferrata Demo are the manifests' ids`() {
        assertEquals(manifestId("manifest.xml"), FerrataApp.FERRATA.id)
        assertEquals(manifestId("manifest-demo.xml"), FerrataApp.DEMO.id)
    }

    @Test
    fun `the betas are the Makefile's BETA_ID`() {
        // On one line: Ferrata Premium's BETA_ID := is empty (no beta), and \s* would run on into the
        // next line's word.
        val betas = Regex("""(?m)^BETA_ID[ \t]*:=[ \t]*(\S+)[ \t]*$""").findAll(File(root, "Makefile").readText())
            .map { it.groupValues[1] }.toSet()
        assertEquals(betas, setOf(FerrataApp.FERRATA_BETA.id, FerrataApp.DEMO_BETA.id))
    }

    @Test
    fun `an id is found whatever its case`() {
        assertEquals(FerrataApp.FERRATA, FerrataApp.fromId(FerrataApp.FERRATA.id.uppercase()))
    }
}
