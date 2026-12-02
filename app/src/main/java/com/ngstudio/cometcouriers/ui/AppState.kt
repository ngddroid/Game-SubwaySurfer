package com.ngstudio.cometcouriers.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.ngstudio.cometcouriers.ads.Ads
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.RunReport
import com.ngstudio.cometcouriers.data.RunResult
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.godot.GameEvent
import com.ngstudio.cometcouriers.godot.GameLink
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

enum class Screen(val opaque: Boolean) {
    Splash(true), Onboarding(false), Home(false), Shop(true), Crew(false), Worlds(true), Quests(true), Settings(true), Legal(true), Run(false), Report(false), Rebuild(true)
}

sealed class Overlay {
    data object Pause : Overlay()
    data class SecondWind(val cost: Int, val revives: Int) : Overlay()
    data class MockAd(val label: String, val onDone: () -> Unit) : Overlay()
    data class UnlockWorld(val id: Int) : Overlay()
    data object DailyLogin : Overlay()
    data object Spin : Overlay()
    data object Route : Overlay()
    data class RankUp(val rank: Int) : Overlay()
    data class Message(val title: String, val text: String, val icon: com.ngstudio.cometcouriers.ui.kit.GameIconKind? = null) : Overlay()
    data class Confirm(val title: String, val text: String, val yes: String, val onYes: () -> Unit) : Overlay()
    data class Celebrate(val title: String, val text: String) : Overlay()
    /** A one-line text entry (transfer code, Family Mode PIN). */
    /** Run modes sheet (docs/MASTER_PLAN_V2.md N26/N28/N22). */
    data object Modes : Overlay()
    /** Postcard Mode (docs/MASTER_PLAN_V2.md N27): frozen run, orbit camera, frame, share. */
    data object Postcard : Overlay()
    /** An interrupted run can be resumed (N14). */
    data class ResumeRun(val distance: Int, val score: Int, val world: Int, val route: Boolean) : Overlay()
    data class TextInput(val title: String, val text: String, val hint: String, val pin: Boolean, val ok: String, val onSubmit: (String) -> Unit) : Overlay()
}

/**
 * The app's navigation and the glue between screens, saved progress and the game (docs/MASTER_GAME_PLAN.md §8).
 */
class AppState {
    var screen by mutableStateOf(Screen.Splash)
        private set
    val overlays = mutableStateListOf<Overlay>()
    var legalDoc by mutableStateOf("terms")
    var result by mutableStateOf<RunResult?>(null)
    var shopTab by mutableStateOf(0)
    var questsTab by mutableStateOf(0)
    var crewTab by mutableStateOf(0)
    var rebuildDistrict by mutableStateOf(0)
    var previewChar by mutableStateOf(-1)
    var previewOutfit by mutableStateOf(0)
    private var routeRun = false
    private var runWorld = 0
    /** Run mode for the next run: endless, sprint, zen (not saved: every session starts on endless). */
    var runMode by mutableStateOf("endless")
    /** Whether the player took the Delivery Contract shown above the RUN button. */
    var contractTaken by mutableStateOf(false)
    private var runContract: com.ngstudio.cometcouriers.data.Contract? = null
    private var pendingResume: Overlay.ResumeRun? = null
    /** The last finished run as a ghost {cfg, log, score, d}, for "share route code" on the report. */
    /** Track version of saved ghosts (game/run/run.gd puts it in each ghost); v3 changed every track. */
    private val GHOST_VERSION = 3
    var lastGhost: JSONObject? = null
    private var ghostRace: JSONObject? = null
    /** Path of the last postcard frame Godot saved (consumed by the Postcard overlay). */
    var postcardShot by mutableStateOf<String?>(null)
    private val history = ArrayDeque<Screen>()

    val data: SaveData get() = GameRepo.data

    fun today(): Long {
        val c = Calendar.getInstance()
        return (c.timeInMillis + c.get(Calendar.ZONE_OFFSET) + c.get(Calendar.DST_OFFSET)) / 86_400_000L
    }

    // ------------------------------------------------------------------ navigation

    fun go(s: Screen, remember: Boolean = true) {
        if (s == screen) return
        if (remember && screen != Screen.Splash && screen != Screen.Run && screen != Screen.Report) history.addLast(screen)
        screen = s
        GameLink.command("fps", JSONObject().put("fps", if (s.opaque) 20 else data.settings.fps))
        if (s == Screen.Home) {
            history.clear()
            showStage()
        }
        if (s == Screen.Crew) GameLink.command("rotate", JSONObject().put("reset", true))
        if (s == Screen.Crew || s == Screen.Onboarding) GameLink.command("frame", JSONObject().put("f", frameFor(s)))
    }

    /** Back button: closes an overlay, then goes back a screen; returns false at Home (let the system handle it). */
    fun back(): Boolean {
        val top = overlays.lastOrNull()
        if (top != null) {
            if (top is Overlay.SecondWind || top is Overlay.MockAd) return true
            if (top is Overlay.Pause) { resume(); return true }
            if (top is Overlay.Postcard) { closePostcard(); return true }
            overlays.removeAt(overlays.lastIndex)
            return true
        }
        return when (screen) {
            Screen.Run -> { GameLink.input('P'); true }
            Screen.Onboarding, Screen.Splash -> true
            Screen.Home -> false
            Screen.Report -> { goHome(); true }
            else -> {
                if (screen == Screen.Crew) { previewChar = -1; showStage() }
                val prev = history.removeLastOrNull() ?: Screen.Home
                screen = prev
                GameLink.command("fps", JSONObject().put("fps", if (prev.opaque) 20 else data.settings.fps))
                true
            }
        }
    }

    fun push(o: Overlay) { overlays.add(o) }
    fun pop(o: Overlay) { overlays.remove(o) }

    /** Quiet Lobby (docs/MASTER_PLAN_V2.md N23): coming home never opens a pop-up; rewards wait behind badges. */
    fun goHome() {
        overlays.clear()
        go(Screen.Home)
        offerResume()
    }

    /** Puts the selected (or previewed) courier and district on the 3D home stage. */
    fun showStage() {
        val d = data
        val c = if (previewChar >= 0) previewChar else d.character
        val o = if (previewChar >= 0) previewOutfit else d.outfitOf(c)
        GameLink.command("home", JSONObject().put("world", d.world).put("char", c).put("outfit", o).put("frame", frameFor(screen))
            .put("festival", com.ngstudio.cometcouriers.data.Festivals.current(d)))
    }

    fun frameFor(s: Screen) = when (s) { Screen.Crew -> "crew"; Screen.Onboarding -> "onboard"; else -> "home" }

    fun openDaily() {
        if (overlays.none { it is Overlay.DailyLogin }) push(Overlay.DailyLogin)
    }

    // ------------------------------------------------------------------ Fair-Ads Contract (N13)

    /**
     * Plays an optional rewarded ad, then [onReward]. Counts toward the daily cap; if the ad fails the reward is
     * still paid. District unlocks in debug builds are exempt from the cap (owner requirement: every locked district
     * can be opened with a watch-ad in debug).
     */
    fun watchAd(label: String, ignoreCap: Boolean = false, onReward: () -> Unit) {
        val d = data
        if (!Ads.offered(d)) return
        if (!ignoreCap && Ads.left(d, today()) <= 0) {
            push(Overlay.Message("That's all for today", "You've used today's ${Ads.DAILY_CAP} optional ads. More tomorrow — no rush!"))
            return
        }
        push(Overlay.MockAd(label) {
            GameRepo.update { Ads.record(it, today()) }
            onReward()
        })
    }

    // ------------------------------------------------------------------ Family Mode (N29)

    private val sessionStart = System.currentTimeMillis()
    private var reminded = false

    private fun maybeChaiBreak() {
        val st = data.settings
        if (!st.familyOn || st.sessionLimit <= 0 || reminded) return
        val mins = (System.currentTimeMillis() - sessionStart) / 60_000L
        if (mins >= st.sessionLimit) {
            reminded = true
            push(Overlay.Message("Chai break?", "You've been delivering for $mins minutes. Stretch, drink some water, and come back later — your progress is saved.", com.ngstudio.cometcouriers.ui.kit.GameIconKind.Heart))
        }
    }

    // ------------------------------------------------------------------ runs

    fun startRun(route: Boolean = false, boosts: Set<String> = emptySet()) {
        val d0 = GameRepo.data
        val day = today()
        routeRun = route
        runWorld = if (route) Progress.routeDistrict(day, d0.unlockedWorlds) else d0.world
        // consume the chosen boosts
        var launch = 0
        var spark = 0
        var shield = 0
        GameRepo.update { s ->
            var b = s.boosts
            for (k in boosts) {
                val n = b[k] ?: 0
                if (n <= 0) continue
                b = b + (k to n - 1)
                when (k) { "launch500" -> launch = maxOf(launch, 500); "launch1000" -> launch = 1000; "spark" -> spark = 5; "shield" -> shield = 1 }
            }
            s.copy(boosts = b)
        }
        val d = GameRepo.data
        val mode = if (route) "endless" else runMode
        val contract = if (contractTaken && mode == "endless" && !route) Progress.contractFor(d) else null
        runContract = contract
        contractTaken = false
        val cfg = JSONObject()
            .put("seed", if (route) Progress.routeSeed(day) else 0)
            .put("mode", mode)
            .put("assist", d.settings.assist)
            .put("route", route)
            .put("festival", com.ngstudio.cometcouriers.data.Festivals.current(d))
            .put("world", runWorld)
            .put("char", d.character)
            .put("outfit", d.outfitOf(d.character))
            .put("rookie", d.runs < 3)
            .put("mult", Progress.multiplier(d.rank))
            .put("spark", spark).put("shield", shield).put("launch", launch)
            .put("scooters", d.scooters)
            .put("upgrades", JSONObject(d.upgrades))
            .put("hints_seen", JSONArray(d.hintsSeen.toList()))
            .put("trail", d.trail)
            .put("twist", if (route) Progress.routeTwist(day) else "")
            .put("hints", d.settings.hints)
            .put("shake", !d.settings.reduceMotion)
            .put("autopilot", false)
        ghostRace?.let { g ->
            // race a ghost: same seed and district as the ghost's run; the player keeps their own upgrades
            val gc = g.optJSONObject("cfg") ?: JSONObject()
            cfg.put("seed", gc.optInt("seed", 1)).put("world", g.optInt("world", runWorld)).put("mode", "endless").put("ghost", g)
            runWorld = g.optInt("world", runWorld)
        }
        ghostRace = null
        if (contract != null) cfg.put("contract", JSONObject().put("kind", contract.kind).put("n", contract.n).put("d", contract.d))
        overlays.clear()
        result = null
        go(Screen.Run, remember = false)
        GameLink.command("start", cfg)
    }

    // ------------------------------------------------------------------ ghost runs (N20)

    /** Starts a race against a ghost (your best in a district, or a friend's route code). */
    fun raceGhost(g: JSONObject, name: String) {
        val w = g.optInt("world", data.world)
        if (w !in data.unlockedWorlds) {
            push(Overlay.Message("District locked", "Unlock ${Catalog.districts.getOrNull(w)?.name ?: "that district"} to race this ghost."))
            return
        }
        if (data.world != w) { GameRepo.update { it.copy(world = w) }; showStage() }
        ghostRace = JSONObject(g.toString()).put("name", name).put("world", w)
        startRun()
    }

    fun raceBest() {
        val g = data.ghosts[data.world]?.let { runCatching { JSONObject(it) }.getOrNull() }?.takeIf { it.optInt("v") >= GHOST_VERSION } ?: return
        raceGhost(g, "Your best")
    }

    fun raceCode(code: String) {
        val g = com.ngstudio.cometcouriers.data.SaveCode.decodeRoute(code)
        if (g == null) {
            push(Overlay.Message("That code didn't work", "Copy the whole route code, exactly as it was shared, and try again."))
            return
        }
        val who = g.optString("name", "Friend")
        push(Overlay.Confirm("Race $who?", "${Catalog.districts.getOrNull(g.optInt("world"))?.name ?: "Market"} · ${g.optInt("score")} points · ${g.optInt("d")} m. Same route, same obstacles: can you beat them?", "RACE!") {
            raceGhost(g, who)
        })
    }

    fun openPostcard() {
        if (overlays.any { it is Overlay.Postcard }) return
        GameLink.command("postcard", JSONObject().put("on", true))
        push(Overlay.Postcard)
    }

    fun closePostcard() {
        overlays.removeAll { it is Overlay.Postcard }
        GameLink.command("postcard", JSONObject().put("on", false))
    }

    fun resume() {
        overlays.removeAll { it is Overlay.Pause }
        GameLink.command("resume")
    }

    fun quitRun() {
        overlays.removeAll { it is Overlay.Pause }
        GameLink.command("quit")
    }

    fun revive(cost: Int, byAd: Boolean) {
        if (!byAd) GameRepo.update { it.copy(gems = it.gems - cost) }
        overlays.removeAll { it is Overlay.SecondWind }
        GameLink.command("revive")
    }

    fun giveUp() {
        overlays.removeAll { it is Overlay.SecondWind }
        GameLink.command("end")
    }

    fun onGameEvent(e: GameEvent) {
        when (e.type) {
            "paused" -> if (screen == Screen.Run && overlays.none { it is Overlay.Pause }) push(Overlay.Pause)
            "crashed" -> {
                val revives = e.data.optInt("revives")
                if (revives >= Catalog.MAX_REVIVES) giveUp() else push(Overlay.SecondWind(Catalog.reviveCost(revives), revives))
            }
            "hint" -> {
                val k = e.data.optString("key")
                if (k.isNotEmpty()) GameRepo.update { it.copy(hintsSeen = it.hintsSeen + k) }
            }
            "run_over" -> finishRun(e.data)
            "resume_available" -> {
                pendingResume = Overlay.ResumeRun(e.data.optInt("distance"), e.data.optInt("score"), e.data.optInt("world"), e.data.optBoolean("route"))
                offerResume()
            }
            "postcard_saved" -> postcardShot = e.data.optString("path")
            "resume_failed" -> {
                goHome()
                push(Overlay.Message("Couldn't resume", "That run couldn't be rebuilt, sorry. Your coins and progress are safe."))
            }
        }
    }

    /** Shows the resume offer once the player is on the home screen (not during splash or onboarding). */
    fun offerResume() {
        val r = pendingResume ?: return
        if (screen != Screen.Home) return
        pendingResume = null
        if (overlays.none { it is Overlay.ResumeRun }) push(r)
    }

    fun resumeRun(r: Overlay.ResumeRun) {
        overlays.clear()
        routeRun = r.route
        runWorld = r.world
        runContract = null
        result = null
        go(Screen.Run, remember = false)
        GameLink.command("resume_snapshot")
    }

    fun discardResume(r: Overlay.ResumeRun) {
        pop(r)
        GameLink.command("discard_snapshot")
    }

    private fun finishRun(j: JSONObject) {
        val r = RunReport(
            distance = j.optInt("distance"), score = j.optInt("score"), coins = j.optInt("coins"), gems = j.optInt("gems"),
            shaves = j.optInt("shaves"), deliveries = j.optInt("deliveries"), jumps = j.optInt("jumps"), rolls = j.optInt("rolls"),
            lanes = j.optInt("lanes"), powerups = j.optInt("powerups"), tier = j.optInt("tier"), revives = j.optInt("revives"),
            world = j.optInt("world"), character = j.optInt("character"),
            mode = j.optString("mode", "endless"), finished = j.optBoolean("finished"), assist = j.optBoolean("assist"),
            contractOk = j.optBoolean("contract_ok"), splashes = j.optInt("splashes"),
            tips = j.optInt("tips"), bestStack = j.optInt("best_stack"), cushions = j.optInt("cushions"),
        )
        val scootersLeft = j.optInt("scooters_left", data.scooters)
        // keep the run as a ghost: always for sharing, and as this district's best if it beats the stored one
        lastGhost = j.optJSONObject("ghost")?.put("world", r.world)?.put("name", Catalog.couriers.getOrNull(r.character)?.name ?: "Courier")
        lastGhost?.let { g ->
            val cfgMode = g.optJSONObject("cfg")?.optString("mode", "endless") ?: "endless"
            // ghosts from before v3 replay on different tracks: they never count as the best to beat
            val prev = data.ghosts[r.world]?.let { runCatching { JSONObject(it) }.getOrNull() }?.takeIf { it.optInt("v") >= GHOST_VERSION }?.optInt("score") ?: 0
            if (!routeRun && cfgMode == "endless" && !r.assist && r.score > prev) GameRepo.update { it.copy(ghosts = it.ghosts + (r.world to g.toString())) }
        }
        var res: RunResult? = null
        GameRepo.update { s ->
            val (s2, rr) = Progress.applyRun(s.copy(scooters = scootersLeft), r, today(), routeRun, runContract)
            res = rr
            s2
        }
        result = res
        overlays.clear()
        go(Screen.Report, remember = false)
        res?.let { rr -> if (rr.rankAfter > rr.rankBefore) push(Overlay.RankUp(rr.rankAfter)) }
        maybeChaiBreak()
    }

    /** Debug: double this run's coins with a (mock) ad. */
    fun doubleCoins() {
        val r = result ?: return
        watchAd("Double coins") {
            GameRepo.update { it.copy(coins = it.coins + r.report.coins) }
            result = r.copy(report = r.report.copy(coins = r.report.coins * 2))
        }
    }

    // ------------------------------------------------------------------ shop actions

    fun spend(coins: Int = 0, gems: Int = 0, fn: (SaveData) -> SaveData): Boolean {
        val d = data
        if (d.coins < coins || d.gems < gems) {
            push(Overlay.Message("Not enough ${if (d.coins < coins) "coins" else "gems"}", "Run, deliver parcels and finish orders to earn more!"))
            return false
        }
        GameRepo.update { fn(it.copy(coins = it.coins - coins, gems = it.gems - gems)) }
        uiSound("purchase")
        return true
    }

    fun unlockWorldByAd(id: Int) {
        watchAd("Unlock ${Catalog.districts[id].name}", ignoreCap = true) { unlockWorld(id) }
    }

    fun unlockWorld(id: Int) {
        GameRepo.update { it.copy(unlockedWorlds = it.unlockedWorlds + id, world = id) }
        overlays.removeAll { it is Overlay.UnlockWorld }
        showStage()
        uiSound("unlock")
        push(Overlay.Celebrate("Unlocked!", "${Catalog.districts[id].name} is open. Let's run!"))
    }

    fun selectWorld(id: Int) {
        if (id !in data.unlockedWorlds) { push(Overlay.UnlockWorld(id)); return }
        GameRepo.update { it.copy(world = id) }
        showStage()
    }

    fun uiSound(name: String) { GameLink.command("sfx", JSONObject().put("name", name)) }
}
