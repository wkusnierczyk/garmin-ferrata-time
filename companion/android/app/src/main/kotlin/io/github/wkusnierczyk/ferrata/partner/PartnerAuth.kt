package io.github.wkusnierczyk.ferrata.partner

import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/**
 * The link's key, and a reconnect's proof (#82; the reviews of PR #321). The first link is authenticated
 * by the people: both phones show Nearby's four digits and both accept. Over that encrypted link each
 * phone sends a random half ([Payload.Hi]); the key is the SHA-256 of the two, made on both phones and
 * never sent or advertised. Out of reach, the phones link again with no digits to check, so each then
 * sends a nonce, and each answers the other's with an HMAC under the key, bound to the new connection's
 * own token (Nearby's raw authentication token, the same on both ends of one connection, different on
 * two: a phone in the middle, relaying two connections, can't pass it). No value flows before the
 * proof is checked; a wrong one ends the connection.
 */
object PartnerAuth {
    private val random = SecureRandom()

    /** A new random half of a link's key, or a nonce: 16 bytes, hex. */
    fun newHalf(): String = hex(ByteArray(16).also(random::nextBytes))

    /** The link's key from the two halves, whichever is this phone's. */
    fun key(a: String, b: String): ByteArray {
        val (lo, hi) = if (a <= b) a to b else b to a
        return MessageDigest.getInstance("SHA-256").digest("ferrata-partner|$lo|$hi".toByteArray())
    }

    /** The out-of-reach advert's MAC of its [salt]: 8 bytes, hex. */
    fun advertMac(key: ByteArray, salt: String): String = hmac(key, "advert|$salt").take(16)

    /** Whether an out-of-reach advert is the partner's: made under this link's key. */
    fun isPartner(key: ByteArray, advert: Advert.Back): Boolean =
        MessageDigest.isEqual(advertMac(key, advert.salt).toByteArray(), advert.mac.toByteArray())

    /** The proof a phone sends: of the other's nonce ([forNonce]), with its own ([fromNonce]), on the connection's [token]. */
    fun proof(key: ByteArray, token: ByteArray, forNonce: String, fromNonce: String): String =
        hmac(key, "proof|${hex(token)}|$forNonce|$fromNonce")

    /** Whether [proof] is the other phone's of this phone's nonce ([mine]), [theirs] being its own; never for one nonce echoed. */
    fun verify(key: ByteArray, token: ByteArray, mine: String, theirs: String, proof: String): Boolean {
        if (mine == theirs) return false
        return MessageDigest.isEqual(proof(key, token, mine, theirs).toByteArray(), proof.toByteArray())
    }

    private fun hmac(key: ByteArray, text: String): String {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(key, "HmacSHA256"))
        return hex(mac.doFinal(text.toByteArray()))
    }

    private fun hex(b: ByteArray): String = b.joinToString("") { "%02x".format(it) }
}

/** At most one send every [intervalMs]: the latest kept by the caller, sent when [wait] says 0. */
class Throttle(private val intervalMs: Long) {
    private var last: Long? = null

    /** How long, at [now], before the next send may go: 0 for at once. */
    fun wait(now: Long): Long = last?.let { (it + intervalMs - now).coerceAtLeast(0L) } ?: 0L

    fun sent(now: Long) {
        last = now
    }

    fun reset() {
        last = null
    }
}
