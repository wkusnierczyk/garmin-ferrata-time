package io.github.wkusnierczyk.ferrata.voice

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.storage.StorageManager
import android.provider.OpenableColumns
import android.util.Log
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.Message
import com.google.ai.edge.litertlm.SamplerConfig
import io.github.wkusnierczyk.ferrata.FerrataApplication
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import java.io.File
import java.io.FileNotFoundException
import java.util.concurrent.Executors

/** The optional model as the Sounds card sees it (#308). */
data class ModelInfo(
    /** A model is in the app's storage, checked. */
    val installed: Boolean = false,
    /** A picked file being copied and checked: the share done, 0 to 1; null when none is. */
    val importing: Float? = null,
    /** Why the last import failed, or null. */
    val failed: ImportResult? = null,
)

/**
 * Gemma, the optional model for Ask by voice (#308; the owner, 2026-12-18): the climber downloads
 * Google's file from Hugging Face and picks it; the app copies it into its own storage, checked
 * ([ModelFiles]), and, once the climber turns it on, asks it what words the fixed phrases miss mean
 * ([Understanding]). The app downloads nothing and has no internet permission; nothing leaves the
 * phone. The words go to the model on the phone, as they go to the recognizer.
 *
 * One worker thread does the copying, the loading and the asking, one after the other; the engine is
 * touched only there. The engine is loaded at the first Speak ([warm]), while the recognizer listens,
 * since loading takes a second or more, and stays loaded for the next questions; it is freed when
 * listening stops or the model is turned off or removed ([release]). Checked on a phone only (the JVM
 * tests cover [ModelFiles], [Understanding] and [VoiceSession]): the load, the replies and their time.
 */
object Gemma {
    private const val TAG = "FerrataModel"

    /** The longest the matching step waits for the model; the watch waits 10 s after the words (`Ask.mc`, `HEARD_MS`). */
    const val DEADLINE_MS = 6000L

    private val mutable = MutableStateFlow(ModelInfo())
    val state: StateFlow<ModelInfo> = mutable.asStateFlow()

    private val worker = Executors.newSingleThreadExecutor { Thread(it, "ferrata-model") }
    private val main = Handler(Looper.getMainLooper())

    /** The loaded engine; on the worker only. */
    private var engine: Engine? = null

    private fun files(context: Context) = ModelFiles(File(context.filesDir, "models"), GEMMA) { dir ->
        // What Android can free for the app too (its caches), not only what is free now.
        val storage = context.getSystemService(StorageManager::class.java)
        runCatching { storage.getAllocatableBytes(storage.getUuidForPath(dir)) }.getOrDefault(dir.usableSpace)
    }

    /** Whether Ask by voice uses the model: installed, and turned on. */
    fun inUse(): Boolean = FerrataApplication.settings.value.useModel && state.value.installed

    /**
     * Looks again whether a model is installed (the app's start, and its coming to the front), and
     * removes a copy a crash cut short.
     */
    fun refresh(context: Context) {
        val app = context.applicationContext
        worker.execute {
            val files = files(app)
            files.clean()
            val installed = files.installed()
            main.post { mutable.value = mutable.value.copy(installed = installed) }
        }
    }

    /** Imports the file the climber picked with the system's picker ([uri]), on the worker. */
    fun import(context: Context, uri: Uri) {
        val app = context.applicationContext
        if (mutable.value.importing != null) return
        mutable.value = mutable.value.copy(importing = 0f, failed = null)
        worker.execute {
            closeEngine()
            val (name, size) = describe(app, uri)
            var shown = -1
            val result = try {
                files(app).import(
                    name, size,
                    open = { app.contentResolver.openInputStream(uri) ?: throw FileNotFoundException("$uri") },
                    loads = ::loads,
                ) { copied ->
                    val percent = (copied * 100 / GEMMA.size).toInt()
                    if (percent != shown) {
                        shown = percent
                        main.post { mutable.value = mutable.value.copy(importing = percent / 100f) }
                    }
                }
            } catch (e: SecurityException) {
                Log.w(TAG, "Not allowed to read $uri", e)
                ImportResult.PARTIAL
            }
            Log.i(TAG, "Import of $name ($size bytes): $result")
            val installed = files(app).installed()
            main.post {
                mutable.value = ModelInfo(installed, importing = null, failed = result.takeIf { it != ImportResult.INSTALLED })
            }
        }
    }

    /** Removes the model, freeing its space; it is turned off, so one imported again starts off. */
    fun remove(context: Context) {
        val app = context.applicationContext
        FerrataApplication.settings.update { it.copy(useModel = false) }
        worker.execute {
            closeEngine()
            files(app).remove()
            val installed = files(app).installed()
            main.post { mutable.value = ModelInfo(installed) }
        }
    }

    /** Loads the model ahead of the first question, while it is in use and not loaded yet. */
    fun warm(context: Context) {
        if (!inUse()) return
        val app = context.applicationContext
        worker.execute { engine(app) }
    }

    /** Frees the model's memory: listening stopped, or the model turned off. */
    fun release() {
        worker.execute { closeEngine() }
    }

    /**
     * The model as the matching step's [Classifier] while it is in use, or null. Its reply comes on the
     * main thread within [DEADLINE_MS], or none does (null), and the fixed phrases' result stands.
     */
    fun classifier(context: Context): Classifier? {
        if (!inUse()) return null
        val app = context.applicationContext
        return Classifier { text, done ->
            var answered = false
            val finish = { reply: String? ->
                if (!answered) {
                    answered = true
                    done(reply)
                }
            }
            val late = Runnable { finish(null) }
            main.postDelayed(late, DEADLINE_MS)
            worker.execute {
                val started = System.nanoTime()
                val reply = runCatching { ask(app, text) }.onFailure { Log.w(TAG, "The model failed", it) }.getOrNull()
                Log.d(TAG, "\"$text\": \"$reply\" in ${(System.nanoTime() - started) / 1_000_000} ms")
                main.post {
                    main.removeCallbacks(late)
                    finish(reply)
                }
            }
        }
    }

    /** The model's reply to [text]: a new conversation each time, the instruction and the examples first. */
    private fun ask(context: Context, text: String): String? {
        val engine = engine(context) ?: return null
        val config = ConversationConfig(
            systemInstruction = Contents.of(Understanding.INSTRUCTION),
            initialMessages = Understanding.EXAMPLES.flatMap { (phrase, label) -> listOf(Message.user(phrase), Message.model(label)) },
            // The likeliest label each time: the same words, the same reply.
            samplerConfig = SamplerConfig(topK = 1, topP = 1.0, temperature = 1.0),
            maxOutputToken = 8,
        )
        return engine.createConversation(config).use { conversation ->
            conversation.sendMessage(text).contents.contents.filterIsInstance<Content.Text>().joinToString("") { it.text }
        }
    }

    /** The engine, loaded if it is not; null when the model is not installed or does not load. On the worker. */
    private fun engine(context: Context): Engine? {
        engine?.let { return it }
        val files = files(context)
        if (!files.installed()) return null
        engine = load(files.file)
        return engine
    }

    /** Whether LiteRT-LM loads [file]: the import's last check. On the worker. */
    private fun loads(file: File): Boolean = load(file)?.let { it.close(); true } ?: false

    private fun load(file: File): Engine? = try {
        val started = System.nanoTime()
        // CPU, as on every phone; no cache files beside it, so the model takes its own size and no more.
        Engine(EngineConfig(modelPath = file.path, backend = Backend.CPU(), maxNumTokens = MAX_TOKENS, cacheDir = NO_CACHE))
            .also { it.initialize() }
            .also { Log.i(TAG, "Loaded in ${(System.nanoTime() - started) / 1_000_000} ms") }
    } catch (e: Throwable) {
        // UnsatisfiedLinkError too: a phone LiteRT-LM has no library for (32-bit ARM).
        Log.w(TAG, "The model did not load", e)
        null
    }

    private fun closeEngine() {
        engine?.let { runCatching { it.close() } }
        engine = null
    }

    /** The picked file's name and size, as the picker gives them, or null where it does not. */
    private fun describe(context: Context, uri: Uri): Pair<String?, Long?> = runCatching {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use { c ->
            if (!c.moveToFirst()) return@use null to null
            val name = c.getColumnIndex(OpenableColumns.DISPLAY_NAME).takeIf { it >= 0 && !c.isNull(it) }?.let(c::getString)
            val size = c.getColumnIndex(OpenableColumns.SIZE).takeIf { it >= 0 && !c.isNull(it) }?.let(c::getLong)
            name to size
        }
    }.getOrNull() ?: (null to null)

    /** The instruction, the examples, the words and the reply: a few hundred tokens. */
    private const val MAX_TOKENS = 1024

    /** LiteRT-LM's value for no cache files. */
    private const val NO_CACHE = ":nocache"
}
