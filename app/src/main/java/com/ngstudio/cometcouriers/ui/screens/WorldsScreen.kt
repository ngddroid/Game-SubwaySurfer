package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Overlay
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.fmt
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import kotlin.random.Random

/** Sky colours of each district (game/worlds/worlds.gd): top, horizon, building tint. */
val districtSky = listOf(
    Triple(Color(0xFF2B3566), Color(0xFFE48C6C), Color(0xFFE5487A)),
    Triple(Color(0xFF0B0A2A), Color(0xFF4A2A6E), Color(0xFF6C63D9)),
    Triple(Color(0xFF2F4A63), Color(0xFFA3B9C4), Color(0xFF6FB3B0)),
    Triple(Color(0xFF2F86EA), Color(0xFFFFE1B0), Color(0xFFFFA41B)),
    Triple(Color(0xFF5B9AE0), Color(0xFFFFD28A), Color(0xFFF2C46D)),
    Triple(Color(0xFF141C2B), Color(0xFF4E5F73), Color(0xFF5D6F8A)),
)

/** A small painted postcard of a district: sky gradient, sun/moon, a bazaar skyline of domes, lanterns or kites. */
@Composable
fun DistrictArt(id: Int, modifier: Modifier = Modifier) {
    val (top, hor, tint) = districtSky[id]
    Canvas(modifier.background(Brush.verticalGradient(listOf(top, hor)))) {
        val r = Random(id * 97 + 3)
        val w = size.width
        val h = size.height
        val night = id == 1 || id == 5
        drawCircle(if (night) Color(0xFFE6ECFF) else Color(0xFFFFF0C2), h * 0.12f, Offset(w * 0.78f, h * 0.3f))
        if (night) repeat(30) { drawCircle(Color(0xCCFFFFFF), 1.5f, Offset(r.nextFloat() * w, r.nextFloat() * h * 0.5f)) }
        if (id == 3) repeat(9) {
            val x = r.nextFloat() * w
            val y = r.nextFloat() * h * 0.45f
            val k = Path().apply { moveTo(x, y - 12f); lineTo(x + 9f, y); lineTo(x, y + 14f); lineTo(x - 9f, y); close() }
            drawPath(k, listOf(Color(0xFFFF3E8A), Color(0xFFFFD23F), Color(0xFF2FB5B5), Color(0xFF9BE564))[it % 4])
        }
        // skyline: buildings with domes
        var x = 0f
        val base = h * 0.98f
        while (x < w) {
            val bw = w * (0.08f + r.nextFloat() * 0.1f)
            val bh = h * (0.2f + r.nextFloat() * 0.35f)
            val c = Color(tint.red * (0.45f + r.nextFloat() * 0.3f), tint.green * (0.45f + r.nextFloat() * 0.3f), tint.blue * (0.45f + r.nextFloat() * 0.3f), 1f)
            drawRect(c, Offset(x, base - bh), Size(bw, bh))
            if (r.nextFloat() < 0.5f) drawCircle(c, bw * 0.38f, Offset(x + bw / 2, base - bh))
            for (wy in 0 until (bh / (h * 0.09f)).toInt()) {
                val lit = night || id == 0
                drawRect(if (lit && r.nextFloat() < 0.6f) Color(0xFFFFCF7A) else Color(0x55203050), Offset(x + bw * 0.3f, base - bh + h * 0.05f + wy * h * 0.09f), Size(bw * 0.4f, h * 0.04f))
            }
            x += bw + w * 0.01f
        }
        if (id == 0 || id == 1) {
            // a lantern string across the postcard
            for (k in 0..10) {
                val u = k / 10f
                drawCircle(listOf(Color(0xFFE8321E), Color(0xFFFF9A00), Color(0xFFFFC400))[k % 3], h * 0.025f, Offset(u * w, h * 0.42f + 4f * h * 0.08f * u * (1 - u)))
            }
        }
        if (id == 2 || id == 5) repeat(60) {
            val rx = r.nextFloat() * w
            val ry = r.nextFloat() * h
            drawLine(Color(0x66DDE6FF), Offset(rx, ry), Offset(rx - 4f, ry + 14f), 1.5f)
        }
    }
}

@Composable
fun WorldsScreen(state: AppState, s: SaveData) {
    PageScaffold(state, s, "Monsoon Market", Screen.Worlds) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            Text("Six districts, one endless run each. Every district gets harder the further you go.", style = body(13.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.padding(bottom = 8.dp))
            // Bazaar Rebuild entry (docs/MASTER_PLAN_V2.md N25)
            Row(Modifier.fillMaxWidth().padding(bottom = 6.dp).background(Color(0xCC166534), RoundedCornerShape(18.dp))
                .border(2.dp, Color(0xFF86EFAC), RoundedCornerShape(18.dp))
                .clickable { uiFeedback("ui_open"); state.rebuildDistrict = s.world; state.go(Screen.Rebuild) }
                .padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                GameIcon(GameIconKind.Home, Modifier.size(34.dp))
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    OutlinedText("BAZAAR REBUILD", display(19.sp), width = 5f)
                    val total = Catalog.districts.sumOf { com.ngstudio.cometcouriers.data.Rebuild.levels(s, it.id) }
                    Text("The monsoon flooded the stalls. Restore them with materials from deliveries: $total/${6 * com.ngstudio.cometcouriers.data.Rebuild.maxLevels()} done.",
                        style = body(12.sp, color = Color.White))
                }
                GameIcon(GameIconKind.Right, Modifier.size(18.dp))
            }
            Catalog.districts.forEach { d ->
                val open = d.id in s.unlockedWorlds
                val current = s.world == d.id
                Box(Modifier.fillMaxWidth().padding(vertical = 7.dp).height(170.dp).clip(RoundedCornerShape(22.dp))
                    .border(if (current) 4.dp else 2.5.dp, if (current) LocalPalette.current.accent else Color(0x55FFFFFF), RoundedCornerShape(22.dp))
                    .clickable { uiFeedback(); if (open) { state.selectWorld(d.id); state.goHome() } else state.push(Overlay.UnlockWorld(d.id)) }) {
                    com.ngstudio.cometcouriers.ui.kit.DistrictPhoto(d.id, Modifier.fillMaxSize())
                    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color(0x00000000), Color(0xCC0C0A28)))))
                    if (!open) Box(Modifier.fillMaxSize().background(Color(0x77000000)))
                    Column(Modifier.align(Alignment.BottomStart).padding(14.dp)) {
                        OutlinedText("${d.id + 1}. ${d.name}", display(24.sp), width = 7f)
                        Text(d.tagline, style = body(13.sp, color = Color.White))
                        Text(if (open) "Best ${fmt(s.worldBest[d.id] ?: 0)}  ·  Rush ${s.worldTier[d.id] ?: 0}" else d.special, style = body(12.sp, color = Color(0xFFFFE6B8)))
                    }
                    Box(Modifier.align(Alignment.TopEnd).padding(10.dp)) {
                        if (open) {
                            GameButton(if (current) "PLAY" else "GO", { state.selectWorld(d.id); state.startRun() }, Modifier.width(96.dp), height = 42.dp, fontSize = 18)
                        } else {
                            Row(Modifier.background(Color(0xCC141238), RoundedCornerShape(16.dp)).padding(horizontal = 10.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                                GameIcon(GameIconKind.Lock, Modifier.size(22.dp))
                                Spacer(Modifier.width(6.dp))
                                Text("LOCKED", style = body(13.sp, color = Color.White))
                            }
                        }
                    }
                    if (current) Box(Modifier.align(Alignment.TopStart).padding(10.dp).background(LocalPalette.current.accent, CircleShape).padding(horizontal = 10.dp, vertical = 3.dp)) {
                        Text("SELECTED", style = body(11.sp, color = Color(0xFF14143A)))
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
        }
    }
}
