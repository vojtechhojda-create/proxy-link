package dev.proxylink.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import dev.proxylink.R
import dev.proxylink.Widgets
import dev.proxylink.core.LauncherIcon
import dev.proxylink.core.Link
import dev.proxylink.ui.components.*
import dev.proxylink.ui.theme.*

// settings > appearance: one page, no subpages. theme, dark / light / system, font, interface look and the app icon.
// everything here changes only the look; devices, history and security settings are never touched

private fun syncIcon(ctx: android.content.Context) = LauncherIcon.apply(ctx, Link.prefs.paletteIcon, Link.prefs.palette)

@Composable
fun AppearanceSection(onBack: () -> Unit) {
    val ctx = LocalContext.current
    var confirmReset by remember { mutableStateOf(false) }
    var iconByPalette by remember { mutableStateOf(Link.prefs.paletteIcon) }

    SubScreen(stringResource(R.string.title_appearance), onBack) {
        // the dashboard tiles are edited here and only here
        DashboardLayoutFiles()

        // ---- theme and mode: dark / light / system is its own choice, not a part of the theme ----
        val dark = PaletteStore.mode.isDark(androidx.compose.foundation.isSystemInDarkTheme())
        val themes = Palettes.all + CustomThemes.items.map { it.toPalette() }
        Panel(title = stringResource(R.string.look_group_theme)) {
            DropdownRow(
                stringResource(R.string.look_theme), themes.map { it.label }, themes.indexOfFirst { it.name == PaletteStore.current.name }.coerceAtLeast(0),
                onSelect = { i ->
                    val p = themes[i]
                    PaletteStore.select(p); Link.prefs.palette = p.name
                    // an imported theme may carry corners and density (fixed values only); they are applied like the user had chosen them
                    CustomThemes.items.firstOrNull { it.paletteName == p.name }?.let { t ->
                        ShapeStyle.entries.firstOrNull { it.key == t.corners }?.let { ShapeStore.select(it); Link.prefs.shape = it.key }
                        UiDensity.entries.firstOrNull { it.key == t.density }?.let { UiStore.selectDensity(it); Link.prefs.uiDensity = it.key }
                    }
                    Widgets.updateAll(ctx); syncIcon(ctx)
                },
            )
            DropdownRow(
                stringResource(R.string.mode_title),
                ThemeMode.entries.map { m -> stringResource(when (m) { ThemeMode.SYSTEM -> R.string.mode_system; ThemeMode.LIGHT -> R.string.mode_light; ThemeMode.DARK -> R.string.mode_dark }) },
                ThemeMode.entries.indexOf(PaletteStore.mode),
                onSelect = { i -> val m = ThemeMode.entries[i]; PaletteStore.selectMode(m); Link.prefs.themeMode = m.key; Widgets.updateAll(ctx) },
            )
            SwitchRow(stringResource(R.string.icon_by_palette), iconByPalette) {
                iconByPalette = it; Link.prefs.paletteIcon = it; syncIcon(ctx)
            }
            Spacer(Modifier.height(8.dp))
            Surface(color = MaterialTheme.colorScheme.background, shape = MaterialTheme.shapes.medium, border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)) { MiniPreview() }
        }

        // ---- background and glass: choices only, the details can come from a theme file ----
        Panel(title = stringResource(R.string.bg_group)) {
            DropdownRow(
                stringResource(R.string.bg_title),
                listOf(stringResource(R.string.bg_type_solid), stringResource(R.string.bg_type_gradient)),
                BackgroundType.entries.indexOf(BackgroundStore.type),
                onSelect = { i -> val t = BackgroundType.entries[i]; BackgroundStore.selectType(t); Link.prefs.bgType = t.key },
            )
            if (BackgroundStore.type == BackgroundType.GRADIENT) {
                DropdownRow(
                    stringResource(R.string.bg_colors_title),
                    listOf(stringResource(R.string.bg_colors_theme), stringResource(R.string.bg_colors_primary), stringResource(R.string.bg_colors_secondary)),
                    BackgroundColors.entries.indexOf(BackgroundStore.colors),
                    onSelect = { i -> val c = BackgroundColors.entries[i]; BackgroundStore.selectColors(c); Link.prefs.bgColors = c.key },
                )
                SegmentedChoice(
                    stringResource(R.string.bg_intensity),
                    listOf(R.string.bg_i_1, R.string.bg_i_2, R.string.bg_i_3, R.string.bg_i_4).map { stringResource(it) },
                    BackgroundStore.intensity,
                ) { BackgroundStore.selectIntensity(it); Link.prefs.bgIntensity = it }
                SwitchRow(stringResource(R.string.bg_animate), BackgroundStore.animate) { BackgroundStore.selectAnimate(it); Link.prefs.bgAnimate = it }
            }
            // the glass quality choice is gone from the UI: the final look has no glass, blur or lens. stored values and the glass_frame /
            // glass_button fields of theme files stay untouched (compatibility); nothing here changes them any more
        }

        // ---- font and text ----
        Panel(title = stringResource(R.string.look_group_text)) {
            val fonts = AppFont.entries
            val fontPreviewStyle = MaterialTheme.typography.bodyLarge
            DropdownRow(
                stringResource(R.string.look_font),
                fonts.map { f -> if (f == AppFont.SYSTEM) stringResource(R.string.font_system) else f.label },
                fonts.indexOf(FontStore.current),
                onSelect = { i -> FontStore.select(fonts[i]); Link.prefs.font = fonts[i].key },
                itemStyle = { i -> fontPreviewStyle.copy(fontFamily = fonts[i].pair().body) },
            )
            SegmentedChoice(
                stringResource(R.string.font_size_title), TextScales.map { "$it %" }, TextScales.indexOf(UiStore.textScale),
            ) { UiStore.selectTextScale(TextScales[it]); Link.prefs.textScale = TextScales[it] }
            DropdownRow(
                stringResource(R.string.font_mono_title),
                MonoFont.entries.map { m -> stringResource(if (m == MonoFont.BUNDLED) R.string.mono_bundled else R.string.mono_system) },
                MonoFont.entries.indexOf(UiStore.mono),
                onSelect = { i -> val m = MonoFont.entries[i]; UiStore.selectMono(m); Link.prefs.monoFont = m.key },
                itemStyle = { i -> MonoStyle.copy(fontFamily = if (MonoFont.entries[i] == MonoFont.SYSTEM) FontFamily.Monospace else MonoFamily) },
            )
        }

        // ---- interface look: corners, density, element size. every one is a segmented choice with named values ----
        Panel(title = stringResource(R.string.look_ui)) {
            val shapes = ShapeStyle.entries
            SegmentedChoice(
                stringResource(R.string.shape_title),
                shapes.map { stringResource(when (it) { ShapeStyle.SQUARE -> R.string.shape_square; ShapeStyle.DEFAULT -> R.string.shape_default; ShapeStyle.ROUND -> R.string.shape_round }) },
                shapes.indexOf(ShapeStore.current),
            ) { ShapeStore.select(shapes[it]); Link.prefs.shape = shapes[it].key }
            val densities = UiDensity.entries
            SegmentedChoice(
                stringResource(R.string.density_title),
                densities.map { stringResource(when (it) { UiDensity.COMPACT -> R.string.density_compact; UiDensity.DEFAULT -> R.string.density_default; UiDensity.COMFORTABLE -> R.string.density_comfortable }) },
                densities.indexOf(UiStore.density),
            ) { UiStore.selectDensity(densities[it]); Link.prefs.uiDensity = densities[it].key }
            val sizes = ElementSize.entries
            SegmentedChoice(
                stringResource(R.string.size_title),
                sizes.map { stringResource(when (it) { ElementSize.SMALL -> R.string.size_small; ElementSize.DEFAULT -> R.string.size_default; ElementSize.LARGE -> R.string.size_large }) },
                sizes.indexOf(UiStore.size),
            ) { UiStore.selectSize(sizes[it]); Link.prefs.elementSize = sizes[it].key }
        }
        // animations are not a switch of the app: they follow the system setting "remove animations"

        // imported json themes: import, list, preview, delete
        AddonsBlock()

        AppOutlinedButton(onClick = { confirmReset = true }, modifier = Modifier.fillMaxWidth()) { Text(stringResource(R.string.reset_look)) }
    }

    if (confirmReset) {
        AppDialog(
            onDismissRequest = { confirmReset = false },
            title = { Text(stringResource(R.string.reset_look_title)) },
            text = { Text(stringResource(R.string.reset_look_text)) },
            confirmButton = {
                AppTextButton(onClick = {
                    PaletteStore.select(Palettes.brand); Link.prefs.palette = Palettes.brand.name
                    PaletteStore.selectMode(ThemeMode.DARK); Link.prefs.themeMode = ThemeMode.DARK.key
                    FontStore.load("default"); Link.prefs.font = "default"
                    ShapeStore.load("default"); Link.prefs.shape = "default"
                    UiStore.selectTextScale(100); Link.prefs.textScale = 100
                    UiStore.selectDensity(UiDensity.DEFAULT); Link.prefs.uiDensity = UiDensity.DEFAULT.key
                    UiStore.selectSize(ElementSize.DEFAULT); Link.prefs.elementSize = ElementSize.DEFAULT.key
                    UiStore.selectMono(MonoFont.BUNDLED); Link.prefs.monoFont = MonoFont.BUNDLED.key
                    Link.prefs.paletteIcon = false; iconByPalette = false
                    BackgroundStore.selectType(BackgroundType.GRADIENT); Link.prefs.bgType = "gradient"
                    BackgroundStore.selectColors(BackgroundColors.THEME); Link.prefs.bgColors = "theme"
                    BackgroundStore.selectIntensity(1); Link.prefs.bgIntensity = 1
                    BackgroundStore.selectAnimate(false); Link.prefs.bgAnimate = false
                    Widgets.updateAll(ctx)
                    syncIcon(ctx)
                    confirmReset = false
                }) { Text(stringResource(R.string.reset_look_confirm)) }
            },
            dismissButton = { AppTextButton(onClick = { confirmReset = false }) { Text(stringResource(R.string.cancel)) } },
        )
    }
}




// a theme drawn small in one of its two variants, whatever theme is in use. nothing in it is a control
@Composable
fun ThemePreview(palette: Palette, dark: Boolean) {
    val v = palette.variant(dark)
    MaterialTheme(colorScheme = v.scheme, typography = MaterialTheme.typography, shapes = MaterialTheme.shapes) {
        CompositionLocalProvider(LocalLogoColors provides LogoColors(v.logoTile, v.logoLine)) {
            Surface(color = MaterialTheme.colorScheme.background, shape = MaterialTheme.shapes.medium, border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)) { MiniPreview() }
        }
    }
}

// logo, a panel with text, two button shapes and an error line, in the theme that is in use
@Composable
private fun MiniPreview() {
    val desc = stringResource(R.string.preview_desc)
    Column(
        Modifier.padding(12.dp).clearAndSetSemantics { contentDescription = desc },
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            ProxyLogo(size = 28.dp)
            Column {
                Text("ProxyLink", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onBackground)
                Text(stringResource(R.string.preview_status), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        Surface(color = MaterialTheme.colorScheme.surfaceContainer, shape = MaterialTheme.shapes.medium, border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant)) {
            Column(Modifier.fillMaxWidth().padding(UiStore.density.pad.dp)) {
                Text(stringResource(R.string.preview_panel), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurface)
                Text("192.168.0.12  a1b2c3", style = MonoStyle, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Surface(color = MaterialTheme.colorScheme.primary, shape = MaterialTheme.shapes.small) {
                Text(stringResource(R.string.preview_send), Modifier.padding(horizontal = 16.dp, vertical = 8.dp), style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onPrimary)
            }
            Surface(color = androidx.compose.ui.graphics.Color.Transparent, shape = MaterialTheme.shapes.small, border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline)) {
                Text(stringResource(R.string.cancel), Modifier.padding(horizontal = 16.dp, vertical = 8.dp), style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Default.ErrorOutline, contentDescription = null, modifier = Modifier.size(16.dp), tint = MaterialTheme.colorScheme.error)
            Text(stringResource(R.string.preview_error), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
        }
    }
}

