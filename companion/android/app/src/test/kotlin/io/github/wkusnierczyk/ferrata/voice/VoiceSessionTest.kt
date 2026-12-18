package io.github.wkusnierczyk.ferrata.voice

import io.github.wkusnierczyk.ferrata.protocol.Messages
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Voice mode on the phone (#232): a listen from the watch, the phone's listening, the question asked
 * back, the watch's answer said; the commands set the phone's own switch; when it can't, the watch is
 * told why and the phone says it (232.8 A).
 */
class VoiceSessionTest {
    private class FakeListener : Listener {
        var events: ListenEvents? = null
        var cancelled = 0
        override fun start(events: ListenEvents) {
            this.events = events
        }
        override fun cancel() {
            cancelled++
        }
    }

    private val ID = 7
    private var ready = VoiceReady.ON
    private val listener = FakeListener()
    private val said = mutableListOf<String>()
    private val ahead = mutableListOf<Boolean>()
    private val records = mutableListOf<Pair<String, String>>()
    private val sent = mutableListOf<Map<String, Any>>()
    private val session = VoiceSession({ ready }, listener, { said += it }, { ahead += it }, { s, w -> records += s to w })

    @Test
    fun `a question heard is asked, and the watch's answer said`() {
        session.listen(ID) { sent += it }
        listener.events!!.started(headset = true)
        listener.events!!.heard("how far to the exit")
        assertEquals(listOf(Messages.listening(true, ID), Messages.heard("how far to the exit", ID), Messages.ask("exit", ID)), sent)
        assertTrue(said.isEmpty())
        session.answer(mapOf("q" to "exit", "in" to 120, "min" to 9, "name" to "Obere Freiheit", "id" to ID))
        assertEquals(listOf("The exit at Obere Freiheit: 120 metres, about 9 minutes."), said)
        assertEquals(listOf("“How far to the exit”" to "The exit at Obere Freiheit: 120 metres, about 9 minutes."), records)
    }

    @Test
    fun `an answer to a row of the watch's list is said, and shown as the row`() {
        session.answer(mapOf("q" to "battery", "watch" to 64, "row" to true))
        assertEquals(listOf("Watch 64 percent."), said)
        assertEquals(listOf("Battery row" to "Watch 64 percent."), records)
        session.answer(mapOf("q" to "rain"))
        assertEquals("an answer not known: dropped", 1, said.size)
    }

    @Test
    fun `a command sets the switch, and the watch shows it`() {
        session.listen(ID) { sent += it }
        listener.events!!.heard("stop feedback")
        assertEquals(listOf(false), ahead)
        assertEquals(Messages.ask("aheadOff", ID), sent.last())
        assertEquals(listOf("Say what's ahead: off."), said)
        session.listen(ID) { sent += it }
        listener.events!!.heard("enable feedback")
        assertEquals(listOf(false, true), ahead)
        assertEquals(Messages.ask("aheadOn", ID), sent.last())
    }

    @Test
    fun `words not understood, nothing heard, no pack - the watch is told why, and the phone says it`() {
        session.listen(ID) { sent += it }
        listener.events!!.heard("is it going to rain")
        assertEquals(Messages.notHeard("nomatch", ID), sent.last())
        assertEquals(Why.NOMATCH.words, said.last())
        session.listen(ID) { sent += it }
        listener.events!!.failed(Why.NOTHING)
        assertEquals(Messages.notHeard("nothing", ID), sent.last())
        assertEquals("I didn't hear anything.", said.last())
        listener.events!!.heard("what's next")
        assertEquals("nothing after the end", Messages.notHeard("nothing", ID), sent.last())
        ready = VoiceReady.NO_PACK
        session.listen(ID) { sent += it }
        assertEquals(Messages.notHeard("pack", ID), sent.last())
        assertEquals("Offline English is not installed.", said.last())
    }

    @Test
    fun `with Ask by voice off, the watch is told and nothing is said`() {
        listOf(VoiceReady.OFF, VoiceReady.OLD_ANDROID, VoiceReady.NO_MICROPHONE).forEach { r ->
            ready = r
            val before = said.size
            session.listen(ID) { sent += it }
            assertEquals("$r", Messages.notHeard("off", ID), sent.last())
            assertEquals("$r", before, said.size)
        }
        assertEquals("no listening started", null, listener.events)
    }

    @Test
    fun `Back on the watch stops the listening, and what it hears after is dropped`() {
        session.listen(ID) { sent += it }
        val events = listener.events!!
        session.cancel()
        assertEquals(1, listener.cancelled)
        events.heard("what's next")
        events.started(false)
        assertTrue(sent.isEmpty())
        assertTrue(said.isEmpty())
    }

    @Test
    fun `every reply echoes the request's id, and an answer is the voice question's only by its id`() {
        session.listen(ID) { sent += it }
        listener.events!!.started(headset = false)
        listener.events!!.heard("what's next")
        assertTrue(sent.all { it["id"] == ID })
        session.answer(mapOf("q" to "next", "kind" to "top", "in" to 120, "id" to 8))
        assertEquals("another request's answer is a row's", "Next row", records.last().first)
        session.listen(9) { sent += it }
        listener.events!!.heard("how far to the exit")
        session.answer(mapOf("q" to "exit", "in" to 120, "min" to 9, "id" to 9))
        assertEquals("“How far to the exit”", records.last().first)
    }

    @Test
    fun `Ask by voice turned off while listening - the listening stops, the watch is told, nothing is run`() {
        session.listen(ID) { sent += it }
        ready = VoiceReady.OFF
        session.recheck()
        assertEquals(1, listener.cancelled)
        assertEquals(Messages.notHeard("off", ID), sent.last())
        listener.events!!.heard("stop feedback")
        assertTrue("no command run", ahead.isEmpty())
        assertTrue(said.isEmpty())
    }

    @Test
    fun `a result after Ask by voice went off is not acted on`() {
        session.listen(ID) { sent += it }
        ready = VoiceReady.NO_MICROPHONE
        listener.events!!.heard("stop feedback")
        assertTrue("no command run", ahead.isEmpty())
        assertEquals(Messages.notHeard("off", ID), sent.last())
        assertTrue(said.isEmpty())
    }

    @Test
    fun `a recheck with Ask by voice still on, or nothing listening, changes nothing`() {
        session.recheck()
        assertEquals(0, listener.cancelled)
        session.listen(ID) { sent += it }
        session.recheck()
        assertEquals(0, listener.cancelled)
        assertTrue(sent.isEmpty())
    }

    @Test
    fun `only the watch that asked can cancel its question (Codex, round 2)`() {
        session.listen(ID, owner = "watch A") { sent += it }
        session.cancel(from = "watch B")
        assertEquals("another watch's bye: ignored", 0, listener.cancelled)
        session.cancel(ID, from = "watch B")
        assertEquals("nor its cancel", 0, listener.cancelled)
        session.cancel(from = "watch A")
        assertEquals("the asking watch's bye cancels", 1, listener.cancelled)
    }

    @Test
    fun `a cancel or bye with nothing listening keeps another request's words (the review, round 2)`() {
        session.listen(ID, owner = "watch A") { sent += it }
        listener.events!!.heard("how far to the exit")
        session.cancel(from = "watch B")
        session.cancel(99, from = "watch A")
        session.answer(mapOf("q" to "exit", "in" to 120, "min" to 9, "id" to ID))
        assertEquals("the words heard still quoted", "“How far to the exit”", records.last().first)
    }

    /** A matching step that answers later, as the model does (#308): [answer] gives its result. */
    private val waiting = mutableListOf<Pair<String, (Question?) -> Unit>>()
    private val slow = VoiceSession(
        { ready }, listener, { said += it }, { ahead += it }, { s, w -> records += s to w },
        understand = { text, done -> waiting += text to done },
    )

    private fun answer(question: Question?) = waiting.removeAt(0).second(question)

    @Test
    fun `with a slow matching step, the watch has the words at once and the question once it is understood`() {
        slow.listen(ID) { sent += it }
        listener.events!!.heard("how much juice have I got")
        assertEquals(listOf(Messages.heard("how much juice have I got", ID)), sent)
        assertEquals("how much juice have I got", waiting.single().first)
        answer(Question.BATTERY)
        assertEquals(Messages.ask("battery", ID), sent.last())
        slow.answer(mapOf("q" to "battery", "watch" to 64, "id" to ID))
        assertEquals("“How much juice have I got”" to "Watch 64 percent.", records.last())
    }

    @Test
    fun `a slow matching step that understands nothing says so`() {
        slow.listen(ID) { sent += it }
        listener.events!!.heard("is it going to rain")
        answer(null)
        assertEquals(Messages.notHeard("nomatch", ID), sent.last())
        assertEquals(Why.NOMATCH.words, said.last())
    }

    @Test
    fun `Back, the bye or a new question while it is understood - its result is dropped`() {
        slow.listen(ID, owner = "watch A") { sent += it }
        listener.events!!.heard("stop feedback")
        slow.cancel(ID, from = "watch B")
        slow.cancel(99, from = "watch A")
        slow.cancel(ID, from = "watch A")
        answer(Question.AHEAD_OFF)
        assertTrue("no command run", ahead.isEmpty())
        assertEquals(listOf(Messages.heard("stop feedback", ID)), sent)

        slow.listen(ID, owner = "watch A") { sent += it }
        listener.events!!.heard("what's next")
        slow.cancel(from = "watch A")
        answer(Question.NEXT)
        assertEquals(Messages.heard("what's next", ID), sent.last())

        slow.listen(ID) { sent += it }
        listener.events!!.heard("stop feedback")
        slow.listen(ID + 1) { sent += it }
        answer(Question.AHEAD_OFF)
        assertTrue("the request before: dropped", ahead.isEmpty())
    }

    @Test
    fun `another watch's cancel leaves a question being understood`() {
        slow.listen(ID, owner = "watch A") { sent += it }
        listener.events!!.heard("how much juice have I got")
        slow.cancel(from = "watch B")
        answer(Question.BATTERY)
        assertEquals(Messages.ask("battery", ID), sent.last())
    }

    @Test
    fun `Ask by voice off while it is understood - the watch is told, and no command runs`() {
        slow.listen(ID) { sent += it }
        listener.events!!.heard("stop feedback")
        ready = VoiceReady.OFF
        slow.recheck()
        assertEquals(Messages.notHeard("off", ID), sent.last())
        val count = sent.size
        answer(Question.AHEAD_OFF)
        assertTrue("no command run", ahead.isEmpty())
        assertEquals("nothing more sent", count, sent.size)
        // Off by the time the result comes, with no recheck: still not acted on.
        ready = VoiceReady.ON
        slow.listen(ID) { sent += it }
        listener.events!!.heard("stop feedback")
        ready = VoiceReady.NO_MICROPHONE
        answer(Question.AHEAD_OFF)
        assertTrue("no command run", ahead.isEmpty())
        assertEquals(Messages.notHeard("off", ID), sent.last())
    }

    @Test
    fun `the model switched off while it works - the watch gets no question from it, nothing runs`() {
        val replies = mutableListOf<(String?) -> Unit>()
        var modelOn = true
        val withModel = VoiceSession(
            { ready }, listener, { said += it }, { ahead += it }, { s, w -> records += s to w },
            understand = { text, done -> Understanding.understand(text, { _, reply -> replies += reply }, { modelOn }, done) },
        )
        withModel.listen(ID) { sent += it }
        listener.events!!.heard("how much juice have I got")
        modelOn = false
        replies.single()("battery")
        assertEquals("not understood, as without the model", Messages.notHeard("nomatch", ID), sent.last())
        assertTrue(sent.none { it == Messages.ask("battery", ID) })
        // And a command the model would give stays the rule's: none here.
        modelOn = true
        withModel.listen(ID) { sent += it }
        listener.events!!.heard("be quiet")
        replies.last()("aheadOff")
        assertTrue("no command run", ahead.isEmpty())
    }

    @Test
    fun `whether Speak is offered, and why a listen cannot start`() {
        assertEquals(VoiceReady.OFF, VoiceReady.of(false, 34, true, Pack.INSTALLED))
        assertEquals(VoiceReady.OLD_ANDROID, VoiceReady.of(true, 30, true, Pack.INSTALLED))
        assertEquals(VoiceReady.NO_MICROPHONE, VoiceReady.of(true, 34, false, Pack.INSTALLED))
        assertEquals(VoiceReady.NO_PACK, VoiceReady.of(true, 34, true, Pack.MISSING))
        assertEquals(VoiceReady.ON, VoiceReady.of(true, 31, true, Pack.UNKNOWN))
        assertTrue(VoiceReady.ON.offered)
        assertTrue("Speak then says NO OFFLINE SPEECH", VoiceReady.NO_PACK.offered)
        listOf(VoiceReady.OFF, VoiceReady.OLD_ANDROID, VoiceReady.NO_MICROPHONE).forEach { assertFalse("$it", it.offered) }
        assertEquals(null, VoiceReady.ON.why)
        assertEquals(Why.PACK, VoiceReady.NO_PACK.why)
        assertEquals(Why.OFF, VoiceReady.NO_MICROPHONE.why)
    }
}
