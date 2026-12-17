package io.github.wkusnierczyk.ferrata.audio

import org.junit.Assert.assertEquals
import org.junit.Test

/** Tones and words one at a time (#231's review): each starts once the one before has finished. */
class TurnsTest {
    private val log = mutableListOf<String>()
    private val done = mutableMapOf<String, () -> Unit>()
    private val turns = Turns()

    private fun add(name: String) = turns.add { finished ->
        log += "start $name"
        done[name] = finished
    }

    @Test
    fun `the first starts at once, the next when it has finished`() {
        add("tone")
        add("words")
        assertEquals(listOf("start tone"), log)
        done.getValue("tone")()
        assertEquals(listOf("start tone", "start words"), log)
    }

    @Test
    fun `finishing twice counts once`() {
        add("a")
        add("b")
        add("c")
        done.getValue("a")()
        done.getValue("a")()
        assertEquals(listOf("start a", "start b"), log)
        done.getValue("b")()
        assertEquals(listOf("start a", "start b", "start c"), log)
    }

    @Test
    fun `one that finishes as it starts lets the next start`() {
        turns.add { finished -> log += "start a"; finished() }
        add("b")
        assertEquals(listOf("start a", "start b"), log)
    }

    @Test
    fun `clear drops those waiting, and the next starts at once`() {
        add("a")
        add("b")
        turns.clear()
        done.getValue("a")()
        assertEquals(listOf("start a"), log)
        add("c")
        assertEquals(listOf("start a", "start c"), log)
    }
}
