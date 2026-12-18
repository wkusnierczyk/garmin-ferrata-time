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
 * phrases of 232.4, [Question.match], and with #308 the optional model, [Understanding], which answers
 * later: a result that comes after a cancel, a bye, a new listen or Ask by voice turned off is dropped)
 * and asks the watch, which works the answer out and sends its figures back ([answer]); the phone says them in words ([Answer.words]). A command, Say what's ahead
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
    private val understand: (String, (Question?) -> Unit) -> Unit = { text, done -> done(Question.match(text)) },
) {
    /** What was heard, its request's id and the watch that asked, until the watch's answer comes. */
    private var asked: String? = null
    private var askedId: Int? = null
    private var askedOwner: Any? = null

    /** The listen under way: its request's id and its way back to the watch, until it ends or is cancelled. */
    private var current: Pending? = null

    /** The words heard being matched ([understand]), until the match comes or is dropped. */
    private var thinking: Pending? = null

    /** A listen under way: its request's [id], the watch that sent it ([owner]), and the way back. */
    private class Pending(val id: Int, val owner: Any?, val reply: (Map<String, Any>) -> Unit)

    /**
     * Speak on the watch, request [id]: listen, then ask it, through [reply] (to the watch that sent
     * the listen, [owner]: its device and app). Every reply echoes [id], so the watch drops one that
     * comes after it asked again.
     */
    fun listen(id: Int, owner: Any? = null, reply: (Map<String, Any>) -> Unit) {
        ready().why?.let { why ->
            reply(Messages.notHeard(why.id, id))
            why.words?.let(say)
            return
        }
        val pending = Pending(id, owner, reply)
        current = pending
        thinking = null
        asked = null
        askedId = null
        askedOwner = null
        listener.start(object : ListenEvents {
            override fun started(headset: Boolean) {
                if (current === pending) reply(Messages.listening(headset, id))
            }

            override fun heard(text: String) {
                if (current !== pending) return
                current = null
                // Ask by voice may have gone off while it listened (Codex on #306): not acted on.
                ready().why?.let { why ->
                    reply(Messages.notHeard(why.id, id))
                    return
                }
                reply(Messages.heard(text, id))
                thinking = pending
                understand(text) { question ->
                    if (thinking !== pending) return@understand
                    thinking = null
                    ready().why?.let { why ->
                        reply(Messages.notHeard(why.id, id))
                        return@understand
                    }
                    understood(text, question, id, owner, reply)
                }
            }

            override fun failed(why: Why) {
                if (current !== pending) return
                current = null
                reply(Messages.notHeard(why.id, id))
                why.words?.let(say)
            }
        })
    }

    /**
     * Ask by voice changed (its switch, the microphone): a listening it no longer allows stops, and
     * the watch is told why (Codex on PR #306).
     */
    fun recheck() {
        val why = ready().why ?: return
        current?.let { pending ->
            current = null
            listener.cancel()
            pending.reply(Messages.notHeard(why.id, pending.id))
        }
        // The words heard, still being matched (#308): dropped, and the watch told.
        thinking?.let { pending ->
            thinking = null
            pending.reply(Messages.notHeard(why.id, pending.id))
        }
    }

    private fun understood(text: String, question: Question?, id: Int, owner: Any?, reply: (Map<String, Any>) -> Unit) {
        when {
            question == null -> {
                reply(Messages.notHeard(Why.NOMATCH.id, id))
                Why.NOMATCH.words?.let(say)
                record(said(text), Why.NOMATCH.words.orEmpty())
            }
            question.command -> {
                val on = question == Question.AHEAD_ON
                setAhead(on)
                reply(Messages.ask(question.id, id))
                val words = Answer.aheadSet(on)
                say(words)
                record(said(text), words)
            }
            else -> {
                asked = text
                askedId = id
                askedOwner = owner
                reply(Messages.ask(question.id, id))
            }
        }
    }

    /**
     * Back on the watch while the phone listens for request [id] (null: whichever), or its bye: it
     * stops, and says nothing. A cancel of another request than the one listening is dropped, and so
     * is one [from] another watch than the one that asked (Codex on PR #306: its bye).
     */
    fun cancel(id: Int? = null, from: Any? = null) {
        val pending = current
        if (pending != null && (id == null || pending.id == id) && (from == null || pending.owner == from)) {
            current = null
            listener.cancel()
        }
        val heard = thinking
        if (heard != null && (id == null || heard.id == id) && (from == null || heard.owner == from)) thinking = null
        // The words heard for a question asked go only with a cancel of that request by that watch
        // (the review of PR #306): another's, with nothing listening, leaves them for its answer.
        if (asked != null && (id == null || id == askedId) && (from == null || from == askedOwner)) {
            asked = null
            askedId = null
            askedOwner = null
        }
    }

    /**
     * The watch's answer: said, and shown on the last-ask card with what asked it: the words heard when
     * it answers the question heard (its request's id), else the watch's row. One this version cannot
     * word is dropped.
     */
    fun answer(figures: Map<String, Any?>) {
        val words = Answer.words(figures) ?: return
        say(words)
        val id = (figures["id"] as? Number)?.toInt()
        val text = asked.takeIf { id != null && id == askedId && figures["row"] != true }
        asked = null
        askedId = null
        askedOwner = null
        val by = text?.let(::said) ?: "${Question.ofId(figures["q"] as? String ?: "")?.row ?: "Ask"} row"
        record(by, words)
    }

    /** What was heard, as the card quotes it. */
    private fun said(text: String) = "“${text.trim().replaceFirstChar { it.uppercase() }}”"

    companion object {
        /** How long the phone listens (232.2 A: the watch's ring). */
        const val LISTEN_MS = 7000L
    }
}
