package io.github.wkusnierczyk.ferrata.voice

import android.app.Service
import android.content.ComponentCallbacks2
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.Messenger
import android.os.RemoteException
import android.os.SystemClock
import android.util.Log
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.SamplerConfig
import java.io.File
import java.util.concurrent.atomic.AtomicReference
import android.os.Message as Ipc
import com.google.ai.edge.litertlm.Message as Turn

/**
 * The optional model's engine (#308), in a process of its own (`:model`, the manifest; the review of
 * PR #319): LiteRT-LM is native code, and a crash there ends this process only, never the listening
 * service that plays the climb's cues, its danger warnings among them. The app's process ([Gemma])
 * binds to it while it needs the model and talks to it by [Messenger]: [LOAD] (whether a file loads,
 * the import's last check), [WARM] (load it now, ahead of the words) and [ASK] (the model's reply to
 * the words heard), each answered to the message's `replyTo`.
 *
 * One thread does the loading and the asking, one after the other. A question still queued at its
 * deadline is skipped, and one being answered is cancelled then (Codex on PR #319), so expired work
 * never holds up the next question. The engine is freed after [IDLE_MS] without a question, when
 * Android asks for memory ([onTrimMemory]), and when the app unbinds ([onDestroy]). Nothing is
 * logged of the words or the reply: only times.
 */
class ModelService : Service() {
    private lateinit var thread: HandlerThread
    private lateinit var work: Handler
    private val main = Handler(Looper.getMainLooper())

    /** The engine, and the file it was loaded from, as its path and its time; on [thread] only. */
    private var engine: Engine? = null
    private var loaded: String? = null

    /** The conversation answering now, for the deadline to cancel. */
    private val active = AtomicReference<Conversation?>()

    private val idle = Runnable { close() }

    override fun onCreate() {
        super.onCreate()
        thread = HandlerThread("ferrata-model").apply { start() }
        work = Handler(thread.looper) { handle(it); true }
    }

    override fun onBind(intent: Intent?): IBinder = Messenger(work).binder

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        @Suppress("DEPRECATION")
        if (level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW) work.post { close() }
    }

    override fun onDestroy() {
        active.get()?.let { runCatching { it.cancelProcess() } }
        work.post {
            close()
            thread.quitSafely()
        }
        super.onDestroy()
    }

    private fun handle(msg: Ipc) {
        val data = msg.data
        val path = data.getString(PATH) ?: return
        val cache = data.getString(CACHE)
        when (msg.what) {
            LOAD -> {
                // A file being imported: loaded once and closed, whatever is loaded stays.
                val ok = load(path, cache)?.let { runCatching { it.close() }; true } ?: false
                send(msg.replyTo, Ipc.obtain(null, LOADED, msg.arg1, if (ok) 1 else 0))
            }
            WARM -> {
                engine(path, cache)
                restartIdle()
            }
            ASK -> {
                val deadline = data.getLong(DEADLINE)
                val answer = Bundle()
                if (SystemClock.elapsedRealtime() < deadline) {
                    val started = SystemClock.elapsedRealtime()
                    answer.putString(REPLY, ask(path, cache, data.getString(TEXT).orEmpty(), deadline))
                    Log.d(TAG, "Answered in ${SystemClock.elapsedRealtime() - started} ms")
                } else {
                    Log.d(TAG, "A question past its deadline: skipped")
                }
                send(msg.replyTo, Ipc.obtain(null, ANSWER, msg.arg1, 0).apply { setData(answer) })
                restartIdle()
            }
        }
    }

    private fun restartIdle() {
        work.removeCallbacks(idle)
        work.postDelayed(idle, IDLE_MS)
    }

    /** The model's reply, or null; cancelled at [deadline] (on the elapsed clock, the same in both processes). */
    private fun ask(path: String, cache: String?, words: String, deadline: Long): String? {
        val engine = engine(path, cache) ?: return null
        val config = ConversationConfig(
            systemInstruction = Contents.of(Understanding.INSTRUCTION),
            initialMessages = Understanding.EXAMPLES.flatMap { (phrase, label) -> listOf(Turn.user(phrase), Turn.model(label)) },
            // The likeliest label each time: the same words, the same reply.
            samplerConfig = SamplerConfig(topK = 1, topP = 1.0, temperature = 1.0),
            maxOutputToken = 8,
        )
        val cancel = Runnable { active.get()?.let { runCatching { it.cancelProcess() } } }
        return try {
            engine.createConversation(config).use { conversation ->
                active.set(conversation)
                main.postDelayed(cancel, (deadline - SystemClock.elapsedRealtime()).coerceAtLeast(0))
                conversation.sendMessage(words).contents.contents.filterIsInstance<Content.Text>().joinToString("") { it.text }
            }
        } catch (e: Exception) {
            Log.w(TAG, "No answer: ${e.javaClass.simpleName}")
            null
        } finally {
            main.removeCallbacks(cancel)
            active.set(null)
        }
    }

    /** The engine for [path], loaded if it is not, or loaded again if the file changed; null when it does not load. */
    private fun engine(path: String, cache: String?): Engine? {
        val key = "$path@${File(path).lastModified()}"
        engine?.let { if (loaded == key) return it }
        close()
        engine = load(path, cache)
        loaded = key.takeIf { engine != null }
        return engine
    }

    private fun load(path: String, cache: String?): Engine? = try {
        val started = SystemClock.elapsedRealtime()
        cache?.let { File(it).mkdirs() }
        // CPU, as on every phone; the packed weights cached in the app's own cache directory (Android
        // may clear it; the engine then packs them again), so they are mapped, not held in memory.
        Engine(EngineConfig(modelPath = path, backend = Backend.CPU(), maxNumTokens = MAX_TOKENS, cacheDir = cache))
            .also { it.initialize() }
            .also { Log.i(TAG, "Loaded in ${SystemClock.elapsedRealtime() - started} ms") }
    } catch (e: Throwable) {
        // UnsatisfiedLinkError too: a phone LiteRT-LM has no library for (32-bit ARM).
        Log.w(TAG, "The model did not load", e)
        null
    }

    private fun close() {
        work.removeCallbacks(idle)
        engine?.let { runCatching { it.close() } }
        engine = null
        loaded = null
    }

    private fun send(to: Messenger?, msg: Ipc) {
        try {
            to?.send(msg)
        } catch (_: RemoteException) {
            // The app's process is gone: nobody waits for it.
        }
    }

    companion object {
        private const val TAG = "FerrataModel"

        const val LOAD = 1
        const val WARM = 2
        const val ASK = 3
        const val LOADED = 11
        const val ANSWER = 13

        const val PATH = "path"
        const val CACHE = "cache"
        const val TEXT = "text"
        const val DEADLINE = "deadline"
        const val REPLY = "reply"

        /** The engine is freed after this long without a question; the next Speak loads it again. */
        const val IDLE_MS = 10 * 60 * 1000L

        /** The instruction, the examples, the words and the reply: a few hundred tokens. */
        private const val MAX_TOKENS = 1024
    }
}
