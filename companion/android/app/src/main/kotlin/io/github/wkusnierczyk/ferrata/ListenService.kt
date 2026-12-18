package io.github.wkusnierczyk.ferrata

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import io.github.wkusnierczyk.ferrata.audio.CuePlayer
import io.github.wkusnierczyk.ferrata.audio.VoiceOwner
import io.github.wkusnierczyk.ferrata.partner.PartnerLink
import io.github.wkusnierczyk.ferrata.partner.Phase
import io.github.wkusnierczyk.ferrata.protocol.Ahead
import io.github.wkusnierczyk.ferrata.protocol.Moment
import io.github.wkusnierczyk.ferrata.voice.Gemma
import io.github.wkusnierczyk.ferrata.voice.ListenEvents
import io.github.wkusnierczyk.ferrata.voice.Listener
import io.github.wkusnierczyk.ferrata.voice.Recognizer
import io.github.wkusnierczyk.ferrata.voice.Understanding
import io.github.wkusnierczyk.ferrata.voice.VoiceCheck
import io.github.wkusnierczyk.ferrata.voice.VoiceSession
import io.github.wkusnierczyk.ferrata.watch.WatchLink

/**
 * Listening during a climb (80.3, manual): a foreground service of type `connectedDevice`, started
 * by the Listen button, so the watch's cues sound with the screen off and the app may take the
 * audio focus from the background (Android 15 and later). Its notification holds Stop and a test.
 * It stops itself once the climb is saved or discarded. With Ask by voice on and the microphone
 * allowed (#232), of type `microphone` too, so the recognizer may hear with the screen off: Android
 * lets an app use the microphone from the background only from a foreground service of that type,
 * started while the app was on the screen (the Listen button, or the switch while listening). Page
 * 34's partner (#82) is linked only while it listens, and its notification then says with whom; the
 * link ends when listening stops.
 */
class ListenService : Service() {
    private lateinit var player: CuePlayer
    private val settings get() = FerrataApplication.settings

    override fun onCreate() {
        super.onCreate()
        player = CuePlayer(this, VoiceOwner.LISTEN)
        val recognizer = Recognizer(this)
        voice = VoiceSession(
            ready = { VoiceCheck.state.value.ready },
            // The model, when in use (#308), loads at the first Speak, while the phone listens, so it is
            // ready for the words, and stays loaded until listening stops.
            listener = object : Listener by recognizer {
                override fun start(events: ListenEvents) {
                    Gemma.warm(this@ListenService)
                    recognizer.start(events)
                }
            },
            say = ::sayAnswer,
            setAhead = { on ->
                FerrataApplication.settings.update { it.copy(sayAhead = on) }
                WatchLink.helloChanged()
            },
            record = WatchLink::recordAsk,
            // The fixed phrases, then the model for the words they miss, when it is in use (#308).
            // A reply that comes once the model is turned off or removed is dropped (Codex on PR #319).
            understand = { text, done ->
                val token = Gemma.token()
                Understanding.understand(text, Gemma.classifier(this), { Gemma.stillInUse(token) }, done)
            },
        )
    }

    private lateinit var voice: VoiceSession

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stop()
                return START_NOT_STICKY
            }
            ACTION_TEST -> {
                if (!WatchLink.state.value.listening) return START_NOT_STICKY.also { stopSelf() }
                play(Moment.HEAD_OFFER, quiet = false, afterWatchTone = false)
                return START_NOT_STICKY
            }
        }
        foreground()
        if (intent?.action == ACTION_REFRESH) {
            // Ask by voice turned off while the phone listens for a question: it stops (Codex on #306).
            voice.recheck()
            return START_NOT_STICKY
        }
        VoiceCheck.refresh(this)
        WatchLink.start(this)
        WatchLink.voice = voice
        WatchLink.cueHandler = { cue, id -> play(cue.moment, cue.quiet, id = id, joined = cue.joined) }
        WatchLink.aheadHandler = { items, id -> say(items, id) }
        WatchLink.setListening(true)
        PartnerLink.changed = ::renotify
        return START_NOT_STICKY
    }

    /** The notification again: its line says whom the climber shares with (#82), or not. */
    private fun renotify() {
        if (!WatchLink.state.value.listening) return
        getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification())
    }

    /**
     * In the foreground, of type `connectedDevice`, and `microphone` while Ask by voice may listen
     * (#232): its switch on and the microphone allowed. Again when the switch changes while listening
     * ([refresh]); should Android refuse the microphone's type, without it.
     */
    private fun foreground() {
        val device = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE else 0
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && settings.value.askByVoice && Recognizer.microphone(this)) {
            val both = device or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            if (runCatching { ServiceCompat.startForeground(this, NOTIFICATION_ID, notification(), both) }.isSuccess) return
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification(), device)
    }

    /**
     * Says an answer the watch worked out, or what voice mode has to say (#232), in words, as a
     * spoken cue is said, as Play cues on this phone and the volume allow.
     */
    private fun sayAnswer(words: String) {
        val now = settings.value
        if (CueAction.of(false, now.playOnPhone, now.volume) == CueAction.PLAY) player.say(words, now)
    }

    /**
     * Plays a cue the watch sent ([CueAction]; one [joined] by a spoken cue in Sounds is left to its
     * words, [CueAction.IN_WORDS]); returns what it did, for the last-cue card, or null
     * for a quiet one, not shown. The climb's end stops listening, played or not. The notification's
     * test ([afterWatchTone] false) sounds at once: no watch tone comes before it, and its outcome is
     * not recorded ([id] null), so nothing on the card is revised for it.
     */
    private fun play(
        moment: Moment,
        quiet: Boolean,
        afterWatchTone: Boolean = true,
        id: Long? = null,
        joined: Boolean = false,
    ): String? {
        val now = settings.value
        val inWords = CueAction.inWords(joined, now.sayAhead, now.style)
        val action = CueAction.of(quiet, now.playOnPhone, now.volume, inWords)
        val outcome = if (action == CueAction.PLAY) {
            val line = PlayedLine({ playedOutcome(it, now.stream, now.volume) }) { from, to ->
                if (id != null) WatchLink.reviseLastCue(id, from, to)
            }
            player.play(moment, now, afterWatchTone, played = line::played) { if (moment.endsClimb) stop() }
            line.first(player.styleNow(now.style))
        } else {
            if (action == CueAction.IN_WORDS) player.withhold(moment)
            action.outcome
        }
        if (action.stopsNow(moment)) stop()
        return outcome
    }

    /**
     * Says a spoken cue the watch sent (#231): in words whichever style, as Say what's ahead, Play cues
     * on this phone and the volume allow ([CueAction.ahead]); returns what it did, for the last-cue
     * card, or null while Say what's ahead is off.
     */
    private fun say(items: List<Ahead>, id: Long): String? {
        val now = settings.value
        val action = CueAction.ahead(now.sayAhead, now.playOnPhone, now.volume)
        if (action != CueAction.PLAY) return action.outcome
        val line = PlayedLine({ playedOutcome(it, now.stream, now.volume) }) { from, to -> WatchLink.reviseLastCue(id, from, to) }
        player.say(Ahead.words(items), now, played = line::played)
        return line.first(player.styleNow(CueStyle.VOICE))
    }

    private fun stop() {
        endListening()
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    /** Says bye to the watches (the phone sign dims, cues stop), then stops listening. Once. */
    private fun endListening() {
        // The partner's link is the climb's (#82): it ends with listening, the partner told.
        PartnerLink.changed = null
        PartnerLink.stop()
        if (WatchLink.state.value.listening) WatchLink.sayBye()
        WatchLink.setListening(false)
        WatchLink.cueHandler = null
        WatchLink.aheadHandler = null
        if (WatchLink.voice === voice) WatchLink.voice = null
        voice.cancel()
    }

    override fun onDestroy() {
        endListening()
        // The model's memory is the climb's only (#308).
        Gemma.release()
        player.shutdown()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    /** "Sharing with Anna" while a partner is linked (#82, the mock's step 5); null when none is. */
    private fun sharing(): String? {
        val s = PartnerLink.state.value
        val name = s.mate?.name ?: return null
        return if (s.phase == Phase.LINKED || s.phase == Phase.LOST) getString(R.string.notification_sharing, name) else null
    }

    private fun notification(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, getString(R.string.channel_listening), NotificationManager.IMPORTANCE_LOW).apply {
                description = getString(R.string.channel_listening_description)
                setSound(null, null)
            },
        )
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getService(
            this, 1, Intent(this, ListenService::class.java).setAction(ACTION_STOP), PendingIntent.FLAG_IMMUTABLE,
        )
        val test = PendingIntent.getService(
            this, 2, Intent(this, ListenService::class.java).setAction(ACTION_TEST), PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(getString(R.string.notification_title))
            .setContentText(sharing() ?: getString(R.string.notification_text))
            .setContentIntent(open)
            .setOngoing(true)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .addAction(0, getString(R.string.test_sound), test)
            .addAction(0, getString(R.string.stop), stop)
            .build()
    }

    companion object {
        private const val CHANNEL = "listening"
        private const val NOTIFICATION_ID = 1
        private const val ACTION_STOP = "io.github.wkusnierczyk.ferrata.STOP"
        private const val ACTION_TEST = "io.github.wkusnierczyk.ferrata.TEST"
        private const val ACTION_REFRESH = "io.github.wkusnierczyk.ferrata.REFRESH"

        /** Starts listening: from the app, on screen, as Android 12 and later require. */
        fun start(context: Context) =
            ContextCompat.startForegroundService(context, Intent(context, ListenService::class.java))

        /**
         * Ask by voice changed while listening (#232): the service's types again, the microphone's with
         * it or without, from the app on the screen. Nothing while not listening.
         */
        fun refresh(context: Context) {
            if (!WatchLink.state.value.listening) return
            context.startService(Intent(context, ListenService::class.java).setAction(ACTION_REFRESH))
        }

        fun stop(context: Context) {
            context.startService(Intent(context, ListenService::class.java).setAction(ACTION_STOP))
        }
    }
}
