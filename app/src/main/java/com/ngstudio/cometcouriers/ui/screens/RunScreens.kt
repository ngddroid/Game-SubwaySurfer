package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.ads.Ads
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.Confetti
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.GameProgress
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.Panel
import com.ngstudio.cometcouriers.ui.kit.fmt
import com.ngstudio.cometcouriers.ui.kit.pulse
import com.ngstudio.cometcouriers.ui.kit.runControls
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display

/** During a run the app layer only takes the swipes (or tap zones) and draws the pause button; the HUD is Godot's. */
@Composable
fun RunScreen(state: AppState, s: SaveData) {
    Box(Modifier.fillMaxSize().runControls(s.settings.sensitivity, s.settings.tapZones) { GameLink.input(it) }) {
        // v3 HUD (docs/MASTER_PLAN_V3.md V5): pause sits top-right, ink and paper like the delivery ticket
        Box(Modifier.align(Alignment.TopEnd).statusBarsPadding().padding(end = 14.dp, top = 11.dp).size(48.dp)
            .background(Color(0xCC3B2A1A), CircleShape).border(2.5.dp, Color(0xFFFFF1D6), CircleShape)
            .clickable { uiFeedback(); GameLink.input('P') }, contentAlignment = Alignment.Center) {
            GameIcon(GameIconKind.Pause, Modifier.size(22.dp))
        }
    }
}

@Composable
fun ReportScreen(state: AppState, s: SaveData) {
    val r = state.result ?: return
    val rep = r.report
    val score = remember { Animatable(0f) }
    LaunchedEffect(r) {
        state.uiSound(if (r.newBest) "new_best" else "reward")
        score.animateTo(rep.score.toFloat(), tween(1400, easing = FastOutSlowInEasing))
    }
    val p = LocalPalette.current
    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color(0x660C0A28), Color(0xEE0C0A28))))) {
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(16.dp).verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally) {
            Spacer(Modifier.height(16.dp))
            OutlinedText("DELIVERY REPORT", display(32.sp, p.accent), width = 9f)
            Spacer(Modifier.height(10.dp))
            Panel(Modifier.fillMaxWidth(), padding = 18.dp) {
                if (r.newBest) Box(Modifier.align(Alignment.CenterHorizontally).scale(pulse(0.95f, 1.08f, 500))
                    .background(Brush.horizontalGradient(listOf(p.primary, p.accent)), RoundedCornerShape(14.dp)).padding(horizontal = 16.dp, vertical = 4.dp)) {
                    OutlinedText("NEW BEST!", display(22.sp), width = 6f)
                }
                OutlinedText(fmt(score.value.toInt()), display(56.sp), width = 12f, modifier = Modifier.fillMaxWidth())
                Text("SCORE", style = body(13.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.align(Alignment.CenterHorizontally))
                Spacer(Modifier.height(12.dp))
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
                    Stat(GameIconKind.Coin, fmt(rep.coins), "coins")
                    Stat(GameIconKind.Route, "${fmt(rep.distance)} m", "distance")
                    Stat(GameIconKind.Parcel, "${rep.deliveries}", "drops")
                    Stat(GameIconKind.Bolt, "${rep.shaves}", "shaves")
                }
                Spacer(Modifier.height(8.dp))
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
                    Stat(GameIconKind.Coin, "+${rep.tips}", "tips")
                    Stat(GameIconKind.Scooter, "${rep.bestStack}", "best stack")
                    Stat(GameIconKind.Shield, "${rep.cushions}", "cushioned")
                }
                Spacer(Modifier.height(12.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedText("Rank ${s.rank}", display(16.sp), width = 4f)
                    Spacer(Modifier.width(8.dp))
                    GameProgress(s.xp.toFloat() / Progress.xpForNext(s.rank), Modifier.weight(1f))
                    Spacer(Modifier.width(8.dp))
                    Text("+${r.xpGained} XP", style = body(13.sp, color = p.accent))
                }
                if (r.ordersDone.isNotEmpty() || r.ordersAllDone) {
                    Spacer(Modifier.height(10.dp))
                    r.ordersDone.forEach { o ->
                        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = 2.dp)) {
                            GameIcon(GameIconKind.Check, Modifier.size(18.dp).background(p.success, CircleShape).padding(3.dp))
                            Spacer(Modifier.width(8.dp))
                            Text(Progress.orderText(o), style = body(13.sp, color = Color.White))
                        }
                    }
                    if (r.ordersAllDone) Text("All orders done! +500 coins", style = body(14.sp, color = p.accent))
                }
                if (r.stickers.isNotEmpty()) Text("New sticker x${r.stickers.size}!", style = body(14.sp, color = p.accent))
                if (r.routeStars > 0) Text("Daily Route: ${"★".repeat(r.routeStars)}", style = body(16.sp, color = p.accent))
                r.contract?.let { c -> Text("Contract delivered: ${c.title}! +${fmt(c.coins)} coins, +${c.amount} ${c.materialName}", style = body(14.sp, color = Color(0xFF86EFAC))) }
                when (rep.mode) {
                    "sprint" -> Text(if (rep.finished) "Chai-Break Sprint complete!" else "Chai-Break Sprint", style = body(14.sp, color = p.accent))
                    "zen" -> Text("Zen Monsoon Ride · ¼ coins, no best scores", style = body(13.sp, color = Color(0xFFD6D9F5)))
                }
                if (rep.splashes > 0) Text("Puddle splashes: ${rep.splashes}", style = body(13.sp, color = Color(0xFF7DD3FC)))
                state.lastGhost?.let { g ->
                    val ctx = androidx.compose.ui.platform.LocalContext.current
                    Spacer(Modifier.height(8.dp))
                    GameButton("SHARE ROUTE CODE", {
                        val code = com.ngstudio.cometcouriers.data.SaveCode.encodeRoute(g)
                        val district = com.ngstudio.cometcouriers.data.Catalog.districts.getOrNull(rep.world)?.name ?: "the market"
                        val text = "Can you beat my ${fmt(rep.score)} in $district? In Comet Couriers open Modes › Friend's code and paste:\n$code"
                        val send = android.content.Intent(android.content.Intent.ACTION_SEND).setType("text/plain").putExtra(android.content.Intent.EXTRA_TEXT, text)
                        ctx.startActivity(android.content.Intent.createChooser(send, "Challenge a friend"))
                    }, Modifier.fillMaxWidth(), color = p.secondary, edge = p.secondaryEdge, height = 44.dp, fontSize = 16,
                        leading = { GameIcon(GameIconKind.Rival, Modifier.size(22.dp)) })
                }
                if (r.trophies.isNotEmpty()) Text("Trophy unlocked! See Quests", style = body(14.sp, color = p.accent))
                if (Ads.offered(state.data) && rep.coins > 0) {
                    Spacer(Modifier.height(10.dp))
                    GameButton("DOUBLE COINS", { state.doubleCoins() }, Modifier.fillMaxWidth(), color = p.secondary, edge = p.secondaryEdge, height = 46.dp, fontSize = 18,
                        leading = { GameIcon(GameIconKind.Ad, Modifier.size(24.dp)) })
                    AdNote(state)
                }
            }
            Spacer(Modifier.weight(1f))
            Spacer(Modifier.height(16.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                GameButton("", { state.goHome() }, Modifier.width(70.dp), color = p.secondary, edge = p.secondaryEdge, leading = { GameIcon(GameIconKind.Home, Modifier.size(32.dp)) })
                Box(Modifier.weight(1f).scale(pulse(0.97f, 1.03f, 800))) {
                    GameButton("RUN AGAIN", { state.startRun() }, Modifier.fillMaxWidth(), height = 64.dp, fontSize = 23, sound = "go")
                }
                GameButton("", { state.go(Screen.Crew) }, Modifier.width(70.dp), color = p.secondary, edge = p.secondaryEdge, leading = { GameIcon(GameIconKind.Crew, Modifier.size(32.dp)) })
            }
            Spacer(Modifier.height(8.dp))
        }
        if (r.newBest) Confetti(r)
    }
}

@Composable
private fun Stat(icon: GameIconKind, value: String, label: String) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        GameIcon(icon, Modifier.size(30.dp))
        OutlinedText(value, display(18.sp), width = 5f)
        Text(label, style = body(11.sp, color = Color(0xFFD6D9F5)))
    }
}
