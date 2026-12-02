package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.ngstudio.cometcouriers.ads.Ads
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Overlay
import com.ngstudio.cometcouriers.ui.kit.Confetti
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameDialog
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.GameToggle
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.drawGameIcon
import com.ngstudio.cometcouriers.ui.kit.fmt
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONObject

/** Draws the top overlay (dialogs, pause, Second Wind, mock ad, daily systems). */
@Composable
fun OverlayHost(state: AppState, s: SaveData) {
    val top = state.overlays.lastOrNull() ?: return
    when (top) {
        Overlay.Pause -> PauseDialog(state, s)
        is Overlay.SecondWind -> SecondWindDialog(state, s, top)
        is Overlay.MockAd -> MockAdOverlay(state, top)
        is Overlay.TextInput -> TextInputDialog(state, top)
        is Overlay.Modes -> ModesSheet(state, s)
        is Overlay.Postcard -> PostcardOverlay(state, s)
        is Overlay.ResumeRun -> ResumeDialog(state, top)
        is Overlay.UnlockWorld -> UnlockWorldDialog(state, s, top)
        Overlay.DailyLogin -> DailyLoginDialog(state, s)
        Overlay.Spin -> SpinDialog(state, s)
        Overlay.Route -> RouteDialog(state, s)
        is Overlay.RankUp -> SimpleDialog(state, top, "Rank up!", "You reached Rank ${top.rank}. Your score multiplier is now x${Progress.multiplier(top.rank)}!", GameIconKind.Rank, celebrate = true)
        is Overlay.Message -> SimpleDialog(state, top, top.title, top.text, top.icon ?: GameIconKind.Info)
        is Overlay.Celebrate -> SimpleDialog(state, top, top.title, top.text, GameIconKind.Star, celebrate = true)
        is Overlay.Confirm -> GameDialog(top.title, { state.pop(top) }) {
            Text(top.text, style = body(15.sp, color = Color.White), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
            Spacer(Modifier.height(16.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                GameButton("CANCEL", { state.pop(top) }, Modifier.weight(1f), color = LocalPalette.current.secondary, edge = LocalPalette.current.secondaryEdge, height = 50.dp, fontSize = 18)
                GameButton(top.yes, { state.pop(top); top.onYes() }, Modifier.weight(1f), color = Color(0xFFEF4444), edge = Color(0xFF991B1B), height = 50.dp, fontSize = 18)
            }
        }
    }
}

@Composable
private fun SimpleDialog(state: AppState, o: Overlay, title: String, text: String, icon: GameIconKind, celebrate: Boolean = false) {
    GameDialog(title, { state.pop(o) }, celebrate = if (celebrate) o else null) {
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { GameIcon(icon, Modifier.size(84.dp)) }
        Spacer(Modifier.height(10.dp))
        Text(text, style = body(16.sp, color = Color.White), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(16.dp))
        GameButton("OK", { state.pop(o) }, Modifier.fillMaxWidth(), height = 52.dp, fontSize = 22)
    }
}

@Composable
private fun PauseDialog(state: AppState, s: SaveData) {
    GameDialog("Paused", null) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            GameIcon(GameIconKind.Music, Modifier.size(26.dp))
            Text("Music", style = body(15.sp, color = Color.White), modifier = Modifier.padding(start = 8.dp).weight(1f))
            GameToggle(s.settings.music > 0.01f) { on ->
                GameRepo.update { it.copy(settings = it.settings.copy(music = if (on) 0.8f else 0f)) }
                com.ngstudio.cometcouriers.godot.GameLink.command("audio", JSONObject().put("music", if (on) 0.8 else 0.0).put("sfx", s.settings.sfx))
            }
        }
        Spacer(Modifier.height(8.dp))
        Text("Delivery Orders", style = display(16.sp, LocalPalette.current.accent))
        Progress.ensureOrders(s).orders.forEach { o ->
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = 2.dp)) {
                GameIcon(if (o.done) GameIconKind.Check else GameIconKind.Parcel, Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text("${Progress.orderText(o)}  (${fmt(o.progress)}/${fmt(o.target)})", style = body(12.sp, color = Color.White))
            }
        }
        Spacer(Modifier.height(14.dp))
        GameButton("RESUME", { state.resume() }, Modifier.fillMaxWidth(), height = 58.dp, fontSize = 26, color = LocalPalette.current.success, edge = Color(0xFF15803D))
        Spacer(Modifier.height(6.dp))
        GameButton("POSTCARD", { state.openPostcard() }, Modifier.fillMaxWidth(), height = 46.dp, fontSize = 18,
            color = LocalPalette.current.secondary, edge = LocalPalette.current.secondaryEdge, leading = { GameIcon(GameIconKind.Sticker, Modifier.size(22.dp)) })
        Spacer(Modifier.height(6.dp))
        GameButton("QUIT RUN", { state.quitRun() }, Modifier.fillMaxWidth(), height = 46.dp, fontSize = 18, color = Color(0xFFEF4444), edge = Color(0xFF991B1B))
    }
}

/** After a crash: revive with gems (or, in debug, a mock ad) within 6 seconds. */
@Composable
private fun SecondWindDialog(state: AppState, s: SaveData, o: Overlay.SecondWind) {
    val t = remember(o) { Animatable(1f) }
    LaunchedEffect(o) {
        t.animateTo(0f, tween(6000, easing = LinearEasing))
        if (state.overlays.lastOrNull() == o) state.giveUp()
    }
    GameDialog("Second Wind?", null) {
        Box(Modifier.fillMaxWidth().height(110.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.size(100.dp)) {
                drawCircle(Color(0x44000000), size.minDimension / 2)
                drawArc(Color(0xFFFFD166), -90f, 360f * t.value, false, Offset(6.dp.toPx(), 6.dp.toPx()), Size(size.width - 12.dp.toPx(), size.height - 12.dp.toPx()), style = Stroke(9.dp.toPx(), cap = StrokeCap.Round))
            }
            OutlinedText("${(t.value * 6).toInt() + 1}", display(40.sp), width = 9f)
        }
        Text("Your parcels went flying! Keep running from where you fell?", style = body(15.sp, color = Color.White), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(14.dp))
        GameButton("REVIVE  ${o.cost}", { if (s.gems >= o.cost) state.revive(o.cost, false) }, Modifier.fillMaxWidth(), enabled = s.gems >= o.cost,
            color = LocalPalette.current.success, edge = Color(0xFF15803D), height = 56.dp, fontSize = 24, leading = { GameIcon(GameIconKind.Gem, Modifier.size(26.dp)) })
        if (Ads.offered(state.data)) {
            Spacer(Modifier.height(6.dp))
            GameButton("WATCH AD (FREE)", { state.watchAd("Revive") { state.revive(0, true) } }, Modifier.fillMaxWidth(),
                color = LocalPalette.current.secondary, edge = LocalPalette.current.secondaryEdge, height = 50.dp, fontSize = 20, leading = { GameIcon(GameIconKind.Ad, Modifier.size(24.dp)) })
            AdNote(state)
        }
        Spacer(Modifier.height(6.dp))
        Text("No thanks", style = body(15.sp, color = Color(0xFFD6D9F5)), textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth().clickable { state.giveUp() }.padding(8.dp))
    }
}

/** Debug builds only: a 3-second placeholder "ad" that then grants its reward. */
/** Fair-Ads Contract line shown under every optional ad button. */
@Composable
fun AdNote(state: AppState) {
    val left = Ads.left(state.data, state.today())
    Text("Optional · $left of ${Ads.DAILY_CAP} left today · reward paid even if the ad fails", style = body(11.sp, color = Color(0xFFB8BCE0)),
        textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 4.dp))
}

@Composable
private fun MockAdOverlay(state: AppState, o: Overlay.MockAd) {
    val fails = remember { Ads.simulateFailure }
    var left by remember { mutableIntStateOf(if (fails) 1 else 3) }
    LaunchedEffect(o) { while (left > 0) { delay(1000); left-- } }
    Dialog(onDismissRequest = {}, properties = DialogProperties(usePlatformDefaultWidth = false, dismissOnBackPress = false, dismissOnClickOutside = false)) {
        Box(Modifier.fillMaxSize().background(Color(0xFF0B0B14)), contentAlignment = Alignment.Center) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(24.dp)) {
                GameIcon(GameIconKind.Ad, Modifier.size(96.dp))
                OutlinedText("AD (DEBUG)", display(34.sp), width = 8f)
                Text("Mock rewarded ad for: ${o.label}", style = body(15.sp, color = Color.White))
                Text("Real ads are added later; release builds show no ads.", style = body(12.sp, color = Color(0xFF9CA3AF)), modifier = Modifier.padding(top = 4.dp))
                Spacer(Modifier.height(24.dp))
                when {
                    left > 0 -> OutlinedText(if (fails) "Loading…" else "Reward in $left…", display(24.sp), width = 6f)
                    fails && Ads.grantOnFailure -> {
                        // Fair-Ads Contract: a failed ad still pays
                        Text("The ad didn't load — a promise is a promise, the reward is yours.", style = body(15.sp, color = Color(0xFFFFE6B8)),
                            textAlign = TextAlign.Center, modifier = Modifier.padding(bottom = 12.dp))
                        GameButton("CLAIM REWARD", { state.pop(o); o.onDone() }, Modifier.width(260.dp), height = 56.dp, fontSize = 22, sound = "reward")
                    }
                    else -> GameButton("CLAIM REWARD", { state.pop(o); o.onDone() }, Modifier.width(260.dp), height = 56.dp, fontSize = 22, sound = "reward")
                }
            }
        }
    }
}

/** Run modes (docs/MASTER_PLAN_V2.md N26, N28) and the Gentle Monsoon assist (N22). */
@Composable
private fun ModesSheet(state: AppState, s: SaveData) {
    GameDialog("Run modes", { state.pop(Overlay.Modes) }) {
        @Composable
        fun mode(key: String, icon: GameIconKind, title: String, text: String) {
            val on = state.runMode == key
            Row(Modifier.fillMaxWidth().padding(vertical = 4.dp)
                .background(if (on) LocalPalette.current.secondary else Color(0x33000000), RoundedCornerShape(16.dp))
                .clickable { com.ngstudio.cometcouriers.ui.kit.uiFeedback("ui_toggle"); state.runMode = key }
                .padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                GameIcon(icon, Modifier.size(34.dp))
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text(title, style = display(18.sp, Color.White))
                    Text(text, style = body(12.sp, color = Color(0xFFE5E7FF)))
                }
                if (on) GameIcon(GameIconKind.Check, Modifier.size(22.dp))
            }
        }
        mode("endless", GameIconKind.Play, "Endless Run", "The classic: as far as you can, faster and faster.")
        mode("sprint", GameIconKind.Time, "Chai-Break Sprint", "90 seconds, full rewards. Perfect for a quick break.")
        mode("zen", GameIconKind.Heart, "Zen Monsoon Ride", "No crashes, no wobbles. Just rain, lanterns and music. ¼ coins.")
        Spacer(Modifier.height(6.dp))
        Text("GHOST RACES", style = body(12.sp, color = LocalPalette.current.accent))
        val best = s.ghosts[s.world]?.let { runCatching { org.json.JSONObject(it).optInt("score") }.getOrNull() }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            GameButton(if (best != null) "RACE MY BEST" else "NO BEST YET", { state.pop(Overlay.Modes); state.raceBest() }, Modifier.weight(1f), enabled = best != null,
                height = 44.dp, fontSize = 14, color = LocalPalette.current.secondary, edge = LocalPalette.current.secondaryEdge)
            GameButton("FRIEND'S CODE", {
                state.pop(Overlay.Modes)
                state.push(Overlay.TextInput("Race a friend", "Paste the route code your friend shared. You'll race their ghost on the same route.", "CCR2.…", false, "RACE") { c -> state.raceCode(c) })
            }, Modifier.weight(1f), height = 44.dp, fontSize = 14, color = LocalPalette.current.secondary, edge = LocalPalette.current.secondaryEdge)
        }
        if (best != null) Text("Your best here: ${fmt(best)} points. Race its glowing ghost on the same route.", style = body(11.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.padding(top = 4.dp))
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            GameIcon(GameIconKind.Shield, Modifier.size(28.dp))
            Spacer(Modifier.width(8.dp))
            Column(Modifier.weight(1f)) {
                Text("Gentle Monsoon", style = display(17.sp, Color.White))
                Text("Slower speed, more time between obstacles and a free umbrella shield every run.", style = body(12.sp, color = Color(0xFFE5E7FF)))
            }
            GameToggle(s.settings.assist) { on -> GameRepo.update { it.copy(settings = it.settings.copy(assist = on)) } }
        }
        Spacer(Modifier.height(12.dp))
        GameButton("DONE", { state.pop(Overlay.Modes) }, Modifier.fillMaxWidth(), height = 50.dp, fontSize = 20)
    }
}

/** Crash-safe Run Resume (N14): the app or phone stopped mid-run; pick the run up where it was. */
@Composable
private fun ResumeDialog(state: AppState, o: Overlay.ResumeRun) {
    GameDialog("Unfinished run!", { state.discardResume(o) }) {
        Text("Your last run in ${Catalog.districts.getOrNull(o.world)?.name ?: "the market"} was interrupted at ${fmt(o.distance)} m with ${fmt(o.score)} points.",
            style = body(15.sp, color = Color.White), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Text("Pick it up exactly where you left it.", style = body(13.sp, color = Color(0xFFFFE6B8)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 4.dp))
        Spacer(Modifier.height(14.dp))
        GameButton("RESUME RUN", { state.resumeRun(o) }, Modifier.fillMaxWidth(), color = LocalPalette.current.success, edge = Color(0xFF15803D), height = 56.dp, fontSize = 22,
            leading = { GameIcon(GameIconKind.Play, Modifier.size(26.dp)) })
        Spacer(Modifier.height(6.dp))
        GameButton("NO THANKS", { state.discardResume(o) }, Modifier.fillMaxWidth(), color = LocalPalette.current.secondary, edge = LocalPalette.current.secondaryEdge, height = 46.dp, fontSize = 17)
    }
}

/** One-line text entry: transfer code or Family Mode PIN. */
@Composable
private fun TextInputDialog(state: AppState, o: Overlay.TextInput) {
    var value by remember { mutableStateOf("") }
    GameDialog(o.title, { state.pop(o) }) {
        Text(o.text, style = body(14.sp, color = Color.White), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(10.dp))
        androidx.compose.material3.OutlinedTextField(
            value = value,
            onValueChange = { v -> value = if (o.pin) v.filter { it.isDigit() }.take(4) else v },
            placeholder = { Text(o.hint, style = body(14.sp, color = Color(0xFF9CA3AF))) },
            singleLine = o.pin,
            maxLines = if (o.pin) 1 else 4,
            textStyle = body(if (o.pin) 26.sp else 13.sp, color = Color.White),
            visualTransformation = if (o.pin) androidx.compose.ui.text.input.PasswordVisualTransformation() else androidx.compose.ui.text.input.VisualTransformation.None,
            keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(
                keyboardType = if (o.pin) androidx.compose.ui.text.input.KeyboardType.NumberPassword else androidx.compose.ui.text.input.KeyboardType.Ascii),
            modifier = Modifier.fillMaxWidth(),
        )
        Spacer(Modifier.height(12.dp))
        GameButton(o.ok, { state.pop(o); o.onSubmit(value) }, Modifier.fillMaxWidth(), enabled = if (o.pin) value.length == 4 else value.isNotBlank(), height = 52.dp, fontSize = 20)
    }
}

/** Locked district: debug = Watch Ad unlock; release = unlock with coins (no ad UI). */
@Composable
private fun UnlockWorldDialog(state: AppState, s: SaveData, o: Overlay.UnlockWorld) {
    val d = Catalog.districts[o.id]
    GameDialog("Unlock ${d.name}", { state.pop(o) }) {
        Box(Modifier.fillMaxWidth().height(140.dp).background(Color.Black, RoundedCornerShape(16.dp))) {
            com.ngstudio.cometcouriers.ui.kit.DistrictPhoto(o.id, Modifier.fillMaxSize().clip(RoundedCornerShape(16.dp)))
        }
        Spacer(Modifier.height(10.dp))
        Text(d.tagline, style = body(16.sp, color = Color.White), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Text(d.special, style = body(13.sp, color = Color(0xFFFFE6B8)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(14.dp))
        if (Ads.provider && !s.settings.familyOn) {
            GameButton("WATCH AD TO UNLOCK", { state.pop(o); state.unlockWorldByAd(o.id) }, Modifier.fillMaxWidth(),
                color = LocalPalette.current.success, edge = Color(0xFF15803D), height = 56.dp, fontSize = 20, leading = { GameIcon(GameIconKind.Ad, Modifier.size(26.dp)) })
        } else {
            val can = s.coins >= d.price
            GameButton("UNLOCK  ${fmt(d.price)}", { if (state.spend(coins = d.price) { it }) state.unlockWorld(o.id) }, Modifier.fillMaxWidth(), enabled = can,
                color = LocalPalette.current.success, edge = Color(0xFF15803D), height = 56.dp, fontSize = 22, leading = { GameIcon(GameIconKind.Coin, Modifier.size(26.dp)) })
            if (!can) Text("You need ${fmt(d.price - s.coins)} more coins. ${Progress.earnLabel(s, d.price)}.", style = body(13.sp, color = Color(0xFFFFE6B8)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 6.dp))
        }
    }
}

@Composable
private fun DailyLoginDialog(state: AppState, s: SaveData) {
    val day = state.today()
    val available = Progress.loginAvailable(s, day)
    val continues = s.loginLast == day - 1
    val todayIdx = if (!available) (s.loginDay - 1).coerceAtLeast(0) else if (continues) s.loginDay % 7 else 0
    GameDialog("Daily Rewards", { state.pop(Overlay.DailyLogin) }) {
        Text("Come back every day: day 7 gives gems!", style = body(14.sp, color = Color(0xFFD6D9F5)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(10.dp))
        for (row in listOf(0..3, 4..6)) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                for (i in row) {
                    val r = Progress.loginRewards[i]
                    val past = i < todayIdx || (!available && i == todayIdx)
                    val now = available && i == todayIdx
                    Column(Modifier.padding(3.dp).width(68.dp).background(if (now) LocalPalette.current.primary else if (past) Color(0x5522C55E) else Color(0x33000000), RoundedCornerShape(14.dp))
                        .border(2.dp, if (now) Color.White else Color(0x33FFFFFF), RoundedCornerShape(14.dp)).padding(6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("Day ${i + 1}", style = body(11.sp, color = Color.White))
                        GameIcon(if (past) GameIconKind.Check else if (r.gems > 0) GameIconKind.Gem else if (r.scooters > 0) GameIconKind.Scooter else GameIconKind.Coin, Modifier.size(30.dp))
                        Text(if (r.gems > 0) "${r.gems}" else if (r.scooters > 0) "x${r.scooters}" else fmt(r.coins), style = body(11.sp, color = Color.White))
                    }
                }
            }
        }
        Spacer(Modifier.height(14.dp))
        GameButton(if (available) "CLAIM" else "SEE YOU TOMORROW", {
            if (available) {
                var got: Progress.Reward? = null
                GameRepo.update { val (d2, r) = Progress.claimLogin(it, day, java.util.Random(day)); got = r; d2 }
                state.uiSound("reward")
                state.pop(Overlay.DailyLogin)
                got?.let { state.push(Overlay.Celebrate("Day ${todayIdx + 1}!", "You got ${it.label()}!")) }
            } else state.pop(Overlay.DailyLogin)
        }, Modifier.fillMaxWidth(), height = 54.dp, fontSize = 22, color = if (available) LocalPalette.current.success else LocalPalette.current.secondary,
            edge = if (available) Color(0xFF15803D) else LocalPalette.current.secondaryEdge)
    }
}

/** Lucky Spin: one free spin a day (debug: extra spins with a mock ad). */
@Composable
private fun SpinDialog(state: AppState, s: SaveData) {
    val day = state.today()
    val angle = remember { Animatable(0f) }
    var spinning by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val segs = Progress.spinSegments
    val cols = listOf(Color(0xFFFF7A2F), Color(0xFF2FB5B5), Color(0xFFFFD166), Color(0xFFE5487A), Color(0xFF6C63D9), Color(0xFF9BE564), Color(0xFFFF6F3C), Color(0xFF38BDF8))
    fun spin(free: Boolean) {
        if (spinning) return
        spinning = true
        val idx = (System.nanoTime() % segs.size).toInt().let { if (it < 0) -it else it }
        val target = angle.value - angle.value % 360f + 360f * 5 + (360f - (idx * 45f + 22.5f))
        scope.launch {
            angle.animateTo(target, tween(3200, easing = CubicBezierEasing(0.15f, 0.85f, 0.25f, 1f)))
            val r = segs[idx]
            GameRepo.update { d -> Progress.grant(if (free) d.copy(spinLast = day) else d, r, java.util.Random(System.nanoTime())).first }
            state.uiSound("reward")
            spinning = false
            state.push(Overlay.Celebrate("You won!", r.label()))
        }
    }
    GameDialog("Lucky Spin", if (spinning) null else ({ state.pop(Overlay.Spin) })) {
        Box(Modifier.fillMaxWidth().height(280.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.size(260.dp).rotate(angle.value)) {
                for (i in segs.indices) drawArc(cols[i], i * 45f - 90f, 45f, true, Offset.Zero, size)
                drawCircle(Color(0xFF1A1438), size.minDimension / 2, style = Stroke(6.dp.toPx()))
                for (i in segs.indices) {
                    val a = Math.toRadians((i * 45.0 + 22.5 - 90.0))
                    val r = size.minDimension * 0.33f
                    val c = Offset(center.x + (Math.cos(a) * r).toFloat(), center.y + (Math.sin(a) * r).toFloat())
                    val ic = segs[i].let { if (it.gems > 0) GameIconKind.Gem else if (it.scooters > 0) GameIconKind.Scooter else if (it.sticker) GameIconKind.Sticker else GameIconKind.Coin }
                    val sz = 34.dp.toPx()
                    translate(c.x - sz / 2, c.y - sz / 2) { drawIntoIcon(ic, sz) }
                }
            }
            Canvas(Modifier.size(260.dp)) {
                val p = androidx.compose.ui.graphics.Path().apply { moveTo(center.x - 16.dp.toPx(), 0f); lineTo(center.x + 16.dp.toPx(), 0f); lineTo(center.x, 30.dp.toPx()); close() }
                drawPath(p, Color.White)
                drawPath(p, Color(0xFF1A1438), style = Stroke(3.dp.toPx()))
                drawCircle(Color.White, 22.dp.toPx(), center)
                drawCircle(Color(0xFF1A1438), 22.dp.toPx(), center, style = Stroke(4.dp.toPx()))
            }
        }
        val free = Progress.spinAvailable(s, day)
        when {
            free -> GameButton("SPIN FREE", { spin(true) }, Modifier.fillMaxWidth(), enabled = !spinning, height = 54.dp, fontSize = 24, color = LocalPalette.current.success, edge = Color(0xFF15803D))
            Ads.offered(state.data) -> Column {
                GameButton("SPIN AGAIN (AD)", { state.watchAd("Extra spin") { spin(false) } }, Modifier.fillMaxWidth(), enabled = !spinning, height = 54.dp, fontSize = 20,
                    leading = { GameIcon(GameIconKind.Ad, Modifier.size(24.dp)) })
                AdNote(state)
            }
            else -> Text("Your next free spin is tomorrow!", style = body(15.sp, color = Color.White), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        }
    }
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawIntoIcon(kind: GameIconKind, sz: Float) {
    val saved = drawContext.size
    drawContext.size = Size(sz, sz)
    drawGameIcon(kind)
    drawContext.size = saved
}

/** Daily Route: today's seeded run (same track for everyone today) with three distance goals. */
@Composable
private fun RouteDialog(state: AppState, s: SaveData) {
    val day = state.today()
    val district = Progress.routeDistrict(day, s.unlockedWorlds)
    val stars = if (s.routeDay == day) s.routeStars else 0
    val best = if (s.routeDay == day) s.routeBest else 0
    GameDialog("Daily Route", { state.pop(Overlay.Route) }) {
        Box(Modifier.fillMaxWidth().height(120.dp).background(Color.Black, RoundedCornerShape(16.dp))) { com.ngstudio.cometcouriers.ui.kit.DistrictPhoto(district, Modifier.fillMaxSize().clip(RoundedCornerShape(16.dp))) }
        Spacer(Modifier.height(8.dp))
        OutlinedText("${Catalog.districts[district].name} · ${Progress.routeTwist(day)}", display(18.sp), width = 5f, modifier = Modifier.fillMaxWidth())
        Text("Today's track is the same for every courier. Reach the goals for coins and Pass XP!", style = body(13.sp, color = Color(0xFFD6D9F5)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Spacer(Modifier.height(8.dp))
        Progress.routeGoals.forEachIndexed { i, g ->
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
                GameIcon(GameIconKind.Star, Modifier.size(26.dp), tint = if (stars > i) Color(0xFFFFD166) else Color(0xFF55597A))
                Text("Run ${fmt(g)} m", style = body(15.sp, color = Color.White), modifier = Modifier.padding(start = 8.dp).weight(1f))
                Text(listOf("100", "300", "600")[i], style = body(14.sp, color = LocalPalette.current.accent))
                GameIcon(GameIconKind.Coin, Modifier.size(18.dp))
            }
        }
        if (best > 0) Text("Today's best: ${fmt(best)} m", style = body(13.sp, color = Color(0xFFFFE6B8)), modifier = Modifier.padding(top = 4.dp))
        Spacer(Modifier.height(12.dp))
        GameButton("PLAY ROUTE", { state.pop(Overlay.Route); state.startRun(route = true) }, Modifier.fillMaxWidth(), height = 56.dp, fontSize = 24, sound = "go")
    }
}

