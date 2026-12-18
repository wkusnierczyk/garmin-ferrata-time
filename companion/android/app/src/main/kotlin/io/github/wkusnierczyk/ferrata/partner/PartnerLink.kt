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
import io.github.wkusnierczyk.ferrata.watch.WatchLink
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Page 34's partner (#82; the mock-up `mocks/partner`, the owner's picks 82.1 to 82.7 all A; the
 * reviews of PR #321), Premium's: two phones linked with Google's Nearby Connections, phone to phone
 * over Bluetooth and Wi-Fi, with no server, no signal and no internet.
 *
 * Every decision is [PartnerMachine]'s, tested on the JVM in Nearby's event order; this object hands it
 * Nearby's events and carries out its [Effect]s: Nearby's calls, the timers on the main thread, the
 * watch ([WatchLink.sendPartner], the hello) and the listening notification ([changed]). It runs in the
 * app's process while the listening service keeps it alive, and only while the app listens.
 */
object PartnerLink {
    private const val TAG = "FerrataPartner"

    /** Nearby's service id: phones running Ferrata's partner find only each other. */
    private const val SERVICE = "app.ferrata.partner"

    /** One partner (82.7 A): Nearby's point-to-point strategy. */
    private val STRATEGY = Strategy.P2P_POINT_TO_POINT

    private val machine = PartnerMachine(elapsed = SystemClock::elapsedRealtime, wall = System::currentTimeMillis)

    private val mutable = MutableStateFlow(PartnerState())
    val state: StateFlow<PartnerState> = mutable.asStateFlow()

    /** The listening service's notification, which says whom the climber shares with. */
    var changed: (() -> Unit)? = null

    private var client: ConnectionsClient? = null
    private val main by lazy { Handler(Looper.getMainLooper()) }

    /** Whether a partner is linked, in reach or not: the phone's hello then asks for the watch's rates. */
    val linked: Boolean get() = machine.linked

    /** Google Play services is on the phone, which Nearby runs in; without it, no partner. */
    fun available(context: Context): Boolean =
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context) == ConnectionResult.SUCCESS

    /** Find a partner, as [name]: only while the app listens, and once, from no partner. */
    fun find(context: Context, name: String) {
        if (machine.state.phase == Phase.OFF) client = Nearby.getConnectionsClient(context.applicationContext)
        run(machine.find(name, WatchLink.state.value.listening))
    }

    fun lookAgain() = run(machine.lookAgain(WatchLink.state.value.listening))

    /** The app left the screen: looking stops, an open confirmation is turned down. */
    fun leave() = run(machine.leave())

    fun pick(found: Found) = run(machine.pick(found))

    fun accept() = run(machine.accept())

    fun cancel() = run(machine.cancel())

    /** Stop sharing, or listening stopped. */
    fun stop() = run(machine.stop())

    /** The watch sent its rates ([io.github.wkusnierczyk.ferrata.protocol.Message.Rates]): to the partner. */
    fun mine(current: Int?, average: Int?) = run(machine.mine(current, average))

    /** The partner's values for a watch, aged to now; null with none or no partner. */
    fun forWatch(): Map<String, Any>? = machine.forWatch()

    // ---------------------------------------------------------------- the effects

    private fun run(effects: List<Effect>) {
        val c = client
        effects.forEach { e ->
            when (e) {
                is Effect.Advertise -> c?.startAdvertising(e.name, SERVICE, lifecycle, AdvertisingOptions.Builder().setStrategy(STRATEGY).build())
                    ?.addOnFailureListener { problem(it) }
                Effect.Discover -> c?.startDiscovery(SERVICE, discovery, DiscoveryOptions.Builder().setStrategy(STRATEGY).build())
                    ?.addOnFailureListener { problem(it) }
                Effect.Quiet -> c?.let {
                    runCatching {
                        it.stopAdvertising()
                        it.stopDiscovery()
                    }
                }
                is Effect.Request -> c?.requestConnection(e.name, e.endpoint, lifecycle)
                    ?.addOnFailureListener { main.post { run(machine.requestFailed(e.endpoint)) } }
                is Effect.Accept -> c?.acceptConnection(e.endpoint, payloads)?.addOnFailureListener { Log.w(TAG, "Not accepted", it) }
                is Effect.Reject -> c?.let { runCatching { it.rejectConnection(e.endpoint) } }
                is Effect.Disconnect -> c?.let { runCatching { it.disconnectFromEndpoint(e.endpoint) } }
                is Effect.Send -> c?.sendPayload(e.endpoint, NearbyPayload.fromBytes(e.text.toByteArray(Charsets.UTF_8)))
                    ?.addOnFailureListener { Log.w(TAG, "Not sent to the partner", it) }
                // A moment for a last send to go first.
                Effect.StopAll -> c?.let { main.postDelayed({ runCatching { it.stopAllEndpoints() } }, 500) }
                is Effect.ToWatch -> WatchLink.sendPartner(e.message)
                Effect.HelloChanged -> WatchLink.helloChanged()
                Effect.Changed -> changed?.invoke()
                is Effect.Timer -> main.postDelayed({ run(machine.timer(e.kind, e.token)) }, e.delayMs)
            }
        }
        if (machine.state.phase == Phase.OFF && effects.any { it is Effect.StopAll || it is Effect.HelloChanged }) client = null
        mutable.value = machine.state
    }

    private fun problem(e: Exception) {
        val code = (e as? ApiException)?.statusCode
        val why = when (code) {
            ConnectionsStatusCodes.STATUS_ALREADY_ADVERTISING, ConnectionsStatusCodes.STATUS_ALREADY_DISCOVERING -> return
            ConnectionsStatusCodes.MISSING_PERMISSION_ACCESS_COARSE_LOCATION,
            ConnectionsStatusCodes.MISSING_PERMISSION_ACCESS_FINE_LOCATION,
            ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_SCAN,
            ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_ADVERTISE,
            ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_CONNECT,
            ConnectionsStatusCodes.MISSING_PERMISSION_NEARBY_WIFI_DEVICES -> "Couldn't look: a permission is missing"
            ConnectionsStatusCodes.STATUS_BLUETOOTH_ERROR -> "Couldn't look: turn Bluetooth on"
            else -> "Couldn't look (${code ?: e.javaClass.simpleName})"
        }
        Log.w(TAG, why)
        run(machine.problem(why))
    }

    private val discovery = object : EndpointDiscoveryCallback() {
        override fun onEndpointFound(endpoint: String, info: DiscoveredEndpointInfo) = run(machine.found(endpoint, info.endpointName))

        override fun onEndpointLost(endpoint: String) = run(machine.lost(endpoint))
    }

    private val lifecycle = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(endpoint: String, info: ConnectionInfo) = run(
            machine.initiated(endpoint, info.endpointName, info.authenticationDigits, info.isIncomingConnection, info.rawAuthenticationToken),
        )

        override fun onConnectionResult(endpoint: String, result: ConnectionResolution) =
            run(machine.result(endpoint, result.status.statusCode == ConnectionsStatusCodes.STATUS_OK))

        override fun onDisconnected(endpoint: String) = run(machine.disconnected(endpoint))
    }

    private val payloads = object : PayloadCallback() {
        override fun onPayloadReceived(endpoint: String, payload: NearbyPayload) {
            // Only bytes: a file or a stream is cancelled at once, so nothing lands in Downloads.
            if (payload.type != NearbyPayload.Type.BYTES) {
                client?.cancelPayload(payload.id)
                return
            }
            val text = payload.asBytes()?.toString(Charsets.UTF_8) ?: return
            run(machine.payload(endpoint, text))
        }

        override fun onPayloadTransferUpdate(endpoint: String, update: PayloadTransferUpdate) = Unit
    }
}
