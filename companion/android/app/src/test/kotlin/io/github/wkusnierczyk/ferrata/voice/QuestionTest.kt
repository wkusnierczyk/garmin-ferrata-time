package io.github.wkusnierczyk.ferrata.voice

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** The fixed phrases of voice mode (#232, 232.4 C's first half): what each wording asks. */
class QuestionTest {
    private fun asks(want: Question?, vararg said: String) = said.forEach { assertEquals(it, want, Question.match(it)) }

    @Test
    fun `the issue's four questions and two commands`() {
        asks(Question.NEXT, "What's next?", "anything ahead", "What's coming", "what comes after this")
        asks(Question.TIME, "Time remaining?", "How long to the top?", "when do I finish", "how much time is left")
        asks(Question.EXIT, "How far to the exit?", "nearest exit", "is there a way off", "can I bail out")
        asks(Question.GRADE, "What grade is this?", "how hard is this", "how difficult")
        asks(Question.AHEAD_ON, "Enable feedback", "turn on the cues", "Say what's ahead on", "feedback back on")
        asks(Question.AHEAD_OFF, "Stop feedback", "turn off the cues", "say what's ahead off", "mute the feedback", "cues quiet")
    }

    @Test
    fun `232 5 B's three more`() {
        asks(Question.WHERE, "Where am I?", "what's my altitude", "how high am I")
        asks(Question.RIDE, "When's the last cable car?", "will I make the lift", "last bus", "when does the gondola leave")
        asks(Question.BATTERY, "How's the battery?", "how much charge is left", "batteries")
    }

    @Test
    fun `wording not in the set matches nothing`() {
        asks(null, "Is it going to rain?", "", "hello", "tell me a joke")
    }

    @Test
    fun `curly apostrophes, capitals and punctuation do not matter`() {
        asks(Question.NEXT, "WHAT’S NEXT!!!", "what's... next")
    }

    @Test
    fun `the commands are the phone's, the questions the watch's rows`() {
        assertTrue(Question.AHEAD_ON.command)
        assertTrue(Question.AHEAD_OFF.command)
        Question.entries.filter { !it.command }.forEach { assertFalse(it.row.isNullOrEmpty()) }
        assertEquals(
            listOf("Next", "Exit", "Time left", "Grade", "Where", "Last ride", "Battery").sorted(),
            Question.entries.mapNotNull { it.row }.sorted(),
        )
        assertEquals(Question.EXIT, Question.ofId("exit"))
        assertNull(Question.ofId("rain"))
    }

    @Test
    fun `the action word decides a command, whatever "on" follows it (Codex on PR #306)`() {
        asks(
            Question.AHEAD_OFF,
            "stop feedback on the phone", "turn off feedback on this phone", "disable the cues on my phone",
            "mute the spoken cues on the phone", "stop say what's ahead", "turn the feedback off", "feedback off",
            "switch off the cues", "switch the feedback off on the phone", "silence the cues on my watch",
        )
        asks(
            Question.AHEAD_ON,
            "turn on feedback", "enable feedback on the phone", "start the cues on this phone", "feedback on",
            "turn the cues back on", "say what's ahead on", "switch on the feedback", "resume the spoken cues",
            "turn feedback on on the phone",
        )
    }

    @Test
    fun `a verb counts only with the cues - a stop or a turn-off ahead is a question (the review of PR #306)`() {
        asks(Question.NEXT, "Is there a rest stop ahead?", "any place to stop ahead", "is there a turn-off ahead", "a turn off ahead?")
    }

    @Test
    fun `asking whether the cues are on changes nothing - not understood`() {
        asks(null, "is the feedback on?", "are the cues off", "is say what's ahead on", "are spoken cues on")
    }

    @Test
    fun `the next rest, danger or grade is next, not the time to the top`() {
        asks(Question.NEXT, "How long to the next rest?", "how far to the next danger", "when is the next grade", "what's the next section")
        asks(Question.EXIT, "how far to the next exit")
        asks(Question.TIME, "how long to the top")
    }
}
