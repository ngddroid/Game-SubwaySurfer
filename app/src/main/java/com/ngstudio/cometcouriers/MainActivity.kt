package com.ngstudio.cometcouriers

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.widget.FrameLayout
import androidx.activity.ComponentActivity
import androidx.compose.ui.platform.ComposeView
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.godot.GodotRuntime
import org.json.JSONObject
import com.ngstudio.cometcouriers.ui.AppRoot

/**
 * One activity: Godot's render view in a layer behind a transparent Compose UI (docs/MASTER_GAME_PLAN.md §12.3).
 */
class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
        val root = FrameLayout(this)
        val godotLayer = FrameLayout(this)
        root.addView(godotLayer, FrameLayout.LayoutParams(-1, -1))
        val compose = ComposeView(this).apply { setContent { AppRoot() } }
        root.addView(compose, FrameLayout.LayoutParams(-1, -1))
        setContentView(root)
        GodotRuntime.attach(this, godotLayer)
        GodotRuntime.start(this, GameRepo.bootJson())
        if (BuildConfig.DEBUG_TOOLS) registerDebugReceiver()
    }

    /**
     * Debug builds only: QA drives the game from adb, e.g.
     * `adb shell am broadcast -a com.ngstudio.cometcouriers.DEBUG --es cmd gfx --es json '{"shadows":0}'`
     * (qa/qa.py uses it to start autopilot runs and to profile graphics settings).
     */
    private fun registerDebugReceiver() {
        val r = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) {
                val cmd = i.getStringExtra("cmd") ?: return
                val json = i.getStringExtra("json")
                if (cmd == "input") { json?.firstOrNull()?.let { GameLink.input(it) }; return }
                GameLink.command(cmd, json?.let { runCatching { JSONObject(it) }.getOrNull() })
            }
        }
        val f = IntentFilter("com.ngstudio.cometcouriers.DEBUG")
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(r, f, Context.RECEIVER_EXPORTED) else @Suppress("UnspecifiedRegisterReceiverFlag") registerReceiver(r, f)
    }

    override fun onResume() {
        super.onResume()
        GodotRuntime.onHostResume()
    }

    override fun onPause() {
        // leaving mid-run pauses it: the player comes back to the Pause dialog, never to a run already in motion
        GameLink.input('P')
        GameRepo.save()
        GodotRuntime.onHostPause()
        super.onPause()
    }
}
