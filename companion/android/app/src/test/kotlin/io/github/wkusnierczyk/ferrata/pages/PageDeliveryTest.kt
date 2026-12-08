package io.github.wkusnierczyk.ferrata.pages

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PageDeliveryTest {
    @Test
    fun `the status is on the watch, sending to a greeted watch, or waiting`() {
        assertEquals(PagesStatus.ON_WATCH, PagesStatus.of(pending = false, greeted = false))
        assertEquals(PagesStatus.ON_WATCH, PagesStatus.of(pending = false, greeted = true))
        assertEquals(PagesStatus.SENDING, PagesStatus.of(pending = true, greeted = true))
        assertEquals(PagesStatus.WAITING, PagesStatus.of(pending = true, greeted = false))
    }

    @Test
    fun `a failed send is tried again a few times, each wait longer, then left to the next message`() {
        val waits = generateSequence(0) { it + 1 }.map { PageRetry.delay(it) }.takeWhile { it != null }.toList()
        assertEquals(PageRetry.DELAYS_MS, waits)
        assertEquals(waits.sortedBy { it }, waits)
        assertNull(PageRetry.delay(PageRetry.DELAYS_MS.size))
    }
}
