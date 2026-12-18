package io.github.wkusnierczyk.ferrata.partner

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** The partner's link (#82), the owner's picks 82.1 to 82.7 all A: what is kept, shown and accepted. */
class PartnerRulesTest {
    private val anna = Payload.Values("Anna", 359, 329, 1000L)

    @Test
    fun `the partner's values are kept with when they came, a late older one dropped`() {
        val heard = PartnerRules.take(null, anna, now = 50_000L)!!
        assertEquals(Heard(359, 329, 1000L, 50_000L), heard)
        assertNull("sent before the last", PartnerRules.take(heard, anna.copy(current = 1, at = 999L), now = 60_000L))
        assertEquals(Heard(300, 329, 1030L, 80_000L), PartnerRules.take(heard, anna.copy(current = 300, at = 1030L), now = 80_000L))
    }

    @Test
    fun `the age the watch gets counts from when they came, in whole seconds`() {
        val heard = Heard(359, 329, 1000L, 50_000L)
        assertEquals(0, PartnerRules.age(heard, 50_000L))
        assertEquals(12, PartnerRules.age(heard, 62_900L))
        assertEquals(0, PartnerRules.age(heard, 40_000L))
    }

    @Test
    fun `compared for 2 minutes after the last update (82_5 A)`() {
        val heard = Heard(359, 329, 1000L, 50_000L)
        assertTrue(PartnerRules.live(heard, 50_000L + PartnerRules.LIVE_MS - 1))
        assertFalse(PartnerRules.live(heard, 50_000L + PartnerRules.LIVE_MS))
        assertFalse(PartnerRules.live(null, 0L))
    }

    @Test
    fun `the card's line says how fresh the values are, or that the partner is out of reach`() {
        val heard = Heard(359, 329, 1000L, 0L)
        assertEquals("Live · 10 s ago", PartnerRules.freshness(heard, lost = false, now = 10_000L))
        assertEquals("Live · 1 min ago", PartnerRules.freshness(heard, lost = false, now = 90_000L))
        assertEquals("No update for 3 min", PartnerRules.freshness(heard, lost = false, now = 180_000L))
        assertEquals("Out of reach · last heard 3 min ago", PartnerRules.freshness(heard, lost = true, now = 180_000L))
        assertEquals("Out of reach", PartnerRules.freshness(null, lost = true, now = 0L))
        assertEquals("Linked · waiting for the first values", PartnerRules.freshness(null, lost = false, now = 0L))
    }

    @Test
    fun `a request is asked about while looking, accepted at once only from the partner when out of reach`() {
        val mate = Advert("Anna", "b2")
        assertEquals(Incoming.ASK, PartnerRules.incoming(Phase.LOOKING, null, mate))
        assertEquals(Incoming.ACCEPT, PartnerRules.incoming(Phase.LOST, "b2", mate))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.LOST, "b2", Advert("Anna", "c3")))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.LOST, "b2", null))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.LINKED, "b2", mate))
        assertEquals(Incoming.REJECT, PartnerRules.incoming(Phase.OFF, null, mate))
        assertEquals(Incoming.ASK, PartnerRules.incoming(Phase.LOOKING, null, null))
    }

    @Test
    fun `out of reach, only one of the two phones asks to link again, so their requests never cross`() {
        assertTrue(PartnerRules.asksAgain(mine = "a1", theirs = "b2"))
        assertFalse(PartnerRules.asksAgain(mine = "b2", theirs = "a1"))
    }

    @Test
    fun `the permissions Nearby needs, by Android version`() {
        assertEquals(listOf("android.permission.ACCESS_COARSE_LOCATION"), PartnerPermissions.needed(26))
        assertEquals(listOf("android.permission.ACCESS_FINE_LOCATION"), PartnerPermissions.needed(29))
        assertEquals(
            listOf(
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
}
