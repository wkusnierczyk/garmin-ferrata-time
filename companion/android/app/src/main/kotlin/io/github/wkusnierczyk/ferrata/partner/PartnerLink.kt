package io.github.wkusnierczyk.ferrata.partner

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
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
import java.security.SecureRandom

/** A phone found nearby with Find a partner on: its Nearby [endpoint], and what it advertises. */
data class Found(val endpoint: String, val name: String, val token: String)

/** A request to link, to accept on both phones once both show the same [digits] (82.2 A). */
data class Confirm(val endpoint: String, val name: String, val token: String, val digits: String, val accepted: Boolean = false)

/** The partner linked: their [name], their link's [token], and the [endpoint] while in reach. */
data class Mate(val name: String, val token: String, val endpoint: String?)

data class PartnerState(
    val phase: Phase = Phase.OFF,
    val found: List<Found> = emptyList(),
    val confirm: Confirm? = null,
    val mate: Mate? = null,
    val heard: Heard? = null,
    /** Why the last step failed, for the card; null when it did not. */
    val problem: String? = null,
)

/**
 * Page 34's partner (#82; the mock-up `mocks/partner`, the owner's picks 82.1 to 82.7 all A), Premium's:
 * two phones linked with Google's Nearby Connections, phone to phone over Bluetooth and Wi-Fi, with no
 * server, no signal and no internet. Both climbers tap Find a partner, which advertises and discovers
 * at once; one picks the other, both phones show the same four digits, both accept. Then each phone
 * passes its watch's vertical speed to the other every 30 s ([mine]), and the partner's to its own watch
 * ([WatchLink.sendPartner]); out of reach, the two look for each other and link again by themselves.
 * The link ends with Stop sharing on either phone, or when listening stops (the climb saved or
 * discarded, or Stop): the other phone is told ([Payload.End]) and its watch too
 * ([Messages.partnerGone]). Nothing is kept: the name is the setting's, the values the link's.
 *
 * It runs in the app's process while the listening service keeps it alive (a foreground service of
 * type `connectedDevice`), so it goes on with the screen off. The Nearby callbacks come on the main
 * thread, as the state is read.
 */
object PartnerLink {
    private const val TAG = "FerrataPartner"

    /** Nearby's service id: phones running Ferrata's partner find only each other. */
    private const val SERVICE = "app.ferrata.partner"

    /** One partner (82.7 A): Nearby's point-to-point strategy, Bluetooth and then Wi-Fi. */
    private val STRATEGY = Strategy.P2P_POINT_TO_POINT

    /** Out of reach, a request that fails is tried again after this long while still out of reach. */
    private const val RETRY_MS = 15_000L

    private val mutable = MutableStateFlow(PartnerState())
    val state: StateFlow<PartnerState> = mutable.asStateFlow()

    /** The listening service's notification, which says who the climber shares with. */
    var changed: (() -> Unit)? = null

    private var client: ConnectionsClient? = null
    private var myName = ""
    private var token = ""
    private val main by lazy { Handler(Looper.getMainLooper()) }

    /** Whether a partner is linked, in reach or not: the phone's hello then asks for the watch's rates. */
    val linked: Boolean get() = mutable.value.phase.let { it == Phase.LINKED || it == Phase.LOST }

    /** Google Play services is on the phone, which Nearby runs in; without it, no partner. */
    fun available(context: Context): Boolean =
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context) == ConnectionResult.SUCCESS

    /** Find a partner, as [name]: advertising and discovering, with a new token. Once, from OFF. */
    fun find(context: Context, name: String) {
        if (mutable.value.phase != Phase.OFF) return
        client = Nearby.getConnectionsClient(context.applicationContext)
        myName = Wire.name(name)
        token = newToken()
        mutable.value = PartnerState(phase = Phase.LOOKING)
        look()
        changed?.invoke()
    }

    /** Asks [found] to link: both phones then show the digits. */
    fun pick(found: Found) {
        val c = client ?: return
        c.requestConnection(Advert.of(myName, token), found.endpoint, lifecycle)
            .addOnFailureListener { problem("Couldn't reach ${found.name}'s phone: try again") }
    }

    /** Accept on this phone: linked once the other accepts too. */
    fun accept() {
        val c = client ?: return
        val confirm = mutable.value.confirm ?: return
        c.acceptConnection(confirm.endpoint, payloads)
            .addOnFailureListener { problem("Not linked: try again") }
        mutable.update { it.copy(confirm = confirm.copy(accepted = true)) }
    }

    /** Cancel on this phone: the request is turned down, and the phone goes on looking. */
    fun cancel() {
        val confirm = mutable.value.confirm ?: return
        client?.rejectConnection(confirm.endpoint)
        mutable.update { it.copy(confirm = null) }
    }

    /**
     * Stop sharing, or listening stopped: the partner's phone told, Nearby stopped, the watches told
     * the link ended, the phone's hello no longer asks for the rates. Nothing when there is no link.
     */
    fun stop() {
        val was = mutable.value
        if (was.phase == Phase.OFF) return
        client?.let { c ->
            was.mate?.endpoint?.let { runCatching { c.sendPayload(it, bytes(Wire.end())) } }
            // The end goes before the link is cut: a moment for Nearby to carry it.
            main.postDelayed({ runCatching { c.stopAllEndpoints() } }, 500)
            runCatching {
                c.stopAdvertising()
                c.stopDiscovery()
            }
        }
        ended(told = false)
    }

    /**
     * The watch sent its rates ([io.github.wkusnierczyk.ferrata.protocol.Message.Rates]): to the
     * partner, while in reach. The message carries this phone's clock, so the other drops a late older
     * one ([PartnerRules.take]).
     */
    fun mine(current: Int?, average: Int?) {
        val s = mutable.value
        val endpoint = s.mate?.endpoint ?: return
        if (s.phase != Phase.LINKED) return
        val text = Wire.values(myName, current, average, System.currentTimeMillis() / 1000)
        client?.sendPayload(endpoint, bytes(text))?.addOnFailureListener { Log.w(TAG, "Not sent to the partner", it) }
    }

    /** The partner's values for a watch, aged to now; null with none or no partner. */
    fun forWatch(now: Long = SystemClock.elapsedRealtime()): Map<String, Any>? {
        val s = mutable.value
        if (!linked) return null
        val h = s.heard ?: return null
        return Messages.partner(h.current, h.average, PartnerRules.age(h, now))
    }

    private fun look() {
        val c = client ?: return
        val advert = Advert.of(myName, token)
        c.startAdvertising(advert, SERVICE, lifecycle, AdvertisingOptions.Builder().setStrategy(STRATEGY).build())
            .addOnFailureListener { problem(why(it, "Couldn't start looking")) }
        c.startDiscovery(SERVICE, discovery, DiscoveryOptions.Builder().setStrategy(STRATEGY).build())
            .addOnFailureListener { problem(why(it, "Couldn't start looking")) }
    }

    private fun why(e: Exception, what: String): String {
        val code = (e as? com.google.android.gms.common.api.ApiException)?.statusCode
        return when (code) {
            ConnectionsStatusCodes.STATUS_ALREADY_ADVERTISING, ConnectionsStatusCodes.STATUS_ALREADY_DISCOVERING -> return mutable.value.problem ?: ""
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
            when (s.phase) {
                Phase.LOOKING -> mutable.update { st ->
                    st.copy(found = st.found.filterNot { it.endpoint == endpoint || it.token == advert.token } + Found(endpoint, advert.name, advert.token))
                }
                Phase.LOST -> if (advert.token == s.mate?.token && PartnerRules.asksAgain(token, advert.token)) again(endpoint)
                else -> Unit
            }
        }

        override fun onEndpointLost(endpoint: String) {
            mutable.update { st -> st.copy(found = st.found.filterNot { it.endpoint == endpoint }) }
        }
    }

    /** Out of reach, the partner's phone found: asks to link again, and again while out of reach. */
    private fun again(endpoint: String) {
        val c = client ?: return
        c.requestConnection(Advert.of(myName, token), endpoint, lifecycle).addOnFailureListener {
            main.postDelayed({ if (mutable.value.phase == Phase.LOST) again(endpoint) }, RETRY_MS)
        }
    }

    private val lifecycle = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(endpoint: String, info: ConnectionInfo) {
            val advert = Advert.parse(info.endpointName)
            val s = mutable.value
            when (PartnerRules.incoming(s.phase, s.mate?.token, advert)) {
                Incoming.ACCEPT -> client?.acceptConnection(endpoint, payloads)
                Incoming.REJECT -> client?.rejectConnection(endpoint)
                Incoming.ASK -> {
                    // Another phone's request while one is asked about: turned down, one at a time.
                    if (s.confirm != null || advert == null) {
                        client?.rejectConnection(endpoint)
                        return
                    }
                    mutable.update { it.copy(confirm = Confirm(endpoint, advert.name, advert.token, info.authenticationDigits), problem = null) }
                }
            }
        }

        override fun onConnectionResult(endpoint: String, result: ConnectionResolution) {
            val s = mutable.value
            val ok = result.status.statusCode == ConnectionsStatusCodes.STATUS_OK
            when (s.phase) {
                Phase.LOOKING -> {
                    val confirm = s.confirm?.takeIf { it.endpoint == endpoint } ?: return
                    if (!ok) {
                        mutable.update { it.copy(confirm = null, problem = "Not linked with ${confirm.name}") }
                        return
                    }
                    linkedWith(Mate(confirm.name, confirm.token, endpoint))
                }
                Phase.LOST -> if (ok) linkedWith(s.mate!!.copy(endpoint = endpoint))
                else -> if (ok) client?.disconnectFromEndpoint(endpoint)
            }
        }

        override fun onDisconnected(endpoint: String) {
            val s = mutable.value
            if (s.phase != Phase.LINKED || s.mate?.endpoint != endpoint) return
            // Out of reach (82.5 A): page 34 goes on comparing for 2 minutes after the last values; the
            // phone looks for the partner's and links again by itself.
            mutable.update { it.copy(phase = Phase.LOST, mate = it.mate?.copy(endpoint = null)) }
            look()
            changed?.invoke()
        }
    }

    private fun linkedWith(mate: Mate) {
        val was = mutable.value.phase
        client?.let {
            runCatching {
                it.stopAdvertising()
                it.stopDiscovery()
            }
        }
        mutable.update { it.copy(phase = Phase.LINKED, mate = mate, found = emptyList(), confirm = null, problem = null) }
        // The hello asks the watches for their rates once linked; back from out of reach it already has.
        if (was != Phase.LOST) WatchLink.helloChanged()
        changed?.invoke()
    }

    private val payloads = object : PayloadCallback() {
        override fun onPayloadReceived(endpoint: String, payload: NearbyPayload) {
            val text = payload.asBytes()?.toString(Charsets.UTF_8) ?: return
            when (val p = Wire.parse(text)) {
                Payload.End -> {
                    client?.let { runCatching { it.stopAllEndpoints() } }
                    ended(told = true)
                }
                is Payload.Values -> {
                    val now = SystemClock.elapsedRealtime()
                    val heard = PartnerRules.take(mutable.value.heard, p, now) ?: return
                    mutable.update { it.copy(heard = heard, mate = it.mate?.copy(name = p.name)) }
                    WatchLink.sendPartner(Messages.partner(heard.current, heard.average, PartnerRules.age(heard, now)))
                }
                null -> Log.i(TAG, "Ignored a payload")
            }
        }

        override fun onPayloadTransferUpdate(endpoint: String, update: PayloadTransferUpdate) = Unit
    }

    /** The link ended ([told]: by the partner): the watches told, the hello renewed, back to OFF. */
    private fun ended(told: Boolean) {
        val was = mutable.value
        mutable.value = PartnerState(problem = if (told && was.mate != null) "${was.mate.name} stopped sharing" else null)
        client = null
        if (was.phase == Phase.LINKED || was.phase == Phase.LOST) {
            WatchLink.sendPartner(Messages.partnerGone())
            WatchLink.helloChanged()
        }
        changed?.invoke()
    }

    private fun bytes(text: String) = NearbyPayload.fromBytes(text.toByteArray(Charsets.UTF_8))

    private fun newToken(): String {
        val b = ByteArray(6)
        SecureRandom().nextBytes(b)
        return b.joinToString("") { "%02x".format(it) }
    }
}
