package io.github.wkusnierczyk.ferrata.partner

import io.github.wkusnierczyk.ferrata.protocol.Messages

/** What one phone sends the other over the Nearby link (#82). */
sealed interface Payload {
    /**
     * The climber's [name] and vertical speed, [current] and [average] in metres an hour (null while
     * there is none), as their watch last sent them; [at], the sender's clock, seconds since the epoch.
     */
    data class Values(val name: String, val current: Int?, val average: Int?, val at: Long) : Payload

    /** The sender stops sharing (Stop sharing, or its climb ended): the link ends, not lost. */
    data object End : Payload
}

/**
 * The phone-to-phone format (#82, the owner's protocol, 2026-12-18): a small JSON object, as bytes over
 * Nearby's encrypted link, every 30 s while both climb:
 *
 * - `{"v": 1, "name": "Anna", "cur": 359, "avg": 329, "at": 1734520920}`, a value left out while there
 *   is none (the approach, the first minute);
 * - `{"v": 1, "end": true}`, the sender stops sharing, so the other phone stops too rather than look
 *   for it (not in the protocol as first written: without it, a Stop on one phone reads as out of reach
 *   on the other).
 *
 * Its own reader and writer: the objects are flat and tiny, and Android's `org.json` does nothing in
 * the JVM tests.
 */
object Wire {
    const val VERSION = 1

    /** The longest name sent, in characters: Nearby's endpoint name holds it with the token. */
    const val NAME_MAX = 24

    fun values(name: String, current: Int?, average: Int?, at: Long): String = buildString {
        append("{\"v\":").append(VERSION)
        append(",\"name\":").append(quote(name))
        current?.let { append(",\"cur\":").append(it) }
        average?.let { append(",\"avg\":").append(it) }
        append(",\"at\":").append(at)
        append('}')
    }

    fun end(): String = "{\"v\":$VERSION,\"end\":true}"

    /** One payload read; null for another version, junk, or values with no name or time. */
    fun parse(text: String): Payload? {
        val map = Flat.read(text) ?: return null
        if ((map["v"] as? Number)?.toDouble() != VERSION.toDouble()) return null
        if (map["end"] == true) return Payload.End
        val name = (map["name"] as? String)?.let(::name)?.takeIf { it.isNotEmpty() } ?: return null
        val at = (map["at"] as? Number)?.toLong() ?: return null
        return Payload.Values(name, Messages.rate(map["cur"]), Messages.rate(map["avg"]), at)
    }

    /** A name as sent: no control characters, trimmed, at most [NAME_MAX] characters; empty for none. */
    fun name(raw: String): String = raw.filterNot { it.isISOControl() }.trim().take(NAME_MAX).trim()

    private fun quote(s: String): String = buildString {
        append('"')
        s.forEach { c ->
            when {
                c == '"' -> append("\\\"")
                c == '\\' -> append("\\\\")
                c < ' ' -> append("\\u%04x".format(c.code))
                else -> append(c)
            }
        }
        append('"')
    }

    /** A reader for one flat JSON object of strings, numbers, booleans and nulls; null for anything else. */
    private class Flat(private val s: String) {
        private var i = 0

        companion object {
            fun read(text: String): Map<String, Any?>? = runCatching { Flat(text).obj() }.getOrNull()
        }

        fun obj(): Map<String, Any?> {
            val out = mutableMapOf<String, Any?>()
            skip()
            expect('{')
            skip()
            if (peek() == '}') return out.also { i++; end() }
            while (true) {
                skip()
                val key = string()
                skip()
                expect(':')
                skip()
                out[key] = value()
                skip()
                when (next()) {
                    ',' -> continue
                    '}' -> return out.also { end() }
                    else -> error("expected , or }")
                }
            }
        }

        private fun end() {
            skip()
            if (i != s.length) error("trailing text")
        }

        private fun value(): Any? = when (peek()) {
            '"' -> string()
            't' -> word("true", true)
            'f' -> word("false", false)
            'n' -> word("null", null)
            else -> number()
        }

        private fun word(w: String, v: Any?): Any? {
            if (!s.startsWith(w, i)) error("expected $w")
            i += w.length
            return v
        }

        private fun number(): Number {
            val start = i
            while (i < s.length && (s[i].isDigit() || s[i] in "+-.eE")) i++
            val t = s.substring(start, i)
            return t.toLongOrNull() ?: t.toDouble()
        }

        private fun string(): String {
            expect('"')
            val b = StringBuilder()
            while (true) {
                when (val c = next()) {
                    '"' -> return b.toString()
                    '\\' -> when (val e = next()) {
                        'u' -> {
                            b.append(s.substring(i, i + 4).toInt(16).toChar())
                            i += 4
                        }
                        'n' -> b.append('\n')
                        't' -> b.append('\t')
                        'r' -> b.append('\r')
                        'b' -> b.append('\b')
                        'f' -> b.append('\u000c')
                        else -> b.append(e)
                    }
                    else -> b.append(c)
                }
            }
        }

        private fun skip() {
            while (i < s.length && s[i].isWhitespace()) i++
        }

        private fun peek(): Char = s[i]

        private fun next(): Char = s[i++]

        private fun expect(c: Char) {
            if (next() != c) error("expected $c")
        }
    }
}

/**
 * What a phone advertises over Nearby (#82): the climber's [name] and the link's [token], a random
 * word drawn at each Find a partner, by which two phones that lose each other find each other again
 * (82.5 A, back by itself) with no new confirmation.
 */
data class Advert(val name: String, val token: String) {
    companion object {
        const val SEPARATOR = '\u001f'

        fun of(name: String, token: String): String = "$name$SEPARATOR$token"

        /** Read back, the token after the last separator; null for another app's or none. */
        fun parse(endpointName: String?): Advert? {
            val at = endpointName?.lastIndexOf(SEPARATOR) ?: return null
            if (at < 0 || at == endpointName.length - 1) return null
            return Advert(endpointName.substring(0, at), endpointName.substring(at + 1))
        }
    }
}
