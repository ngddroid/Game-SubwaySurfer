package com.ngstudio.cometcouriers.ads

import com.ngstudio.cometcouriers.BuildConfig
import com.ngstudio.cometcouriers.data.SaveData

/**
 * The single seam for rewarded ads, built around the Fair-Ads Contract (docs/MASTER_PLAN_V2.md N13):
 * - never an interstitial: no ad at launch, mid-run, on a crash or after a run unless the player taps a reward;
 * - rewarded ads are optional and capped at [DAILY_CAP] a day, with the count shown next to every ad button;
 * - if an ad fails to load, fails while playing or the app is closed, the reward is paid anyway ([grantOnFailure]);
 * - Family Mode turns ad buttons off entirely.
 * Debug builds play a 3-second mock ad (ui/screens/Overlays.kt). Release builds show no ad UI until a real provider
 * (Families-certified, with consent) is added here; everything that would need an ad has a coin/gem path instead.
 */
object Ads {
    const val DAILY_CAP = 8

    /** Debug switch: make the next mock ads fail, to check that rewards are still paid. */
    var simulateFailure = false

    const val grantOnFailure = true

    val provider: Boolean get() = BuildConfig.DEBUG_AD_UNLOCK

    /** Whether ad buttons are offered at all for this save. */
    fun offered(s: SaveData): Boolean = provider && !s.settings.familyOn

    /** Ads watched today (resets each day). */
    fun watchedToday(s: SaveData, day: Long): Int = if (s.adDay == day) s.adCount else 0

    fun left(s: SaveData, day: Long): Int = (DAILY_CAP - watchedToday(s, day)).coerceAtLeast(0)

    fun canWatch(s: SaveData, day: Long): Boolean = offered(s) && left(s, day) > 0

    /** The save after one more rewarded ad today. */
    fun record(s: SaveData, day: Long): SaveData = s.copy(adDay = day, adCount = watchedToday(s, day) + 1)

    /** Kept for screens that only need to know whether ad UI exists in this build. */
    val available: Boolean get() = provider
}
