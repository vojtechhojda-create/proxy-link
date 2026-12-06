package dev.proxylink.ui.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import dev.proxylink.core.Prefs

// dark / light / follow the system. a separate setting, not part of the theme choice
enum class ThemeMode(val key: String) {
    SYSTEM("system"), LIGHT("light"), DARK("dark");

    fun isDark(systemDark: Boolean) = when (this) { SYSTEM -> systemDark; DARK -> true; LIGHT -> false }

    companion object { fun from(key: String?) = entries.firstOrNull { it.key == key } ?: DARK }
}

// one look of a theme: the color scheme and the two colors of the logo (one geometry, colors from here)
// [success] colors the "connected" state; unless a theme says otherwise it is the accent color, as before
class PaletteVariant(val scheme: ColorScheme, val logoTile: Color, val logoLine: Color, val success: Color = scheme.primary, val spoj: SpojColors? = null)

// a built-in theme has a dark and a light variant; which one is shown is decided by ThemeMode
data class Palette(val name: String, val label: String, val dark: PaletteVariant, val light: PaletteVariant, val effects: ThemeEffects = ThemeEffects()) {
    fun variant(isDark: Boolean) = if (isDark) dark else light
}

object Palettes {
    // base palette from the logo: #111827 and #22C55E
    val brand = Palette(
        name = "brand",
        label = "brand",
        dark = PaletteVariant(
            logoTile = Color(0xFF111827),
            logoLine = Color(0xFF22C55E),
            spoj = SpojBuiltIn.dark,
            scheme = darkColorScheme(
            // final visual spec: the values of 3.1 mapped to the scheme as in 3.4 (background / surface = bg, surfaceContainerLowest = inset,
            // surfaceContainer = card, High = raised, Highest = raised-high, onSurface = text, onSurfaceVariant = text-2, outlineVariant = outline,
            // outline = outline-control, primary = accent). the full token set is SpojBuiltIn.dark
            background = Color(0xFF111A2E),
            onBackground = Color(0xFFF1F5F9),
            surface = Color(0xFF111A2E),
            onSurface = Color(0xFFF1F5F9),
            surfaceVariant = Color(0xFF263655),
            onSurfaceVariant = Color(0xFFBFCADD),
            surfaceTint = Color(0xFF22C55E),
            surfaceDim = Color(0xFF111A2E),
            surfaceBright = Color(0xFF31456B),
            surfaceContainerLowest = Color(0xFF0C1424),
            surfaceContainerLow = Color(0xFF172238),
            surfaceContainer = Color(0xFF1D2A44),
            surfaceContainerHigh = Color(0xFF263655),
            surfaceContainerHighest = Color(0xFF31456B),
            outline = Color(0xFF7083A3),
            outlineVariant = Color(0xFF35496E),
            primary = Color(0xFF22C55E),
            onPrimary = Color(0xFF052E16),
            primaryContainer = Color(0xFF1B3B33),
            onPrimaryContainer = Color(0xFF86EFAC),
            inversePrimary = Color(0xFF15803D),
            secondary = Color(0xFF38BDF8),
            onSecondary = Color(0xFF0C4A6E),
            secondaryContainer = Color(0xFF0C4A6E),
            onSecondaryContainer = Color(0xFFE0F2FE),
            tertiary = Color(0xFFF59E0B),
            onTertiary = Color(0xFF78350F),
            tertiaryContainer = Color(0xFF78350F),
            onTertiaryContainer = Color(0xFFFEF3C7),
            error = Color(0xFFF87171),
            onError = Color(0xFF450A0A),
            errorContainer = Color(0xFF40222F),
            onErrorContainer = Color(0xFFFEE2E2),
            inverseSurface = Color(0xFFE5E7EB),
            inverseOnSurface = Color(0xFF0F172A),
            scrim = Color(0xFF000000),
            ),
        ),
        // white panels on a cool light background, the green is darkened so text and icons keep 4.5:1
        light = PaletteVariant(
            logoTile = Color(0xFF111827),
            logoLine = Color(0xFF22C55E),
            spoj = SpojBuiltIn.light,
            scheme = lightColorScheme(
                // final visual spec 3.2 mapped as in 3.4; the full token set is SpojBuiltIn.light
                background = Color(0xFFF4F7FB),
                onBackground = Color(0xFF111827),
                surface = Color(0xFFF4F7FB),
                onSurface = Color(0xFF111827),
                surfaceVariant = Color(0xFFEAF0F8),
                onSurfaceVariant = Color(0xFF475569),
                surfaceTint = Color(0xFF139A43),
                surfaceDim = Color(0xFFE3E7EC),
                surfaceBright = Color(0xFFFFFFFF),
                surfaceContainerLowest = Color(0xFFF1F5F9),
                surfaceContainerLow = Color(0xFFFAFBFC),
                surfaceContainer = Color(0xFFFFFFFF),
                surfaceContainerHigh = Color(0xFFEAF0F8),
                surfaceContainerHighest = Color(0xFFDCE5F1),
                outline = Color(0xFF7788A2),
                outlineVariant = Color(0xFFD5DEEA),
                primary = Color(0xFF22C55E),
                onPrimary = Color(0xFF052E16),
                primaryContainer = Color(0xFFDCFCE7),
                onPrimaryContainer = Color(0xFF166534),
                inversePrimary = Color(0xFF4ADE80),
                secondary = Color(0xFF0369A1),
                onSecondary = Color(0xFFFFFFFF),
                secondaryContainer = Color(0xFFDCEEFA),
                onSecondaryContainer = Color(0xFF063553),
                tertiary = Color(0xFFB45309),
                onTertiary = Color(0xFFFFFFFF),
                tertiaryContainer = Color(0xFFFDEBD0),
                onTertiaryContainer = Color(0xFF4A2204),
                error = Color(0xFFB91C1C),
                onError = Color(0xFFFFFFFF),
                errorContainer = Color(0xFFFEE2E2),
                onErrorContainer = Color(0xFF7F1D1D),
                inverseSurface = Color(0xFF1F2937),
                inverseOnSurface = Color(0xFFF3F4F6),
                scrim = Color(0xFF000000),
            ),
        ),
        // the glass of the default look: cards fill 0.86 (firmer under the text; about 16 dp blur on the card level, about 29 dp on the floating level), a faint
        // top line. these are the numbers of THIS built-in theme; the defaults a schema 2 file gets for a missing field are unchanged
        effects = ThemeEffects(glass = GlassSpec(blurDp = 18f, opacity = 0.86f, tint = 0.10f, border = 1f, highlight = 0.6f)),
    )

    // navy blue with an orange accent
    val navyOrange = Palette(
        name = "navyOrange",
        label = "navy orange",
        dark = PaletteVariant(
            logoTile = Color(0xFF1B2743),
            logoLine = Color(0xFFF97316),
            scheme = darkColorScheme(
            background = Color(0xFF0B1120),
            onBackground = Color(0xFFE5E7EB),
            surface = Color(0xFF111A2C),
            onSurface = Color(0xFFE5E7EB),
            surfaceVariant = Color(0xFF1E293B),
            onSurfaceVariant = Color(0xFF94A3B8),
            surfaceTint = Color(0xFFF97316),
            surfaceDim = Color(0xFF0B1120),
            surfaceBright = Color(0xFF2A3A5E),
            surfaceContainerLowest = Color(0xFF080D1A),
            surfaceContainerLow = Color(0xFF16203A),
            surfaceContainer = Color(0xFF1B2743),
            surfaceContainerHigh = Color(0xFF223052),
            surfaceContainerHighest = Color(0xFF2B3C63),
            outline = Color(0xFF7083A0),
            outlineVariant = Color(0xFF243044),
            primary = Color(0xFFF97316),
            onPrimary = Color(0xFF431407),
            primaryContainer = Color(0xFF7C2D12),
            onPrimaryContainer = Color(0xFFFFEDD5),
            inversePrimary = Color(0xFFC2410C),
            secondary = Color(0xFF38BDF8),
            onSecondary = Color(0xFF0C4A6E),
            secondaryContainer = Color(0xFF0C4A6E),
            onSecondaryContainer = Color(0xFFE0F2FE),
            tertiary = Color(0xFF22C55E),
            onTertiary = Color(0xFF052E16),
            tertiaryContainer = Color(0xFF14532D),
            onTertiaryContainer = Color(0xFFD1FAE5),
            error = Color(0xFFF87171),
            onError = Color(0xFF450A0A),
            errorContainer = Color(0xFF7F1D1D),
            onErrorContainer = Color(0xFFFEE2E2),
            inverseSurface = Color(0xFFE5E7EB),
            inverseOnSurface = Color(0xFF0F172A),
            scrim = Color(0xFF000000),
            ),
        ),
        // the orange is darkened for text and icons on light surfaces; the logo keeps its navy tile and bright orange line
        light = PaletteVariant(
            logoTile = Color(0xFF1B2743),
            logoLine = Color(0xFFF97316),
            scheme = lightColorScheme(
                background = Color(0xFFF4F6FB),
                onBackground = Color(0xFF0F172A),
                surface = Color(0xFFFFFFFF),
                onSurface = Color(0xFF0F172A),
                surfaceVariant = Color(0xFFE7EBF4),
                onSurfaceVariant = Color(0xFF475569),
                surfaceTint = Color(0xFFC2410C),
                surfaceDim = Color(0xFFE1E6F0),
                surfaceBright = Color(0xFFFFFFFF),
                surfaceContainerLowest = Color(0xFFFFFFFF),
                surfaceContainerLow = Color(0xFFFAFBFD),
                surfaceContainer = Color(0xFFFFFFFF),
                surfaceContainerHigh = Color(0xFFECEFF7),
                surfaceContainerHighest = Color(0xFFE3E8F2),
                outline = Color(0xFF64748B),
                outlineVariant = Color(0xFFD1D8E6),
                primary = Color(0xFFC2410C),
                onPrimary = Color(0xFFFFFFFF),
                primaryContainer = Color(0xFFFFE4D5),
                onPrimaryContainer = Color(0xFF5A1E06),
                inversePrimary = Color(0xFFFB923C),
                secondary = Color(0xFF0369A1),
                onSecondary = Color(0xFFFFFFFF),
                secondaryContainer = Color(0xFFDCEEFA),
                onSecondaryContainer = Color(0xFF063553),
                tertiary = Color(0xFF15803D),
                onTertiary = Color(0xFFFFFFFF),
                tertiaryContainer = Color(0xFFD7F5E1),
                onTertiaryContainer = Color(0xFF053D1B),
                error = Color(0xFFB91C1C),
                onError = Color(0xFFFFFFFF),
                errorContainer = Color(0xFFFEE2E2),
                onErrorContainer = Color(0xFF7F1D1D),
                inverseSurface = Color(0xFF1E293B),
                inverseOnSurface = Color(0xFFF1F5F9),
                scrim = Color(0xFF000000),
            ),
        ),
    )

    // only these two exist. the ten earlier themes are not offered any more, a stored choice of one of them is
    // moved to the nearest of these two once, in Prefs (schema 3)
    val all = listOf(brand, navyOrange)
}

// global theme state, persisted through Prefs: which theme (built-in or imported) and whether it is dark, light or follows the system
object PaletteStore {
    var current by mutableStateOf(Palettes.brand)
        private set
    var mode by mutableStateOf(ThemeMode.DARK)
        private set

    fun select(p: Palette) { current = p; applyEffects(p) }

    // animations, glass, slider and switch size and the background gradient of the theme in use
    private fun applyEffects(p: Palette) {
        MotionStore.apply(p.effects.motion); GlassStore.apply(p.effects.glass, p.effects.glassButton)
        ControlsStore.apply(p.effects.controls); BackgroundStore.apply(p.effects.gradient)
    }
    fun selectMode(m: ThemeMode) { mode = m }

    // an unknown or deleted imported theme falls back to brand
    fun load(prefs: Prefs) {
        CustomThemes.load(prefs)
        current = CustomThemes.resolve(prefs, prefs.palette)
        applyEffects(current)
        BackgroundStore.load(prefs)
        mode = ThemeMode.from(prefs.themeMode)
    }
}
