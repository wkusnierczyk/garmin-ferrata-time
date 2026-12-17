package io.github.wkusnierczyk.ferrata.watch

import org.junit.Assert.assertEquals
import org.junit.Test

class SubscribersTest {
    private val minute = 60_000L
    private val subscribers = Subscribers()

    @Test
    fun `a watch heard from lately is subscribed`() {
        subscribers.heard(1, 0)
        assertEquals(setOf(1L), subscribers.open(Subscribers.LEASE_MS))
        assertEquals(25 * minute, Subscribers.LEASE_MS)
    }

    @Test
    fun `a bye delivered ends it at once`() {
        subscribers.heard(1, 0)
        subscribers.gone(1)
        assertEquals(emptySet<Long>(), subscribers.open(minute))
    }

    @Test
    fun `a bye lost ends it once the renewals stop, after the lease`() {
        // Ferrata renews every ten minutes while the app listens (the watch's Phone.RENEW_MS).
        for (k in 0..3) subscribers.heard(1, k * 10 * minute)
        assertEquals(setOf(1L), subscribers.open(55 * minute))
        assertEquals(emptySet<Long>(), subscribers.open(30 * minute + Subscribers.LEASE_MS + 1))
    }

    @Test
    fun `an older watch, which never renews, gets it for the lease after its last hello or cue`() {
        subscribers.heard(1, 0)
        subscribers.heard(1, 20 * minute)
        assertEquals(setOf(1L), subscribers.open(40 * minute))
        assertEquals(emptySet<Long>(), subscribers.open(46 * minute))
    }

    @Test
    fun `reopening subscribes it again`() {
        subscribers.heard(1, 0)
        subscribers.gone(1)
        subscribers.heard(1, 5 * minute)
        assertEquals(setOf(1L), subscribers.open(6 * minute))
    }

    @Test
    fun `another watch stays subscribed`() {
        subscribers.heard(1, 0)
        subscribers.heard(2, 0)
        subscribers.gone(1)
        assertEquals(setOf(2L), subscribers.open(minute))
        subscribers.heard(2, 20 * minute)
        assertEquals(setOf(2L), subscribers.open(40 * minute))
    }

    @Test
    fun `a clock gone back ends it`() {
        subscribers.heard(1, 10 * minute)
        assertEquals(emptySet<Long>(), subscribers.open(minute))
    }
}
