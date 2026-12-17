package io.github.wkusnierczyk.ferrata.protocol

import io.github.wkusnierczyk.ferrata.protocol.Ahead.Kind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** The spoken cues' words (#231, mocks/spoken-cues, the owner's picks 231 A A A A A): metric, short. */
class AheadTest {
    @Test
    fun `a new grade says its run's length and its grade, the first at the head`() {
        assertEquals("First: 600 metres of grade A.", Ahead.words(Ahead.Next(1, 600, first = true)))
        assertEquals("Next: 70 metres of grade B.", Ahead.words(Ahead.Next(3, 72)))
        assertEquals("Next: 460 metres of grade C.", Ahead.words(Ahead.Next(5, 462)))
        assertEquals("Next: 150 metres of grade D to E.", Ahead.words(Ahead.Next(8, 152)))
        assertEquals("Next: 30 metres of grade F to G.", Ahead.words(Ahead.Next(12, 32)))
        assertEquals("Next: 100 metres of walking.", Ahead.words(Ahead.Next(0, 100)))
    }

    @Test
    fun `on the K scale the grade is its K number`() {
        assertEquals("Next: 150 metres of grade K 4 to 5.", Ahead.words(Ahead.Next(8, 152, kScale = true)))
        assertEquals("Next: 140 metres of grade K 4.", Ahead.words(Ahead.Next(7, 144, kScale = true)))
        assertEquals("Next: 100 metres of grade K 1.", Ahead.words(Ahead.Next(1, 100, kScale = true)))
        assertEquals("Next: 100 metres of grade K 6 plus.", Ahead.words(Ahead.Next(12, 100, kScale = true)))
        assertEquals("Next: 100 metres of walking.", Ahead.words(Ahead.Next(0, 100, kScale = true)))
    }

    @Test
    fun `a point says how far, to ten metres, or here`() {
        assertEquals("Danger in 30 metres.", Ahead.words(Ahead.Point(Kind.DANGER, 29)))
        assertEquals("Exit in 30 metres.", Ahead.words(Ahead.Point(Kind.EXIT, 30)))
        assertEquals("Last exit in 30 metres.", Ahead.words(Ahead.Point(Kind.EXIT, 31, last = true)))
        assertEquals("Rest in 70 metres.", Ahead.words(Ahead.Point(Kind.REST, 66)))
        assertEquals("Top in 30 metres.", Ahead.words(Ahead.Point(Kind.TOP, 30)))
        assertEquals("Danger in 10 metres.", Ahead.words(Ahead.Point(Kind.DANGER, 5)))
        assertEquals("Danger here.", Ahead.words(Ahead.Point(Kind.DANGER, 4)))
        assertEquals("Last exit here.", Ahead.words(Ahead.Point(Kind.EXIT, 0, last = true)))
    }

    @Test
    fun `the end at the top`() {
        assertEquals("The top. End of the ferrata.", Ahead.words(Ahead.End))
    }

    @Test
    fun `a breath says its items in the order sent`() {
        val items = listOf(Ahead.Point(Kind.EXIT, 30, last = true), Ahead.Next(6, 72))
        assertEquals("Last exit in 30 metres. Next: 70 metres of grade C to D.", Ahead.words(items))
    }

    @Test
    fun `distances round to the nearest ten, never below ten`() {
        assertEquals(10, Ahead.tens(5))
        assertEquals(10, Ahead.tens(14))
        assertEquals(20, Ahead.tens(15))
        assertEquals(460, Ahead.tens(462))
        assertEquals(10, Ahead.tens(0))
    }

    @Test
    fun `an item is read from the watch's dictionary`() {
        assertEquals(Ahead.Next(8, 152), Ahead.parse(mapOf("kind" to "next", "grade" to 8, "len" to 152)))
        assertEquals(
            Ahead.Next(1, 600, first = true, kScale = true),
            Ahead.parse(mapOf("kind" to "next", "grade" to 1L, "len" to 600L, "first" to true, "k" to true)),
        )
        assertEquals(Ahead.Point(Kind.DANGER, 30), Ahead.parse(mapOf("kind" to "danger", "in" to 30)))
        assertEquals(Ahead.Point(Kind.EXIT, 30, last = true), Ahead.parse(mapOf("kind" to "exit", "in" to 30, "last" to true)))
        assertEquals(Ahead.Point(Kind.REST, 0), Ahead.parse(mapOf("kind" to "rest", "in" to -3)))
        assertEquals(Ahead.Point(Kind.TOP, 30), Ahead.parse(mapOf("kind" to "top", "in" to 30)))
        assertEquals(Ahead.End, Ahead.parse(mapOf("kind" to "end")))
    }

    @Test
    fun `an item this version cannot read is null`() {
        listOf(
            null,
            "danger",
            mapOf("in" to 30),
            mapOf("kind" to "lap", "in" to 30),
            mapOf("kind" to "danger"),
            mapOf("kind" to "danger", "in" to "30"),
            mapOf("kind" to "next", "len" to 100),
            mapOf("kind" to "next", "grade" to 5),
            mapOf("kind" to "next", "grade" to 13, "len" to 100),
            mapOf("kind" to "next", "grade" to -1, "len" to 100),
        ).forEach { assertNull("$it", Ahead.parse(it)) }
    }
}
