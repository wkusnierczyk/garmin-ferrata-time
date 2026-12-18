package io.github.wkusnierczyk.ferrata.voice

/**
 * What the climber can ask by voice (#232, 232.5 B), and the phrases that ask it: the fixed set of
 * 232.4, matched by their words, no model (the mock-up's, `mocks/voice-mode`). "What's next", "anything
 * ahead" and "what's coming" all mean [NEXT]. The commands come first ([command]): words about the
 * spoken cues, their action deciding which. Then the questions, in this order, the first that matches
 * winning, so the last ride comes before the time ("when's the last cable car").
 *
 * [id] is the question on the wire ([io.github.wkusnierczyk.ferrata.protocol.Messages.ask]); [row] the
 * watch's Ask list row it matches, for the last-ask card when the climber asked by a row.
 */
enum class Question(val id: String, val row: String?, private val pattern: String) {
    AHEAD_ON("aheadOn", null, """\b(on|back|enable|start|resume)\b"""),
    AHEAD_OFF("aheadOff", null, """\b(off|stop|disable|mute|silence|quiet)\b"""),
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
            if (CUES.containsMatchIn(s)) return command(s)
            val first = entries.firstOrNull { !it.command && it.regex.containsMatchIn(s) }
            // The next of a kind: what's next, unless the battery, the last ride or the exit came first.
            if (NEXT_KIND.containsMatchIn(s) && first !in listOf(BATTERY, RIDE, EXIT)) return NEXT
            return first
        }

        /**
         * The next of a kind, "how long to the next rest", is what's next, not the time to the top (the
         * review of PR #306); the next exit is the exit's, which comes before.
         */
        private val NEXT_KIND = Regex("""\bnext (rest|danger|grade|section|bit|part|stretch|pitch)\b""")

        /**
         * A question about the cues, by its form (Codex on PR #306): a question word or an auxiliary
         * first, negated or not, after a filler ("is the feedback on?", "isn't it on?", "do I have
         * feedback on?", "have I got the cues on?", "did I turn it off?"). Not a command, and not
         * understood. A request with can, could, will or would ("can you turn off the feedback") is a
         * command, and so is one with please.
         */
        private val STATUS = Regex(
            """^ *(?:(?:hey|ok|okay|so|and|um|uh|now|well) +)*""" +
                """(?:is|are|was|were|am|isn't|aren't|wasn't|weren't|isnt|arent|do|does|did|don't|doesn't|didn't|dont|doesnt|didnt|""" +
                """have|has|had|haven't|hasn't|havent|hasnt|what|what's|whats|which|why|how|how's|hows|when|where|who|should|shall)\b""",
        )

        /** Say what's ahead, by its name. */
        private val SAY_AHEAD = Regex("""\bsay what'?s ahead\b""")

        /** What the spoken cues are called: Say what's ahead, feedback, the cues. */
        private val CUES = Regex("""\b(say what'?s ahead|feedback|cues?|spoken)\b""")

        /**
         * A command: words naming the spoken cues ([CUES]; a verb alone, "a rest stop ahead", never is,
         * the review of PR #306) and what to do with them. The action decides, an off word anywhere
         * winning over an on word (Codex on PR #306: "stop feedback on the phone" is off, though "on"
         * follows), so a stop is never heard as a start; a question about them, or neither word, none.
         */
        private fun command(s: String): Question? {
            if (STATUS.containsMatchIn(s)) return null
            return when {
                AHEAD_OFF.regex.containsMatchIn(s) -> AHEAD_OFF
                AHEAD_ON.regex.containsMatchIn(s) -> AHEAD_ON
                // Asked to say what's ahead, with no on or off: the question (Codex on PR #306).
                SAY_AHEAD.containsMatchIn(s) -> NEXT
                else -> null
            }
        }

        fun ofId(id: String): Question? = entries.firstOrNull { it.id == id }
    }
}
