package io.github.wkusnierczyk.ferrata.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import io.github.wkusnierczyk.ferrata.voice.GEMMA
import io.github.wkusnierczyk.ferrata.voice.ModelInfo

/**
 * The optional model's state and actions for the Sounds card (#308): whether one is installed, an
 * import under way or failed, the switch, and what getting, picking and removing it do.
 */
data class AskModel(
    val info: ModelInfo = ModelInfo(),
    val on: Boolean = false,
    val onSwitch: (Boolean) -> Unit = {},
    val onGetIt: () -> Unit = {},
    val onPick: () -> Unit = {},
    val onRemove: () -> Unit = {},
)

/**
 * The model in Ask by voice (#308; the owner, 2026-12-18): installed, a switch, off until the climber
 * turns it on, and *Remove model*; not installed, what it adds, that Ask by voice works without it,
 * its size and how to get it (Hugging Face, in the browser), and a button to pick the downloaded file.
 */
@Composable
fun ModelRow(model: AskModel) {
    val info = model.info
    val importing = info.importing
    when {
        importing != null -> {
            Note("Checking and copying the model: ${(importing * 100).toInt()} %")
            LinearProgressIndicator(progress = { importing }, modifier = Modifier.fillMaxWidth())
        }
        info.installed -> {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("Understand more ways of asking", style = MaterialTheme.typography.bodyLarge)
                    Text(
                        "With Gemma, the model on this phone; the words stay here",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
                Switch(checked = model.on, onCheckedChange = model.onSwitch)
            }
            var confirm by remember { mutableStateOf(false) }
            TextButton(onClick = { confirm = true }) { Text("Remove model") }
            if (confirm) {
                AlertDialog(
                    onDismissRequest = { confirm = false },
                    title = { Text("Remove the model?") },
                    text = { Text("It frees about 304 MB. Ask by voice keeps its fixed phrases.") },
                    confirmButton = {
                        TextButton(onClick = {
                            confirm = false
                            model.onRemove()
                        }) { Text("Remove") }
                    },
                    dismissButton = { TextButton(onClick = { confirm = false }) { Text("Keep") } },
                )
            }
        }
        else -> {
            Note(
                "Optional: Gemma, a small language model from Google, can run on this phone and understand more ways " +
                    "of asking than the fixed phrases. Ask by voice works without it. It takes about 304 MB.",
            )
            Note(
                "To add it, on Hugging Face (a free account, and accept Gemma's terms there), download " +
                    "${GEMMA.name}, then pick the file here. The app checks it and keeps its own copy: the download " +
                    "can be deleted.",
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FilledTonalButton(onClick = model.onGetIt, modifier = Modifier.weight(1f)) { Text("Open Hugging Face") }
                FilledTonalButton(onClick = model.onPick, modifier = Modifier.weight(1f)) { Text("Pick the file") }
            }
        }
    }
    info.failed?.let {
        Spacer(Modifier.height(4.dp))
        Note(it.words)
    }
}
