package com.ngstudio.cometcouriers.ui.kit

import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/** Every icon of the game UI, drawn in code in one chunky outlined style (no bitmaps). */
enum class GameIconKind {
    Coin, Gem, Gear, Home, Shop, Crew, Worlds, Quests, Play, Lock, Check, Close, Back, Calendar, Wheel, Pass, Route,
    Trophy, Star, Music, Sound, Vibrate, Graphics, Info, Shield, Scooter, Magnet, Glider, Dash, Double, Time, Parcel,
    Gift, Ad, Plus, Rank, Hand, Up, Down, Left, Right, Pause, Refresh, Doc, Palette, Trail, Sticker, Rival, Bolt, Heart,
}

private val INK = Color(0xFF1A1438)

@Composable
fun GameIcon(kind: GameIconKind, modifier: Modifier = Modifier, tint: Color? = null) {
    Canvas(modifier) { drawGameIcon(kind, tint) }
}

private fun DrawScope.outline(path: Path, fill: Color, w: Float = size.minDimension * 0.08f) {
    drawPath(path, fill)
    drawPath(path, INK, style = Stroke(w, join = StrokeJoin.Round, cap = StrokeCap.Round))
}

private fun DrawScope.circleO(c: Offset, r: Float, fill: Color) {
    drawCircle(fill, r, c)
    drawCircle(INK, r, c, style = Stroke(size.minDimension * 0.08f))
}

private fun DrawScope.rrO(l: Float, t: Float, w: Float, h: Float, r: Float, fill: Color) {
    drawRoundRect(fill, Offset(l, t), Size(w, h), CornerRadius(r))
    drawRoundRect(INK, Offset(l, t), Size(w, h), CornerRadius(r), style = Stroke(size.minDimension * 0.08f))
}

private fun star(cx: Float, cy: Float, ro: Float, ri: Float, n: Int = 5, rot: Float = -90f): Path {
    val p = Path()
    for (i in 0 until n * 2) {
        val r = if (i % 2 == 0) ro else ri
        val a = (rot + i * 180f / n) * PI.toFloat() / 180f
        val x = cx + cos(a) * r
        val y = cy + sin(a) * r
        if (i == 0) p.moveTo(x, y) else p.lineTo(x, y)
    }
    p.close()
    return p
}

private fun poly(vararg pts: Float): Path {
    val p = Path()
    p.moveTo(pts[0], pts[1])
    var i = 2
    while (i < pts.size) { p.lineTo(pts[i], pts[i + 1]); i += 2 }
    p.close()
    return p
}

fun DrawScope.drawGameIcon(kind: GameIconKind, tint: Color? = null) {
    val s = size.minDimension
    val c = Offset(size.width / 2, size.height / 2)
    val w = s * 0.08f
    fun X(f: Float) = c.x + (f - 0.5f) * s
    fun Y(f: Float) = c.y + (f - 0.5f) * s
    val white = tint ?: Color.White
    when (kind) {
        GameIconKind.Coin -> {
            circleO(c, s * 0.44f, Color(0xFFFFB81C))
            drawCircle(Color(0xFFFFD84D), s * 0.32f, c)
            outline(star(c.x, c.y, s * 0.2f, s * 0.09f), Color(0xFFFFB81C), w * 0.6f)
        }
        GameIconKind.Gem -> {
            val p = poly(X(0.2f), Y(0.36f), X(0.35f), Y(0.16f), X(0.65f), Y(0.16f), X(0.8f), Y(0.36f), X(0.5f), Y(0.88f))
            outline(p, Color(0xFF22D3EE))
            drawPath(poly(X(0.35f), Y(0.16f), X(0.5f), Y(0.36f), X(0.65f), Y(0.16f)), Color(0xFF7EF0FF))
            drawLine(INK, Offset(X(0.2f), Y(0.36f)), Offset(X(0.8f), Y(0.36f)), w * 0.6f)
        }
        GameIconKind.Gear -> {
            val p = Path()
            val n = 8
            for (i in 0 until n * 2) {
                val r = if (i % 2 == 0) s * 0.44f else s * 0.34f
                val a1 = (i * PI / n).toFloat()
                val a2 = ((i + 1) * PI / n).toFloat()
                val x1 = c.x + cos(a1) * r; val y1 = c.y + sin(a1) * r
                val x2 = c.x + cos(a2) * r; val y2 = c.y + sin(a2) * r
                if (i == 0) p.moveTo(x1, y1) else p.lineTo(x1, y1)
                p.lineTo(x2, y2)
            }
            p.close()
            outline(p, tint ?: Color(0xFFCBD5E1))
            circleO(c, s * 0.14f, Color(0xFF475569))
        }
        GameIconKind.Home -> {
            outline(poly(X(0.12f), Y(0.48f), X(0.5f), Y(0.14f), X(0.88f), Y(0.48f), X(0.78f), Y(0.48f), X(0.78f), Y(0.86f), X(0.22f), Y(0.86f), X(0.22f), Y(0.48f)), tint ?: Color(0xFFFFB347))
            rrO(X(0.42f), Y(0.6f), s * 0.16f, s * 0.26f, s * 0.04f, Color(0xFF8B4513))
        }
        GameIconKind.Shop -> {
            rrO(X(0.16f), Y(0.34f), s * 0.68f, s * 0.52f, s * 0.1f, tint ?: Color(0xFFFF6FB5))
            drawArc(INK, 180f, 180f, false, Offset(X(0.32f), Y(0.14f)), Size(s * 0.36f, s * 0.42f), style = Stroke(w * 1.1f, cap = StrokeCap.Round))
            outline(star(X(0.5f), Y(0.6f), s * 0.13f, s * 0.06f), Color(0xFFFFD166), w * 0.6f)
        }
        GameIconKind.Crew -> {
            circleO(Offset(X(0.5f), Y(0.34f)), s * 0.18f, Color(0xFFF2C9A5))
            outline(Path().apply {
                moveTo(X(0.16f), Y(0.88f)); cubicTo(X(0.16f), Y(0.56f), X(0.84f), Y(0.56f), X(0.84f), Y(0.88f)); close()
            }, tint ?: Color(0xFF2FB5B5))
            drawArc(Color(0xFF3B2A1A), 180f, 180f, true, Offset(X(0.32f), Y(0.15f)), Size(s * 0.36f, s * 0.26f))
        }
        GameIconKind.Worlds -> {
            circleO(c, s * 0.4f, tint ?: Color(0xFF38BDF8))
            outline(poly(X(0.25f), Y(0.35f), X(0.45f), Y(0.28f), X(0.55f), Y(0.45f), X(0.42f), Y(0.62f), X(0.3f), Y(0.55f)), Color(0xFF4ADE80), w * 0.6f)
            outline(poly(X(0.6f), Y(0.6f), X(0.75f), Y(0.55f), X(0.72f), Y(0.75f)), Color(0xFF4ADE80), w * 0.6f)
        }
        GameIconKind.Quests -> {
            rrO(X(0.2f), Y(0.14f), s * 0.6f, s * 0.72f, s * 0.08f, tint ?: Color(0xFFFDE68A))
            for (i in 0 until 3) drawLine(INK, Offset(X(0.32f), Y(0.32f + i * 0.14f)), Offset(X(0.68f), Y(0.32f + i * 0.14f)), w * 0.7f, StrokeCap.Round)
            outline(star(X(0.72f), Y(0.76f), s * 0.18f, s * 0.08f), Color(0xFFFF7A2F), w * 0.6f)
        }
        GameIconKind.Play -> outline(poly(X(0.3f), Y(0.18f), X(0.82f), Y(0.5f), X(0.3f), Y(0.82f)), white)
        GameIconKind.Lock -> {
            drawArc(INK, 180f, 180f, false, Offset(X(0.3f), Y(0.14f)), Size(s * 0.4f, s * 0.44f), style = Stroke(w * 1.6f))
            rrO(X(0.2f), Y(0.4f), s * 0.6f, s * 0.46f, s * 0.08f, tint ?: Color(0xFFFFC61A))
            drawCircle(INK, s * 0.06f, Offset(X(0.5f), Y(0.6f)))
        }
        GameIconKind.Check -> drawPath(Path().apply { moveTo(X(0.18f), Y(0.52f)); lineTo(X(0.42f), Y(0.76f)); lineTo(X(0.84f), Y(0.26f)) }, white, style = Stroke(s * 0.14f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        GameIconKind.Close -> {
            drawLine(white, Offset(X(0.22f), Y(0.22f)), Offset(X(0.78f), Y(0.78f)), s * 0.16f, StrokeCap.Round)
            drawLine(white, Offset(X(0.78f), Y(0.22f)), Offset(X(0.22f), Y(0.78f)), s * 0.16f, StrokeCap.Round)
        }
        GameIconKind.Back, GameIconKind.Left -> drawPath(Path().apply { moveTo(X(0.64f), Y(0.16f)); lineTo(X(0.3f), Y(0.5f)); lineTo(X(0.64f), Y(0.84f)) }, white, style = Stroke(s * 0.16f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        GameIconKind.Right -> drawPath(Path().apply { moveTo(X(0.36f), Y(0.16f)); lineTo(X(0.7f), Y(0.5f)); lineTo(X(0.36f), Y(0.84f)) }, white, style = Stroke(s * 0.16f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        GameIconKind.Up -> drawPath(Path().apply { moveTo(X(0.16f), Y(0.64f)); lineTo(X(0.5f), Y(0.3f)); lineTo(X(0.84f), Y(0.64f)) }, white, style = Stroke(s * 0.16f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        GameIconKind.Down -> drawPath(Path().apply { moveTo(X(0.16f), Y(0.36f)); lineTo(X(0.5f), Y(0.7f)); lineTo(X(0.84f), Y(0.36f)) }, white, style = Stroke(s * 0.16f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        GameIconKind.Calendar -> {
            rrO(X(0.14f), Y(0.2f), s * 0.72f, s * 0.66f, s * 0.1f, Color.White)
            drawRoundRect(tint ?: Color(0xFFEF4444), Offset(X(0.14f), Y(0.2f)), Size(s * 0.72f, s * 0.2f), CornerRadius(s * 0.1f))
            for (i in 0 until 2) drawLine(INK, Offset(X(0.32f + i * 0.36f), Y(0.12f)), Offset(X(0.32f + i * 0.36f), Y(0.28f)), w * 1.2f, StrokeCap.Round)
            outline(star(X(0.5f), Y(0.6f), s * 0.15f, s * 0.07f), Color(0xFFFFD166), w * 0.5f)
        }
        GameIconKind.Wheel -> {
            val cols = listOf(Color(0xFFFF7A2F), Color(0xFFFFD166), Color(0xFF2FB5B5), Color(0xFFE5487A))
            for (i in 0 until 8) drawArc(cols[i % 4], i * 45f, 45f, true, Offset(X(0.1f), Y(0.1f)), Size(s * 0.8f, s * 0.8f))
            drawCircle(INK, s * 0.4f, c, style = Stroke(w))
            circleO(c, s * 0.09f, Color.White)
            outline(poly(X(0.44f), Y(0.02f), X(0.56f), Y(0.02f), X(0.5f), Y(0.18f)), Color.White, w * 0.6f)
        }
        GameIconKind.Pass -> {
            outline(Path().apply {
                moveTo(X(0.1f), Y(0.28f)); lineTo(X(0.9f), Y(0.28f)); lineTo(X(0.9f), Y(0.42f))
                quadraticTo(X(0.8f), Y(0.5f), X(0.9f), Y(0.58f)); lineTo(X(0.9f), Y(0.72f)); lineTo(X(0.1f), Y(0.72f)); lineTo(X(0.1f), Y(0.58f))
                quadraticTo(X(0.2f), Y(0.5f), X(0.1f), Y(0.42f)); close()
            }, tint ?: Color(0xFFA78BFA))
            outline(star(X(0.5f), Y(0.5f), s * 0.14f, s * 0.06f), Color(0xFFFFD166), w * 0.5f)
        }
        GameIconKind.Route -> {
            rrO(X(0.12f), Y(0.16f), s * 0.76f, s * 0.68f, s * 0.08f, Color(0xFFFDE68A))
            drawPath(Path().apply { moveTo(X(0.22f), Y(0.72f)); cubicTo(X(0.4f), Y(0.3f), X(0.55f), Y(0.8f), X(0.76f), Y(0.3f)) }, Color(0xFFEF4444), style = Stroke(w, cap = StrokeCap.Round))
            circleO(Offset(X(0.76f), Y(0.3f)), s * 0.07f, Color(0xFFEF4444))
        }
        GameIconKind.Trophy -> {
            outline(Path().apply { moveTo(X(0.26f), Y(0.16f)); lineTo(X(0.74f), Y(0.16f)); cubicTo(X(0.74f), Y(0.56f), X(0.26f), Y(0.56f), X(0.26f), Y(0.16f)); close() }, tint ?: Color(0xFFFFC61A))
            rrO(X(0.44f), Y(0.5f), s * 0.12f, s * 0.2f, 0f, Color(0xFFFFC61A))
            rrO(X(0.3f), Y(0.7f), s * 0.4f, s * 0.14f, s * 0.04f, Color(0xFF8B5A2B))
        }
        GameIconKind.Star -> outline(star(c.x, c.y, s * 0.44f, s * 0.2f), tint ?: Color(0xFFFFD166))
        GameIconKind.Music -> {
            drawLine(white, Offset(X(0.62f), Y(0.18f)), Offset(X(0.62f), Y(0.68f)), w * 1.3f)
            drawLine(white, Offset(X(0.62f), Y(0.18f)), Offset(X(0.82f), Y(0.3f)), w * 1.3f, StrokeCap.Round)
            drawOval(white, Offset(X(0.32f), Y(0.6f)), Size(s * 0.32f, s * 0.24f))
        }
        GameIconKind.Sound -> {
            outline(poly(X(0.14f), Y(0.38f), X(0.32f), Y(0.38f), X(0.54f), Y(0.18f), X(0.54f), Y(0.82f), X(0.32f), Y(0.62f), X(0.14f), Y(0.62f)), white, w * 0.6f)
            drawArc(white, -45f, 90f, false, Offset(X(0.5f), Y(0.32f)), Size(s * 0.24f, s * 0.36f), style = Stroke(w, cap = StrokeCap.Round))
            drawArc(white, -45f, 90f, false, Offset(X(0.48f), Y(0.2f)), Size(s * 0.4f, s * 0.6f), style = Stroke(w, cap = StrokeCap.Round))
        }
        GameIconKind.Vibrate -> {
            rrO(X(0.32f), Y(0.14f), s * 0.36f, s * 0.72f, s * 0.08f, white)
            for (sx in listOf(-1f, 1f)) for (k in 0 until 2) drawLine(white, Offset(c.x + sx * s * (0.27f + k * 0.1f), Y(0.36f)), Offset(c.x + sx * s * (0.27f + k * 0.1f), Y(0.64f)), w * 0.8f, StrokeCap.Round)
        }
        GameIconKind.Graphics -> {
            outline(star(c.x, c.y, s * 0.42f, s * 0.12f, 4, -90f), tint ?: Color(0xFF7DD3FC))
            outline(star(X(0.78f), Y(0.22f), s * 0.13f, s * 0.04f, 4, -90f), Color(0xFFFFD166), w * 0.5f)
        }
        GameIconKind.Info -> {
            circleO(c, s * 0.42f, tint ?: Color(0xFF38BDF8))
            drawLine(Color.White, Offset(c.x, Y(0.45f)), Offset(c.x, Y(0.72f)), s * 0.12f, StrokeCap.Round)
            drawCircle(Color.White, s * 0.07f, Offset(c.x, Y(0.28f)))
        }
        GameIconKind.Shield -> outline(Path().apply {
            moveTo(c.x, Y(0.1f)); lineTo(X(0.84f), Y(0.24f)); cubicTo(X(0.84f), Y(0.62f), X(0.64f), Y(0.82f), c.x, Y(0.92f))
            cubicTo(X(0.36f), Y(0.82f), X(0.16f), Y(0.62f), X(0.16f), Y(0.24f)); close()
        }, tint ?: Color(0xFF60A5FA))
        GameIconKind.Scooter -> {   // v3: Restock Crate / head-load stack (the save key is still "scooters")
            rrO(X(0.16f), Y(0.62f), s * 0.68f, s * 0.26f, s * 0.05f, tint ?: Color(0xFFD9A066))
            rrO(X(0.24f), Y(0.38f), s * 0.52f, s * 0.24f, s * 0.05f, Color(0xFFE5487A))
            rrO(X(0.3f), Y(0.14f), s * 0.4f, s * 0.24f, s * 0.05f, Color(0xFFC9CED6))
            drawLine(Color(0xFFD62F2F), Offset(X(0.5f), Y(0.62f)), Offset(X(0.5f), Y(0.88f)), w, StrokeCap.Round)
            drawLine(Color(0xFFD62F2F), Offset(X(0.16f), Y(0.75f)), Offset(X(0.84f), Y(0.75f)), w, StrokeCap.Round)
        }
        GameIconKind.Magnet -> {
            drawArc(Color(0xFFE94E4E), 0f, 180f, false, Offset(X(0.2f), Y(0.2f)), Size(s * 0.6f, s * 0.6f), style = Stroke(s * 0.18f))
            rrO(X(0.15f), Y(0.2f), s * 0.18f, s * 0.32f, 0f, Color(0xFFE94E4E))
            rrO(X(0.67f), Y(0.2f), s * 0.18f, s * 0.32f, 0f, Color(0xFF3B82F6))
            rrO(X(0.15f), Y(0.12f), s * 0.18f, s * 0.12f, 0f, Color.White)
            rrO(X(0.67f), Y(0.12f), s * 0.18f, s * 0.12f, 0f, Color.White)
        }
        GameIconKind.Glider -> {
            outline(poly(X(0.06f), Y(0.56f), X(0.5f), Y(0.28f), X(0.94f), Y(0.56f), X(0.5f), Y(0.46f)), Color(0xFF7DD3FC))
            rrO(X(0.44f), Y(0.44f), s * 0.12f, s * 0.36f, s * 0.04f, Color(0xFFF97316))
        }
        GameIconKind.Dash -> {
            for (k in 0 until 3) drawLine(Color(0xFFFDE047), Offset(X(0.08f), Y(0.36f + k * 0.14f)), Offset(X(0.42f), Y(0.36f + k * 0.14f)), w * 1.1f, StrokeCap.Round)
            circleO(Offset(X(0.62f), c.y), s * 0.26f, Color(0xFFFB923C))
        }
        GameIconKind.Double -> {   // v3: Lucky Twine (the upgrade id is still "double")
            circleO(Offset(X(0.44f), Y(0.5f)), s * 0.3f, Color(0xFFD62F2F))
            drawLine(Color(0xFFFF8A80), Offset(X(0.22f), Y(0.36f)), Offset(X(0.64f), Y(0.68f)), w, StrokeCap.Round)
            drawLine(Color(0xFFFF8A80), Offset(X(0.26f), Y(0.62f)), Offset(X(0.62f), Y(0.3f)), w, StrokeCap.Round)
            drawLine(Color(0xFFD62F2F), Offset(X(0.7f), Y(0.66f)), Offset(X(0.88f), Y(0.86f)), w, StrokeCap.Round)
        }
        GameIconKind.Time -> {
            circleO(c, s * 0.4f, Color(0xFFA78BFA))
            drawLine(Color.White, c, Offset(c.x, Y(0.24f)), w * 1.2f, StrokeCap.Round)
            drawLine(Color.White, c, Offset(X(0.7f), c.y), w * 1.2f, StrokeCap.Round)
        }
        GameIconKind.Parcel, GameIconKind.Gift -> {
            rrO(X(0.14f), Y(0.32f), s * 0.72f, s * 0.56f, s * 0.08f, if (kind == GameIconKind.Gift) Color(0xFFE5487A) else Color(0xFFD9A066))
            drawRect(if (kind == GameIconKind.Gift) Color(0xFFFFD166) else Color(0xFFEF4444), Offset(X(0.44f), Y(0.32f)), Size(s * 0.12f, s * 0.56f))
            rrO(X(0.1f), Y(0.24f), s * 0.8f, s * 0.16f, s * 0.05f, if (kind == GameIconKind.Gift) Color(0xFFE5487A).lighter(0.2f) else Color(0xFFD9A066).lighter(0.2f))
            drawCircle(Color(0xFFFFD166), s * 0.08f, Offset(X(0.42f), Y(0.2f)))
            drawCircle(Color(0xFFFFD166), s * 0.08f, Offset(X(0.58f), Y(0.2f)))
        }
        GameIconKind.Ad -> {
            rrO(X(0.12f), Y(0.24f), s * 0.76f, s * 0.54f, s * 0.08f, Color(0xFF334155))
            outline(poly(X(0.42f), Y(0.38f), X(0.62f), Y(0.51f), X(0.42f), Y(0.64f)), Color.White, w * 0.5f)
            drawLine(INK, Offset(X(0.36f), Y(0.1f)), Offset(X(0.5f), Y(0.24f)), w, StrokeCap.Round)
            drawLine(INK, Offset(X(0.64f), Y(0.1f)), Offset(X(0.5f), Y(0.24f)), w, StrokeCap.Round)
        }
        GameIconKind.Plus -> {
            drawLine(white, Offset(c.x, Y(0.18f)), Offset(c.x, Y(0.82f)), s * 0.18f, StrokeCap.Round)
            drawLine(white, Offset(X(0.18f), c.y), Offset(X(0.82f), c.y), s * 0.18f, StrokeCap.Round)
        }
        GameIconKind.Rank -> {
            outline(poly(X(0.3f), Y(0.6f), X(0.2f), Y(0.95f), X(0.4f), Y(0.86f), X(0.5f), Y(0.98f), X(0.6f), Y(0.86f), X(0.8f), Y(0.95f), X(0.7f), Y(0.6f)), Color(0xFFE94E4E), w * 0.6f)
            circleO(Offset(c.x, Y(0.42f)), s * 0.34f, tint ?: Color(0xFFFFC61A))
        }
        GameIconKind.Hand -> {
            outline(Path().apply {
                moveTo(X(0.36f), Y(0.9f)); lineTo(X(0.28f), Y(0.56f)); quadraticTo(X(0.3f), Y(0.48f), X(0.38f), Y(0.54f))
                lineTo(X(0.42f), Y(0.6f)); lineTo(X(0.42f), Y(0.16f)); quadraticTo(X(0.5f), Y(0.08f), X(0.56f), Y(0.16f))
                lineTo(X(0.56f), Y(0.44f)); lineTo(X(0.76f), Y(0.5f)); quadraticTo(X(0.84f), Y(0.54f), X(0.8f), Y(0.66f)); lineTo(X(0.72f), Y(0.9f)); close()
            }, Color(0xFFF2C9A5))
        }
        GameIconKind.Pause -> {
            drawRoundRect(white, Offset(X(0.26f), Y(0.2f)), Size(s * 0.16f, s * 0.6f), CornerRadius(s * 0.06f))
            drawRoundRect(white, Offset(X(0.58f), Y(0.2f)), Size(s * 0.16f, s * 0.6f), CornerRadius(s * 0.06f))
        }
        GameIconKind.Refresh -> {
            drawArc(white, 30f, 280f, false, Offset(X(0.2f), Y(0.2f)), Size(s * 0.6f, s * 0.6f), style = Stroke(s * 0.13f, cap = StrokeCap.Round))
            drawPath(poly(X(0.72f), Y(0.12f), X(0.86f), Y(0.4f), X(0.58f), Y(0.36f)), white)
        }
        GameIconKind.Doc -> {
            outline(poly(X(0.22f), Y(0.1f), X(0.62f), Y(0.1f), X(0.8f), Y(0.28f), X(0.8f), Y(0.9f), X(0.22f), Y(0.9f)), Color.White)
            for (i in 0 until 3) drawLine(INK, Offset(X(0.34f), Y(0.4f + i * 0.14f)), Offset(X(0.68f), Y(0.4f + i * 0.14f)), w * 0.6f, StrokeCap.Round)
        }
        GameIconKind.Palette -> {
            outline(Path().apply {
                moveTo(c.x, Y(0.1f)); cubicTo(X(1.0f), Y(0.1f), X(0.95f), Y(0.75f), X(0.65f), Y(0.7f))
                cubicTo(X(0.5f), Y(0.68f), X(0.6f), Y(0.92f), X(0.45f), Y(0.9f)); cubicTo(X(0.0f), Y(0.85f), X(0.0f), Y(0.1f), c.x, Y(0.1f)); close()
            }, Color(0xFFFDE68A))
            val cols = listOf(Color(0xFFEF4444), Color(0xFF3B82F6), Color(0xFF22C55E), Color(0xFFE5487A))
            cols.forEachIndexed { i, col -> drawCircle(col, s * 0.07f, Offset(X(0.3f + (i % 2) * 0.26f), Y(0.3f + (i / 2) * 0.22f))) }
        }
        GameIconKind.Trail -> {
            for (k in 0 until 5) drawCircle(Color(0xFFFFD166).copy(alpha = 1f - k * 0.17f), s * (0.14f - k * 0.02f), Offset(X(0.78f - k * 0.15f), Y(0.3f + k * 0.11f)))
            outline(star(X(0.78f), Y(0.3f), s * 0.2f, s * 0.09f), Color(0xFFFFD166), w * 0.6f)
        }
        GameIconKind.Sticker -> {
            rrO(X(0.16f), Y(0.16f), s * 0.68f, s * 0.68f, s * 0.14f, Color.White)
            outline(star(c.x, c.y, s * 0.24f, s * 0.11f), Color(0xFFE5487A), w * 0.6f)
        }
        GameIconKind.Rival -> {
            circleO(Offset(X(0.34f), Y(0.4f)), s * 0.16f, Color(0xFFF2C9A5))
            circleO(Offset(X(0.66f), Y(0.4f)), s * 0.16f, Color(0xFFC98E6B))
            drawLine(Color(0xFFFF7A2F), Offset(X(0.24f), Y(0.8f)), Offset(X(0.76f), Y(0.8f)), w * 1.4f, StrokeCap.Round)
        }
        GameIconKind.Bolt -> outline(poly(X(0.56f), Y(0.06f), X(0.22f), Y(0.56f), X(0.46f), Y(0.56f), X(0.38f), Y(0.94f), X(0.78f), Y(0.4f), X(0.52f), Y(0.4f)), tint ?: Color(0xFFFFD166))
        GameIconKind.Heart -> outline(Path().apply {
            moveTo(c.x, Y(0.86f)); cubicTo(X(0.0f), Y(0.5f), X(0.2f), Y(0.08f), c.x, Y(0.3f)); cubicTo(X(0.8f), Y(0.08f), X(1.0f), Y(0.5f), c.x, Y(0.86f)); close()
        }, tint ?: Color(0xFFEF4444))
    }
}
