package io.github.wkusnierczyk.ferrata

/** The app's screens: the setup checklist (first run), the climb screen, Pages, and About. */
enum class Screen { SETUP, CLIMB, PAGES, ABOUT }

/**
 * The screen [shown] for the one chosen, and the one kept as chosen ([screen]). The checklist takes
 * the climb screen's place while Garmin Connect or the watch is missing. Pages is Premium's (#296):
 * with Ferrata (Lite) on the watch the climb screen is shown instead, and chosen.
 */
data class Route(val shown: Screen, val screen: Screen) {
    companion object {
        fun of(screen: Screen, missing: Boolean, pagesLive: Boolean): Route = when {
            missing && screen == Screen.CLIMB -> Route(Screen.SETUP, screen)
            // Left for good: it does not come back by itself should the edition change again.
            screen == Screen.PAGES && !pagesLive -> Route(Screen.CLIMB, Screen.CLIMB)
            else -> Route(screen, screen)
        }
    }
}
