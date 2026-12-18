package io.github.wkusnierczyk.ferrata.watch

import io.github.wkusnierczyk.ferrata.protocol.FerrataApp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * [Presence] driven in the order SDK 2.4.0 delivers its events (#314, the reviews of PR #317): the
 * first registration's own status callback; `NOT_CONNECTED`, after the SDK has dropped the questions
 * still open; "not installed" for every app of a watch Garmin Connect cannot reach; `CONNECTED`; a
 * message before it; an answer that comes late, to the listener that replaced its own.
 */
class PresenceTest {
    /** The link's view of one watch, moved on as `WatchLink` does. */
    private class Link(var watch: Watch) {
        var asked = 0

        /** `WatchLink.askApps`: a new round of questions; returns it. */
        fun ask(): Int {
            asked++
            val (asking, round) = Presence.asking(watch)
            watch = asking
            return round
        }

        /** The device listener; asks again when the step says so, and returns the round, or null. */
        fun status(connected: Boolean): Int? {
            val step = Presence.status(watch, connected)
            watch = step.watch
            return if (step.ask) ask() else null
        }

        fun installed(app: FerrataApp, round: Int) {
            watch = Presence.installed(watch, app, round)
        }

        fun notInstalled(app: FerrataApp, round: Int, live: Boolean?) {
            watch = Presence.notInstalled(watch, app, round, live)
        }

        /** Every app answered "not installed", as of a watch Garmin Connect cannot reach. */
        fun noneInstalled(round: Int, live: Boolean?) = FerrataApp.entries.forEach { notInstalled(it, round, live) }
    }

    /** A watch the refresh found connected, with [apps] on it, asked about once. */
    private fun connected(vararg apps: FerrataApp): Pair<Link, Int> {
        val link = Link(Watch(1, "Fenix 8", connected = true))
        val round = link.ask()
        apps.forEach { link.installed(it, round) }
        return link to round
    }

    @Test
    fun `the first registration's own status callback is not a reconnect`() {
        val (link, _) = connected(FerrataApp.PREMIUM)
        assertNull(link.status(connected = true))
        val away = Link(Watch(2, "Venu", connected = false))
        assertNull(away.status(connected = false))
        assertEquals(1, link.asked)
        assertEquals(0, away.asked)
    }

    @Test
    fun `Bluetooth off keeps the set through every not-installed answer`() {
        val (link, round) = connected(FerrataApp.PREMIUM, FerrataApp.FERRATA)
        assertNull(link.status(connected = false))
        link.noneInstalled(round, live = false)
        link.noneInstalled(round, live = null)
        assertEquals(setOf(FerrataApp.PREMIUM, FerrataApp.FERRATA), link.watch.installedApps)
        assertFalse(link.watch.connected)
        assertNull(link.watch.runningApp)
    }

    @Test
    fun `a status Garmin Connect could not give removes nothing`() {
        val (link, round) = connected(FerrataApp.PREMIUM)
        link.notInstalled(FerrataApp.PREMIUM, round, live = null)
        link.notInstalled(FerrataApp.PREMIUM, round, live = false)
        assertEquals(FerrataApp.PREMIUM, link.watch.ferrata)
    }

    @Test
    fun `back in reach the apps are asked again, in a new round`() {
        val (link, round) = connected(FerrataApp.PREMIUM)
        link.status(connected = false)
        val again = link.status(connected = true)
        assertEquals(2, link.asked)
        assertNotEquals(round, again)
        assertTrue(link.watch.connected)
    }

    @Test
    fun `a message before CONNECTED does not stop the reconnect's questions`() {
        val (link, _) = connected(FerrataApp.PREMIUM)
        link.status(connected = false)
        link.watch = Presence.heard(link.watch, FerrataApp.PREMIUM)
        assertTrue(link.watch.connected)
        val again = link.status(connected = true)
        assertTrue(again != null)
        assertEquals(FerrataApp.PREMIUM, link.watch.runningApp)
    }

    @Test
    fun `a late offline answer does not remove what the reconnect confirmed`() {
        val (link, old) = connected(FerrataApp.PREMIUM)
        link.status(connected = false)
        val round = link.status(connected = true)!!
        link.installed(FerrataApp.PREMIUM, round)
        // The offline question's answer, come after the new listener replaced its own.
        link.notInstalled(FerrataApp.PREMIUM, round, live = true)
        link.notInstalled(FerrataApp.PREMIUM, old, live = true)
        assertEquals(FerrataApp.PREMIUM, link.watch.ferrata)
    }

    @Test
    fun `an answer of an earlier round removes nothing`() {
        val (link, old) = connected(FerrataApp.PREMIUM)
        link.ask()
        link.notInstalled(FerrataApp.PREMIUM, old, live = true)
        assertEquals(FerrataApp.PREMIUM, link.watch.ferrata)
    }

    @Test
    fun `an app removed while connected goes, at the next round`() {
        val (link, _) = connected(FerrataApp.PREMIUM, FerrataApp.FERRATA)
        val round = link.ask()
        link.installed(FerrataApp.FERRATA, round)
        link.notInstalled(FerrataApp.PREMIUM, round, live = true)
        assertEquals(FerrataApp.FERRATA, link.watch.ferrata)
        val last = link.ask()
        link.notInstalled(FerrataApp.FERRATA, last, live = true)
        assertNull(link.watch.ferrata)
    }

    @Test
    fun `an app removed while away goes once the reconnect asks`() {
        val (link, _) = connected(FerrataApp.PREMIUM, FerrataApp.FERRATA)
        link.status(connected = false)
        val round = link.status(connected = true)!!
        link.installed(FerrataApp.FERRATA, round)
        link.notInstalled(FerrataApp.PREMIUM, round, live = true)
        assertEquals(setOf(FerrataApp.FERRATA), link.watch.installedApps)
    }

    @Test
    fun `a watch not connected still learns of an app installed`() {
        val link = Link(Watch(1, "Fenix 8", connected = false))
        link.installed(FerrataApp.DEMO, 0)
        assertEquals(FerrataApp.DEMO, link.watch.ferrata)
    }
}
