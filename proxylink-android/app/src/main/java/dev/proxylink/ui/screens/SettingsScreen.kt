package dev.proxylink.ui.screens

import androidx.compose.foundation.layout.*
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import dev.proxylink.ui.theme.Spoj
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import dev.proxylink.R
import dev.proxylink.core.Link
import dev.proxylink.ui.components.NavRow
import dev.proxylink.ui.components.Panel
import dev.proxylink.ui.components.ScreenHeader
import dev.proxylink.ui.components.verticalScrollCompat
import dev.proxylink.ui.theme.PaletteStore

// top level: the sections, each one page without subpages
@Composable
fun SettingsScreen(onOpen: (String) -> Unit) {
    Column(
        Modifier.fillMaxSize().verticalScrollCompat().padding(horizontal = dev.proxylink.ui.theme.ProxyTokens.screenMargin, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        ScreenHeader(stringResource(R.string.settings))
        // the same eight pages as before, grouped under five captions; a row says what it opens, so it has no icon
        SettingsGroup(R.string.group_general) {
            NavRow(stringResource(R.string.title_language)) { onOpen("language") }
            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
            NavRow(stringResource(R.string.title_privacy)) { onOpen("privacy") }
            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
            NavRow(stringResource(R.string.title_notifications)) { onOpen("notifications") }
        }
        SettingsGroup(R.string.group_connection) {
            NavRow(stringResource(R.string.title_connection), "${Link.known.size}") { onOpen("connection") }
        }
        SettingsGroup(R.string.group_transfer) {
            NavRow(stringResource(R.string.title_phones)) { onOpen("phones") }
            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
            NavRow(stringResource(R.string.title_music)) { onOpen("music") }
            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
            NavRow(stringResource(R.string.title_screen)) { onOpen("screen") }
        }
        SettingsGroup(R.string.group_look) {
            NavRow(stringResource(R.string.title_appearance), PaletteStore.current.label) { onOpen("appearance") }
        }
        SettingsGroup(R.string.group_about) {
            NavRow(stringResource(R.string.title_about)) { onOpen("about") }
        }
    }
}

// a small caption over one panel of rows
@Composable
private fun SettingsGroup(caption: Int, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(stringResource(caption), style = MaterialTheme.typography.labelLarge, color = Spoj.colors.text2, modifier = Modifier.padding(start = 4.dp))
        Panel(content = content)
    }
}
