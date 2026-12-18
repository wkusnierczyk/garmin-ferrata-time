package io.github.wkusnierczyk.ferrata.partner

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * What goes between the two phones (#82): over the accepted, encrypted link the greeting (the name and
 * this phone's half of the link's key), the values with their sequence number, the end, and a
 * reconnect's nonce and proof; in the open, only the advert, which carries no name and no reusable
 * secret.
 */
class WireTest {
    @Test
    fun `the greeting carries the name and this phone's half of the link's key`() {
        assertEquals("""{"v":1,"t":"hi","name":"Anna","key":"00ff"}""", Wire.hi("Anna", "00ff"))
        assertEquals(Payload.Hi("Anna", "00ff"), Wire.parse(Wire.hi("Anna", "00ff")))
    }

    @Test
    fun `the values carry a sequence number, not a clock`() {
        assertEquals("""{"v":1,"t":"rates","cur":359,"avg":329,"seq":7}""", Wire.values(359, 329, 7L))
        assertEquals("""{"v":1,"t":"rates","seq":1}""", Wire.values(null, null, 1L))
        assertEquals(Payload.Values(359, 329, 7L), Wire.parse(Wire.values(359, 329, 7L)))
        assertEquals(Payload.Values(null, 329, 8L), Wire.parse(Wire.values(null, 329, 8L)))
    }

    @Test
    fun `a name with quotes, backslashes and control characters reads back cleaned`() {
        val name = "Ann\"a \\ Łucja"
        assertEquals(Payload.Hi(name, "ab"), Wire.parse(Wire.hi(name, "ab")))
        assertEquals(Payload.Hi("Anna", "ab"), Wire.parse("""{"v":1,"t":"hi","name":"An\u0007na\n","key":"ab"}"""))
    }

    @Test
    fun `values out of range, of another version or junk are not taken`() {
        assertEquals(Payload.Values(null, null, 1L), Wire.parse("""{"v":1,"t":"rates","cur":-3,"avg":99999,"seq":1}"""))
        assertEquals(Payload.Values(null, 300, 1L), Wire.parse("""{"v":1,"t":"rates","cur":"fast","avg":300.0,"seq":1}"""))
        assertNull(Wire.parse("""{"v":2,"t":"rates","cur":1,"avg":1,"seq":1}"""))
        assertNull(Wire.parse("""{"v":1,"t":"rates","cur":1}"""))
        assertNull(Wire.parse("""{"v":1,"t":"hi","name":"   ","key":"ab"}"""))
        assertNull(Wire.parse("""{"v":1,"t":"hi","name":"A","key":"not hex"}"""))
        assertNull(Wire.parse("""{"v":1,"t":"what"}"""))
        assertNull(Wire.parse("""not json"""))
        assertNull(Wire.parse("""{"v":1,"t":"end"""))
        assertNull(Wire.parse(""))
    }

    @Test
    fun `the end, and a reconnect's nonce and proof`() {
        assertEquals("""{"v":1,"t":"end"}""", Wire.end())
        assertEquals(Payload.End, Wire.parse(Wire.end()))
        assertEquals(Payload.Nonce("0a1b"), Wire.parse(Wire.nonce("0a1b")))
        assertEquals(Payload.Proof("c0de"), Wire.parse(Wire.proof("c0de")))
        assertNull(Wire.parse("""{"v":1,"t":"nonce","n":"zz"}"""))
    }

    @Test
    fun `a name is trimmed, cut to fit, and empty when blank`() {
        assertEquals("Anna", Wire.name("  Anna \n"))
        assertEquals(Wire.NAME_MAX, Wire.name("x".repeat(100)).length)
        assertEquals("", Wire.name("   "))
    }

    @Test
    fun `looking, the advert is a short random tag and nothing else`() {
        val tag = Advert.newTag()
        assertEquals(Advert.TAG_LENGTH, tag.length)
        assertTrue(tag.all { it in Advert.TAG_CHARS })
        assertEquals(Advert.Looking(tag), Advert.parse(Advert.looking(tag)))
        assertNull("a name is not a tag", Advert.parse("Anna"))
        assertNull(Advert.parse("Fab"))
        assertNull(Advert.parse("Fab!d"))
        assertNull(Advert.parse(null))
    }

    @Test
    fun `out of reach, the advert is a fresh salt and its MAC under the link's key, for the epoch it was made in`() {
        val key = PartnerAuth.key("00112233445566778899aabbccddeeff", "ffeeddccbbaa99887766554433221100")
        val wall = 1_766_000_000_000L
        val epoch = PartnerAuth.epoch(wall)
        val advert = Advert.back(key, epoch, "a1b2c3d4a1b2c3d4")
        val parsed = Advert.parse(advert) as Advert.Back
        assertEquals("a1b2c3d4a1b2c3d4", parsed.salt)
        assertTrue("the partner knows it", PartnerAuth.isPartner(key, parsed, wall))
        assertTrue("in the next epoch too", PartnerAuth.isPartner(key, parsed, wall + PartnerAuth.EPOCH_MS))
        assertFalse("not two epochs on: a replay later is refused", PartnerAuth.isPartner(key, parsed, wall + 2 * PartnerAuth.EPOCH_MS))
        val other = PartnerAuth.key("00112233445566778899aabbccddeeff", "00000000000000000000000000000000")
        assertFalse("another link's does not", PartnerAuth.isPartner(other, parsed, wall))
        assertFalse("a new salt, a new advert", Advert.back(key, epoch, "a1b2c3d4a1b2c3d5") == advert)
        assertFalse("the key is not in it", advert.contains("0011"))
        assertNull("the reconnect request's own name is no advert", Advert.parse(Advert.RECONNECT))
    }
}
