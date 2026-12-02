package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.fx.Haptics
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.Panel
import com.ngstudio.cometcouriers.ui.kit.pulse
import com.ngstudio.cometcouriers.ui.kit.runControls
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import org.json.JSONObject

/**
 * First launch only: 4 pages, no skip button, and the system Back button can't skip either (AppState.back).
 * Page 2 is interactive: NEXT unlocks only after the player has swiped in all four directions.
 */
@Composable
fun OnboardingScreen(state: AppState) {
    var page by remember { mutableIntStateOf(0) }
    val done = remember { mutableStateOf(setOf<Char>()) }
    LaunchedEffect(page) { if (page == 0) GameLink.command("wave") }
    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0.45f to Color.Transparent, 1f to Color(0xE6120F33)))) {
        if (page == 1) {
            // the whole upper screen is the practice pad
            Box(Modifier.fillMaxSize().runControls(1f, false) { k ->
                if (k == 'T') return@runControls
                if (k !in done.value) { Haptics.play("success"); state.uiSound("coin_${done.value.size * 2}") } else Haptics.play("tick")
                done.value = done.value + k
                GameLink.command("demo", JSONObject().put("a", when (k) { 'U' -> "jump"; 'D' -> "roll"; 'L' -> "left"; else -> "right" }))
            })
        }
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(16.dp)) {
            Row(Modifier.fillMaxWidth().padding(top = 8.dp), horizontalArrangement = Arrangement.Center) {
                for (i in 0 until 4) Box(Modifier.padding(4.dp).size(if (i == page) 26.dp else 10.dp, 10.dp)
                    .background(if (i <= page) LocalPalette.current.accent else Color(0x66FFFFFF), RoundedCornerShape(5.dp)))
            }
            Spacer(Modifier.weight(1f))
            AnimatedContent(page, transitionSpec = {
                (slideInHorizontally(tween(320)) { it / 2 } + fadeIn()) togetherWith (slideOutHorizontally(tween(260)) { -it / 2 } + fadeOut())
            }, label = "onb") { p ->
                Panel(Modifier.fillMaxWidth(), padding = 20.dp) {
                    when (p) {
                        0 -> PageWelcome()
                        1 -> PageSwipe(done.value)
                        2 -> PagePowers()
                        else -> PageMarket()
                    }
                }
            }
            Spacer(Modifier.height(16.dp))
            val canNext = page != 1 || done.value.size >= 4
            val last = page == 3
            Box(Modifier.fillMaxWidth().scale(if (canNext && last) pulse() else 1f)) {
                GameButton(
                    text = if (last) "LET'S RUN!" else if (canNext) "NEXT" else "SWIPE ALL 4 WAYS",
                    onClick = {
                        if (last) {
                            GameRepo.update { it.copy(onboardingDone = true) }
                            state.startRun()
                        } else page++
                    },
                    enabled = canNext,
                    modifier = Modifier.fillMaxWidth(),
                    height = 64.dp,
                    fontSize = 28,
                )
            }
            Spacer(Modifier.height(8.dp))
        }
    }
}

@Composable
private fun Title(t: String) = OutlinedText(t, display(30.sp, LocalPalette.current.accent), width = 8f, modifier = Modifier.fillMaxWidth())

@Composable
private fun Body(t: String) = Text(t, style = body(16.sp, color = Color(0xFFE6E8FF)), textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 8.dp))

@Composable
private fun PageWelcome() {
    Title("Welcome to the Monsoon Market!")
    Body("You're Zia, a Comet Courier. Parcels must fly across the floating bazaar before the rain washes the day away.")
    Spacer(Modifier.height(10.dp))
    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth().background(Color(0x33000000), RoundedCornerShape(14.dp)).padding(10.dp)) {
        GameIcon(GameIconKind.Parcel, Modifier.size(38.dp))
        Spacer(Modifier.width(10.dp))
        Text("Carry parcels on your head and toss them to customers at the stalls. Every parcel on your head adds to your score!", style = body(14.sp, color = Color.White))
    }
}

@Composable
private fun PageSwipe(done: Set<Char>) {
    Title("Swipe to move")
    Body("Swipe anywhere above this card. Try all four!")
    Spacer(Modifier.height(12.dp))
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
        listOf('L' to Pair(GameIconKind.Left, "Lane"), 'U' to Pair(GameIconKind.Up, "Jump"), 'D' to Pair(GameIconKind.Down, "Roll"), 'R' to Pair(GameIconKind.Right, "Lane")).forEach { (k, v) ->
            val ok = k in done
            val sc by animateFloatAsState(if (ok) 1.12f else 1f, spring(dampingRatio = 0.4f), label = "ok")
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(58.dp).scale(sc).background(if (ok) LocalPalette.current.success else Color(0x55000000), CircleShape)
                    .border(2.5.dp, Color(0x88FFFFFF), CircleShape), contentAlignment = Alignment.Center) {
                    GameIcon(if (ok) GameIconKind.Check else v.first, Modifier.size(28.dp))
                }
                Text(v.second, style = body(13.sp, color = Color.White), modifier = Modifier.padding(top = 4.dp))
            }
        }
    }
    Body("Double-tap for a Restock Crate: +3 parcels on your head. With 3 or more, a crash only knocks them off.")
}

@Composable
private fun PagePowers() {
    Title("Grab power-ups")
    Spacer(Modifier.height(8.dp))
    val items = listOf(GameIconKind.Magnet to "Star Magnet", GameIconKind.Glider to "Kite Glide", GameIconKind.Dash to "Comet Dash",
        GameIconKind.Double to "Lucky Twine", GameIconKind.Time to "Time Bubble", GameIconKind.Parcel to "Parcels")
    for (row in items.chunked(3)) {
        Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), horizontalArrangement = Arrangement.SpaceEvenly) {
            for ((ic, name) in row) Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.width(96.dp)) {
                Box(Modifier.size(52.dp).background(Color(0x44000000), CircleShape), contentAlignment = Alignment.Center) { GameIcon(ic, Modifier.size(34.dp)) }
                Text(name, style = body(12.sp, color = Color.White), textAlign = TextAlign.Center)
            }
        }
    }
    Body("Pass close to obstacles for a Close Shave. Five in a row unlocks Comet Mode!")
}

@Composable
private fun PageMarket() {
    Title("Unlock the whole market")
    Body("Earn coins on every run to open new districts, couriers, upgrades and themes.")
    Spacer(Modifier.height(10.dp))
    Catalog.districts.forEach { d ->
        Row(Modifier.fillMaxWidth().padding(vertical = 3.dp).background(Color(0x33000000), RoundedCornerShape(12.dp)).padding(horizontal = 12.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically) {
            GameIcon(if (d.id == 0) GameIconKind.Star else GameIconKind.Lock, Modifier.size(22.dp))
            Spacer(Modifier.width(10.dp))
            Text(d.name, style = body(15.sp, color = Color.White), modifier = Modifier.weight(1f))
            Text(if (d.id == 0) "OPEN" else "LOCKED", style = body(12.sp, color = if (d.id == 0) Color(0xFF86EFAC) else Color(0xFFFFD166)))
        }
    }
    Spacer(Modifier.height(4.dp))
}
