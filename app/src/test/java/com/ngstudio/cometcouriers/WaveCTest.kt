package com.ngstudio.cometcouriers

import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.Rebuild
import com.ngstudio.cometcouriers.data.RunReport
import com.ngstudio.cometcouriers.data.SaveData
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** docs/MASTER_PLAN_V2.md wave C: Bazaar Rebuild. */
class WaveCTest {
    @Test fun buildingCostsMaterialsAndRaisesLevel() {
        val s0 = SaveData(materials = mapOf("brick" to 5, "cloth" to 5, "paint" to 5))
        assertTrue(Rebuild.canBuild(s0, 0, 0))
        val (s1, full) = Rebuild.build(s0, 0, 0)
        assertFalse(full)
        assertEquals(1, Rebuild.level(s1, 0, 0))
        assertEquals(3, s1.materials["brick"])
        assertEquals(4, s1.materials["cloth"])
        assertEquals(1, Rebuild.bonusPct(s1, 0))
    }

    @Test fun cannotBuildWithoutMaterials() {
        val s0 = SaveData()
        assertFalse(Rebuild.canBuild(s0, 0, 0))
        assertEquals(s0, Rebuild.build(s0, 0, 0).first)
    }

    @Test fun fullDistrictPaysOnce() {
        var s = SaveData(materials = mapOf("brick" to 999, "cloth" to 999, "paint" to 999))
        var fulls = 0
        repeat(Rebuild.stalls.size) { st -> repeat(Rebuild.MAX_LEVEL) { val (o, f) = Rebuild.build(s, 2, st); s = o; if (f) fulls++ } }
        assertEquals(1, fulls)
        assertEquals(Rebuild.maxLevels(), Rebuild.levels(s, 2))
        assertEquals(SaveData().gems + Rebuild.FULL_REWARD_GEMS, s.gems)
        assertFalse(Rebuild.canBuild(s, 2, 0))
    }

    @Test fun deliveriesPayMaterialsAndStallsPayCoins() {
        val s0 = SaveData(stalls = mapOf("0:0" to 3, "0:1" to 2))
        val r = RunReport(1000, 100, 200, 0, 0, 9, 0, 0, 0, 0, 2, 0, 0, 0)
        val s = Progress.applyRun(s0, r, 5).first
        val base = Progress.applyRun(SaveData(), r, 5).first
        assertEquals(base.coins + 200 * 5 / 100, s.coins)
        // v3: one material per three Doorstep Drops
        assertEquals(3, Rebuild.MATERIALS.sumOf { s.materials[it] ?: 0 })
    }

    @Test fun dropMaterialsCarryAcrossRuns() {
        var s = SaveData()
        s = Rebuild.fromDeliveries(s, 2).let { it.copy(stats = it.stats + ("deliveries" to 2L)) }
        assertEquals(0, Rebuild.MATERIALS.sumOf { s.materials[it] ?: 0 })
        s = Rebuild.fromDeliveries(s, 1)
        assertEquals(1, Rebuild.MATERIALS.sumOf { s.materials[it] ?: 0 })
    }
}

/** Route codes for ghost races (N20). */
class RouteCodeTest {
    @Test fun routeCodeRoundTrip() {
        val g = org.json.JSONObject().put("world", 2).put("name", "Zia").put("score", 4321).put("d", 900)
            .put("cfg", org.json.JSONObject().put("seed", 777).put("mult", 3))
            .put("log", org.json.JSONArray(listOf(17, 42, 1003, 2049)))
        val code = com.ngstudio.cometcouriers.data.SaveCode.encodeRoute(g)
        assertTrue(code.startsWith("CCR2."))
        val back = com.ngstudio.cometcouriers.data.SaveCode.decodeRoute("Beat me! $code")
        assertEquals(777, back!!.getJSONObject("cfg").getInt("seed"))
        assertEquals(4, back.getJSONArray("log").length())
        assertEquals(null, com.ngstudio.cometcouriers.data.SaveCode.decodeRoute(code.dropLast(3) + "AAA"))
    }

    @Test fun ghostsSurviveSaveRoundTrip() {
        val s = SaveData(ghosts = mapOf(1 to "{\"score\":5}"))
        assertEquals(s.ghosts, SaveData.fromJson(s.toJson()).ghosts)
    }
}
