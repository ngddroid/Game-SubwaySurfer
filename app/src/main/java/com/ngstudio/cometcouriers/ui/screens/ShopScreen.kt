package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Overlay
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.CurrencyChip
import com.ngstudio.cometcouriers.ui.kit.GameButton
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.GameProgress
import com.ngstudio.cometcouriers.ui.kit.GameTabs
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.Panel
import com.ngstudio.cometcouriers.ui.kit.PatternBackground
import com.ngstudio.cometcouriers.ui.kit.fmt
import com.ngstudio.cometcouriers.ui.kit.lighter
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.Themes
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display

/** Full-screen page frame: title bar with back, wallet, scrollable content, bottom bar. */
@Composable
fun PageScaffold(state: AppState, s: SaveData, title: String, current: Screen?, content: @Composable ColumnScope.() -> Unit) {
    PatternBackground {
        Column(Modifier.fillMaxSize()) {
            Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(44.dp).background(LocalPalette.current.secondary, CircleShape).border(2.dp, Color(0x55FFFFFF), CircleShape)
                    .clickable { uiFeedback("ui_back"); state.back() }, contentAlignment = Alignment.Center) { GameIcon(GameIconKind.Back, Modifier.size(20.dp)) }
                Spacer(Modifier.width(10.dp))
                OutlinedText(title, display(if (title.length > 10) 21.sp else 26.sp), width = 7f)
                Spacer(Modifier.weight(1f))
                CurrencyChip(GameIconKind.Coin, s.coins)
                Spacer(Modifier.width(6.dp))
                CurrencyChip(GameIconKind.Gem, s.gems)
            }
            Column(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp), content = content)
            if (current != null) BottomBar(state, current)
        }
    }
}

/** A shop card: icon + name + description on top, then extra content and the price/action button. */
@Composable
fun ItemCard(icon: GameIconKind, title: String, desc: String, modifier: Modifier = Modifier, badge: String? = null, extra: @Composable ColumnScope.() -> Unit = {}, action: @Composable () -> Unit) {
    Panel(modifier.fillMaxWidth().padding(vertical = 6.dp), padding = 12.dp) {
        Row(verticalAlignment = Alignment.Top) {
            Box(Modifier.size(58.dp).background(Brush.radialGradient(listOf(Color(0x55FFFFFF), Color(0x22000000))), RoundedCornerShape(16.dp)), contentAlignment = Alignment.Center) {
                GameIcon(icon, Modifier.size(40.dp))
            }
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedText(title, display(18.sp), width = 5f, align = androidx.compose.ui.text.style.TextAlign.Start, modifier = Modifier.weight(1f, fill = false))
                    if (badge != null) {
                        Spacer(Modifier.width(6.dp))
                        Text(badge, style = body(11.sp, color = Color(0xFF14143A)), maxLines = 1, softWrap = false,
                            modifier = Modifier.background(LocalPalette.current.accent, RoundedCornerShape(8.dp)).padding(horizontal = 6.dp, vertical = 1.dp))
                    }
                }
                Text(desc, style = body(13.sp, color = Color(0xFFD6D9F5)))
            }
        }
        Row(Modifier.fillMaxWidth().padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) { extra() }
            Spacer(Modifier.width(8.dp))
            Box(Modifier.width(132.dp)) { action() }
        }
    }
}

@Composable
fun PriceButton(coins: Int = 0, gems: Int = 0, label: String? = null, enabled: Boolean = true, onClick: () -> Unit) {
    val p = LocalPalette.current
    GameButton(label ?: fmt(if (gems > 0) gems else coins), onClick, Modifier.fillMaxWidth(), color = if (label != null) p.secondary else p.success, edge = if (label != null) p.secondaryEdge else Color(0xFF15803D),
        enabled = enabled, height = 44.dp, fontSize = 18, sound = "ui_tap",
        leading = if (label == null) ({ GameIcon(if (gems > 0) GameIconKind.Gem else GameIconKind.Coin, Modifier.size(22.dp)) }) else null)
}

@Composable
fun ShopScreen(state: AppState, s: SaveData) {
    PageScaffold(state, s, "Shop", Screen.Shop) {
        GameTabs(listOf("Daily", "Boosts", "Upgrades", "Crates", "Style"), state.shopTab, { state.shopTab = it }, Modifier.fillMaxWidth())
        Spacer(Modifier.height(8.dp))
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            when (state.shopTab) {
                0 -> ShopDaily(state, s)
                1 -> ShopBoosts(state, s)
                2 -> ShopUpgrades(state, s)
                3 -> ShopScooters(state, s)
                else -> ShopStyle(state, s)
            }
            Spacer(Modifier.height(16.dp))
        }
    }
}

@Composable
private fun ShopDaily(state: AppState, s: SaveData) {
    val day = state.today()
    ItemCard(GameIconKind.Gift, "Daily Gift", "A free gift every day. Come back tomorrow for more!", badge = if (Progress.loginAvailable(s, day)) "READY" else null) {
        PriceButton(label = if (Progress.loginAvailable(s, day)) "OPEN" else "DONE", enabled = Progress.loginAvailable(s, day)) { state.push(Overlay.DailyLogin) }
    }
    ItemCard(GameIconKind.Wheel, "Lucky Spin", "One free spin every day: coins, gems, stickers and more.", badge = if (Progress.spinAvailable(s, day)) "FREE" else null) {
        PriceButton(label = "SPIN") { state.push(Overlay.Spin) }
    }
    ItemCard(GameIconKind.Parcel, "Surprise Parcel", "Coins, gems, a sticker or a restock crate. What's inside?") {
        PriceButton(coins = Catalog.SURPRISE_PARCEL_PRICE) {
            state.spend(coins = Catalog.SURPRISE_PARCEL_PRICE) { it }
            openSurprise(state)
        }
    }
    ItemCard(GameIconKind.Sticker, "Sticker Album", "${s.stickers.count { it.value > 0 }} / ${Progress.PAGES * Progress.PER_PAGE} stickers. Fill a page to win a courier!") {
        PriceButton(label = "VIEW") { state.questsTab = 2; state.go(Screen.Quests) }
    }
}

fun openSurprise(state: AppState) {
    val rng = java.util.Random(System.nanoTime())
    val roll = rng.nextInt(100)
    val reward = when {
        roll < 45 -> Progress.Reward(coins = 800 + rng.nextInt(5) * 200)
        roll < 65 -> Progress.Reward(gems = 2 + rng.nextInt(3))
        roll < 85 -> Progress.Reward(sticker = true)
        else -> Progress.Reward(scooters = 2)
    }
    com.ngstudio.cometcouriers.data.GameRepo.update { Progress.grant(it, reward, rng).first }
    state.uiSound("reward")
    state.push(Overlay.Celebrate("Surprise!", "You got ${reward.label()}!"))
}

@Composable
private fun ShopBoosts(state: AppState, s: SaveData) {
    Catalog.boosts.forEach { b ->
        ItemCard(when (b.key) { "spark" -> GameIconKind.Star; "shield" -> GameIconKind.Shield; else -> GameIconKind.Dash }, b.name, b.desc,
            badge = "x${s.boosts[b.key] ?: 0}") {
            PriceButton(coins = b.price) { state.spend(coins = b.price) { it.copy(boosts = it.boosts + (b.key to (it.boosts[b.key] ?: 0) + 1)) } }
        }
    }
    Text("Choose boosts on the home screen before you run.", style = body(13.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.padding(8.dp))
}

@Composable
private fun ShopUpgrades(state: AppState, s: SaveData) {
    Catalog.upgrades.forEach { u ->
        val lv = s.upgrades[u.key] ?: 0
        val icon = when (u.key) { "magnet" -> GameIconKind.Magnet; "glider" -> GameIconKind.Glider; "dash" -> GameIconKind.Dash; "double" -> GameIconKind.Double; else -> GameIconKind.Time }
        ItemCard(icon, u.name, "${u.desc}. Lasts %.0f s".format(Catalog.upgradeSeconds(u.key, lv)) + if (lv < Catalog.MAX_UPGRADE) " → %.0f s".format(Catalog.upgradeSeconds(u.key, lv + 1)) else "",
            extra = {
                Row(Modifier.padding(top = 6.dp)) {
                    for (i in 0 until Catalog.MAX_UPGRADE) Box(Modifier.padding(end = 3.dp).size(width = 18.dp, height = 8.dp)
                        .background(if (i < lv) LocalPalette.current.accent else Color(0x44FFFFFF), RoundedCornerShape(4.dp)))
                }
            }) {
            if (lv >= Catalog.MAX_UPGRADE) PriceButton(label = "MAX", enabled = false) {}
            else PriceButton(coins = Catalog.upgradePrices[lv]) {
                state.spend(coins = Catalog.upgradePrices[lv]) { it.copy(upgrades = it.upgrades + (u.key to lv + 1)) }
            }
        }
    }
}

@Composable
private fun ShopScooters(state: AppState, s: SaveData) {
    ItemCard(GameIconKind.Scooter, "Restock Crate", "Double-tap during a run: +3 parcels on your head. More points, and 3+ parcels cushion a crash.", badge = "x${s.scooters}") {
        PriceButton(coins = Catalog.SCOOTER_PRICE) { state.spend(coins = Catalog.SCOOTER_PRICE) { it.copy(scooters = it.scooters + 1) } }
    }
    ItemCard(GameIconKind.Scooter, "Crate Pack x5", "Five charges for the price of four.", badge = "BEST") {
        PriceButton(coins = Catalog.SCOOTER_PRICE * 4) { state.spend(coins = Catalog.SCOOTER_PRICE * 4) { it.copy(scooters = it.scooters + 5) } }
    }
    ItemCard(GameIconKind.Shield, "Bubble Shield x3", "Start three runs protected.") {
        PriceButton(coins = 1500) { state.spend(coins = 1500) { it.copy(boosts = it.boosts + ("shield" to (it.boosts["shield"] ?: 0) + 3)) } }
    }
}

@Composable
private fun ShopStyle(state: AppState, s: SaveData) {
    OutlinedText("UI Themes", display(20.sp), width = 6f, modifier = Modifier.padding(vertical = 4.dp))
    Themes.all.forEachIndexed { i, pal ->
        val owned = i in s.ownedThemes
        val on = s.theme == i
        Panel(Modifier.fillMaxWidth().padding(vertical = 5.dp), padding = 12.dp) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Row(Modifier.width(90.dp).height(52.dp).background(Brush.verticalGradient(listOf(pal.bgTop, pal.bgBottom)), RoundedCornerShape(14.dp)).padding(8.dp),
                    horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    for (c in listOf(pal.primary, pal.secondary, pal.accent)) Box(Modifier.size(20.dp).background(c, CircleShape).border(2.dp, Color.White, CircleShape))
                }
                Spacer(Modifier.width(12.dp))
                OutlinedText(pal.name, display(18.sp), width = 5f, modifier = Modifier.weight(1f))
                Box(Modifier.width(112.dp)) {
                    when {
                        on -> PriceButton(label = "IN USE", enabled = false) {}
                        owned -> PriceButton(label = "USE") { com.ngstudio.cometcouriers.data.GameRepo.update { it.copy(theme = i) } }
                        else -> PriceButton(coins = Catalog.themePrices[i]) { state.spend(coins = Catalog.themePrices[i]) { it.copy(ownedThemes = it.ownedThemes + i, theme = i) } }
                    }
                }
            }
        }
    }
    Spacer(Modifier.height(10.dp))
    OutlinedText("Run Trails", display(20.sp), width = 6f, modifier = Modifier.padding(vertical = 4.dp))
    Catalog.trails.forEach { t ->
        val owned = t.id in s.ownedTrails
        ItemCard(GameIconKind.Trail, t.name, if (t.id == 0) "No trail" else "A sparkling trail behind your courier") {
            when {
                s.trail == t.id -> PriceButton(label = "IN USE", enabled = false) {}
                owned -> PriceButton(label = "USE") { com.ngstudio.cometcouriers.data.GameRepo.update { it.copy(trail = t.id) } }
                else -> PriceButton(coins = t.price) { state.spend(coins = t.price) { it.copy(ownedTrails = it.ownedTrails + t.id, trail = t.id) } }
            }
        }
    }
}
