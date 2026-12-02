package com.ngstudio.cometcouriers.data

import android.app.ActivityManager
import android.content.Context
import com.ngstudio.cometcouriers.App

/** Picks a starting graphics tier from RAM and CPU (refined in game by the frame-rate watchdog). */
object Device {
    fun autoQuality(): Int {
        val am = App.instance.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        val gb = mi.totalMem / (1024.0 * 1024.0 * 1024.0)
        val cores = Runtime.getRuntime().availableProcessors()
        return when {
            gb >= 7.5 && cores >= 8 -> 3
            gb >= 3.5 -> 2
            else -> 1
        }
    }
}
