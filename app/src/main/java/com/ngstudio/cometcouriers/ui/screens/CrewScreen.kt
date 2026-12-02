package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.Panel
import com.ngstudio.cometcouriers.ui.kit.lighter
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import org.json.JSONObject

/** Colour swatch per courier for the card strip (matches game/crew/cast.gd outfits 0-2). */
private val swatches = listOf(
    listOf(Color(0xFFFF7A2F), Color(0xFF8B5CF6), Color(0xFF10B981)),
    listOf(Color(0xFF4CAF50), Color(0xFF3B82F6), Color(0xFFF43F5E)),
    listOf(Color(0xFF38BDF8), Color(0xFFA3E635), Color(0xFFF472B6)),
    listOf(Color(0xFFFFD23F), Color(0xFF2FB5B5), Color(0xFFE5487A)),
    listOf(Color(0xFFE2E8F0), Color(0xFFFDE68A), Color(0xFF1E293B)),
    listOf(Color(0xFFF8FAFC), Color(0xFF3B82F6), Color(0xFFFDE4CF)),
    listOf(Color(0xFF14B8A6), Color(0xFFEC4899), Color(0xFF6366F1)),
    listOf(Color(0xFF57534E), Color(0xFF7F1D1D), Color(0xFF1E3A8A)),
)

@Composable
fun CrewScreen(state: AppState, s: SaveData) {
    val sel = if (state.previewChar >= 0) state.previewChar else s.character
    val outfit = if (state.previewChar >= 0) state.previewOutfit else s.outfitOf(sel)
    LaunchedEffect(sel, outfit) {
        GameLink.command("home", JSONObject().put("world", s.world).put("char", sel).put("outfit", outfit).put("frame", "crew"))
    }
    val c = Catalog.couriers[sel]
    val owned = sel in s.ownedChars
    val outfitOwned = "$sel:$outfit" in s.ownedOutfits
    Box(Modifier.fillMaxSize()) {
        // drag anywhere on the stage to turn the courier
        Box(Modifier.fillMaxSize().pointerInput(Unit) {
            detectHorizontalDragGestures { _, dx -> GameLink.command("rotate", JSONObject().put("deg", dx * 0.45f)) }
        })
        Box(Modifier.fillMaxWidth().height(380.dp).align(Alignment.BottomCenter).background(Brush.verticalGradient(listOf(Color.Transparent, Color(0xDD0C0A28)))))
        Column(Modifier.fillMaxSize()) {
            TopBar(state, s)
            Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                OutlinedText(c.name.uppercase(), display(34.sp, LocalPalette.current.accent), width = 9f)
                Text(c.bio, style = body(14.sp, color = Color.White), textAlign = TextAlign.Center)
            }
            Spacer(Modifier.weight(1f))
            // outfits
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                for (o in 0 until 3) {
                    val have = "$sel:$o" in s.ownedOutfits
                    Box(Modifier.padding(horizontal = 6.dp).size(46.dp).background(swatches[sel][o], CircleShape)
                        .border(if (o == outfit) 4.dp else 2.dp, if (o == outfit) Color.White else Color(0x88FFFFFF), CircleShape)
                        .clickable { uiFeedback(); state.previewChar = sel; state.previewOutfit = o }, contentAlignment = Alignment.Center) {
                        if (!have) GameIcon(GameIconKind.Lock, Modifier.size(20.dp))
                    }
                }
            }
            Spacer(Modifier.height(10.dp))
            LazyRow(Modifier.fillMaxWidth(), contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(Catalog.couriers) { cc ->
                    val on = cc.id == sel
                    val have = cc.id in s.ownedChars
                    Column(Modifier.width(86.dp).background(
                        Brush.verticalGradient(listOf(if (on) LocalPalette.current.secondary.lighter(0.2f) else LocalPalette.current.panel.lighter(0.1f), LocalPalette.current.panelEdge)), RoundedCornerShape(16.dp))
                        .border(if (on) 3.dp else 2.dp, if (on) Color.White else Color(0x40FFFFFF), RoundedCornerShape(16.dp))
                        .clickable { uiFeedback(); state.previewChar = cc.id; state.previewOutfit = s.outfitOf(cc.id) }.padding(6.dp),
                        horizontalAlignment = Alignment.CenterHorizontally) {
                        Box(Modifier.size(64.dp).background(Brush.radialGradient(listOf(swatches[cc.id][0], swatches[cc.id][0].copy(alpha = 0.3f))), CircleShape)
                            .border(2.dp, Color.White, CircleShape).clip(CircleShape), contentAlignment = Alignment.Center) {
                            com.ngstudio.cometcouriers.ui.kit.Portrait(cc.id, s.outfitOf(cc.id), Modifier.size(64.dp))
                            if (!have) Box(Modifier.align(Alignment.BottomEnd).size(22.dp).background(Color(0xCC141238), CircleShape), contentAlignment = Alignment.Center) {
                                GameIcon(GameIconKind.Lock, Modifier.size(14.dp))
                            }
                        }
                        Text(cc.name, style = body(12.sp, color = Color.White), maxLines = 1)
                        if (cc.id == s.character) Text("USING", style = body(10.sp, color = Color(0xFF86EFAC)))
                    }
                }
            }
            Spacer(Modifier.height(10.dp))
            Panel(Modifier.fillMaxWidth().padding(horizontal = 16.dp), padding = 10.dp) {
                when {
                    !owned -> {
                        if (c.albumPage >= 0) Text("Free when you complete album page ${c.albumPage + 1}, or unlock now:", style = body(12.sp, color = Color(0xFFD6D9F5)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
                        PriceButton(coins = c.price) { if (state.spend(coins = c.price) { it.copy(ownedChars = it.ownedChars + sel, character = sel, outfit = it.outfit + (sel to 0)) }) { state.uiSound("unlock"); state.previewChar = -1 } }
                        Text(com.ngstudio.cometcouriers.data.Progress.earnLabel(s, c.price), style = body(11.sp, color = Color(0xFFFFE6B8)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 4.dp))
                    }
                    !outfitOwned -> {
                        val gems = if (outfit == 1) Catalog.OUTFIT_GEMS_1 else Catalog.OUTFIT_GEMS_2
                        PriceButton(gems = gems) { if (state.spend(gems = gems) { it.copy(ownedOutfits = it.ownedOutfits + "$sel:$outfit", character = sel, outfit = it.outfit + (sel to outfit)) }) state.previewChar = -1 }
                    }
                    sel == s.character && outfit == s.outfitOf(sel) -> GameButton("EQUIPPED", {}, Modifier.fillMaxWidth(), enabled = false, height = 48.dp, fontSize = 20)
                    else -> GameButton("EQUIP", {
                        GameRepo.update { it.copy(character = sel, outfit = it.outfit + (sel to outfit)) }
                        state.previewChar = -1
                        GameLink.command("cheer")
                    }, Modifier.fillMaxWidth(), height = 48.dp, fontSize = 22, color = LocalPalette.current.success, edge = Color(0xFF15803D))
                }
            }
            Spacer(Modifier.height(6.dp))
            BottomBar(state, Screen.Crew)
        }
    }
}
