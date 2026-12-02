package com.ngstudio.cometcouriers.ui.theme

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.R

/**
 * UI themes (docs/MASTER_GAME_PLAN.md §7.10): each recolours every menu. Index = saved theme id; append only.
 */
@Immutable
data class Palette(
    val name: String,
    val primary: Color,       // main buttons (RUN, buy)
    val primaryEdge: Color,   // 3D bottom edge of primary buttons
    val secondary: Color,
    val secondaryEdge: Color,
    val accent: Color,        // highlights, coins
    val bgTop: Color,
    val bgBottom: Color,
    val panel: Color,
    val panelEdge: Color,
    val panelLight: Color,
    val text: Color = Color.White,
    val textDim: Color = Color(0xFFD9DCF5),
    val danger: Color = Color(0xFFEF4444),
    val success: Color = Color(0xFF22C55E),
)

object Themes {
    val all = listOf(
        Palette("Sunrise", Color(0xFFFF7A2F), Color(0xFFC24E12), Color(0xFF2FB5B5), Color(0xFF1C7F7F), Color(0xFFFFD166),
            Color(0xFF2B2A6B), Color(0xFF14143A), Color(0xFF2E2C7A), Color(0xFF1B1A52), Color(0xFF4A47A8)),
        Palette("Lagoon", Color(0xFF14B8A6), Color(0xFF0B7A6E), Color(0xFF3B82F6), Color(0xFF1E4FB0), Color(0xFFFDE047),
            Color(0xFF0E3A52), Color(0xFF081C2E), Color(0xFF124A66), Color(0xFF0A2C40), Color(0xFF1F6F8F)),
        Palette("Neon Pop", Color(0xFFFF3EA5), Color(0xFFB01E6E), Color(0xFF33D6FF), Color(0xFF1A8CB0), Color(0xFFB6FF3B),
            Color(0xFF1E0B3A), Color(0xFF0B0520), Color(0xFF2A1252), Color(0xFF170A33), Color(0xFF4A2290)),
        Palette("Bubblegum", Color(0xFFFF6FB5), Color(0xFFC23E80), Color(0xFF8B5CF6), Color(0xFF5B34C0), Color(0xFFFFE066),
            Color(0xFF5B2A6E), Color(0xFF2E1240), Color(0xFF6E3384), Color(0xFF431F55), Color(0xFF9A52B5)),
        Palette("Midnight Gold", Color(0xFFE3B04B), Color(0xFF9C7420), Color(0xFF5B6CE0), Color(0xFF3442A0), Color(0xFFFFE9A8),
            Color(0xFF151A2E), Color(0xFF080B16), Color(0xFF1F2540), Color(0xFF12162A), Color(0xFF39426E)),
    )

    fun get(i: Int) = all[i.coerceIn(0, all.size - 1)]
}

val LocalPalette = staticCompositionLocalOf { Themes.all[0] }

@OptIn(androidx.compose.ui.text.ExperimentalTextApi::class)
object Fonts {
    val display = FontFamily(Font(R.font.lilita_one))
    val body = FontFamily(
        Font(R.font.nunito, FontWeight.Normal, variationSettings = FontVariation.Settings(FontVariation.weight(500))),
        Font(R.font.nunito, FontWeight.Bold, variationSettings = FontVariation.Settings(FontVariation.weight(800))),
        Font(R.font.nunito, FontWeight.Black, variationSettings = FontVariation.Settings(FontVariation.weight(900))),
    )
}

/** Display text: Lilita One with a soft drop shadow (the outline is drawn by [OutlinedText]). */
fun display(size: TextUnit, color: Color = Color.White) = TextStyle(
    fontFamily = Fonts.display, fontSize = size, color = color,
    shadow = Shadow(Color(0x99000000), Offset(0f, 4f), 6f),
)

fun body(size: TextUnit = 15.sp, weight: FontWeight = FontWeight.Bold, color: Color = Color.White) = TextStyle(
    fontFamily = Fonts.body, fontSize = size, fontWeight = weight, color = color,
)

fun backgroundBrush(p: Palette) = Brush.verticalGradient(listOf(p.bgTop, p.bgBottom))

@Composable
fun GameTheme(theme: Int, content: @Composable () -> Unit) {
    CompositionLocalProvider(LocalPalette provides Themes.get(theme)) { content() }
}
