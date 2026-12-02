package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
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
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.GameProgress
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.PatternBackground
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.sin

private val tips = listOf(
    "Tip: swipe while your finger is still moving: the courier reacts at once.",
    "Tip: pass close to obstacles for a Close Shave. Five in a row = Comet Mode!",
    "Tip: every parcel on your head adds +1 to your score multiplier.",
    "Tip: pass a waving customer in their lane to toss them a parcel for tips.",
    "Tip: with 3 or more parcels on your head, a crash only knocks the parcels off.",
    "Tip: tarp slings bounce you up onto the bamboo scaffolds.",
    "Tip: double-tap for a Restock Crate: +3 parcels on your head.",
    "Tip: every Rush level makes the music bigger. Can you reach Rush 10?",
)

/** Animated "Comet Couriers" logo: letters drop in, a comet streaks across. */
@Composable
fun GameLogo(modifier: Modifier = Modifier, play: Boolean = true) {
    val t = remember { Animatable(if (play) 0f else 1f) }
    LaunchedEffect(Unit) { if (play) t.animateTo(1f, tween(1400, easing = LinearEasing)) }
    Box(modifier, contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxWidth().height(150.dp)) {
            val u = ((t.value - 0.35f) / 0.5f).coerceIn(0f, 1f)
            val x = -size.width * 0.2f + u * size.width * 1.25f
            val y = size.height * 0.18f + sin(u * 3f) * 10f
            val tail = Path().apply { moveTo(x, y); cubicTo(x - 120f, y + 10f, x - 260f, y + 60f, x - 420f, y + 40f) }
            drawPath(tail, Brush.horizontalGradient(listOf(Color(0x00FFD166), Color(0xCCFFD166)), startX = x - 420f, endX = x), style = Stroke(16f, cap = StrokeCap.Round))
            drawCircle(Color(0xFFFFF3C4), 16f, Offset(x, y))
            drawCircle(Color(0x88FFD166), 30f * (0.8f + 0.2f * sin(t.value * 30f)), Offset(x, y))
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Row {
                "COMET".forEachIndexed { i, ch ->
                    val k = ((t.value * 1.6f - i * 0.08f) / 0.4f).coerceIn(0f, 1f)
                    OutlinedText(ch.toString(), display(64.sp), width = 12f,
                        brush = Brush.verticalGradient(listOf(Color(0xFFFFE08A), Color(0xFFFF7A2F))),
                        modifier = Modifier.graphicsLayer { translationY = (1f - k) * -260f; alpha = k; rotationZ = (i - 2) * 2.5f })
                }
            }
            Row {
                "COURIERS".forEachIndexed { i, ch ->
                    val k = ((t.value * 1.6f - 0.3f - i * 0.05f) / 0.4f).coerceIn(0f, 1f)
                    OutlinedText(ch.toString(), display(40.sp), width = 10f,
                        brush = Brush.verticalGradient(listOf(Color(0xFF8FFFF6), Color(0xFF2FB5B5))),
                        modifier = Modifier.graphicsLayer { translationY = (1f - k) * 200f; alpha = k })
                }
            }
        }
    }
}

@Composable
fun SplashScreen(state: AppState) {
    val ready by GameLink.ready.collectAsState()
    val bar = remember { Animatable(0f) }
    val tip = remember { tips.random() }
    LaunchedEffect(Unit) {
        launch { bar.animateTo(0.85f, tween(2200, easing = FastOutSlowInEasing)) }
        delay(1500)
        var waited = 0
        while (!GameLink.ready.value && waited < 9000) { delay(100); waited += 100 }
        bar.animateTo(1f, tween(250))
        delay(150)
        if (GameRepo.data.onboardingDone) state.goHome() else state.go(Screen.Onboarding)
    }
    PatternBackground {
        Column(Modifier.fillMaxSize().padding(horizontal = 30.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            Spacer(Modifier.weight(1f))
            GameLogo()
            OutlinedText("Deliver at the speed of a comet", body(16.sp, color = Color(0xFFFFE6B8)), width = 4f, modifier = Modifier.padding(top = 6.dp))
            Spacer(Modifier.weight(1f))
            GameProgress(if (ready) bar.value else bar.value * 0.95f, Modifier.fillMaxWidth().padding(horizontal = 20.dp), height = 18.dp)
            Spacer(Modifier.height(14.dp))
            OutlinedText(tip, body(14.sp, color = Color.White), width = 3f, align = TextAlign.Center, modifier = Modifier.padding(horizontal = 12.dp))
            Spacer(Modifier.height(48.dp))
        }
    }
}
