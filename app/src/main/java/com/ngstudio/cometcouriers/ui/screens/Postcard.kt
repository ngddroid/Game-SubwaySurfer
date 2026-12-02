package com.ngstudio.cometcouriers.ui.screens

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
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
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File

/** Our own provider class: the Godot library already registers the stock FileProvider. */
class PostcardFileProvider : FileProvider()

/** Frame styles: colours (top, bottom of the border), caption colour. Original designs. */
private data class Frame(val name: String, val top: Int, val bottom: Int, val text: Int)

private val FRAMES = listOf(
    Frame("Monsoon", 0xFF2FB5B5.toInt(), 0xFF27355E.toInt(), 0xFFFFFFFF.toInt()),
    Frame("Lanterns", 0xFFFF7A2F.toInt(), 0xFFE5487A.toInt(), 0xFFFFF7E0.toInt()),
    Frame("Postcard", 0xFFFFF7E0.toInt(), 0xFFF2E4C4.toInt(), 0xFF5B3A1E.toInt()),
)

/**
 * Postcard Mode (docs/MASTER_PLAN_V2.md N27): the run is paused; drag to orbit the camera around the courier,
 * pick a frame, then SNAP & SHARE. The picture is framed here and shared through the system share sheet
 * (FileProvider, no storage permission, nothing uploaded by the game).
 */
@Composable
fun PostcardOverlay(state: AppState, s: SaveData) {
    val ctx = LocalContext.current
    var frame by remember { mutableIntStateOf(0) }
    val shot = state.postcardShot
    LaunchedEffect(shot) {
        if (shot == null) return@LaunchedEffect
        state.postcardShot = null
        val district = Catalog.districts.getOrNull(s.world)?.name ?: "Monsoon Market"
        val out = withContext(Dispatchers.IO) { framePostcard(ctx, shot, FRAMES[frame], district) }
        if (out != null) {
            val uri = FileProvider.getUriForFile(ctx, ctx.packageName + ".postcards", out)
            val send = Intent(Intent.ACTION_SEND).setType("image/png").putExtra(Intent.EXTRA_STREAM, uri)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            ctx.startActivity(Intent.createChooser(send, "Share your postcard"))
        }
    }
    val f = FRAMES[frame]
    Box(Modifier.fillMaxSize()
        .pointerInput(Unit) {
            detectDragGestures { change, drag ->
                change.consume()
                GameLink.command("postcard_orbit", JSONObject().put("dx", -drag.x / size.width * 4.0).put("dy", drag.y / size.height * 2.0))
            }
        }) {
        // live frame preview
        Box(Modifier.fillMaxSize().padding(10.dp).border(14.dp, Color(f.top), RoundedCornerShape(18.dp)))
        Column(Modifier.fillMaxWidth().statusBarsPadding().padding(top = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            OutlinedText("POSTCARD", display(26.sp), width = 7f)
            Text("Drag to move the camera", style = body(13.sp, color = Color.White))
        }
        Column(Modifier.align(Alignment.BottomCenter).fillMaxWidth().navigationBarsPadding().padding(20.dp)) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FRAMES.forEachIndexed { i, fr ->
                    Text(fr.name, style = body(13.sp, color = Color.White), modifier = Modifier.weight(1f)
                        .background(if (i == frame) LocalPalette.current.secondary else Color(0xAA141238), RoundedCornerShape(14.dp))
                        .border(2.dp, Color(fr.top), RoundedCornerShape(14.dp))
                        .clickable { uiFeedback("ui_toggle"); frame = i }.padding(vertical = 10.dp), textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                }
            }
            Spacer(Modifier.height(10.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                GameButton("BACK", { state.closePostcard() }, Modifier.weight(1f), height = 52.dp, fontSize = 18,
                    color = LocalPalette.current.secondary, edge = LocalPalette.current.secondaryEdge)
                GameButton("SNAP & SHARE", { GameLink.command("postcard_snap") }, Modifier.weight(1.6f), height = 52.dp, fontSize = 18,
                    color = LocalPalette.current.success, edge = Color(0xFF15803D), sound = "reward",
                    leading = { GameIcon(GameIconKind.Sticker, Modifier.size(22.dp)) })
            }
        }
    }
}

/** Draws the frame, a ribbon caption and the game's name around the captured frame; returns the PNG file. */
private fun framePostcard(ctx: Context, path: String, f: Frame, district: String): File? {
    val src = BitmapFactory.decodeFile(path) ?: return null
    val pad = (src.width * 0.05f).toInt()
    val capH = (src.width * 0.16f).toInt()
    val out = Bitmap.createBitmap(src.width + pad * 2, src.height + pad * 2 + capH, Bitmap.Config.ARGB_8888)
    val c = Canvas(out)
    val bg = Paint(Paint.ANTI_ALIAS_FLAG)
    bg.shader = LinearGradient(0f, 0f, 0f, out.height.toFloat(), f.top, f.bottom, Shader.TileMode.CLAMP)
    c.drawRoundRect(RectF(0f, 0f, out.width.toFloat(), out.height.toFloat()), pad * 0.8f, pad * 0.8f, bg)
    c.drawBitmap(src, pad.toFloat(), pad.toFloat(), null)
    val title = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = f.text; textSize = capH * 0.36f; typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD); textAlign = Paint.Align.CENTER
    }
    val sub = Paint(title).apply { textSize = capH * 0.22f; typeface = Typeface.DEFAULT }
    val y0 = src.height + pad * 2f
    c.drawText("Greetings from $district!", out.width / 2f, y0 + capH * 0.45f, title)
    c.drawText("Comet Couriers · Monsoon Market", out.width / 2f, y0 + capH * 0.8f, sub)
    src.recycle()
    val dir = File(ctx.cacheDir, "postcards").apply { mkdirs() }
    dir.listFiles()?.forEach { it.delete() }
    val file = File(dir, "postcard_${System.currentTimeMillis()}.png")
    file.outputStream().use { out.compress(Bitmap.CompressFormat.PNG, 100, it) }
    out.recycle()
    return file
}
