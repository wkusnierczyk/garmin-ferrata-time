package io.github.wkusnierczyk.ferrata.voice

import io.github.wkusnierczyk.ferrata.protocol.Answer
import io.github.wkusnierczyk.ferrata.protocol.Messages

/**
 * Why the phone has no question for the watch (232.8 A): its id on the wire, and what the phone says
 * (the mock-up's words; none for Ask by voice off, which the watch says alone).
 */
enum class Why(val id: String, val words: String?) {
    NOTHING("nothing", "I didn't hear anything."),
    NOMATCH("nomatch", "Sorry. Ask: what's next, how far to the exit, or how long to the top."),
    PACK("pack", "Offline English is not installed."),
    OFF("off", null),
}

/** Whether the phone has its offline English pack for the on-device recognizer. */
enum class Pack { INSTALLED, MISSING, UNKNOWN }

/**
 * Whether Ask by voice can listen (232.3 A, 232.7 A): its switch on, Android 12 or later (the on-device
 * recognizer), the microphone allowed, and the offline English pack, where Android says (13 and
 * later; before, it is known only by trying).
 */
enum class VoiceReady {
    ON, OFF, OLD_ANDROID, NO_MICROPHONE, NO_PACK;

    /**
     * Whether the hello offers Speak on the watch: ready, or only the pack missing, which Speak then
     * says (NO OFFLINE SPEECH, 232.8 A) and the Sounds card offers to download.
     */
    val offered: Boolean get() = this == ON || this == NO_PACK

    /** Why a listen cannot start, or null when it can. */
    val why: Why?
        get() = when (this) {
            ON -> null
            NO_PACK -> Why.PACK
            else -> Why.OFF
        }

    companion object {
        /** The first Android with the on-device recognizer (`createOnDeviceSpeechRecognizer`). */
        const val MIN_SDK = 31

        fun of(switch: Boolean, sdk: Int, microphone: Boolean, pack: Pack): VoiceReady = when {
            !switch -> OFF
            sdk < MIN_SDK -> OLD_ANDROID
            !microphone -> NO_MICROPHONE
            pack == Pack.MISSING -> NO_PACK
            else -> ON
        }
    }
}

/** The phone's listening (the on-device recognizer, [Recognizer]), as [VoiceSession] drives it. */
interface Listener {
    /** Listens once, for [VoiceSession.LISTEN_MS] at most; [events] say how it goes, on the main thread. */
    fun start(events: ListenEvents)

    /** Stops listening, saying nothing more. */
    fun cancel()
}

interface ListenEvents {
    /** The microphone is open: a headset's, or the phone's own. */
    fun started(headset: Boolean)

    /** The words heard. */
    fun heard(text: String)

    /** Nothing to hear, or the recognizer could not listen. */
    fun failed(why: Why)
}

/**
 * Voice mode on the phone (#232; `mocks/voice-mode`, the owner's picks 232.1 A to 232.8 A): Speak on
 * the watch sends a listen; the phone listens with the on-device recognizer, tells the watch which
 * microphone, then what it heard, matches it to a question by its words ([understand], the fixed
 * phrases of 232.4, [Question.match]) and asks the watch, which works the answer out and sends its
 * figures back ([answer]); the phone says them in words ([Answer.words]). A command, Say what's ahead
 * on or off, the phone sets itself ([setAhead]) and asks the watch only to show it. When it can't, it
 * tells the watch why and says it too (232.8 A).
 *
 * Pure but for what it is handed, so the JVM tests drive it: [ready] (the switch, the microphone, the
 * pack), [listener], [say] (the cue player's words), [setAhead] (the switch from #231), [record] (the
 * last-ask card: what was said, and the answer). Each listen carries its own way back to the watch
 * that sent it.
 */
class VoiceSession(
    private val ready: () -> VoiceReady,
    private val listener: Listener,
    private val say: (String) -> Unit,
    private val setAhead: (Boolean) -> Unit,
    private val record: (said: String, words: String) -> Unit,
    private val understand: (String) -> Question? = Question::match,
) {
    /** What was heard, until the watch's answer comes. */
    private var asked: String? = null

    /** The listen under way: its way back to the watch, until it ends or is cancelled. */
    private var current: Any? = null

    /** Speak on the watch: listen, then ask it, through [reply] (to the watch that sent the listen). */
    fun recheck() {}

    fun listen(id: Int, reply: (Map<String, Any>) -> Unit) {
        ready().why?.let { why ->
            reply(Messages.notHeard(why.id))
            why.words?.let(say)
            return
        }
        val token = Any()
        current = token
        asked = null
        listener.start(object : ListenEvents {
            override fun started(headset: Boolean) {
                if (current === token) reply(Messages.listening(headset))
            }

            override fun heard(text: String) {
                if (current !== token) return
                current = null
                reply(Messages.heard(text))
                understood(text, understand(text), reply)
            }

            override fun failed(why: Why) {
                if (current !== token) return
                current = null
                reply(Messages.notHeard(why.id))
                why.words?.let(say)
            }
        })
    }

    private fun understood(text: String, question: Question?, reply: (Map<String, Any>) -> Unit) {
        when {
            question == null -> {
                reply(Messages.notHeard(Why.NOMATCH.id))
                Why.NOMATCH.words?.let(say)
                record(said(text), Why.NOMATCH.words.orEmpty())
            }
            question.command -> {
                val on = question == Question.AHEAD_ON
                setAhead(on)
                reply(Messages.ask(question.id))
                val words = Answer.aheadSet(on)
                say(words)
                record(said(text), words)
            }
            else -> {
                asked = text
                reply(Messages.ask(question.id))
            }
        }
    }

    /** Back on the watch while the phone listens: it stops, and says nothing. */
    fun cancel() {
        current = null
        asked = null
        listener.cancel()
    }

    /**
     * The watch's answer: said, and shown on the last-ask card with what asked it, the words heard or
     * the watch's row. One this version cannot word is dropped.
     */
    fun answer(figures: Map<String, Any?>) {
        val words = Answer.words(figures) ?: return
        say(words)
        val row = figures["row"] as? Boolean ?: false
        val text = asked
        asked = null
        val by = if (row || text == null) "${Question.ofId(figures["q"] as? String ?: "")?.row ?: "Ask"} row" else said(text)
        record(by, words)
    }

    /** What was heard, as the card quotes it. */
    private fun said(text: String) = "“${text.trim().replaceFirstChar { it.uppercase() }}”"

    companion object {
        /** How long the phone listens (232.2 A: the watch's ring). */
        const val LISTEN_MS = 7000L
    }
}
