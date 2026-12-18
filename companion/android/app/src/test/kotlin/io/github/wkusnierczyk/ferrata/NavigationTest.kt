package io.github.wkusnierczyk.ferrata

import org.junit.Assert.assertEquals
import org.junit.Test

/** Which screen shows, and which stays chosen (#296: Pages is Premium's). */
class NavigationTest {
    @Test
    fun `Pages with Lite shows the climb screen, and stays left for it`() {
        assertEquals(Route(Screen.CLIMB, Screen.CLIMB), Route.of(Screen.PAGES, missing = false, pagesLive = false))
    }

    @Test
    fun `Pages with Premium or the Demo is shown`() {
        assertEquals(Route(Screen.PAGES, Screen.PAGES), Route.of(Screen.PAGES, missing = false, pagesLive = true))
    }

    @Test
    fun `the checklist shows in the climb screen's place while something is missing, which stays chosen`() {
        assertEquals(Route(Screen.SETUP, Screen.CLIMB), Route.of(Screen.CLIMB, missing = true, pagesLive = true))
        assertEquals(Route(Screen.ABOUT, Screen.ABOUT), Route.of(Screen.ABOUT, missing = true, pagesLive = false))
    }
}
