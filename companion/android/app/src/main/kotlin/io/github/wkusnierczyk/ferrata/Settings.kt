package io.github.wkusnierczyk.ferrata

import android.content.Context
import android.media.AudioAttributes
import androidx.core.content.edit
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/** The stream the cues play on (80.2): the alarm by default, media and notification offered. */
enum class Stream(val usage: Int, val label: String) {
    ALARM(AudioAttributes.USAGE_ALARM, "Alarm"),
    MEDIA(AudioAttributes.USAGE_MEDIA, "Media"),
    NOTIFICATION(AudioAttributes.USAGE_NOTIFICATION_EVENT, "Notification"),
}

/** How the phone gives a cue (owner, 2026-12-07): spoken words, the default, or tones. */
enum class CueStyle(val label: String) { VOICE("Voice"), SOUNDS("Sounds") }

/** The app's own settings, kept in its preferences. None is on the watch: they are the phone's. */
data class SettingsState(
    /** 80.1 A: the phone app's own switch, apart from the watch's Sounds (#122). */
    val playOnPhone: Boolean = true,
    val stream: Stream = Stream.ALARM,
    /** A share of the stream's volume, 0 to 100. */
    val volume: Int = 80,
    val style: CueStyle = CueStyle.VOICE,
    /**
     * 231.3 A: Say what's ahead, the spoken cues (#231), off by default. The phone's hello asks the
     * watch for them while it is on; they are spoken in Sounds too.
     */
    val sayAhead: Boolean = false,
    /**
     * 232.7 A: Ask by voice (#232), off by default: Speak on the watch's Ask list, the phone listening
     * with its on-device recognizer. Turning it on asks for the microphone.
     */
    val askByVoice: Boolean = false,
    /**
     * #308: Ask by voice understands more ways of asking with the model the climber imported, off until
     * they turn it on (the owner, 2026-12-18); shown only while a model is installed.
     */
    val useModel: Boolean = false,
    /** The first-run checklist has been passed once. */
    val setupDone: Boolean = false,
    /**
     * #82: the name a partner sees, on their phone only (82.4 A: their watch shows "partner"), asked at
     * the first Find a partner; empty until then.
     */
    val partnerName: String = "",
)

class Settings(context: Context) {
    private val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    private val state = MutableStateFlow(load())
    val flow: StateFlow<SettingsState> = state.asStateFlow()
    val value: SettingsState get() = state.value

    private fun load() = SettingsState(
        playOnPhone = prefs.getBoolean(PLAY, true),
        stream = enumOr(prefs.getString(STREAM, null), Stream.ALARM),
        volume = prefs.getInt(VOLUME, 80).coerceIn(0, 100),
        style = enumOr(prefs.getString(STYLE, null), CueStyle.VOICE),
        sayAhead = prefs.getBoolean(AHEAD, false),
        askByVoice = prefs.getBoolean(ASK, false),
        useModel = prefs.getBoolean(MODEL, false),
        setupDone = prefs.getBoolean(SETUP, false),
        partnerName = prefs.getString(PARTNER_NAME, null).orEmpty(),
    )

    fun update(change: (SettingsState) -> SettingsState) {
        val new = change(state.value)
        prefs.edit {
            putBoolean(PLAY, new.playOnPhone)
            putString(STREAM, new.stream.name)
            putInt(VOLUME, new.volume)
            putString(STYLE, new.style.name)
            putBoolean(AHEAD, new.sayAhead)
            putBoolean(ASK, new.askByVoice)
            putBoolean(MODEL, new.useModel)
            putBoolean(SETUP, new.setupDone)
            putString(PARTNER_NAME, new.partnerName)
        }
        state.value = new
    }

    private companion object {
        const val PLAY = "play_on_phone"
        const val STREAM = "stream"
        const val VOLUME = "volume"
        const val STYLE = "style"
        const val AHEAD = "say_ahead"
        const val ASK = "ask_by_voice"
        const val MODEL = "use_model"
        const val SETUP = "setup_done"
        const val PARTNER_NAME = "partner_name"

        inline fun <reified E : Enum<E>> enumOr(name: String?, default: E): E =
            enumValues<E>().firstOrNull { it.name == name } ?: default
    }
}
