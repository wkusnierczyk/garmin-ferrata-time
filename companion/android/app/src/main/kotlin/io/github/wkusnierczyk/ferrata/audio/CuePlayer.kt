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
 * Plays a cue on the phone: its words through Android's text to speech with an offline voice
 * (Voice), or its tone (Sounds), on the stream and at the share of its volume the settings say.
 * Takes the audio focus for the cue only, letting music duck under it. A cue that cannot speak
 * (no offline English voice) plays its tone instead.
 */
class CuePlayer(context: Context) {
    private val app = context.applicationContext
    private val audio = app.getSystemService(AudioManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var focus: AudioFocusRequest? = null

    init {
        tts = TextToSpeech(app) { status ->
            ttsReady = status == TextToSpeech.SUCCESS && configureVoice()
            if (!ttsReady) Log.w(TAG, "No offline English voice: cues play as tones")
        }
    }

    /** Picks an English voice that needs no network: the phone may have none in the mountains. */
    private fun configureVoice(): Boolean {
        val engine = tts ?: return false
        val voice = runCatching {
            engine.voices.orEmpty()
                .filter { it.locale.language == Locale.ENGLISH.language && !it.isNetworkConnectionRequired }
                .minByOrNull { if (it.locale == Locale.getDefault()) 0 else 1 }
        }.getOrNull()
        if (voice != null) return engine.setVoice(voice) == TextToSpeech.SUCCESS
        val result = engine.setLanguage(Locale.ENGLISH)
        return result != TextToSpeech.LANG_MISSING_DATA && result != TextToSpeech.LANG_NOT_SUPPORTED
    }

    /** Plays [moment] as [settings] say. [done] runs on the main thread once it has sounded. */
    fun play(moment: Moment, settings: SettingsState, done: () -> Unit = {}) {
        val attributes = AudioAttributes.Builder()
            .setUsage(settings.stream.usage)
            .setContentType(
                if (settings.style == CueStyle.VOICE) AudioAttributes.CONTENT_TYPE_SPEECH
                else AudioAttributes.CONTENT_TYPE_SONIFICATION,
            )
            .build()
        val volume = settings.volume / 100f
        val release: () -> Unit = {
            abandonFocus()
            main.post(done)
        }
        requestFocus(attributes)
        if (settings.style == CueStyle.VOICE && ttsReady) speak(moment, attributes, volume, release)
        else playTone(moment.tone, attributes, volume, release)
    }

    private fun speak(moment: Moment, attributes: AudioAttributes, volume: Float, release: () -> Unit) {
        val engine = tts ?: return release()
        engine.setAudioAttributes(attributes)
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) = Unit
            override fun onDone(utteranceId: String?) = release()
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) = release()
        })
        val params = Bundle().apply { putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume) }
        if (engine.speak(moment.words, TextToSpeech.QUEUE_ADD, params, moment.id) != TextToSpeech.SUCCESS) {
            release()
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

    private fun requestFocus(attributes: AudioAttributes) {
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes)
            .build()
        focus = request
        audio.requestAudioFocus(request)
    }

    private fun abandonFocus() {
        focus?.let { audio.abandonAudioFocusRequest(it) }
        focus = null
    }

    fun shutdown() {
        abandonFocus()
        tts?.shutdown()
        tts = null
        ttsReady = false
    }

    private companion object {
        const val TAG = "FerrataCue"
        const val TAIL_MS = 150L
    }
}
