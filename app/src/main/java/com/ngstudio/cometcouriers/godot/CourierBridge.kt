package com.ngstudio.cometcouriers.godot

import com.ngstudio.cometcouriers.fx.Haptics
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.ConcurrentLinkedQueue

/**
 * The Godot singleton `Courier` (game/core/bridge.gd): the only door between the app and the game.
 *
 * - Kotlin → Godot: [send] queues `name|json` commands and [input] queues touch inputs (`in|L` …). Godot drains the
 *   queue once per frame with one [poll] call, so nothing crosses threads except this lock-free queue.
 * - Godot → Kotlin: [event] (on Godot's thread) is forwarded to [GameLink], which hops to the UI thread.
 */
class CourierBridge(godot: Godot) : GodotPlugin(godot) {
    override fun getPluginName() = NAME

    private val queue = ConcurrentLinkedQueue<String>()

    /** Boot settings Godot reads once at start (quality, debug flags, world, character…). */
    @Volatile var bootJson: String = "{}"

    fun send(cmd: String, json: String = "") {
        queue.add(if (json.isEmpty()) cmd else "$cmd|$json")
    }

    fun input(key: Char) {
        queue.add("in|$key")
    }

    @UsedByGodot
    fun hello(): String = bootJson

    @UsedByGodot
    fun poll(): String {
        if (queue.isEmpty()) return ""
        val sb = StringBuilder()
        while (true) {
            val s = queue.poll() ?: break
            if (sb.isNotEmpty()) sb.append('\n')
            sb.append(s)
        }
        return sb.toString()
    }

    @UsedByGodot
    fun event(type: String, json: String) {
        GameLink.onGodotEvent(type, json)
    }

    @UsedByGodot
    fun haptic(kind: String) {
        Haptics.play(kind)
    }

    companion object {
        const val NAME = "Courier"
    }
}
