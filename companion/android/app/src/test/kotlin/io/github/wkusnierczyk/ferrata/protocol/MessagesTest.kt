package io.github.wkusnierczyk.ferrata.protocol

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MessagesTest {
    @Test
    fun `a hello is read`() {
        assertEquals(Message.Hello, Messages.parse(hashMapOf<Any, Any>("t" to "hello", "v" to 1)))
    }

    @Test
    fun `a cue is read for every moment`() {
        Moment.entries.forEach { moment ->
            val raw = hashMapOf<Any, Any>("t" to "cue", "v" to 1, "id" to moment.id)
            assertEquals(Message.Cue(moment), Messages.parse(raw))
        }
    }

    @Test
    fun `a cue's quiet is read, false when absent or not a boolean`() {
        val saved = hashMapOf<Any, Any>("t" to "cue", "v" to 1, "id" to "saved")
        assertEquals(Message.Cue(Moment.SAVED, quiet = false), Messages.parse(saved))
        assertEquals(Message.Cue(Moment.SAVED, quiet = true), Messages.parse(saved + ("quiet" to true)))
        assertEquals(Message.Cue(Moment.SAVED, quiet = false), Messages.parse(saved + ("quiet" to false)))
        assertEquals(Message.Cue(Moment.SAVED, quiet = false), Messages.parse(saved + ("quiet" to "yes")))
    }

    @Test
    fun `a spoken cue is read with its items, in order, the ones not known left out`() {
        val raw = hashMapOf<Any, Any>(
            "t" to "cue", "v" to 1, "id" to "ahead",
            "list" to listOf(
                mapOf("kind" to "exit", "in" to 30, "last" to true),
                mapOf("kind" to "lap"),
                mapOf("kind" to "next", "grade" to 6, "len" to 72),
            ),
        )
        assertEquals(
            Message.Ahead(listOf(Ahead.Point(Ahead.Kind.EXIT, 30, last = true), Ahead.Next(6, 72))),
            Messages.parse(raw),
        )
    }

    @Test
    fun `a spoken cue with nothing to say is unknown`() {
        val cue = hashMapOf<Any, Any>("t" to "cue", "v" to 1, "id" to "ahead")
        assertTrue(Messages.parse(cue) is Message.Unknown)
        assertTrue(Messages.parse(cue + ("list" to "danger")) is Message.Unknown)
        assertTrue(Messages.parse(cue + ("list" to emptyList<Any>())) is Message.Unknown)
        assertTrue(Messages.parse(cue + ("list" to listOf(mapOf("kind" to "lap")))) is Message.Unknown)
    }

    @Test
    fun `the phone's hello asks for the spoken cues while the switch is on`() {
        assertEquals(mapOf("t" to "hello", "v" to 1, "ahead" to true), Messages.hello(ahead = true))
        assertEquals(mapOf("t" to "hello", "v" to 1), Messages.hello(ahead = false))
    }

    @Test
    fun `the watch's bye is read`() {
        assertEquals(Message.Bye, Messages.parse(hashMapOf<Any, Any>("t" to "bye", "v" to 1)))
    }

    @Test
    fun `a version as a Long is read too`() {
        assertEquals(Message.Hello, Messages.parse(mapOf("t" to "hello", "v" to 1L)))
    }

    @Test
    fun `what this version cannot read is unknown`() {
        val cases = listOf(
            null,
            "hello",
            listOf("cue", "prompt", "HEAD"),
            mapOf("t" to "hello"),
            mapOf("t" to "hello", "v" to 2),
            mapOf("t" to "cue", "v" to 1),
            mapOf("t" to "cue", "v" to 1, "id" to "lap"),
            mapOf("t" to "battery", "v" to 1),
        )
        cases.forEach { assertTrue("$it", Messages.parse(it) is Message.Unknown) }
    }

    @Test
    fun `the phone's messages carry their type and version`() {
        assertEquals(mapOf("t" to "hello", "v" to 1), Messages.hello())
        assertEquals(mapOf("t" to "bye", "v" to 1), Messages.bye())
        assertEquals(mapOf("t" to "pages", "v" to 1, "list" to listOf("F4", "1")), Messages.pages(listOf("F4", "1")))
    }

    @Test
    fun `the phone's battery carries its charge and its rate to a tenth`() {
        assertEquals(mapOf("t" to "battery", "v" to 1, "charge" to 57, "rate" to 3.5f), Messages.battery(57, 3.46f))
        assertEquals(mapOf("t" to "battery", "v" to 1, "charge" to 100, "rate" to 0f), Messages.battery(100, 0f))
        assertEquals(6f, Messages.battery(80, 6f)["rate"])
    }

    @Test
    fun `a cue joined by a spoken cue is read, false when absent or not a boolean`() {
        val start = hashMapOf<Any, Any>("t" to "cue", "v" to 1, "id" to "started")
        assertEquals(Message.Cue(Moment.STARTED, joined = true), Messages.parse(start + ("joined" to true)))
        assertEquals(Message.Cue(Moment.STARTED, joined = false), Messages.parse(start))
        assertEquals(Message.Cue(Moment.STARTED, joined = false), Messages.parse(start + ("joined" to "yes")))
    }

    @Test
    fun `voice mode's messages from the watch are read (#232)`() {
        assertEquals(Message.Listen(7), Messages.parse(mapOf("t" to "listen", "v" to 1, "id" to 7)))
        assertEquals(Message.Listen(7), Messages.parse(mapOf("t" to "listen", "v" to 1, "id" to 7L)))
        assertTrue("a listen with no id", Messages.parse(mapOf("t" to "listen", "v" to 1)) is Message.Unknown)
        assertEquals(Message.Cancel(7), Messages.parse(mapOf("t" to "cancel", "v" to 1, "id" to 7)))
        val answer = mapOf("t" to "answer", "v" to 1, "q" to "exit", "in" to 120, "row" to true)
        assertEquals(Message.Answer(answer), Messages.parse(answer))
        assertTrue(Messages.parse(mapOf("t" to "answer", "v" to 1)) is Message.Unknown)
        assertTrue(Messages.parse(mapOf("t" to "listen", "v" to 2)) is Message.Unknown)
    }

    @Test
    fun `voice mode's messages to the watch (#232)`() {
        assertEquals(mapOf("t" to "hello", "v" to 1, "ask" to true), Messages.hello(ask = true))
        assertEquals(mapOf("t" to "hello", "v" to 1, "ahead" to true, "ask" to true), Messages.hello(ahead = true, ask = true))
        assertEquals(mapOf("t" to "listening", "v" to 1, "mic" to "headset", "id" to 7), Messages.listening(headset = true, 7))
        assertEquals(mapOf("t" to "listening", "v" to 1, "mic" to "phone", "id" to 7), Messages.listening(headset = false, 7))
        assertEquals(mapOf("t" to "heard", "v" to 1, "ok" to true, "text" to "what's next", "id" to 7), Messages.heard("what's next", 7))
        assertEquals(mapOf("t" to "heard", "v" to 1, "ok" to false, "why" to "nomatch", "id" to 7), Messages.notHeard("nomatch", 7))
        assertEquals(mapOf("t" to "ask", "v" to 1, "q" to "exit", "id" to 7), Messages.ask("exit", 7))
    }

    @Test
    fun `what was heard goes in the watch's characters, at most some four lines`() {
        assertEquals("how far to the exit?", Messages.forWatch("how far to the exit?"))
        assertEquals("caf next 2 km", Messages.forWatch("café \"next\" — 2 km"))
        assertEquals(Messages.HEARD_MAX, Messages.forWatch("a".repeat(100)).length)
    }
}
