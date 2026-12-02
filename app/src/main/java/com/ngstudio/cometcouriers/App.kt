package com.ngstudio.cometcouriers

import android.app.Application
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.fx.Haptics

class App : Application() {
    override fun onCreate() {
        super.onCreate()
        instance = this
        Haptics.init(this)
        GameRepo.init(this)
    }

    companion object {
        lateinit var instance: App
            private set
    }
}
