package io.github.wkusnierczyk.ferrata.pages

/**
 * One of the watch's pages as the site (`docs/`) shows it: its id as the watch names it
 * (`PageSet.IDS` in `source/PageSet.mc`, and F4), its title, a short description for the list, the
 * site's group, and the site's full text for the page's detail. From the mock-up
 * (`mocks/default-pages` in the workspace, its `PAGES`).
 */
data class Page(val id: String, val title: String, val group: Int, val summary: String, val full: String)

object Pages {
    /** The approach's own screen: first while on, on the approach only. */
    const val F4 = "F4"

    /** The site's groups, by [Page.group]. */
    val GROUPS = listOf(
        "Before the climb", "The route", "Grades ahead", "The route around the edge", "Done and left",
        "Per grade", "Time, light and battery", "What is ahead", "Pace and rests",
    )

    /** Every page, in the app's order: F4, then the watch's cycle (`PageSet.IDS`). */
    val ALL = listOf(
        Page("F4", "Approach", 0,
            "The walk to the head: its distance and time. On the approach only.",
            "The approach's own screen: the distance and the time to the head of the ferrata. It shows on the approach only, and the approach opens on it."),
        Page("1", "Profile", 1,
            "The ferrata from the side, your place on it, metres climbed and to go.",
            "The ferrata from the side. The line on the left shows the metres climbed and the metres to go; the boxes at the bottom, the grade you are on."),
        Page("2", "Profile, close up", 1,
            "The profile zoomed to about 100 m of path around you.",
            "The same profile zoomed to about 100 m of path around you, so the next stretch of rock is easy to read."),
        Page("3", "Front view", 1,
            "The face as you see it, with rests, exits and dangers; the next grade.",
            "The route as you see it looking at the face, with rests, exits and dangers as rings. On the left: the next grade with how far it is, your current grade, and your altitude."),
        Page("4", "Front view, close up", 1,
            "The front view zoomed in around you.",
            "The front view zoomed in around you, with the same altitude and grades on the left."),
        Page("5", "Difficulty column", 2,
            "The grades ahead as boxes, with the altitudes where they change.",
            "A column of grade boxes: yours filled, the one behind you below, the next three above. Beside the boxes, the altitudes where the grade changes, so you can match them to the altitude you read."),
        Page("6", "Column, metres to go", 2,
            "As page 5, counted in metres from your section's foot.",
            "As page 5, with the altitudes counted from the bottom of your section: how many metres until the grade changes."),
        Page("7", "Ascent and column", 2,
            "Your altitude, metres climbed and to go, beside the grade column.",
            "Your altitude at the top, a line on the left with the metres climbed and to go, and the grade column beside it."),
        Page("12", "Gauge by length", 3,
            "The whole ferrata as a ring, by length; your grade in the middle.",
            "The whole ferrata as a ring around the screen, each section taking the share proportional to its length, with your grade large in the middle, what comes next above it and your altitude below."),
        Page("13", "Gauge by ascent", 3,
            "The ring by ascent: steep walls take more room than walks.",
            "The same ring with each section proportional to the ascent it climbs, so steep walls take more room than long walks."),
        Page("14", "Current grade", 3,
            "The grade you are on, large; what comes next and your altitude.",
            "The grade you are on, large. Around the edge, the ascent with your current position indicated."),
        Page("15", "Section preview", 3,
            "Step through any section: its grade, altitudes and points.",
            "Look at any section of the route, ahead or behind: its grade, the altitudes at its foot and top, and the points of interest, such as a rest or a danger."),
        Page("16", "Done", 4,
            "Distance, ascent and time done, of the ferrata's total.",
            "Distance, ascent and time, each as done so far of the ferrata's total. The time leaves pauses out."),
        Page("17", "Distance done", 4,
            "The distance done, large, of the total.",
            "The distance along the route done, large, of the total."),
        Page("18", "Ascent done", 4,
            "The metres climbed, large, of the total ascent.",
            "The metres climbed, large, of the ferrata's total ascent."),
        Page("19", "Time done", 4,
            "The time on the ferrata, large, of the estimated total.",
            "The time on the ferrata so far, large, of the estimated total at your pace."),
        Page("16L", "Left", 4,
            "Distance, ascent and time still to go.",
            "As page 16, with what is left: the distance, the ascent and the time still to go."),
        Page("17L", "Distance left", 4,
            "The distance still to go, large.",
            "The distance still to go, large, of the total."),
        Page("18L", "Ascent left", 4,
            "The metres still to climb, large.",
            "The metres still to climb, large, of the total."),
        Page("19L", "Time left", 4,
            "The time still to go at your pace, large.",
            "The time still to go at your pace, large, of the estimated total."),
        Page("20", "Time per grade", 5,
            "How long you have spent in each grade.",
            "How long you have spent in each grade, one row per grade, the hardest at the top."),
        Page("21", "Ascent per grade", 5,
            "How many metres you have climbed in each grade.",
            "How many metres you have climbed in each grade, one row per grade, the hardest at the top."),
        Page("22", "Last departure", 6,
            "Will you make the last cable car or bus: the times and the margin.",
            "The time now, at the top and at the cable car or bus, and its last departure, with the margin coloured green, yellow or red."),
        Page("23", "Last departure, from now", 6,
            "As page 22, as durations from now.",
            "The same as page 22, as durations from now instead of clock times."),
        Page("24", "Daylight", 6,
            "Daylight now, at the top and at the cable car or bus.",
            "The time now, at the top and at the cable car or bus, each with a sign for the light then: a sun, an outlined sun at dusk and dawn, a moon."),
        Page("25", "Daylight, from now", 6,
            "As page 24, as durations from now.",
            "The same as page 24, as durations from now."),
        Page("26", "Battery", 6,
            "Will the watch and the phone last: now, at the top, at the bus.",
            "Whether the watch and the phone will last: now, at the top and at the cable car or bus, each coloured by the charge expected then."),
        Page("27", "Battery, from now", 6,
            "As page 26, as durations from now.",
            "The same as page 26, as durations from now."),
        Page("28", "Next exit", 7,
            "Distance, ascent and time to the next way off.",
            "What is left to the next way off the ferrata. Past the last exit it shows the same to the top, the only way out."),
        Page("29", "Next rest", 7,
            "Distance, ascent and time to the next rest.",
            "What is left to the start of the next rest."),
        Page("30", "Next danger", 7,
            "Distance, ascent and time to the next marked danger.",
            "What is left to the next spot the route marks as dangerous."),
        Page("31", "To the top", 7,
            "Distance, ascent and time to the top.",
            "What is left to the top."),
        Page("32P", "Vertical speed", 8,
            "Metres an hour, now and on average.",
            "Metres an hour, now (over the last 3 minutes) and on average since the head."),
        Page("32", "Against the guidebook", 8,
            "Your vertical speed against the guidebook's pace.",
            "The same speeds, coloured against the guidebook: green faster, blue on pace, yellow up to a quarter slower, red slower."),
        Page("33", "Against your last climb", 8,
            "Your vertical speed against your last climb of this route.",
            "The same speeds, compared with your own last saved climb of this route."),
        Page("34", "Against a partner", 8,
            "Your vertical speed against a partner climbing now.",
            "The same speeds, compared with a partner climbing now (#82)."),
        Page("35", "Moving and resting", 8,
            "Time moving and resting, and how many stops.",
            "The time moving, resting and in total since the start, and how many stops. Standing still for 2 minutes is a rest."),
        Page("36", "Moving and resting, large", 8,
            "The moving and resting times, large.",
            "The moving and resting times large, the total and the stops underneath."),
        Page("37", "Ahead in the hard grades", 7,
            "Ascent and time still ahead in the three hardest grades.",
            "The ascent and the time still ahead in the three hardest grades, one row each, in the grade's colour."),
    )

    private val byId = ALL.associateBy { it.id }

    /** The app's order: a page turned on takes its place in it among the pages on (125.1). */
    val APP: List<String> = ALL.map { it.id }

    /** The Off list's order: the site's groups, the app's order within each. */
    val SITE: List<String> = ALL.sortedBy { it.group }.map { it.id }

    /** The default set (owner, 2026-12-06, 125.2), as the watch's `PageSet.DEFAULT`. */
    val DEFAULT = listOf(F4, "1", "5", "14", "28", "31", "32P", "37")

    operator fun get(id: String): Page? = byId[id]

    /** The site's still, in the app's assets (`docs/stills`, linked). */
    fun still(id: String) = "stills/page-$id.gif"

    /** The site's animation, in the app's assets (`docs/gifs`, linked). */
    fun animation(id: String) = "gifs/page-$id.gif"

    /**
     * Pages the app draws itself rather than show the site's picture: F4 has none, and the site's
     * 32P is page 32's, with a guidebook box 32P has not (#236).
     */
    val DRAWN = setOf(F4, "32P")
}
