package io.github.wkusnierczyk.ferrata.protocol

import kotlin.math.roundToInt

/**
 * What a spoken cue says is ahead on the ferrata (#231; `mocks/spoken-cues`, the owner's picks 231 A A
 * A A A), and its words. The watch knows the route and the climber's place, so it decides when and
 * sends each thing with its figures (its `premium/source/Spoken.mc`); the phone only turns them into words:
 * metric and short, "Next: 100 metres of grade D", "Exit in 30 metres", "Danger here", "The top. End
 * of the ferrata." Distances are along the path, said to the nearest ten metres ([tens]).
 *
 * On the wire each is one item of a cue's list ([Messages]): `{"kind": "next", "grade": <half steps>,
 * "len": <metres>}` (with `"first": true` at the head, `"k": true` on the K scale), `{"kind": "exit" |
 * "rest" | "danger" | "top", "in": <metres>}` (with `"last": true` for the last exit), `{"kind": "end"}`.
 */
sealed interface Ahead {
    /**
     * A run of one grade starting ahead: [grade] in the route file's half steps (0 walking, 1 A, 2 A/B
     * ... 12 F/G), [length] its metres of path; [first] the ferrata's first, at the head; [kScale] said
     * on the K scale, as the watch's grade setting (#58).
     */
    data class Next(val grade: Int, val length: Int, val first: Boolean = false, val kScale: Boolean = false) : Ahead

    /** A point [metres] of path ahead; [last] for the ferrata's last exit. */
    data class Point(val kind: Kind, val metres: Int, val last: Boolean = false) : Ahead

    /** The top reached: the end of the ferrata. */
    data object End : Ahead

    /** The points, with their id on the wire and the word that says them. */
    enum class Kind(val id: String, val word: String) {
        EXIT("exit", "Exit"),
        REST("rest", "Rest"),
        DANGER("danger", "Danger"),
        TOP("top", "Top"),
    }

    companion object {
        /** The grades' letters: A to F, a half step between two of them "D to E". */
        private const val LETTERS = "ABCDEFG"

        /** Closer than this a point is said to be here. */
        private const val HERE = 5

        /** One item the watch sent, or null for one this version cannot read. */
        fun parse(raw: Any?): Ahead? {
            val map = raw as? Map<*, *> ?: return null
            fun int(key: String) = (map[key] as? Number)?.toInt()
            fun flag(key: String) = map[key] as? Boolean ?: false
            return when (val kind = map["kind"]) {
                "next" -> {
                    val grade = int("grade")?.takeIf { it in 0..12 } ?: return null
                    val length = int("len") ?: return null
                    Next(grade, length, first = flag("first"), kScale = flag("k"))
                }
                "end" -> End
                else -> {
                    val point = Kind.entries.firstOrNull { it.id == kind } ?: return null
                    val metres = int("in") ?: return null
                    Point(point, metres.coerceAtLeast(0), last = flag("last"))
                }
            }
        }

        /** The words for a breath: each item's, in the order the watch sent them. */
        fun words(items: List<Ahead>): String = items.joinToString(" ") { words(it) }

        fun words(item: Ahead): String = when (item) {
            is Next -> "${if (item.first) "First" else "Next"}: ${tens(item.length)} metres of ${grade(item.grade, item.kScale)}."
            is Point -> {
                val what = if (item.kind == Kind.EXIT && item.last) "Last exit" else item.kind.word
                if (item.metres < HERE) "$what here." else "$what in ${tens(item.metres)} metres."
            }
            End -> "The top. End of the ferrata."
        }

        /** Metres said to the nearest ten, never below ten: the place is some 25 m sure. */
        fun tens(metres: Int): Int = ((metres / 10.0).roundToInt() * 10).coerceAtLeast(10)

        /**
         * A grade in words: "grade C", a half step "grade D to E"; on the K scale "grade K 3", "grade K
         * 4 to 5", F/G "grade K 6 plus" (the watch's K names, `Widgets.K_NAME`); 0 is "walking".
         */
        fun grade(half: Int, kScale: Boolean): String {
            if (half <= 0) return "walking"
            val low = (half - 1) / 2
            val name = when {
                kScale && half == 12 -> "K 6 plus"
                kScale -> if (half % 2 == 1) "K ${low + 1}" else "K ${low + 1} to ${low + 2}"
                half % 2 == 1 -> "${LETTERS[low]}"
                else -> "${LETTERS[low]} to ${LETTERS[low + 1]}"
            }
            return "grade $name"
        }
    }
}
