package com.ngstudio.cometcouriers

import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.RunReport
import com.ngstudio.cometcouriers.data.SaveData
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** docs/MASTER_PLAN_V2.md wave B: Delivery Contracts and Zen rewards. */
class WaveBTest {
    private fun rep(coins: Int = 100, score: Int = 5000, mode: String = "endless", ok: Boolean = false) =
        RunReport(1200, score, coins, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, mode = mode, contractOk = ok)

    @Test fun contractPaysCoinsAndMaterials() {
        val s0 = SaveData()
        val c = Progress.contractFor(s0)
        val (s, r) = Progress.applyRun(s0, rep(ok = true), 10, contract = c)
        assertEquals(s0.coins + 100 + c.coins, s.coins)
        assertEquals(c.amount, s.materials[c.material])
        assertEquals(c, r.contract)
    }

    @Test fun missedContractPaysNothingExtra() {
        val s0 = SaveData()
        val (s, r) = Progress.applyRun(s0, rep(ok = false), 10, contract = Progress.contractFor(s0))
        assertEquals(s0.coins + 100, s.coins)
        assertTrue(s.materials.isEmpty())
        assertNull(r.contract)
    }

    @Test fun contractsRotateEveryRun() {
        val a = Progress.contractFor(SaveData(runs = 0))
        val b = Progress.contractFor(SaveData(runs = 1))
        assertNotEquals(a.kind, b.kind)
    }

    @Test fun zenPaysAQuarterAndNoBest() {
        val s0 = SaveData(bestScore = 100)
        val (s, r) = Progress.applyRun(s0, rep(coins = 400, score = 99999, mode = "zen"), 10)
        assertEquals(s0.coins + 100, s.coins)
        assertEquals(100, s.bestScore)
        assertFalse(r.newBest)
    }

    @Test fun materialsSurviveSaveRoundTrip() {
        val s = SaveData(materials = mapOf("brick" to 4, "paint" to 2), stalls = mapOf("0:1" to 2))
        val back = SaveData.fromJson(s.toJson())
        assertEquals(s.materials, back.materials)
        assertEquals(s.stalls, back.stalls)
    }
}
