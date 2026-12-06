package dev.proxylink.ui.screens

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.*
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.input.pointer.pointerInput
import dev.proxylink.core.DashboardLayout
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import dev.proxylink.R
import dev.proxylink.core.Capabilities
import dev.proxylink.core.Link
import dev.proxylink.core.LinkState
import dev.proxylink.ui.components.*

// the dashboard: this device and the connected one on top, under it the tiles of the available actions and an operation that is running right now.
// the tiles are edited right here (hold a tile; see DashboardTiles): while editing, a tap outside the tiles or the back gesture finishes it and the
// layout is saved. connecting fades between the two states instead of jumping
@Composable
fun DashboardScreen(onScan: () -> Unit, onNfc: () -> Unit, onNearbySend: () -> Unit, onNearbyReceive: () -> Unit) {
    var editing by rememberSaveable { mutableStateOf(false) }
    fun finish() { editing = false; DashboardLayout.commit() }
    BackHandler(enabled = editing) { finish() }
    // a tap that no tile or handle took (they consume their own) ends editing; scrolling is not a tap and still works
    Box(Modifier.fillMaxSize().pointerInput(editing) { if (editing) detectTapGestures(onTap = { finish() }) }) {
        Crossfade(targetState = Link.state == LinkState.CONNECTED, animationSpec = tween(200), label = "dashboard") { connected ->
            if (connected) ConnectedDashboard(onNearbySend, onNearbyReceive, editing) { editing = it }
            else NotConnectedScreen(onScan, onNfc, onNearbySend, onNearbyReceive, editing) { editing = it }
        }
    }
}

@Composable
private fun ConnectedDashboard(onNearbySend: () -> Unit, onNearbyReceive: () -> Unit, editing: Boolean, onEditChange: (Boolean) -> Unit) {
    val actions = rememberSendActions()
    Column(
        Modifier.fillMaxSize().verticalScrollCompat().padding(horizontal = dev.proxylink.ui.theme.ProxyTokens.screenMargin, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        ScreenHeader("proxylink")
        DeviceHeader()
        ActiveOperations(onNearbySend)
        DashboardTiles(actions, onNearbyReceive, editing, onEditChange)
        // why something is unavailable, in one line each: a blocked app signature, versions that do not fit together
        if (Link.transfersBlocked) StateNote(stringResource(R.string.id_blocked_note), NoteKind.ERROR)
        compatNote(Capabilities.compat)?.let { StateNote(stringResource(it)) }
    }
}
