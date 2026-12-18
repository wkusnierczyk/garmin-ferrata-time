package io.github.wkusnierczyk.ferrata.voice

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Voice mode's matching step with the optional model (#308): the fixed phrases first, unchanged; the
 * model only for words they do not understand, and only onto one of the watch's questions. A command
 * is the rule's alone (`Phrases.kt`): one the model offers counts only when the phrase passes the rule.
 */
class UnderstandingTest {
    /** A model that answers [reply] to every phrase, and counts what it was asked. */
    private class FakeModel(private val reply: (String) -> String?) : Classifier {
        val asked = mutableListOf<String>()
        override fun classify(text: String, done: (String?) -> Unit) {
            asked += text
            done(reply(text))
        }
    }

    private fun understand(text: String, model: Classifier?): Question? {
        var got: Question? = null
        var calls = 0
        Understanding.understand(text, model) {
            got = it
            calls++
        }
        assertEquals("one answer for \"$text\"", 1, calls)
        return got
    }

    private val table = QuestionTest().table

    @Test
    fun `without a model, every phrasing gives what the fixed phrases give`() {
        val wrong = table.filter { (said, want) -> understand(said, null) != want }
        assertTrue(wrong.joinToString("\n"), wrong.isEmpty())
    }

    @Test
    fun `with a model, every phrasing the fixed phrases understand gives the same, the model not asked`() {
        // A model that would say the worst: turn the cues off, for everything.
        val model = FakeModel { "aheadOff" }
        val wrong = table.filter { (said, want) -> want != null && understand(said, model) != want }
        assertTrue(wrong.joinToString("\n"), wrong.isEmpty())
        val understood = table.filter { it.second != null }.map { it.first }
        assertTrue("the model asked only about words not understood", model.asked.none { it in understood })
    }

    @Test
    fun `words the fixed phrases miss go to the model, which maps them onto a question`() {
        val model = FakeModel { text ->
            when (text) {
                "how much juice have I got" -> "battery"
                "is there a way out of here" -> " Exit."
                "are we nearly done" -> "TIME"
                "how tough is this bit" -> "`grade`"
                else -> "none"
            }
        }
        listOf("how much juice have I got", "is there a way out of here", "are we nearly done", "how tough is this bit")
            .forEach { assertNull("\"$it\" is not a fixed phrase", Question.match(it)) }
        assertEquals(Question.BATTERY, understand("how much juice have I got", model))
        assertEquals(Question.EXIT, understand("is there a way out of here", model))
        assertEquals(Question.TIME, understand("are we nearly done", model))
        assertEquals(Question.GRADE, understand("how tough is this bit", model))
        assertNull("none is no question", understand("is it going to rain", model))
        assertEquals(5, model.asked.size)
    }

    @Test
    fun `a reply that is not one label is no question`() {
        listOf(
            "The answer is battery", "battery or time", "rain", "", "   ", "next next", "where?\nnext", "battery, I think",
        ).forEach { reply ->
            assertNull("\"$reply\"", understand("how much juice have I got", FakeModel { reply }))
        }
        assertNull("no reply", understand("how much juice have I got", FakeModel { null }))
    }

    @Test
    fun `the safety rule - the model never commands what the rule does not`() {
        // Phrases the rule gives no command for: questions, reports, and commands it is unsure of.
        val notCommands = listOf(
            "is the feedback on", "can you tell me if the feedback is on", "the feedback's on",
            "I don't want to hear what's ahead anymore", "shut up", "be quiet", "enough of that",
            "no more talking", "kill the voice", "how do I turn off the feedback",
        )
        notCommands.forEach { phrase ->
            assertFalse("\"$phrase\" passes the rule", Question.match(phrase)?.command == true)
            listOf("aheadOff", "aheadOn", "AHEADOFF", "aheadoff.").forEach { reply ->
                val got = understand(phrase, FakeModel { reply })
                assertTrue("\"$phrase\" with the model's $reply: $got", got == null || !got.command)
            }
        }
    }

    @Test
    fun `a command the rule gives stands, whatever the model would say`() {
        val model = FakeModel { "aheadOn" }
        assertEquals(Question.AHEAD_OFF, understand("turn the feedback off", model))
        assertEquals(Question.AHEAD_ON, understand("enable feedback", model))
        assertTrue(model.asked.isEmpty())
        // And the rule's check over the model's reply, on its own: a command only when the phrase gives it.
        assertEquals(Question.AHEAD_OFF, Understanding.accept("turn the feedback off", "aheadOff"))
        assertNull(Understanding.accept("turn the feedback off", "aheadOn"))
        assertNull(Understanding.accept("be quiet", "aheadOff"))
        assertEquals(Question.NEXT, Understanding.accept("what follows", "next"))
    }

    @Test
    fun `the model turned off or removed while it works - its reply is dropped`() {
        // A model that replies later, as the real one does.
        val waiting = mutableListOf<(String?) -> Unit>()
        val slow = Classifier { _, done -> waiting += done }
        var inUse = true
        var got: Question? = Question.TIME
        var calls = 0
        Understanding.understand("how much juice have I got", slow, { inUse }) {
            got = it
            calls++
        }
        assertEquals("not yet", 0, calls)
        inUse = false
        waiting.single()("battery")
        assertEquals(1, calls)
        assertNull("the model's reply, after it went out of use, is no question", got)
        // Still in use: the reply stands.
        inUse = true
        Understanding.understand("how much juice have I got", slow, { inUse }) { got = it }
        waiting.last()("battery")
        assertEquals(Question.BATTERY, got)
    }

    @Test
    fun `the instruction names every question and no command`() {
        val labels = Question.entries.filterNot { it.command }.map { it.id }
        assertEquals(labels + "none", Understanding.LABELS)
        labels.forEach { assertTrue(it, Regex("""(?m)^$it: """).containsMatchIn(Understanding.INSTRUCTION)) }
        Question.entries.filter { it.command }.forEach { assertFalse(it.id, Understanding.INSTRUCTION.contains(it.id)) }
        Understanding.EXAMPLES.forEach { (phrase, label) ->
            assertTrue("$phrase: $label", label in Understanding.LABELS)
            assertEquals("the examples are words the fixed phrases miss: $phrase", null, Question.match(phrase))
        }
        assertTrue("an example shows a command is none", Understanding.EXAMPLES.any { it.second == "none" })
    }
}
