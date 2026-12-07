package io.github.wkusnierczyk.ferrata.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import io.github.wkusnierczyk.ferrata.CueStyle
import io.github.wkusnierczyk.ferrata.SettingsState
import io.github.wkusnierczyk.ferrata.protocol.Moment
import java.util.Locale

/**
 * Plays a cue on the phone: its words through Android's text to speech with an offline English
 * voice (Voice), or its tone (Sounds), on the stream and at the share of its volume the settings
 * say. Each cue takes the audio focus for itself, letting music duck under it, and gives it back
 * when it has sounded. Voice falls back to the tone whenever speaking fails: no offline English
 * voice, the engine refusing the text, or an error while speaking. A cue that comes while the
 * engine is still starting waits for it, at most [INIT_WAIT_MS], then plays as a tone.
 *
 * Called on the main thread; the engine's callbacks are brought back to it.
 */
class CuePlayer(context: Context) {
    private val app = context.applicationContext
    private val audio = app.getSystemService(AudioManager::class.java)
    private val main = Handler(Looper.getMainLooper())

    private var tts: TextToSpeech? = null
    private var engine = Engine.STARTING
    private var utterances = 0

    /** The cues being spoken, by utterance id: what to do once each has sounded, or has failed. */
    private val speaking = mutableMapOf<String, Speaking>()

    /** Cues that came while the engine was starting, played once it is ready or after the wait. */
    private val waiting = mutableListOf<() -> Unit>()

    private enum class Engine { STARTING, READY, UNAVAILABLE }

    private class Speaking(val focus: AudioFocusRequest, val onSounded: () -> Unit, val onFailed: () -> Unit)

    init {
        startEngine()
    }

    private fun startEngine() {
        engine = Engine.STARTING
        lateinit var created: TextToSpeech
        created = TextToSpeech(app) { status ->
            main.post {
                if (tts !== created) return@post
                engine = if (status == TextToSpeech.SUCCESS && configureVoice()) Engine.READY else Engine.UNAVAILABLE
                if (engine != Engine.READY) Log.w(TAG, "No offline English voice: cues play as tones")
                flushWaiting()
            }
        }
        created.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) = Unit
            override fun onDone(utteranceId: String?) = finish(utteranceId, failed = false)
            override fun onStop(utteranceId: String?, interrupted: Boolean) = finish(utteranceId, failed = false)

            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) = onError(utteranceId, TextToSpeech.ERROR)

            override fun onError(utteranceId: String?, errorCode: Int) {
                // The engine itself failed: start it again for the next cue.
                if (errorCode == TextToSpeech.ERROR_SERVICE) main.post { restartEngine() }
                finish(utteranceId, failed = true)
            }
        })
        tts = created
        // Not ready in time: the waiting cues play as tones; a later start still makes it READY.
        main.postDelayed({
            if (tts === created && engine == Engine.STARTING) {
                engine = Engine.UNAVAILABLE
                flushWaiting()
            }
        }, INIT_WAIT_MS)
    }

    private fun restartEngine() {
        if (engine == Engine.STARTING || tts == null) return
        tts?.shutdown()
        startEngine()
    }

    private fun flushWaiting() {
        val queued = waiting.toList()
        waiting.clear()
        queued.forEach { it() }
    }

    private fun finish(utteranceId: String?, failed: Boolean) {
        main.post {
            val cue = speaking.remove(utteranceId ?: return@post) ?: return@post
            if (failed) cue.onFailed() else cue.onSounded()
        }
    }

    /** Picks an English voice that needs no network: the phone may have none in the mountains. */
    private fun configureVoice(): Boolean {
        val engine = tts ?: return false
        val voices = runCatching { engine.voices.orEmpty().toList() }.getOrDefault(emptyList())
        val pick = VoicePick.best(
            voices.map {
                VoicePick.Candidate(
                    locale = it.locale,
                    needsNetwork = it.isNetworkConnectionRequired,
                    notInstalled = it.features.orEmpty().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED),
                )
            },
            Locale.getDefault(),
        )
        if (pick != null) return engine.setVoice(voices[pick]) == TextToSpeech.SUCCESS
        val result = engine.setLanguage(Locale.US)
        return result != TextToSpeech.LANG_MISSING_DATA && result != TextToSpeech.LANG_NOT_SUPPORTED
    }

    /** Plays [moment] as [settings] say. [done] runs on the main thread once it has sounded. */
    fun play(moment: Moment, settings: SettingsState, done: () -> Unit = {}) {
        if (settings.style == CueStyle.VOICE && engine == Engine.STARTING) {
            waiting += { play(moment, settings, done) }
            return
        }
        val attributes = AudioAttributes.Builder()
            .setUsage(settings.stream.usage)
            .setContentType(
                if (settings.style == CueStyle.VOICE) AudioAttributes.CONTENT_TYPE_SPEECH
                else AudioAttributes.CONTENT_TYPE_SONIFICATION,
            )
            .build()
        val volume = settings.volume / 100f
        // This cue's own focus, given back when it has sounded, whatever other cues do meanwhile.
        val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes)
            .build()
        audio.requestAudioFocus(focus)
        val release = {
            audio.abandonAudioFocusRequest(focus)
            done()
        }
        val tone = { playTone(moment.tone, attributes, volume, release) }
        if (settings.style == CueStyle.VOICE && engine == Engine.READY) speak(moment, attributes, volume, focus, release, tone)
        else tone()
    }

    private fun speak(
        moment: Moment,
        attributes: AudioAttributes,
        volume: Float,
        focus: AudioFocusRequest,
        release: () -> Unit,
        fallback: () -> Unit,
    ) {
        val engine = tts ?: return fallback()
        val id = "${moment.id}-${++utterances}"
        speaking[id] = Speaking(focus, onSounded = release, onFailed = fallback)
        engine.setAudioAttributes(attributes)
        val params = Bundle().apply { putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume) }
        if (engine.speak(moment.words, TextToSpeech.QUEUE_ADD, params, id) != TextToSpeech.SUCCESS) {
            speaking.remove(id)
            fallback()
        }
    }

    private fun playTone(tone: Tone, attributes: AudioAttributes, volume: Float, release: () -> Unit) {
        val pcm = ToneSynth.render(tone.phoneNotes)
        val track = runCatching {
            AudioTrack.Builder()
                .setAudioAttributes(attributes)
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(ToneSynth.SAMPLE_RATE)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setTransferMode(AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(pcm.size * 2)
                .build()
        }.getOrElse {
            Log.w(TAG, "No audio track for the tone", it)
            return release()
        }
        track.write(pcm, 0, pcm.size)
        track.setVolume(volume)
        track.play()
        main.postDelayed({
            track.release()
            release()
        }, tone.durationMs + TAIL_MS)
    }

    /** Stops speaking and gives back the focus of the cues cut short; their done callbacks do not run. */
    fun shutdown() {
        val pending = speaking.values.toList()
        speaking.clear()
        waiting.clear()
        tts?.shutdown()
        tts = null
        engine = Engine.UNAVAILABLE
        pending.forEach { audio.abandonAudioFocusRequest(it.focus) }
    }

    private companion object {
        const val TAG = "FerrataCue"
        const val TAIL_MS = 150L
        const val INIT_WAIT_MS = 2_000L
    }
}

/** Which voice speaks: English, offline and installed; the phone's own English, else US, else UK. */
object VoicePick {
    data class Candidate(val locale: Locale, val needsNetwork: Boolean, val notInstalled: Boolean)

    /** The index of the best candidate, or null when none will do. */
    fun best(candidates: List<Candidate>, default: Locale): Int? {
        fun rank(locale: Locale): Int = when {
            default.language == "en" && locale == default -> 0
            locale.country == "US" -> 1
            locale.country == "GB" -> 2
            else -> 3
        }
        return candidates.withIndex()
            .filter { (_, c) -> c.locale.language == "en" && !c.needsNetwork && !c.notInstalled }
            .minByOrNull { (_, c) -> rank(c.locale) }
            ?.index
    }
}
