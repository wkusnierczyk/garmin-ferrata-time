package io.github.wkusnierczyk.ferrata.voice

/**
 * A language model as voice mode's matching step (#308): [classify] gives the model's reply to the
 * words heard, or null when it has none (it failed, or took too long), through [done], once, on the
 * main thread.
 */
fun interface Classifier {
    fun classify(text: String, done: (String?) -> Unit)
}

/**
 * Voice mode's matching step with the optional model (#308; the owner, 2026-12-18): the fixed phrases
 * first ([Question.match], #232's 232.4), unchanged, so a phrase they understand gives what it gave
 * without the model, and the model is not asked; the model only for the words they do not understand,
 * and only onto one of the watch's questions, a single label from [LABELS].
 *
 * **The safety rule over the model's reply.** A command (Say what's ahead on or off) is the rule's
 * alone (`Phrases.kt`: an explicit action governing the feature's name, and never a question). The
 * model is not offered the commands ([INSTRUCTION] names none, and shows one as `none`), and should it
 * reply one anyway, [accept] takes it only when the phrase passes the rule too, which it never does
 * here, since a phrase that passes it is the rule's before the model is asked. So the model can map a
 * free phrasing onto a question, which only asks the watch, and never changes a setting.
 */
object Understanding {
    /** The labels the model may reply: the watch's questions, and none. */
    val LABELS: List<String> = Question.entries.filterNot { it.command }.map { it.id } + "none"

    /** What the model is told: one label per phrase, each with what it covers. */
    val INSTRUCTION: String = """
        |You sort what a climber says on a via ferrata into one label. Reply with the label only.
        |battery: the phone's or the watch's battery, charge or power.
        |ride: the last cable car, lift, bus or train down.
        |exit: a way off the route, an escape.
        |time: how long to the top or the end, the time left.
        |grade: how hard or difficult the climbing is.
        |where: where the climber is, the altitude or height.
        |next: what comes next or ahead, the next section, rest or danger.
        |none: anything else.
    """.trimMargin()

    /** Examples the model is shown, each a phrase the fixed phrases miss, with its label. */
    val EXAMPLES: List<Pair<String, String>> = listOf(
        "how much juice have I got" to "battery",
        "is the cableway still running" to "ride",
        "is there a way out of here" to "exit",
        "are we nearly done" to "time",
        "how tough is this bit" to "grade",
        "how far up the mountain am I" to "where",
        "what follows this section" to "next",
        "be quiet" to "none",
        "is it going to rain" to "none",
    )

    /**
     * The question for [text]: the fixed phrases', or else [model]'s, through [done], once. A reply that
     * comes once the model is no longer [inUse] (its switch turned off, or the model removed, while it
     * worked; Codex on PR #319) is no question, as without the model.
     */
    fun understand(text: String, model: Classifier?, inUse: () -> Boolean = { true }, done: (Question?) -> Unit) {
        Question.match(text)?.let { return done(it) }
        if (model == null) return done(null)
        model.classify(text) { reply -> done(if (inUse()) accept(text, reply) else null) }
    }

    /**
     * The model's [reply] for [text], as a question: one label alone (case, spaces, quotes and a full
     * stop aside), or null. A command only when the rule gives the same for [text] (above).
     */
    fun accept(text: String, reply: String?): Question? {
        val label = reply?.trim()?.trim('.', '"', '\'', '`', '*')?.trim()?.lowercase() ?: return null
        val question = Question.entries.firstOrNull { it.id.lowercase() == label } ?: return null
        if (question.command) return Question.match(text)?.takeIf { it == question }
        return question
    }
}
