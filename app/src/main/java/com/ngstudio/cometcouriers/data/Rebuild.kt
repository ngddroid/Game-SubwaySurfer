package com.ngstudio.cometcouriers.data

/**
 * Bazaar Rebuild (docs/MASTER_PLAN_V2.md N25): the monsoon flooded the market. Materials from deliveries, contracts
 * and finished order sets restore six stalls in every district, three levels each. Each restored level adds +1% coins
 * on runs in that district; a fully restored district pays a one-off reward. No timers, no energy, nothing to buy.
 */
object Rebuild {
    data class Stall(val name: String, val blurb: String)

    val stalls = listOf(
        Stall("Chai Corner", "Steaming glasses for tired couriers"),
        Stall("Spice Stall", "Sacks of turmeric, chilli and cardamom"),
        Stall("Bangle Shop", "Glass bangles in every colour"),
        Stall("Fruit Cart", "Mangoes, guavas and jamun"),
        Stall("Tailor", "Raincoats stitched while you wait"),
        Stall("Sweet Shop", "Jalebi, ladoo and a warm welcome"),
    )
    const val MAX_LEVEL = 3
    const val FULL_REWARD_GEMS = 10
    const val FULL_REWARD_COINS = 2000
    val MATERIALS = listOf("brick", "cloth", "paint")

    fun key(district: Int, stall: Int) = "$district:$stall"

    fun level(s: SaveData, district: Int, stall: Int): Int = s.stalls[key(district, stall)] ?: 0

    fun levels(s: SaveData, district: Int): Int = stalls.indices.sumOf { level(s, district, it) }

    fun maxLevels(): Int = stalls.size * MAX_LEVEL

    /** Coin bonus (percent) for runs in this district. */
    fun bonusPct(s: SaveData, district: Int): Int = levels(s, district)

    /** Materials needed to raise a stall from [level] to level + 1. */
    fun cost(level: Int): Map<String, Int> = when (level) {
        0 -> mapOf("brick" to 2, "cloth" to 1)
        1 -> mapOf("brick" to 2, "cloth" to 2, "paint" to 2)
        else -> mapOf("brick" to 2, "cloth" to 3, "paint" to 4)
    }

    fun canBuild(s: SaveData, district: Int, stall: Int): Boolean {
        val lv = level(s, district, stall)
        return lv < MAX_LEVEL && cost(lv).all { (m, n) -> (s.materials[m] ?: 0) >= n }
    }

    /** The save after building one level; unchanged if it can't be built. The second value is true if that finished the district. */
    fun build(s: SaveData, district: Int, stall: Int): Pair<SaveData, Boolean> {
        if (!canBuild(s, district, stall)) return s to false
        val lv = level(s, district, stall)
        val mats = s.materials.toMutableMap()
        cost(lv).forEach { (m, n) -> mats[m] = (mats[m] ?: 0) - n }
        var out = s.copy(materials = mats, stalls = s.stalls + (key(district, stall) to lv + 1))
        val full = levels(out, district) == maxLevels()
        if (full) out = out.copy(gems = out.gems + FULL_REWARD_GEMS, coins = out.coins + FULL_REWARD_COINS)
        return out to full
    }

    /** Materials paid for a run: one per three parcels delivered, counted across runs (rotating brick → cloth → paint). */
    const val PER_MATERIAL = 3

    fun fromDeliveries(s: SaveData, deliveries: Int): SaveData {
        if (deliveries <= 0) return s
        val mats = s.materials.toMutableMap()
        val start = (s.stats["deliveries"] ?: 0L).toInt()
        val before = start / PER_MATERIAL
        repeat((start + deliveries) / PER_MATERIAL - before) { i ->
            val m = MATERIALS[(before + i) % MATERIALS.size]
            mats[m] = (mats[m] ?: 0) + 1
        }
        return s.copy(materials = mats)
    }

    fun add(s: SaveData, each: Int): SaveData = s.copy(materials = MATERIALS.associateWith { (s.materials[it] ?: 0) + each } + s.materials.filterKeys { it !in MATERIALS })
}
