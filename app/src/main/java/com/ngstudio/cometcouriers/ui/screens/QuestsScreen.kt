package com.ngstudio.cometcouriers.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.ngstudio.cometcouriers.ads.Ads
import com.ngstudio.cometcouriers.data.Catalog
import com.ngstudio.cometcouriers.data.GameRepo
import com.ngstudio.cometcouriers.data.Progress
import com.ngstudio.cometcouriers.data.SaveData
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.Overlay
import com.ngstudio.cometcouriers.ui.Screen
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.GameProgress
import com.ngstudio.cometcouriers.ui.kit.GameTabs
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.Panel
import com.ngstudio.cometcouriers.ui.kit.fmt
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.body
import com.ngstudio.cometcouriers.ui.theme.display

@Composable
fun QuestsScreen(state: AppState, s: SaveData) {
    PageScaffold(state, s, "Quests", Screen.Quests) {
        GameTabs(listOf("Orders", "Pass", "Album", "Trophies", "Rivals"), state.questsTab, { state.questsTab = it }, Modifier.fillMaxWidth())
        Spacer(Modifier.height(8.dp))
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            when (state.questsTab) {
                0 -> Orders(state, s)
                1 -> Pass(state, s)
                2 -> Album(state, s)
                3 -> Trophies(state, s)
                else -> Rivals(state, s)
            }
            Spacer(Modifier.height(16.dp))
        }
    }
}

@Composable
private fun Orders(state: AppState, s0: SaveData) {
    val s = Progress.ensureOrders(s0)
    if (s0.orders.size != 3) GameRepo.update { Progress.ensureOrders(it) }
    Text("Finish all three Delivery Orders for 500 coins and a big Rank boost. Rank raises your score multiplier (now x${Progress.multiplier(s.rank)}).",
        style = body(13.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.padding(bottom = 6.dp))
    s.orders.forEach { o ->
        ItemCard(if (o.done) GameIconKind.Check else GameIconKind.Parcel, Progress.orderText(o), if (o.done) "Done!" else "${fmt(o.progress)} / ${fmt(o.target)}",
            extra = { GameProgress(o.progress.toFloat() / o.target, Modifier.fillMaxWidth().padding(top = 6.dp), if (o.done) LocalPalette.current.success else LocalPalette.current.accent, 12.dp) }) {
            if (o.done) PriceButton(label = "DONE", enabled = false) {}
            else if (Ads.offered(state.data)) PriceButton(label = "SKIP (AD)") { state.watchAd("Skip order") { completeOrder(o.id) } }
            else PriceButton(gems = 3) { if (state.spend(gems = 3) { it }) completeOrder(o.id) }
        }
    }
}

private fun completeOrder(id: String) {
    GameRepo.update { s ->
        val orders = s.orders.map { if (it.id == id) it.copy(progress = it.target, done = true) else it }
        if (orders.all { it.done }) Progress.addXp(s.copy(orders = Progress.newOrders(s.rank, s.ordersCompleted + 1), ordersCompleted = s.ordersCompleted + 1, coins = s.coins + 500), 300)
        else s.copy(orders = orders)
    }
}

@Composable
private fun Pass(state: AppState, s: SaveData) {
    val day = state.today()
    val sameSeason = s.passSeason == Progress.season(day)
    val xp = if (sameSeason) s.passXp else 0
    val tier = Progress.passTier(xp)
    val daysLeft = 28 - (day % 28)
    Panel(Modifier.fillMaxWidth(), padding = 14.dp) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            GameIcon(GameIconKind.Pass, Modifier.size(44.dp))
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                OutlinedText("Courier Pass · Tier $tier / ${Progress.PASS_TIERS}", display(18.sp), width = 5f)
                Text("Season ends in $daysLeft days. Earn pass XP by running, finishing orders and the Daily Route.", style = body(12.sp, color = Color(0xFFD6D9F5)))
            }
        }
        GameProgress((xp % Progress.PASS_XP_PER_TIER).toFloat() / Progress.PASS_XP_PER_TIER, Modifier.fillMaxWidth().padding(top = 8.dp))
    }
    for (t in 1..Progress.PASS_TIERS) {
        val r = Progress.passReward(t)
        val reached = tier >= t
        val claimed = sameSeason && t in s.passClaimed
        Row(Modifier.fillMaxWidth().padding(vertical = 4.dp).background(if (reached) Color(0x332FB5B5) else Color(0x22000000), RoundedCornerShape(16.dp))
            .border(2.dp, if (reached && !claimed) LocalPalette.current.accent else Color(0x22FFFFFF), RoundedCornerShape(16.dp)).padding(8.dp),
            verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).background(if (reached) LocalPalette.current.accent else Color(0x44FFFFFF), CircleShape), contentAlignment = Alignment.Center) {
                Text("$t", style = display(18.sp, Color(0xFF14143A)))
            }
            Spacer(Modifier.width(10.dp))
            GameIcon(when { r.outfit != null -> GameIconKind.Crew; r.theme >= 0 -> GameIconKind.Palette; r.trail >= 0 -> GameIconKind.Trail; r.sticker -> GameIconKind.Sticker; r.gems > 0 -> GameIconKind.Gem; r.scooters > 0 -> GameIconKind.Scooter; else -> GameIconKind.Coin }, Modifier.size(30.dp))
            Spacer(Modifier.width(8.dp))
            Text(r.label(), style = body(15.sp, color = Color.White), modifier = Modifier.weight(1f))
            Box(Modifier.width(104.dp)) {
                when {
                    claimed -> PriceButton(label = "CLAIMED", enabled = false) {}
                    reached -> PriceButton(label = "CLAIM") {
                        GameRepo.update { d -> Progress.grant(d.copy(passClaimed = d.passClaimed + t), r, java.util.Random(t * 13L)).first }
                        state.uiSound("reward")
                    }
                    else -> Box(Modifier.fillMaxWidth().height(44.dp), contentAlignment = Alignment.Center) { GameIcon(GameIconKind.Lock, Modifier.size(22.dp)) }
                }
            }
        }
    }
}

@Composable
private fun Album(state: AppState, s: SaveData) {
    Text("Find stickers in Surprise Parcels, the Pass, the Lucky Spin and deliveries. Complete a page for 2,000 coins and a courier!",
        style = body(13.sp, color = Color(0xFFD6D9F5)), modifier = Modifier.padding(bottom = 6.dp))
    for (page in 0 until Progress.PAGES) {
        val have = (0 until Progress.PER_PAGE).count { (s.stickers[page * Progress.PER_PAGE + it] ?: 0) > 0 }
        val courier = Catalog.couriers.firstOrNull { it.albumPage == page }
        Panel(Modifier.fillMaxWidth().padding(vertical = 6.dp), padding = 12.dp) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedText("Page ${page + 1}: ${Catalog.districts[page].name}", display(17.sp), width = 5f, modifier = Modifier.weight(1f))
                Text("$have/12", style = body(14.sp, color = LocalPalette.current.accent))
            }
            Spacer(Modifier.height(6.dp))
            for (row in 0 until 2) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    for (col in 0 until 6) {
                        val id = page * Progress.PER_PAGE + row * 6 + col
                        val n = s.stickers[id] ?: 0
                        Box(Modifier.padding(2.dp).size(44.dp).background(if (n > 0) districtSky[page].third else Color(0x33000000), RoundedCornerShape(10.dp))
                            .border(2.dp, if (n > 0) Color.White else Color(0x33FFFFFF), RoundedCornerShape(10.dp)), contentAlignment = Alignment.Center) {
                            if (n > 0) GameIcon(listOf(GameIconKind.Star, GameIconKind.Heart, GameIconKind.Parcel, GameIconKind.Bolt, GameIconKind.Trophy, GameIconKind.Gem)[(id * 7) % 6], Modifier.size(28.dp))
                            else Text("?", style = display(18.sp, Color(0x66FFFFFF)))
                        }
                    }
                }
            }
            val complete = Progress.pageComplete(s, page)
            val claimed = page in s.pagesClaimed
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = 6.dp)) {
                Text("Reward: 2,000 coins" + (courier?.let { " + ${it.name}" } ?: ""), style = body(12.sp, color = Color(0xFFFFE6B8)), modifier = Modifier.weight(1f))
                Box(Modifier.width(104.dp)) {
                    PriceButton(label = if (claimed) "CLAIMED" else "CLAIM", enabled = complete && !claimed) {
                        GameRepo.update { Progress.claimPage(it, page) }
                        state.uiSound("unlock")
                        state.push(Overlay.Celebrate("Page complete!", "2,000 coins" + (courier?.let { " and ${it.name} joined your crew!" } ?: "!")))
                    }
                }
            }
        }
    }
}

@Composable
private fun Trophies(state: AppState, s: SaveData) {
    Progress.trophyList.forEach { t ->
        val got = t.id in s.trophies
        val claimed = t.id in s.trophiesClaimed
        val v = Progress.statValue(s, t.stat).coerceAtMost(t.target)
        ItemCard(GameIconKind.Trophy, t.name, if (got) "Unlocked!" else "${fmt(v.toInt())} / ${fmt(t.target.toInt())}",
            extra = { if (!got) GameProgress(v.toFloat() / t.target, Modifier.fillMaxWidth().padding(top = 6.dp), height = 10.dp) }) {
            when {
                claimed -> PriceButton(label = "CLAIMED", enabled = false) {}
                got -> PriceButton(label = "+${t.gems}") { GameRepo.update { it.copy(trophiesClaimed = it.trophiesClaimed + t.id, gems = it.gems + t.gems) }; state.uiSound("reward") }
                else -> PriceButton(label = "${t.gems} GEMS", enabled = false) {}
            }
        }
    }
}

@Composable
private fun Rivals(state: AppState, s: SaveData) {
    val week = state.today() / 7
    val rivals = Progress.rivals(week, s.bestScore)
    val best = if (s.rivalWeek == week) s.rivalBest else 0
    val board = (rivals + ("You" to maxOf(best, s.bestScore))).sortedByDescending { it.second }
    Text("This week's board: AI rival couriers, generated for your level. Beat their scores to climb!", style = body(13.sp, color = Color(0xFFD6D9F5)), textAlign = TextAlign.Start, modifier = Modifier.padding(bottom = 6.dp))
    board.forEachIndexed { i, (name, score) ->
        val me = name == "You"
        Row(Modifier.fillMaxWidth().padding(vertical = 3.dp).background(if (me) LocalPalette.current.primary.copy(alpha = 0.55f) else Color(0x33000000), RoundedCornerShape(14.dp))
            .padding(horizontal = 12.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedText("${i + 1}", display(18.sp, if (i < 3) LocalPalette.current.accent else Color.White), width = 5f, modifier = Modifier.width(30.dp))
            GameIcon(if (me) GameIconKind.Star else GameIconKind.Rival, Modifier.size(26.dp))
            Spacer(Modifier.width(8.dp))
            Text(if (me) "You" else "$name (AI)", style = body(15.sp, color = Color.White), modifier = Modifier.weight(1f))
            Text(fmt(score), style = display(17.sp))
        }
    }
}
