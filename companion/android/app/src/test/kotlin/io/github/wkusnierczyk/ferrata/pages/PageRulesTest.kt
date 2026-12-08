package io.github.wkusnierczyk.ferrata.pages

import io.github.wkusnierczyk.ferrata.protocol.Messages
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PageRulesTest {
    private val default = Pages.DEFAULT

    private fun done(t: Toggle) = (t as Toggle.Done).list

    @Test
    fun `a page turned on takes its place in the app's order among those on`() {
        assertEquals(listOf("F4", "1", "2", "5", "14", "28", "31", "32P", "37"), done(PageRules.setOn(default, "2", true)))
        // 16L comes after 19 and before 20 in the app's order; among those on, after 14.
        assertEquals(listOf("F4", "1", "5", "14", "16L", "28", "31", "32P", "37"), done(PageRules.setOn(default, "16L", true)))
        // 32 comes after 32P in the app's order.
        assertEquals(listOf("F4", "1", "5", "14", "28", "31", "32P", "32", "37"), done(PageRules.setOn(default, "32", true)))
    }

    @Test
    fun `a page turned on follows the order as moved, not the app's`() {
        val moved = listOf("F4", "28", "1", "5")
        // 14 goes after the last page on that comes before it in the app's order: 5, the list's last.
        assertEquals(listOf("F4", "28", "1", "5", "14"), done(PageRules.setOn(moved, "14", true)))
        // 3 goes after 1, the last before it in the app's order.
        assertEquals(listOf("F4", "28", "1", "3", "5"), done(PageRules.setOn(moved, "3", true)))
    }

    @Test
    fun `a page before every page on goes first, after F4`() {
        assertEquals(listOf("F4", "1", "28"), done(PageRules.setOn(listOf("F4", "28"), "1", true)))
        assertEquals(listOf("1", "28"), done(PageRules.setOn(listOf("28"), "1", true)))
    }

    @Test
    fun `F4 turned on goes first`() {
        assertEquals(listOf("F4", "28", "1"), done(PageRules.setOn(listOf("28", "1"), "F4", true)))
    }

    @Test
    fun `a page already on stays where it is`() {
        val list = listOf("F4", "28", "1")
        assertEquals(list, done(PageRules.setOn(list, "1", true)))
    }

    @Test
    fun `nothing is locked`() {
        assertEquals(default - "F4", done(PageRules.setOn(default, "F4", false)))
        assertEquals(default - "1", done(PageRules.setOn(default, "1", false)))
    }

    @Test
    fun `turning off the last of pages 1 to 37 is refused`() {
        assertEquals(Toggle.LastPage, PageRules.setOn(listOf("F4", "28"), "28", false))
        assertEquals(Toggle.LastPage, PageRules.setOn(listOf("28"), "28", false))
        // F4 is not one of them: with one page left, F4 still turns off.
        assertEquals(listOf("28"), done(PageRules.setOn(listOf("F4", "28"), "F4", false)))
    }

    @Test
    fun `F4 stays first and nothing goes above it`() {
        assertFalse(PageRules.movable(default, "F4"))
        assertEquals(default, PageRules.moveTo(default, "F4", "14"))
        assertEquals(default, PageRules.moveTo(default, "14", "F4"))
        assertEquals(default, PageRules.moveBy(default, "1", -1))
        assertNull(PageRules.neighbour(default, "1", -1))
    }

    @Test
    fun `a drag moves a page to its target's place`() {
        assertEquals(listOf("F4", "14", "1", "5", "28", "31", "32P", "37"), PageRules.moveTo(default, "14", "1"))
        assertEquals(listOf("F4", "5", "14", "1", "28", "31", "32P", "37"), PageRules.moveTo(default, "1", "14"))
    }

    @Test
    fun `move up and down swap with the neighbour, and stop at the ends`() {
        assertEquals(listOf("F4", "5", "1", "14", "28", "31", "32P", "37"), PageRules.moveBy(default, "5", -1))
        assertEquals(listOf("F4", "1", "14", "5", "28", "31", "32P", "37"), PageRules.moveBy(default, "5", 1))
        assertEquals(default, PageRules.moveBy(default, "37", 1))
        val noF4 = default - "F4"
        assertEquals(noF4, PageRules.moveBy(noF4, "1", -1))
        assertTrue(PageRules.movable(noF4, "1"))
    }

    @Test
    fun `F4 on is pinned first, and nothing else is`() {
        assertTrue(PageRules.pinned(default, "F4"))
        assertFalse(PageRules.pinned(default, "1"))
        assertFalse(PageRules.pinned(default - "F4", "F4"))
    }

    @Test
    fun `a page off cannot move`() {
        assertEquals(default, PageRules.moveTo(default, "2", "1"))
        assertEquals(default, PageRules.moveBy(default, "2", -1))
    }

    @Test
    fun `normalize puts F4 first, drops unknown ids and repeats, and keeps a page on`() {
        assertEquals(listOf("F4", "28", "1"), PageRules.normalize(listOf("28", "F4", "99", "1", "28")))
        assertEquals(listOf("F4", "1"), PageRules.normalize(listOf("F4")))
        assertEquals(listOf("1"), PageRules.normalize(emptyList()))
    }

    @Test
    fun `restore is the default set, in the app's order`() {
        assertEquals(listOf("F4", "1", "5", "14", "28", "31", "32P", "37"), Pages.DEFAULT)
        assertEquals(Pages.DEFAULT, Pages.APP.filter { it in Pages.DEFAULT })
    }

    @Test
    fun `the Off list is in the site's groups and has every page not on`() {
        val off = PageRules.off(default)
        assertEquals(Pages.ALL.size - default.size, off.size)
        assertTrue(off.none { it in default })
        assertEquals(off.map { Pages[it]!!.group }.sorted(), off.map { Pages[it]!!.group })
        // 37 is in What is ahead, so it comes before 32 (Pace and rests) though after it in the app's order.
        val all = PageRules.off(listOf("1"))
        assertTrue(all.indexOf("37") < all.indexOf("32"))
    }

    @Test
    fun `the message carries the pages on, in order`() {
        val list = listOf("F4", "14", "1", "32P")
        assertEquals(mapOf("t" to "pages", "v" to 1, "list" to list), Messages.pages(list))
    }
}
