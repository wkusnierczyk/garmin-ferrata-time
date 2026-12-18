package io.github.wkusnierczyk.ferrata.partner

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.ConnectionsClient
import com.google.android.gms.nearby.connection.ConnectionsStatusCodes
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo
import com.google.android.gms.nearby.connection.DiscoveryOptions
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback
import com.google.android.gms.nearby.connection.Payload as NearbyPayload
import com.google.android.gms.nearby.connection.PayloadCallback
import com.google.android.gms.nearby.connection.PayloadTransferUpdate
import com.google.android.gms.nearby.connection.Strategy
import io.github.wkusnierczyk.ferrata.protocol.Messages
import io.github.wkusnierczyk.ferrata.watch.WatchLink
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

/**
 * A request to link, to accept on both phones once both show the same [digits] (82.2 A): from the phone
 * whose card shows [tag]; [outgoing] when this phone asked.
 */
data class Confirm(val endpoint: String, val tag: String, val digits: String, val outgoing: Boolean, val accepted: Boolean = false)

/**
 * The partner linked: their [name], fixed by their greeting once both accepted (null until it comes),
 * the [endpoint] while in reach, and whether this phone asked for the link ([requester]: out of reach,
 * it is the one that looks for the other, which advertises).
 */
data class Mate(val name: String?, val endpoint: String?, val requester: Boolean)

data class PartnerState(
    val phase: Phase = Phase.OFF,
    /** What this phone shows as to others while looking (its advert, [Advert.Looking]). */
    val tag: String? = null,
    val found: List<Found> = emptyList(),
    /** Looking has stopped (after [PartnerRules.LOOK_MS], or the app left the screen): Look again. */
    val paused: Boolean = false,
    val confirm: Confirm? = null,
    val mate: Mate? = null,
    val heard: Heard? = null,
    /** Why the last step failed, for the card; null when it did not. */
    val problem: String? = null,
)

/**
 * Page 34's partner (#82; the mock-up `mocks/partner`, the owner's picks 82.1 to 82.7 all A; the
 * reviews of PR #321), Premium's: two phones linked with Google's Nearby Connections, phone to phone
 * over Bluetooth and Wi-Fi, with no server, no signal and no internet.
 *
 * - **Looking:** Find a partner advertises a random tag, and no name ([Advert.Looking]), and discovers
 *   at once, for [PartnerRules.LOOK_MS] or until the app leaves the screen, then stops (Look again).
 *   One climber picks the other's tag, both phones show Nearby's four digits, both accept.
 * - **Linked:** each phone sends the other its greeting ([Payload.Hi]: the name, fixed for the link,
 *   and its half of the link's key), then its watch's rates every 30 s ([mine], with a sequence
 *   number), and passes the partner's to its own watch at most every [PartnerRules.WATCH_MS], the
 *   latest kept. Only bytes are taken, only from the partner's endpoint, only while linked.
 * - **Out of reach:** the phone that asked looks for the other, which advertises a MAC under the key
 *   with a fresh salt ([Advert.Back]), in bursts ([PartnerRules.burst]); once connected, each proves it
 *   holds the key ([PartnerAuth]) before any value flows, and a failed attempt is tried again.
 * - **The end:** Stop sharing on either phone, or listening stopping (the climb saved or discarded, or
 *   Stop): the other phone is told ([Payload.End]), both watches get [Messages.partnerGone]. Nothing of
 *   the partner is kept.
 *
 * It runs in the app's process while the listening service keeps it alive, and only while the app
 * listens. The Nearby callbacks and the timers run on the main thread, as the state is read.
 */
object PartnerLink {
    private const val TAG = "FerrataPartner"

    /** Nearby's service id: phones running Ferrata's partner find only each other. */
    private const val SERVICE = "app.ferrata.partner"

    /** One partner (82.7 A): Nearby's point-to-point strategy. */
    private val STRATEGY = Strategy.P2P_POINT_TO_POINT

    /** Out of reach, a request or a connection that fails is tried again after this long. */
    private const val RETRY_MS = 15_000L

    private val mutable = MutableStateFlow(PartnerState())
    val state: StateFlow<PartnerState> = mutable.asStateFlow()

    /** The listening service's notification, which says whom the climber shares with. */
    var changed: (() -> Unit)? = null

    private var client: ConnectionsClient? = null
    private var myName = ""
    private val main by lazy { Handler(Looper.getMainLooper()) }

    // The link's secrets and counters: in memory only, gone when it ends.
    private var myHalf: String? = null
    private var key: ByteArray? = null
    private var seq = 0L

    // Each connection's raw authentication token, for a reconnect's proof; and the connections a
    // Cancel turned down after this phone had accepted, to cut should they connect anyway.
    private val tokens = mutableMapOf<String, ByteArray>()
    private val cancelled = mutableSetOf<String>()

    // Out of reach: when it began, the partner's endpoint found, and the connection being proved.
    private var lostSince = 0L
    private var lostEndpoint: String? = null
    private var proving: String? = null
    private var myNonce: String? = null
    private var theirNonce: String? = null

    // The partner's values for the watch, at most every WATCH_MS.
    private val toWatch = Throttle(PartnerRules.WATCH_MS)
    private var watchPending = false

    /** Every timer carries the generation it was set in, and does nothing once the link has moved on. */
    private var generation = 0

    /** Whether a partner is linked, in reach or not: the phone's hello then asks for the watch's rates. */
    val linked: Boolean get() = mutable.value.phase.let { it == Phase.LINKED || it == Phase.LOST }

    /** Google Play services is on the phone, which Nearby runs in; without it, no partner. */
    fun available(context: Context): Boolean =
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context) == ConnectionResult.SUCCESS

    /** Find a partner, as [name]: only while the app listens, and once, from OFF. */
    fun find(context: Context, name: String) {
        if (mutable.value.phase != Phase.OFF || !WatchLink.state.value.listening) return
        client = Nearby.getConnectionsClient(context.applicationContext)
        myName = Wire.name(name)
        mutable.value = PartnerState(phase = Phase.LOOKING, tag = Advert.newTag())
        startLooking()
        changed?.invoke()
    }

    /** Look again, after looking stopped. */
    fun lookAgain() {
        val s = mutable.value
        if (s.phase != Phase.LOOKING || !s.paused || !WatchLink.state.value.listening) return
        mutable.update { it.copy(paused = false, found = emptyList(), problem = null) }
        startLooking()
    }

    /** The app left the screen: looking stops (Look again brings it back); a link is not touched. */
    fun leave() {
        val s = mutable.value
        if (s.phase == Phase.LOOKING && !s.paused && s.confirm == null) pauseLooking()
    }

    /** Asks [found] to link: both phones then show the digits. */
    fun pick(found: Found) {
        val c = client ?: return
        val tag = mutable.value.tag ?: return
        c.requestConnection(Advert.looking(tag), found.endpoint, lifecycle)
            .addOnFailureListener { problem("Couldn't reach phone ${found.tag}: try again") }
    }

    /** Accept on this phone: linked once the other accepts too. */
    fun accept() {
        val c = client ?: return
        val confirm = mutable.value.confirm ?: return
        c.acceptConnection(confirm.endpoint, payloads).addOnFailureListener { problem("Not linked: try again") }
        mutable.update { it.copy(confirm = confirm.copy(accepted = true)) }
    }

    /**
     * Cancel on this phone: the request is turned down, and the phone goes on looking. After Accept the
     * connection may already be up: it is cut, now and should it come up later.
     */
    fun cancel() {
        val confirm = mutable.value.confirm ?: return
        client?.let { c ->
            runCatching { c.rejectConnection(confirm.endpoint) }
            if (confirm.accepted) {
                cancelled += confirm.endpoint
                runCatching { c.disconnectFromEndpoint(confirm.endpoint) }
            }
        }
        mutable.update { it.copy(confirm = null) }
    }

    /**
     * Stop sharing, or listening stopped: the partner's phone told, Nearby stopped, the watches told
     * the link ended, the hello no longer asks for the rates. Nothing when there is no link.
     */
    fun stop() {
        val was = mutable.value
        if (was.phase == Phase.OFF) return
        client?.let { c ->
            if (was.phase == Phase.LINKED) was.mate?.endpoint?.let { runCatching { c.sendPayload(it, bytes(Wire.end())) } }
            runCatching {
                c.stopAdvertising()
                c.stopDiscovery()
            }
            // The end goes before the link is cut: a moment for Nearby to carry it.
            main.postDelayed({ runCatching { c.stopAllEndpoints() } }, 500)
        }
        ended(told = false)
    }

    /**
     * The watch sent its rates ([io.github.wkusnierczyk.ferrata.protocol.Message.Rates]): to the partner,
     * while linked and in reach, once their greeting came.
     */
    fun mine(current: Int?, average: Int?) {
        val s = mutable.value
        val mate = s.mate ?: return
        val endpoint = mate.endpoint ?: return
        if (s.phase != Phase.LINKED || mate.name == null) return
        seq += 1
        client?.sendPayload(endpoint, bytes(Wire.values(current, average, seq)))
            ?.addOnFailureListener { Log.w(TAG, "Not sent to the partner", it) }
    }

    /** The partner's values for a watch, aged to now; null with none or no partner. */
    fun forWatch(now: Long = SystemClock.elapsedRealtime()): Map<String, Any>? {
        if (!linked) return null
        val h = mutable.value.heard ?: return null
        return Messages.partner(h.current, h.average, PartnerRules.age(h, now))
    }

    // ---------------------------------------------------------------- looking

    private fun startLooking() {
        val c = client ?: return
        val tag = mutable.value.tag ?: return
        val g = ++generation
        c.startAdvertising(Advert.looking(tag), SERVICE, lifecycle, AdvertisingOptions.Builder().setStrategy(STRATEGY).build())
            .addOnFailureListener { problem(why(it, "Couldn't start looking")) }
        c.startDiscovery(SERVICE, discovery, DiscoveryOptions.Builder().setStrategy(STRATEGY).build())
            .addOnFailureListener { problem(why(it, "Couldn't start looking")) }
        main.postDelayed({
            if (g == generation && mutable.value.phase == Phase.LOOKING && mutable.value.confirm == null) pauseLooking()
        }, PartnerRules.LOOK_MS)
    }

    private fun pauseLooking() {
        generation++
        quiet()
        mutable.update { it.copy(paused = true, found = emptyList()) }
    }

    private fun quiet() {
        client?.let {
            runCatching {
                it.stopAdvertising()
                it.stopDiscovery()
            }
        }
    }

    private fun why(e: Exception, what: String): String {
        val code = (e as? ApiException)?.statusCode
        return when (code) {
            ConnectionsStatusCodes.STATUS_ALREADY_ADVERTISING, ConnectionsStatusCodes.STATUS_ALREADY_DISCOVERING -> ""
            ConnectionsStatusCodes.MISSING_PERMISSION_ACCESS_COARSE_LOCATION,
            ConnectionsStatusCodes.MISSING_PERMISSION_ACCESS_FINE_LOCATION,
            ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_SCAN,
            ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_ADVERTISE,
            ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_CONNECT,
            ConnectionsStatusCodes.MISSING_PERMISSION_NEARBY_WIFI_DEVICES -> "$what: a permission is missing"
            ConnectionsStatusCodes.STATUS_BLUETOOTH_ERROR -> "$what: turn Bluetooth on"
            else -> "$what (${code ?: e.javaClass.simpleName})"
        }
    }

    private fun problem(why: String) {
        Log.w(TAG, why)
        if (why.isNotEmpty()) mutable.update { it.copy(problem = why) }
    }

    private val discovery = object : EndpointDiscoveryCallback() {
        override fun onEndpointFound(endpoint: String, info: DiscoveredEndpointInfo) {
            val advert = Advert.parse(info.endpointName) ?: return
            val s = mutable.value
            when {
                s.phase == Phase.LOOKING && advert is Advert.Looking && advert.tag != s.tag ->
                    mutable.update { it.copy(found = PartnerRules.found(it.found, Found(endpoint, advert.tag))) }
                s.phase == Phase.LOST && advert is Advert.Back && key?.let { PartnerAuth.isPartner(it, advert) } == true -> {
                    lostEndpoint = endpoint
                    again(endpoint)
                }
            }
        }

        override fun onEndpointLost(endpoint: String) {
            if (lostEndpoint == endpoint) lostEndpoint = null
            mutable.update { st -> st.copy(found = st.found.filterNot { it.endpoint == endpoint }) }
        }
    }

    private val lifecycle = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(endpoint: String, info: ConnectionInfo) {
            val s = mutable.value
            val advert = Advert.parse(info.endpointName)
            when (PartnerRules.incoming(s.phase, advert)) {
                Incoming.REJECT -> client?.rejectConnection(endpoint)
                Incoming.AUTHENTICATE -> {
                    // One connection at a time is proved; its token binds the proof to it. This phone's
                    // own request (again) has set proving already.
                    if (proving != null && proving != endpoint) {
                        client?.rejectConnection(endpoint)
                        return
                    }
                    tokens[endpoint] = info.rawAuthenticationToken
                    proving = endpoint
                    client?.acceptConnection(endpoint, payloads)
                }
                Incoming.ASK -> {
                    // Another phone's request while one is asked about: turned down, one at a time.
                    if (s.confirm != null) {
                        client?.rejectConnection(endpoint)
                        return
                    }
                    val tag = (advert as Advert.Looking).tag
                    mutable.update {
                        it.copy(confirm = Confirm(endpoint, tag, info.authenticationDigits, outgoing = !info.isIncomingConnection), problem = null)
                    }
                }
            }
        }

        override fun onConnectionResult(endpoint: String, result: ConnectionResolution) {
            val ok = result.status.statusCode == ConnectionsStatusCodes.STATUS_OK
            if (cancelled.remove(endpoint)) {
                if (ok) client?.disconnectFromEndpoint(endpoint)
                return
            }
            val s = mutable.value
            when (s.phase) {
                Phase.LOOKING -> {
                    val confirm = s.confirm?.takeIf { it.endpoint == endpoint } ?: return
                    if (!ok) {
                        mutable.update { it.copy(confirm = null, problem = "Not linked with phone ${confirm.tag}") }
                        return
                    }
                    linkedFirst(endpoint, confirm.outgoing)
                }
                Phase.LOST -> {
                    if (endpoint != proving) {
                        if (ok) client?.disconnectFromEndpoint(endpoint)
                        return
                    }
                    if (ok) prove(endpoint) else failedAgain(endpoint)
                }
                else -> if (ok) client?.disconnectFromEndpoint(endpoint)
            }
        }

        override fun onDisconnected(endpoint: String) {
            tokens.remove(endpoint)
            val s = mutable.value
            if (s.phase == Phase.LOST && endpoint == proving) {
                failedAgain(endpoint)
                return
            }
            if (s.phase != Phase.LINKED || s.mate?.endpoint != endpoint) return
            // Out of reach (82.5 A): page 34 goes on comparing for 2 minutes after the last values; the
            // phones look for each other and link again by themselves. Before the partner's greeting
            // came there is no key to find them by: the link ends.
            if (key == null) {
                ended(told = false)
                return
            }
            mutable.update { it.copy(phase = Phase.LOST, mate = it.mate?.copy(endpoint = null)) }
            lostSince = SystemClock.elapsedRealtime()
            lookForPartner()
            changed?.invoke()
        }
    }

    // ---------------------------------------------------------------- linked

    private fun linkedFirst(endpoint: String, requester: Boolean) {
        generation++
        quiet()
        val half = PartnerAuth.newHalf()
        myHalf = half
        key = null
        seq = 0L
        mutable.update {
            it.copy(phase = Phase.LINKED, tag = null, mate = Mate(null, endpoint, requester), found = emptyList(), confirm = null, paused = false, problem = null)
        }
        client?.sendPayload(endpoint, bytes(Wire.hi(myName, half)))
        WatchLink.helloChanged()
        changed?.invoke()
    }

    private val payloads = object : PayloadCallback() {
        override fun onPayloadReceived(endpoint: String, payload: NearbyPayload) {
            // Only bytes: a file or a stream is cancelled at once, so nothing lands in Downloads.
            if (payload.type != NearbyPayload.Type.BYTES) {
                client?.cancelPayload(payload.id)
                return
            }
            val text = payload.asBytes()?.toString(Charsets.UTF_8) ?: return
            val p = Wire.parse(text) ?: return
            val s = mutable.value
            if (s.phase == Phase.LOST && endpoint == proving) {
                proof(endpoint, p)
                return
            }
            // Only from the partner, only while linked.
            val mate = s.mate ?: return
            if (s.phase != Phase.LINKED || endpoint != mate.endpoint) return
            when (p) {
                is Payload.Hi -> greeted(p)
                is Payload.Values -> if (mate.name != null) take(p)
                Payload.End -> {
                    client?.let { runCatching { it.stopAllEndpoints() } }
                    ended(told = true)
                }
                is Payload.Nonce, is Payload.Proof -> Unit
            }
        }

        override fun onPayloadTransferUpdate(endpoint: String, update: PayloadTransferUpdate) = Unit
    }

    /** The partner's greeting: their name, fixed for the link, and the key. Once; another is ignored. */
    private fun greeted(hi: Payload.Hi) {
        val half = myHalf ?: return
        if (mutable.value.mate?.name != null || key != null) return
        key = PartnerAuth.key(half, hi.key)
        mutable.update { it.copy(mate = it.mate?.copy(name = hi.name)) }
        changed?.invoke()
    }

    private fun take(values: Payload.Values) {
        val now = SystemClock.elapsedRealtime()
        val heard = PartnerRules.take(mutable.value.heard, values, now) ?: return
        mutable.update { it.copy(heard = heard) }
        toWatchSoon()
    }

    /** The latest values to the watch, at most every WATCH_MS. */
    private fun toWatchSoon() {
        if (watchPending) return
        val wait = toWatch.wait(SystemClock.elapsedRealtime())
        if (wait == 0L) {
            toWatchNow()
            return
        }
        watchPending = true
        val g = generation
        main.postDelayed({
            if (g != generation) return@postDelayed
            watchPending = false
            toWatchNow()
        }, wait)
    }

    private fun toWatchNow() {
        val message = forWatch() ?: return
        toWatch.sent(SystemClock.elapsedRealtime())
        WatchLink.sendPartner(message)
    }

    // ---------------------------------------------------------------- out of reach

    /**
     * Looks for the partner in bursts while out of reach: the phone that asked for the link discovers,
     * the other advertises a fresh salt's MAC under the key. Not while a connection is being proved.
     */
    private fun lookForPartner() {
        val c = client ?: return
        val k = key ?: return
        val mate = mutable.value.mate ?: return
        val g = ++generation
        val elapsed = SystemClock.elapsedRealtime() - lostSince
        val cycle = PartnerRules.BURST_MS + PartnerRules.REST_MS
        val inCycle = elapsed % cycle
        if (PartnerRules.burst(elapsed) && proving == null) {
            if (mate.requester) {
                c.startDiscovery(SERVICE, discovery, DiscoveryOptions.Builder().setStrategy(STRATEGY).build())
                    .addOnFailureListener { Log.w(TAG, why(it, "Not looking")) }
            } else {
                val salt = PartnerAuth.newHalf().take(16)
                c.startAdvertising(Advert.back(k, salt), SERVICE, lifecycle, AdvertisingOptions.Builder().setStrategy(STRATEGY).build())
                    .addOnFailureListener { Log.w(TAG, why(it, "Not looking")) }
            }
            main.postDelayed({
                if (g == generation && mutable.value.phase == Phase.LOST) {
                    quiet()
                    lookForPartner()
                }
            }, PartnerRules.BURST_MS - inCycle)
        } else {
            quiet()
            main.postDelayed({ if (g == generation && mutable.value.phase == Phase.LOST) lookForPartner() }, cycle - inCycle)
        }
    }

    /** Out of reach, the partner's phone found: asks to link; a failure is tried again while out of reach. */
    private fun again(endpoint: String) {
        val c = client ?: return
        if (proving != null) return
        proving = endpoint
        c.requestConnection("R", endpoint, lifecycle).addOnFailureListener { failedAgain(endpoint) }
    }

    /** A reconnect that failed (the request, the connection or the proof): tried again in a while. */
    private fun failedAgain(endpoint: String) {
        if (proving != endpoint) return
        proving = null
        myNonce = null
        theirNonce = null
        val g = ++generation
        main.postDelayed({
            if (g != generation || mutable.value.phase != Phase.LOST) return@postDelayed
            val found = lostEndpoint
            if (mutable.value.mate?.requester == true && found != null) again(found) else lookForPartner()
        }, RETRY_MS)
    }

    /** Connected again: this phone's nonce goes, and the proof must come within PROOF_MS. */
    private fun prove(endpoint: String) {
        val g = ++generation
        quiet()
        val nonce = PartnerAuth.newHalf()
        myNonce = nonce
        theirNonce = null
        client?.sendPayload(endpoint, bytes(Wire.nonce(nonce)))
        main.postDelayed({
            if (g == generation && mutable.value.phase == Phase.LOST && proving == endpoint) {
                Log.w(TAG, "No proof in time")
                client?.disconnectFromEndpoint(endpoint)
                failedAgain(endpoint)
            }
        }, PartnerRules.PROOF_MS)
    }

    /** A payload on a connection being proved: the other's nonce, answered; their proof, checked. */
    private fun proof(endpoint: String, p: Payload) {
        val k = key ?: return
        val token = tokens[endpoint] ?: return
        val mine = myNonce ?: return
        when (p) {
            is Payload.Nonce -> {
                if (theirNonce != null) return
                theirNonce = p.nonce
                client?.sendPayload(endpoint, bytes(Wire.proof(PartnerAuth.proof(k, token, forNonce = p.nonce, fromNonce = mine))))
            }
            is Payload.Proof -> {
                val theirs = theirNonce
                if (theirs != null && PartnerAuth.verify(k, token, mine = mine, theirs = theirs, proof = p.proof)) {
                    back(endpoint)
                } else {
                    Log.w(TAG, "A reconnect failed its proof")
                    client?.disconnectFromEndpoint(endpoint)
                    failedAgain(endpoint)
                }
            }
            else -> Unit
        }
    }

    /** The partner proved the key: linked again, in reach. */
    private fun back(endpoint: String) {
        generation++
        proving = null
        myNonce = null
        theirNonce = null
        lostEndpoint = null
        quiet()
        mutable.update { it.copy(phase = Phase.LINKED, mate = it.mate?.copy(endpoint = endpoint), problem = null) }
        changed?.invoke()
    }

    // ---------------------------------------------------------------- the end

    /** The link ended ([told]: by the partner): the watches told, the hello renewed, back to OFF. */
    private fun ended(told: Boolean) {
        val was = mutable.value
        generation++
        val name = was.mate?.name
        mutable.value = PartnerState(problem = if (told) "${name ?: "Your partner"} stopped sharing" else null)
        client = null
        myHalf = null
        key = null
        seq = 0L
        tokens.clear()
        cancelled.clear()
        lostEndpoint = null
        proving = null
        myNonce = null
        theirNonce = null
        toWatch.reset()
        watchPending = false
        if (was.phase == Phase.LINKED || was.phase == Phase.LOST) {
            WatchLink.sendPartner(Messages.partnerGone())
            WatchLink.helloChanged()
        }
        changed?.invoke()
    }

    private fun bytes(text: String) = NearbyPayload.fromBytes(text.toByteArray(Charsets.UTF_8))
}
