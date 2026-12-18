package io.github.wkusnierczyk.ferrata.voice

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.nio.file.Files
import java.security.MessageDigest

/**
 * The model imported from a file the climber picked (#308): checked by its name, size and SHA-256,
 * loaded once, and only then kept; a wrong file, a copy cut short or one that does not load leaves
 * nothing behind; removing it frees the space. A small stand-in for Gemma's file, same rules.
 */
class ModelFilesTest {
    private val dir: File = Files.createTempDirectory("models").toFile()
    private val bytes = ByteArray(100_000) { (it * 31 % 251).toByte() }
    private val known = KnownModel(
        name = "gemma3-270m-it-q8.litertlm",
        size = bytes.size.toLong(),
        sha256 = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) },
    )
    private val loaded = mutableListOf<File>()
    private var loads = true
    private var space = Long.MAX_VALUE
    private val cache = File(dir, "cache")
    private var allocate: (Long) -> Unit = {}
    private val files = ModelFiles(dir, known, cache, usable = { space }, allocate = { _, bytes -> allocate(bytes) })

    @After
    fun cleanUp() {
        dir.deleteRecursively()
    }

    private fun import(
        name: String? = known.name,
        size: Long? = known.size,
        open: () -> InputStream = { ByteArrayInputStream(bytes) },
    ): ImportResult = files.import(name, size, open, loads = { file ->
        loaded += file
        assertTrue("loaded from a complete copy", file.isFile && file.length() == known.size)
        loads
    })

    /** Nothing but the model itself in the directory, or nothing at all (the engine's cache aside). */
    private fun left(): List<String> = dir.walkTopDown().filter { it.isFile && !it.startsWith(cache) }.map { it.relativeTo(dir).path }.toList()

    @Test
    fun `the right file is checked, loaded once and kept`() {
        assertFalse(files.installed())
        var progress = 0L
        val result = files.import(known.name, known.size, { ByteArrayInputStream(bytes) }, loads = { true }) { progress = it }
        assertEquals(ImportResult.INSTALLED, result)
        assertTrue(files.installed())
        assertEquals(known.size, progress)
        assertEquals(listOf(known.name), left())
        assertTrue(files.file.readBytes().contentEquals(bytes))
    }

    @Test
    fun `the browser's copy names are taken, other names are not`() {
        listOf("gemma3-270m-it-q8.litertlm", "gemma3-270m-it-q8 (1).litertlm", "gemma3-270m-it-q8(2).litertlm", "gemma3-270m-it-q8-1.litertlm")
            .forEach { assertTrue(it, known.named(it)) }
        listOf(
            "gemma3-270m-it-q8.task", "gemma3-270m-it-q4_0-web.task", "gemma3-270m-it-q8.qualcomm.sm8650.litertlm",
            "Gemma3-1B-IT.litertlm", "model.bin", "gemma3-270m-it-q8.litertlm.zip",
        ).forEach { assertFalse(it, known.named(it)) }
        assertEquals(ImportResult.WRONG_NAME, import(name = "gemma3-270m-it-q8.task"))
        assertTrue("not copied", left().isEmpty())
        assertTrue("not loaded", loaded.isEmpty())
        assertEquals("a name not given is left to the checksum", ImportResult.INSTALLED, import(name = null))
    }

    @Test
    fun `a file of another size is refused before copying`() {
        var opened = false
        assertEquals(ImportResult.WRONG_SIZE, import(size = known.size + 1) { opened = true; ByteArrayInputStream(bytes) })
        assertFalse(opened)
        assertFalse(files.installed())
    }

    @Test
    fun `a longer file than it said is refused, and nothing kept`() {
        val more = bytes + ByteArray(10)
        assertEquals(ImportResult.WRONG_SIZE, import(size = null) { ByteArrayInputStream(more) })
        assertTrue(left().isEmpty())
    }

    @Test
    fun `a copy cut short leaves nothing`() {
        // The stream ends early (a download still running, or cut).
        assertEquals(ImportResult.PARTIAL, import { ByteArrayInputStream(bytes.copyOf(bytes.size / 2)) })
        assertTrue(left().isEmpty())
        // The stream fails part way (the file taken away, a cloud file offline).
        val failing = object : InputStream() {
            var n = 0
            override fun read(): Int = if (n++ < 5000) 1 else throw IOException("gone")
        }
        assertEquals(ImportResult.PARTIAL, import { failing })
        assertTrue(left().isEmpty())
        assertEquals(ImportResult.PARTIAL, import { throw IOException("no such file") })
        assertFalse(files.installed())
        assertTrue("never loaded", loaded.isEmpty())
    }

    @Test
    fun `a file of the right size and another checksum is refused`() {
        val other = bytes.copyOf().also { it[500] = (it[500] + 1).toByte() }
        assertEquals(ImportResult.WRONG_DIGEST, import { ByteArrayInputStream(other) })
        assertTrue(left().isEmpty())
        assertTrue(loaded.isEmpty())
    }

    @Test
    fun `a file that does not load is not kept`() {
        loads = false
        assertEquals(ImportResult.NOT_LOADED, import())
        assertEquals(1, loaded.size)
        assertTrue(left().isEmpty())
        assertFalse(files.installed())
    }

    @Test
    fun `not enough space is said before copying`() {
        // The copy, and a tenth more, so the phone is not filled to the last byte.
        space = known.size
        assertEquals(ImportResult.NO_SPACE, import())
        assertTrue(left().isEmpty())
        space = known.size + known.size / 10
        assertEquals(ImportResult.INSTALLED, import())
    }

    @Test
    fun `space Android cannot set aside, or a disk filling while copying, is no space, not a damaged file`() {
        allocate = { throw IOException("allocateBytes: ENOSPC (No space left on device)") }
        assertEquals(ImportResult.NO_SPACE, import())
        assertTrue(left().isEmpty())
        allocate = {}
        assertEquals(ImportResult.NO_SPACE, import { object : InputStream() {
            var n = 0
            override fun read(): Int = if (n++ < 5000) 1 else throw IOException("write failed: ENOSPC (No space left on device)")
        } })
        assertTrue(left().isEmpty())
    }

    @Test
    fun `the engine's cache goes with the model it was made for`() {
        assertEquals(ImportResult.INSTALLED, import())
        cache.mkdirs()
        File(cache, "gemma.xnnpack_cache").writeBytes(ByteArray(10))
        assertEquals("a new import starts the cache again", ImportResult.INSTALLED, import())
        assertFalse(File(cache, "gemma.xnnpack_cache").exists())
        cache.mkdirs()
        File(cache, "gemma.xnnpack_cache").writeBytes(ByteArray(10))
        files.remove()
        assertFalse("removed with the model", cache.exists())
    }

    @Test
    fun `a second import over an installed model replaces it only once the new one checks out`() {
        assertEquals(ImportResult.INSTALLED, import())
        assertEquals(ImportResult.PARTIAL, import { ByteArrayInputStream(bytes.copyOf(10)) })
        assertTrue("the model before stays", files.installed())
        assertEquals(ImportResult.INSTALLED, import())
        assertEquals(listOf(known.name), left())
    }

    @Test
    fun `removing the model frees its space, and a copy left by a crash is cleaned`() {
        assertEquals(ImportResult.INSTALLED, import())
        assertTrue(files.remove())
        assertFalse(files.installed())
        assertTrue(left().isEmpty())
        // A crash mid-copy leaves the import's directory; the next start removes it.
        File(dir, "import").mkdirs()
        File(dir, "import/${known.name}").writeBytes(bytes.copyOf(10))
        files.clean()
        assertTrue(left().isEmpty())
        assertFalse(files.installed())
    }

    @Test
    fun `a file of another size where the model goes is not taken as installed`() {
        dir.mkdirs()
        files.file.writeBytes(bytes.copyOf(10))
        assertFalse(files.installed())
    }

    @Test
    fun `Gemma's file is pinned`() {
        assertEquals("gemma3-270m-it-q8.litertlm", GEMMA.name)
        assertEquals(304_005_120L, GEMMA.size)
        assertTrue(Regex("^[0-9a-f]{64}$").matches(GEMMA.sha256))
        assertTrue(GEMMA_PAGE.startsWith("https://huggingface.co/"))
    }
}
