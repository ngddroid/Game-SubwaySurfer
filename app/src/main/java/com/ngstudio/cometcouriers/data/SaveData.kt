package com.ngstudio.cometcouriers.data

import org.json.JSONArray
import org.json.JSONObject

/** Player settings (docs/MASTER_GAME_PLAN.md §8.9). quality 0 = auto, 1 low, 2 medium, 3 high. */
data class Settings(
    val music: Float = 0.8f,
    val sfx: Float = 1.0f,
    val haptics: Boolean = true,
    val hapticStrength: Float = 1.0f,
    val quality: Int = 0,
    val fps: Int = 60,
    val sensitivity: Float = 1.0f,
    val tapZones: Boolean = false,
    val leftHanded: Boolean = false,
    val reduceMotion: Boolean = false,
    val colorblind: Boolean = false,
    val hints: Boolean = true,
    /** Plays the player's own music: game music off, effects stay (docs/MASTER_PLAN_V2.md N24). */
    val ownMusic: Boolean = false,
    /** Festival decorations on the track (N19); never gates progress. */
    val festivals: Boolean = true,
    /** Gentle Monsoon assist (N22). */
    val assist: Boolean = false,
    /** Family Mode (N29): parent PIN (salted hash), reminder after this many minutes (0 = off). */
    val familyOn: Boolean = false,
    val familyPin: String = "",
    val sessionLimit: Int = 0,
)

/** One Delivery Order (mission). */
data class Order(val id: String, val kind: String, val target: Int, val progress: Int = 0, val done: Boolean = false, val world: Int = -1)

/**
 * Everything the game saves (files/save.json). Version-tolerant: unknown keys are ignored, missing keys default.
 * Only append to the id lists in game/crew/cast.gd and game/worlds/worlds.gd: indexes are saved here.
 */
data class SaveData(
    val version: Int = 1,
    val coins: Int = 500,
    val gems: Int = 5,
    val scooters: Int = 3,
    val xp: Int = 0,
    val rank: Int = 1,
    val bestScore: Int = 0,
    val bestDistance: Int = 0,
    val worldBest: Map<Int, Int> = emptyMap(),
    val worldTier: Map<Int, Int> = emptyMap(),
    val unlockedWorlds: Set<Int> = setOf(0),
    val world: Int = 0,
    val ownedChars: Set<Int> = setOf(0),
    val character: Int = 0,
    val ownedOutfits: Set<String> = setOf("0:0", "1:0", "2:0", "3:0", "4:0", "5:0", "6:0", "7:0"),
    val outfit: Map<Int, Int> = emptyMap(),
    val upgrades: Map<String, Int> = emptyMap(),
    val boosts: Map<String, Int> = emptyMap(),
    val ownedThemes: Set<Int> = setOf(0),
    val theme: Int = 0,
    val ownedTrails: Set<Int> = setOf(0),
    val trail: Int = 0,
    val onboardingDone: Boolean = false,
    val runs: Int = 0,
    val hintsSeen: Set<String> = emptySet(),
    val settings: Settings = Settings(),
    val orders: List<Order> = emptyList(),
    val ordersCompleted: Int = 0,
    val passSeason: Int = 0,
    val passXp: Int = 0,
    val passClaimed: Set<Int> = emptySet(),
    val stickers: Map<Int, Int> = emptyMap(),
    val pagesClaimed: Set<Int> = emptySet(),
    val loginDay: Int = 0,
    val loginLast: Long = 0,
    val streak: Int = 0,
    val spinLast: Long = 0,
    val routeDay: Long = 0,
    val routeBest: Int = 0,
    val routeStars: Int = 0,
    val trophies: Set<String> = emptySet(),
    val trophiesClaimed: Set<String> = emptySet(),
    val stats: Map<String, Long> = emptyMap(),
    val rivalWeek: Long = 0,
    val rivalBest: Int = 0,
    /** Fair-Ads Contract (N13): rewarded ads watched today (capped), by day number. */
    val adDay: Long = 0,
    val adCount: Int = 0,
    /** Bazaar Rebuild materials (N25): brick, cloth, paint. */
    val materials: Map<String, Int> = emptyMap(),
    /** Bazaar Rebuild: stall levels per "district:stall" (0..3). */
    val stalls: Map<String, Int> = emptyMap(),
    /** Ghost runs (N20): best endless run per district as JSON {cfg, log, score, d}. */
    val ghosts: Map<Int, String> = emptyMap(),
) {
    fun outfitOf(c: Int) = outfit[c] ?: 0

    fun toJson(): JSONObject = JSONObject().apply {
        put("version", version); put("coins", coins); put("gems", gems); put("scooters", scooters)
        put("xp", xp); put("rank", rank); put("bestScore", bestScore); put("bestDistance", bestDistance)
        put("worldBest", intMap(worldBest)); put("worldTier", intMap(worldTier))
        put("unlockedWorlds", JSONArray(unlockedWorlds.sorted())); put("world", world)
        put("ownedChars", JSONArray(ownedChars.sorted())); put("character", character)
        put("ownedOutfits", JSONArray(ownedOutfits.sorted())); put("outfit", intMap(outfit))
        put("upgrades", JSONObject(upgrades)); put("boosts", JSONObject(boosts))
        put("ownedThemes", JSONArray(ownedThemes.sorted())); put("theme", theme)
        put("ownedTrails", JSONArray(ownedTrails.sorted())); put("trail", trail)
        put("onboardingDone", onboardingDone); put("runs", runs); put("hintsSeen", JSONArray(hintsSeen.sorted()))
        put("settings", JSONObject().apply {
            put("music", settings.music.toDouble()); put("sfx", settings.sfx.toDouble()); put("haptics", settings.haptics)
            put("hapticStrength", settings.hapticStrength.toDouble()); put("quality", settings.quality); put("fps", settings.fps)
            put("sensitivity", settings.sensitivity.toDouble()); put("tapZones", settings.tapZones); put("leftHanded", settings.leftHanded)
            put("reduceMotion", settings.reduceMotion); put("colorblind", settings.colorblind); put("hints", settings.hints)
            put("ownMusic", settings.ownMusic); put("festivals", settings.festivals); put("assist", settings.assist)
            put("familyOn", settings.familyOn); put("familyPin", settings.familyPin); put("sessionLimit", settings.sessionLimit)
        })
        put("orders", JSONArray().apply {
            orders.forEach { o -> put(JSONObject().put("id", o.id).put("kind", o.kind).put("target", o.target).put("progress", o.progress).put("done", o.done).put("world", o.world)) }
        })
        put("ordersCompleted", ordersCompleted)
        put("passSeason", passSeason); put("passXp", passXp); put("passClaimed", JSONArray(passClaimed.sorted()))
        put("stickers", intMap(stickers)); put("pagesClaimed", JSONArray(pagesClaimed.sorted()))
        put("loginDay", loginDay); put("loginLast", loginLast); put("streak", streak); put("spinLast", spinLast)
        put("routeDay", routeDay); put("routeBest", routeBest); put("routeStars", routeStars)
        put("trophies", JSONArray(trophies.sorted())); put("trophiesClaimed", JSONArray(trophiesClaimed.sorted()))
        put("stats", JSONObject(stats)); put("rivalWeek", rivalWeek); put("rivalBest", rivalBest)
        put("adDay", adDay); put("adCount", adCount)
        put("materials", JSONObject(materials)); put("stalls", JSONObject(stalls))
        put("ghosts", JSONObject().apply { ghosts.forEach { (k, v) -> put(k.toString(), v) } })
    }

    companion object {
        private fun intMap(m: Map<Int, Int>) = JSONObject().apply { m.forEach { (k, v) -> put(k.toString(), v) } }

        private fun JSONObject.ints(key: String): Map<Int, Int> {
            val o = optJSONObject(key) ?: return emptyMap()
            return o.keys().asSequence().mapNotNull { k -> k.toIntOrNull()?.let { it to o.optInt(k) } }.toMap()
        }

        private fun JSONObject.strInts(key: String): Map<String, Int> {
            val o = optJSONObject(key) ?: return emptyMap()
            return o.keys().asSequence().associateWith { o.optInt(it) }
        }

        private fun JSONObject.longs(key: String): Map<String, Long> {
            val o = optJSONObject(key) ?: return emptyMap()
            return o.keys().asSequence().associateWith { o.optLong(it) }
        }

        private fun JSONObject.intSet(key: String, def: Set<Int>): Set<Int> {
            val a = optJSONArray(key) ?: return def
            return (0 until a.length()).map { a.optInt(it) }.toSet()
        }

        private fun JSONObject.strSet(key: String, def: Set<String>): Set<String> {
            val a = optJSONArray(key) ?: return def
            return (0 until a.length()).map { a.optString(it) }.toSet()
        }

        fun fromJson(j: JSONObject): SaveData {
            val d = SaveData()
            val s = j.optJSONObject("settings")
            val st = if (s == null) Settings() else Settings(
                music = s.optDouble("music", 0.8).toFloat(), sfx = s.optDouble("sfx", 1.0).toFloat(),
                haptics = s.optBoolean("haptics", true), hapticStrength = s.optDouble("hapticStrength", 1.0).toFloat(),
                quality = s.optInt("quality", 0), fps = s.optInt("fps", 60), sensitivity = s.optDouble("sensitivity", 1.0).toFloat(),
                tapZones = s.optBoolean("tapZones", false), leftHanded = s.optBoolean("leftHanded", false),
                reduceMotion = s.optBoolean("reduceMotion", false), colorblind = s.optBoolean("colorblind", false),
                hints = s.optBoolean("hints", true),
                ownMusic = s.optBoolean("ownMusic", false), festivals = s.optBoolean("festivals", true), assist = s.optBoolean("assist", false),
                familyOn = s.optBoolean("familyOn", false), familyPin = s.optString("familyPin", ""), sessionLimit = s.optInt("sessionLimit", 0),
            )
            val oa = j.optJSONArray("orders")
            val orders = if (oa == null) emptyList() else (0 until oa.length()).mapNotNull { i ->
                val o = oa.optJSONObject(i) ?: return@mapNotNull null
                Order(o.optString("id"), o.optString("kind"), o.optInt("target"), o.optInt("progress"), o.optBoolean("done"), o.optInt("world", -1))
            }
            return d.copy(
                version = j.optInt("version", 1), coins = j.optInt("coins", d.coins), gems = j.optInt("gems", d.gems),
                scooters = j.optInt("scooters", d.scooters), xp = j.optInt("xp"), rank = j.optInt("rank", 1).coerceAtLeast(1),
                bestScore = j.optInt("bestScore"), bestDistance = j.optInt("bestDistance"),
                worldBest = j.ints("worldBest"), worldTier = j.ints("worldTier"),
                unlockedWorlds = j.intSet("unlockedWorlds", d.unlockedWorlds) + 0, world = j.optInt("world"),
                ownedChars = j.intSet("ownedChars", d.ownedChars) + 0, character = j.optInt("character"),
                ownedOutfits = j.strSet("ownedOutfits", d.ownedOutfits) + d.ownedOutfits, outfit = j.ints("outfit"),
                upgrades = j.strInts("upgrades"), boosts = j.strInts("boosts"),
                ownedThemes = j.intSet("ownedThemes", d.ownedThemes) + 0, theme = j.optInt("theme"),
                ownedTrails = j.intSet("ownedTrails", d.ownedTrails) + 0, trail = j.optInt("trail"),
                onboardingDone = j.optBoolean("onboardingDone"), runs = j.optInt("runs"), hintsSeen = j.strSet("hintsSeen", emptySet()),
                settings = st, orders = orders, ordersCompleted = j.optInt("ordersCompleted"),
                passSeason = j.optInt("passSeason"), passXp = j.optInt("passXp"), passClaimed = j.intSet("passClaimed", emptySet()),
                stickers = j.ints("stickers"), pagesClaimed = j.intSet("pagesClaimed", emptySet()),
                loginDay = j.optInt("loginDay"), loginLast = j.optLong("loginLast"), streak = j.optInt("streak"), spinLast = j.optLong("spinLast"),
                routeDay = j.optLong("routeDay"), routeBest = j.optInt("routeBest"), routeStars = j.optInt("routeStars"),
                trophies = j.strSet("trophies", emptySet()), trophiesClaimed = j.strSet("trophiesClaimed", emptySet()),
                stats = j.longs("stats"), rivalWeek = j.optLong("rivalWeek"), rivalBest = j.optInt("rivalBest"),
                adDay = j.optLong("adDay"), adCount = j.optInt("adCount"),
                materials = j.strInts("materials"), stalls = j.strInts("stalls"),
                ghosts = j.optJSONObject("ghosts")?.let { o -> o.keys().asSequence().mapNotNull { k -> k.toIntOrNull()?.let { it to o.optString(k) } }.toMap() } ?: emptyMap(),
            )
        }
    }
}
