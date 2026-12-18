package io.github.wkusnierczyk.ferrata.ui

import android.os.SystemClock
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.wkusnierczyk.ferrata.partner.Confirm
import io.github.wkusnierczyk.ferrata.partner.Found
import io.github.wkusnierczyk.ferrata.partner.PartnerRules
import io.github.wkusnierczyk.ferrata.partner.PartnerState
import io.github.wkusnierczyk.ferrata.partner.Phase
import io.github.wkusnierczyk.ferrata.partner.Wire
import kotlinx.coroutines.delay

/**
 * The Partner card's state and actions (#82): the link ([io.github.wkusnierczyk.ferrata.partner.PartnerLink]),
 * the climber's name for partners, whether Google Play services is there, the permissions refused,
 * whether Android asks for location for them (up to 12L), and what each button does.
 */
data class PartnerCard(
    val state: PartnerState = PartnerState(),
    val name: String = "",
    val available: Boolean = true,
    val refused: Boolean = false,
    val location: Boolean = false,
    val onFind: (String) -> Unit = {},
    val onLookAgain: () -> Unit = {},
    val onPick: (Found) -> Unit = {},
    val onAccept: () -> Unit = {},
    val onCancel: () -> Unit = {},
    val onStop: () -> Unit = {},
    val onAppSettings: () -> Unit = {},
)

/**
 * Page 34's partner (#82; the mock-up `mocks/partner`, its steps 1 to 6): Climb with a partner and Find
 * a partner; the first time, the name a partner sees; the phones nearby to pick from; the four digits
 * to check, and Accept, on both phones; then whom the climber shares with, the partner's values and how
 * fresh they are, and Stop sharing. Only while the app listens: the link lives in the listening service.
 * Not [live] (Ferrata, Lite, on the watch, #296): tagged Premium and inert. With Ferrata Demo on the
 * watch ([demo]): inert too, as the demo's page 34 uses a made-up partner and sends no rates.
 */
@Composable
internal fun PartnerCardView(card: PartnerCard, live: Boolean, listening: Boolean, demo: Boolean = false) {
    val s = card.state
    var naming by rememberSaveable { mutableStateOf(false) }
    FerrataCard {
        Text("PARTNER", style = MaterialTheme.typography.labelMedium)
        when {
            !live || demo || s.phase == Phase.OFF && !naming -> Off(card, live, listening, demo) { naming = true }
            s.phase == Phase.OFF -> Naming(card.name, listening) { name ->
                naming = false
                card.onFind(name)
            }
            s.phase == Phase.LOOKING -> Looking(card)
            else -> Linked(card)
        }
    }
    s.confirm?.takeIf { live && !demo }?.let { ConfirmDialog(it, card) }
}

@Composable
private fun Off(card: PartnerCard, live: Boolean, listening: Boolean, demo: Boolean, onName: () -> Unit) {
    Text("Climb with a partner", style = MaterialTheme.typography.titleMedium)
    Text(
        tagged("Page 34 on your watch compares your vertical speed with your partner's, live. Phone to phone, no signal needed: keep within about 100 m", live),
        style = MaterialTheme.typography.bodyMedium,
    )
    Text(
        "You both need Ferrata Premium on the watch and this app, listening. Android phones only.",
        style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
    if (!live) {
        InertButton(tagged("Find a partner", live = false), Modifier.fillMaxWidth())
        return
    }
    if (demo) {
        Note("Ferrata Demo's page 34 uses a made-up partner: climbing with a real one needs Ferrata Premium.")
        InertButton("Find a partner", Modifier.fillMaxWidth())
        return
    }
    card.state.problem?.let { Note(it) }
    when {
        !card.available -> Note("Needs Google Play services, which this phone does not have.")
        card.refused -> {
            Note("It needs the Nearby devices permission${if (card.location) ", and location" else ""}: allow it in Android's settings.")
            TextButton(onClick = card.onAppSettings) { Text("Open Android's settings") }
        }
        !listening -> Note("Start listening first: the link lasts while the app listens.")
        else -> if (card.location) Note("Android needs location to find nearby phones; Ferrata does not read your location.")
    }
    Button(
        onClick = { if (card.name.isBlank()) onName() else card.onFind(card.name) },
        enabled = listening && card.available,
        modifier = Modifier.fillMaxWidth(),
    ) { Text("Find a partner") }
    if (card.name.isNotBlank()) {
        TextButton(onClick = onName, enabled = listening && card.available) { Text("Your name for partners: ${card.name}") }
    }
}

@Composable
private fun Naming(current: String, listening: Boolean, onNext: (String) -> Unit) {
    var name by rememberSaveable { mutableStateOf(current) }
    Text("Your name for partners", style = MaterialTheme.typography.titleMedium)
    OutlinedTextField(
        value = name,
        onValueChange = { name = it.take(Wire.NAME_MAX) },
        label = { Text("Name") },
        singleLine = true,
        modifier = Modifier.fillMaxWidth(),
    )
    Text(
        "Only the partner you link with sees it, once you both accept: it goes over your phones' encrypted link, " +
            "never in the search, where your phone shows only a random code. Their watch shows “partner”.",
        style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
    if (!listening) Note("Start listening first: the link lasts while the app listens.")
    Button(onClick = { onNext(Wire.name(name)) }, enabled = listening && Wire.name(name).isNotEmpty(), modifier = Modifier.fillMaxWidth()) {
        Text("Next")
    }
}

@Composable
private fun Looking(card: PartnerCard) {
    val s = card.state
    if (s.paused) {
        Text("Not looking", style = MaterialTheme.typography.titleMedium)
        Text(
            "Looking stops after a few minutes, or when you leave the app, to save the battery.",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Button(onClick = card.onLookAgain, modifier = Modifier.fillMaxWidth()) { Text("Look again") }
    } else {
        Row(verticalAlignment = Alignment.CenterVertically) {
            CircularProgressIndicator(Modifier.size(24.dp), strokeWidth = 3.dp)
            Spacer(Modifier.width(16.dp))
            Column(Modifier.weight(1f)) {
                Text("Looking for partners nearby", style = MaterialTheme.typography.titleMedium)
                Text(
                    "Ask your partner to tap Find a partner too, and pick the code their phone shows.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
    s.tag?.let { Text("Your phone shows as $it", style = MaterialTheme.typography.labelLarge) }
    s.problem?.let { Note(it) }
    s.found.forEach { found ->
        Row(verticalAlignment = Alignment.CenterVertically) {
            Initial(found.tag)
            Spacer(Modifier.width(16.dp))
            Text("Phone ${found.tag}", style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
            FilledTonalButton(onClick = { card.onPick(found) }, enabled = s.confirm == null) { Text("Climb with") }
        }
    }
    OutlinedButton(onClick = card.onStop, modifier = Modifier.fillMaxWidth()) { Text("Stop looking") }
}

@Composable
private fun Linked(card: PartnerCard) {
    val s = card.state
    val name = s.mate?.name ?: "your partner"
    // The freshness line moves on with the clock.
    var now by androidx.compose.runtime.remember { mutableLongStateOf(SystemClock.elapsedRealtime()) }
    LaunchedEffect(s.heard) {
        while (true) {
            now = SystemClock.elapsedRealtime()
            delay(5_000)
        }
    }
    val lost = s.phase == Phase.LOST
    val live = !lost && PartnerRules.live(s.heard, now)
    Row(verticalAlignment = Alignment.CenterVertically) {
        Initial(name)
        Spacer(Modifier.width(16.dp))
        Column {
            Text("Climbing with $name", style = MaterialTheme.typography.titleMedium)
            Text(
                PartnerRules.freshness(s.heard, lost, now),
                style = MaterialTheme.typography.labelLarge,
                color = if (live) okColor() else MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
    fun value(v: Int?) = v?.let { "$it m/h" } ?: "–"
    Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) {
        Column {
            Text("$name now", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(value(s.heard?.current), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        }
        Column {
            Text("$name's average", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(value(s.heard?.average), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        }
    }
    Text(
        if (lost) "Looking for $name's phone; it links again by itself."
        else "Shared with $name: your name once, when you linked, then your vertical speed, now and average, every 30 s.",
        style = MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
    OutlinedButton(onClick = card.onStop, modifier = Modifier.fillMaxWidth()) { Text("Stop sharing") }
}

/** Step 4: both phones ask; both must accept, once they show the same digits (82.2 A). */
@Composable
private fun ConfirmDialog(confirm: Confirm, card: PartnerCard) {
    AlertDialog(
        onDismissRequest = {},
        title = { Text("Climb with phone ${confirm.tag}?") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Check that your partner's phone shows the same four digits:")
                Text(confirm.digits, fontSize = 32.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.align(Alignment.CenterHorizontally))
                Text(
                    "Your partner sees your name, once, then your vertical speed now and on average, every 30 s until either of " +
                        "you finishes. You see the same of theirs. Nothing is kept or sent anywhere else.",
                    style = MaterialTheme.typography.bodySmall,
                )
                if (confirm.accepted) Note("Waiting for your partner to accept.")
            }
        },
        confirmButton = { TextButton(onClick = card.onAccept, enabled = !confirm.accepted) { Text("Accept") } },
        dismissButton = { TextButton(onClick = card.onCancel) { Text("Cancel") } },
    )
}

/** A partner's initial in a disc, as the mock's. */
@Composable
private fun Initial(name: String) {
    Box(
        Modifier.size(36.dp).background(MaterialTheme.colorScheme.primaryContainer, CircleShape),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            name.firstOrNull()?.uppercase() ?: "?",
            style = MaterialTheme.typography.titleMedium,
            color = MaterialTheme.colorScheme.onPrimaryContainer,
        )
    }
}
