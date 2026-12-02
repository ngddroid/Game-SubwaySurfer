package com.ngstudio.cometcouriers.data

import android.content.Context
import android.os.Build
import android.util.Log
import com.ngstudio.cometcouriers.BuildConfig
import com.ngstudio.cometcouriers.fx.Haptics
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONObject
import java.io.File

/**
 * The single source of truth for saved progress (docs/MASTER_GAME_PLAN.md §12.5).
 * Writes are atomic (temp file + rename) with a backup copy; a corrupt save falls back to the backup.
 */
object GameRepo {
    private const val TAG = "GameRepo"
    private lateinit var dir: File
    private val _state = MutableStateFlow(SaveData())
    val state: StateFlow<SaveData> = _state
    val data: SaveData get() = _state.value
    private var dirty = false

    fun init(ctx: Context) {
        dir = ctx.filesDir
        _state.value = load()
        applySettings()
    }

    private fun load(): SaveData {
        for (name in listOf("save.json", "save.bak")) {
            val f = File(dir, name)
            if (!f.exists()) continue
            try {
                return SaveData.fromJson(JSONObject(f.readText()))
            } catch (e: Exception) {
                Log.w(TAG, "could not read $name", e)
            }
        }
        return SaveData()
    }

    fun update(fn: (SaveData) -> SaveData) {
        _state.value = fn(_state.value)
        dirty = true
        save()
    }

    fun save() {
        if (!dirty || !::dir.isInitialized) return
        try {
            val text = _state.value.toJson().toString()
            val tmp = File(dir, "save.tmp")
            tmp.writeText(text)
            val main = File(dir, "save.json")
            if (main.exists()) main.copyTo(File(dir, "save.bak"), overwrite = true)
            if (!tmp.renameTo(main)) {
                main.writeText(text)
                tmp.delete()
            }
            dirty = false
        } catch (e: Exception) {
            Log.e(TAG, "save failed", e)
        }
    }

    /** Save Health (docs/MASTER_PLAN_V2.md N15): when the save was last written and whether the backup copy exists. */
    data class Health(val lastSaved: Long, val backup: Boolean, val bytes: Long)

    fun health(): Health {
        if (!::dir.isInitialized) return Health(0, false, 0)
        val f = File(dir, "save.json")
        return Health(if (f.exists()) f.lastModified() else 0, File(dir, "save.bak").exists(), if (f.exists()) f.length() else 0)
    }

    /** Replaces all progress with a restored save (transfer code). Settings of this phone are kept. */
    fun replace(d: SaveData) {
        val keep = data.settings
        _state.value = d.copy(onboardingDone = true, settings = keep)
        dirty = true
        save()
        applySettings()
    }

    fun applySettings() {
        val s = data.settings
        Haptics.enabled = s.haptics
        Haptics.strength = s.hapticStrength.coerceIn(0.3f, 1f)
    }

    /** Graphics tier to use: the player's choice, or auto from the device. */
    fun qualityTier(): Int {
        val q = data.settings.quality
        if (q in 1..3) return q
        return Device.autoQuality()
    }

    /** What Godot reads once when it starts. */
    fun bootJson(): String = JSONObject().apply {
        val d = data
        put("quality", qualityTier())
        put("fps", d.settings.fps)
        put("music", if (d.settings.ownMusic) 0.0 else d.settings.music.toDouble())
        put("sfx", d.settings.sfx.toDouble())
        put("world", d.world)
        put("char", d.character)
        put("outfit", d.outfitOf(d.character))
        put("debug_tools", BuildConfig.DEBUG_TOOLS)
        put("device", Build.MODEL)
    }.toString()

    fun resetAll() {
        _state.value = SaveData(onboardingDone = true)
        dirty = true
        save()
    }
}
