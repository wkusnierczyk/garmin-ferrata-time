package io.github.wkusnierczyk.ferrata.ui

import android.annotation.SuppressLint
import android.media.AudioDeviceInfo
import io.github.wkusnierczyk.ferrata.Stream

/** The phone's ringer, as the Sounds card names it; [label] is null for the normal ringer. */
enum class Ringer(val label: String?) { NORMAL(null), VIBRATE("vibrate"), SILENT("silent") }

/**
 * Headphones, or another Bluetooth or USB output, the phone plays to; [name] is the device's product
 * name when Android gives one.
 */
data class Headphones(val name: String?)

/** One of the phone's audio outputs: its `AudioDeviceInfo` type and product name. */
data class Output(val type: Int, val name: String?)

/** What the Sounds card's notes depend on, held as state and kept current while it is shown (#249). */
data class SoundState(val dnd: Boolean = false, val ringer: Ringer = Ringer.NORMAL, val headphones: Headphones? = null)

/**
 * The Sounds card's notes: what silent mode and Do Not Disturb do to the chosen stream (the
 * mock-up's table), and, for every stream, that connected headphones take the cues (owner,
 * 2026-12-08: the cues play wherever the phone sends its output). Pure, so the JVM tests cover it.
 */
object SoundNotes {
    const val NO_VOICE = "No offline English voice installed: cues play as tones."

    /** [noVoice]: Voice is chosen and no voice can speak it ([io.github.wkusnierczyk.ferrata.audio.Voice]). */
    fun of(stream: Stream, state: SoundState, noVoice: Boolean = false): List<String> {
        val ringer = state.ringer.label
        val note = when (stream) {
            Stream.ALARM -> when {
                state.dnd -> "Do Not Disturb is on: alarms still sound, unless its Alarms are blocked."
                ringer != null -> "The phone is on $ringer: alarms still sound."
                else -> null
            }
            Stream.MEDIA ->
                if (state.dnd) "Do Not Disturb is on: media sounds only if it allows Media." else null
            Stream.NOTIFICATION -> when {
                state.dnd -> "Do Not Disturb mutes notification sounds: the cues stay silent."
                ringer != null -> "On $ringer, notification sounds are muted: the cues stay silent."
                else -> "Silent mode and Do Not Disturb mute this stream."
            }
        }
        // A named Bluetooth or USB output may be a car kit or a speaker as well as headphones, and
        // Android does not say which: it is named neutrally.
        val headphones = state.headphones?.let { h ->
            if (h.name != null) "Playing to ${h.name}: the cues play there."
            else "Headphones connected: the cues play in them."
        }
        val voice = if (noVoice) NO_VOICE else null
        return listOfNotNull(voice, note, headphones)
    }

    // A call headset (Bluetooth SCO) is not here: the cues never go to it outside a call. The
    // newer types are plain numbers on older Android, which then never lists them.
    @SuppressLint("InlinedApi")
    private val wired = setOf(AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES)

    @SuppressLint("InlinedApi")
    private val named = setOf(
        AudioDeviceInfo.TYPE_USB_HEADSET,
        // An output-only USB-C dongle (no microphone), as well as a USB speaker or dock.
        AudioDeviceInfo.TYPE_USB_DEVICE,
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
        AudioDeviceInfo.TYPE_BLE_HEADSET,
        // LE Audio broadcast (Auracast), Android 13 and later.
        AudioDeviceInfo.TYPE_BLE_BROADCAST,
        AudioDeviceInfo.TYPE_HEARING_AID,
    )

    /**
     * The headphones the cues play to: those in the cue's [route] where Android gives it (Android 13
     * and later, `getAudioDevicesForAttributes`), so a connected device the cues do not go to is not
     * named; the [connected] outputs' otherwise.
     */
    fun playingTo(route: List<Output>?, connected: List<Output>): Headphones? = headphones(route ?: connected)

    /**
     * The headphones among the phone's [outputs], or null. A Bluetooth or USB device's name is kept
     * (one with a name is preferred); the jack's is not, as Android gives it the phone's own.
     */
    fun headphones(outputs: List<Output>): Headphones? {
        val found = outputs.filter { it.type in wired || it.type in named }
        if (found.isEmpty()) return null
        val name = found.filter { it.type in named }.firstNotNullOfOrNull { it.name?.trim()?.ifEmpty { null } }
        return Headphones(name)
    }
}
