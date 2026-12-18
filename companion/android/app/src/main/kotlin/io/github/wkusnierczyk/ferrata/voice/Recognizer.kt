package io.github.wkusnierczyk.ferrata.voice

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat

/**
 * The phone's listening for voice mode (#232, 232.3 A): Android's on-device recognizer
 * (`SpeechRecognizer.createOnDeviceSpeechRecognizer`, Android 12 and later) with the offline English
 * pack, so the audio never leaves the phone and it works on a ridge with no signal; never Google's
 * online recognizer. A headset's microphone when one is connected: a Bluetooth headset is made the
 * communication device for the listening (its microphone, over SCO), a wired or USB one Android uses
 * by itself. Each listen lasts [VoiceSession.LISTEN_MS] at most. On the main thread, as Android requires.
 *
 * Checked on a phone only (the JVM tests cover [VoiceSession]): which microphone the recognizer takes
 * with a Bluetooth headset made the communication device is Android's and the recognizer's to decide.
 */
class Recognizer(context: Context) : Listener {
    private val app = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val audio = app.getSystemService(AudioManager::class.java)
    private var recognizer: SpeechRecognizer? = null
    private var events: ListenEvents? = null
    private var heard = false
    private var routed = false

    override fun start(events: ListenEvents) {
        cancel()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            events.failed(Why.OFF)
            return
        }
        start31(events)
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun start31(events: ListenEvents) {
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(app)) {
            events.failed(Why.PACK)
            return
        }
        this.events = events
        heard = false
        val headset = useHeadset()
        val r = SpeechRecognizer.createOnDeviceSpeechRecognizer(app)
        recognizer = r
        r.setRecognitionListener(listener)
        runCatching { r.startListening(intent()) }.onFailure {
            Log.w(TAG, "Not listening", it)
            end(Why.NOTHING)
            return
        }
        events.started(headset)
        main.postDelayed(stop, VoiceSession.LISTEN_MS)
    }

    override fun cancel() {
        events = null
        main.removeCallbacks(stop)
        recognizer?.let { runCatching { it.cancel() }; runCatching { it.destroy() } }
        recognizer = null
        release()
    }

    /** The listening's time is up: what was said so far comes as the results. */
    private val stop = Runnable { runCatching { recognizer?.stopListening() } }

    private val listener = object : RecognitionListener {
        override fun onResults(results: Bundle?) {
            val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim()
            val e = events
            finish()
            if (e == null) return
            if (text.isNullOrEmpty()) e.failed(Why.NOTHING) else e.heard(text)
        }

        override fun onError(error: Int) {
            Log.i(TAG, "Recognizer error $error")
            end(
                when (error) {
                    SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED, SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> Why.PACK
                    else -> Why.NOTHING
                },
            )
        }

        override fun onReadyForSpeech(params: Bundle?) = Unit
        override fun onBeginningOfSpeech() {
            heard = true
        }
        override fun onRmsChanged(rmsdB: Float) = Unit
        override fun onBufferReceived(buffer: ByteArray?) = Unit
        override fun onEndOfSpeech() = Unit
        override fun onPartialResults(partialResults: Bundle?) = Unit
        override fun onEvent(eventType: Int, params: Bundle?) = Unit
    }

    private fun end(why: Why) {
        val e = events
        finish()
        e?.failed(why)
    }

    private fun finish() {
        events = null
        main.removeCallbacks(stop)
        recognizer?.let { runCatching { it.destroy() } }
        recognizer = null
        release()
    }

    private fun intent() = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE, LANGUAGE)
        .putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)

    /**
     * A headset's microphone for the listening, when one is connected: true. A Bluetooth headset is made
     * the communication device until the listening ends (Android 12 and later); a wired or USB headset's
     * microphone is the phone's input while it is plugged in.
     */
    @RequiresApi(Build.VERSION_CODES.S)
    private fun useHeadset(): Boolean {
        val inputs = audio.getDevices(AudioManager.GET_DEVICES_INPUTS)
        if (inputs.any { it.type in WIRED }) return true
        val bt = audio.availableCommunicationDevices.firstOrNull { it.type in BLUETOOTH } ?: return false
        routed = runCatching { audio.setCommunicationDevice(bt) }.getOrDefault(false)
        return routed
    }

    private fun release() {
        if (routed && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) runCatching { audio.clearCommunicationDevice() }
        routed = false
    }

    companion object {
        private const val TAG = "FerrataVoice"

        /** The language listened for: English, Ferrata's only (its words are English). */
        const val LANGUAGE = "en-US"

        private val WIRED = setOf(AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_USB_HEADSET)
        // TYPE_BLE_HEADSET, 26, from Android 12: a value, so harmless before it.
        private val BLUETOOTH = setOf(AudioDeviceInfo.TYPE_BLUETOOTH_SCO, 26)

        /** Whether the microphone is allowed. */
        fun microphone(context: Context): Boolean =
            ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

        /** Whether a headset with a microphone is connected (the Sounds card's line). */
        fun headset(context: Context): Boolean {
            val audio = context.getSystemService(AudioManager::class.java)
            return audio.getDevices(AudioManager.GET_DEVICES_INPUTS).any { it.type in WIRED || it.type in BLUETOOTH }
        }

        /**
         * Whether the offline English pack is installed, to [done] on the main thread: Android 13 and
         * later say ([SpeechRecognizer.checkRecognitionSupport]); before, [Pack.UNKNOWN].
         */
        fun checkPack(context: Context, done: (Pack) -> Unit) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                done(if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && SpeechRecognizer.isOnDeviceRecognitionAvailable(context)) Pack.UNKNOWN else Pack.MISSING)
                return
            }
            check33(context.applicationContext, done)
        }

        @RequiresApi(Build.VERSION_CODES.TIRAMISU)
        private fun check33(app: Context, done: (Pack) -> Unit) {
            val main = Handler(Looper.getMainLooper())
            if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(app)) return done(Pack.MISSING)
            val r = runCatching { SpeechRecognizer.createOnDeviceSpeechRecognizer(app) }.getOrNull() ?: return done(Pack.MISSING)
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE, LANGUAGE)
            runCatching {
                r.checkRecognitionSupport(intent, ContextCompat.getMainExecutor(app), object : RecognitionSupportCallback {
                    override fun onSupportResult(support: RecognitionSupport) {
                        r.destroy()
                        val english = support.installedOnDeviceLanguages.any { it.startsWith("en") }
                        main.post { done(if (english) Pack.INSTALLED else Pack.MISSING) }
                    }

                    override fun onError(error: Int) {
                        r.destroy()
                        main.post { done(Pack.UNKNOWN) }
                    }
                })
            }.onFailure {
                r.destroy()
                done(Pack.UNKNOWN)
            }
        }

        /**
         * Asks Android to download the offline English pack (Android 13 and later; about 40 MB, from
         * Google, as any of Android's language packs); false where it cannot.
         */
        fun downloadPack(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
            return download33(context.applicationContext)
        }

        @RequiresApi(Build.VERSION_CODES.TIRAMISU)
        private fun download33(app: Context): Boolean {
            val r = runCatching { SpeechRecognizer.createOnDeviceSpeechRecognizer(app) }.getOrNull() ?: return false
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE, LANGUAGE)
            val ok = runCatching { r.triggerModelDownload(intent) }.isSuccess
            r.destroy()
            return ok
        }
    }
}
