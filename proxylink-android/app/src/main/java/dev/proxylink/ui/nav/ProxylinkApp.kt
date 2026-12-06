package dev.proxylink.ui.nav
import dev.proxylink.ui.components.AppTextButton
import dev.proxylink.ui.components.AppDialog
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding

import androidx.compose.animation.core.tween
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.annotation.StringRes
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import dev.proxylink.R
import dev.proxylink.ui.theme.UiStore
import dev.proxylink.core.AuthPurpose
import dev.proxylink.core.Link
import dev.proxylink.core.NfcShare
import dev.proxylink.core.PhoneLink
import dev.proxylink.ui.screens.PhoneLinkHost
import dev.proxylink.ui.screens.NfcReceiveHost
import dev.proxylink.ui.screens.NfcSendScreen
import dev.proxylink.ui.components.AuthUnavailableDialog
import dev.proxylink.ui.components.rememberAuthGuard
import dev.proxylink.ui.components.fmtSize
import dev.proxylink.ui.screens.DashboardScreen
import dev.proxylink.ui.screens.NfcScreen
import dev.proxylink.ui.screens.ScannerScreen
import dev.proxylink.ui.screens.SettingsScreen
import dev.proxylink.ui.screens.SettingsSection
import dev.proxylink.ui.screens.ShareConfirm
import dev.proxylink.ui.screens.ShareScreen
import dev.proxylink.ui.components.LocalShareFlow
import dev.proxylink.ui.components.PendingShare
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import dev.proxylink.ui.components.AppBackdrop
import dev.proxylink.ui.components.GlassLevel
import dev.proxylink.ui.components.LocalBottomBarInset
import dev.proxylink.ui.components.captureContent
import dev.proxylink.ui.components.glass
import androidx.compose.ui.unit.dp

private const val ROUTE_SCAN = "scan"
private const val ROUTE_NFC = "nfc"
private const val ROUTE_NFC_SEND = "nfcsend"
private const val ROUTE_SHARE = "shareflow"
private const val ROUTE_SECTION = "settings/{section}"

enum class Tab(val route: String, @StringRes val label: Int, val icon: ImageVector) {
    DASHBOARD("dashboard", R.string.tab_dashboard, Icons.Rounded.Home),
    SHARE("share", R.string.tab_share, Icons.Rounded.Share),
    SETTINGS("settings", R.string.settings, Icons.Rounded.Settings),
}

private fun NavHostController.openTab(tab: Tab) = navigate(tab.route) {
    popUpTo(Tab.DASHBOARD.route) { saveState = true }
    launchSingleTop = true
    restoreState = true
}

@Composable
fun ProxylinkApp() {
    val nav = rememberNavController()
    val appCtx = androidx.compose.ui.platform.LocalContext.current.applicationContext
    val current = nav.currentBackStackEntryAsState().value?.destination?.route

    // the sharing step of the app is opened through this, so the tiles and the share tab do not need to know the navigation
    // the background (and the backdrop of the glass surfaces) is drawn behind the whole app, so the scaffold itself is transparent
    CompositionLocalProvider(LocalShareFlow provides { nav.navigate(ROUTE_SHARE) }) {
    AppBackdrop {
    Scaffold(
        containerColor = androidx.compose.ui.graphics.Color.Transparent,
        bottomBar = {
            if (current != null && current != ROUTE_SCAN && current != ROUTE_NFC && current != ROUTE_NFC_SEND && current != ROUTE_SHARE) {
                // the navigation bar is OPAQUE (the surface color of the theme, a thin line on top); nothing shows through it and the
                // screens end above it
                // PROXYglass "Spoj": the same three tabs, the same targets and the same selection rule, drawn by ProxyNavBar
                val tabs = Tab.entries
                dev.proxylink.ui.components.ProxyNavBar(
                    items = tabs.map { dev.proxylink.ui.components.NavBarItem(it.icon, stringResource(it.label)) },
                    selected = tabs.indexOfFirst { current == it.route || current.startsWith(it.route + "/") },
                    onSelect = { nav.openTab(tabs[it]) },
                )
            }
        },
    ) { padding ->
      // the bottom bar is opaque and the screens end above it (the scaffold padding), so they need no extra room at the end of their scrolling
      val ld = androidx.compose.ui.platform.LocalLayoutDirection.current
      val riseTo = (8 * androidx.compose.ui.platform.LocalDensity.current.density).toInt()
      CompositionLocalProvider(LocalBottomBarInset provides 0.dp) {
        NavHost(
            navController = nav,
            // the screen the app opens on is a safe preference (settings file or default)
            startDestination = remember { when (Link.prefs.startScreen) { "share" -> Tab.SHARE.route; "settings" -> Tab.SETTINGS.route; else -> Tab.DASHBOARD.route } },
            modifier = Modifier
                .padding(start = padding.calculateStartPadding(ld), top = padding.calculateTopPadding(), end = padding.calculateEndPadding(ld),
                    bottom = padding.calculateBottomPadding()),
            // with "remove animations" on in the system the screens change at once
            // final spec 9: a screen enters with a fade and a rise of 8 dp in 200 ms, leaves in 120 ms
            enterTransition = { if (UiStore.animations) fadeIn(tween(200, easing = dev.proxylink.ui.theme.Spoj.Standard)) + slideInVertically(tween(200, easing = dev.proxylink.ui.theme.Spoj.Standard)) { riseTo } else EnterTransition.None },
            exitTransition = { if (UiStore.animations) fadeOut(tween(120)) else ExitTransition.None },
            popEnterTransition = { if (UiStore.animations) fadeIn(tween(200, easing = dev.proxylink.ui.theme.Spoj.Standard)) + slideInVertically(tween(200, easing = dev.proxylink.ui.theme.Spoj.Standard)) { riseTo } else EnterTransition.None },
            popExitTransition = { if (UiStore.animations) fadeOut(tween(120)) else ExitTransition.None },
        ) {
            composable(Tab.DASHBOARD.route) {
                DashboardScreen(
                    onScan = { nav.navigate(ROUTE_SCAN) }, onNfc = { nav.navigate(ROUTE_NFC) },
                    // a phone nearby: closing the send or receive screen pops back to where it was opened from
                    onNearbySend = { nav.navigate(ROUTE_NFC_SEND) }, onNearbyReceive = { nav.navigate(ROUTE_NFC) },
                )
            }
            composable(Tab.SHARE.route) { ShareScreen() }
            composable(ROUTE_NFC_SEND) { NfcSendScreen(onClose = { nav.popBackStack() }) }
            // the sharing step for what was picked in the app (dashboard tiles, share tab); after a process death nothing is pending and it closes
            composable(ROUTE_SHARE) {
                if (!PendingShare.hasContent) LaunchedEffect(Unit) { nav.popBackStack() }
                else ShareConfirm(PendingShare.uris, PendingShare.text, null, onDone = { PendingShare.clear(); nav.popBackStack() }, inApp = true)
            }
            composable(Tab.SETTINGS.route) { SettingsScreen(onOpen = { nav.navigate("settings/$it") }) }
            composable(ROUTE_SECTION) { entry ->
                SettingsSection(
                    section = entry.arguments?.getString("section") ?: "",
                    onBack = { nav.popBackStack() },
                    onScan = { nav.navigate(ROUTE_SCAN) },
                    onOpen = { nav.navigate("settings/$it") },
                )
            }
            composable(ROUTE_NFC) {
                NfcScreen(
                    onClose = { nav.popBackStack() },
                    onScan = { nav.popBackStack(); nav.navigate(ROUTE_SCAN) },
                )
            }
            composable(ROUTE_SCAN) {
                ScannerScreen(
                    // the qr code of an image offer from another phone starts the receiving dialog, the qr code of a phone that wants to pair starts the pairing, any other code is the pairing code of a pc
                    onResult = { raw ->
                        val ticket = NfcShare.Ticket.fromQr(raw)
                        val phone = PhoneLink.ticketFromQr(raw)
                        if (ticket != null) { NfcShare.beginReceive(appCtx, ticket); nav.popBackStack(); true }
                        else if (phone != null) { PhoneLink.beginJoin(appCtx, phone); nav.popBackStack(); true }
                        else Link.pairFromQr(raw)
                    },
                    onClose = { nav.popBackStack() },
                )
            }
        }
      }
    }
    }
    }

    // explains why an action was not done when verification was needed and the system cannot offer it
    AuthUnavailableDialog()
    NfcReceiveHost()
    PhoneLinkHost()

    // a request that needs approval (when "accept automatically" is off), shown on any screen
    val authGuard = rememberAuthGuard()
    Link.requests.firstOrNull()?.let { r ->
        AppDialog(
            onDismissRequest = {},
            title = { Text(stringResource(R.string.incoming_from, r.from.ifBlank { Link.pcName })) },
            text = { Text(if (r.kind == "file") "${r.name} (${fmtSize(r.size)})" else stringResource(R.string.incoming_kind, r.kind, r.name)) },
            confirmButton = {
                AppTextButton(onClick = { if (r.unknown) authGuard.run(AuthPurpose.RECEIVE_UNKNOWN) { Link.accept(r) } else Link.accept(r) }) { Text(stringResource(R.string.accept)) }
            },
            dismissButton = { AppTextButton(onClick = { Link.deny(r) }) { Text(stringResource(R.string.deny)) } },
        )
    }
}
