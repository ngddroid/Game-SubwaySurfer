package com.ngstudio.cometcouriers.ui

import android.app.Activity
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.BuildConfig
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.screens.CrewScreen
import com.ngstudio.cometcouriers.ui.screens.HomeScreen
import com.ngstudio.cometcouriers.ui.screens.LegalScreen
import com.ngstudio.cometcouriers.ui.screens.OnboardingScreen
import com.ngstudio.cometcouriers.ui.screens.OverlayHost
import com.ngstudio.cometcouriers.ui.screens.QuestsScreen
import com.ngstudio.cometcouriers.ui.screens.ReportScreen
import com.ngstudio.cometcouriers.ui.screens.RunScreen
import com.ngstudio.cometcouriers.ui.screens.SettingsScreen
import com.ngstudio.cometcouriers.ui.screens.ShopScreen
import com.ngstudio.cometcouriers.ui.screens.SplashScreen
import com.ngstudio.cometcouriers.ui.screens.WorldsScreen
import com.ngstudio.cometcouriers.ui.theme.GameTheme
import com.ngstudio.cometcouriers.ui.theme.body

/** The whole app UI, drawn over Godot's 3D view (docs/MASTER_GAME_PLAN.md §8). */
@Composable
fun AppRoot() {
    val state = remember { AppState() }
    val save by GameRepo.state.collectAsState()
    val activity = LocalContext.current as? Activity
    GameTheme(save.theme) {
        LaunchedEffect(Unit) { GameLink.events.collect { state.onGameEvent(it) } }
        BackHandler { if (!state.back()) activity?.moveTaskToBack(true) }
        Box(Modifier.fillMaxSize()) {
            AnimatedContent(
                targetState = state.screen,
                transitionSpec = { fadeIn(tween(220)) togetherWith fadeOut(tween(180)) },
                label = "screen",
            ) { s ->
                when (s) {
                    Screen.Splash -> SplashScreen(state)
                    Screen.Onboarding -> OnboardingScreen(state)
                    Screen.Home -> HomeScreen(state, save)
                    Screen.Shop -> ShopScreen(state, save)
                    Screen.Crew -> CrewScreen(state, save)
                    Screen.Worlds -> WorldsScreen(state, save)
                    Screen.Quests -> QuestsScreen(state, save)
                    Screen.Settings -> SettingsScreen(state, save)
                    Screen.Legal -> LegalScreen(state)
                    Screen.Rebuild -> com.ngstudio.cometcouriers.ui.screens.RebuildScreen(state, save)
                    Screen.Run -> RunScreen(state, save)
                    Screen.Report -> ReportScreen(state, save)
                }
            }
            OverlayHost(state, save)
            if (BuildConfig.DEBUG_TOOLS) {
                val fps by GameLink.fps.collectAsState()
                Text("%.0f fps".format(fps), style = body(10.sp, color = Color(0xAAFFFFFF)), modifier = Modifier.align(Alignment.BottomStart).padding(4.dp))
            }
        }
    }
}
