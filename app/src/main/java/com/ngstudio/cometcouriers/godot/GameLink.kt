package com.ngstudio.cometcouriers.godot

import android.os.Handler
import android.os.Looper
import android.util.Log
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONObject

/** One event from the game (on the UI thread). */
data class GameEvent(val type: String, val data: JSONObject)

/**
 * The app's view of the game: commands to Godot ([command], [input]) and events from it ([events]).
 * Godot events arrive on Godot's thread and are re-posted on the main thread.
 */
object GameLink {
    private const val TAG = "GameLink"
    @Volatile var bridge: CourierBridge? = null

    private val main = Handler(Looper.getMainLooper())
    private val _events = MutableSharedFlow<GameEvent>(extraBufferCapacity = 64)
    val events: SharedFlow<GameEvent> = _events

    private val _ready = MutableStateFlow(false)
    val ready: StateFlow<Boolean> = _ready

    private val _fps = MutableStateFlow(0f)
    val fps: StateFlow<Float> = _fps

    fun command(name: String, data: JSONObject? = null) {
        bridge?.send(name, data?.toString() ?: "")
    }

    fun input(key: Char) {
        bridge?.input(key)
    }

    fun onGodotEvent(type: String, json: String) {
        val data = try { JSONObject(json) } catch (_: Exception) { JSONObject() }
        if (type == "perf") {
            _fps.value = data.optDouble("fps", 0.0).toFloat()
            Log.i(TAG, "perf $json")
            return
        }
        Log.i(TAG, "event $type $json")
        main.post {
            if (type == "ready") _ready.value = true
            _events.tryEmit(GameEvent(type, data))
        }
    }
}
