package io.github.wkusnierczyk.ferrata.voice

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.security.MessageDigest

/**
 * A model file known by its [name], [size] in bytes and [sha256], as its publisher lists it. [named]
 * takes the name a browser gives a second download of it too ("… (1).litertlm").
 */
data class KnownModel(val name: String, val size: Long, val sha256: String) {
    private val accepted = Regex("""^${Regex.escape(name.substringBeforeLast('.'))}(?: ?\(\d+\)|-\d+)?\.${Regex.escape(name.substringAfterLast('.'))}$""")

    fun named(display: String): Boolean = accepted.matches(display)
}

/**
 * Gemma 3 270M IT, 8-bit, for LiteRT-LM (#308; the owner, 2026-12-18): Google's file in the LiteRT
 * community's repository on Hugging Face. Its size and SHA-256 are the repository's own (its API's
 * LFS entry for the file, `/api/models/litert-community/gemma-3-270m-it?blobs=true`, revision
 * `9d20932`, 2026-04-08). The copies there are gated: a free account and Gemma's terms accepted.
 */
val GEMMA = KnownModel(
    name = "gemma3-270m-it-q8.litertlm",
    size = 304_005_120L,
    sha256 = "757e9119fa5bd667a2774fb470ac4afcd3190a21c677f8e69a5d6bc908abdd63",
)

/** Where the climber gets it: the repository's page, where its terms are accepted. */
const val GEMMA_PAGE = "https://huggingface.co/litert-community/gemma-3-270m-it"

/** How an import went (#308), and what the Sounds card says when it failed. */
enum class ImportResult(val words: String) {
    INSTALLED(""),
    WRONG_NAME("That is not ${GEMMA.name}: pick that file."),
    WRONG_SIZE("That file is not the expected size (about 304 MB): pick ${GEMMA.name}."),
    PARTIAL("The file could not be read to its end: download it again, then pick it."),
    WRONG_DIGEST("That file is not Google's ${GEMMA.name}, or it is damaged: download it again."),
    NOT_LOADED("This phone could not load the model."),
    NO_SPACE("Not enough space on the phone: the model needs about 304 MB."),
}

/**
 * The imported model in the app's own storage, [dir] (#308): the climber downloads the file, picks it,
 * and [import] checks it (the name, the size, the SHA-256 of [known]), has it loaded once, and only
 * then keeps it, under its own name; a wrong file, a copy cut short or a file that does not load leaves
 * nothing behind. The copy is made in `import/` and moved into place once it checks out, so a crash
 * mid-copy leaves no model, only that directory, which [clean] removes. [cache] is the engine's cache
 * for the model (LiteRT-LM's packed weights), made for one file: it goes when the model is removed or
 * another is imported. [usable] is the space the app can have where [dir] is; [allocate] sets the
 * copy's bytes aside before copying (Android's `allocateBytes`, which frees caches for it), throwing an
 * [IOException] when it cannot. Pure but for the files, so the JVM tests drive it.
 */
class ModelFiles(
    private val dir: File,
    private val known: KnownModel,
    private val cache: File?,
    private val usable: (File) -> Long,
    private val allocate: (FileOutputStream, Long) -> Unit,
) {
    /** The model, where it is kept. */
    val file: File get() = File(dir, known.name)

    private val staging: File get() = File(dir, "import")

    /** Whether the model is in place. It was checked when it was put there; the size is looked at again. */
    fun installed(): Boolean = file.isFile && file.length() == known.size

    /** Removes a copy a crash left half made. */
    fun clean() {
        staging.deleteRecursively()
    }

    /** Removes the model and its cache, freeing their space; true once it is gone. */
    fun remove(): Boolean {
        clean()
        cache?.deleteRecursively()
        file.delete()
        return !file.exists()
    }

    /**
     * Imports the file the climber picked: [name] and [size] as the picker gives them (null when it
     * does not), [open] its content, [loads] whether LiteRT-LM loads the copy, [progress] the bytes
     * copied so far. An installed model is replaced only by one that checks out.
     */
    fun import(
        name: String?,
        size: Long?,
        open: () -> InputStream,
        loads: (File) -> Boolean,
        progress: (Long) -> Unit = {},
    ): ImportResult {
        if (name != null && !known.named(name)) return ImportResult.WRONG_NAME
        if (size != null && size != known.size) return ImportResult.WRONG_SIZE
        dir.mkdirs()
        if (usable(dir) < known.size + known.size / 10) return ImportResult.NO_SPACE
        clean()
        cache?.deleteRecursively()
        staging.mkdirs()
        val copy = File(staging, known.name)
        try {
            val digest = MessageDigest.getInstance("SHA-256")
            var copied = 0L
            open().use { input ->
                copy.outputStream().use { output ->
                    allocate(output, known.size)
                    val buffer = ByteArray(BUFFER)
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        copied += n
                        // More than the model's size: not the file, whatever it said.
                        if (copied > known.size) return ImportResult.WRONG_SIZE
                        output.write(buffer, 0, n)
                        digest.update(buffer, 0, n)
                        progress(copied)
                    }
                    // On the disk before it is moved into place: a power cut leaves no half model.
                    output.fd.sync()
                }
            }
            if (copied < known.size) return ImportResult.PARTIAL
            val hex = digest.digest().joinToString("") { "%02x".format(it) }
            if (hex != known.sha256) return ImportResult.WRONG_DIGEST
            if (!loads(copy)) return ImportResult.NOT_LOADED
            // Into place in one step, over the model before if there was one.
            Files.move(copy.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE)
            return ImportResult.INSTALLED
        } catch (e: IOException) {
            // The disk full is no damaged download (the review of PR #319).
            return if (noSpace(e)) ImportResult.NO_SPACE else ImportResult.PARTIAL
        } finally {
            clean()
        }
    }

    private companion object {
        const val BUFFER = 1 shl 16

        /** Android's errno for a full disk, in its message (`ErrnoException`'s too, as the cause). */
        fun noSpace(e: Throwable?): Boolean = generateSequence(e) { it.cause }.any {
            it.message.orEmpty().let { m -> "ENOSPC" in m || "No space left" in m }
        }
    }
}
