package io.github.wkusnierczyk.ferrata.protocol

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The phone app by edition (#296): Lite gets the cues, Premium and the Demo every feature; nothing the
 * phone sends Lite changes it beyond the handshake.
 */
class EditionTest {
    @Test
    fun `Lite gets the cues and nothing else`() {
        assertEquals(setOf(PhoneFeature.CUES), PhoneFeature.entries.filter { Edition.LITE.offers(it) }.toSet())
    }

    @Test
    fun `Premium and the Demo get every feature`() {
        PhoneFeature.entries.forEach {
            assertTrue("$it", Edition.PREMIUM.offers(it))
            assertTrue("$it", Edition.DEMO.offers(it))
        }
    }

    @Test
    fun `Say what's ahead, the pages, the battery, voice mode and the partner are Premium's`() {
        assertEquals(
            setOf(PhoneFeature.SAY_AHEAD, PhoneFeature.PAGES, PhoneFeature.BATTERY, PhoneFeature.VOICE, PhoneFeature.PARTNER),
            PhoneFeature.entries.filter { it.premium }.toSet(),
        )
    }

    @Test
    fun `with no Ferrata known, every feature shows as it is`() {
        PhoneFeature.entries.forEach { assertTrue("$it", it.shownFor(null)) }
        assertFalse(PhoneFeature.PAGES.shownFor(Edition.LITE))
        assertTrue(PhoneFeature.CUES.shownFor(Edition.LITE))
    }

    @Test
    fun `Lite takes the handshake, without the request for what's ahead`() {
        assertEquals(Messages.hello(), Outgoing.to(Edition.LITE, Messages.hello(ahead = true)))
        assertEquals(Messages.hello(), Outgoing.to(Edition.LITE, Messages.hello()))
        assertEquals(Messages.bye(), Outgoing.to(Edition.LITE, Messages.bye()))
    }

    @Test
    fun `Lite takes no page list, no battery, and nothing the phone does not know`() {
        assertNull(Outgoing.to(Edition.LITE, Messages.pages(listOf("F4", "1"))))
        assertNull(Outgoing.to(Edition.LITE, Messages.battery(57, 3.5f)))
        assertNull(Outgoing.to(Edition.LITE, mapOf("t" to "settings", "v" to 1, "premium" to true)))
        assertNull(Outgoing.to(Edition.LITE, mapOf("v" to 1)))
    }

    @Test
    fun `Lite's handshake carries nothing but its type and version`() {
        val hello = Messages.hello(ahead = true) + ("premium" to true)
        assertEquals(mapOf("t" to "hello", "v" to 1), Outgoing.to(Edition.LITE, hello))
    }

    @Test
    fun `Premium and the Demo take every message as it is`() {
        val all = listOf(
            Messages.hello(ahead = true), Messages.hello(), Messages.bye(),
            Messages.pages(listOf("F4", "1")), Messages.battery(57, 3.5f),
        )
        listOf(Edition.PREMIUM, Edition.DEMO).forEach { edition ->
            all.forEach { assertEquals("$edition", it, Outgoing.to(edition, it)) }
        }
    }

    @Test
    fun `an app's edition comes from its id, and an id not Ferrata's is treated as Lite`() {
        assertEquals(Edition.PREMIUM, Edition.of(FerrataApp.PREMIUM.id))
        // Ferrata Beta and Ferrata Dev are the development build, Premium's code: the switch's Lite
        // side is the watch's to keep (#311).
        assertEquals(Edition.PREMIUM, Edition.of(FerrataApp.FERRATA_BETA.id))
        assertEquals(Edition.PREMIUM, Edition.of(FerrataApp.FERRATA_DEV.id))
        assertEquals(Edition.DEMO, Edition.of(FerrataApp.DEMO.id.uppercase()))
        assertEquals(Edition.LITE, Edition.of("00000000-0000-0000-0000-000000000000"))
        // The SDK's form, upper case with no hyphens, as Garmin Connect hands it over.
        assertEquals(Edition.PREMIUM, Edition.of("EA5A762A838B4802B6FC31595110D76F"))
        assertEquals(Edition.DEMO, Edition.of(FerrataApp.DEMO_BETA.id.replace("-", "")))
    }

    @Test
    fun `a reply is made only for an edition that takes it`() {
        var made = 0
        val reply = { made++; Messages.battery(57, 3.5f) }
        assertNull(Edition.LITE.only(PhoneFeature.BATTERY, reply))
        assertEquals(0, made)
        assertEquals(Messages.battery(57, 3.5f), Edition.PREMIUM.only(PhoneFeature.BATTERY, reply))
        assertEquals(Messages.battery(57, 3.5f), Edition.DEMO.only(PhoneFeature.BATTERY, reply))
        assertEquals(2, made)
    }

    @Test
    fun `Premium is shown before the Demo, and the Demo before Lite`() {
        assertEquals(listOf(Edition.PREMIUM, Edition.DEMO, Edition.LITE), Edition.entries.sortedBy { it.shownRank })
    }

    @Test
    fun `Lite takes nothing of voice mode (#232), not even Speak in the hello`() {
        assertEquals(Messages.hello(), Outgoing.to(Edition.LITE, Messages.hello(ahead = true, ask = true)))
        listOf(Messages.listening(true, 1), Messages.heard("what's next", 1), Messages.notHeard("nomatch", 1), Messages.ask("exit", 1))
            .forEach { assertNull("$it", Outgoing.to(Edition.LITE, it)) }
        listOf(Edition.PREMIUM, Edition.DEMO).forEach { edition ->
            assertEquals(Messages.ask("exit", 1), Outgoing.to(edition, Messages.ask("exit", 1)))
            assertEquals(Messages.hello(ask = true), Outgoing.to(edition, Messages.hello(ask = true)))
        }
    }

    @Test
    fun `Lite takes nothing of the partner (#82), not even the hello's ask for rates`() {
        assertEquals(Messages.hello(), Outgoing.to(Edition.LITE, Messages.hello(partner = true)))
        listOf(Messages.partner(359, 329, 12), Messages.partner(null, null, 0), Messages.partnerGone())
            .forEach { assertNull("$it", Outgoing.to(Edition.LITE, it)) }
        listOf(Edition.PREMIUM, Edition.DEMO).forEach { edition ->
            assertEquals(Messages.hello(partner = true), Outgoing.to(edition, Messages.hello(partner = true)))
            assertEquals(Messages.partnerGone(), Outgoing.to(edition, Messages.partnerGone()))
        }
        assertTrue(PhoneFeature.PARTNER.premium)
        assertFalse(PhoneFeature.PARTNER.shownFor(Edition.LITE))
        assertTrue(PhoneFeature.PARTNER.shownFor(Edition.DEMO))
    }
}
