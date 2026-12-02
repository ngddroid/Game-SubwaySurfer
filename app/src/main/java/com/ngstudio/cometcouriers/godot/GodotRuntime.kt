package com.ngstudio.cometcouriers.godot

import android.app.Activity
import android.util.Log
import android.view.ViewGroup
import android.widget.FrameLayout
import org.godotengine.godot.Godot
import org.godotengine.godot.GodotHost
import org.godotengine.godot.plugin.GodotPlugin

/**
 * Owns the one Godot engine of the process (docs/MASTER_GAME_PLAN.md §12.3).
 *
 * - Started once (splash) and never quit: Godot is a per-process singleton and destroying it kills the process.
 * - Its render view lives in [slot], a layer *behind* the Compose UI, for the rest of the process.
 * - It runs while the activity is resumed and a screen wants 3D ([want]); full-screen Compose pages (Settings,
 *   Legal) release it so it pauses. The game pack is `assets/godot/courier.pck` (release Godot only accepts a pack
 *   inside the APK's assets).
 */
object GodotRuntime : GodotHost {
    private const val TAG = "GodotRuntime"
    private const val PCK_ASSET = "godot/courier.pck"

    private var activity: Activity? = null
    private var slot: FrameLayout? = null
    private var engine: Godot? = null
    private var container: FrameLayout? = null
    var bridge: CourierBridge? = null; private set
    @Volatile var failed = false; private set
    private var running = false
    private var wanters = 1
    private var hostResumed = false
    var renderingMethod = "mobile"

    fun attach(a: Activity, layer: FrameLayout) {
        activity = a
        slot = layer
        container?.let { c -> (c.parent as? ViewGroup)?.removeView(c); layer.addView(c, FrameLayout.LayoutParams(-1, -1)) }
    }

    override fun getActivity(): Activity? = activity
    override fun getGodot(): Godot = engine ?: Godot.getInstance(activity!!).also { engine = it }
    override fun getHostPlugins(engine: Godot): Set<GodotPlugin> = bridge?.let { setOf(it) } ?: emptySet()
    override fun onGodotForceQuit(instance: Godot) { Log.w(TAG, "Godot asked to quit; ignored") }
    override fun onGodotForceQuit(godotInstanceId: Int): Boolean = true
    override fun onGodotMainLoopStarted() { Log.i(TAG, "Godot main loop started") }

    private var commandLine: List<String> = emptyList()
    override fun getCommandLine(): List<String> = commandLine

    /** Starts the engine once. Returns false if it cannot run (the app then shows menus without 3D). */
    fun start(a: Activity, bootJson: String): Boolean {
        if (failed) return false
        if (container != null) return true
        activity = a
        val layer = slot ?: run { Log.w(TAG, "no Godot layer"); return false }
        return try {
            val t0 = System.currentTimeMillis()
            val g = getGodot()
            val b = CourierBridge(g)
            b.bootJson = bootJson
            bridge = b
            GameLink.bridge = b
            commandLine = listOf("--main-pack", "res://$PCK_ASSET", "--rendering-method", renderingMethod)
            if (!g.initEngine(this, commandLine, setOf(b))) throw IllegalStateException("initEngine failed")
            val c = g.onInitRenderView(this, FrameLayout(a)) ?: throw IllegalStateException("no render view")
            c.isFocusable = false
            c.isFocusableInTouchMode = false
            layer.addView(c, FrameLayout.LayoutParams(-1, -1))
            container = c
            running = false
            Log.i(TAG, "Godot started in ${System.currentTimeMillis() - t0} ms ($renderingMethod)")
            apply()
            true
        } catch (t: Throwable) {
            Log.e(TAG, "Godot start failed", t)
            failed = true
            false
        }
    }

    /** A screen that needs 3D appeared (true) or left (false); calls come in pairs. */
    fun want(on: Boolean) {
        wanters = (wanters + if (on) 1 else -1).coerceAtLeast(0)
        apply()
    }

    fun onHostResume() { hostResumed = true; apply() }
    fun onHostPause() { hostResumed = false; apply() }

    private fun apply() {
        val g = engine ?: return
        if (container == null) return
        val run = wanters > 0 && hostResumed
        if (run == running) return
        running = run
        if (run) { g.onStart(this); g.onResume(this) } else { g.onPause(this); g.onStop(this) }
    }
}
