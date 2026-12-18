package io.github.wkusnierczyk.ferrata.partner

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** The partner's link (#82), the owner's picks 82.1 to 82.7 all A: what is kept, shown and accepted. */
class PartnerRulesTest {
    private val anna = Payload.Values(359, 329, 10L)

    @Test
    fun `the partner's values are kept with when they came, an older or repeated one dropped`() {
        val heard = PartnerRules.take(null, anna, now = 50_000L)!!
        assertEquals(Heard(359, 329, 10L, 50_000L), heard)
        assertNull("sent before the last", PartnerRules.take(heard, anna.copy(current = 1, seq = 9L), now = 60_000L))
        assertNull("the same again", PartnerRules.take(heard, anna.copy(seq = 10L), now = 60_000L))
        assertEquals(Heard(300, 329, 11L, 80_000L), PartnerRules.take(heard, anna.copy(current = 300, seq = 11L), now = 80_000L))
    }

    @Test
    fun `the age the watch gets counts from when they came, in whole seconds`() {
        val heard = Heard(359, 329, 1L, 50_000L)
        assertEquals(0, PartnerRules.age(heard, 50_000L))
        assertEquals(12, PartnerRules.age(heard, 62_900L))
        assertEquals(0, PartnerRules.age(heard, 40_000L))
    }

    @Test
    fun `compared for 2 minutes after the last update (82_5 A)`() {
        val heard = Heard(359, 329, 1L, 50_000L)
        assertTrue(PartnerRules.live(heard, 50_000L + PartnerRules.LIVE_MS - 1))
        assertFalse(PartnerRules.live(heard, 50_000L + PartnerRules.LIVE_MS))
        assertFalse(PartnerRules.live(null, 0L))
    }

    @Test
    fun `the card's line says how fresh the values are, or that the partner is out of reach`() {
        val heard = Heard(359, 329, 1L, 0L)
        assertEquals("Live · 10 s ago", PartnerRules.freshness(heard, lost = false, now = 10_000L))
        assertEquals("Live · 1 min ago", PartnerRules.freshness(heard, lost = false, now = 90_000L))
        assertEquals("No update for 3 min", PartnerRules.freshness(heard, lost = false, now = 180_000L))
        assertEquals("Out of reach · last heard 3 min ago", PartnerRules.freshness(heard, lost = true, now = 180_000L))
        assertEquals("Out of reach", PartnerRules.freshness(null, lost = true, now = 0L))
        assertEquals("Linked · waiting for the first values", PartnerRules.freshness(null, lost = false, now = 0L))
    }

    @Test
    fun `a request is asked about while looking, authenticated when out of reach, turned down otherwise`() {
        assertEquals(Incoming.ASK, PartnerRules.incoming(Phase.LOOKING, Advert.Looking("ab3d")))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.LOOKING, null))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.LOOKING, Advert.Back("a1", "b2")))
        assertEquals(Incoming.AUTHENTICATE, PartnerRules.incoming(Phase.LOST, null))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.LINKED, Advert.Looking("ab3d")))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.OFF, Advert.Looking("ab3d")))
    }

    @Test
    fun `the phones found are listed once each, at most a handful`() {
        var list = emptyList<Found>()
        repeat(20) { list = PartnerRules.found(list, Found("e$it", "t$it")) }
        assertEquals(PartnerRules.FOUND_MAX, list.size)
        list = PartnerRules.found(listOf(Found("e1", "aaaa")), Found("e1", "bbbb"))
        assertEquals(listOf(Found("e1", "bbbb")), list)
    }

    @Test
    fun `out of reach, the phone looks in bursts, resting between them`() {
        assertTrue(PartnerRules.burst(0L))
        assertTrue(PartnerRules.burst(PartnerRules.BURST_MS - 1))
        assertFalse(PartnerRules.burst(PartnerRules.BURST_MS))
        assertTrue(PartnerRules.burst(PartnerRules.BURST_MS + PartnerRules.REST_MS))
        assertTrue(PartnerRules.LOOK_MS <= 5 * 60_000L)
    }

    @Test
    fun `the permissions Nearby needs, by Android version, coarse with fine on Android 12`() {
        assertEquals(listOf("android.permission.ACCESS_COARSE_LOCATION"), PartnerPermissions.needed(26))
        assertEquals(listOf("android.permission.ACCESS_FINE_LOCATION"), PartnerPermissions.needed(29))
        assertEquals(
            listOf(
                "android.permission.ACCESS_COARSE_LOCATION",
                "android.permission.ACCESS_FINE_LOCATION",
                "android.permission.BLUETOOTH_SCAN",
                "android.permission.BLUETOOTH_ADVERTISE",
                "android.permission.BLUETOOTH_CONNECT",
            ),
            PartnerPermissions.needed(32),
        )
        assertEquals(
            listOf(
                "android.permission.BLUETOOTH_SCAN",
                "android.permission.BLUETOOTH_ADVERTISE",
                "android.permission.BLUETOOTH_CONNECT",
                "android.permission.NEARBY_WIFI_DEVICES",
            ),
            PartnerPermissions.needed(36),
        )
        assertTrue(PartnerPermissions.location(30))
        assertFalse(PartnerPermissions.location(33))
    }

    @Test
    fun `on Android 12, a retry asks coarse with fine again, even with approximate location granted`() {
        val coarse = "android.permission.ACCESS_COARSE_LOCATION"
        val fine = "android.permission.ACCESS_FINE_LOCATION"
        val bt = PartnerPermissions.needed(31).filter { it.contains("BLUETOOTH") }.toSet()
        assertEquals(listOf(coarse, fine), PartnerPermissions.toAsk(31, granted = setOf(coarse) + bt))
        assertEquals(emptyList<String>(), PartnerPermissions.toAsk(31, granted = setOf(coarse, fine) + bt))
        assertEquals(listOf("android.permission.BLUETOOTH_SCAN"), PartnerPermissions.toAsk(31, granted = setOf(coarse, fine) + bt - "android.permission.BLUETOOTH_SCAN"))
        assertEquals(listOf(fine), PartnerPermissions.toAsk(30, granted = emptySet()))
    }
}
