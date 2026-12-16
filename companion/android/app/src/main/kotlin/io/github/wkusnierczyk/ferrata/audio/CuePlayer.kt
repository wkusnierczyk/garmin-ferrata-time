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
import android.os.PowerManager
import android.os.SystemClock
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import io.github.wkusnierczyk.ferrata.CueStyle
import io.github.wkusnierczyk.ferrata.SettingsState
import io.github.wkusnierczyk.ferrata.Stream
import io.github.wkusnierczyk.ferrata.protocol.Moment
import java.util.Locale

/**
 * Plays a cue on the phone: its words through Android's text to speech with an offline English
 * voice (Voice), or its tone (Sounds), on the stream and at the share of its volume the settings
 * say. The cues take the audio focus while any of them sounds, letting music duck under them, and
 * give it back when the last has sounded ([FocusCount]). A cue for a moment the watch plays a tone
 * for sounds after that tone ([AfterTone], #245), the cues in the order they came; the focus is
 * held through the wait. Voice falls back to the tone whenever speaking fails: no offline English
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
    private val speaking = Utterances(now = { SystemClock.elapsedRealtime() })

    /** Cues that came while the engine was starting, played once it is ready or after the wait. */
    private val waiting = mutableListOf<() -> Unit>()

    private enum class Engine { STARTING, READY, UNAVAILABLE }

    /** One focus request, with a listener of its own: Android keys the focus by the listener. */
    private val focusListener = AudioManager.OnAudioFocusChangeListener { }
    private var focusRequest: AudioFocusRequest? = null
    private val focus = FocusCount(
        acquire = { focusRequest?.let { audio.requestAudioFocus(it) } },
        abandon = { focusRequest?.let { audio.abandonAudioFocusRequest(it) } },
    )

    /**
     * Keeps the processor awake while a cue waits for the watch's tone, so a phone with its screen
     * off does not sleep through the wait; at most [AWAKE_MS], should the release never come.
     */
    private val wakeLock = app.getSystemService(PowerManager::class.java)
        .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "ferrata:after-tone")
        .apply { setReferenceCounted(false) }

    /** The token of the waits' timers on [main], so [shutdown] removes them. */
    private val waits = Any()

    /** The token of the words' watchdogs on [main] ([Utterances.watchdogIn]), so [shutdown] removes them. */
    private val watchdogs = Any()

    /** Holds each cue back until the watch's own tone has sounded. */
    private val afterTone = AfterTone(
        now = { SystemClock.uptimeMillis() },
        later = { ms, run -> main.postAtTime(run, waits, SystemClock.uptimeMillis() + ms) },
        cancel = { main.removeCallbacksAndMessages(waits) },
        awake = { on -> if (on) wakeLock.acquire(AWAKE_MS) else if (wakeLock.isHeld) wakeLock.release() },
    )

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
                finish(utteranceId, failed = true)
                // The engine itself failed: start it again for the next cue, once this cue has fallen
                // back to its tone. A late error from an engine already replaced restarts nothing.
                if (errorCode == TextToSpeech.ERROR_SERVICE) restartLater(created)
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

    /** Restarts [failed] on the main thread, unless it has been replaced since. */
    private fun restartLater(failed: TextToSpeech) {
        main.post { if (tts === failed) restartEngine() }
    }

    /**
     * Starts a fresh engine. The old engine's words end with it and call back no more: each plays its
     * tone instead, then gives back its focus (#248). Once, then not again until a word has sounded
     * ([Utterances.takeRestart]), so an engine that keeps failing is not restarted in a loop.
     */
    private fun restartEngine() {
        if (engine == Engine.STARTING || tts == null || !speaking.takeRestart()) return
        tts?.shutdown()
        startEngine()
        speaking.failAll()
    }

    private fun flushWaiting() {
        val queued = waiting.toList()
        waiting.clear()
        queued.forEach { it() }
    }

    private fun finish(utteranceId: String?, failed: Boolean) {
        main.post { speaking.finish(utteranceId ?: return@post, failed) }
    }

    /**
     * Picks an English voice that is installed and needs no network: the phone may have none in the
     * mountains, and the words go to no server. With none, Voice is unavailable and each cue plays its
     * tone; the engine's own default for a language is never used, as it may synthesise over the network.
     */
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
        ) ?: return false
        return engine.setVoice(voices[pick]) == TextToSpeech.SUCCESS
    }

    /**
     * Plays [moment] as [settings] say, after the watch's tone if it has one ([AfterTone]); a test
     * ([afterWatchTone] false) has no watch tone to wait for. [done] runs on the main thread once it
     * has sounded, unless [shutdown] came first. The focus is taken now, so it covers the wait.
     */
    fun play(moment: Moment, settings: SettingsState, afterWatchTone: Boolean = true, done: () -> Unit = {}) {
        val attributes = cueAttributes(settings.stream, settings.style)
        val volume = settings.volume / 100f
        // The first cue of a run takes the focus with its own stream's attributes.
        if (focus.held == 0) {
            focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(attributes)
                .setOnAudioFocusChangeListener(focusListener, main)
                .build()
        }
        val release = focus.hold(then = done)::release
        val wait = if (afterWatchTone) AfterTone.waitMs(moment) else 0L
        afterTone.add(wait) { sound(moment, settings.style, attributes, volume, release) }
    }

    /** Speaks or plays the cue now; Voice waits for an engine still starting, the cues in order. */
    private fun sound(moment: Moment, style: CueStyle, attributes: AudioAttributes, volume: Float, release: () -> Unit) {
        if (style == CueStyle.VOICE && engine == Engine.STARTING) {
            waiting += { sound(moment, style, attributes, volume, release) }
            return
        }
        val tone = { playTone(moment.tone, attributes, volume, release) }
        if (style == CueStyle.VOICE && engine == Engine.READY) speak(moment, attributes, volume, release, tone)
        else tone()
    }

    private fun speak(
        moment: Moment,
        attributes: AudioAttributes,
        volume: Float,
        release: () -> Unit,
        fallback: () -> Unit,
    ) {
        val engine = tts ?: return fallback()
        val id = "${moment.id}-${++utterances}"
        speaking.add(id, onSounded = release, onFailed = fallback)
        engine.setAudioAttributes(attributes)
        val params = Bundle().apply { putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume) }
        if (engine.speak(moment.words, TextToSpeech.QUEUE_ADD, params, id) != TextToSpeech.SUCCESS) {
            speaking.remove(id)
            fallback()
            // The engine may have died without a word (its process killed): start it again.
            restartLater(engine)
            return
        }
        // Should the engine die or hang without calling back, the word still fails in time, gives back
        // its focus and restarts the engine; a watchdog for a word already finished does nothing.
        val due = SystemClock.uptimeMillis() + speaking.watchdogIn(moment.words)
        main.postAtTime({ if (speaking.finish(id, failed = true)) restartLater(engine) }, watchdogs, due)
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

    /**
     * Stops speaking, drops the cues still waiting (and lets the processor sleep), and gives back the focus of the cues cut short;
     * their done callbacks do not run.
     */
    fun shutdown() {
        afterTone.clear()
        main.removeCallbacksAndMessages(watchdogs)
        speaking.clear()
        waiting.clear()
        tts?.shutdown()
        tts = null
        engine = Engine.UNAVAILABLE
        focus.releaseAll()
    }

    private companion object {
        const val TAG = "FerrataCue"
        const val TAIL_MS = 150L
        const val INIT_WAIT_MS = 2_000L
        const val AWAKE_MS = 1_500L
    }
}

/**
 * Which voice speaks: English, offline and installed; the phone's own English, else US, else UK. None
 * (null) leaves Voice unavailable: the cues play as tones.
 */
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

/**
 * The attributes a cue plays with: the chosen stream's usage, and speech or a tone. The Sounds card
 * asks Android where they route (#249).
 */
fun cueAttributes(stream: Stream, style: CueStyle): AudioAttributes = AudioAttributes.Builder()
    .setUsage(stream.usage)
    .setContentType(
        if (style == CueStyle.VOICE) AudioAttributes.CONTENT_TYPE_SPEECH
        else AudioAttributes.CONTENT_TYPE_SONIFICATION,
    )
    .build()
