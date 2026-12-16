package io.github.wkusnierczyk.ferrata.ui

import android.media.AudioDeviceInfo
import io.github.wkusnierczyk.ferrata.Stream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test

class SoundNotesTest {
    private val quiet = SoundState()
    private val shokz = Headphones("OpenRun Pro")

    @Test
    fun `a phone with nothing on says nothing for alarm and media`() {
        assertEquals(emptyList<String>(), SoundNotes.of(Stream.ALARM, quiet))
        assertEquals(emptyList<String>(), SoundNotes.of(Stream.MEDIA, quiet))
        assertEquals(listOf("Silent mode and Do Not Disturb mute this stream."), SoundNotes.of(Stream.NOTIFICATION, quiet))
    }

    @Test
    fun `do not disturb is named for each stream, and wins over the ringer`() {
        val dnd = SoundState(dnd = true, ringer = Ringer.SILENT)
        assertEquals(listOf("Do Not Disturb is on: alarms still sound, unless its Alarms are blocked."), SoundNotes.of(Stream.ALARM, dnd))
        assertEquals(listOf("Do Not Disturb is on: media sounds only if it allows Media."), SoundNotes.of(Stream.MEDIA, dnd))
        assertEquals(listOf("Do Not Disturb mutes notification sounds: the cues stay silent."), SoundNotes.of(Stream.NOTIFICATION, dnd))
    }

    @Test
    fun `silent and vibrate are named for alarm and notification`() {
        val silent = SoundState(ringer = Ringer.SILENT)
        val vibrate = SoundState(ringer = Ringer.VIBRATE)
        assertEquals(listOf("The phone is on silent: alarms still sound."), SoundNotes.of(Stream.ALARM, silent))
        assertEquals(listOf("On vibrate, notification sounds are muted: the cues stay silent."), SoundNotes.of(Stream.NOTIFICATION, vibrate))
        assertEquals(emptyList<String>(), SoundNotes.of(Stream.MEDIA, silent))
    }

    @Test
    fun `headphones or a named output are noted for every stream, after the other note`() {
        val state = SoundState(dnd = true, headphones = shokz)
        Stream.entries.forEach { stream ->
            val notes = SoundNotes.of(stream, state)
            assertEquals(2, notes.size)
            assertEquals("Playing to OpenRun Pro: the cues play there.", notes.last())
        }
        assertEquals(
            listOf("Headphones connected: the cues play in them."),
            SoundNotes.of(Stream.MEDIA, SoundState(headphones = Headphones(null))),
        )
    }

    @Test
    fun `no note mentions earbuds any more`() {
        listOf(quiet, SoundState(dnd = true), SoundState(ringer = Ringer.SILENT)).forEach { state ->
            Stream.entries.forEach { stream ->
                SoundNotes.of(stream, state).forEach { assertFalse(it, it.contains("arbuds")) }
            }
        }
    }

    @Test
    fun `wired, usb and bluetooth outputs are headphones, the speaker and a call headset not`() {
        assertNull(SoundNotes.headphones(listOf(Output(AudioDeviceInfo.TYPE_BUILTIN_SPEAKER, "Pixel 8"))))
        assertNull(SoundNotes.headphones(listOf(Output(AudioDeviceInfo.TYPE_BLUETOOTH_SCO, "OpenRun Pro"))))
        listOf(
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_USB_HEADSET,
            AudioDeviceInfo.TYPE_USB_DEVICE,
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
            AudioDeviceInfo.TYPE_BLE_HEADSET,
            AudioDeviceInfo.TYPE_BLE_BROADCAST,
            AudioDeviceInfo.TYPE_HEARING_AID,
        ).forEach { type ->
            assertEquals(type.toString(), true, SoundNotes.headphones(listOf(Output(type, null))) != null)
        }
    }

    @Test
    fun `the name is a bluetooth or usb device's, never the jack's, and never blank`() {
        val speaker = Output(AudioDeviceInfo.TYPE_BUILTIN_SPEAKER, "Pixel 8")
        assertEquals(shokz, SoundNotes.headphones(listOf(speaker, Output(AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, "OpenRun Pro"))))
        assertEquals(Headphones("USB-C Buds"), SoundNotes.headphones(listOf(Output(AudioDeviceInfo.TYPE_USB_HEADSET, "USB-C Buds"))))
        assertEquals(Headphones(null), SoundNotes.headphones(listOf(Output(AudioDeviceInfo.TYPE_WIRED_HEADSET, "Pixel 8"))))
        assertEquals(Headphones(null), SoundNotes.headphones(listOf(Output(AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, "  "))))
    }

    @Test
    fun `a usb dongle and an le audio broadcast give their names`() {
        assertEquals(Headphones("USB-C DAC"), SoundNotes.headphones(listOf(Output(AudioDeviceInfo.TYPE_USB_DEVICE, "USB-C DAC"))))
        assertEquals(Headphones("Auracast"), SoundNotes.headphones(listOf(Output(AudioDeviceInfo.TYPE_BLE_BROADCAST, "Auracast"))))
    }

    @Test
    fun `no outputs are no headphones`() {
        assertNull(SoundNotes.headphones(emptyList()))
    }

    @Test
    fun `of two named devices, the first Android lists is named`() {
        val outputs = listOf(
            Output(AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, "OpenRun Pro"),
            Output(AudioDeviceInfo.TYPE_USB_HEADSET, "USB-C Buds"),
        )
        assertEquals(shokz, SoundNotes.headphones(outputs))
    }

    @Test
    fun `a named device is preferred over the jack`() {
        val outputs = listOf(
            Output(AudioDeviceInfo.TYPE_WIRED_HEADPHONES, null),
            Output(AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, "OpenRun Pro"),
        )
        assertEquals(shokz, SoundNotes.headphones(outputs))
    }

    private val speaker = Output(AudioDeviceInfo.TYPE_BUILTIN_SPEAKER, "Pixel 8")
    private val jack = Output(AudioDeviceInfo.TYPE_WIRED_HEADPHONES, null)
    private val bluetooth = Output(AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, "OpenRun Pro")

    @Test
    fun `with a route, only the devices the cues go to count`() {
        assertNull(SoundNotes.playingTo(route = listOf(speaker), connected = listOf(speaker, bluetooth)))
        assertEquals(Headphones(null), SoundNotes.playingTo(route = listOf(jack), connected = listOf(speaker, jack, bluetooth)))
        assertEquals(shokz, SoundNotes.playingTo(route = listOf(bluetooth), connected = listOf(speaker, jack, bluetooth)))
    }

    @Test
    fun `a route to the speaker and headphones both notes the headphones`() {
        assertEquals(shokz, SoundNotes.playingTo(route = listOf(speaker, bluetooth), connected = listOf(speaker, bluetooth)))
    }

    @Test
    fun `without a route, the connected outputs count`() {
        assertEquals(shokz, SoundNotes.playingTo(route = null, connected = listOf(speaker, bluetooth)))
        assertNull(SoundNotes.playingTo(route = null, connected = listOf(speaker)))
        assertNull(SoundNotes.playingTo(route = emptyList(), connected = listOf(bluetooth)))
    }

    @Test
    fun `no voice for Voice is said first`() {
        assertEquals(listOf(SoundNotes.NO_VOICE), SoundNotes.of(Stream.ALARM, quiet, noVoice = true))
        assertEquals(
            listOf(SoundNotes.NO_VOICE, "Silent mode and Do Not Disturb mute this stream."),
            SoundNotes.of(Stream.NOTIFICATION, quiet, noVoice = true),
        )
    }
}
