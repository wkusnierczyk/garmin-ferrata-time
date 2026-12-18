package io.github.wkusnierczyk.ferrata.voice

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Messenger
import android.os.RemoteException
import android.os.SystemClock
import android.os.storage.StorageManager
import android.provider.OpenableColumns
import android.util.Log
import io.github.wkusnierczyk.ferrata.FerrataApplication
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import java.io.File
import java.io.FileNotFoundException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import android.os.Message as Ipc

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
 * Gemma, the optional model for Ask by voice (#308; the owner, 2026-12-18), on the app's side: the
 * climber downloads Google's file from Hugging Face and picks it; the app copies it into its own
 * storage, checked ([ModelFiles]), and, once the climber turns it on, asks it what words the fixed
 * phrases miss mean ([Understanding]). The app downloads nothing and has no internet permission;
 * nothing leaves the phone. The words go to the model on the phone, as they go to the recognizer, and
 * are never logged.
 *
 * The engine runs in its own process ([ModelService], `:model`), bound while listening uses the model
 * (from the first Speak, [warm], until [release]) and while an import checks a file: a crash there
 * leaves the cues playing. Copying runs on a worker thread here; the binding and the replies on the
 * main thread. Turning the model off or removing it unbinds, and a reply still to come is dropped
 * ([stillInUse]). Checked on a phone only (the JVM tests cover [ModelFiles], [Understanding] and
 * [VoiceSession]): the load, the replies and their time.
 */
object Gemma {
    private const val TAG = "FerrataModel"

    /** The longest the matching step waits for the model; the watch waits 10 s after the words (`Ask.mc`, `HEARD_MS`). */
    const val DEADLINE_MS = 6000L

    /** The longest an import waits for the model process to load the copy. */
    private const val LOAD_WAIT_S = 120L

    private val mutable = MutableStateFlow(ModelInfo())
    val state: StateFlow<ModelInfo> = mutable.asStateFlow()

    private val worker = Executors.newSingleThreadExecutor { Thread(it, "ferrata-import") }
    private val main = Handler(Looper.getMainLooper())

    /** Turned off, removed or imported again: a reply asked for before is no longer the model's in use. */
    private var generation = 0

    private fun files(context: Context) = ModelFiles(
        File(context.filesDir, "models"), GEMMA, cache(context),
        usable = { dir ->
            // What Android can free for the app too (its caches), not only what is free now.
            val storage = context.getSystemService(StorageManager::class.java)
            runCatching { storage.getAllocatableBytes(storage.getUuidForPath(dir)) }.getOrDefault(dir.usableSpace)
        },
        allocate = { output, bytes -> context.getSystemService(StorageManager::class.java).allocateBytes(output.fd, bytes) },
    )

    /** The engine's cache (its packed weights), in the app's cache directory, which Android may clear. */
    private fun cache(context: Context) = File(context.cacheDir, "model")

    /** Whether Ask by voice uses the model: installed, and turned on. */
    fun inUse(): Boolean = FerrataApplication.settings.value.useModel && state.value.installed

    /** A token for a question asked now: [stillInUse] with it says whether its reply still counts. */
    fun token(): Int = generation

    fun stillInUse(token: Int): Boolean = token == generation && inUse()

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

    /** The model's switch: off, the model process is let go and a reply still to come is dropped. */
    fun setUse(on: Boolean) {
        FerrataApplication.settings.update { it.copy(useModel = on) }
        if (!on) drop()
    }

    /** Imports the file the climber picked with the system's picker ([uri]), on the worker. */
    fun import(context: Context, uri: Uri) {
        val app = context.applicationContext
        if (mutable.value.importing != null) return
        mutable.value = mutable.value.copy(importing = 0f, failed = null)
        generation++
        worker.execute {
            val (name, size) = describe(app, uri)
            var shown = -1
            val result = try {
                files(app).import(
                    name, size,
                    open = { app.contentResolver.openInputStream(uri) ?: throw FileNotFoundException("$uri") },
                    loads = { file -> loads(app, file) },
                ) { copied ->
                    val percent = (copied * 100 / GEMMA.size).toInt()
                    if (percent != shown) {
                        shown = percent
                        main.post { mutable.value = mutable.value.copy(importing = percent / 100f) }
                    }
                }
            } catch (e: SecurityException) {
                Log.w(TAG, "Not allowed to read the file", e)
                ImportResult.PARTIAL
            }
            Log.i(TAG, "Import: $result")
            val installed = files(app).installed()
            main.post {
                mutable.value = ModelInfo(installed, importing = null, failed = result.takeIf { it != ImportResult.INSTALLED })
            }
        }
    }

    /** Removes the model and its cache, freeing their space; it is turned off, so one imported again starts off. */
    fun remove(context: Context) {
        val app = context.applicationContext
        FerrataApplication.settings.update { it.copy(useModel = false) }
        drop()
        worker.execute {
            files(app).remove()
            val installed = files(app).installed()
            main.post { mutable.value = ModelInfo(installed) }
        }
    }

    /** Loads the model ahead of the words, at a Speak, while it is in use; it stays bound until [release]. */
    fun warm(context: Context) {
        if (!inUse()) return
        val app = context.applicationContext
        listening = true
        send(app, ModelService.WARM, request(app, files(app).file), 0)
    }

    /** Listening stopped: the model process is let go, and frees the engine. */
    fun release() {
        listening = false
        disconnectIfIdle()
    }

    /**
     * The model as the matching step's [Classifier] while it is in use, or null. Its reply comes on the
     * main thread within [DEADLINE_MS], or none does (null), and the fixed phrases' result stands.
     */
    fun classifier(context: Context): Classifier? {
        if (!inUse()) return null
        val app = context.applicationContext
        return Classifier { text, done ->
            var id = 0
            // The model process skips the question once past it, or cancels it then; here, nothing more counts.
            val late = Runnable { pending.remove(id)?.invoke(null) }
            main.postDelayed(late, DEADLINE_MS)
            id = ask(app, text, SystemClock.elapsedRealtime() + DEADLINE_MS) { answer ->
                main.removeCallbacks(late)
                done(answer)
            }
        }
    }

    // ------------------------------------------------------------------ the model process (main thread)

    private var service: Messenger? = null
    private var bound = false
    private var listening = false
    private val waiting = mutableListOf<Ipc>()

    /** What waits for a reply, by request id; each taken once (a reply, the deadline, or the process ending). */
    private val pending = mutableMapOf<Int, (String?) -> Unit>()
    private var nextId = 1

    /** Unbinds from the model process: the application context's, which lives as long as the process. */
    private var unbindFrom: ((ServiceConnection) -> Unit)? = null

    private val replies = Messenger(
        Handler(Looper.getMainLooper()) { msg ->
            val take = pending.remove(msg.arg1)
            when (msg.what) {
                ModelService.ANSWER -> take?.invoke(msg.data.getString(ModelService.REPLY))
                ModelService.LOADED -> take?.invoke(if (msg.arg2 == 1) "" else null)
            }
            true
        },
    )

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            service = Messenger(binder)
            waiting.forEach(::deliver)
            waiting.clear()
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            // The model process ended (a crash in LiteRT-LM, or Android's memory): what waits gets nothing.
            Log.w(TAG, "The model process ended")
            service = null
            failAll()
        }

        override fun onBindingDied(name: ComponentName?) {
            failAll()
            unbind()
        }
    }

    private fun connect(context: Context): Boolean {
        if (!bound) {
            unbindFrom = context::unbindService
            bound = context.bindService(Intent(context, ModelService::class.java), connection, Context.BIND_AUTO_CREATE)
            if (!bound) Log.w(TAG, "The model process could not be started")
        }
        return bound
    }

    private fun unbind() {
        if (bound) unbindFrom?.let { runCatching { it(connection) } }
        bound = false
        service = null
        waiting.clear()
    }

    private fun disconnectIfIdle() {
        if (!listening && pending.isEmpty()) unbind()
    }

    /** Turned off or removed: nothing asked before counts, and the process is let go. */
    private fun drop() {
        generation++
        listening = false
        failAll()
        unbind()
    }

    private fun failAll() {
        val all = pending.values.toList()
        pending.clear()
        all.forEach { it(null) }
    }

    private fun request(context: Context, file: File) = Bundle().apply {
        putString(ModelService.PATH, file.path)
        putString(ModelService.CACHE, cache(context).path)
    }

    /** Asks the model process about [words] by [deadline]; [take] gets the reply, or null, once. Returns the request's id. */
    private fun ask(context: Context, words: String, deadline: Long, take: (String?) -> Unit): Int {
        val id = nextId++
        pending[id] = { answer ->
            take(answer)
            disconnectIfIdle()
        }
        val data = request(context, files(context).file).apply {
            putString(ModelService.TEXT, words)
            putLong(ModelService.DEADLINE, deadline)
        }
        if (!send(context, ModelService.ASK, data, id)) pending.remove(id)?.invoke(null)
        return id
    }

    /** Sends to the model process, once connected; false when it cannot be started. */
    private fun send(context: Context, what: Int, data: Bundle, id: Int): Boolean {
        if (!connect(context)) return false
        val msg = Ipc.obtain(null, what, id, 0).apply {
            setData(data)
            replyTo = replies
        }
        if (service != null) deliver(msg) else waiting += msg
        return true
    }

    private fun deliver(msg: Ipc) {
        try {
            service?.send(msg)
        } catch (_: RemoteException) {
            pending.remove(msg.arg1)?.invoke(null)
        }
    }

    /** Whether LiteRT-LM loads [file], in the model process: the import's last check. On the worker. */
    private fun loads(context: Context, file: File): Boolean {
        val latch = CountDownLatch(1)
        var ok = false
        var id = 0
        main.post {
            id = nextId++
            pending[id] = { answer ->
                ok = answer != null
                latch.countDown()
                disconnectIfIdle()
            }
            if (!send(context, ModelService.LOAD, request(context, file), id)) pending.remove(id)?.invoke(null)
        }
        val inTime = runCatching { latch.await(LOAD_WAIT_S, TimeUnit.SECONDS) }.getOrDefault(false)
        if (!inTime) main.post { pending.remove(id)?.invoke(null) }
        return inTime && ok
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
}
