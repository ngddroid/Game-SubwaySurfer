package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Overlay
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.CurrencyChip
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.RoundIconButton
import com.ngstudio.cometcouriers.ui.kit.fmt
import com.ngstudio.cometcouriers.ui.kit.lighter
import com.ngstudio.cometcouriers.ui.kit.pulse
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display

/** Top bar shared by the 3D screens: rank badge with XP ring, coins, gems, settings. */
@Composable
fun TopBar(state: AppState, s: SaveData) {
    Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
        RankBadge(s.rank, s.xp.toFloat() / Progress.xpForNext(s.rank)) { state.questsTab = 1; state.go(Screen.Quests) }
        Spacer(Modifier.weight(1f))
        CurrencyChip(GameIconKind.Coin, s.coins, onPlus = { state.shopTab = 0; state.go(Screen.Shop) })
        Spacer(Modifier.width(8.dp))
        CurrencyChip(GameIconKind.Gem, s.gems)
        Spacer(Modifier.width(8.dp))
        RoundIconButton(GameIconKind.Gear, { state.go(Screen.Settings) }, size = 44.dp)
    }
}

@Composable
fun RankBadge(rank: Int, progress: Float, onClick: () -> Unit) {
    val p = LocalPalette.current
    Box(Modifier.size(54.dp).clickable { uiFeedback(); onClick() }, contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxSize()) {
            drawCircle(Color(0xAA141238), size.minDimension / 2)
            drawArc(p.accent, -90f, 360f * progress.coerceIn(0f, 1f), false, Offset(4.dp.toPx(), 4.dp.toPx()),
                Size(size.width - 8.dp.toPx(), size.height - 8.dp.toPx()), style = Stroke(5.dp.toPx(), cap = StrokeCap.Round))
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text("RANK", style = body(9.sp, color = Color(0xFFFFE6B8)))
            OutlinedText("$rank", display(20.sp), width = 5f)
        }
    }
}

@Composable
fun HomeScreen(state: AppState, s: SaveData) {
    val day = state.today()
    val districtIdx = s.world
    val district = Catalog.districts[districtIdx]
    var boosts by remember { mutableStateOf(setOf<String>()) }
    Box(Modifier.fillMaxSize()) {
        // tap the courier for a wave or a cheer
        Box(Modifier.fillMaxSize().pointerInput(Unit) {
            detectTapGestures { GameLink.command(if (Math.random() < 0.5) "wave" else "cheer") }
        })
        Box(Modifier.fillMaxWidth().height(170.dp).background(Brush.verticalGradient(listOf(Color(0xAA0C0A28), Color.Transparent))))
        Box(Modifier.fillMaxWidth().height(330.dp).align(Alignment.BottomCenter).background(Brush.verticalGradient(listOf(Color.Transparent, Color(0xCC0C0A28)))))
        Column(Modifier.fillMaxSize()) {
            TopBar(state, s)
            Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp)) {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    RoundIconButton(GameIconKind.Calendar, { state.push(Overlay.DailyLogin) }, badge = if (Progress.loginAvailable(s, day)) 1 else 0, label = "Daily")
                    RoundIconButton(GameIconKind.Wheel, { state.push(Overlay.Spin) }, badge = if (Progress.spinAvailable(s, day)) 1 else 0, label = "Spin")
                    RoundIconButton(GameIconKind.Play, { state.push(Overlay.Modes) }, label = when (state.runMode) { "sprint" -> "Sprint"; "zen" -> "Zen"; else -> "Modes" })
                }
                Spacer(Modifier.weight(1f))
                Column(verticalArrangement = Arrangement.spacedBy(10.dp), horizontalAlignment = Alignment.End) {
                    val passClaimable = (1..Progress.passTier(s.passXp)).count { it !in s.passClaimed && s.passSeason == Progress.season(day) }
                    RoundIconButton(GameIconKind.Pass, { state.questsTab = 1; state.go(Screen.Quests) }, badge = passClaimable, label = "Pass")
                    RoundIconButton(GameIconKind.Route, { state.push(Overlay.Route) }, badge = if (s.routeDay != day) 1 else 0, label = "Route")
                }
            }
            Spacer(Modifier.weight(1f))
            // district switcher
            Row(Modifier.align(Alignment.CenterHorizontally).background(Color(0xAA141238), RoundedCornerShape(22.dp))
                .border(2.dp, Color(0x44FFFFFF), RoundedCornerShape(22.dp)).padding(4.dp), verticalAlignment = Alignment.CenterVertically) {
                SmallArrow(GameIconKind.Left) { state.selectWorld((districtIdx + Catalog.districts.size - 1) % Catalog.districts.size) }
                Column(Modifier.width(190.dp).clickable { uiFeedback(); state.go(Screen.Worlds) }, horizontalAlignment = Alignment.CenterHorizontally) {
                    OutlinedText(district.name.uppercase(), display(20.sp), width = 6f)
                    Text("Best ${fmt(s.worldBest[districtIdx] ?: 0)}", style = body(12.sp, color = Color(0xFFFFE6B8)))
                }
                SmallArrow(GameIconKind.Right) { state.selectWorld((districtIdx + 1) % Catalog.districts.size) }
            }
            Spacer(Modifier.height(8.dp))
            if (state.runMode == "endless") ContractChip(state, s)
            Spacer(Modifier.height(8.dp))
            BoostRow(s, boosts) { k -> boosts = if (k in boosts) boosts - k else boosts + k }
            Spacer(Modifier.height(8.dp))
            Box(Modifier.fillMaxWidth().padding(horizontal = 56.dp).scale(pulse(0.97f, 1.03f, 800))) {
                GameButton("RUN!", { state.startRun(boosts = boosts) }, Modifier.fillMaxWidth(), height = 70.dp, fontSize = 38, sound = "go",
                    leading = { GameIcon(GameIconKind.Play, Modifier.size(30.dp)) })
            }
            Spacer(Modifier.height(12.dp))
            BottomBar(state, Screen.Home)
        }
    }
}

/** Delivery Contract offer (docs/MASTER_PLAN_V2.md N17): optional, one tap to take it for the next run. */
@Composable
private fun ContractChip(state: AppState, s: SaveData) {
    val c = Progress.contractFor(s)
    val on = state.contractTaken
    val p = LocalPalette.current
    Row(Modifier.fillMaxWidth().padding(horizontal = 18.dp)
        .background(if (on) Color(0xEE166534) else Color(0xCC141238), RoundedCornerShape(18.dp))
        .border(2.dp, if (on) Color(0xFF86EFAC) else Color(0x66FFD166), RoundedCornerShape(18.dp))
        .clickable { uiFeedback("ui_toggle"); state.contractTaken = !on }
        .padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
        GameIcon(GameIconKind.Parcel, Modifier.size(30.dp))
        Spacer(Modifier.width(8.dp))
        Column(Modifier.weight(1f)) {
            Text("CONTRACT · ${c.title.uppercase()}", style = body(12.sp, color = p.accent))
            Text(c.rule, style = body(12.sp, color = Color.White), maxLines = 2)
            Text("+${fmt(c.coins)} coins · +${c.amount} ${c.materialName}", style = body(11.sp, color = Color(0xFFFFE6B8)))
        }
        Spacer(Modifier.width(8.dp))
        Text(if (on) "TAKEN ✓" else "TAKE", style = body(13.sp, color = Color.White), modifier = Modifier
            .background(if (on) Color(0xFF22C55E) else p.secondary, RoundedCornerShape(12.dp)).padding(horizontal = 10.dp, vertical = 6.dp))
    }
}

@Composable
private fun SmallArrow(kind: GameIconKind, onClick: () -> Unit) {
    Box(Modifier.size(38.dp).background(LocalPalette.current.secondary, CircleShape).clickable { uiFeedback(); onClick() }, contentAlignment = Alignment.Center) {
        GameIcon(kind, Modifier.size(18.dp))
    }
}

/** Pre-run boosts you own: tap to use them on the next run. */
@Composable
private fun BoostRow(s: SaveData, selected: Set<String>, toggle: (String) -> Unit) {
    val owned = Catalog.boosts.filter { (s.boosts[it.key] ?: 0) > 0 }
    if (owned.isEmpty()) return
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
        owned.forEach { b ->
            val on = b.key in selected
            Row(Modifier.padding(horizontal = 4.dp).background(if (on) LocalPalette.current.success else Color(0xAA141238), RoundedCornerShape(16.dp))
                .border(2.dp, Color(0x55FFFFFF), RoundedCornerShape(16.dp)).clickable { uiFeedback("ui_toggle"); toggle(b.key) }
                .padding(horizontal = 10.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                GameIcon(when (b.key) { "spark" -> GameIconKind.Star; "shield" -> GameIconKind.Shield; else -> GameIconKind.Dash }, Modifier.size(18.dp))
                Spacer(Modifier.width(4.dp))
                Text("${b.name} x${s.boosts[b.key]}", style = body(11.sp, color = Color.White))
            }
        }
    }
}

/** The 5-tab bottom bar with a raised centre Home button. */
@Composable
fun BottomBar(state: AppState, current: Screen) {
    val p = LocalPalette.current
    val items = listOf(
        Triple(Screen.Shop, GameIconKind.Shop, "Shop"), Triple(Screen.Crew, GameIconKind.Crew, "Crew"),
        Triple(Screen.Home, GameIconKind.Home, "Home"), Triple(Screen.Worlds, GameIconKind.Worlds, "Market"),
        Triple(Screen.Quests, GameIconKind.Quests, "Quests"),
    )
    Box(Modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal = 10.dp, vertical = 6.dp)) {
        Row(Modifier.fillMaxWidth().height(70.dp).align(Alignment.BottomCenter)
            .background(Brush.verticalGradient(listOf(p.panel.lighter(0.12f), p.panelEdge)), RoundedCornerShape(26.dp))
            .border(2.5.dp, Color(0x40FFFFFF), RoundedCornerShape(26.dp)), verticalAlignment = Alignment.CenterVertically) {
            items.forEach { (scr, icon, label) ->
                val on = scr == current
                Column(Modifier.weight(1f).clickable(interactionSource = remember { MutableInteractionSource() }, indication = null) {
                    if (!on) { uiFeedback(); if (scr == Screen.Home) state.goHome() else state.go(scr) }
                }, horizontalAlignment = Alignment.CenterHorizontally) {
                    if (scr == Screen.Home) {
                        Box(Modifier.offset(y = (-16).dp).size(64.dp).background(Brush.verticalGradient(listOf(p.primary.lighter(0.2f), p.primary)), CircleShape)
                            .border(3.dp, Color.White, CircleShape), contentAlignment = Alignment.Center) {
                            GameIcon(icon, Modifier.size(36.dp))
                        }
                    } else {
                        Box(Modifier.size(40.dp).background(if (on) p.secondary else Color.Transparent, RoundedCornerShape(14.dp)), contentAlignment = Alignment.Center) {
                            GameIcon(icon, Modifier.size(30.dp))
                        }
                        Text(label, style = body(11.sp, color = if (on) Color.White else Color(0xFFC4C7E8)), textAlign = TextAlign.Center)
                    }
                }
            }
        }
    }
}
