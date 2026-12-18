package io.github.wkusnierczyk.ferrata.partner

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * A reconnect is authenticated (#82, the reviews of PR #321): out of reach, the two phones link again
 * with no digits to check, so before any value flows each proves it holds the link's key, which was
 * made over the first, accepted and encrypted link and never advertised. The proof is bound to the
 * new connection's own token, so a phone in the middle, relaying two connections, fails it.
 */
class PartnerAuthTest {
    private val a = "00112233445566778899aabbccddeeff"
    private val b = "ffeeddccbbaa99887766554433221100"
    private val key = PartnerAuth.key(a, b)
    private val token = byteArrayOf(1, 2, 3, 4)

    @Test
    fun `both phones make the same key from the two halves, whichever is theirs`() {
        assertTrue(key.contentEquals(PartnerAuth.key(b, a)))
        assertFalse(key.contentEquals(PartnerAuth.key(a, a)))
        assertEquals(32, PartnerAuth.newHalf().length)
        assertFalse(PartnerAuth.newHalf() == PartnerAuth.newHalf())
    }

    @Test
    fun `each phone's proof of the other's nonce passes there`() {
        val mine = PartnerAuth.newHalf()
        val theirs = PartnerAuth.newHalf()
        // What this phone sends, the other checks: its nonce is the other's "mine".
        val sent = PartnerAuth.proof(key, token, forNonce = theirs, fromNonce = mine)
        assertTrue(PartnerAuth.verify(key, token, mine = theirs, theirs = mine, proof = sent))
    }

    @Test
    fun `a reflected proof, another key, another connection or the same nonce fail`() {
        val mine = PartnerAuth.newHalf()
        val theirs = PartnerAuth.newHalf()
        val mineProof = PartnerAuth.proof(key, token, forNonce = theirs, fromNonce = mine)
        assertFalse("its own proof sent back", PartnerAuth.verify(key, token, mine = mine, theirs = theirs, proof = mineProof))
        val other = PartnerAuth.key(a, a)
        val stranger = PartnerAuth.proof(other, token, forNonce = mine, fromNonce = theirs)
        assertFalse("without the key", PartnerAuth.verify(key, token, mine = mine, theirs = theirs, proof = stranger))
        val relayed = PartnerAuth.proof(key, byteArrayOf(9, 9), forNonce = mine, fromNonce = theirs)
        assertFalse("made for another connection", PartnerAuth.verify(key, token, mine = mine, theirs = theirs, proof = relayed))
        val same = PartnerAuth.proof(key, token, forNonce = mine, fromNonce = mine)
        assertFalse("the nonce echoed", PartnerAuth.verify(key, token, mine = mine, theirs = mine, proof = same))
        assertFalse("junk", PartnerAuth.verify(key, token, mine = mine, theirs = theirs, proof = "zz"))
    }

    @Test
    fun `nonces are 32 hex, 16 random bytes, as the wire takes them`() {
        val n = PartnerAuth.newHalf()
        assertEquals(32, n.length)
        assertEquals(Payload.Nonce(n), Wire.parse(Wire.nonce(n)))
    }

    @Test
    fun `the advert MAC and a proof are separate domains, one never passing for the other`() {
        val salt = PartnerAuth.newHalf()
        val epoch = 2_943_333L
        val mac = PartnerAuth.advertMac(key, epoch, salt)
        // A proof made with inputs spelling the same text after its prefix is still another HMAC.
        val proof = PartnerAuth.proof(key, ByteArray(0), forNonce = "$epoch", fromNonce = salt)
        assertFalse(proof.startsWith(mac))
        assertFalse(PartnerAuth.verify(key, ByteArray(0), mine = "$epoch", theirs = salt, proof = mac))
        assertEquals(16, mac.length)
    }

    @Test
    fun `a missing or short connection token is not taken`() {
        assertFalse(PartnerAuth.tokenOk(null))
        assertFalse(PartnerAuth.tokenOk(ByteArray(PartnerAuth.MIN_TOKEN - 1)))
        assertTrue(PartnerAuth.tokenOk(ByteArray(PartnerAuth.MIN_TOKEN)))
    }
}
