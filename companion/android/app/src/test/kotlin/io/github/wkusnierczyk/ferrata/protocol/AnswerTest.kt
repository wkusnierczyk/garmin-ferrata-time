package io.github.wkusnierczyk.ferrata.protocol

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * Voice mode's answers in words (#232): the watch's figures as the phone says them. The watch shows the
 * same sentences from the same figures: its `premium/source/tests/AnswersTest.mc` holds these cases.
 */
class AnswerTest {
    private fun says(want: String, vararg figures: Pair<String, Any>) =
        assertEquals(want, Answer.words(mapOf(*figures)))

    @Test
    fun `what's next`() {
        says("In 40 metres: grade D to E, for 150 metres.", "q" to "next", "kind" to "grade", "in" to 36, "grade" to 8, "len" to 151)
        says("In 40 metres: grade K 4 to 5, for 150 metres.", "q" to "next", "kind" to "grade", "in" to 36, "grade" to 8, "len" to 151, "k" to true)
        says("In 120 metres: grade K 6 plus, for 30 metres.", "q" to "next", "kind" to "grade", "in" to 120, "grade" to 12, "len" to 30, "k" to true)
        says("In 120 metres: grade F to G, for 30 metres.", "q" to "next", "kind" to "grade", "in" to 120, "grade" to 12, "len" to 30)
        says("In 120 metres, the exit at Obere Freiheit.", "q" to "next", "kind" to "exit", "in" to 120, "name" to "Obere Freiheit")
        says("In 120 metres, an exit.", "q" to "next", "kind" to "exit", "in" to 120)
        says("In 30 metres, a rest: Meadow ledge, bench.", "q" to "next", "kind" to "rest", "in" to 31, "name" to "Meadow ledge, bench")
        says("In 200 metres, danger: Via Konst, extremely exposed.", "q" to "next", "kind" to "danger", "in" to 204, "name" to "Via Konst, extremely exposed")
        says("In 10 metres, the top.", "q" to "next", "kind" to "top", "in" to 3)
        says("In 1230 metres, the head of the ferrata.", "q" to "next", "kind" to "head", "in" to 1234)
        says("Nothing ahead: you are at the top.", "q" to "next", "kind" to "none")
    }

    @Test
    fun `the time, the exit and the grade`() {
        says("About 1 hour 20 to the top at your pace. The top at 11:45.", "q" to "time", "min" to 80, "at" to 705)
        says(
            "The exit at Obere Freiheit: 120 metres, about 9 minutes. It is the last one.",
            "q" to "exit", "in" to 120, "min" to 9, "name" to "Obere Freiheit", "last" to true,
        )
        says("The next exit: 120 metres, about 1 minute.", "q" to "exit", "in" to 120, "min" to 1)
        says("No exit ahead. The only way off is the top: 2 hours 5.", "q" to "exit", "none" to true, "min" to 125)
        says("Grade D: Bands. Then grade C in 50 metres.", "q" to "grade", "grade" to 7, "name" to "Bands", "then" to 5, "in" to 52)
        says("Walking: Nase traverse. Then grade B in 600 metres.", "q" to "grade", "grade" to 0, "name" to "Nase traverse", "then" to 3, "in" to 600)
        says("Grade K 5: Hammer.", "q" to "grade", "grade" to 9, "name" to "Hammer", "k" to true)
        says("A rest: Meadow ledge, bench.", "q" to "grade", "rest" to true, "name" to "Meadow ledge, bench")
        says("The approach: 2400 metres to the head.", "q" to "grade", "approach" to true, "in" to 2400)
    }

    @Test
    fun `where, the last ride and the batteries`() {
        says("Ladders, section 5 of 14. 2,307 metres, 44 percent of the way.", "q" to "where", "name" to "Ladders", "sec" to 5, "of" to 14, "alt" to 2307, "pct" to 44)
        says("On the approach, 400 metres to the head. 1,950 metres.", "q" to "where", "approach" to true, "in" to 400, "alt" to 1950)
        says("No ride down is known for this route.", "q" to "ride", "none" to true)
        says(
            "The last cable car leaves at 17:30. You'd be there at 15:40: 1 hour 50 to spare.",
            "q" to "ride", "ride" to "cable", "dep" to 1050, "at" to 940, "spare" to 110,
        )
        says("The last bus leaves at 17:30. You'd be there at 17:50: 20 minutes late.", "q" to "ride", "ride" to "bus", "dep" to 1050, "at" to 1070, "spare" to -20)
        // By car, and out of season (#83's destinations): no last departure, the arrival only.
        says("No last departure: you go down by car. You'd be at the car at 15:40.", "q" to "ride", "ride" to "car", "at" to 940)
        says("No last cable car today. You'd be there at 15:40.", "q" to "ride", "ride" to "cable", "at" to 940)
        says("No last bus today. You'd be there at 15:40.", "q" to "ride", "ride" to "bus", "at" to 940)
        says("Watch 64 percent, about 9 hours at this rate. Phone 58 percent.", "q" to "battery", "watch" to 64, "hours" to 9, "phone" to 58)
        says("Watch 5 percent, under an hour at this rate.", "q" to "battery", "watch" to 5, "hours" to 0)
        says("Watch 64 percent, about 1 hour at this rate.", "q" to "battery", "watch" to 64, "hours" to 1)
        says("Phone 58 percent.", "q" to "battery", "phone" to 58)
        says("No battery reading yet.", "q" to "battery")
    }

    @Test
    fun `numbers come as the SDK hands them over`() {
        says("In 120 metres, the top.", "q" to "next", "kind" to "top", "in" to 120L)
        says("In 120 metres, the top.", "q" to "next", "kind" to "top", "in" to 120.4)
    }

    @Test
    fun `the commands, and a question not known`() {
        assertEquals("Say what's ahead: on.", Answer.aheadSet(true))
        assertEquals("Say what's ahead: off.", Answer.aheadSet(false))
        assertNull(Answer.words(mapOf("q" to "rain")))
        assertNull(Answer.words(mapOf("q" to "aheadOn")))
    }

    @Test
    fun `durations, clock times and thousands`() {
        assertEquals("1 minute", Answer.dur(0))
        assertEquals("25 minutes", Answer.dur(25))
        assertEquals("1 hour", Answer.dur(60))
        assertEquals("2 hours 5", Answer.dur(125))
        assertEquals("01:05", Answer.clock(65))
        assertEquals("00:30", Answer.clock(1470))
        assertEquals("5", Answer.thousands(5))
        assertEquals("1,005", Answer.thousands(1005))
        assertEquals("12,000", Answer.thousands(12000))
    }
}
