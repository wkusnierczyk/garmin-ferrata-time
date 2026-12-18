package io.github.wkusnierczyk.ferrata.protocol

/**
 * The messages between Ferrata on the watch and this app, through Garmin Connect's messaging
 * (`Toybox.Communications` on the watch, the Connect IQ Mobile SDK here). Each is a dictionary
 * with its type `t` and the format's version `v`; the SDK hands a Monkey C dictionary over as a
 * `Map` with `String` keys, and numbers as `Integer` or `Long`.
 *
 * - watch to phone, hello: `{"t": "hello", "v": 1}`, when Ferrata starts on the watch, and every
 *   minute while this app does not listen.
 * - watch to phone, bye: `{"t": "bye", "v": 1}`, when Ferrata stops on the watch (best effort): the
 *   app stops sending it its battery (#81).
 * - watch to phone, cue: `{"t": "cue", "v": 1, "id": "<moment>"}`, the ids in [Moment]; with
 *   `"quiet": true` when the watch's Sounds setting silences it, sent only for
 *   the moments that end the climb ([Moment.endsClimb]), so the app stops listening without a sound;
 *   with `"joined": true` when a spoken cue follows it for the same moment (#231): in Sounds, with Say
 *   what's ahead on, its words take the place of the moment's tone.
 * - watch to phone, spoken cue: `{"t": "cue", "v": 1, "id": "ahead", "list": [...]}`, what is ahead on
 *   the ferrata, said in one breath (#231): the items in [Ahead]; sent only while the phone's hello
 *   asks for them. A version that does not know the id reads it as unknown and ignores it.
 * - phone to watch, hello: `{"t": "hello", "v": 1}`, the answer to the watch's hello while the
 *   app listens; the watch sends cues only once it has one (80.1), and lights F1's phone sign (80.5).
 *   With `"ahead": true` while Say what's ahead is on (#231): the watch then sends the spoken cues too.
 *   Sent again to the watches whose Ferrata said hello when the switch changes while the app listens.
 * - phone to watch, bye: `{"t": "bye", "v": 1}`, when the app stops listening (Stop, or after the
 *   climb is saved or discarded), to the watches that said hello: the watch stops sending cues and
 *   dims the sign until the next answer.
 * - phone to watch, pages: `{"t": "pages", "v": 1, "list": [...]}`, the pages on, in order, from
 *   the app's Pages screen (#235; the watch's side is #125's `PageSet.fromPhone`), to the watches
 *   whose Ferrata said hello, listening or not; a list the watch has not taken goes at the next hello.
 * - voice mode (#232, Premium's; [io.github.wkusnierczyk.ferrata.voice.VoiceSession]): watch to phone,
 *   listen `{"t": "listen", "v": 1, "id": <request>}` (Speak on the watch: the phone listens), cancel
 *   `{"t": "cancel", "v": 1, "id": <request>}` (Back while it listens), and answer `{"t": "answer", "v": 1, "q": <question>, <figures>}`
 *   (the watch's figures, [Answer]; `"row": true` when asked by a row of its Ask list); phone to watch,
 *   listening `{"t": "listening", "v": 1, "mic": "headset" | "phone"}`, heard `{"t": "heard", "v": 1,
 *   "ok": true, "text": <the words>}` or `{"t": "heard", "v": 1, "ok": false, "why": <why>}`, and ask
 *   `{"t": "ask", "v": 1, "q": <question or command>}`. Every reply echoes the listen's `"id"`, and the
 *   watch's answer carries its request's, so a late reply never lands in another question (Codex on
 *   PR #306). The phone's hello says `"ask": true` while Ask
 *   by voice is on and ready ([hello]).
 * - page 34's partner (#82, Premium's; [io.github.wkusnierczyk.ferrata.partner.PartnerLink]): watch to
 *   phone, rates `{"t": "rates", "v": 1, "cur": <m/h>, "avg": <m/h>}`, the climber's own current and
 *   average vertical speed, every 30 s while the phone's hello says `"partner": true` (a partner is
 *   linked), either left out while there is none; phone to watch, partner `{"t": "partner", "v": 1,
 *   "cur", "avg", "age": <s>}`, the partner's, on each update and at the watch's hello, and `{"t":
 *   "partner", "v": 1, "gone": true}` when the link ends.
 * - phone to watch, battery: `{"t": "battery", "v": 1, "charge": <percent>, "rate": <percent an
 *   hour>}`, the phone's charge (a whole percent) and the rate it falls at (a tenth of a percent;
 *   0 while plugged in), for the watch's pages 26 and 27 (#81; the watch's side is `Phone.takeBattery`),
 *   in answer to every hello, and while the app listens to the watches whose Ferrata said hello
 *   ([io.github.wkusnierczyk.ferrata.battery.BatteryFeed]).
 */
sealed interface Message {
    /** The watch's Ferrata has started, or is open while the app does not listen. */
    data object Hello : Message

    /** The watch's Ferrata has stopped. */
    data object Bye : Message

    /**
     * A moment of the climb, to sound; [quiet], to play nothing (only its end of listening counts);
     * [joined], a spoken cue (#231) follows for the same moment, whose words take the place of its tone.
     */
    data class Cue(val moment: Moment, val quiet: Boolean = false, val joined: Boolean = false) : Message

    /** What is ahead on the ferrata (#231), [items] said in one breath, in turn. */
    data class Ahead(val items: List<io.github.wkusnierczyk.ferrata.protocol.Ahead>) : Message

    /** Speak on the watch (#232): the phone listens for a question; [id] the watch's request. */
    data class Listen(val id: Int) : Message

    /** Back on the watch while the phone listens (#232): it stops; [id] the request cancelled. */
    data class Cancel(val id: Int?) : Message

    /** The watch's answer to a question (#232): its [figures], as sent, for [Answer.words]. */
    data class Answer(val figures: Map<String, Any?>) : Message

    /**
     * The climber's own vertical speed (#82): [current] and [average], metres an hour, null while there
     * is none, for the partner's phone.
     */
    data class Rates(val current: Int?, val average: Int?) : Message

    /** Something this version cannot read: a newer format, an unknown type or moment, or junk. */
    data class Unknown(val why: String) : Message
}

object Messages {
    /** The format's version this app reads and writes. */
    const val VERSION = 1

    /** Reads one message the watch sent. */
    fun parse(raw: Any?): Message {
        val map = raw as? Map<*, *> ?: return Message.Unknown("not a dictionary: $raw")
        val version = (map["v"] as? Number)?.toInt() ?: return Message.Unknown("no version: $raw")
        if (version != VERSION) return Message.Unknown("version $version")
        return when (val type = map["t"]) {
            "hello" -> Message.Hello
            "bye" -> Message.Bye
            "listen" -> (map["id"] as? Number)?.let { Message.Listen(it.toInt()) } ?: Message.Unknown("a listen with no id: $raw")
            "cancel" -> Message.Cancel((map["id"] as? Number)?.toInt())
            "answer" -> if (map["q"] is String) {
                Message.Answer(map.entries.associate { (k, v) -> k.toString() to v })
            } else {
                Message.Unknown("an answer to nothing: $raw")
            }
            "rates" -> Message.Rates(rate(map["cur"]), rate(map["avg"]))
            "cue" -> {
                val id = map["id"] as? String ?: return Message.Unknown("a cue with no id: $raw")
                if (id == AHEAD) return ahead(map["list"])
                val quiet = map["quiet"] as? Boolean ?: false
                val joined = map["joined"] as? Boolean ?: false
                Moment.fromId(id)?.let { Message.Cue(it, quiet, joined) } ?: Message.Unknown("unknown moment $id")
            }
            else -> Message.Unknown("unknown type $type")
        }
    }

    /** The fastest vertical speed taken, metres an hour: anything above is junk (page 34 draws up to 9999). */
    const val MAX_RATE = 20000

    /** A vertical speed from 0 to [MAX_RATE], whole; null for anything else. */
    fun rate(x: Any?): Int? = (x as? Number)?.toDouble()?.takeIf { it.isFinite() && it in 0.0..MAX_RATE.toDouble() }?.let { Math.round(it).toInt() }

    /** The id of a spoken cue (#231), which no [Moment] has. */
    const val AHEAD = "ahead"

    /** A spoken cue's list: the items this version reads, in order; unknown with none. */
    private fun ahead(list: Any?): Message {
        val items = (list as? List<*>)?.mapNotNull { Ahead.parse(it) }.orEmpty()
        return if (items.isEmpty()) Message.Unknown("a spoken cue with nothing to say: $list") else Message.Ahead(items)
    }

    /**
     * The phone's hello: the answer to the watch's; [ahead] asks for the spoken cues (#231); [ask] offers
     * Speak on the watch (#232: Ask by voice on and ready); [partner] asks for the watch's rates (#82: a
     * partner linked).
     */
    fun hello(ahead: Boolean = false, ask: Boolean = false, partner: Boolean = false): Map<String, Any> = buildMap {
        put("t", "hello")
        put("v", VERSION)
        if (ahead) put("ahead", true)
        if (ask) put("ask", true)
        if (partner) put("partner", true)
    }

    /** The partner's vertical speed for page 34 (#82), [age] seconds old; a value left out while they have none. */
    fun partner(current: Int?, average: Int?, age: Int): Map<String, Any> = buildMap {
        put("t", "partner")
        put("v", VERSION)
        current?.let { put("cur", it) }
        average?.let { put("avg", it) }
        put("age", age)
    }

    /** The partner's link ended (#82): page 34 compares with no one. */
    fun partnerGone(): Map<String, Any> = mapOf("t" to "partner", "v" to VERSION, "gone" to true)

    /** The phone listens (#232), with a headset's microphone or its own. */
    fun listening(headset: Boolean, id: Int): Map<String, Any> =
        mapOf("t" to "listening", "v" to VERSION, "mic" to (if (headset) "headset" else "phone"), "id" to id)

    /** The words the phone heard (#232), in the watch's characters ([forWatch]). */
    fun heard(text: String, id: Int): Map<String, Any> =
        mapOf("t" to "heard", "v" to VERSION, "ok" to true, "text" to forWatch(text), "id" to id)

    /** Why the phone has no question (#232). */
    fun notHeard(why: String, id: Int): Map<String, Any> = mapOf("t" to "heard", "v" to VERSION, "ok" to false, "why" to why, "id" to id)

    /** The question the phone heard, or its command, for the watch to answer or show (#232). */
    fun ask(question: String, id: Int): Map<String, Any> = mapOf("t" to "ask", "v" to VERSION, "q" to question, "id" to id)

    /** The longest text the watch shows as heard: some four lines. */
    const val HEARD_MAX = 60

    /**
     * Text as the watch's fonts can draw it (`resources/fonts/charsets.json`): letters, digits, spaces
     * and `',.?-`; anything else a space, the spaces single, at most [HEARD_MAX] characters.
     */
    fun forWatch(text: String): String =
        text.map { if (it.isLetterOrDigit() && it.code < 128 || it in " ',.?-") it else ' ' }
            .joinToString("").replace(Regex(" +"), " ").trim().take(HEARD_MAX).trim()

    /** The phone's bye: it stops listening. */
    fun bye(): Map<String, Any> = mapOf("t" to "bye", "v" to VERSION)

    /** The pages on, in order, for the watch to keep (#125, #235): F4 first while on. */
    fun pages(list: List<String>): Map<String, Any> = mapOf("t" to "pages", "v" to VERSION, "list" to list)

    /** The phone's battery (#81): its [charge] in percent, and the [rate] it falls at, in percent an hour, to a tenth. */
    fun battery(charge: Int, rate: Float): Map<String, Any> =
        mapOf("t" to "battery", "v" to VERSION, "charge" to charge, "rate" to Math.round(rate * 10) / 10f)
}
