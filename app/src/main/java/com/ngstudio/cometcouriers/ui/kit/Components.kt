package com.ngstudio.cometcouriers.ui.kit

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.ngstudio.cometcouriers.fx.Haptics
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.backgroundBrush
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import org.json.JSONObject
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random

/** Every tap: a UI sound (played by the game's mixer) and a light haptic tick. */
fun uiFeedback(sound: String = "ui_tap") {
    GameLink.command("sfx", JSONObject().put("name", sound))
    Haptics.play("tick")
}

/** Text with a dark outline (stroke pass + fill pass): readable over any 3D background. */
@Composable
fun OutlinedText(
    text: String,
    style: TextStyle,
    modifier: Modifier = Modifier,
    outline: Color = Color(0xE6140F2E),
    width: Float = 7f,
    align: TextAlign = TextAlign.Center,
    brush: Brush? = null,
) {
    Box(modifier) {
        Text(text, style = style.copy(drawStyle = Stroke(width = width), color = outline, shadow = null), textAlign = align)
        if (brush != null) Text(text, style = style.copy(brush = brush), textAlign = align)
        else Text(text, style = style, textAlign = align)
    }
}

/** Chunky game button with a 3D bottom edge that presses down. */
@Composable
fun GameButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    color: Color = LocalPalette.current.primary,
    edge: Color = LocalPalette.current.primaryEdge,
    enabled: Boolean = true,
    height: Dp = 58.dp,
    fontSize: Int = 24,
    sound: String = "ui_tap",
    leading: (@Composable () -> Unit)? = null,
) {
    val src = remember { MutableInteractionSource() }
    val pressed by src.collectIsPressedAsState()
    val drop by animateFloatAsState(if (pressed) 1f else 0f, spring(dampingRatio = 0.5f, stiffness = 900f), label = "press")
    val edgeH = 6.dp
    val c = if (enabled) color else Color(0xFF6B6F86)
    val e = if (enabled) edge else Color(0xFF474A5E)
    Box(
        modifier
            .height(height + edgeH)
            .clickable(interactionSource = src, indication = null, enabled = enabled) { uiFeedback(sound); onClick() },
    ) {
        Box(Modifier.fillMaxWidth().height(height).offset(y = edgeH).background(e, RoundedCornerShape(height / 2.6f)))
        Box(
            Modifier.fillMaxWidth().height(height).offset(y = edgeH * drop)
                .background(Brush.verticalGradient(listOf(c.lighter(0.18f), c)), RoundedCornerShape(height / 2.6f))
                .border(2.dp, Color(0x33FFFFFF), RoundedCornerShape(height / 2.6f)),
            contentAlignment = Alignment.Center,
        ) {
            // glossy highlight
            Box(Modifier.align(Alignment.TopCenter).padding(top = 5.dp, start = 14.dp, end = 14.dp).fillMaxWidth().height(height * 0.28f)
                .background(Color(0x2EFFFFFF), RoundedCornerShape(height / 3f)))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.Center, modifier = Modifier.padding(horizontal = 14.dp)) {
                leading?.invoke()
                if (leading != null && text.isNotEmpty()) Spacer(Modifier.width(8.dp))
                if (text.isNotEmpty()) OutlinedText(text, display(fontSize.sp), width = 6f)
            }
        }
    }
}

/** Small round icon button (top bar, side rails) with an optional red badge. */
@Composable
fun RoundIconButton(
    icon: GameIconKind,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    size: Dp = 54.dp,
    badge: Int = 0,
    label: String? = null,
    color: Color = LocalPalette.current.panel,
) {
    val src = remember { MutableInteractionSource() }
    val pressed by src.collectIsPressedAsState()
    val s by animateFloatAsState(if (pressed) 0.9f else 1f, spring(dampingRatio = 0.45f), label = "rb")
    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.size(size).scale(s).clickable(interactionSource = src, indication = null) { uiFeedback(); onClick() }) {
            Box(Modifier.fillMaxSize().offset(y = 3.dp).background(Color(0x66000000), CircleShape))
            Box(
                Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(color.lighter(0.25f), color)), CircleShape)
                    .border(2.5.dp, Color(0x55FFFFFF), CircleShape),
                contentAlignment = Alignment.Center,
            ) { GameIcon(icon, Modifier.size(size * 0.56f)) }
            if (badge > 0) Badge(badge, Modifier.align(Alignment.TopEnd).offset(x = 4.dp, y = (-4).dp))
        }
        if (label != null) OutlinedText(label, body(11.sp, color = Color.White), width = 4f, modifier = Modifier.padding(top = 2.dp))
    }
}

@Composable
fun Badge(n: Int, modifier: Modifier = Modifier) {
    Box(modifier.size(22.dp).background(Color(0xFFEF4444), CircleShape).border(2.dp, Color.White, CircleShape), contentAlignment = Alignment.Center) {
        Text(if (n > 9) "9+" else n.toString(), style = body(11.sp, color = Color.White))
    }
}

/** A rounded card with the theme's panel gradient, border and top highlight. */
@Composable
fun Panel(
    modifier: Modifier = Modifier,
    color: Color = LocalPalette.current.panel,
    radius: Dp = 22.dp,
    padding: Dp = 16.dp,
    content: @Composable ColumnScope.() -> Unit,
) {
    val p = LocalPalette.current
    Column(
        modifier
            .drawBehind {
                drawRoundRect(Color(0x55000000), topLeft = Offset(0f, 5.dp.toPx()), size = size, cornerRadius = CornerRadius(radius.toPx()))
            }
            .background(Brush.verticalGradient(listOf(color.lighter(0.1f), color)), RoundedCornerShape(radius))
            .border(2.5.dp, Brush.verticalGradient(listOf(p.panelLight, p.panelEdge)), RoundedCornerShape(radius))
            .padding(padding),
        content = content,
    )
}

/** Coins / gems pill for the top bar. */
@Composable
fun CurrencyChip(kind: GameIconKind, amount: Int, modifier: Modifier = Modifier, onPlus: (() -> Unit)? = null) {
    val shown = remember { Animatable(amount.toFloat()) }
    LaunchedEffect(amount) { shown.animateTo(amount.toFloat(), tween(650, easing = FastOutSlowInEasing)) }
    Row(
        modifier.height(36.dp).background(Color(0x99141238), RoundedCornerShape(18.dp)).border(2.dp, Color(0x40FFFFFF), RoundedCornerShape(18.dp))
            .padding(start = 4.dp, end = if (onPlus != null) 4.dp else 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        GameIcon(kind, Modifier.size(28.dp))
        Spacer(Modifier.width(6.dp))
        OutlinedText(fmt(shown.value.toInt()), display(18.sp), width = 5f)
        if (onPlus != null) {
            Spacer(Modifier.width(6.dp))
            Box(Modifier.size(26.dp).background(LocalPalette.current.success, CircleShape).clickable { uiFeedback(); onPlus() }, contentAlignment = Alignment.Center) {
                Text("+", style = display(20.sp))
            }
        }
    }
}

@Composable
fun GameProgress(progress: Float, modifier: Modifier = Modifier, color: Color = LocalPalette.current.accent, height: Dp = 16.dp) {
    val anim by animateFloatAsState(progress.coerceIn(0f, 1f), tween(700), label = "prog")
    Box(modifier.height(height).background(Color(0x66000000), RoundedCornerShape(height / 2)).border(1.5.dp, Color(0x33FFFFFF), RoundedCornerShape(height / 2))) {
        Box(Modifier.fillMaxWidth(anim).height(height).background(Brush.verticalGradient(listOf(color.lighter(0.25f), color)), RoundedCornerShape(height / 2)))
    }
}

@Composable
fun GameToggle(checked: Boolean, onChange: (Boolean) -> Unit) {
    val p = LocalPalette.current
    val x by animateFloatAsState(if (checked) 1f else 0f, spring(dampingRatio = 0.6f), label = "tg")
    Box(
        Modifier.size(width = 62.dp, height = 34.dp).background(if (checked) p.success else Color(0xFF4B4F6B), RoundedCornerShape(17.dp))
            .border(2.dp, Color(0x40FFFFFF), RoundedCornerShape(17.dp)).clickable { uiFeedback("ui_toggle"); onChange(!checked) }.padding(4.dp),
    ) {
        Box(Modifier.offset(x = 28.dp * x).size(26.dp).background(Color.White, CircleShape))
    }
}

@Composable
fun GameSlider(value: Float, onChange: (Float) -> Unit, modifier: Modifier = Modifier) {
    val p = LocalPalette.current
    var w by remember { mutableStateOf(1f) }
    Box(
        modifier.height(34.dp).pointerInput(Unit) {
            w = size.width.toFloat()
            detectTapGestures { onChange((it.x / size.width).coerceIn(0f, 1f)) }
        }.pointerInput(Unit) {
            detectHorizontalDragGestures { change, _ -> onChange((change.position.x / size.width).coerceIn(0f, 1f)) }
        },
        contentAlignment = Alignment.CenterStart,
    ) {
        GameProgress(value, Modifier.fillMaxWidth(), p.secondary, 14.dp)
        Canvas(Modifier.fillMaxSize()) {
            val cx = value.coerceIn(0f, 1f) * size.width
            drawCircle(Color(0x55000000), 15.dp.toPx(), Offset(cx, size.height / 2 + 2.dp.toPx()))
            drawCircle(Color.White, 14.dp.toPx(), Offset(cx, size.height / 2))
        }
    }
}

@Composable
fun GameTabs(tabs: List<String>, selected: Int, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    val p = LocalPalette.current
    Row(modifier.background(Color(0x66000000), RoundedCornerShape(20.dp)).padding(4.dp)) {
        tabs.forEachIndexed { i, t ->
            val on = i == selected
            Box(
                Modifier.weight(1f).height(38.dp)
                    .background(if (on) Brush.verticalGradient(listOf(p.secondary.lighter(0.2f), p.secondary)) else Brush.verticalGradient(listOf(Color.Transparent, Color.Transparent)), RoundedCornerShape(16.dp))
                    .clickable { if (!on) { uiFeedback(); onSelect(i) } },
                contentAlignment = Alignment.Center,
            ) { OutlinedText(t, display(15.sp, if (on) Color.White else Color(0xFFC8CBEA)), width = if (on) 5f else 0.1f) }
        }
    }
}

/** Full-screen page background: theme gradient with a soft rangoli-dot pattern. */
@Composable
fun PatternBackground(modifier: Modifier = Modifier, content: @Composable BoxScope.() -> Unit) {
    val p = LocalPalette.current
    Box(modifier.fillMaxSize().background(backgroundBrush(p)).drawBehind {
        val step = 46.dp.toPx()
        var y = 0f
        var row = 0
        while (y < size.height + step) {
            var x = if (row % 2 == 0) 0f else step / 2
            while (x < size.width + step) {
                drawCircle(Color(0x10FFFFFF), 3.dp.toPx(), Offset(x, y))
                for (k in 0 until 4) {
                    val a = k * Math.PI / 2
                    drawCircle(Color(0x0AFFFFFF), 2.dp.toPx(), Offset(x + (cos(a) * 9.dp.toPx()).toFloat(), y + (sin(a) * 9.dp.toPx()).toFloat()))
                }
                x += step
            }
            y += step * 0.75f
            row++
        }
    }, content = content)
}

/** Modal game dialog: dim + pop-in card. */
@Composable
fun GameDialog(
    title: String,
    onDismiss: (() -> Unit)?,
    celebrate: Any? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    Dialog(onDismissRequest = { onDismiss?.invoke() }, properties = DialogProperties(usePlatformDefaultWidth = false, dismissOnClickOutside = onDismiss != null, dismissOnBackPress = onDismiss != null)) {
        val appear = remember { Animatable(0.6f) }
        LaunchedEffect(Unit) { appear.animateTo(1f, spring(dampingRatio = 0.55f, stiffness = Spring.StiffnessMediumLow)) }
        Box(Modifier.fillMaxWidth().padding(horizontal = 22.dp).graphicsLayer { scaleX = appear.value; scaleY = appear.value; alpha = ((appear.value - 0.6f) / 0.4f).coerceIn(0f, 1f) }) {
            Panel(Modifier.fillMaxWidth().widthIn(max = 460.dp).padding(top = 22.dp), padding = 20.dp) {
                Spacer(Modifier.height(16.dp))
                content()
            }
            // title ribbon
            Box(Modifier.align(Alignment.TopCenter).background(Brush.verticalGradient(listOf(LocalPalette.current.primary.lighter(0.2f), LocalPalette.current.primary)), RoundedCornerShape(16.dp))
                .border(2.dp, Color(0x55FFFFFF), RoundedCornerShape(16.dp)).padding(horizontal = 22.dp, vertical = 6.dp)) {
                OutlinedText(title, display(22.sp), width = 6f)
            }
            if (celebrate != null) Box(Modifier.matchParentSize()) { Confetti(celebrate) }
            if (onDismiss != null) {
                Box(Modifier.align(Alignment.TopEnd).offset(x = 6.dp, y = 10.dp).size(38.dp).background(Color(0xFFEF4444), CircleShape)
                    .border(2.5.dp, Color.White, CircleShape).clickable { uiFeedback("ui_back"); onDismiss() }, contentAlignment = Alignment.Center) {
                    GameIcon(GameIconKind.Close, Modifier.size(18.dp))
                }
            }
        }
    }
}

/** A short burst of confetti over its box, replayed whenever [key] changes. */
@Composable
fun Confetti(key: Any, modifier: Modifier = Modifier) {
    val t = remember { Animatable(1f) }
    LaunchedEffect(key) { t.snapTo(0f); t.animateTo(1f, tween(1800, easing = LinearEasing)) }
    val pieces = remember(key) {
        val r = Random(key.hashCode())
        List(70) { floatArrayOf(r.nextFloat(), r.nextFloat() * 0.3f, r.nextFloat() * 2f - 1f, r.nextFloat(), r.nextInt(6).toFloat()) }
    }
    val cols = listOf(Color(0xFFFF7A2F), Color(0xFFFFD166), Color(0xFF2FB5B5), Color(0xFFE5487A), Color(0xFF9BE564), Color(0xFF6C63D9))
    if (t.value < 1f) Canvas(modifier.fillMaxSize()) {
        val u = t.value
        for (p in pieces) {
            val x = (p[0] + p[2] * 0.25f * u) * size.width
            val y = (p[1] - 0.2f + u * (1.1f + p[3] * 0.5f)) * size.height
            val s = 9.dp.toPx()
            rotateRect(this, x, y, s, u * 12f + p[3] * 6f, cols[p[4].toInt()].copy(alpha = (1f - u).coerceIn(0f, 1f)))
        }
    }
}

private fun rotateRect(ds: androidx.compose.ui.graphics.drawscope.DrawScope, x: Float, y: Float, s: Float, a: Float, c: Color) {
    ds.drawRect(c, topLeft = Offset(x - s / 2, y - s * abs(cos(a)) / 4), size = Size(s, s * 0.5f * (0.4f + abs(cos(a)))))
}

private fun abs(v: Float) = kotlin.math.abs(v)

/** Gently pulsing scale (for the RUN button and claimable rewards). */
@Composable
fun pulse(min: Float = 0.96f, max: Float = 1.04f, ms: Int = 900): Float {
    val tr = rememberInfiniteTransition(label = "pulse")
    val v by tr.animateFloat(min, max, infiniteRepeatable(tween(ms, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "p")
    return v
}

fun Color.lighter(f: Float) = Color(red + (1 - red) * f, green + (1 - green) * f, blue + (1 - blue) * f, alpha)
fun Color.darker(f: Float) = Color(red * (1 - f), green * (1 - f), blue * (1 - f), alpha)

fun fmt(n: Int): String = "%,d".format(n)

@Composable
fun AppearAnim(visible: Boolean, content: @Composable () -> Unit) {
    AnimatedVisibility(visible, enter = fadeIn(tween(180)) + scaleIn(initialScale = 0.85f), exit = fadeOut(tween(150)) + scaleOut(targetScale = 0.9f)) { content() }
}
