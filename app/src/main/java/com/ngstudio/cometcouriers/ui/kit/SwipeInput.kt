package com.ngstudio.cometcouriers.ui.kit

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import kotlin.math.abs

/**
 * Run controls (docs/MASTER_GAME_PLAN.md §4.1). A swipe fires *while the finger is still moving*, as soon as it has
 * travelled `threshold` (6% of the screen width × sensitivity) along its dominant axis; one action per touch.
 * Two quick taps = 'T' (Restock Crate: +3 parcels on the head-load). Tap-zones mode turns screen quarters into buttons instead.
 * Keys: L R U D T.
 */
fun Modifier.runControls(
    sensitivity: Float,
    tapZones: Boolean,
    onKey: (Char) -> Unit,
): Modifier = pointerInput(sensitivity, tapZones) {
    var lastTapAt = 0L
    awaitEachGesture {
        val down = awaitFirstDown(requireUnconsumed = false)
        val threshold = size.width * 0.06f / sensitivity.coerceIn(0.5f, 2f)
        val start = down.position
        var fired = false
        var moved = Offset.Zero
        val t0 = down.uptimeMillis
        if (tapZones) {
            val x = start.x / size.width
            val y = start.y / size.height
            val key = when {
                y < 0.33f -> 'U'
                y > 0.72f -> 'D'
                x < 0.5f -> 'L'
                else -> 'R'
            }
            onKey(key)
            fired = true
        }
        while (true) {
            val event = awaitPointerEvent()
            val change = event.changes.firstOrNull { it.id == down.id } ?: break
            moved += change.positionChange()
            if (!fired) {
                val ax = abs(moved.x)
                val ay = abs(moved.y)
                if (ax > threshold || ay > threshold) {
                    fired = true
                    onKey(if (ax > ay) (if (moved.x < 0) 'L' else 'R') else (if (moved.y < 0) 'U' else 'D'))
                }
            }
            change.consume()
            if (!change.pressed) {
                if (!fired && change.uptimeMillis - t0 < 260) {
                    if (change.uptimeMillis - lastTapAt < 320) {
                        onKey('T')
                        lastTapAt = 0L
                    } else {
                        lastTapAt = change.uptimeMillis
                    }
                }
                break
            }
        }
    }
}
