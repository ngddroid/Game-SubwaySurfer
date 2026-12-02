package com.ngstudio.cometcouriers.data

import kotlin.math.max
import kotlin.math.min

/** What one run reports back from the game (game/run/sim.gd → report()). */
data class RunReport(
    val distance: Int, val score: Int, val coins: Int, val gems: Int, val shaves: Int, val deliveries: Int,
    val jumps: Int, val rolls: Int, val lanes: Int, val powerups: Int, val tier: Int, val revives: Int,
    val world: Int, val character: Int,
    /** v2 (docs/MASTER_PLAN_V2.md §3): run mode, assist, contract outcome, puddle splashes. */
    val mode: String = "endless", val finished: Boolean = false, val assist: Boolean = false,
    val contractOk: Boolean = false, val splashes: Int = 0,
    /** v3 (docs/MASTER_PLAN_V3.md): Doorstep Drop tips, biggest head-load, crashes cushioned by the stack. */
    val tips: Int = 0, val bestStack: Int = 0, val cushions: Int = 0,
)

/** A Delivery Contract (N17): an optional rule for one run, paid in coins and Bazaar Rebuild materials. */
data class Contract(val kind: String, val n: Int, val d: Int, val coins: Int, val material: String, val amount: Int) {
    val title: String get() = when (kind) {
        "chai" -> "Hot chai"; "mithai" -> "Sweet box"; "bangles" -> "Glass bangles"; "marigold" -> "Marigolds"; else -> "Kite string"
    }
    val rule: String get() = when (kind) {
        "chai" -> "Reach $d m with at most $n jumps — don't spill it!"
        "mithai" -> "Reach $d m with at most $n rolls — keep the box level"
        "bangles" -> "Reach $d m with no stumble and no hard landing"
        "marigold" -> "Collect $n coins before $d m"
        else -> "Make $n near-misses before $d m"
    }
    val materialName: String get() = when (material) { "brick" -> "bricks"; "cloth" -> "cloth"; else -> "paint" }
}

/** Everything the report card shows after applying a run. */
data class RunResult(
    val report: RunReport,
    val newBest: Boolean,
    val xpGained: Int,
    val rankBefore: Int,
    val rankAfter: Int,
    val ordersDone: List<Order>,
    val ordersAllDone: Boolean,
    val passTiersGained: Int,
    val stickers: List<Int>,
    val trophies: List<String>,
    val routeStars: Int,
    val contract: Contract? = null,
)

/**
 * Pure game-progress rules (docs/MASTER_GAME_PLAN.md §7): rank, Delivery Orders, Courier Pass, Sticker Album,
 * daily login, spin wheel, Daily Route, trophies and rivals. No Android imports: unit-tested on the JVM.
 * Days are whole days since the epoch in local time (passed in, so tests control the clock).
 */
object Progress {
    // ------------------------------------------------------------------ rank
    fun xpForNext(rank: Int) = 300 + 120 * rank
    fun multiplier(rank: Int) = min(1 + rank / 2, 20)

    fun addXp(s: SaveData, xp: Int): SaveData {
        var rank = s.rank
        var total = s.xp + xp
        var coins = s.coins
        while (total >= xpForNext(rank)) {
            total -= xpForNext(rank)
            rank++
            coins += 250 + 50 * rank
        }
        return s.copy(rank = rank, xp = total, coins = coins)
    }

    // ------------------------------------------------------------------ orders
    private val kinds = listOf("coins_run", "distance_run", "jumps", "rolls", "shaves_run", "deliveries", "powerups", "score_run", "tier_run", "lanes", "runs")

    fun orderText(o: Order): String = when (o.kind) {
        "coins_run" -> "Collect ${o.target} coins in one run"
        "distance_run" -> "Run ${o.target} m in one run"
        "jumps" -> "Jump ${o.target} times"
        "rolls" -> "Roll ${o.target} times"
        "shaves_run" -> "Get ${o.target} Close Shaves in one run"
        "deliveries" -> "Deliver ${o.target} parcels"
        "powerups" -> "Grab ${o.target} power-ups"
        "score_run" -> "Score ${"%,d".format(o.target)} in one run"
        "tier_run" -> "Reach Rush ${o.target}"
        "lanes" -> "Change lane ${o.target} times"
        "runs" -> "Play ${o.target} runs"
        else -> o.kind
    }

    fun target(kind: String, rank: Int): Int = when (kind) {
        "coins_run" -> min(80 + 30 * rank, 700)
        "distance_run" -> min(400 + 150 * rank, 6000)
        "jumps" -> 15 + 3 * rank
        "rolls" -> 10 + 2 * rank
        "shaves_run" -> 2 + rank / 3
        "deliveries" -> minOf(40, 6 + rank * 2)
        "powerups" -> 3 + rank / 3
        "score_run" -> 2500 * (1 + rank)   // v3: the Head-Load Stack adds to the multiplier, so scores run ~2x higher
        "tier_run" -> min(2 + rank / 4, 10)
        "lanes" -> 40 + 5 * rank
        else -> 3
    }

    /** A fresh set of 3 different orders, deterministic for (rank, completed count). */
    fun newOrders(rank: Int, completedSets: Int): List<Order> {
        val r = java.util.Random((rank * 7919L) + completedSets * 104729L)
        val pool = kinds.shuffled(r).take(3)
        return pool.mapIndexed { i, k -> Order("${completedSets}_$i", k, target(k, rank)) }
    }

    fun ensureOrders(s: SaveData): SaveData = if (s.orders.size == 3) s else s.copy(orders = newOrders(s.rank, s.ordersCompleted))

    private fun progressFor(o: Order, r: RunReport): Int = when (o.kind) {
        "coins_run" -> if (r.coins >= o.target) o.target else max(o.progress, r.coins)
        "distance_run" -> if (r.distance >= o.target) o.target else max(o.progress, r.distance)
        "shaves_run" -> if (r.shaves >= o.target) o.target else max(o.progress, r.shaves)
        "score_run" -> if (r.score >= o.target) o.target else max(o.progress, r.score)
        "tier_run" -> if (r.tier >= o.target) o.target else max(o.progress, r.tier)
        "jumps" -> o.progress + r.jumps
        "rolls" -> o.progress + r.rolls
        "deliveries" -> o.progress + r.deliveries
        "powerups" -> o.progress + r.powerups
        "lanes" -> o.progress + r.lanes
        "runs" -> o.progress + 1
        else -> o.progress
    }

    // ------------------------------------------------------------------ pass
    const val PASS_TIERS = 30
    const val PASS_XP_PER_TIER = 500
    fun season(day: Long) = (day / 28).toInt()
    fun passTier(xp: Int) = min(xp / PASS_XP_PER_TIER, PASS_TIERS)

    data class Reward(val coins: Int = 0, val gems: Int = 0, val scooters: Int = 0, val sticker: Boolean = false, val trail: Int = -1, val theme: Int = -1, val outfit: String? = null) {
        fun label(): String = when {
            outfit != null -> "Zia's Season Outfit"
            theme >= 0 -> "UI Theme"
            trail >= 0 -> "Trail"
            sticker -> "Sticker"
            gems > 0 -> "$gems Gems"
            scooters > 0 -> if (scooters == 1) "1 Restock Crate" else "$scooters Restock Crates"
            else -> "%,d Coins".format(coins)
        }
    }

    fun passReward(tier: Int): Reward = when {
        tier == 30 -> Reward(outfit = "0:1")
        tier == 22 -> Reward(theme = 3)
        tier == 15 -> Reward(trail = 2)
        tier % 5 == 0 -> Reward(gems = 3 + tier / 10)
        tier % 4 == 0 -> Reward(sticker = true)
        tier % 3 == 0 -> Reward(scooters = 1)
        else -> Reward(coins = 150 + tier * 30)
    }

    fun grant(s: SaveData, r: Reward, rng: java.util.Random): Pair<SaveData, List<Int>> {
        var d = s.copy(coins = s.coins + r.coins, gems = s.gems + r.gems, scooters = s.scooters + r.scooters)
        val stickers = mutableListOf<Int>()
        if (r.sticker) { val (d2, st) = addSticker(d, rng); d = d2; stickers += st }
        if (r.trail >= 0) d = d.copy(ownedTrails = d.ownedTrails + r.trail)
        if (r.theme >= 0) d = d.copy(ownedThemes = d.ownedThemes + r.theme)
        if (r.outfit != null) d = d.copy(ownedOutfits = d.ownedOutfits + r.outfit)
        return d to stickers
    }

    // ------------------------------------------------------------------ album
    const val PAGES = 6
    const val PER_PAGE = 12
    /** Sticker id = page * 12 + slot. Duplicates become 50 coins. */
    fun addSticker(s: SaveData, rng: java.util.Random): Pair<SaveData, Int> {
        val id = rng.nextInt(PAGES * PER_PAGE)
        val have = s.stickers[id] ?: 0
        val coins = if (have > 0) 50 else 0
        return s.copy(stickers = s.stickers + (id to have + 1), coins = s.coins + coins) to id
    }

    fun pageComplete(s: SaveData, page: Int) = (0 until PER_PAGE).all { (s.stickers[page * PER_PAGE + it] ?: 0) > 0 }

    /** A completed page gives a courier (if that page has one) and 2,000 coins, once. */
    fun claimPage(s: SaveData, page: Int): SaveData {
        if (!pageComplete(s, page) || page in s.pagesClaimed) return s
        val courier = Catalog.couriers.firstOrNull { it.albumPage == page }
        return s.copy(pagesClaimed = s.pagesClaimed + page, coins = s.coins + 2000, ownedChars = if (courier != null) s.ownedChars + courier.id else s.ownedChars)
    }

    // ------------------------------------------------------------------ daily login, spin, route
    val loginRewards = listOf(Reward(coins = 200), Reward(scooters = 1), Reward(coins = 400), Reward(gems = 2), Reward(coins = 600), Reward(scooters = 2), Reward(gems = 5))

    fun loginAvailable(s: SaveData, day: Long) = s.loginLast < day

    /** Claims today's login reward; the streak continues if yesterday was claimed, else it restarts at day 1. */
    fun claimLogin(s: SaveData, day: Long, rng: java.util.Random): Pair<SaveData, Reward> {
        if (!loginAvailable(s, day)) return s to Reward()
        val continues = s.loginLast == day - 1
        val idx = if (continues) (s.loginDay % 7) else 0
        val reward = loginRewards[idx]
        val (d, _) = grant(s, reward, rng)
        return d.copy(loginLast = day, loginDay = idx + 1, streak = if (continues) s.streak + 1 else 1) to reward
    }

    val spinSegments = listOf(Reward(coins = 100), Reward(gems = 1), Reward(coins = 300), Reward(scooters = 1), Reward(coins = 50), Reward(sticker = true), Reward(coins = 500), Reward(gems = 2))
    fun spinAvailable(s: SaveData, day: Long) = s.spinLast < day

    val routeTwists = listOf("Coin Storm", "Moon Gravity", "Night Fog", "Mirror Lanes")
    val routeGoals = listOf(500, 1200, 2500)
    fun routeSeed(day: Long) = (day * 2654435761L % 1000003L).toInt() + 1
    fun routeDistrict(day: Long, unlocked: Set<Int>): Int = unlocked.sorted()[(day % unlocked.size).toInt()]
    fun routeTwist(day: Long) = routeTwists[(day % routeTwists.size).toInt()]
    fun stars(distance: Int) = routeGoals.count { distance >= it }

    // ------------------------------------------------------------------ trophies
    data class Trophy(val id: String, val name: String, val stat: String, val target: Long, val gems: Int)
    val trophyList = listOf(
        Trophy("run_1k", "First Kilometre", "best_distance", 1000, 2), Trophy("run_3k", "Long Haul", "best_distance", 3000, 3),
        Trophy("run_6k", "Comet Runner", "best_distance", 6000, 5), Trophy("coins_1k", "Coin Collector", "coins", 1000, 1),
        Trophy("coins_10k", "Coin Hoarder", "coins", 10000, 3), Trophy("coins_100k", "Treasure Keeper", "coins", 100000, 6),
        Trophy("jumps_500", "Spring Legs", "jumps", 500, 2), Trophy("rolls_500", "Tumble Pro", "rolls", 500, 2),
        Trophy("shaves_50", "Close Shave", "shaves", 50, 2), Trophy("shaves_500", "Shave Master", "shaves", 500, 5),
        Trophy("deliver_50", "Parcel Pal", "deliveries", 50, 2), Trophy("deliver_1000", "Star Courier", "deliveries", 1000, 5),
        Trophy("runs_50", "Regular", "runs", 50, 2), Trophy("runs_500", "Market Legend", "runs", 500, 6),
        Trophy("rush_5", "Rush Hour", "best_tier", 5, 2), Trophy("rush_10", "Top Speed", "best_tier", 10, 6),
        Trophy("power_100", "Power Hungry", "powerups", 100, 2), Trophy("rank_10", "Rank 10", "rank", 10, 3),
        Trophy("rank_25", "Rank 25", "rank", 25, 6), Trophy("districts_6", "Whole Market", "districts", 6, 8),
    )

    fun statValue(s: SaveData, stat: String): Long = when (stat) {
        "best_distance" -> s.bestDistance.toLong()
        "rank" -> s.rank.toLong()
        "districts" -> s.unlockedWorlds.size.toLong()
        "best_tier" -> (s.worldTier.values.maxOrNull() ?: 0).toLong()
        "runs" -> s.runs.toLong()
        else -> s.stats[stat] ?: 0L
    }

    fun newTrophies(s: SaveData): List<String> = trophyList.filter { it.id !in s.trophies && statValue(s, it.stat) >= it.target }.map { it.id }

    // ------------------------------------------------------------------ rivals (clearly labelled AI couriers)
    val rivalNames = listOf("Bunty Breeze", "Meera Zoom", "Captain Kulfi", "Tara Twist", "Raju Rocket", "Noor Nimble", "Gogo Ganesh", "Lina Lightfoot", "Sonu Swift")
    fun rivals(week: Long, best: Int): List<Pair<String, Int>> {
        val base = max(best, 3000)
        val r = java.util.Random(week * 31L)
        return rivalNames.map { it to (base * (0.45 + r.nextDouble() * 1.1)).toInt() / 10 * 10 }.sortedByDescending { it.second }
    }

    // ------------------------------------------------------------------ applying a run
    // ------------------------------------------------------------------ Delivery Contracts (N17)

    /** The contract offered before the next run: rotates every run, grows with rank. */
    fun contractFor(s: SaveData): Contract {
        val kinds = listOf("chai", "marigold", "bangles", "kite", "mithai")
        val k = kinds[(s.runs + s.rank) % kinds.size]
        val lvl = (s.rank / 3).coerceAtMost(6)
        return when (k) {
            "chai" -> Contract(k, 6 - lvl / 3, 900 + 150 * lvl, 250 + 50 * lvl, "brick", 2)
            "mithai" -> Contract(k, 4, 800 + 150 * lvl, 250 + 50 * lvl, "paint", 2)
            "bangles" -> Contract(k, 0, 700 + 120 * lvl, 300 + 60 * lvl, "cloth", 2)
            "marigold" -> Contract(k, 80 + 20 * lvl, 900 + 100 * lvl, 200 + 50 * lvl, "paint", 2)
            else -> Contract(k, 3 + lvl / 2, 1200 + 150 * lvl, 300 + 60 * lvl, "cloth", 2)
        }
    }

    // ------------------------------------------------------------------ earn-every-courier labels (N21)

    /** Coins a typical run of this player earns (their own average after 3 runs; a fair starting guess before). */
    fun coinsPerRun(s: SaveData): Int {
        val earned = s.stats["coins"] ?: 0L
        return if (s.runs >= 3) (earned / s.runs).toInt().coerceAtLeast(60) else 250
    }

    /** About how many more runs until the player can afford [price] coins (0 = affordable now). */
    fun runsToEarn(s: SaveData, price: Int): Int {
        val need = price - s.coins
        if (need <= 0) return 0
        val per = coinsPerRun(s)
        return (need + per - 1) / per
    }

    fun earnLabel(s: SaveData, price: Int): String {
        val n = runsToEarn(s, price)
        return when {
            n <= 0 -> "You can afford this now"
            n == 1 -> "About 1 more run to earn"
            else -> "About $n more runs to earn — no purchase needed"
        }
    }

    fun applyRun(s0: SaveData, r0: RunReport, day: Long, routeRun: Boolean = false, contract: Contract? = null): Pair<SaveData, RunResult> {
        // Zen Monsoon Ride (N28) is a calm, no-fail ride: a quarter of the coins, no best scores
        val zen = r0.mode == "zen"
        val r = if (zen) r0.copy(coins = r0.coins / 4, score = 0) else r0
        val rng = java.util.Random(s0.runs * 31L + r.distance)
        var s = ensureOrders(s0)
        val newBest = !zen && r.score > s.bestScore
        s = if (zen) s.copy(coins = s.coins + r.coins, gems = s.gems + r.gems, runs = s.runs + 1) else s.copy(
            coins = s.coins + r.coins, gems = s.gems + r.gems, runs = s.runs + 1,
            bestScore = max(s.bestScore, r.score), bestDistance = max(s.bestDistance, r.distance),
            worldBest = s.worldBest + (r.world to max(s.worldBest[r.world] ?: 0, r.score)),
            worldTier = s.worldTier + (r.world to max(s.worldTier[r.world] ?: 0, r.tier)),
        )
        // Bazaar Rebuild (N25): restored stalls add +1% coins per level in their district; parcels pay materials
        if (!zen) {
            val bonus = r.coins * Rebuild.bonusPct(s0, r.world) / 100
            if (bonus > 0) s = s.copy(coins = s.coins + bonus)
        }
        s = Rebuild.fromDeliveries(s, r.deliveries)
        val paid = if (contract != null && r.contractOk) contract else null
        if (paid != null) s = s.copy(coins = s.coins + paid.coins, materials = s.materials + (paid.material to (s.materials[paid.material] ?: 0) + paid.amount))
        val st = s.stats.toMutableMap()
        fun add(k: String, v: Int) { st[k] = (st[k] ?: 0L) + v }
        add("coins", r.coins); add("jumps", r.jumps); add("rolls", r.rolls); add("shaves", r.shaves)
        add("deliveries", r.deliveries); add("powerups", r.powerups); add("distance", r.distance)
        s = s.copy(stats = st)
        // orders
        val done = mutableListOf<Order>()
        var orders = s.orders.map { o ->
            if (o.done) o else {
                val p = progressFor(o, r)
                val d = p >= o.target
                if (d) done += o
                o.copy(progress = min(p, o.target), done = d)
            }
        }
        // v3: Doorstep Drops are ~10x more frequent than v2's ring deliveries, so each one is worth less
        var xp = r.distance / 10 + r.deliveries * 15 + done.size * 50
        var allDone = false
        if (orders.all { it.done }) {
            allDone = true
            xp += 300
            s = Rebuild.add(s.copy(coins = s.coins + 500, ordersCompleted = s.ordersCompleted + 1), 3)
            orders = newOrders(s.rank, s.ordersCompleted)
        }
        s = s.copy(orders = orders)
        val rankBefore = s.rank
        s = addXp(s, xp)
        // pass (resets each 28-day season)
        val season = season(day)
        if (s.passSeason != season) s = s.copy(passSeason = season, passXp = 0, passClaimed = emptySet())
        val tierBefore = passTier(s.passXp)
        s = s.copy(passXp = s.passXp + r.distance / 5 + done.size * 150 + (if (routeRun) 300 else 0))
        // stickers: each delivery has a 1 in 20 chance
        val stickers = mutableListOf<Int>()
        repeat(r.deliveries) { if (rng.nextInt(20) == 0) { val (d2, id) = addSticker(s, rng); s = d2; stickers += id } }
        // daily route stars
        var stars = 0
        if (routeRun) {
            if (s.routeDay != day) s = s.copy(routeDay = day, routeBest = 0, routeStars = 0)
            stars = stars(r.distance)
            val prev = s.routeStars
            if (stars > prev) {
                val coins = listOf(0, 100, 300, 600)
                s = s.copy(routeStars = stars, coins = s.coins + (prev + 1..stars).sumOf { coins[it] })
            }
            s = s.copy(routeBest = max(s.routeBest, r.distance))
        }
        val trophies = newTrophies(s)
        s = s.copy(trophies = s.trophies + trophies)
        return s to RunResult(r, newBest, xp, rankBefore, s.rank, done, allDone, passTier(s.passXp) - tierBefore, stickers, trophies, stars, paid)
    }
}
