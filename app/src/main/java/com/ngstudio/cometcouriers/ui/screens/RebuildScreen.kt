package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.data.Rebuild
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Overlay
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.GameProgress
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.Panel
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display

private val MAT_COLORS = mapOf("brick" to Color(0xFFE07A5F), "cloth" to Color(0xFF7DD3FC), "paint" to Color(0xFFFFD166))

/** Bazaar Rebuild (docs/MASTER_PLAN_V2.md N25): restore six flooded stalls in each district. */
@Composable
fun RebuildScreen(state: AppState, s: SaveData) {
    val d = state.rebuildDistrict.coerceIn(0, Catalog.districts.size - 1)
    val p = LocalPalette.current
    PageScaffold(state, s, "Bazaar Rebuild", null) {
        // materials
        Row(Modifier.fillMaxWidth().padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Rebuild.MATERIALS.forEach { m ->
                Row(Modifier.weight(1f).background(Color(0xAA141238), RoundedCornerShape(16.dp)).border(2.dp, MAT_COLORS[m]!!, RoundedCornerShape(16.dp))
                    .padding(horizontal = 10.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(16.dp).background(MAT_COLORS[m]!!, RoundedCornerShape(4.dp)))
                    Spacer(Modifier.width(6.dp))
                    Text("${m.replaceFirstChar { it.uppercase() }} ${s.materials[m] ?: 0}", style = body(13.sp, color = Color.White))
                }
            }
        }
        // district tabs
        Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Catalog.districts.forEach { dd ->
                val on = dd.id == d
                Text(dd.name, style = body(13.sp, color = Color.White), modifier = Modifier
                    .background(if (on) p.secondary else Color(0x55000000), RoundedCornerShape(14.dp))
                    .clickable { uiFeedback("ui_toggle"); state.rebuildDistrict = dd.id }.padding(horizontal = 12.dp, vertical = 8.dp))
            }
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            val lv = Rebuild.levels(s, d)
            Panel(Modifier.fillMaxWidth(), padding = 12.dp) {
                OutlinedText(Catalog.districts[d].name.uppercase(), display(20.sp), width = 5f)
                Text("Restored $lv/${Rebuild.maxLevels()} · +${Rebuild.bonusPct(s, d)}% coins on runs here", style = body(13.sp, color = Color(0xFFFFE6B8)))
                GameProgress(lv.toFloat() / Rebuild.maxLevels(), Modifier.fillMaxWidth().padding(top = 6.dp), p.success, 12.dp)
                Text("Fully restored: +${Rebuild.FULL_REWARD_COINS} coins and +${Rebuild.FULL_REWARD_GEMS} gems. Earn materials by delivering parcels, taking contracts and finishing order sets.",
                    style = body(11.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.padding(top = 6.dp))
            }
            Rebuild.stalls.forEachIndexed { i, st ->
                val level = Rebuild.level(s, d, i)
                Panel(Modifier.fillMaxWidth().padding(top = 8.dp), padding = 12.dp) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(54.dp).clip(RoundedCornerShape(14.dp))
                            .background(Brush.verticalGradient(if (level > 0) listOf(Color(0xFFFFD166), Color(0xFFE5487A)) else listOf(Color(0xFF475569), Color(0xFF1E293B)))),
                            contentAlignment = Alignment.Center) {
                            GameIcon(if (level >= Rebuild.MAX_LEVEL) GameIconKind.Star else GameIconKind.Home, Modifier.size(32.dp))
                        }
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text(st.name, style = display(17.sp, Color.White))
                            Text(if (level == 0) "Flooded — ${st.blurb.lowercase()}" else st.blurb, style = body(12.sp, color = Color(0xFFD6D9F5)))
                            Row(Modifier.padding(top = 4.dp)) {
                                repeat(Rebuild.MAX_LEVEL) { k ->
                                    Box(Modifier.padding(end = 4.dp).size(12.dp).background(if (k < level) p.success else Color(0x55FFFFFF), CircleShape))
                                }
                            }
                        }
                    }
                    if (level < Rebuild.MAX_LEVEL) {
                        val cost = Rebuild.cost(level)
                        Spacer(Modifier.height(8.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            cost.forEach { (m, n) ->
                                Box(Modifier.size(12.dp).background(MAT_COLORS[m]!!, RoundedCornerShape(3.dp)))
                                Text(" $n $m   ", style = body(12.sp, color = if ((s.materials[m] ?: 0) >= n) Color.White else Color(0xFFFCA5A5)))
                            }
                            Spacer(Modifier.weight(1f))
                            GameButton(if (level == 0) "RESTORE" else "UPGRADE", {
                                var full = false
                                GameRepo.update { sv -> val (o, f) = Rebuild.build(sv, d, i); full = f; o }
                                state.uiSound("unlock")
                                if (full) state.push(Overlay.Celebrate("${Catalog.districts[d].name} restored!", "+${Rebuild.FULL_REWARD_COINS} coins and +${Rebuild.FULL_REWARD_GEMS} gems. The whole market is cheering!"))
                            }, Modifier.width(130.dp), enabled = Rebuild.canBuild(s, d, i), height = 42.dp, fontSize = 16)
                        }
                    }
                }
            }
            Spacer(Modifier.height(16.dp))
        }
    }
}
