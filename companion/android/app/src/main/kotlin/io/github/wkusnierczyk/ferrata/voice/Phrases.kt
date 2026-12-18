package io.github.wkusnierczyk.ferrata.voice

/**
 * What the climber can ask by voice (#232, 232.5 B), and the phrases that ask it: the fixed set of
 * 232.4, matched by their words, no model (the mock-up's, `mocks/voice-mode`). "What's next", "anything
 * ahead" and "what's coming" all mean [NEXT].
 *
 * **The rule for the two commands** (Say what's ahead on and off; the reviews of PR #306). A phrase is
 * a command only when it has an explicit action governing the feature's name:
 * - **the name**: "say what's ahead" (or saying, telling me, announcing; "what is ahead"), "what's
 *   ahead" after an action, "feedback", "the cues", "spoken cues", or a bare "ahead" with turn or switch
 *   on or off and nothing else ("turn off ahead");
 * - **the action**: before the name, turn on or off, switch on or off, stop, quit, mute, silence,
 *   disable (off), start, resume, enable, unmute (on); or turn or switch, the name, then on or off
 *   ("turn the feedback off"); or on, off, back on or quiet right after the name at the end ("cues off",
 *   "say what is ahead off"), so "on this section" is no action.
 *
 * And never when it is a question or a report: a question word or an auxiliary anywhere before the name
 * ("is the feedback on?", "can I turn off the feedback?"), "if" or "whether" anywhere ("check if the
 * feedback is off", "can you tell me if the feedback is on"), or a copula anywhere once the name is
 * taken out ("the feedback's on", "cues are off"). A polite request is not a question (the owner, Q24 on
 * PR #306): "can you", "could you", "would you" or "will you", with or without please, at the start
 * counts as please does, so "can you turn off the feedback?" is a command. The danger warnings are never changed by mistake: a phrase in doubt is no command. What is not
 * a command falls to the questions, in this order, the first that matches winning, so the last ride
 * comes before the time ("when's the last cable car"), and the next of a kind is next ("how long to the
 * next rest").
 *
 * [id] is the question on the wire ([io.github.wkusnierczyk.ferrata.protocol.Messages.ask]); [row] the
 * watch's Ask list row it matches, for the last-ask card when the climber asked by a row.
 */
enum class Question(val id: String, val row: String?, private val pattern: String) {
    AHEAD_ON("aheadOn", null, ""),
    AHEAD_OFF("aheadOff", null, ""),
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
            val s = text.lowercase().replace('’', '\'').replace(Regex("[^a-z' ]+"), " ").replace(Regex(" +"), " ").trim()
            command(s)?.let { return it }
            val first = entries.firstOrNull { !it.command && it.regex.containsMatchIn(s) }
            // The next of a kind: what's next, unless the battery, the last ride or the exit came first.
            if (NEXT_KIND.containsMatchIn(s) && first !in listOf(BATTERY, RIDE, EXIT)) return NEXT
            return first
        }

        /** The next of a kind, "how long to the next rest"; the next exit is the exit's, which comes before. */
        private val NEXT_KIND = Regex("""\bnext (rest|danger|grade|section|bit|part|stretch|pitch)\b""")

        /** The feature's name (above). */
        private val NAME = Regex(
            """\b(?:(?:say|saying|tell me|telling me|announce|announcing) )?what(?:'s| is) ahead\b|""" +
                """\b(?:spoken )?cues?\b|\bfeedback\b|\bspoken\b""",
        )

        /** Say, saying, telling me or announcing before "what's ahead". */
        private val SAID = Regex("""^(?:say|saying|tell me|telling me|announce|announcing) """)

        /** A bare "ahead", the whole phrase: turn or switch it on or off. */
        private val BARE = Regex("""^(?:please )?(?:turn|switch) (?:(on|off) (?:the )?ahead|ahead (on|off))(?: please)?$""")

        /** The actions before the name, the nearest one governing, and those that turn it on. */
        private val ACTION = Regex("""\b(turn on|switch on|start|resume|enable|unmute|turn off|switch off|stop|quit|mute|silence|disable)\b""")
        private val ON_WORDS = setOf("turn on", "switch on", "start", "resume", "enable", "unmute")

        /** Turn or switch, the name, then on or off. */
        private fun split(name: String) = Regex("""\b(?:turn|switch) (?:[a-z']+ ){0,3}?${Regex.escape(name)} (?:back )?(on|off)\b""")

        /** On, off, back on or quiet right after the name, at the end. */
        private fun trailing(name: String) = Regex("""${Regex.escape(name)} (?:back )?(on|off|quiet)(?: (?:please|again|now))*$""")

        /** A question or a report: a question word or an auxiliary (before the name), if or whether, a copula. */
        private val ASKING = Regex(
            """\b(?:is|are|was|were|am|isn't|aren't|wasn't|weren't|isnt|arent|do|does|did|don't|doesn't|didn't|""" +
                """dont|doesnt|didnt|have|has|had|haven't|hasn't|havent|hasnt|can|could|will|would|won't|shall|should|""" +
                """may|might|must|what|what's|whats|which|why|how|how's|hows|when|where|who|whose)\b""",
        )
        private val IF = Regex("""\b(?:if|whether)\b""")

        /** A polite request's opening, which is no question: taken off before looking for one. */
        private val POLITE = Regex("""^(?:please )?(?:(?:can|could|would|will) you (?:please )?)?""")
        private val COPULA = Regex("""\b(?:is|are|was|were|am|isn't|aren't|wasn't|weren't|isnt|arent)\b|\b(?!let's\b)[a-z]+'s\b""")

        private fun direction(word: String) = if (word == "on" || word in ON_WORDS) AHEAD_ON else AHEAD_OFF

        /** The command [s] gives by the rule above, or null when it gives none. */
        private fun command(s: String): Question? {
            BARE.find(s)?.let { m -> return direction(m.groupValues[1].ifEmpty { m.groupValues[2] }) }
            if (IF.containsMatchIn(s)) return null
            val name = NAME.find(s) ?: return null
            val before = s.substring(0, name.range.first)
            if (ASKING.containsMatchIn(POLITE.replaceFirst(before, ""))) return null
            if (COPULA.containsMatchIn(NAME.replace(s, " "))) return null
            val action = ACTION.findAll(before).lastOrNull()
            // "what's ahead" names the feature only after "say" or an action: alone it is the question.
            if (name.value.startsWith("what") && action == null) return null
            if (action != null) return direction(action.value)
            split(name.value).find(s)?.let { return direction(it.groupValues[1]) }
            trailing(name.value).find(s)?.let { return direction(it.groupValues[1]) }
            return null
        }

        fun ofId(id: String): Question? = entries.firstOrNull { it.id == id }
    }
}
