package fr.stephan.mscumm.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import fr.stephan.mscumm.data.EngineCategory
import fr.stephan.mscumm.data.ThemeMode

/** Tokens exacts Flat Round Doux (rayon 10 dp, Sombre pastel / Clair sable, accent vert pastel du logo). */
@Immutable
data class FrdColors(
    val isDark: Boolean,
    val bg: Color,
    val card: Color,
    val raised: Color,
    val control: Color,
    val selected: Color,
    val sunken: Color,
    val border: Color,
    val text: Color,
    val textMuted: Color,
    val accent: Color,
    val onAccent: Color,
    val accentText: Color,
    val brandM: Color,
    val ok: Color,
    val warn: Color,
    val danger: Color
)

val FrdDark = FrdColors(
    isDark = true,
    bg = Color(0xFF131316),
    card = Color(0xFF1C1C1F),
    raised = Color(0xFF232327),
    control = Color(0xFF2C2C31),
    selected = Color(0xFF35353A),
    sunken = Color(0xFF0C0C0E),
    border = Color(0x17FFFFFF),
    text = Color(0xFFF5F5F7),
    textMuted = Color(0xFF98989F),
    accent = Color(0xFF86E39B),
    onAccent = Color(0xFF0A3517),
    accentText = Color(0xFF86E39B),
    brandM = Color(0xFF52D681),
    ok = Color(0xFF8EE6AD),
    warn = Color(0xFFF9CF87),
    danger = Color(0xFFF79D9D)
)

val FrdLightSand = FrdColors(
    isDark = false,
    bg = Color(0xFFECE3D0),
    card = Color(0xFFF7F1E3),
    raised = Color(0xFFF7F1E3),
    control = Color(0xFFE1D6BD),
    selected = Color(0xFFDBCDAE),
    sunken = Color(0xFFE6DCC4),
    border = Color(0xFFD6C9AB),
    text = Color(0xFF2B2619),
    textMuted = Color(0xFF5C533D),
    accent = Color(0xFF7CCB93),
    onAccent = Color(0xFF10301A),
    accentText = Color(0xFF1E6B38),
    brandM = Color(0xFF1E7A3E),
    ok = Color(0xFF276038),
    warn = Color(0xFF764B06),
    danger = Color(0xFF9E2C1B)
)

object FrdDimens {
    val radiusPanel = 10.dp
    val radiusControl = 7.dp
    val radiusRow = 8.dp
}

data class PastelSwatch(val fill: Color, val ink: Color)

fun EngineCategory.pastel(): PastelSwatch = when (this) {
    EngineCategory.SCUMM -> PastelSwatch(Color(0xFF7DD3E8), Color(0xFF092C36))
    EngineCategory.SCI -> PastelSwatch(Color(0xFF8EE6AD), Color(0xFF0E331C))
    EngineCategory.REVOLUTION -> PastelSwatch(Color(0xFFB8A9FF), Color(0xFF20164D))
    EngineCategory.GRIM -> PastelSwatch(Color(0xFFF9CF87), Color(0xFF422804))
    EngineCategory.MOHAWK -> PastelSwatch(Color(0xFFE2A8F8), Color(0xFF381147))
    EngineCategory.OTHER -> PastelSwatch(Color(0xFFF79D9D), Color(0xFF4A1010))
}

val LocalFrdColors = staticCompositionLocalOf { FrdDark }

@Composable
fun MScummTheme(mode: ThemeMode, content: @Composable () -> Unit) {
    val dark = when (mode) {
        ThemeMode.DARK -> true
        ThemeMode.LIGHT -> false
        ThemeMode.AUTO -> isSystemInDarkTheme()
    }
    val frd = if (dark) FrdDark else FrdLightSand
    val m3 = if (dark) {
        darkColorScheme(
            primary = frd.accent,
            onPrimary = frd.onAccent,
            background = frd.bg,
            surface = frd.card,
            onBackground = frd.text,
            onSurface = frd.text
        )
    } else {
        lightColorScheme(
            primary = frd.accent,
            onPrimary = frd.onAccent,
            background = frd.bg,
            surface = frd.card,
            onBackground = frd.text,
            onSurface = frd.text
        )
    }
    CompositionLocalProvider(LocalFrdColors provides frd) {
        MaterialTheme(colorScheme = m3, content = content)
    }
}

@Composable
fun BrandedAppName(fontSize: TextUnit) {
    val c = LocalFrdColors.current
    Text(
        text = buildAnnotatedString {
            withStyle(SpanStyle(color = c.brandM, fontWeight = FontWeight.Bold)) { append("m") }
            withStyle(SpanStyle(color = c.text, fontWeight = FontWeight.Bold)) { append("SCUMM") }
        },
        fontSize = fontSize
    )
}
