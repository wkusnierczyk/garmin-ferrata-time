package io.github.wkusnierczyk.ferrata.partner

import io.github.wkusnierczyk.ferrata.protocol.Messages

/** What one phone sends the other over the Nearby link (#82). */
sealed interface Payload {
    /**
     * The first message each way once both accepted: the sender's [name], fixed for the link, and its
     * half of the link's [key] ([PartnerAuth.key]), hex; never advertised.
     */
    data class Hi(val name: String, val key: String) : Payload

    /**
     * The climber's vertical speed, [current] and [average] in metres an hour (null while there is
     * none), as their watch last sent them; [seq] counts up from 1 over the link, so a late older one
     * is dropped whatever either phone's clock does.
     */
    data class Values(val current: Int?, val average: Int?, val seq: Long) : Payload

    /** The sender stops sharing (Stop sharing, or listening stopped): the link ends, not lost. */
    data object End : Payload

    /** Back in reach (#82, the reviews of PR #321): the sender's [nonce], for the other to prove the key on. */
    data class Nonce(val nonce: String) : Payload

    /** The sender's proof that it holds the link's key ([PartnerAuth.proof]). */
    data class Proof(val proof: String) : Payload
}

/**
 * The phone-to-phone format (#82; the owner's protocol of 2026-12-18 as the reviews of PR #321 changed
 * it): a small JSON object, as bytes over Nearby's encrypted link, each with its type `t`:
 *
 * - `{"v": 1, "t": "hi", "name": "Anna", "key": "<32 hex>"}`, each way once both accepted: the name
 *   goes here, never in the advert, and is fixed for the link;
 * - `{"v": 1, "t": "rates", "cur": 359, "avg": 329, "seq": 7}`, every 30 s while both climb, a value
 *   left out while there is none (the approach, the first minute);
 * - `{"v": 1, "t": "end"}`, the sender stops sharing, so the other phone stops too rather than look
 *   for it;
 * - `{"v": 1, "t": "nonce", "n": "<32 hex>"}` and `{"v": 1, "t": "proof", "p": "<64 hex>"}`, back in
 *   reach, before any value flows ([PartnerAuth]).
 *
 * Its own reader and writer: the objects are flat and tiny, and Android's `org.json` does nothing in
 * the JVM tests.
 */
object Wire {
    const val VERSION = 1

    /** The longest name sent, in characters. */
    const val NAME_MAX = 24

    fun hi(name: String, key: String): String = "{\"v\":$VERSION,\"t\":\"hi\",\"name\":${quote(name)},\"key\":\"$key\"}"

    fun values(current: Int?, average: Int?, seq: Long): String = buildString {
        append("{\"v\":").append(VERSION).append(",\"t\":\"rates\"")
        current?.let { append(",\"cur\":").append(it) }
        average?.let { append(",\"avg\":").append(it) }
        append(",\"seq\":").append(seq)
        append('}')
    }

    fun end(): String = "{\"v\":$VERSION,\"t\":\"end\"}"

    fun nonce(nonce: String): String = "{\"v\":$VERSION,\"t\":\"nonce\",\"n\":\"$nonce\"}"

    fun proof(proof: String): String = "{\"v\":$VERSION,\"t\":\"proof\",\"p\":\"$proof\"}"

    /** One payload read; null for another version or type, junk, or a field missing or malformed. */
    fun parse(text: String): Payload? {
        val map = Flat.read(text) ?: return null
        if ((map["v"] as? Number)?.toDouble() != VERSION.toDouble()) return null
        return when (map["t"]) {
            "hi" -> {
                val name = (map["name"] as? String)?.let(::name)?.takeIf { it.isNotEmpty() } ?: return null
                Payload.Hi(name, hex(map["key"]) ?: return null)
            }
            "rates" -> Payload.Values(Messages.rate(map["cur"]), Messages.rate(map["avg"]), (map["seq"] as? Number)?.toLong() ?: return null)
            "end" -> Payload.End
            "nonce" -> Payload.Nonce(hex(map["n"]) ?: return null)
            "proof" -> Payload.Proof(hex(map["p"]) ?: return null)
            else -> null
        }
    }

    /** Lower-case hex, at most 128 characters; null for anything else. */
    private fun hex(x: Any?): String? =
        (x as? String)?.takeIf { it.isNotEmpty() && it.length <= 128 && it.all { c -> c in "0123456789abcdef" } }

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
 * What a phone advertises over Nearby (#82; the reviews of PR #321): no name and no reusable secret.
 *
 * - [Looking]: `F` and a [tag] of four letters and digits drawn at each Find a partner, which the
 *   climber's own card shows ("Your phone shows as 7K3P"), so the partner picks the right phone; the
 *   name goes only over the link, once both accepted.
 * - [Back]: out of reach, `R`, a fresh random [salt] and its [mac] under the link's key and the
 *   advert's ten-minute epoch, which only the partner can make and check; a new salt each time it
 *   advertises, so outsiders can't follow it, and a recording replayed later is stale.
 */
sealed interface Advert {
    data class Looking(val tag: String) : Advert

    data class Back(val salt: String, val mac: String) : Advert

    companion object {
        const val TAG_LENGTH = 4

        /** No 0, O, 1, I: read off another phone's screen. */
        const val TAG_CHARS = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"

        fun newTag(): String {
            val random = java.security.SecureRandom()
            return (1..TAG_LENGTH).map { TAG_CHARS[random.nextInt(TAG_CHARS.length)] }.joinToString("")
        }

        fun looking(tag: String): String = "F$tag"

        fun back(key: ByteArray, epoch: Long, salt: String): String = "R$salt.${PartnerAuth.advertMac(key, epoch, salt)}"

        /** The endpoint name a reconnect's request goes with: no advert, nothing in it. */
        const val RECONNECT = "R"

        /** An endpoint's name read back; null for another app's, or junk. */
        fun parse(endpointName: String?): Advert? {
            val n = endpointName ?: return null
            if (n.length == 1 + TAG_LENGTH && n[0] == 'F' && n.drop(1).all { it in TAG_CHARS }) return Looking(n.drop(1))
            if (n.startsWith("R")) {
                val parts = n.drop(1).split('.')
                if (parts.size == 2 && parts.all { p -> p.isNotEmpty() && p.length <= 32 && p.all { it in "0123456789abcdef" } }) {
                    return Back(parts[0], parts[1])
                }
            }
            return null
        }
    }
}
