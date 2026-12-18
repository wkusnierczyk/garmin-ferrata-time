package io.github.wkusnierczyk.ferrata.partner

import io.github.wkusnierczyk.ferrata.protocol.Messages
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The partner's link as a state machine (#82; the reviews of PR #321, round 2), driven in Nearby's
 * event order: two machines, Alex's and Anna's, whose sends the test carries from one to the other.
 * Every decision is here: the phases, the 3-minute limit, the confirmation, early payloads, the
 * greeting and the key, the values and the watch's throttle, out of reach (who searches, the bursts,
 * the adverts, the proof and its deadline, failures and refused adverts), and the end.
 */
class PartnerMachineTest {
    private class Clock(var elapsed: Long = 1_000_000L, var wall: Long = 1_766_000_000_000L)

    /** A machine whose random halves, nonces and salts are [prefix] and a count, in hex, 32 long. */
    private fun machine(clock: Clock, prefix: Char, tag: String): PartnerMachine {
        var n = 0
        return PartnerMachine(
            elapsed = { clock.elapsed },
            wall = { clock.wall },
            newHalf = { (prefix.toString().repeat(28) + "%04x".format(n++)) },
            newTag = { tag },
        )
    }

    private val token = ByteArray(32) { it.toByte() }

    /** Alex's machine sees Anna's phone as "eB…", hers sees his as "eA…". */
    private inner class Two(val clock: Clock = Clock()) {
        val alex = machine(clock, 'a', "AAAA")
        val anna = machine(clock, 'b', "BBBB")

        /** Carries each send to the other machine, and its replies back, until none is left; the rest returned. */
        fun relay(fromAlex: Boolean, effects: List<Effect>): List<Effect> {
            val rest = mutableListOf<Effect>()
            effects.forEach { e ->
                if (e is Effect.Send) {
                    val to = if (fromAlex) anna else alex
                    val endpoint = if (fromAlex) e.endpoint.replace("eB", "eA") else e.endpoint.replace("eA", "eB")
                    rest += relay(!fromAlex, to.payload(endpoint, e.text))
                } else {
                    rest += e
                }
            }
            return rest
        }

        /** Both find, Alex picks Anna, both accept; Alex's connection comes up first, so Anna gets his greeting early. */
        fun link() {
            alex.find("Alex", listening = true)
            anna.find("Anna", listening = true)
            alex.found("eB", Advert.looking("BBBB"))
            assertEquals(listOf(Effect.Request(Advert.looking("AAAA"), "eB")), alex.pick(Found("eB", "BBBB")))
            alex.initiated("eB", Advert.looking("BBBB"), "1234", incoming = false, token = token)
            anna.initiated("eA", Advert.looking("AAAA"), "1234", incoming = true, token = token)
            assertEquals("1234", anna.state.confirm?.digits)
            alex.accept()
            anna.accept()
            relay(true, alex.result("eB", ok = true))
            relay(false, anna.result("eA", ok = true))
        }

        /** Both lose each other; Anna's advert, Alex finds it, and they connect again on [t]. Returns Anna's advert. */
        fun backInReach(t: ByteArray = token, alexToken: ByteArray = t): String {
            val advert = annaAdvert()
            val request = alex.found("eB2", advert)
            assertTrue(request.contains(Effect.Request(Advert.RECONNECT, "eB2")))
            anna.initiated("eA2", Advert.RECONNECT, "5678", incoming = true, token = t)
            alex.initiated("eB2", advert, "5678", incoming = false, token = alexToken)
            relay(true, alex.result("eB2", ok = true))
            relay(false, anna.result("eA2", ok = true))
            return advert
        }

        fun lose() {
            alex.disconnected("eB")
            anna.disconnected("eA")
        }

        fun annaAdvert(): String = anna.lastAdvert!!
    }

    private fun List<Effect>.watch() = filterIsInstance<Effect.ToWatch>().map { it.message }

    @Test
    fun `looking advertises only a code, lists the phones found, and stops after 3 minutes`() {
        val clock = Clock()
        val m = machine(clock, 'a', "AAAA")
        assertTrue("not while not listening", m.find("Alex", listening = false).isEmpty())
        val e = m.find("Alex", listening = true)
        assertTrue(e.contains(Effect.Advertise("FAAAA")))
        assertTrue(e.contains(Effect.Discover))
        val look = e.filterIsInstance<Effect.Timer>().single { it.kind == TimerKind.LOOK }
        assertEquals(PartnerRules.LOOK_MS, look.delayMs)
        m.found("e1", "FBBBB")
        m.found("e2", "Anna")
        m.found("e3", "FAAAA")
        assertEquals("only another phone's code", listOf(Found("e1", "BBBB")), m.state.found)
        val stop = m.timer(TimerKind.LOOK, look.token)
        assertTrue(stop.contains(Effect.Quiet))
        assertTrue(m.state.paused)
        assertTrue("a stale timer does nothing", m.timer(TimerKind.LOOK, look.token).isEmpty())
        assertTrue(m.lookAgain(listening = true).contains(Effect.Discover))
        assertFalse(m.state.paused)
    }

    @Test
    fun `an open confirmation does not lift the 3-minute limit, and Cancel leaves it stopped`() {
        val m = machine(Clock(), 'a', "AAAA")
        val look = m.find("Alex", listening = true).filterIsInstance<Effect.Timer>().single()
        m.initiated("eB", "FBBBB", "1234", incoming = true, token = token)
        assertNotNull(m.state.confirm)
        assertTrue(m.timer(TimerKind.LOOK, look.token).contains(Effect.Quiet))
        assertTrue(m.state.paused)
        assertNotNull("the dialog stays", m.state.confirm)
        m.accept()
        val cancel = m.cancel()
        assertTrue(cancel.contains(Effect.Reject("eB")))
        assertTrue("after Accept the connection is cut", cancel.contains(Effect.Disconnect("eB")))
        assertTrue("and cut should it come up", m.result("eB", ok = true).contains(Effect.Disconnect("eB")))
        assertEquals(Phase.LOOKING, m.state.phase)
        assertTrue(m.state.paused)
    }

    @Test
    fun `leaving the app stops looking and turns down an open confirmation`() {
        val m = machine(Clock(), 'a', "AAAA")
        m.find("Alex", listening = true)
        m.initiated("eB", "FBBBB", "1234", incoming = true, token = token)
        m.accept()
        val e = m.leave()
        assertTrue(e.contains(Effect.Quiet))
        assertTrue(e.contains(Effect.Disconnect("eB")))
        assertNull(m.state.confirm)
        assertTrue(m.state.paused)
    }

    @Test
    fun `a second request while one is asked about, or one not from a looking phone, is turned down`() {
        val m = machine(Clock(), 'a', "AAAA")
        m.find("Alex", listening = true)
        m.initiated("eB", "FBBBB", "1234", incoming = true, token = token)
        assertEquals(listOf(Effect.Reject("eC")), m.initiated("eC", "FCCCC", "9999", incoming = true, token = token))
        assertEquals(listOf(Effect.Reject("eD")), m.initiated("eD", "Anna", "9999", incoming = true, token = token))
    }

    @Test
    fun `linked, the greeting fixes the name and makes the key, even one that came before the connection did`() {
        val two = Two()
        two.link()
        assertEquals(Phase.LINKED, two.alex.state.phase)
        assertEquals("Anna", two.alex.state.mate?.name)
        assertEquals("Alex", two.anna.state.mate?.name)
        assertTrue(two.alex.linked)
        // Alex's half sorts first: Alex searches when out of reach, Anna advertises.
        assertEquals(true, two.alex.state.mate?.searcher)
        assertEquals(false, two.anna.state.mate?.searcher)
        // Another greeting renames no one.
        two.alex.payload("eB", Wire.hi("Mallory", "c".repeat(32)))
        assertEquals("Anna", two.alex.state.mate?.name)
    }

    @Test
    fun `the values go to the partner with a sequence number, and to the watch at most every 10 s, the latest kept`() {
        val two = Two()
        two.link()
        val first = two.relay(false, two.anna.mine(300, 280))
        assertEquals(listOf(Messages.partner(300, 280, 0)), first.watch())
        two.clock.elapsed += 3_000
        val second = two.relay(false, two.anna.mine(310, 281))
        assertTrue("held back", second.watch().isEmpty())
        val wait = second.filterIsInstance<Effect.Timer>().single { it.kind == TimerKind.WATCH }
        assertEquals(PartnerRules.WATCH_MS - 3_000, wait.delayMs)
        two.clock.elapsed += 2_000
        assertTrue("one timer at a time", two.relay(false, two.anna.mine(320, 282)).filterIsInstance<Effect.Timer>().isEmpty())
        two.clock.elapsed += 5_000
        assertEquals("the latest, aged", listOf(Messages.partner(320, 282, 5)), two.alex.timer(TimerKind.WATCH, wait.token).watch())
        assertEquals(Heard(320, 282, 3L, two.clock.elapsed - 5_000), two.alex.state.heard)
    }

    @Test
    fun `a watch update held back when the partner drops out still goes, and the next ones too`() {
        val two = Two()
        two.link()
        two.relay(false, two.anna.mine(300, 280))
        two.clock.elapsed += 1_000
        val wait = two.relay(false, two.anna.mine(310, 281)).filterIsInstance<Effect.Timer>().single { it.kind == TimerKind.WATCH }
        two.lose()
        two.clock.elapsed += 9_000
        assertEquals(listOf(Messages.partner(310, 281, 9)), two.alex.timer(TimerKind.WATCH, wait.token).watch())
        two.backInReach()
        two.clock.elapsed += 20_000
        assertEquals(listOf(Messages.partner(320, 282, 0)), two.relay(false, two.anna.mine(320, 282)).watch())
    }

    @Test
    fun `out of reach, one searches and the other advertises, in bursts, and they link again once both proved the key`() {
        val two = Two()
        two.link()
        val alexLost = two.alex.disconnected("eB")
        val annaLost = two.anna.disconnected("eA")
        assertEquals(Phase.LOST, two.alex.state.phase)
        assertTrue(alexLost.contains(Effect.Discover))
        assertFalse(alexLost.any { it is Effect.Advertise })
        val advert = annaLost.filterIsInstance<Effect.Advertise>().single().name
        assertTrue("no name, no code", Advert.parse(advert) is Advert.Back)
        assertTrue(annaLost.any { it is Effect.Timer && it.kind == TimerKind.BURST && it.delayMs == PartnerRules.BURST_MS })
        // Values from the connection being proved, before the proof, are not taken.
        two.backInReach()
        assertEquals(Phase.LINKED, two.alex.state.phase)
        assertEquals(Phase.LINKED, two.anna.state.phase)
        assertEquals("eB2", two.alex.state.mate?.endpoint)
        assertEquals(listOf(Messages.partner(300, 280, 0)), two.relay(false, two.anna.mine(300, 280)).watch())
    }

    @Test
    fun `no value is taken from a connection before its proof, and only one nonce is answered`() {
        val two = Two()
        two.link()
        two.lose()
        val advert = two.annaAdvert()
        two.alex.found("eB2", advert)
        two.alex.initiated("eB2", advert, "5678", incoming = false, token = token)
        val nonce = two.alex.result("eB2", ok = true).filterIsInstance<Effect.Send>().single()
        assertTrue(nonce.text.contains("\"nonce\""))
        assertTrue(two.alex.payload("eB2", Wire.values(1, 1, 99L)).isEmpty())
        assertNull(two.alex.state.heard)
        val answered = two.alex.payload("eB2", Wire.nonce("c".repeat(32)))
        assertEquals(1, answered.filterIsInstance<Effect.Send>().size)
        assertTrue("a second nonce is not answered", two.alex.payload("eB2", Wire.nonce("d".repeat(32))).isEmpty())
        assertEquals(Phase.LOST, two.alex.state.phase)
    }

    @Test
    fun `a relay in the middle fails the proof, is cut, its advert refused, and the phone looks again`() {
        val two = Two()
        two.link()
        two.lose()
        val advert = two.backInReach(t = token, alexToken = ByteArray(32) { 7 })
        assertEquals(Phase.LOST, two.alex.state.phase)
        assertEquals(Phase.LOST, two.anna.state.phase)
        assertTrue("the same advert is not tried again", two.alex.found("eB3", advert).none { it is Effect.Request })
    }

    @Test
    fun `a replayed advert from a third phone is refused once its proof does not come, and the partner's next one is taken`() {
        val two = Two()
        two.link()
        two.lose()
        val old = two.annaAdvert()
        val request = two.alex.found("eC", old)
        val proof = request.filterIsInstance<Effect.Timer>().single { it.kind == TimerKind.PROOF }
        assertTrue(PartnerRules.PROOF_MS <= 10_000L)
        two.alex.initiated("eC", old, "0000", incoming = false, token = token)
        two.alex.result("eC", ok = true)
        val failed = two.alex.timer(TimerKind.PROOF, proof.token)
        assertTrue(failed.contains(Effect.Disconnect("eC")))
        assertTrue("back through looking", failed.contains(Effect.Discover))
        assertTrue("and its burst's end set again", failed.any { it is Effect.Timer && it.kind == TimerKind.BURST })
        assertTrue(two.alex.found("eC2", old).none { it is Effect.Request })
        // Anna advertises a fresh salt at her next burst: Alex takes that one.
        two.clock.elapsed += PartnerRules.BURST_MS + PartnerRules.REST_MS
        val fresh = two.anna.timer(TimerKind.BURST, two.anna.burstToken).filterIsInstance<Effect.Advertise>().single().name
        assertFalse(fresh == old)
        assertTrue(two.alex.found("eB4", fresh).contains(Effect.Request(Advert.RECONNECT, "eB4")))
    }

    @Test
    fun `a request that never completes frees the advertising phone after PROOF_MS, which advertises again at once`() {
        val two = Two()
        two.link()
        two.lose()
        val e = two.anna.initiated("eX", Advert.RECONNECT, "0000", incoming = true, token = token)
        assertTrue(e.contains(Effect.Accept("eX")))
        val deadline = e.filterIsInstance<Effect.Timer>().single { it.kind == TimerKind.PROOF }
        assertEquals(PartnerRules.PROOF_MS, deadline.delayMs)
        assertEquals("one connection proved at a time", listOf(Effect.Reject("eY")),
            two.anna.initiated("eY", Advert.RECONNECT, "0000", incoming = true, token = token))
        val failed = two.anna.timer(TimerKind.PROOF, deadline.token)
        assertTrue(failed.contains(Effect.Disconnect("eX")))
        assertTrue("advertises again at once", failed.any { it is Effect.Advertise })
    }

    @Test
    fun `a missing or short authentication token is refused`() {
        val two = Two()
        two.link()
        two.lose()
        assertEquals(listOf(Effect.Reject("eX")), two.anna.initiated("eX", Advert.RECONNECT, "0000", incoming = true, token = null))
        assertEquals(listOf(Effect.Reject("eY")), two.anna.initiated("eY", Advert.RECONNECT, "0000", incoming = true, token = ByteArray(4)))
    }

    @Test
    fun `a failed request or connection goes back through looking, the burst timer kept`() {
        val two = Two()
        two.link()
        two.lose()
        val advert = two.annaAdvert()
        two.alex.found("eB2", advert)
        val failed = two.alex.requestFailed("eB2")
        assertTrue(failed.contains(Effect.Discover))
        assertTrue(failed.any { it is Effect.Timer && it.kind == TimerKind.BURST })
        assertTrue("that advert refused", two.alex.found("eB3", advert).none { it is Effect.Request })
    }

    @Test
    fun `out of reach, the searching phone rests between bursts`() {
        val two = Two()
        two.link()
        val lost = two.alex.disconnected("eB")
        val burst = lost.filterIsInstance<Effect.Timer>().single { it.kind == TimerKind.BURST }
        two.clock.elapsed += PartnerRules.BURST_MS
        val rest = two.alex.timer(TimerKind.BURST, burst.token)
        assertTrue(rest.contains(Effect.Quiet))
        assertFalse(rest.contains(Effect.Discover))
        val next = rest.filterIsInstance<Effect.Timer>().single { it.kind == TimerKind.BURST }
        assertEquals(PartnerRules.REST_MS, next.delayMs)
        two.clock.elapsed += PartnerRules.REST_MS
        assertTrue(two.alex.timer(TimerKind.BURST, next.token).contains(Effect.Discover))
    }

    @Test
    fun `lost before the greeting came, with nothing to find the partner by, the link ends`() {
        val m = machine(Clock(), 'a', "AAAA")
        m.find("Alex", listening = true)
        m.initiated("eB", "FBBBB", "1234", incoming = false, token = token)
        m.accept()
        m.result("eB", ok = true)
        val e = m.disconnected("eB")
        assertEquals(Phase.OFF, m.state.phase)
        assertTrue(e.watch().contains(Messages.partnerGone()))
    }

    @Test
    fun `Stop sharing tells the partner and the watch, and the partner's phone stops too`() {
        val two = Two()
        two.link()
        val stop = two.alex.stop()
        assertTrue(stop.contains(Effect.Send("eB", Wire.end())))
        assertTrue(stop.watch().contains(Messages.partnerGone()))
        assertTrue(stop.contains(Effect.HelloChanged))
        assertEquals(Phase.OFF, two.alex.state.phase)
        assertFalse(two.alex.linked)
        val told = two.anna.payload("eA", Wire.end())
        assertEquals(Phase.OFF, two.anna.state.phase)
        assertEquals("Alex stopped sharing", two.anna.state.problem)
        assertTrue(told.watch().contains(Messages.partnerGone()))
    }

    @Test
    fun `payloads from another endpoint, or while not linked, are dropped`() {
        val two = Two()
        two.link()
        assertTrue(two.alex.payload("eZ", Wire.values(1, 1, 50L)).isEmpty())
        assertTrue(two.alex.payload("eZ", Wire.end()).isEmpty())
        assertEquals(Phase.LINKED, two.alex.state.phase)
        val m = machine(Clock(), 'a', "AAAA")
        m.find("Alex", listening = true)
        assertTrue(m.payload("eB", Wire.end()).isEmpty())
        assertEquals(Phase.LOOKING, m.state.phase)
    }
}
