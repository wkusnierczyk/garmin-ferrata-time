package io.github.wkusnierczyk.ferrata.partner

import io.github.wkusnierczyk.ferrata.protocol.Messages

/**
 * A request to link, to accept on both phones once both show the same [digits] (82.2 A): from the phone
 * whose card shows [tag]; [outgoing] when this phone asked.
 */
data class Confirm(val endpoint: String, val tag: String, val digits: String, val outgoing: Boolean, val accepted: Boolean = false)

/**
 * The partner linked: their [name], fixed by their greeting once both accepted (null until it comes),
 * the [endpoint] while in reach, and whether this phone searches when out of reach ([searcher]: the one
 * whose half of the key sorts first; the other advertises), null until the greeting came.
 */
data class Mate(val name: String?, val endpoint: String?, val searcher: Boolean? = null)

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

/** What the machine asks of Nearby, the watch, the hello and the clock: [PartnerLink] does it. */
sealed interface Effect {
    data class Advertise(val name: String) : Effect
    data object Discover : Effect

    /** Stop advertising and discovering. */
    data object Quiet : Effect
    data class Request(val name: String, val endpoint: String) : Effect
    data class Accept(val endpoint: String) : Effect
    data class Reject(val endpoint: String) : Effect
    data class Disconnect(val endpoint: String) : Effect
    data class Send(val endpoint: String, val text: String) : Effect

    /** Cut every connection, a moment later, so a last send goes first. */
    data object StopAll : Effect
    data class ToWatch(val message: Map<String, Any>) : Effect

    /** The phone's hello again to the watches: whether to send their rates changed. */
    data object HelloChanged : Effect

    /** The listening notification again: whom the climber shares with changed. */
    data object Changed : Effect

    /** Call [PartnerMachine.timer] with [kind] and [token] in [delayMs]. */
    data class Timer(val kind: TimerKind, val token: Int, val delayMs: Long) : Effect
}

enum class TimerKind { LOOK, BURST, PROOF, WATCH }

/**
 * Every decision of page 34's partner link (#82; the reviews of PR #321, rounds 1 and 2), pure: events
 * in, in Nearby's order, [Effect]s out, for [PartnerLink] to carry out and the JVM tests to drive. The
 * clocks and the randomness come in, so the tests set them.
 *
 * - **Looking:** an advert of a random code only, discovery at once, for [PartnerRules.LOOK_MS] whatever
 *   is open, or until the app leaves the screen (which also turns down an open confirmation); a request
 *   from a looking phone is asked about, one at a time; Cancel after Accept cuts the connection, and
 *   again should it come up.
 * - **Linked:** each phone's greeting gives the name, fixed, and half of the key; the values come with a
 *   sequence number and go to the watch at most every [PartnerRules.WATCH_MS], the latest kept, on a
 *   timer of their own. Payloads only from the partner's endpoint; ones that came before this phone's
 *   own connection result are kept for it.
 * - **Out of reach:** the phone whose half sorts first searches, the other advertises a salted MAC under
 *   the key and the epoch, both in bursts. Each connection being proved has a deadline from its start
 *   ([PartnerRules.PROOF_MS]), one nonce answered, no value taken before the other's proof checks.
 *   Every failure cuts it, refuses the advert it came by for the rest of the time out of reach, and goes
 *   back through looking, the burst's timer set again; the advertising phone advertises a fresh salt
 *   at once.
 * - **The end:** the partner told, the watch told, the key zeroed.
 */
class PartnerMachine(
    private val elapsed: () -> Long,
    private val wall: () -> Long,
    private val newHalf: () -> String = PartnerAuth::newHalf,
    private val newTag: () -> String = Advert::newTag,
) {
    var state = PartnerState()
        private set

    /** Whether a partner is linked, in reach or not: the phone's hello then asks for the watch's rates. */
    val linked: Boolean get() = state.phase == Phase.LINKED || state.phase == Phase.LOST

    private var myName = ""
    private var myHalf: String? = null
    private var key: ByteArray? = null
    private var seq = 0L

    // The connections a Cancel or a leave turned down after Accept, to cut should they come up.
    private val cancelled = mutableSetOf<String>()

    // Payloads that came before this phone's own result for that connection.
    private val early = mutableListOf<Pair<String, String>>()
    private val connected = mutableSetOf<String>()

    // Out of reach.
    private var lostSince = 0L
    private val refused = mutableSetOf<String>()
    private var proving: String? = null
    private var provingAdvert: String? = null
    private var provingToken: ByteArray? = null
    private var myNonce: String? = null
    private var theirNonce: String? = null

    /** The last advert this phone made out of reach: for the tests. */
    internal var lastAdvert: String? = null
        private set

    // The watch: when it was last sent the partner's values, and whether a send waits.
    private var watchAt: Long? = null
    private var watchWaits = false

    // Each timer kind's live token: a timer whose token is no longer it does nothing.
    private val tokens = mutableMapOf<TimerKind, Int>()
    private var nextToken = 0

    internal val burstToken: Int get() = tokens[TimerKind.BURST] ?: -1

    private fun timer(kind: TimerKind, delayMs: Long): Effect.Timer {
        val t = ++nextToken
        tokens[kind] = t
        return Effect.Timer(kind, t, delayMs)
    }

    private fun cancelTimer(kind: TimerKind) {
        tokens.remove(kind)
    }

    // ---------------------------------------------------------------- the climber's actions

    /** Find a partner, as [name]: only while the app listens, and once, from OFF. */
    fun find(name: String, listening: Boolean): List<Effect> {
        if (state.phase != Phase.OFF || !listening) return emptyList()
        myName = Wire.name(name)
        state = PartnerState(phase = Phase.LOOKING, tag = newTag())
        return look() + Effect.Changed
    }

    fun lookAgain(listening: Boolean): List<Effect> {
        if (state.phase != Phase.LOOKING || !state.paused || !listening) return emptyList()
        state = state.copy(paused = false, found = emptyList(), problem = null)
        return look()
    }

    /** The app left the screen: looking stops, and an open confirmation is turned down; a link is not touched. */
    fun leave(): List<Effect> {
        if (state.phase != Phase.LOOKING) return emptyList()
        val out = cancel().toMutableList()
        if (!state.paused) out += pause()
        return out
    }

    fun pick(found: Found): List<Effect> {
        val tag = state.tag ?: return emptyList()
        if (state.phase != Phase.LOOKING || state.confirm != null) return emptyList()
        return listOf(Effect.Request(Advert.looking(tag), found.endpoint))
    }

    fun accept(): List<Effect> {
        val confirm = state.confirm ?: return emptyList()
        state = state.copy(confirm = confirm.copy(accepted = true))
        return listOf(Effect.Accept(confirm.endpoint))
    }

    /** Cancel: turned down; after Accept, the connection is cut, now and should it come up. */
    fun cancel(): List<Effect> {
        val confirm = state.confirm ?: return emptyList()
        state = state.copy(confirm = null)
        early.removeAll { it.first == confirm.endpoint }
        if (!confirm.accepted) return listOf(Effect.Reject(confirm.endpoint))
        cancelled += confirm.endpoint
        return listOf(Effect.Reject(confirm.endpoint), Effect.Disconnect(confirm.endpoint))
    }

    /** Stop sharing, or listening stopped: the partner told, Nearby stopped, the watch told. */
    fun stop(): List<Effect> {
        if (state.phase == Phase.OFF) return emptyList()
        val out = mutableListOf<Effect>()
        val endpoint = state.mate?.endpoint
        if (state.phase == Phase.LINKED && endpoint != null) out += Effect.Send(endpoint, Wire.end())
        out += Effect.Quiet
        out += Effect.StopAll
        return out + ended(told = false)
    }

    /** The watch sent its rates: to the partner, while linked and in reach, once their greeting came. */
    fun mine(current: Int?, average: Int?): List<Effect> {
        val mate = state.mate ?: return emptyList()
        val endpoint = mate.endpoint ?: return emptyList()
        if (state.phase != Phase.LINKED || mate.name == null) return emptyList()
        seq += 1
        return listOf(Effect.Send(endpoint, Wire.values(current, average, seq)))
    }

    /** The partner's values for a watch, aged to now; null with none or no partner. */
    fun forWatch(): Map<String, Any>? {
        if (!linked) return null
        val h = state.heard ?: return null
        return Messages.partner(h.current, h.average, PartnerRules.age(h, elapsed()))
    }

    /** Nearby could not start looking: said on the card while looking; out of reach the next burst tries again. */
    fun problem(why: String): List<Effect> {
        if (state.phase == Phase.LOOKING) state = state.copy(problem = why)
        return emptyList()
    }

    // ---------------------------------------------------------------- Nearby's events

    fun found(endpoint: String, name: String?): List<Effect> {
        val advert = Advert.parse(name) ?: return emptyList()
        return when {
            state.phase == Phase.LOOKING && !state.paused && advert is Advert.Looking && advert.tag != state.tag -> {
                state = state.copy(found = PartnerRules.found(state.found, Found(endpoint, advert.tag)))
                emptyList()
            }
            state.phase == Phase.LOST && state.mate?.searcher == true && advert is Advert.Back && proving == null &&
                name !in refused && key?.let { PartnerAuth.isPartner(it, advert, wall()) } == true -> {
                proving = endpoint
                provingAdvert = name
                provingToken = null
                listOf(Effect.Request(Advert.RECONNECT, endpoint), timer(TimerKind.PROOF, PartnerRules.PROOF_MS))
            }
            else -> emptyList()
        }
    }

    fun lost(endpoint: String): List<Effect> {
        state = state.copy(found = state.found.filterNot { it.endpoint == endpoint })
        return emptyList()
    }

    fun initiated(endpoint: String, name: String?, digits: String, incoming: Boolean, token: ByteArray?): List<Effect> {
        val advert = Advert.parse(name)
        return when (PartnerRules.incoming(state.phase, advert)) {
            Incoming.REJECT -> listOf(Effect.Reject(endpoint))
            Incoming.ASK -> {
                if (state.confirm != null) return listOf(Effect.Reject(endpoint))
                state = state.copy(confirm = Confirm(endpoint, (advert as Advert.Looking).tag, digits, outgoing = !incoming), problem = null)
                emptyList()
            }
            Incoming.AUTHENTICATE -> {
                val mine = proving == endpoint
                if (proving != null && !mine || !PartnerAuth.tokenOk(token)) return listOf(Effect.Reject(endpoint))
                // The searching phone's own request already set the deadline; the phone asked sets it now.
                if (!mine && state.mate?.searcher != false) return listOf(Effect.Reject(endpoint))
                provingToken = token
                if (mine) return listOf(Effect.Accept(endpoint))
                proving = endpoint
                provingAdvert = null
                listOf(Effect.Accept(endpoint), timer(TimerKind.PROOF, PartnerRules.PROOF_MS))
            }
        }
    }

    fun result(endpoint: String, ok: Boolean): List<Effect> {
        if (cancelled.remove(endpoint)) return if (ok) listOf(Effect.Disconnect(endpoint)) else emptyList()
        if (ok) connected += endpoint
        return when (state.phase) {
            Phase.LOOKING -> {
                val confirm = state.confirm?.takeIf { it.endpoint == endpoint } ?: return if (ok) listOf(Effect.Disconnect(endpoint)) else emptyList()
                if (!ok) {
                    state = state.copy(confirm = null, problem = "Not linked with phone ${confirm.tag}")
                    early.clear()
                    return emptyList()
                }
                linkedFirst(endpoint) + replay(endpoint)
            }
            Phase.LOST -> {
                if (endpoint != proving) return if (ok) listOf(Effect.Disconnect(endpoint)) else emptyList()
                if (!ok) return fail(endpoint)
                val nonce = newHalf()
                myNonce = nonce
                theirNonce = null
                listOf(Effect.Send(endpoint, Wire.nonce(nonce))) + replay(endpoint)
            }
            else -> if (ok) listOf(Effect.Disconnect(endpoint)) else emptyList()
        }
    }

    fun requestFailed(endpoint: String): List<Effect> = if (state.phase == Phase.LOST && endpoint == proving) fail(endpoint) else emptyList()

    fun disconnected(endpoint: String): List<Effect> {
        connected -= endpoint
        if (state.phase == Phase.LOST && endpoint == proving) return fail(endpoint, cut = false)
        val mate = state.mate
        if (state.phase != Phase.LINKED || mate?.endpoint != endpoint) return emptyList()
        // Before the partner's greeting there is no key to find them by: the link ends.
        if (key == null) return ended(told = false)
        state = state.copy(phase = Phase.LOST, mate = mate.copy(endpoint = null))
        lostSince = elapsed()
        refused.clear()
        return lookForPartner() + Effect.Changed
    }

    /** A payload, its bytes as text (anything else [PartnerLink] cancels). */
    fun payload(endpoint: String, text: String): List<Effect> {
        if (endpoint !in connected && (state.confirm?.endpoint == endpoint || proving == endpoint)) {
            if (early.size < PartnerRules.EARLY_MAX) early += endpoint to text
            return emptyList()
        }
        val p = Wire.parse(text) ?: return emptyList()
        if (state.phase == Phase.LOST && endpoint == proving) return proof(endpoint, p)
        val mate = state.mate ?: return emptyList()
        if (state.phase != Phase.LINKED || endpoint != mate.endpoint) return emptyList()
        return when (p) {
            is Payload.Hi -> greeted(p)
            is Payload.Values -> if (mate.name != null) take(p) else emptyList()
            Payload.End -> listOf(Effect.StopAll) + ended(told = true)
            is Payload.Nonce, is Payload.Proof -> emptyList()
        }
    }

    fun timer(kind: TimerKind, token: Int): List<Effect> {
        if (tokens[kind] != token) return emptyList()
        tokens.remove(kind)
        return when (kind) {
            TimerKind.LOOK -> if (state.phase == Phase.LOOKING && !state.paused) pause() else emptyList()
            TimerKind.BURST -> if (state.phase == Phase.LOST) listOf(Effect.Quiet) + lookForPartner() else emptyList()
            TimerKind.PROOF -> proving?.takeIf { state.phase == Phase.LOST }?.let { fail(it) } ?: emptyList()
            TimerKind.WATCH -> {
                watchWaits = false
                toWatchNow()
            }
        }
    }

    // ---------------------------------------------------------------- looking

    private fun look(): List<Effect> {
        val tag = state.tag ?: return emptyList()
        return listOf(Effect.Advertise(Advert.looking(tag)), Effect.Discover, timer(TimerKind.LOOK, PartnerRules.LOOK_MS))
    }

    private fun pause(): List<Effect> {
        cancelTimer(TimerKind.LOOK)
        state = state.copy(paused = true, found = emptyList())
        return listOf(Effect.Quiet)
    }

    // ---------------------------------------------------------------- linked

    private fun linkedFirst(endpoint: String): List<Effect> {
        cancelTimer(TimerKind.LOOK)
        val half = newHalf()
        myHalf = half
        key?.fill(0)
        key = null
        seq = 0L
        state = state.copy(phase = Phase.LINKED, tag = null, mate = Mate(null, endpoint), found = emptyList(), confirm = null, paused = false, problem = null)
        return listOf(Effect.Quiet, Effect.Send(endpoint, Wire.hi(myName, half)), Effect.HelloChanged, Effect.Changed)
    }

    /** The payloads that came early on [endpoint], now that its connection is up. */
    private fun replay(endpoint: String): List<Effect> {
        val mine = early.filter { it.first == endpoint }
        early.removeAll { it.first == endpoint }
        return mine.flatMap { (e, text) -> payload(e, text) }
    }

    /** The partner's greeting: their name, fixed, the key, and who searches when out of reach. Once. */
    private fun greeted(hi: Payload.Hi): List<Effect> {
        val half = myHalf ?: return emptyList()
        if (state.mate?.name != null || key != null || hi.key == half) return emptyList()
        key = PartnerAuth.key(half, hi.key)
        state = state.copy(mate = state.mate?.copy(name = hi.name, searcher = half < hi.key))
        return listOf(Effect.Changed)
    }

    private fun take(values: Payload.Values): List<Effect> {
        val heard = PartnerRules.take(state.heard, values, elapsed()) ?: return emptyList()
        state = state.copy(heard = heard)
        if (watchWaits) return emptyList()
        val wait = watchAt?.let { (it + PartnerRules.WATCH_MS - elapsed()).coerceAtLeast(0L) } ?: 0L
        if (wait == 0L) return toWatchNow()
        watchWaits = true
        return listOf(timer(TimerKind.WATCH, wait))
    }

    private fun toWatchNow(): List<Effect> {
        val message = forWatch() ?: return emptyList()
        watchAt = elapsed()
        return listOf(Effect.ToWatch(message))
    }

    // ---------------------------------------------------------------- out of reach

    /** Looks for the partner, in bursts: the searching phone discovers, the other advertises a fresh salt. */
    private fun lookForPartner(): List<Effect> {
        val k = key ?: return emptyList()
        val searcher = state.mate?.searcher ?: return emptyList()
        val since = elapsed() - lostSince
        val cycle = PartnerRules.BURST_MS + PartnerRules.REST_MS
        val inCycle = since % cycle
        if (!PartnerRules.burst(since)) return listOf(Effect.Quiet, timer(TimerKind.BURST, cycle - inCycle))
        val out = mutableListOf<Effect>(Effect.Quiet)
        if (proving == null) {
            if (searcher) {
                out += Effect.Discover
            } else {
                val advert = Advert.back(k, PartnerAuth.epoch(wall()), newHalf())
                lastAdvert = advert
                out += Effect.Advertise(advert)
            }
        }
        out += timer(TimerKind.BURST, PartnerRules.BURST_MS - inCycle)
        return out
    }

    /** A payload on the connection being proved: the other's nonce answered once; their proof checked. */
    private fun proof(endpoint: String, p: Payload): List<Effect> {
        val k = key ?: return emptyList()
        val token = provingToken ?: return emptyList()
        val mine = myNonce ?: return emptyList()
        return when (p) {
            is Payload.Nonce -> {
                if (theirNonce != null) return emptyList()
                theirNonce = p.nonce
                listOf(Effect.Send(endpoint, Wire.proof(PartnerAuth.proof(k, token, forNonce = p.nonce, fromNonce = mine))))
            }
            is Payload.Proof -> {
                val theirs = theirNonce
                if (theirs != null && PartnerAuth.verify(k, token, mine = mine, theirs = theirs, proof = p.proof)) back(endpoint) else fail(endpoint)
            }
            else -> emptyList()
        }
    }

    /** The partner proved the key: linked again, in reach. */
    private fun back(endpoint: String): List<Effect> {
        clearProving()
        cancelTimer(TimerKind.BURST)
        refused.clear()
        state = state.copy(phase = Phase.LINKED, mate = state.mate?.copy(endpoint = endpoint), problem = null)
        return listOf(Effect.Quiet, Effect.Changed)
    }

    /**
     * A reconnect failed (its request, its connection, its proof, or its deadline): cut, the advert it
     * came by refused while out of reach, and back through looking (the advertising phone with a fresh
     * salt at once), the burst's timer set again.
     */
    private fun fail(endpoint: String, cut: Boolean = true): List<Effect> {
        val out = mutableListOf<Effect>()
        // Nearby's disconnect also cancels a request still pending.
        if (cut) out += Effect.Disconnect(endpoint)
        provingAdvert?.let { refused += it }
        connected -= endpoint
        early.removeAll { it.first == endpoint }
        clearProving()
        return out + lookForPartner()
    }

    private fun clearProving() {
        proving = null
        provingAdvert = null
        provingToken = null
        myNonce = null
        theirNonce = null
        cancelTimer(TimerKind.PROOF)
    }

    // ---------------------------------------------------------------- the end

    private fun ended(told: Boolean): List<Effect> {
        val was = state
        state = PartnerState(problem = if (told) "${was.mate?.name ?: "Your partner"} stopped sharing" else null)
        key?.fill(0)
        key = null
        myHalf = null
        seq = 0L
        cancelled.clear()
        early.clear()
        connected.clear()
        refused.clear()
        clearProving()
        tokens.clear()
        watchAt = null
        watchWaits = false
        val out = mutableListOf<Effect>()
        if (was.phase == Phase.LINKED || was.phase == Phase.LOST) {
            out += Effect.ToWatch(Messages.partnerGone())
            out += Effect.HelloChanged
        }
        out += Effect.Changed
        return out
    }
}
