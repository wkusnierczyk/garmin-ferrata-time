package io.github.wkusnierczyk.ferrata.voice

import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * The words heard never reach Android's log (Codex on PR #308): they are matched and dropped, as the
 * privacy policy says. Every `Log` call in the app's code is read, its arguments whole, and none may
 * name what holds the words (the text heard, the words said, the model's reply).
 */
class NoWordsInLogTest {
    private val sources = generateSequence(File("").absoluteFile) { it.parentFile }
        .flatMap { sequenceOf(File(it, "src/main/kotlin"), File(it, "app/src/main/kotlin")) }
        .first { it.isDirectory }
        .walkTopDown().filter { it.extension == "kt" }.toList()

    /** The arguments of each `Log.x(...)` call: up to its closing parenthesis, over several lines too. */
    private fun calls(text: String): List<String> = Regex("""\bLog\.[vdiwe]\(""").findAll(text).map { m ->
        var depth = 1
        var i = m.range.last + 1
        while (i < text.length && depth > 0) {
            when (text[i]) {
                '(' -> depth++
                ')' -> depth--
            }
            i++
        }
        text.substring(m.range.first, i)
    }.toList()

    private val words = Regex("""\b(text|words|said|heard|reply|transcript|utterance|phrase)\b""")

    @Test
    fun `no Log call names the words`() {
        assertTrue("no sources found", sources.isNotEmpty())
        val found = sources.flatMap { file -> calls(file.readText()).filter { words.containsMatchIn(it.replace(Regex("\"[^\"$]*\""), "\"\"")) }.map { "${file.name}: $it" } }
        assertTrue(found.joinToString("\n"), found.isEmpty())
    }

    @Test
    fun `the check catches a call that does`() {
        val bad = "Log.d(TAG, \"\\\"\$text\\\": \$reply in \${ms} ms\")\nLog.i(TAG,\n    words)"
        assertTrue(calls(bad).all { words.containsMatchIn(it) })
        assertTrue(calls("Log.i(TAG, \"Loaded in \$ms ms\")").none { words.containsMatchIn(it.replace(Regex("\"[^\"$]*\""), "\"\"")) })
    }
}
