package io.github.wkusnierczyk.ferrata.protocol

import com.garmin.android.connectiq.IQApp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * The app ids listened to match the watch apps' manifests and the Makefile's store betas, each beta
 * paired with the app it is the beta of (#311: Ferrata Beta is the development build's).
 */
class FerrataAppTest {
    // The tests run in companion/android/app; the repository's root is three levels up.
    private val root = generateSequence(File("").absoluteFile) { it.parentFile }
        .first { File(it, "manifest.xml").isFile && File(it, "Makefile").isFile }

    private fun manifestId(name: String): String =
        Regex("""<iq:application id="([^"]+)"""").find(File(root, name).readText())!!.groupValues[1]

    @Test
    fun `Ferrata, Ferrata Premium, Ferrata Demo and Ferrata Dev are the manifests' ids`() {
        assertEquals(manifestId("manifest.xml"), FerrataApp.FERRATA.id)
        assertEquals(manifestId("manifest-premium.xml"), FerrataApp.PREMIUM.id)
        assertEquals(manifestId("manifest-demo.xml"), FerrataApp.DEMO.id)
        assertEquals(manifestId("manifest-dev.xml"), FerrataApp.FERRATA_DEV.id)
    }

    /**
     * Each app's block in the Makefile, MANIFEST := then BETA_ID := before the next MANIFEST :=, as
     * manifest to beta id (empty for none). On one line each: Lite's and Premium's BETA_ID := are empty
     * until their betas' listings exist, and \s* would run on into the next line's word.
     */
    private fun betas(): Map<String, String> =
        Regex("""(?m)^MANIFEST[ \t]*:=[ \t]*(\S+)[ \t]*\n(?:(?!MANIFEST[ \t]*:=).*\n)*?BETA_ID[ \t]*:=[ \t]*(\S*)[ \t]*$""")
            .findAll(File(root, "Makefile").readText())
            .associate { it.groupValues[1] to it.groupValues[2] }

    @Test
    fun `each beta is the Makefile's BETA_ID beside its app's manifest`() {
        val betas = betas()
        assertEquals(setOf("manifest.xml", "manifest-premium.xml", "manifest-demo.xml", "manifest-dev.xml"), betas.keys)
        assertEquals(FerrataApp.FERRATA_BETA.id, betas["manifest-dev.xml"])
        assertEquals(FerrataApp.DEMO_BETA.id, betas["manifest-demo.xml"])
        // Ferrata Beta Lite's and Ferrata Beta Premium's (empty until the owner creates them): a beta
        // id set there must be listened to as well.
        listOf("manifest.xml", "manifest-premium.xml").forEach { manifest ->
            val id = betas.getValue(manifest)
            assertTrue("$manifest's beta $id is not listened to", id.isEmpty() || FerrataApp.fromId(id) != null)
        }
    }

    @Test
    fun `an id is found whatever its case`() {
        assertEquals(FerrataApp.FERRATA, FerrataApp.fromId(FerrataApp.FERRATA.id.uppercase()))
        assertEquals(FerrataApp.PREMIUM, FerrataApp.fromId(FerrataApp.PREMIUM.id.uppercase()))
    }

    @Test
    fun `an id is found in the SDK's form, upper case with no hyphens`() {
        // IQApp(id) keeps its id upper-cased, with white space and hyphens taken out (SDK 2.4.0), and
        // hands it back so with every message.
        FerrataApp.entries.forEach { app ->
            assertEquals(app, FerrataApp.fromId(app.id.uppercase().replace("-", "")))
            assertEquals(app, FerrataApp.fromId(IQApp(app.id).applicationId))
        }
    }

    @Test
    fun `of two installed, the edition shown first wins, then the public app`() {
        assertEquals(FerrataApp.DEMO, FerrataApp.shownFirst(listOf(FerrataApp.FERRATA, FerrataApp.DEMO)))
        assertEquals(FerrataApp.DEMO, FerrataApp.shownFirst(listOf(FerrataApp.DEMO, FerrataApp.FERRATA)))
        assertEquals(FerrataApp.PREMIUM, FerrataApp.shownFirst(listOf(FerrataApp.DEMO_BETA, FerrataApp.PREMIUM)))
        assertEquals(FerrataApp.PREMIUM, FerrataApp.shownFirst(listOf(FerrataApp.FERRATA_BETA, FerrataApp.PREMIUM)))
        assertEquals(FerrataApp.FERRATA_BETA, FerrataApp.shownFirst(listOf(FerrataApp.FERRATA_DEV, FerrataApp.FERRATA_BETA)))
        assertEquals(FerrataApp.FERRATA_DEV, FerrataApp.shownFirst(listOf(FerrataApp.FERRATA, FerrataApp.FERRATA_DEV)))
        assertEquals(FerrataApp.DEMO, FerrataApp.shownFirst(listOf(FerrataApp.DEMO_BETA, FerrataApp.DEMO)))
        assertEquals(null, FerrataApp.shownFirst(emptyList()))
    }

    @Test
    fun `each app is its edition's`() {
        assertEquals(
            mapOf(
                FerrataApp.PREMIUM to Edition.PREMIUM,
                FerrataApp.FERRATA to Edition.LITE,
                FerrataApp.FERRATA_BETA to Edition.PREMIUM,
                FerrataApp.FERRATA_DEV to Edition.PREMIUM,
                FerrataApp.DEMO to Edition.DEMO,
                FerrataApp.DEMO_BETA to Edition.DEMO,
            ),
            FerrataApp.entries.associateWith { it.edition },
        )
    }
}
