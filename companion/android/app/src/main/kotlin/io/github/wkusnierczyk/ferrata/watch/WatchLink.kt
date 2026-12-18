package io.github.wkusnierczyk.ferrata.watch

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import com.garmin.android.connectiq.ConnectIQ
import com.garmin.android.connectiq.ConnectIQ.IQApplicationEventListener
import com.garmin.android.connectiq.ConnectIQ.IQApplicationInfoListener
import com.garmin.android.connectiq.ConnectIQ.IQDeviceEventListener
import com.garmin.android.connectiq.ConnectIQ.IQMessageStatus
import com.garmin.android.connectiq.ConnectIQ.IQSdkErrorStatus
import com.garmin.android.connectiq.IQApp
import com.garmin.android.connectiq.IQDevice
import com.garmin.android.connectiq.IQDevice.IQDeviceStatus
import io.github.wkusnierczyk.ferrata.FerrataApplication
import io.github.wkusnierczyk.ferrata.battery.PhoneBattery
import io.github.wkusnierczyk.ferrata.pages.PageRetry
import io.github.wkusnierczyk.ferrata.partner.PartnerLink
import io.github.wkusnierczyk.ferrata.protocol.Ahead
import io.github.wkusnierczyk.ferrata.protocol.Edition
import io.github.wkusnierczyk.ferrata.protocol.FerrataApp
import io.github.wkusnierczyk.ferrata.protocol.Message
import io.github.wkusnierczyk.ferrata.protocol.Messages
import io.github.wkusnierczyk.ferrata.protocol.Moment
import io.github.wkusnierczyk.ferrata.protocol.Outgoing
import io.github.wkusnierczyk.ferrata.protocol.PhoneFeature
import io.github.wkusnierczyk.ferrata.voice.VoiceCheck
import io.github.wkusnierczyk.ferrata.voice.VoiceSession
import io.github.wkusnierczyk.ferrata.voice.Why
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

/** Whether Garmin Connect, through which the app hears the watch, is there to use. */
enum class GarminConnect { CHECKING, READY, RECONNECTING, NOT_INSTALLED, UPGRADE_NEEDED, ERROR }

/** What [WatchLink.start] does, from whether the SDK was started and how that went. Pure, tested. */
enum class StartAction {
    INITIALIZE, REINITIALIZE, REFRESH, WAIT;

    companion object {
        fun of(started: Boolean, state: GarminConnect, force: Boolean): StartAction = when {
            !started -> INITIALIZE
            state == GarminConnect.READY -> REFRESH
            state == GarminConnect.CHECKING -> WAIT
            state == GarminConnect.RECONNECTING -> if (force) REINITIALIZE else WAIT
            else -> REINITIALIZE
        }
    }
}

/** A watch paired in Garmin Connect, as the app sees it. */
data class Watch(
    val id: Long,
    val name: String,
    val connected: Boolean,
    /**
     * Ferrata's apps Garmin Connect says are on the watch: added as it finds each, taken out as it
     * says one is not there while the watch is connected, kept through a refresh until it says
     * otherwise. While the watch is not connected, the set is the last one seen (#314).
     */
    val installedApps: Set<FerrataApp> = emptySet(),
    /** The Ferrata that said hello (or sent a cue) since the watch last connected; null when none runs. */
    val runningApp: FerrataApp? = null,
    /**
     * Garmin Connect's device status says the watch is connected; unlike [connected], a message from
     * the watch does not set it. What [Presence] goes by (#314).
     */
    val linked: Boolean = connected,
    /** The round of questions on which Ferrata the watch has ([Presence.asking]). */
    val round: Int = 0,
    /** The apps Garmin Connect said, in this [round], are on the watch. */
    val confirmed: Set<FerrataApp> = emptySet(),
) {
    /**
     * Which of Ferrata's apps is on the watch: of several, Premium, then the Demo, then Lite
     * ([FerrataApp.shownFirst]); null when none is, or not known yet.
     */
    val ferrata: FerrataApp? get() = FerrataApp.shownFirst(installedApps)

    /** Ferrata on the watch said hello since the watch last connected: it is running. */
    val running: Boolean get() = runningApp != null

    /** The Ferrata the watch stands for: the one running, else the one installed. */
    val app: FerrataApp? get() = runningApp ?: ferrata

    /** Garmin Connect says [app] is on the watch. */
    fun installed(app: FerrataApp): Watch = copy(installedApps = installedApps + app)

    /**
     * Garmin Connect says [app] is not on the watch: removed, the next one ranked is shown. Believed
     * only while the watch is connected: of a watch it cannot reach (its Bluetooth off), Garmin
     * Connect says so of every app (SDK 2.4.0 has no other answer, #314), and the last set seen stays.
     */
    fun notInstalled(app: FerrataApp): Watch = if (connected) copy(installedApps = installedApps - app) else this
}

/**
 * The last cue the watch sent, and what the phone did with it: its [label] (its moment's kind, or AHEAD
 * for a spoken cue, #231) and its [words]; [id] tells this record from another of the same moment
 * ([WatchLink.newCueId]), for [WatchLink.reviseLastCue].
 */
data class LastCue(val label: String, val words: String, val atMillis: Long, val outcome: String, val id: Long = 0) {
    companion object {
        /** A spoken cue's label on the card. */
        const val AHEAD = "AHEAD"

        /** A question asked by voice or by the watch's Ask list (#232): its words, and the answer. */
        const val ASKED = "ASKED"

        fun of(moment: Moment, atMillis: Long, outcome: String, id: Long = 0) =
            LastCue(moment.kind.name, moment.words, atMillis, outcome, id)

        fun of(items: List<Ahead>, atMillis: Long, outcome: String, id: Long = 0) =
            LastCue(AHEAD, Ahead.words(items), atMillis, outcome, id)
    }
}

data class LinkState(
    val garminConnect: GarminConnect = GarminConnect.CHECKING,
    val watches: List<Watch> = emptyList(),
    val listening: Boolean = false,
    val lastCue: LastCue? = null,
    /**
     * The watches whose Ferrata said hello (or sent a cue) and stayed connected, and takes the page
     * list (Premium or the Demo, #296): the list goes there.
     */
    val greeted: Set<Long> = emptySet(),
) {
    /**
     * The edition whose features the screens show (#296): of the Ferrata running on a watch, or, with
     * none running, of the one installed on a connected watch, or, with none, of the one last seen on
     * a watch not connected (#314); of several, Premium's, then the Demo's, then Lite's. Null while no
     * Ferrata is known: every feature then shows as it is.
     */
    val edition: Edition?
        get() = ranked().firstNotNullOfOrNull { tier -> tier.mapNotNull { it.app?.edition }.minByOrNull { it.shownRank } }

    /**
     * The watch the setup checklist names with its Ferrata ([Watch.app]): one whose Ferrata is the
     * [edition] shown, so the checklist and the climb screen agree, running first, then connected,
     * then last seen (#314); null while none is known.
     */
    val ferrataWatch: Watch?
        get() = edition?.let { shown -> ranked().firstNotNullOfOrNull { tier -> tier.firstOrNull { it.app?.edition == shown } } }

    /** The watches running Ferrata, then the connected ones, then the rest: the order Ferrata is known by. */
    private fun ranked(): List<List<Watch>> =
        listOf(watches.filter { it.running }, watches.filter { it.connected }, watches)
}

/**
 * The app's one link to the watch, for the process's life: the Connect IQ Mobile SDK, through
 * Garmin Connect. It listens to every paired watch for Ferrata's messages (all five app ids, #296),
 * tracks which watch is connected and runs which Ferrata, and answers Ferrata's hello while the app
 * listens. Cues go to [cueHandler], and spoken cues (#231) to [aheadHandler], which [ListenService]
 * sets while it runs. The Pages screen's
 * list goes the same way, to the watches whose Ferrata said hello, listening or not ([sendPages]),
 * and so does the phone's battery: in answer to each hello, and while the app listens ([sendBattery]).
 * Every message goes through [Outgoing]: Ferrata (Lite) gets only the handshake (#296).
 *
 * The SDK calls back on the main thread; the state is read from there and from Compose.
 */
object WatchLink {
    private const val TAG = "FerrataLink"

    private val mutable = MutableStateFlow(LinkState())
    val state: StateFlow<LinkState> = mutable.asStateFlow()

    private var connectIQ: ConnectIQ? = null
    private var devices: List<IQDevice> = emptyList()

    /**
     * The Ferrata app that last said hello (or sent a cue) on each watch, to answer when listening
     * starts and to send the pages to. A cue counts: after the app's process was restarted, a watch
     * that got no bye still believes the phone listens, and sends cues but no hello.
     */
    private val greeted = mutableMapOf<Long, IQApp>()

    /** The watches the battery is pushed to: heard from lately, and not said bye ([sendBattery]). */
    private val subscribers = Subscribers()

    private val main by lazy { Handler(Looper.getMainLooper()) }

    private fun greet(device: IQDevice, app: IQApp) {
        greeted[device.deviceIdentifier] = app
        subscribers.heard(device.deviceIdentifier, SystemClock.elapsedRealtime())
        mutable.update { it.copy(greeted = takingPages()) }
        setWatch(device.deviceIdentifier) { Presence.heard(it, FerrataApp.fromId(app.applicationId)) }
    }

    /** The watches greeted whose Ferrata takes the page list (#296: not Lite's). */
    private fun takingPages(): Set<Long> =
        greeted.filterValues { Edition.of(it.applicationId).offers(PhoneFeature.PAGES) }.keys.toSet()

    /**
     * Plays a cue (the watch's message, and the id its last-cue record will carry); set
     * while the app listens. Returns what it did, for the last-cue card, or null for a quiet cue,
     * which the card does not show.
     */
    var cueHandler: ((Message.Cue, Long) -> String?)? = null

    /**
     * Says a spoken cue (#231: its items, and the id its last-cue record will carry); set while the app
     * listens. Returns what it did, for the last-cue card, or null when it is not shown (Say what's
     * ahead off).
     */
    var aheadHandler: ((List<Ahead>, Long) -> String?)? = null

    /** Voice mode (#232): listens and says the watch's answers; set while the app listens. */
    var voice: VoiceSession? = null

    private val cueIds = java.util.concurrent.atomic.AtomicLong()

    /** A new id for a last-cue record: the one [reviseLastCue] matches. */
    fun newCueId(): Long = cueIds.incrementAndGet()

    /**
     * Starts the SDK once, and again after an error; [force] (the setup's check) restarts it while
     * it waits for Garmin Connect to come back too. A restart shuts the old start down first, so
     * its message receiver and its binding to Garmin Connect never stack.
     */
    fun start(context: Context, force: Boolean = false) {
        val ciq = connectIQ
        when (StartAction.of(ciq != null, mutable.value.garminConnect, force)) {
            StartAction.REFRESH -> return refresh()
            StartAction.WAIT -> return
            StartAction.REINITIALIZE -> runCatching { ciq?.shutdown(context.applicationContext) }
            StartAction.INITIALIZE -> Unit
        }
        initialize(context.applicationContext)
    }

    private fun initialize(app: Context) {
        mutable.update { it.copy(garminConnect = GarminConnect.CHECKING) }
        val ciq = ConnectIQ.getInstance(app, ConnectIQ.IQConnectType.WIRELESS)
        connectIQ = ciq
        // The SDK's own "install Garmin Connect" dialog is off: the setup checklist says it instead.
        ciq.initialize(app, false, object : ConnectIQ.ConnectIQListener {
            override fun onSdkReady() {
                mutable.update { it.copy(garminConnect = GarminConnect.READY) }
                refresh()
            }

            // The instance is kept, so the next start shuts it down before initialising again.
            override fun onInitializeError(status: IQSdkErrorStatus) {
                Log.w(TAG, "Connect IQ: $status")
                mutable.update {
                    it.copy(
                        garminConnect = when (status) {
                            IQSdkErrorStatus.GCM_NOT_INSTALLED -> GarminConnect.NOT_INSTALLED
                            IQSdkErrorStatus.GCM_UPGRADE_NEEDED -> GarminConnect.UPGRADE_NEEDED
                            else -> GarminConnect.ERROR
                        },
                    )
                }
            }

            // Garmin Connect went away (an update, a restart): the SDK binds again by itself and
            // calls onSdkReady, so the instance stays and only the state changes.
            override fun onSdkShutDown() {
                mutable.update { it.copy(garminConnect = GarminConnect.RECONNECTING) }
            }
        })
    }

    /** Reads the paired watches again and listens to each. */
    fun refresh() {
        val ciq = connectIQ ?: return
        if (mutable.value.garminConnect != GarminConnect.READY) return
        val known = runCatching { ciq.knownDevices.orEmpty() }.getOrElse {
            Log.w(TAG, "No devices", it)
            emptyList()
        }
        runCatching { ciq.unregisterAllForEvents() }
        devices = known
        val previous = mutable.value.watches.associateBy { it.id }
        mutable.update { state ->
            state.copy(
                watches = known.map { device ->
                    val status = runCatching { ciq.getDeviceStatus(device) }.getOrNull() ?: device.status
                    val old = previous[device.deviceIdentifier]
                    Watch(
                        id = device.deviceIdentifier,
                        name = device.friendlyName ?: "Watch",
                        connected = status == IQDeviceStatus.CONNECTED,
                        installedApps = old?.installedApps.orEmpty(),
                        runningApp = old?.runningApp.takeIf { status == IQDeviceStatus.CONNECTED },
                        round = old?.round ?: 0,
                    )
                },
            )
        }
        known.forEach { device -> listenTo(ciq, device) }
    }

    /**
     * Listens to the watch, and asks which Ferrata it has if it is connected: a watch out of reach is
     * asked when it is back ([deviceListener]). Its first registration calls the device listener at
     * once with its status, which [Presence.status] does not take for a return.
     */
    private fun listenTo(ciq: ConnectIQ, device: IQDevice) {
        runCatching {
            ciq.registerForDeviceEvents(device, deviceListener)
            FerrataApp.entries.forEach { app -> ciq.registerForAppEvents(device, IQApp(app.id), appListener) }
        }.onFailure { Log.w(TAG, "Not listening to ${device.friendlyName}", it) }
        if (watch(device.deviceIdentifier)?.linked == true) askApps(ciq, device)
    }

    /**
     * Asks Garmin Connect which Ferrata, if any, is on the watch (of several, Premium, then the Demo,
     * then Lite), in a new round. A "not installed" counts only as [Presence.notInstalled] says (#314),
     * with the watch's device status as the answer comes: `CONNECTED`, or it counts as not connected.
     */
    private fun askApps(ciq: ConnectIQ, device: IQDevice) {
        val id = device.deviceIdentifier
        val watch = watch(id) ?: return
        val (asking, round) = Presence.asking(watch)
        setWatch(id) { asking }
        FerrataApp.entries.forEach { app ->
            runCatching {
                ciq.getApplicationInfo(app.id, device, object : IQApplicationInfoListener {
                    override fun onApplicationInfoReceived(info: IQApp) =
                        setWatch(id) { Presence.installed(it, app, round) }

                    override fun onApplicationNotInstalled(appId: String) {
                        val live = runCatching { ciq.getDeviceStatus(device) == IQDeviceStatus.CONNECTED }.getOrNull()
                        setWatch(id) { Presence.notInstalled(it, app, round, live) }
                    }
                })
            }
        }
    }

    private val deviceListener = IQDeviceEventListener { device, status ->
        val id = device.deviceIdentifier
        val connected = status == IQDeviceStatus.CONNECTED
        val step = watch(id)?.let { Presence.status(it, connected) }
        step?.let { setWatch(id) { _ -> it.watch } }
        if (!connected) {
            // Out of reach: as its bye, no more battery nor pages, and a question its Ferrata asked
            // is not listened for any longer (the review of PR #317).
            greeted[id]?.let { app -> voice?.cancel(from = owner(device, app)) }
            greeted.remove(id)
            subscribers.gone(id)
        }
        mutable.update { it.copy(greeted = takingPages()) }
        // Back in reach: what is on the watch now, as it may have changed while it was away (#314).
        if (step?.ask == true) connectIQ?.let { askApps(it, device) }
    }

    private val appListener = IQApplicationEventListener { device, app, messages, status ->
        if (status != IQMessageStatus.SUCCESS) {
            Log.w(TAG, "A message from ${device.friendlyName} failed: $status")
            return@IQApplicationEventListener
        }
        messages.orEmpty().forEach { raw -> receive(device, app, Messages.parse(raw)) }
    }

    private fun receive(device: IQDevice, app: IQApp, message: Message) {
        when (message) {
            Message.Hello -> {
                greet(device, app)
                if (mutable.value.listening) send(device, app, hello())
                sendPages(device, app)
                // Made only for an app that takes it: the answer records its send and sets the alarm.
                Edition.of(app.applicationId).only(PhoneFeature.BATTERY) { PhoneBattery.answer() }?.let { send(device, app, it) }
                // A Ferrata opened while a partner is linked (#82) gets the partner's last values at once.
                Edition.of(app.applicationId).only(PhoneFeature.PARTNER) { PartnerLink.forWatch() }?.let { send(device, app, it) }
            }
            // The climber's vertical speed (#82), for the partner's phone: from an app that has page 34.
            is Message.Rates -> {
                greet(device, app)
                if (Edition.of(app.applicationId).offers(PhoneFeature.PARTNER)) PartnerLink.mine(message.current, message.average)
            }
            Message.Bye -> {
                // Ferrata closed: no more battery, nor pages until its next hello, and a question it
                // asked is not listened for any longer (the review of PR #306).
                voice?.cancel(from = owner(device, app))
                greeted.remove(device.deviceIdentifier)
                subscribers.gone(device.deviceIdentifier)
                mutable.update { it.copy(greeted = takingPages()) }
                setWatch(device.deviceIdentifier) { it.copy(runningApp = null) }
            }
            is Message.Cue -> {
                greet(device, app)
                sendPages(device, app)
                val handler = cueHandler
                val id = newCueId()
                val outcome = if (mutable.value.listening && handler != null) {
                    handler(message, id)
                } else if (message.quiet) {
                    null
                } else {
                    "Missed: the app wasn't listening"
                }
                // A quiet cue (#122) is silent by the watch's choice: neither played nor missed.
                if (outcome != null) {
                    mutable.update { it.copy(lastCue = LastCue.of(message.moment, System.currentTimeMillis(), outcome, id)) }
                }
            }
            is Message.Ahead -> {
                greet(device, app)
                sendPages(device, app)
                val handler = aheadHandler
                val id = newCueId()
                val outcome = if (mutable.value.listening && handler != null) {
                    handler(message.items, id)
                } else if (FerrataApplication.settings.value.sayAhead) {
                    "Missed: the app wasn't listening"
                } else {
                    null
                }
                if (outcome != null) {
                    mutable.update { it.copy(lastCue = LastCue.of(message.items, System.currentTimeMillis(), outcome, id)) }
                }
            }
            // Voice mode (#232), Premium's and the Demo's: the phone listens and asks only while it
            // listens itself; otherwise the watch hears that Ask by voice is off.
            is Message.Listen -> {
                greet(device, app)
                val session = voice
                if (mutable.value.listening && session != null && Edition.of(app.applicationId).offers(PhoneFeature.VOICE)) {
                    session.listen(message.id, owner(device, app)) { send(device, app, it) }
                } else {
                    send(device, app, Messages.notHeard(Why.OFF.id, message.id))
                }
            }
            is Message.Cancel -> voice?.cancel(message.id, owner(device, app))
            is Message.Answer -> {
                greet(device, app)
                if (mutable.value.listening && Edition.of(app.applicationId).offers(PhoneFeature.VOICE)) voice?.answer(message.figures)
            }
            is Message.Unknown -> Log.i(TAG, "Ignored a message: ${message.why}")
        }
    }

    /** A watch's app, as voice mode tells who asked (#232): only it can cancel its question. */
    private fun owner(device: IQDevice, app: IQApp): Pair<Long, String> = device.deviceIdentifier to app.applicationId

    /**
     * Listening starts or stops ([ListenService]). The phone answers a hello only while it listens,
     * so the watch sends cues only then (80.1). When listening starts, it answers the watches whose
     * Ferrata said hello before (opened first, then the phone's Listen), as long as they stayed
     * connected; otherwise the phone never sends first.
     */
    fun setListening(listening: Boolean) {
        mutable.update { it.copy(listening = listening) }
        PhoneBattery.setListening(listening)
        if (listening) helloRunning()
    }

    /**
     * Say what's ahead (#231) or Ask by voice (#232) changed, or a partner was linked or let go (#82):
     * while the app listens, the hello goes again to the watches running Ferrata, so they start or stop
     * sending the spoken cues or their rates, or show or hide Speak, at once, not at their next hello.
     */
    fun helloChanged() {
        if (mutable.value.listening) helloRunning()
    }

    /**
     * The phone's hello, asking for the spoken cues while Say what's ahead is on (#231), offering
     * Speak while Ask by voice is on and ready (#232, [VoiceCheck]), and asking for the watch's rates
     * while a partner is linked (#82, [PartnerLink]); Lite's goes without any ([Outgoing]).
     */
    private fun hello() = Messages.hello(
        ahead = FerrataApplication.settings.value.sayAhead,
        ask = VoiceCheck.state.value.ready.offered,
        partner = PartnerLink.linked,
    )

    private fun helloRunning() {
        mutable.value.watches.filter { it.running }.forEach { watch ->
            val device = devices.firstOrNull { it.deviceIdentifier == watch.id } ?: return@forEach
            greeted[watch.id]?.let { app -> send(device, app, hello()) }
        }
    }

    /**
     * Sends the Pages screen's list (#235) if it waits, to every watch whose Ferrata said hello,
     * whether the app listens or not (the watch takes it either way); the first watch to take it ends
     * the wait. With none, it waits for the next hello, and the screen says so. Ferrata (Lite) takes
     * no list ([Outgoing], #296): it is not sent there, and it still waits.
     */
    fun sendPages() {
        greeted.forEach { (id, app) -> devices.firstOrNull { it.deviceIdentifier == id }?.let { sendPages(it, app) } }
    }

    /**
     * Sends the list if it waits; a failed send is tried again after [PageRetry]'s waits, while the
     * watch stays greeted, and after the last, at the next message from the watch.
     */
    private fun sendPages(device: IQDevice, app: IQApp, attempt: Int = 0) {
        val pages = FerrataApplication.pages
        if (!pages.value.pending) return
        val list = pages.value.list
        val id = device.deviceIdentifier
        send(device, app, Messages.pages(list), failed = {
            PageRetry.delay(attempt)?.let { wait ->
                main.postDelayed({
                    val again = devices.firstOrNull { it.deviceIdentifier == id }
                    val to = greeted[id]
                    if (again != null && to != null) sendPages(again, to, attempt + 1)
                }, wait)
            }
        }) { pages.delivered(list) }
    }

    /**
     * Sends the phone's battery ([PhoneBattery], #81) to every watch whose Ferrata is subscribed
     * ([Subscribers]: heard from lately, no bye) and takes it (not Lite, #296); false when there is
     * none. Only while the app listens
     * ([PhoneBattery.setListening]). A failed send is not tried again: the next goes within a quarter
     * of an hour.
     */
    fun sendBattery(message: Map<String, Any>): Boolean {
        var any = false
        val open = subscribers.open(SystemClock.elapsedRealtime())
        greeted.filterKeys { it in open }.forEach { (id, app) ->
            devices.firstOrNull { it.deviceIdentifier == id }?.let {
                if (send(it, app, message)) any = true
            }
        }
        return any
    }

    /**
     * Sends the partner's values, or the link's end (#82, [PartnerLink]), to every watch whose Ferrata
     * said hello and has page 34 (not Lite: [Outgoing]). A failed send is not tried again: the next
     * comes within 30 s, and page 34 compares for 2 minutes after the last.
     */
    fun sendPartner(message: Map<String, Any>) {
        greeted.forEach { (id, app) -> devices.firstOrNull { it.deviceIdentifier == id }?.let { send(it, app, message) } }
    }

    /**
     * Tells the watches whose Ferrata said hello that the phone stops listening, so their phone sign
     * dims and they stop sending cues. Called before listening stops, by Stop or after the climb.
     */
    fun sayBye() {
        greeted.forEach { (id, app) ->
            devices.firstOrNull { it.deviceIdentifier == id }?.let { send(it, app, Messages.bye()) }
        }
    }

    /**
     * Replaces the last-cue card's line [from] with [to] while the card still shows the record [id]
     * with it: the style a cue sounded in, once known ([io.github.wkusnierczyk.ferrata.PlayedLine]).
     */
    fun reviseLastCue(id: Long, from: String, to: String) =
        mutable.update { state ->
            val last = state.lastCue
            if (last != null && last.id == id && last.outcome == from) state.copy(lastCue = last.copy(outcome = to)) else state
        }

    /** Records a cue the app played itself (the test buttons), for the last-cue card. */
    fun recordTest(moment: Moment, outcome: String, id: Long) =
        mutable.update { it.copy(lastCue = LastCue.of(moment, System.currentTimeMillis(), outcome, id)) }

    /** Records a question asked (#232): what asked it ([said]) and the answer's [words], for the card. */
    fun recordAsk(said: String, words: String) =
        mutable.update { it.copy(lastCue = LastCue(LastCue.ASKED, said, System.currentTimeMillis(), words, newCueId())) }

    /** Records a spoken cue the app said itself (Test what's ahead), for the last-cue card. */
    fun recordTest(items: List<Ahead>, outcome: String, id: Long) =
        mutable.update { it.copy(lastCue = LastCue.of(items, System.currentTimeMillis(), outcome, id)) }

    /**
     * Sends [message] as [app]'s edition takes it ([Outgoing]); false, and nothing sent, when it takes
     * no such message. [sent] runs once Garmin Connect says the watch has it, [failed] when it says it
     * has not, or the send could not start.
     */
    private fun send(
        device: IQDevice,
        app: IQApp,
        message: Map<String, Any>,
        failed: () -> Unit = {},
        sent: () -> Unit = {},
    ): Boolean {
        val out = Outgoing.to(Edition.of(app.applicationId), message) ?: return false
        val ciq = connectIQ ?: return true.also { failed() }
        runCatching {
            ciq.sendMessage(device, app, out) { _, _, status ->
                if (status == IQMessageStatus.SUCCESS) {
                    sent()
                } else {
                    Log.w(TAG, "Sending to ${device.friendlyName}: $status")
                    main.post { failed() }
                }
            }
        }.onFailure {
            Log.w(TAG, "Not sent", it)
            failed()
        }
        return true
    }

    /** Opens Ferrata's page in the Connect IQ store, in Garmin Connect. */
    fun openStore(): Boolean = runCatching { connectIQ?.openStore(FerrataApp.FERRATA.id) == true }.getOrDefault(false)

    private fun watch(id: Long): Watch? = mutable.value.watches.firstOrNull { it.id == id }

    private fun setWatch(id: Long, change: (Watch) -> Watch) = mutable.update { state ->
        state.copy(watches = state.watches.map { if (it.id == id) change(it) else it })
    }
}
