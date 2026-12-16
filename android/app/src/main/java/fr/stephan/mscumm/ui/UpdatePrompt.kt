package fr.stephan.mscumm.ui

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import fr.stephan.mscumm.data.UpdateState
import fr.stephan.mscumm.data.Updater
import org.scummvm.scummvm.R

@Composable
fun updateStatus(state: UpdateState): String? = when (state) {
    UpdateState.Idle -> null
    UpdateState.Checking -> stringResource(R.string.mscumm_update_checking)
    UpdateState.UpToDate -> stringResource(R.string.mscumm_update_uptodate)
    is UpdateState.Available -> stringResource(R.string.mscumm_update_available, state.version)
    UpdateState.Downloading -> stringResource(R.string.mscumm_update_downloading)
    UpdateState.Failed -> stringResource(R.string.mscumm_update_failed)
}

/** Propose la nouvelle version dès qu'elle est trouvée. */
@Composable
fun UpdatePrompt() {
    val c = LocalFrdColors.current
    val ctx = LocalContext.current
    val state = Updater.state as? UpdateState.Available ?: return
    var dismissed by remember(state.version) { mutableStateOf(false) }
    if (dismissed) return

    AlertDialog(
        onDismissRequest = { dismissed = true },
        containerColor = c.raised,
        shape = RoundedCornerShape(FrdDimens.radiusPanel),
        title = { Text(stringResource(R.string.mscumm_update_title), color = c.text) },
        text = { Text(stringResource(R.string.mscumm_update_available, state.version), color = c.textMuted) },
        confirmButton = {
            TextButton(onClick = { Updater.install(ctx) }) {
                Text(stringResource(R.string.mscumm_update_install), color = c.accentText)
            }
        },
        dismissButton = {
            TextButton(onClick = { dismissed = true }) {
                Text(stringResource(R.string.mscumm_update_later), color = c.textMuted)
            }
        }
    )
}
