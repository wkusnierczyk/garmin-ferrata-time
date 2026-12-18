package io.github.wkusnierczyk.ferrata.voice

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The fixed phrases of voice mode (#232, 232.4 C's first half): what each wording asks. One table of
 * every phrasing the issue, the mock-up (`mocks/voice-mode`: its phrases and what each also catches)
 * and the reviews of PR #306 named, with what it must give, so no change regresses one silently. Null
 * is not understood.
 */
class QuestionTest {
    private val next = Question.NEXT
    private val time = Question.TIME
    private val exit = Question.EXIT
    private val grade = Question.GRADE
    private val where = Question.WHERE
    private val ride = Question.RIDE
    private val battery = Question.BATTERY
    private val on = Question.AHEAD_ON
    private val off = Question.AHEAD_OFF

    /** Every phrasing named, with what it must give (also the model's matching step's, #308). */
    val table: List<Pair<String, Question?>> = listOf(
        // The issue's four questions and two commands.
        "What's next?" to next, "Time remaining?" to time, "How far to the exit?" to exit,
        "What grade is this?" to grade, "Enable feedback" to on, "Stop feedback" to off,
        // The mock-up's phrases (232.5 B adds where, the last ride and the batteries).
        "How long to the top?" to time, "Where am I?" to where, "When's the last cable car?" to ride,
        "How's the battery?" to battery, "Say what's ahead on" to on, "Say what's ahead off" to off,
        "Is it going to rain?" to null,
        // What the mock-up says each also catches.
        "anything ahead" to next, "what's coming" to next, "how long" to time, "time left" to time,
        "when's the top" to time, "nearest exit" to exit, "way off" to exit, "how hard is this" to grade,
        "altitude" to where, "how high" to where, "last cable car" to ride, "will I make the lift" to ride,
        "how much charge" to battery, "start feedback" to on, "cues on" to on, "stop feedback" to off,
        "cues quiet" to off,
        // More of the same questions.
        "what comes after this" to next, "when do I finish" to time, "how much time is left" to time,
        "is there a way off" to exit, "can I bail out" to exit, "how difficult" to grade,
        "what's my altitude" to where, "how high am I" to where, "last bus" to ride,
        "when does the gondola leave" to ride, "how much charge is left" to battery, "batteries" to battery,
        "hello" to null, "tell me a joke" to null, "" to null,
        "WHAT’S NEXT!!!" to next, "what's... next" to next,
        // Commands, the action word deciding (Codex, round 1).
        "stop feedback on the phone" to off, "turn off feedback on this phone" to off,
        "disable the cues on my phone" to off, "mute the spoken cues on the phone" to off,
        "stop say what's ahead" to off, "turn the feedback off" to off, "feedback off" to off,
        "switch off the cues" to off, "switch the feedback off on the phone" to off,
        "silence the cues on my watch" to off, "turn off the cues" to off, "mute the feedback" to off,
        "turn on feedback" to on, "enable feedback on the phone" to on, "start the cues on this phone" to on,
        "feedback on" to on, "turn the cues back on" to on, "switch on the feedback" to on,
        "resume the spoken cues" to on, "turn feedback on on the phone" to on, "turn on the cues" to on,
        "feedback back on" to on,
        // A polite request is a command (the owner, Q24 on PR #306, 2026-12-18): can, could, would or will
        // you, or please, then an explicit action on the feature's name. Asking whether, or anything
        // else with an auxiliary, stays a question.
        "can you turn off the feedback" to off, "could you stop the cues" to off,
        "would you turn on feedback" to on, "would you turn on say what's ahead" to on,
        "can you please mute the feedback" to off, "could you switch the feedback off" to off,
        "will you stop saying what's ahead" to off, "please turn off the cues" to off,
        "could you please start the cues again" to on, "can you turn say what's ahead back on" to on,
        "could you check whether the cues are on" to null, "can you tell me what's ahead" to next,
        "can the feedback be turned off" to null, "can I turn off the feedback" to null,
        "would the cues stop" to null, "do you turn off the feedback" to null,
        // A verb counts only with the cues named (the review, round 1).
        "Is there a rest stop ahead?" to next, "any place to stop ahead" to next,
        "is there a turn-off ahead" to next, "a turn off ahead?" to next,
        // Asking whether the cues are on changes nothing (the review, round 1; Codex, round 2).
        "is the feedback on?" to null, "are the cues off" to null, "is say what's ahead on" to next,
        "are spoken cues on" to null, "Isn't the feedback on?" to null, "Do I have feedback on?" to null,
        "Have I got the cues on?" to null, "does the feedback work" to null, "aren't the cues off?" to null,
        "did I turn the feedback off?" to null, "what's the feedback set to" to null,
        // The next of a kind is next (the review, round 1).
        "How long to the next rest?" to next, "how far to the next danger" to next,
        "when is the next grade" to next, "what's the next section" to next,
        "how far to the next exit" to exit, "how long to the top" to time,
        // A request to say what's ahead, with no on or off, is the question (Codex, round 2).
        "Say what's ahead" to next, "Please say what's ahead" to next, "say what's ahead please" to next,
        // The review, round 2: the cues named by "what's ahead", an action governing them.
        "stop saying what's ahead" to off, "quit saying what's ahead" to off, "stop telling me what's ahead" to off,
        "turn off what's ahead" to off, "mute what's ahead" to off, "turn off ahead" to off,
        "start saying what's ahead again" to on, "say what is ahead off" to off,
        // ... a report or a question about them changes nothing ...
        "can you tell me if the feedback is on" to null, "check if the feedback is off" to null,
        "I want to know if the cues are off" to null, "the feedback's on" to null, "cues are off" to null,
        "the feedback, is it on" to null, "Ferrata, is the feedback on" to null,
        // ... and "on" in a place is no action.
        "say what's ahead on this section" to next, "say what's ahead on the route" to next,
        // Variations, both ways.
        "please stop the feedback" to off, "turn the spoken cues off please" to off, "mute feedback" to off,
        "unmute the cues" to on, "switch on say what's ahead" to on, "start telling me what's ahead" to on,
        "stop announcing what's ahead" to off, "feedback on please" to on, "cues off now" to off,
        "switch off ahead" to off, "turn ahead on" to on,
        "is feedback on or off" to null, "whether the cues are on" to null, "tell me if feedback is off" to null,
        "the cues are on, right?" to null, "how do I turn off the feedback" to null,
        "why did the cues stop" to null, "the spoken cues stopped" to null, "feedback is too loud" to null,
        "what's ahead on the route" to next, "say what's ahead on the next section" to next,
    )

    @Test
    fun `every phrasing named gives what it must`() {
        val wrong = table.filter { (said, want) -> Question.match(said) != want }
            .map { (said, want) -> "\"$said\": ${Question.match(said)}, not $want" }
        assertTrue(wrong.joinToString("\n"), wrong.isEmpty())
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
}
