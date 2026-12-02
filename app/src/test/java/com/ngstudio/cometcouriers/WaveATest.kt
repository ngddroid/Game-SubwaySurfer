package com.ngstudio.cometcouriers

import com.ngstudio.cometcouriers.ads.Ads
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.SaveCode
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.data.Settings
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** docs/MASTER_PLAN_V2.md wave A: transfer codes, Fair-Ads Contract, earn labels, Family Mode PIN. */
class WaveATest {
    private val rich = SaveData(coins = 12345, gems = 77, rank = 9, ownedChars = setOf(0, 3, 5), unlockedWorlds = setOf(0, 2), stats = mapOf("coins" to 9000L), runs = 30)

    @Test fun base64RoundTrip() {
        for (n in 0..40) {
            val b = ByteArray(n) { (it * 37 + n).toByte() }
            assertTrue(b.contentEquals(SaveCode.unb64(SaveCode.b64(b))))
        }
    }

    @Test fun transferCodeRoundTrip() {
        val code = SaveCode.encode(rich)
        assertTrue(code.startsWith("CC1."))
        val r = SaveCode.decode("  " + code.chunked(40).joinToString("\n") + " ")
        assertTrue(r is SaveCode.Result.Ok)
        val d = (r as SaveCode.Result.Ok).data
        assertEquals(rich.coins, d.coins)
        assertEquals(rich.ownedChars, d.ownedChars)
        assertEquals(rich.unlockedWorlds, d.unlockedWorlds)
        assertEquals(rich.rank, d.rank)
    }

    @Test fun tamperedCodeIsRejected() {
        val code = SaveCode.encode(rich)
        val i = code.indexOf('.') + 10
        val bad = code.substring(0, i) + (if (code[i] == 'A') 'B' else 'A') + code.substring(i + 1)
        assertTrue(SaveCode.decode(bad) is SaveCode.Result.Error)
        assertTrue(SaveCode.decode("hello") is SaveCode.Result.Error)
        assertTrue(SaveCode.decode(code.substring(0, code.length / 2)) is SaveCode.Result.Error)
    }

    @Test fun adsAreCappedPerDay() {
        var s = SaveData()
        val day = 500L
        repeat(Ads.DAILY_CAP) { s = Ads.record(s, day) }
        assertEquals(0, Ads.left(s, day))
        assertEquals(Ads.DAILY_CAP, Ads.left(s, day + 1))
        assertEquals(1, Ads.watchedToday(Ads.record(s, day + 1), day + 1))
    }

    @Test fun familyModeHidesAds() {
        val s = SaveData(settings = Settings(familyOn = true))
        assertFalse(Ads.offered(s))
        assertFalse(Ads.canWatch(s, 1))
    }

    @Test fun earnLabelsUseThePlayersAverage() {
        assertEquals(250, Progress.coinsPerRun(SaveData(runs = 1)))
        assertEquals(300, Progress.coinsPerRun(rich))
        assertEquals(0, Progress.runsToEarn(rich, 100))
        assertEquals(3, Progress.runsToEarn(SaveData(coins = 0, runs = 0), 700))
    }

    @Test fun pinIsHashed() {
        val h = SaveCode.pinHash("1234")
        assertEquals(h, SaveCode.pinHash("1234"))
        assertNotEquals(h, SaveCode.pinHash("1235"))
        assertFalse(h.contains("1234"))
    }
}
