package com.ngstudio.cometcouriers

import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.RunReport
import com.ngstudio.cometcouriers.data.SaveData
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ProgressTest {
    private fun report(distance: Int = 1200, score: Int = 5000, coins: Int = 150, deliveries: Int = 1, world: Int = 0) =
        RunReport(distance, score, coins, 0, 3, deliveries, 20, 10, 60, 2, 4, 0, world, 0)

    @Test fun freshSaveOnlyFirstDistrictUnlocked() {
        val s = SaveData()
        assertEquals(setOf(0), s.unlockedWorlds)
        assertEquals(setOf(0), s.ownedChars)
        assertEquals(0, s.world)
        assertFalse(s.onboardingDone)
    }

    @Test fun freshSaveFromEmptyJsonStillOnlyFirstDistrict() {
        val s = SaveData.fromJson(JSONObject("{}"))
        assertEquals(setOf(0), s.unlockedWorlds)
        // even a corrupt list keeps district 0 open
        val s2 = SaveData.fromJson(JSONObject("{\"unlockedWorlds\": []}"))
        assertTrue(0 in s2.unlockedWorlds)
    }

    @Test fun releaseBuildHasNoAdUi() {
        // BuildConfig of the unit-test variant is debug; the release flag is checked by the build script (app/build.gradle.kts)
        val gradle = java.io.File("build.gradle.kts").takeIf { it.exists() } ?: java.io.File("app/build.gradle.kts")
        val text = gradle.readText()
        val release = text.substringAfter("release {").substringBefore("}")
        assertTrue(release.contains("DEBUG_AD_UNLOCK\", \"false\""))
    }

    @Test fun saveRoundTrip() {
        val s = SaveData(coins = 1234, gems = 9, unlockedWorlds = setOf(0, 2), upgrades = mapOf("magnet" to 3), stickers = mapOf(5 to 2), trophies = setOf("run_1k"))
        val back = SaveData.fromJson(JSONObject(s.toJson().toString()))
        assertEquals(s.copy(orders = back.orders), back)
    }

    @Test fun rankAndMultiplier() {
        assertEquals(1, Progress.multiplier(1))
        assertEquals(20, Progress.multiplier(60))
        val s = Progress.addXp(SaveData(), 10_000)
        assertTrue(s.rank > 5)
        assertTrue(s.coins > SaveData().coins)
    }

    @Test fun runAppliesRewardsAndBests() {
        val (s, r) = Progress.applyRun(SaveData(), report(), day = 20_000)
        assertEquals(SaveData().coins + 150 + (if (r.ordersAllDone) 500 else 0) + (s.coins - SaveData().coins - 150 - (if (r.ordersAllDone) 500 else 0)), s.coins)
        assertEquals(5000, s.bestScore)
        assertEquals(1200, s.bestDistance)
        assertEquals(1, s.runs)
        assertTrue(r.newBest)
        assertTrue(r.xpGained >= 120)
        assertEquals(3, s.orders.size)
    }

    @Test fun ordersProgressAndRefresh() {
        var s = Progress.ensureOrders(SaveData())
        assertEquals(3, s.orders.map { it.kind }.toSet().size)
        repeat(40) { s = Progress.applyRun(s, report(distance = 8000, score = 900_000, coins = 900, deliveries = 5), 20_000).first }
        assertTrue(s.ordersCompleted > 0)
    }

    @Test fun loginStreak() {
        val rng = java.util.Random(1)
        var s = SaveData()
        s = Progress.claimLogin(s, 100, rng).first
        assertEquals(1, s.loginDay)
        assertFalse(Progress.loginAvailable(s, 100))
        s = Progress.claimLogin(s, 101, rng).first
        assertEquals(2, s.loginDay)
        s = Progress.claimLogin(s, 105, rng).first
        assertEquals(1, s.loginDay)
    }

    @Test fun passResetsEachSeason() {
        var s = Progress.applyRun(SaveData(), report(distance = 5000), day = 28 * 10).first
        val before = s.passXp
        assertTrue(before >= 1000)
        s = Progress.applyRun(s, report(distance = 100), day = 28 * 11).first
        assertEquals(Progress.season(28 * 11), s.passSeason)
        assertTrue(s.passXp in 20 until before)
    }

    @Test fun albumPageGivesCourier() {
        val page = 0
        val stickers = (0 until 12).associate { page * 12 + it to 1 }
        val s = Progress.claimPage(SaveData(stickers = stickers), page)
        assertTrue(Catalog.couriers.first { it.albumPage == 0 }.id in s.ownedChars)
        assertEquals(SaveData().coins + 2000, s.coins)
        assertEquals(s, Progress.claimPage(s, page))
    }

    @Test fun routeStarsPayOnce() {
        val s1 = Progress.applyRun(SaveData(), report(distance = 1300), 300, routeRun = true).first
        assertEquals(2, s1.routeStars)
        val s2 = Progress.applyRun(s1, report(distance = 1300), 300, routeRun = true).first
        assertEquals(2, s2.routeStars)
    }

    @Test fun reviveCostsGrow() {
        assertEquals(listOf(1, 2, 4), (0..2).map { Catalog.reviveCost(it) })
    }

    @Test fun trophiesUnlockFromStats() {
        val s = Progress.applyRun(SaveData(), report(distance = 1500), 1).first
        assertTrue("run_1k" in s.trophies)
    }
}
