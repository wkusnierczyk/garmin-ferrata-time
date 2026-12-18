package io.github.wkusnierczyk.ferrata.protocol

import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Voice mode's answers (#232; `mocks/voice-mode`, the owner's picks of 2026-12-18) in words. The watch
 * works out each answer from what its pages count and sends the figures (232.6 A; its
 * `premium/source/Answers.mc`); the phone only turns them into words, as it does the spoken cues
 * ([Ahead]), and says them. The watch shows the same sentences, made from the same figures: the two
 * sides' tests hold the same cases (`AnswerTest`, `AnswersTest.mc`).
 *
 * The figures, beside `"q"` (the question) and `"row"` (asked by a row of the watch's Ask list):
 * - next: `"kind"` grade (with `"grade"`, `"len"`, `"k"`), exit, rest, danger (each with `"name"` when
 *   known), top, head (on the approach) or none (at the top), and `"in"`, metres of path;
 * - time: `"min"` to the top at the climber's pace, `"at"` the top's minute of the day;
 * - exit: `"in"`, `"min"`, `"name"`, `"last"`; or `"none"` and the `"min"` to the top;
 * - grade: `"grade"`, `"k"`, `"name"`, the next grade `"then"` `"in"` metres; or `"rest"` and `"name"`;
 *   or `"approach"` and `"in"`;
 * - where: `"name"`, `"sec"` of `"of"`, `"alt"`, `"pct"`; or `"approach"`, `"in"`, `"alt"`;
 * - ride: `"ride"` (cable, bus or car: the climber's own, never a last departure), `"at"`, and with a
 *   last departure for the date `"dep"` and `"spare"` (negative once missed; none out of season); or
 *   `"none"` (no destination for the route);
 * - battery: `"watch"`, `"hours"` at its rate, `"phone"`, each when known.
 */
object Answer {
    /** The words for the watch's [figures]; null for a question this version does not know. */
    fun words(figures: Map<String, Any?>): String? {
        val a = Figures(figures)
        return when (figures["q"]) {
            "next" -> next(a)
            "exit" -> exit(a)
            "time" -> "About ${dur(a.int("min"))} to the top at your pace. The top at ${clock(a.int("at"))}."
            "grade" -> grade(a)
            "where" -> where(a)
            "ride" -> ride(a)
            "battery" -> battery(a)
            else -> null
        }
    }

    /** A command's words once done (#232: Say what's ahead on or off). */
    fun aheadSet(on: Boolean): String = "Say what's ahead: ${if (on) "on" else "off"}."

    private fun next(a: Figures): String {
        val name = a.text("name")
        val kind = a.text("kind")
        if (kind == "none") return "Nothing ahead: you are at the top."
        val s = "In ${Ahead.tens(a.int("in"))} metres"
        return when (kind) {
            "grade" -> "$s: ${said(a.int("grade"), a.flag("k"))}, for ${Ahead.tens(a.int("len"))} metres."
            "exit" -> s + if (name != null) ", the exit at $name." else ", an exit."
            "rest" -> s + if (name != null) ", a rest: $name." else ", a rest."
            "danger" -> s + if (name != null) ", danger: $name." else ", danger."
            "head" -> "$s, the head of the ferrata."
            else -> "$s, the top."
        }
    }

    private fun exit(a: Figures): String {
        if (a.flag("none")) return "No exit ahead. The only way off is the top: ${dur(a.int("min"))}."
        val name = a.text("name")
        val s = "${if (name != null) "The exit at $name" else "The next exit"}: ${Ahead.tens(a.int("in"))} metres, about ${dur(a.int("min"))}."
        return if (a.flag("last")) "$s It is the last one." else s
    }

    private fun grade(a: Figures): String {
        if (a.flag("approach")) return "The approach: ${Ahead.tens(a.int("in"))} metres to the head."
        val name = a.text("name").orEmpty()
        if (a.flag("rest")) return "A rest: $name."
        val g = a.int("grade")
        val k = a.flag("k")
        var s = "${if (g == 0) "Walking" else "Grade ${scale(g, k)}"}: $name."
        if (a.has("then")) {
            val t = a.int("then")
            s += "${if (t == 0) " Then walking" else " Then grade ${scale(t, k)}"} in ${Ahead.tens(a.int("in"))} metres."
        }
        return s
    }

    private fun where(a: Figures): String {
        val alt = thousands(a.int("alt"))
        if (a.flag("approach")) return "On the approach, ${Ahead.tens(a.int("in"))} metres to the head. $alt metres."
        return "${a.text("name").orEmpty()}, section ${a.int("sec")} of ${a.int("of")}. $alt metres, ${a.int("pct")} percent of the way."
    }

    private fun ride(a: Figures): String {
        if (a.flag("none")) return "No ride down is known for this route."
        val at = clock(a.int("at"))
        if (a.text("ride") == "car") return "No last departure: you go down by car. You'd be at the car at $at."
        val what = if (a.text("ride") == "bus") "bus" else "cable car"
        // Out of season (#83's destinations): no last departure today.
        if (!a.has("dep")) return "No last $what today. You'd be there at $at."
        val m = a.int("spare")
        return "The last $what leaves at ${clock(a.int("dep"))}. You'd be there at $at: " +
            if (m >= 0) "${dur(m)} to spare." else "${dur(-m)} late."
    }

    private fun battery(a: Figures): String {
        val parts = mutableListOf<String>()
        if (a.has("watch")) {
            var s = "Watch ${a.int("watch")} percent"
            if (a.has("hours")) {
                val h = a.int("hours")
                s += if (h < 1) ", under an hour at this rate" else ", about $h ${if (h == 1) "hour" else "hours"} at this rate"
            }
            parts += "$s."
        }
        if (a.has("phone")) parts += "Phone ${a.int("phone")} percent."
        return if (parts.isEmpty()) "No battery reading yet." else parts.joinToString(" ")
    }

    /** A grade said: "grade D to E", "grade K 4 to 5", "walking" (the spoken cues', [Ahead.grade]). */
    private fun said(g: Int, k: Boolean): String = Ahead.grade(g, k)

    /** A grade's name in words, without "grade": "C", "D to E", "K 3", "K 6 plus". */
    private fun scale(g: Int, k: Boolean): String = Ahead.grade(g, k).removePrefix("grade ")

    /** A duration in words: "1 minute", "25 minutes", "1 hour", "2 hours 5"; never below a minute. */
    fun dur(min: Int): String {
        val m = min.coerceAtLeast(1)
        val h = m / 60
        val r = m % 60
        if (h == 0) return "$r minute${if (r == 1) "" else "s"}"
        val hs = "$h hour${if (h == 1) "" else "s"}"
        return if (r > 0) "$hs $r" else hs
    }

    /** A minute of the day as a 24-hour clock: "09:05". */
    fun clock(m: Int): String {
        val v = Math.floorMod(m, 1440)
        return "%02d:%02d".format(v / 60, v % 60)
    }

    /** A whole number with commas between thousands: "2,912". */
    fun thousands(n: Int): String = (if (n < 0) "-" else "") + "%,d".format(java.util.Locale.ROOT, abs(n)).replace(' ', ',')

    /** The figures as the SDK hands them over: numbers as Integer, Long or Double, flags as Boolean. */
    private class Figures(private val map: Map<String, Any?>) {
        fun has(key: String) = map[key] != null
        fun int(key: String) = when (val v = map[key]) {
            is Int -> v
            is Number -> v.toDouble().roundToInt()
            else -> 0
        }
        fun flag(key: String) = map[key] as? Boolean ?: false
        fun text(key: String) = map[key] as? String
    }
}
