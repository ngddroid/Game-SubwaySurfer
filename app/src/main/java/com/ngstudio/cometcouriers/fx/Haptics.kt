package com.ngstudio.cometcouriers.fx

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * Game haptics (docs/MASTER_GAME_PLAN.md §11). Kinds: tick, light, medium, heavy, success, rise.
 * Toggle and strength come from Settings; every call is cheap and safe from any thread.
 */
object Haptics {
    private var vibrator: Vibrator? = null
    @Volatile var enabled = true
    @Volatile var strength = 1.0f   // 0.3 .. 1.0

    fun init(ctx: Context) {
        vibrator = if (Build.VERSION.SDK_INT >= 31) {
            (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    fun play(kind: String) {
        if (!enabled) return
        val v = vibrator ?: return
        if (!v.hasVibrator()) return
        try {
            val amp = { a: Int -> (a * strength).toInt().coerceIn(1, 255) }
            val effect = when (kind) {
                "tick" -> if (Build.VERSION.SDK_INT >= 29) VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
                          else VibrationEffect.createOneShot(8, amp(60))
                "light" -> VibrationEffect.createOneShot(14, amp(90))
                "medium" -> VibrationEffect.createOneShot(24, amp(160))
                "heavy" -> VibrationEffect.createWaveform(longArrayOf(0, 40, 50, 60), intArrayOf(0, amp(255), 0, amp(200)), -1)
                "success" -> VibrationEffect.createWaveform(longArrayOf(0, 18, 60, 28), intArrayOf(0, amp(120), 0, amp(200)), -1)
                "rise" -> VibrationEffect.createWaveform(longArrayOf(0, 15, 40, 15, 40, 25), intArrayOf(0, amp(70), 0, amp(130), 0, amp(220)), -1)
                else -> VibrationEffect.createOneShot(10, amp(80))
            }
            v.vibrate(effect)
        } catch (_: Exception) {
        }
    }
}
