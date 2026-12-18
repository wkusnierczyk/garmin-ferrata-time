package io.github.wkusnierczyk.ferrata.voice

import android.content.Context
import android.os.Build
import io.github.wkusnierczyk.ferrata.FerrataApplication
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/** Ask by voice as the screens and the watch's hello see it: whether it can listen, and the pack. */
data class VoiceInfo(val ready: VoiceReady = VoiceReady.OFF, val pack: Pack = Pack.UNKNOWN)

/**
 * Whether Ask by voice can listen now (#232, [VoiceReady]), for the process's life: the switch, the
 * Android version, the microphone permission and the offline English pack, looked at again whenever
 * the app comes to the front, the switch changes or listening starts ([refresh]). The watch's hello
 * offers Speak from it ([VoiceReady.offered]); [changed] runs when that changes, so the hello goes
 * again to the watches running Ferrata.
 */
object VoiceCheck {
    private val mutable = MutableStateFlow(VoiceInfo())
    val state: StateFlow<VoiceInfo> = mutable.asStateFlow()

    /** Runs when whether Speak is offered changes ([io.github.wkusnierczyk.ferrata.watch.WatchLink]). */
    var changed: () -> Unit = {}

    /** Looks again; with the switch on, at the offline pack too (the recognizer answers later). */
    fun refresh(context: Context) {
        val app = context.applicationContext
        update(app, mutable.value.pack)
        if (FerrataApplication.settings.value.askByVoice) Recognizer.checkPack(app) { update(app, it) }
    }

    private fun update(context: Context, pack: Pack) {
        val switch = FerrataApplication.settings.value.askByVoice
        val ready = VoiceReady.of(switch, Build.VERSION.SDK_INT, Recognizer.microphone(context), pack)
        val was = mutable.value
        mutable.value = VoiceInfo(ready, pack)
        if (was.ready.offered != ready.offered) changed()
    }
}
