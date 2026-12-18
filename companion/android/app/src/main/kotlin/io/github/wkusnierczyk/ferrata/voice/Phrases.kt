package io.github.wkusnierczyk.ferrata.voice

/**
 * What the climber can ask by voice (#232, 232.5 B), and the phrases that ask it: the fixed set of
 * 232.4, matched by their words, no model (the mock-up's, `mocks/voice-mode`). "What's next", "anything
 * ahead" and "what's coming" all mean [NEXT]. Checked in this order, the first that matches wins, so
 * the commands come before the questions whose words they share, and the last ride before the time
 * ("when's the last cable car").
 *
 * [id] is the question on the wire ([io.github.wkusnierczyk.ferrata.protocol.Messages.ask]); [row] the
 * watch's Ask list row it matches, for the last-ask card when the climber asked by a row.
 */
enum class Question(val id: String, val row: String?, private val pattern: String) {
    AHEAD_ON(
        "aheadOn", null,
        """\b(say what'?s ahead|feedback|cues?|spoken)\b.*\b(on|back)\b|\b(enable|start|turn on|resume)\b.*\b(feedback|cues?|ahead|spoken)\b""",
    ),
    AHEAD_OFF(
        "aheadOff", null,
        """\b(say what'?s ahead|feedback|cues?|spoken)\b.*\b(off|quiet)\b|\b(stop|disable|turn off|mute|silence)\b.*\b(feedback|cues?|ahead|spoken)\b""",
    ),
    BATTERY("battery", "Battery", """\b(battery|batteries|charge|power)\b"""),
    RIDE("ride", "Last ride", """\b(cable ?car|gondola|lift|bus|train|ride|departure|last (one|car)|miss)\b"""),
    EXIT("exit", "Exit", """\b(exit|exits|way off|bail|escape)\b"""),
    TIME("time", "Time left", """\b(how long|time|remaining|left|when|finish|top|summit|end)\b"""),
    GRADE("grade", "Grade", """\b(grade|difficult|difficulty|how hard|hard)\b"""),
    WHERE("where", "Where", """\b(where|altitude|height|elevation|how high)\b"""),
    NEXT("next", "Next", """\b(next|ahead|coming|after this)\b"""),
    ;

    private val regex = Regex(pattern)

    /** A command the phone acts on itself (Say what's ahead), rather than a question for the watch. */
    val command: Boolean get() = row == null

    companion object {
        /** The question [text] asks, or null when no phrase matches. */
        fun match(text: String): Question? {
            val s = " " + text.lowercase().replace('’', '\'').replace(Regex("[^a-z' ]+"), " ") + " "
            return entries.firstOrNull { it.regex.containsMatchIn(s) }
        }

        fun ofId(id: String): Question? = entries.firstOrNull { it.id == id }
    }
}
