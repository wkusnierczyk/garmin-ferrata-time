package io.github.wkusnierczyk.ferrata.ui

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LifecycleStartEffect
import io.github.wkusnierczyk.ferrata.CueStyle
import io.github.wkusnierczyk.ferrata.R
import io.github.wkusnierczyk.ferrata.SettingsState
import io.github.wkusnierczyk.ferrata.Stream
import io.github.wkusnierczyk.ferrata.audio.Voice
import io.github.wkusnierczyk.ferrata.audio.cueAttributes
import io.github.wkusnierczyk.ferrata.pages.PagesState
import io.github.wkusnierczyk.ferrata.protocol.Edition
import io.github.wkusnierczyk.ferrata.protocol.Moment
import io.github.wkusnierczyk.ferrata.protocol.PhoneFeature
import io.github.wkusnierczyk.ferrata.voice.Pack
import io.github.wkusnierczyk.ferrata.voice.VoiceInfo
import io.github.wkusnierczyk.ferrata.voice.VoiceReady
import io.github.wkusnierczyk.ferrata.watch.GarminConnect
import io.github.wkusnierczyk.ferrata.watch.LastCue
import io.github.wkusnierczyk.ferrata.watch.LinkState
import java.text.DateFormat
import java.util.Date

enum class Notifications { ALLOWED, NOT_ASKED, REFUSED }

/** The screen's cards: full width less 0.04 of the screen each side (the mock-up). */
private val Gutter = 16.dp

/**
 * The tag at the end of a feature's line that Ferrata (Lite) does not have (#296), as Lite's watch
 * menus end a Premium item's value line (#295; the playbook's `reference/editions.md`): the feature is
 * shown, and inert, not dimmed.
 */
private const val PREMIUM_TAG = " · Premium"

/** [text], tagged Premium when [live] is false. */
internal fun tagged(text: String, live: Boolean) = if (live) text else text + PREMIUM_TAG

/**
 * A tonal button that does nothing (#296): Lite's Premium feature, inert and not dimmed. Drawn as the
 * button is, but with no click, so a tap neither ripples nor acts.
 */
@Composable
internal fun InertButton(label: String, modifier: Modifier = Modifier) {
    Surface(
        shape = ButtonDefaults.shape,
        color = MaterialTheme.colorScheme.secondaryContainer,
        contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
        modifier = modifier,
    ) {
        Row(
            Modifier.heightIn(min = ButtonDefaults.MinHeight).padding(ButtonDefaults.ContentPadding),
            horizontalArrangement = Arrangement.Center,
            verticalAlignment = Alignment.CenterVertically,
        ) { Text(label, style = MaterialTheme.typography.labelLarge) }
    }
}

// ------------------------------------------------------------------------------------ setup

/**
 * The first run (screen 1): what the app needs, each with its fix: Garmin Connect, a watch paired
 * there, Ferrata on it; then notifications, asked in context. Comes back when something goes missing.
 */
@Composable
fun SetupScreen(
    link: LinkState,
    notifications: Notifications,
    onGetGarminConnect: () -> Unit,
    onOpenGarminConnect: () -> Unit,
    onGetFerrata: () -> Unit,
    onNotifications: () -> Unit,
    onContinue: () -> Unit,
    canContinue: Boolean,
) {
    Scaffold { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(Gutter),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(stringResource(R.string.app_name), style = MaterialTheme.typography.headlineLarge)
            Text(stringResource(R.string.tagline), style = MaterialTheme.typography.bodyLarge)
            Spacer(Modifier.height(8.dp))
            Text(stringResource(R.string.needs), style = MaterialTheme.typography.titleMedium)

            val gcm = link.garminConnect
            val gcmOk = gcm == GarminConnect.READY
            Requirement(
                ok = gcmOk,
                unknown = gcm == GarminConnect.CHECKING || gcm == GarminConnect.RECONNECTING,
                title = "Garmin Connect",
                detail = when (gcm) {
                    GarminConnect.READY -> "Installed. Ferrata hears your watch through it"
                    GarminConnect.UPGRADE_NEEDED -> "Needs an update. Ferrata hears your watch through it"
                    GarminConnect.ERROR -> "Not answering. Open it once, then check again"
                    GarminConnect.CHECKING -> "Checking…"
                    GarminConnect.RECONNECTING -> "Restarting. Ferrata reconnects when it's back"
                    GarminConnect.NOT_INSTALLED -> "Not installed. Ferrata hears your watch through it"
                },
                action = when (gcm) {
                    GarminConnect.NOT_INSTALLED, GarminConnect.UPGRADE_NEEDED -> "Get it" to onGetGarminConnect
                    GarminConnect.ERROR -> "Open" to onOpenGarminConnect
                    else -> null
                },
            )
            val watch = link.watches.firstOrNull { it.connected } ?: link.watches.firstOrNull()
            Requirement(
                ok = watch != null,
                unknown = !gcmOk,
                title = "A watch",
                detail = if (!gcmOk) "Needs Garmin Connect first"
                else watch?.let { "${it.name}, paired in Garmin Connect" } ?: "No watch paired in Garmin Connect",
                action = if (gcmOk && watch == null) "Pair" to onOpenGarminConnect else null,
            )
            val ferrata = FerrataRow.of(gcmOk, watch, link.ferrataWatch)
            Requirement(
                ok = ferrata.ok,
                unknown = ferrata.unknown,
                title = "Ferrata on the watch",
                detail = ferrata.detail,
                action = if (ferrata.getIt) "Get it" to onGetFerrata else null,
            )
            NotificationsRow(notifications, onNotifications)
            Text(
                stringResource(R.string.no_permissions),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Spacer(Modifier.height(8.dp))
            Button(onClick = onContinue, enabled = canContinue, modifier = Modifier.fillMaxWidth()) {
                Text("Continue")
            }
        }
    }
}

@Composable
private fun Requirement(ok: Boolean, unknown: Boolean, title: String, detail: String, action: Pair<String, () -> Unit>?) {
    val icon = if (ok) Icons.Filled.CheckCircle else Icons.Filled.Warning
    val tint = when {
        unknown -> MaterialTheme.colorScheme.outline
        ok -> okColor()
        else -> MaterialTheme.colorScheme.error
    }
    ItemRow(icon, tint, title, detail, action)
}

@Composable
private fun NotificationsRow(notifications: Notifications, onClick: () -> Unit) {
    when (notifications) {
        Notifications.ALLOWED -> ItemRow(
            Icons.Filled.CheckCircle, okColor(), "Notifications", "Allowed: you'll see when Ferrata listens", null,
        )
        Notifications.NOT_ASKED -> ItemRow(
            Icons.Filled.Notifications, MaterialTheme.colorScheme.primary, "Notifications",
            "To show when Ferrata listens, with a Stop button", "Allow" to onClick,
        )
        Notifications.REFUSED -> ItemRow(
            Icons.Filled.Notifications, MaterialTheme.colorScheme.outline, "Notifications",
            "Off: Ferrata still listens; its notice shows only under Active apps", "Settings" to onClick,
        )
    }
}

@Composable
private fun ItemRow(
    icon: ImageVector,
    tint: androidx.compose.ui.graphics.Color,
    title: String,
    detail: String,
    action: Pair<String, () -> Unit>?,
) {
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
        Icon(icon, contentDescription = null, tint = tint)
        Spacer(Modifier.width(16.dp))
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.titleSmall)
            Text(detail, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        action?.let { (label, onClick) -> TextButton(onClick = onClick) { Text(label) } }
    }
}

// ------------------------------------------------------------------------------------ climb

/**
 * The climb screen (screen 2): cards for a partner (#82, first, as the mock-up has it), the watch,
 * listening, the last cue, the sounds, and the watch's pages. The menu switches between Voice and
 * Sounds and opens Pages and About. With Ferrata (Lite) on the watch, Premium's features (the partner,
 * Say what's ahead, Ask by voice, Pages) are tagged Premium and inert (#296).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ClimbScreen(
    link: LinkState,
    settings: SettingsState,
    voice: Voice?,
    pages: PagesState,
    notifications: Notifications,
    onListen: () -> Unit,
    onStop: () -> Unit,
    onSettings: ((SettingsState) -> SettingsState) -> Unit,
    onTest: (Moment) -> Unit,
    onTestAhead: () -> Unit,
    onNotifications: () -> Unit,
    onPages: () -> Unit,
    onAbout: () -> Unit,
    ask: AskByVoice = AskByVoice(),
    partner: PartnerCard = PartnerCard(),
) {
    var menu by remember { mutableStateOf(false) }
    val edition = link.edition
    val pagesLive = PhoneFeature.PAGES.shownFor(edition)
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.app_name)) },
                actions = {
                    IconButton(onClick = { menu = true }) { Icon(Icons.Filled.MoreVert, contentDescription = "Menu") }
                    DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                        CueStyle.entries.forEach { style ->
                            DropdownMenuItem(
                                text = { Text(style.label) },
                                leadingIcon = { RadioButton(selected = settings.style == style, onClick = null) },
                                onClick = {
                                    onSettings { it.copy(style = style) }
                                    menu = false
                                },
                            )
                        }
                        HorizontalDivider()
                        if (pagesLive) {
                            DropdownMenuItem(text = { Text("Pages") }, onClick = {
                                menu = false
                                onPages()
                            })
                        } else {
                            // Inert, not dimmed (#296): a menu item's look, with no click.
                            Row(
                                Modifier.fillMaxWidth().heightIn(min = 48.dp).padding(horizontal = 12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) { Text(tagged("Pages", live = false), style = MaterialTheme.typography.labelLarge) }
                        }
                        DropdownMenuItem(text = { Text("About") }, onClick = {
                            menu = false
                            onAbout()
                        })
                    }
                },
            )
        },
    ) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(horizontal = Gutter),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            PartnerCardView(partner, PhoneFeature.PARTNER.shownFor(edition), link.listening, demo = edition == Edition.DEMO)
            WatchCard(link)
            ListenCard(link.listening, notifications, onListen, onStop, onNotifications)
            LastCueCard(link)
            SoundsCard(settings, voice, PhoneFeature.SAY_AHEAD.shownFor(edition), onSettings, onTest, onTestAhead) {
                AskByVoiceRow(settings, ask, PhoneFeature.VOICE.shownFor(edition))
            }
            PagesCard(pages, pagesLive, onPages)
            Spacer(Modifier.height(Gutter))
        }
    }
}

@Composable
internal fun FerrataCard(content: @Composable () -> Unit) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
    ) { Column(Modifier.padding(Gutter), verticalArrangement = Arrangement.spacedBy(8.dp)) { content() } }
}

@Composable
private fun WatchCard(link: LinkState) {
    val watch = link.watches.firstOrNull { it.running } ?: link.watches.firstOrNull { it.connected }
        ?: link.watches.firstOrNull()
    FerrataCard {
        Text(watch?.name ?: "No watch", style = MaterialTheme.typography.titleMedium)
        val (chip, detail) = when {
            watch == null -> "No watch" to "Pair a watch in Garmin Connect"
            watch.running -> "Connected" to "${watch.runningApp!!.label} is open on the watch"
            watch.connected -> "Not running" to "Open Ferrata on the watch: cues start then"
            else -> "Not reachable" to "Out of range or Bluetooth off. Cues resume when it's back"
        }
        Text(
            chip,
            style = MaterialTheme.typography.labelLarge,
            color = if (watch?.running == true) okColor() else MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Text(detail, style = MaterialTheme.typography.bodyMedium)
    }
}

@Composable
private fun ListenCard(
    listening: Boolean,
    notifications: Notifications,
    onListen: () -> Unit,
    onStop: () -> Unit,
    onNotifications: () -> Unit,
) {
    FerrataCard {
        Text(if (listening) "Listening" else "Not listening", style = MaterialTheme.typography.titleMedium)
        Text(
            if (listening) "Cues sound with the screen off. Stops after the climb is saved."
            else "Start before the climb: then cues sound with the screen off.",
            style = MaterialTheme.typography.bodyMedium,
        )
        if (listening) {
            OutlinedButton(onClick = onStop, modifier = Modifier.fillMaxWidth()) { Text("Stop listening") }
            if (notifications != Notifications.ALLOWED) {
                TextButton(onClick = onNotifications) {
                    Text("Notifications are off: the Stop button is under Active apps in the shade.")
                }
            }
        } else {
            Button(onClick = onListen, modifier = Modifier.fillMaxWidth()) {
                Icon(Icons.Filled.PlayArrow, contentDescription = null)
                Spacer(Modifier.width(8.dp))
                Text("Listen during the climb")
            }
        }
    }
}

/**
 * The watch's pages (#235): how many are on, whether the list waits to be sent, and Pages. Not [live]
 * (Ferrata, Lite, on the watch, #296): Lite takes no list, so the card says where its pages are set,
 * and its button is tagged Premium and inert.
 */
@Composable
private fun PagesCard(pages: PagesState, live: Boolean, onPages: () -> Unit) {
    FerrataCard {
        Text("PAGES ON THE WATCH", style = MaterialTheme.typography.labelMedium)
        if (!live) {
            Text("Set in Garmin Connect", style = MaterialTheme.typography.titleMedium)
            Text(
                "Turn Ferrata's pages on or off in its settings in Garmin Connect",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            InertButton(tagged("Choose and order the pages", live = false), Modifier.fillMaxWidth())
            return@FerrataCard
        }
        Text(pages.list.joinToString("  "), style = MaterialTheme.typography.titleMedium)
        Text(
            if (pages.pending) "Waiting to go to the watch" else "On the watch, in this order",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        FilledTonalButton(onClick = onPages, modifier = Modifier.fillMaxWidth()) { Text("Choose and order the pages") }
    }
}

@Composable
private fun LastCueCard(link: LinkState) {
    val last = link.lastCue
    FerrataCard {
        if (last == null) {
            Text("LAST CUE", style = MaterialTheme.typography.labelMedium)
            Text("None yet", style = MaterialTheme.typography.titleMedium)
            Text(
                "The watch sends one at the head offer, a landmark, a start, a pause, a save.",
                style = MaterialTheme.typography.bodyMedium,
            )
            return@FerrataCard
        }
        val at = DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(last.atMillis))
        // A question asked (#232): ASKED, what asked it, and the answer.
        val head = if (last.label == LastCue.ASKED) "ASKED · $at" else "LAST CUE · ${last.label} · $at"
        Text(head, style = MaterialTheme.typography.labelMedium)
        Text(last.words, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        Text(last.outcome, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

/**
 * The Sounds card. Not [aheadLive] (Ferrata, Lite, on the watch, #296): Say what's ahead and its test
 * are tagged Premium and inert, the switch shown off, as Lite sends no spoken cues.
 */
@Composable
private fun SoundsCard(
    settings: SettingsState,
    voice: Voice?,
    aheadLive: Boolean,
    onSettings: ((SettingsState) -> SettingsState) -> Unit,
    onTest: (Moment) -> Unit,
    onTestAhead: () -> Unit,
    askByVoice: @Composable () -> Unit = {},
) {
    FerrataCard {
        Text("Sounds", style = MaterialTheme.typography.titleMedium)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("Play cues on this phone", style = MaterialTheme.typography.bodyLarge)
                Text(
                    "The watch's own Sounds is separate",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            Switch(checked = settings.playOnPhone, onCheckedChange = { on -> onSettings { it.copy(playOnPhone = on) } })
        }
        // 231.3 A: the spoken cues (#231), off by default; the watch's Sounds row mutes them mid-climb.
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("Say what's ahead", style = MaterialTheme.typography.bodyLarge)
                Text(
                    tagged("Grades, exits, rests and dangers, before you reach them. Spoken in Sounds too", aheadLive),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            // Inert in Lite: no onCheckedChange, so it neither toggles nor dims.
            Switch(
                checked = aheadLive && settings.sayAhead,
                onCheckedChange = if (aheadLive) { on -> onSettings { it.copy(sayAhead = on) } } else null,
            )
        }
        askByVoice()
        Text(
            "As ${settings.style.label.lowercase()}: change it in the menu.",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        // The slider moves freely and stores its value when let go.
        var volume by remember(settings.volume) { mutableFloatStateOf(settings.volume.toFloat()) }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Slider(
                value = volume,
                onValueChange = { volume = it },
                onValueChangeFinished = { onSettings { it.copy(volume = volume.toInt()) } },
                valueRange = 0f..100f,
                modifier = Modifier.weight(1f),
            )
            Spacer(Modifier.width(12.dp))
            Text("${volume.toInt()} %", style = MaterialTheme.typography.labelLarge)
        }
        Text(
            "A share of the phone's ${settings.stream.label.lowercase()} volume",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Text("Play as", style = MaterialTheme.typography.titleSmall)
        Stream.entries.forEach { stream ->
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth().selectable(
                    selected = settings.stream == stream,
                    role = Role.RadioButton,
                    onClick = { onSettings { it.copy(stream = stream) } },
                ),
            ) {
                RadioButton(selected = settings.stream == stream, onClick = null)
                Spacer(Modifier.width(8.dp))
                Text(stream.label)
            }
        }
        // Spoken cues are words in either style, so without a voice they too play as a tone.
        val noVoice = (settings.style == CueStyle.VOICE || (aheadLive && settings.sayAhead)) && voice == Voice.UNAVAILABLE
        SoundNotes.of(settings.stream, rememberSoundState(settings.stream, settings.style), noVoice).forEach { note ->
            Row(verticalAlignment = Alignment.Top) {
                Icon(Icons.Filled.Info, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(note, style = MaterialTheme.typography.bodySmall)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilledTonalButton(onClick = { onTest(Moment.HEAD_OFFER) }, modifier = Modifier.weight(1f)) {
                Text("Test prompt")
            }
            FilledTonalButton(onClick = { onTest(Moment.STARTED) }, modifier = Modifier.weight(1f)) {
                Text("Test confirm")
            }
        }
        if (aheadLive) {
            FilledTonalButton(onClick = onTestAhead, modifier = Modifier.fillMaxWidth()) { Text("Test what's ahead") }
        } else {
            InertButton(tagged("Test what's ahead", live = false), Modifier.fillMaxWidth())
        }
    }
}

/**
 * Ask by voice's state and actions for the Sounds card (#232): whether it can listen and the offline
 * pack ([VoiceInfo]), a headset connected, the microphone refused, and what the switch, the pack's
 * download and Android's settings do.
 */
data class AskByVoice(
    val info: VoiceInfo = VoiceInfo(),
    val headset: Boolean = false,
    val refused: Boolean = false,
    val onSwitch: (Boolean) -> Unit = {},
    val onDownload: (() -> Unit)? = null,
    val onAppSettings: () -> Unit = {},
    /** The optional model (#308), below the pack. */
    val model: AskModel = AskModel(),
)

/**
 * 232.7 A: Ask by voice in the Sounds card, off by default; turning it on asks for the microphone.
 * While on, the microphone it listens with and the offline English pack, with its download where
 * Android offers one (13 and later). Not [live] (Ferrata, Lite, on the watch): tagged Premium and
 * inert, the switch shown off, as the other Premium features (#296).
 */
@Composable
private fun AskByVoiceRow(settings: SettingsState, ask: AskByVoice, live: Boolean) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text("Ask by voice", style = MaterialTheme.typography.bodyLarge)
            Text(
                tagged("On the watch, Start, then Ask and Speak, while the app listens", live),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Switch(
            checked = live && settings.askByVoice,
            onCheckedChange = if (live) ask.onSwitch else null,
        )
    }
    if (!live) return
    if (ask.refused && !settings.askByVoice) {
        Note("It needs the microphone: allow it in Android's settings, then turn it on.")
        TextButton(onClick = ask.onAppSettings) { Text("Open Android's settings") }
        return
    }
    if (!settings.askByVoice) return
    when (ask.info.ready) {
        VoiceReady.OLD_ANDROID -> Note("Needs Android 12 or later, for speech recognition on the phone.")
        VoiceReady.NO_MICROPHONE -> {
            Note("The microphone is not allowed: allow it in Android's settings.")
            TextButton(onClick = ask.onAppSettings) { Text("Open Android's settings") }
        }
        else -> {
            Note(
                if (ask.headset) "Listens with the headset's microphone" else "Listens with this phone's microphone, a headset's when one is connected. The voice stays on the phone",
            )
            when (ask.info.pack) {
                Pack.INSTALLED -> Note("Offline English installed")
                Pack.UNKNOWN -> Note("Needs offline English: Android installs it with its speech recognition")
                Pack.MISSING -> {
                    Note("Offline English needed: Speak says so until it is installed")
                    ask.onDownload?.let { download ->
                        FilledTonalButton(onClick = download, modifier = Modifier.fillMaxWidth()) { Text("Download English (about 40 MB)") }
                    }
                }
            }
            ModelRow(ask.model)
        }
    }
}

@Composable
internal fun Note(text: String) {
    Row(verticalAlignment = Alignment.Top) {
        Icon(Icons.Filled.Info, contentDescription = null, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(8.dp))
        Text(text, style = MaterialTheme.typography.bodySmall)
    }
}

/**
 * Do Not Disturb, the ringer and the headphones the cues play to, as state (#249), so the Sounds
 * card's notes never go stale. Read when the screen starts, when [stream] or [style] changes, and whenever the window gets the
 * focus back: Do Not Disturb is mostly switched in the quick settings, whose shade takes the focus
 * while open, and the interruption filter's broadcast reaches only apps with Do Not Disturb access
 * (Android 10 and later), which this app does not ask for. While the screen is visible (paused too,
 * as in split screen or under a dialog), the ringer's broadcast, the interruption filter's where it
 * comes, and an audio device callback keep it current.
 */
@Composable
private fun rememberSoundState(stream: Stream, style: CueStyle): SoundState {
    val context = LocalContext.current
    var state by remember { mutableStateOf(readSoundState(context, stream, style)) }
    val windowInfo = LocalWindowInfo.current
    LaunchedEffect(windowInfo, context, stream, style) {
        snapshotFlow { windowInfo.isWindowFocused }.collect { focused ->
            if (focused) state = readSoundState(context, stream, style)
        }
    }
    LifecycleStartEffect(context, stream, style) {
        val refresh = { state = readSoundState(context, stream, style) }
        refresh()
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = refresh()
        }
        val filter = IntentFilter().apply {
            addAction(NotificationManager.ACTION_INTERRUPTION_FILTER_CHANGED)
            addAction(AudioManager.RINGER_MODE_CHANGED_ACTION)
        }
        ContextCompat.registerReceiver(context, receiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED)
        val audio = context.getSystemService(AudioManager::class.java)
        val devices = object : AudioDeviceCallback() {
            override fun onAudioDevicesAdded(added: Array<out AudioDeviceInfo>) = refresh()
            override fun onAudioDevicesRemoved(removed: Array<out AudioDeviceInfo>) = refresh()
        }
        audio.registerAudioDeviceCallback(devices, Handler(Looper.getMainLooper()))
        onStopOrDispose {
            context.unregisterReceiver(receiver)
            audio.unregisterAudioDeviceCallback(devices)
        }
    }
    return state
}

private fun readSoundState(context: Context, stream: Stream, style: CueStyle): SoundState {
    val dnd = context.getSystemService(NotificationManager::class.java)
        .currentInterruptionFilter.let { it != NotificationManager.INTERRUPTION_FILTER_ALL && it != NotificationManager.INTERRUPTION_FILTER_UNKNOWN }
    val audio = context.getSystemService(AudioManager::class.java)
    val ringer = when (audio.ringerMode) {
        AudioManager.RINGER_MODE_SILENT -> Ringer.SILENT
        AudioManager.RINGER_MODE_VIBRATE -> Ringer.VIBRATE
        else -> Ringer.NORMAL
    }
    fun output(device: AudioDeviceInfo) = Output(device.type, device.productName?.toString())
    val route = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        audio.getAudioDevicesForAttributes(cueAttributes(stream, style)).map(::output)
    } else {
        null
    }
    val connected = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS).map(::output)
    return SoundState(dnd, ringer, SoundNotes.playingTo(route, connected))
}

// ------------------------------------------------------------------------------------ about

/** About (screen 5): the version, what the app listens to, and the permissions it uses. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AboutScreen(version: String, notifications: Notifications, onBack: () -> Unit, onCheckSetup: () -> Unit) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("About") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                    }
                },
            )
        },
    ) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(horizontal = Gutter),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            AboutRow("Ferrata $version", "Closed testing")
            AboutRow("Listens to", "Ferrata Premium, Ferrata and Ferrata Demo on the watch, and the store betas of the last two")
            // #296: where Premium is, and what it adds; the phone app itself unlocks nothing.
            AboutRow(
                "Ferrata Premium",
                "Ferrata, free, has its cues played here. Ferrata Premium, in Garmin's Connect IQ store, adds " +
                    "Say what's ahead, the Pages screen, the phone's battery on the watch and climbing with a partner. " +
                    "Ferrata Demo shows them all",
            )
            AboutRow(
                "Notifications",
                when (notifications) {
                    Notifications.ALLOWED -> "Allowed"
                    Notifications.REFUSED -> "Off: the listening notice shows under Active apps"
                    Notifications.NOT_ASKED -> "Not asked yet"
                },
            )
            AboutRow("Listening in the background", "A foreground service (connected device) while listening")
            AboutRow(
                "Climbing with a partner",
                "Nearby devices, asked when you first find a partner: your name and vertical speed go phone to phone, " +
                    "encrypted, to the partner you accepted. Up to Android 12L, Android asks for location for it; Ferrata never reads it",
            )
            AboutRow("Not used", "Your location, contacts, the internet")
            OutlinedButton(onClick = onCheckSetup) { Text("Check the setup again") }
        }
    }
}

@Composable
private fun AboutRow(title: String, detail: String) {
    Column {
        Text(title, style = MaterialTheme.typography.titleSmall)
        Text(detail, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}
