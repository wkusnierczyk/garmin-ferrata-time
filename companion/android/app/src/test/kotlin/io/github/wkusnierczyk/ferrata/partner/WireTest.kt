package io.github.wkusnierczyk.ferrata.partner

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** What goes between the two phones (#82): the values, the end, and each phone's advertised name. */
class WireTest {
    @Test
    fun `the values are written as the protocol has them`() {
        assertEquals(
            """{"v":1,"name":"Anna","cur":359,"avg":329,"at":1734520920}""",
            Wire.values("Anna", 359, 329, 1734520920L),
        )
        assertEquals("""{"v":1,"name":"Anna","at":5}""", Wire.values("Anna", null, null, 5L))
    }

    @Test
    fun `the values are read back, a name with quotes and backslashes too`() {
        val name = "Ann\"a \\ Łucja"
        assertEquals(Payload.Values(name, 359, 329, 1734520920L), Wire.parse(Wire.values(name, 359, 329, 1734520920L)))
        assertEquals(Payload.Values("Anna", null, 329, 7L), Wire.parse(Wire.values("Anna", null, 329, 7L)))
    }

    @Test
    fun `values out of range, of another version or junk are not taken`() {
        assertEquals(Payload.Values("A", null, null, 1L), Wire.parse("""{"v":1,"name":"A","cur":-3,"avg":99999,"at":1}"""))
        assertEquals(Payload.Values("A", null, 300, 1L), Wire.parse("""{"v":1,"name":"A","cur":"fast","avg":300.0,"at":1}"""))
        assertNull(Wire.parse("""{"v":2,"name":"A","cur":1,"avg":1,"at":1}"""))
        assertNull(Wire.parse("""{"v":1,"cur":1,"avg":1,"at":1}"""))
        assertNull(Wire.parse("""{"v":1,"name":"A","cur":1}"""))
        assertNull(Wire.parse("""not json"""))
        assertNull(Wire.parse("""{"v":1,"name":"A","at":1"""))
        assertNull(Wire.parse(""))
    }

    @Test
    fun `the end of the link is its own message`() {
        assertEquals("""{"v":1,"end":true}""", Wire.end())
        assertEquals(Payload.End, Wire.parse(Wire.end()))
    }

    @Test
    fun `a name is trimmed, cut to fit and never empty`() {
        assertEquals("Anna", Wire.name("  Anna \n"))
        assertEquals(Wire.NAME_MAX, Wire.name("x".repeat(100)).length)
        assertEquals("", Wire.name("   "))
    }

    @Test
    fun `the advertised name carries the link's token, and reads back`() {
        val advert = Advert.of("Anna", "3f9a20c1")
        assertEquals(Advert("Anna", "3f9a20c1"), Advert.parse(advert))
        assertNull(Advert.parse("Anna"))
        assertNull(Advert.parse("Anna${Advert.SEPARATOR}"))
        assertEquals(Advert("An${Advert.SEPARATOR}na", "t"), Advert.parse("An${Advert.SEPARATOR}na${Advert.SEPARATOR}t"))
    }
}
