package com.ngstudio.cometcouriers.data

/**
 * What the shop sells and what everything costs (docs/MASTER_GAME_PLAN.md §7). Ids are indexes saved in [SaveData]:
 * only append. Character and district ids match game/crew/cast.gd and game/worlds/worlds.gd.
 */
object Catalog {
    data class Courier(val id: Int, val name: String, val bio: String, val price: Int, val albumPage: Int = -1)
    data class District(val id: Int, val name: String, val tagline: String, val price: Int, val special: String)
    data class Upgrade(val key: String, val name: String, val desc: String, val base: Float, val max: Float)
    data class Boost(val key: String, val name: String, val desc: String, val price: Int)
    data class Trail(val id: Int, val name: String, val price: Int)

    val couriers = listOf(
        Courier(0, "Zia", "Fastest satchel in the market. Never late, never lost.", 0),
        Courier(1, "Kenji", "Skater, beat-maker, headphones always on.", 4000),
        Courier(2, "Pip", "Small, quick and powered by a propeller cap.", 7500),
        Courier(3, "Rani", "Raincoat ready. The monsoon is her playground.", 15000, albumPage = 0),
        Courier(4, "Volt", "A friendly courier robot with a screen for a face.", 20000, albumPage = 1),
        Courier(5, "Yeti Jr.", "Fluffy, warm-hearted and surprisingly fast.", 25000, albumPage = 2),
        Courier(6, "Marina", "Dives through puddles like they're oceans.", 30000, albumPage = 3),
        Courier(7, "Cinder", "Forge apprentice with gloves that glow.", 40000, albumPage = 4),
    )
    const val OUTFIT_GEMS_1 = 20
    const val OUTFIT_GEMS_2 = 40

    val districts = listOf(
        District(0, "Spice Lane", "Sunset bazaar in a light drizzle", 0, "Fruit carts roll into your lane"),
        District(1, "Lantern Night", "The night market lights up", 6000, "Lanterns everywhere, fireflies at your feet"),
        District(2, "Rainy Ghats", "Riverside steps in a heavy shower", 12000, "Wet, slippery and fast"),
        District(3, "Kite Festival", "A bright day, the sky full of kites", 20000, "Festival crowds and kite strings"),
        District(4, "Temple Hill", "Golden morning on the old hill", 30000, "Petals in the wind"),
        District(5, "Storm Bazaar", "Thunder over the rooftops", 45000, "Lightning lights the way"),
    )

    val upgrades = listOf(
        Upgrade("magnet", "Star Magnet", "Pulls coins from every lane", 10f, 22f),
        Upgrade("glider", "Kite Glide", "Ride a festival kite high above the traffic", 8f, 18f),
        Upgrade("dash", "Comet Dash", "Smash through everything", 4f, 9f),
        Upgrade("double", "Lucky Twine", "No spills, double tips", 10f, 22f),   // save key kept from v2's Double Stars
        Upgrade("time", "Time Bubble", "The world slows down", 5f, 10f),
    )
    val upgradePrices = listOf(600, 1200, 2500, 5000, 9000, 15000)
    const val MAX_UPGRADE = 6

    val boosts = listOf(
        Boost("launch500", "Launch Pad", "Start at 500 m", 1500),
        Boost("launch1000", "Mega Launch", "Start at 1,000 m", 3000),
        Boost("spark", "Score Spark", "+5 multiplier for one run", 2500),
        Boost("shield", "Bubble Shield", "Start with a shield", 600),
    )
    const val SCOOTER_PRICE = 400

    val themePrices = listOf(0, 2000, 4000, 6000, 8000)

    val trails = listOf(Trail(0, "None", 0), Trail(1, "Stardust", 1500), Trail(2, "Marigold", 2500), Trail(3, "Bubbles", 3500), Trail(4, "Sparks", 4500), Trail(5, "Confetti", 6000))

    const val SURPRISE_PARCEL_PRICE = 1500

    /** Second Wind: 1, then 2, then 4 gems; at most 3 per run. */
    fun reviveCost(revivesSoFar: Int) = when (revivesSoFar) { 0 -> 1; 1 -> 2; else -> 4 }
    const val MAX_REVIVES = 3

    fun upgradeSeconds(key: String, level: Int): Float {
        val u = upgrades.first { it.key == key }
        return u.base + (u.max - u.base) * level / MAX_UPGRADE
    }
}
