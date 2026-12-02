package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.BuildConfig
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.data.Settings
import com.ngstudio.cometcouriers.fx.Haptics
import com.ngstudio.cometcouriers.godot.GameLink
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Overlay
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.GameSlider
import com.ngstudio.cometcouriers.ui.kit.GameToggle
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.Panel
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display
import org.json.JSONObject
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import androidx.compose.ui.platform.LocalContext
import com.ngstudio.cometcouriers.ads.Ads
import com.ngstudio.cometcouriers.data.SaveCode
import java.text.DateFormat
import java.util.Date

private fun setS(fn: (Settings) -> Settings) {
    GameRepo.update { it.copy(settings = fn(it.settings)) }
    GameRepo.applySettings()
}

@Composable
private fun Section(title: String, content: @Composable ColumnScope.() -> Unit) {
    OutlinedText(title, display(19.sp, LocalPalette.current.accent), width = 5f, modifier = Modifier.padding(top = 12.dp, bottom = 4.dp))
    Panel(Modifier.fillMaxWidth(), padding = 14.dp, content = content)
}

@Composable
private fun Line(icon: GameIconKind, label: String, trailing: @Composable () -> Unit) {
    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
        GameIcon(icon, Modifier.size(28.dp))
        Spacer(Modifier.width(10.dp))
        Text(label, style = body(15.sp, color = Color.White), modifier = Modifier.weight(1f))
        trailing()
    }
}

@Composable
private fun Choice(options: List<String>, selected: Int, onSelect: (Int) -> Unit) {
    Row(Modifier.background(Color(0x55000000), RoundedCornerShape(14.dp)).padding(3.dp)) {
        options.forEachIndexed { i, o ->
            Text(o, style = body(12.sp, color = Color.White), modifier = Modifier
                .background(if (i == selected) LocalPalette.current.secondary else Color.Transparent, RoundedCornerShape(11.dp))
                .clickable { uiFeedback("ui_toggle"); onSelect(i) }.padding(horizontal = 10.dp, vertical = 6.dp))
        }
    }
}

@Composable
private fun LinkRow(icon: GameIconKind, label: String, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp).background(Color(0x33000000), RoundedCornerShape(14.dp)).clickable { uiFeedback("ui_open"); onClick() }
        .padding(horizontal = 12.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        GameIcon(icon, Modifier.size(26.dp))
        Spacer(Modifier.width(10.dp))
        Text(label, style = body(15.sp, color = Color.White), modifier = Modifier.weight(1f))
        GameIcon(GameIconKind.Right, Modifier.size(16.dp))
    }
}

@Composable
fun SettingsScreen(state: AppState, s: SaveData) {
    val st = s.settings
    val ctx = LocalContext.current
    fun audio(music: Float, sfx: Float, own: Boolean) =
        GameLink.command("audio", JSONObject().put("music", if (own) 0f else music).put("sfx", sfx))
    PageScaffold(state, s, "Settings", null) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            Section("Sound") {
                Line(GameIconKind.Music, "Music") {}
                GameSlider(st.music, { v -> setS { it.copy(music = v) }; audio(v, st.sfx, st.ownMusic) }, Modifier.fillMaxWidth())
                Line(GameIconKind.Sound, "Sound effects") {}
                GameSlider(st.sfx, { v -> setS { it.copy(sfx = v) }; audio(st.music, v, st.ownMusic) }, Modifier.fillMaxWidth())
                Line(GameIconKind.Music, "Play my own music") { GameToggle(st.ownMusic) { on -> setS { it.copy(ownMusic = on) }; audio(st.music, st.sfx, on) } }
                Text("Game music turns off and effects stay on. Music from your other apps keeps playing.", style = body(12.sp, color = Color(0xFFD6D9F5)))
                Line(GameIconKind.Vibrate, "Vibration") { GameToggle(st.haptics) { on -> setS { it.copy(haptics = on) }; if (on) Haptics.play("medium") } }
                if (st.haptics) {
                    Text("Strength", style = body(13.sp, color = Color(0xFFD6D9F5)))
                    GameSlider((st.hapticStrength - 0.3f) / 0.7f, { v -> setS { it.copy(hapticStrength = 0.3f + v * 0.7f) }; Haptics.play("medium") }, Modifier.fillMaxWidth())
                }
            }
            Section("Graphics") {
                Line(GameIconKind.Graphics, "Quality") {
                    Choice(listOf("Auto", "Low", "Med", "High"), st.quality) { q ->
                        setS { it.copy(quality = q) }
                        GameLink.command("quality", JSONObject().put("q", GameRepo.qualityTier()))
                    }
                }
                Line(GameIconKind.Bolt, "Frame rate") {
                    Choice(listOf("30", "60"), if (st.fps >= 60) 1 else 0) { i ->
                        val f = if (i == 1) 60 else 30
                        setS { it.copy(fps = f) }
                        GameLink.command("fps", JSONObject().put("fps", f))
                    }
                }
                Text("Auto picks the best look your phone can run smoothly.", style = body(12.sp, color = Color(0xFFD6D9F5)))
                Line(GameIconKind.Star, "Festival decorations") { GameToggle(st.festivals) { on -> setS { it.copy(festivals = on) }; state.showStage() } }
                Text("Lamps, colours, flower carpets and kites on festival days. Decorations only — switch off any time.", style = body(12.sp, color = Color(0xFFD6D9F5)))
            }
            Section("Controls") {
                Line(GameIconKind.Hand, "Swipe sensitivity") {}
                GameSlider((st.sensitivity - 0.5f) / 1.5f, { v -> setS { it.copy(sensitivity = 0.5f + v * 1.5f) } }, Modifier.fillMaxWidth())
                Line(GameIconKind.Up, "Tap zones instead of swipes") { GameToggle(st.tapZones) { on -> setS { it.copy(tapZones = on) } } }
                Line(GameIconKind.Info, "Tutorial hints") { GameToggle(st.hints) { on -> setS { it.copy(hints = on) } } }
                Line(GameIconKind.Refresh, "Reduce camera shake") { GameToggle(st.reduceMotion) { on -> setS { it.copy(reduceMotion = on) } } }
            }
            Section("Fair play promise") {
                Promise("No ad ever interrupts a run, a crash or the results screen.")
                Promise("Ads are only ever optional rewards, at most ${Ads.DAILY_CAP} a day.")
                Promise("If an ad fails, you still get the reward.")
                Promise("Every courier and district can be earned by playing.")
                Promise("No paid random prizes, ever. The free daily spin is free.")
                Promise("Works offline. We collect no personal data.")
            }
            Section("Your progress") {
                val h = GameRepo.health()
                val whenText = if (h.lastSaved > 0) DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT).format(Date(h.lastSaved)) else "not yet"
                Line(GameIconKind.Check, "Saved on this phone") { Text(whenText, style = body(12.sp, color = Color(0xFF86EFAC))) }
                Line(GameIconKind.Shield, "Backup copy") { Text(if (h.backup) "Ready" else "After next save", style = body(12.sp, color = if (h.backup) Color(0xFF86EFAC) else Color(0xFFFFE6B8))) }
                Text("Moving to a new phone? Copy your transfer code here, then use Restore on the new phone. No account needed.",
                    style = body(12.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.padding(vertical = 4.dp))
                LinkRow(GameIconKind.Doc, "Copy transfer code") {
                    val code = SaveCode.encode(GameRepo.data)
                    (ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("Comet Couriers transfer code", code))
                    state.push(Overlay.Message("Code copied", "Your transfer code is on the clipboard. Paste it somewhere safe, or use Share."))
                }
                LinkRow(GameIconKind.Heart, "Share transfer code") {
                    val code = SaveCode.encode(GameRepo.data)
                    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, code)
                    ctx.startActivity(Intent.createChooser(send, "Save your transfer code"))
                }
                LinkRow(GameIconKind.Refresh, "Restore from a code") {
                    state.push(Overlay.TextInput("Restore progress", "Paste the transfer code from your other phone. Your progress here will be replaced.", "CC1.…", false, "RESTORE") { code ->
                        when (val r = SaveCode.decode(code)) {
                            is SaveCode.Result.Ok -> state.push(Overlay.Confirm("Replace progress?", "Rank ${r.data.rank}, ${r.data.coins} coins, ${r.data.ownedChars.size} couriers. This replaces what's on this phone.", "REPLACE") {
                                GameRepo.replace(r.data)
                                state.goHome()
                                state.push(Overlay.Celebrate("Welcome back!", "Your progress has moved to this phone."))
                            })
                            is SaveCode.Result.Error -> state.push(Overlay.Message("Couldn't restore", r.reason))
                        }
                    })
                }
            }
            Section("Family") {
                Line(GameIconKind.Heart, "Family Mode") {
                    GameToggle(st.familyOn) { on ->
                        if (on) {
                            state.push(Overlay.TextInput("Set a parent PIN", "Choose 4 digits. You'll need them to turn Family Mode off.", "• • • •", true, "TURN ON") { pin ->
                                setS { it.copy(familyOn = true, familyPin = SaveCode.pinHash(pin), sessionLimit = if (it.sessionLimit == 0) 30 else it.sessionLimit) }
                            })
                        } else {
                            state.push(Overlay.TextInput("Parent PIN", "Enter the 4-digit PIN to turn Family Mode off.", "• • • •", true, "TURN OFF") { pin ->
                                if (SaveCode.pinHash(pin) == GameRepo.data.settings.familyPin) setS { it.copy(familyOn = false) }
                                else state.push(Overlay.Message("Wrong PIN", "Family Mode stays on."))
                            })
                        }
                    }
                }
                Text("Turns off every ad button and reminds the player to take a break.", style = body(12.sp, color = Color(0xFFD6D9F5)))
                if (st.familyOn) {
                    Line(GameIconKind.Time, "Break reminder") {
                        val opts = listOf(0, 20, 30, 45, 60)
                        Choice(listOf("Off", "20m", "30m", "45m", "60m"), opts.indexOf(st.sessionLimit).coerceAtLeast(0)) { i -> setS { it.copy(sessionLimit = opts[i]) } }
                    }
                }
            }
            Section("About") {
                LinkRow(GameIconKind.Doc, "Terms of Service") { state.legalDoc = "terms"; state.go(Screen.Legal) }
                LinkRow(GameIconKind.Shield, "Privacy Policy") { state.legalDoc = "privacy"; state.go(Screen.Legal) }
                LinkRow(GameIconKind.Heart, "Credits & licences") { state.legalDoc = "credits"; state.go(Screen.Legal) }
                LinkRow(GameIconKind.Refresh, "Reset all progress") {
                    state.push(Overlay.Confirm("Reset progress?", "This deletes every coin, courier and district you unlocked. It cannot be undone.", "RESET") {
                        state.push(Overlay.Confirm("Are you sure?", "Last chance! Everything will be gone for good.", "YES, RESET") {
                            GameRepo.resetAll()
                            state.goHome()
                        })
                    })
                }
                Spacer(Modifier.height(6.dp))
                Text("Comet Couriers ${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})${if (BuildConfig.DEBUG) " · debug" else ""}",
                    style = body(12.sp, color = Color(0xFFB8BCE0)), modifier = Modifier.fillMaxWidth())
            }
            if (BuildConfig.DEBUG_TOOLS) Section("Debug tools") {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    PriceButtonSmall("+10K") { GameRepo.update { it.copy(coins = it.coins + 10000, gems = it.gems + 50) } }
                    PriceButtonSmall("AUTOPILOT") { GameLink.command("start", JSONObject().put("autopilot", true).put("mult", 2)); state.go(Screen.Run, false) }
                    PriceButtonSmall("ONBOARD") { GameRepo.update { it.copy(onboardingDone = false) }; state.go(Screen.Onboarding) }
                }
                Line(GameIconKind.Ad, "Simulate failed ads") { GameToggle(Ads.simulateFailure) { on -> Ads.simulateFailure = on } }
                Line(GameIconKind.Star, "Preview festival") {
                    val keys = listOf("") + com.ngstudio.cometcouriers.data.Festivals.all.map { it.key }
                    val cur = com.ngstudio.cometcouriers.data.Festivals.preview ?: ""
                    PriceButtonSmall(if (cur.isEmpty()) "OFF" else cur.uppercase()) {
                        val next = keys[(keys.indexOf(cur) + 1) % keys.size]
                        com.ngstudio.cometcouriers.data.Festivals.preview = next.ifEmpty { null }
                        state.showStage()
                        state.push(Overlay.Message("Festival preview", if (next.isEmpty()) "Back to the real calendar." else "Showing $next decorations on the stage."))
                    }
                }
            }
            Spacer(Modifier.height(20.dp))
        }
    }
}

@Composable
private fun Promise(text: String) {
    Row(Modifier.fillMaxWidth().padding(vertical = 3.dp), verticalAlignment = Alignment.Top) {
        GameIcon(GameIconKind.Check, Modifier.size(18.dp).padding(top = 2.dp))
        Spacer(Modifier.width(8.dp))
        Text(text, style = body(13.sp, color = Color.White))
    }
}

@Composable
private fun PriceButtonSmall(label: String, onClick: () -> Unit) {
    Text(label, style = body(12.sp, color = Color.White), modifier = Modifier.background(LocalPalette.current.secondary, RoundedCornerShape(12.dp))
        .clickable { uiFeedback(); onClick() }.padding(horizontal = 12.dp, vertical = 8.dp))
}
