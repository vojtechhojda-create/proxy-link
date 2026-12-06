package dev.proxylink.ui.screens

import dev.proxylink.ui.theme.ProxyTokens
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import dev.proxylink.R
import dev.proxylink.core.History
import dev.proxylink.ui.components.*

private val filters = listOf(
    "all" to R.string.filter_all, "text" to R.string.filter_text, "link" to R.string.filter_links,
    "file" to R.string.filter_files, "image" to R.string.filter_images,
)

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ShareScreen() {
    val actions = rememberSendActions()
    var filter by rememberSaveable { mutableStateOf("all") }
    val shown by remember { derivedStateOf { if (filter == "all") History.items.toList() else History.items.filter { it.type == filter } } }

    Column(Modifier.fillMaxSize().padding(horizontal = ProxyTokens.screenMargin, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(ProxyTokens.cardGap)) {
        ScreenHeader(stringResource(R.string.tab_share))
        SendButtons(actions)
        // the filters wrap onto more lines instead of scrolling sideways, so all of them are visible (also with a large font)
        // (the chips are 36 dp high inside a 48 dp touch area, so the rows need no gap: the visible gap is 12 dp and the touch areas never overlap)
        FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            filters.forEach { (key, label) ->
                AppFilterChip(selected = filter == key, onClick = { filter = key }, label = stringResource(label))
            }
        }
        LazyColumn(
            Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(8.dp),
            contentPadding = PaddingValues(bottom = 8.dp + LocalBottomBarInset.current),
        ) {
            if (shown.isEmpty()) item {
                StateNote(stringResource(R.string.nothing_here))
            }
            items(shown, key = { it.id }) { Box(Modifier.animateItem()) { HistoryRow(it, actions = true) } }
        }
    }
}
