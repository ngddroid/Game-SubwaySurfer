# Comet Couriers: Market Research (Endless Runners on Google Play)

Prepared 2026-12-01 for Comet Couriers (`com.ngstudio.cometcouriers`), an original 3-lane runner themed "Monsoon Market" (six Indian bazaar districts in the rain).
This report covers market facts, what players expect, and what they say they want. It contains no content, art or text from any competitor game. Each feature idea is new design work, linked to a finding below.

---

## 1. Method and sources

**Date checked:** all Play Store figures below were fetched on **2026-12-01** from the India storefront (`gl=IN`, English UI). Prices are in INR including GST, as Play shows them.

**What was collected**

| Data | How | Size |
|---|---|---|
| Play listing metrics (installs band, rating, rating count, last update, IAP price range, IARC rating, Data safety, "Events & offers", tags) | Downloaded each public listing page `https://play.google.com/store/apps/details?id=<package>` and parsed the visible text and embedded page data | 29 packages checked: 28 live, 1 delisted (Minion Rush) plus 4 guessed package IDs that 404'd |
| Google Play reviews | Public review feed (the same data the listing's "See all reviews" dialog loads). For each app: newest 150 reviews per star level (1, 2, 4, 5 stars), plus "most relevant" reviews dated on or after 2025-12-01 that were not already in the sample | **4,384 unique reviews** across 6 apps (top 5 plus Subway Surfers City) |
| App Store (iOS) reviews, cross-check | Apple public customer-reviews RSS (US), 150 most recent per app | 600 reviews across 4 apps |
| Market, live-ops and policy facts | Trade press (PocketGamer.biz, Mobilegamer.biz, Gamigion, Deconstructor of Fun), Sensor Tower press releases, developer blogs (Outfit7, SYBO via press), the Google Play Policy Center and the Android Developers Blog | About 30 pages; linked inline |

**How reviews were analysed (honest sample sizes)**
- **Keyword-assisted coding of every review in the sample:** 4,384 Play reviews. Each review was matched against about 13 complaint themes and 10 praise themes using regular-expression patterns. Most low-star reviews are too short to classify ("bad game", ratings left by mistake). In the top-5 sample, only **586 of 1,682** 1-2 star reviews and **1,032 of 2,102** 4-5 star reviews matched any theme.
- **Manual reading:** I read about **430 reviews** myself, in a seeded random sample of substantive ones (60 characters or more): Subway Surfers 115, Temple Run 2 70, Subway Princess Runner 55, Talking Tom Gold Run 53, Sonic Dash 58, Subway Surfers City 37, iOS low-star 42. These were read through their first 150-230 characters. I used them to check the keyword themes, find themes the keywords missed (gambling-like wheels, forced updates, cultural fit, "own music") and write paraphrases.
- **Reddit:** not reachable from this research environment (the search tool blocks reddit.com). No Reddit data is included; treat this as a gap.
- **Paid market-intelligence dashboards** (AppMagic, Sensor Tower, data.ai) were not used directly. Their figures appear only where trade press quoted them, and each is linked.

**Caveats**
- Ratings and rating counts on Play are global for a listing. Review text comes from the English-language feed, which still contains Hindi, Telugu, Urdu, Persian and Portuguese reviews.
- "Page-data install estimate" is a finer-grained install number embedded in each listing page's data. Play does **not** display it, and Google does not document what it means. Treat it as indicative only, and use the public band for anything formal.
- For high-volume apps the newest 150 reviews per star cover only days to weeks (Subway Surfers 5-star: 29-30 Nov 2026). For low-volume star levels they reach back up to about 18 months. The theme counts therefore weight recent sentiment, and that weighting differs by app.
- If a figure could not be verified, it is marked **unverified**.

---

## 2. Competitor table

### 2a. Listing metrics (Google Play India, checked 2026-12-01)

Source for every row: `https://play.google.com/store/apps/details?id=<package>&hl=en_IN`, fetched 2026-12-01. "Ratings" is the total number of star ratings.

| # | Game (store title) | Package | Developer | Installs (public band) | Page-data install estimate | Rating (ratings) | Last update | IAP price range | IARC (India) |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Subway Surfers | `com.kiloo.subwaysurf` | SYBO Games | 1B+ | ~2.97B | 4.41 (41.34M) | 26 Nov 2026 | ₹10 – ₹7,900 | 7+ (Mild Violence, In-Game Purchases) |
| 2 | Subway Surfers City | `com.sybogames.subway.surfers.game` | SYBO Games | 10M+ | ~45.8M | 4.37 (326.5K) | 20 Nov 2026 | ₹10 – ₹11,300 | **16+** (In-Game Purchases, Includes Random Items) |
| 3 | Temple Run 2 | `com.imangi.templerun2` | Imangi Studios | 1B+ | ~1.25B | 4.03 (8.80M) | 10 Nov 2026 | ₹35 – ₹4,200 | 3+ |
| 4 | Subway Princess Runner | `com.rioo.runnersubway` | Ivy | 500M+ | ~821M | 3.94 (1.97M) | 19 Nov 2026 | ₹30 – ₹9,400 | 3+ |
| 5 | Talking Tom Gold Run | `com.outfit7.talkingtomgoldrun` | Outfit7 Limited | 500M+ | ~779M | 4.31 (5.58M) | 25 Nov 2026 | ₹40 – ₹14,237 | **16+** (Includes Random Items) |
| 6 | Sonic Dash (store title now "Sonic Dash Run") | `com.sega.sonicdash` | SEGA | 500M+ | ~528M | 4.46 (5.51M) | 18 Nov 2026 | ₹99 – ₹9,900 | 3+ |
| 7 | Temple Run | `com.imangi.templerun` | Imangi Studios | 500M+ | ~971M | 3.90 (4.69M) | 12 Nov 2026 | ₹85 – ₹1,650 | 3+ |
| 8 | Zombie Tsunami | `net.mobigame.zombietsunami` | Mobigame SAS | 500M+ | ~581M | 4.43 (5.41M) | 27 Nov 2026 | ₹84 – ₹10,900 | **16+** (Includes Random Items) |
| 9 | Talking Tom Hero Dash | `com.outfit7.herodash` | Outfit7 Limited | 500M+ | ~562M | 4.26 (2.11M) | 6 Oct 2026 | ₹85 – ₹12,000 | 7+ |
| 10 | Going Balls | `com.pronetis.ironball2` | Supersonic Studios | 100M+ | ~453M | 4.21 (875K) | 29 Nov 2026 | ₹70 – ₹3,200 | 3+ |
| 11 | Jetpack Joyride | `com.halfbrick.jetpackjoyride` | Halfbrick Studios | 100M+ | ~293M | 4.36 (4.04M) | 19 Oct 2026 | ₹10 – ₹9,200 | 7+ |
| 12 | Count Masters: Stickman Games | `freeplay.crowdrun.com` | Freeplay Inc | 100M+ | ~284M | 4.35 (752K) | 10 Nov 2026 | ₹30 – ₹4,050 | 7+ |
| 13 | Sonic Forces: PvP Race | `com.sega.sprint` | SEGA | 100M+ | ~186M | 4.07 (920K) | 23 Nov 2026 | ₹4 – ₹4,200 | **16+** (Users Interact, Random Items) |
| 14 | Sonic Boom Dash (formerly Sonic Dash 2) | `com.sega.sonicboomandroid` | SEGA | 100M+ | ~179M | 4.18 (642K) | 23 Nov 2026 | ₹89 – ₹8,900 | **16+** (Random Items) |
| 15 | Rail Rush | `com.miniclip.railrush` | Miniclip.com | 100M+ | ~107M | 4.33 (896K) | 30 Sep 2026 | ₹140 – ₹5,364 | 7+ |
| 16 | CookieRun: OvenBreak | `com.devsisters.gb` | Devsisters | 10M+ | ~36.1M | 4.06 (932K) | 19 Nov 2026 | ₹30 – ₹6,800 | **16+** (Users Interact, Random Items) |
| 17 | Alto's Odyssey | `com.noodlecake.altosodyssey` | Noodlecake | 10M+ | ~30.2M | 4.60 (274K) | 21 Nov 2026 | ₹15 – ₹9,700 | 3+ |
| 18 | Little Singham Super Skater (Indian IP) | `com.zapak.singham.running.skate.board.run` | Zapak | 10M+ | ~20.2M | 3.42 (9,979) | 27 Nov 2026 | ₹9.99 – ₹149 | 12+ (Horror) |

**Also checked and live on 2026-12-01 (lower relevance):** Talking Tom Time Rush `com.outfit7.talkingtomtimerush` (50M+, 4.18, last update 3 Feb 2026); Blades of Brim `com.sybogames.brim` (10M+, 4.36); Super Mario Run `com.nintendo.zara` (100M+, 3.40); Alto's Adventure `com.noodlecake.altosadventure` (50M+, 4.41); Run Sausage Run! `com.crazylabs.sausage.run` (100M+, 3.88, last update 20 May 2026); Banana Kong 2 `com.FDGEntertainment.BananaKong2.gp` (10M+, 4.40); Jumanji: Epic Run `com.crazylabs.jumanji` (50M+, 3.76); Hugo Troll Race 2 `com.hugogames.projectarnold` (10M+, 4.11); Geometry Dash `com.robtopx.geometryjump` (paid, 10M+, 4.82); Sonic Runners Adventure `com.gameloft.android.ANMP.GloftICHM` (100K+, last update Jul 2025).

**Delisted:** Despicable Me: Minion Rush (`com.gameloft.android.ANMP.GloftDMHM`) returned HTTP 404 on 2026-12-01. Gameloft stopped downloads and IAP on 30 Oct 2026, and online services end on 29 Jan 2027 ([PocketGamer.biz, 29 Sep 2026](https://www.pocketgamer.biz/minion-rush-to-end-online-services-in-january-2027/)). It was replaced in the top-5 review set by Subway Princess Runner, the next largest by installs.

### 2b. Monetisation, live-ops and meta (top runners)

"PR" = player-reported in reviews I read, not confirmed by the developer.

| Game | Ads | IAP / pass / subscription | Live-ops cadence (evidence) | Meta systems | Unique hooks |
|---|---|---|---|---|---|
| Subway Surfers | Rewarded (revive, reward doubling, prizes; PR) plus full-screen interstitials on death and after runs (PR, many Sept-Nov 2026 reviews). Players who report an age below their country's legal age get a child-safe ad segment, and gambling, weapons and adult ads are blocked for all users ([RevenueCat, 1 Oct 2025](https://www.revenuecat.com/blog/growth/subway-surfers-mathias-gredal-norvig-sub-club-2025)) | IAP ₹10–₹7,900. Season pass plus "Season Hunt" (listing). "No ads" purchase exists (PR: "paid not to have them"). Subscription: unverified | World Tour about every 3 weeks ([PocketGamer.biz, 15 Jan 2026](http://www.pocketgamer.biz/how-subway-surfers-city-aims-to-expand-the-franchise-with-unique-ways-to-play/)). App versions 3.59 (Feb) to 3.72 (Nov 2026) fit that rhythm. Five concurrent store events on 1 Dec 2026, including a Balatro collab season (listing) | Characters, outfits, boards with abilities, missions, Season Hunt, weekly Top Run leaderboard (PR), Showdown real-time races, Floor is Lava mode, mystery boxes and wheels (PR) | Brand and culture collabs; World Tour city rotation; 14-year nostalgia |
| Subway Surfers City | Interstitial after every completed run from day 2, uncapped, removed by **any** IAP. Rewarded capped at 8 per day ([Gamigion, Mar 2026](https://www.gamigion.com/?p=31808)) | IAP ₹10–₹11,300. Seasonal pass. The $4.99 price is a single third-party claim (unverified). Random items present (IARC 16+) | Seasons ("Meet Jenny", listing), Weekly Wonder levels (PR), Daily Trials, districts added by season ([BusinessWire, 15 Jan 2026](https://www.businesswire.com/news/home/20260115285583/en/SYBO-Announces-Subway-Surfers-City-The-Long-Awaited-Next-Chapter-to-Subway-Surfers)) | City Tour (finite levels), XP-unlocked districts, surfer and board tokens with upgrades, Secret Stars, Trials, Top Run | Stomp move, drones, speed pads, hoverboard energy, runner+board ability combos |
| Temple Run 2 | Interstitials after runs, some a minute or longer (PR). Rewarded save-me (PR) | IAP ₹35–₹4,200. "No ads" purchase (PR, $1.99). **Temple Pass** season track (PR; Google Play event page expired) | Recurring Global Challenges, seasonal and holiday maps ("All-New Holiday Map", listing), Midnight Run event (listing). Versions 1.130 (Mar) to 1.138 (Nov 2026), roughly monthly | Characters with abilities, outfits, pets and hats, artifacts/relics, daily challenge streaks, leaderboard | Turning at junctions, tilt to collect, varied biomes (one has Indian temple motifs that players praised) |
| Subway Princess Runner | Heavy interstitials when online, few or none offline (PR) | IAP ₹30–₹9,400. Battle pass "BP vault" (PR) | Seasons (PR), Thanksgiving harvest event, discounted "Indian Flight Attendant" character (listing, Dec 2026) | Daily Highscore, Crazy Runner, Team Battle events (listing), levels and upgrades | Close genre clone; Data safety declares **no** data collected or shared (listing) |
| Talking Tom Gold Run | Rewarded and interstitial. Rewarded ads that fail or redirect out of the app (PR) | IAP up to ₹14,237. Premium characters PR-priced near $100/€99. Random items (IARC 16+) | Weekend "Road to Rewards" (PR), Halloween reskin (PR), **Arena Wipeout** battle-royale mode (30 Jul 2026, [PocketGamer.biz](https://www.pocketgamer.biz/talking-tom-gold-run-surpasses-32bn-downloads-as-outfit7-marks-10th-anniversary/)), "Collect or risk it all" event (listing) | Building and upgrading friends' homes with gold and tokens, side worlds (skate time trials), race mode leaderboard, vehicles (plane, bike) | Home-building meta; 3.2B downloads across platforms ([Outfit7, 29 Jul 2026](https://outfit7.com/blog/news/10-years-billions-of-runs-one-bold-new-direction)) |
| Sonic Dash | Rewarded plus frequent long unskippable ads. Failed-ad "no reward" loops and deceptive ad redirects (PR, iOS and Play) | IAP ₹99–₹9,900. Character **cards** for unlock and upgrade (listing). Spin wheel moved to a 24-hour cooldown (PR, Nov 2026) | Seasons ("New Season: Corrupted Circuit" ending, "Celebration" next), boss events, music event, Black Friday sale (listing, 1 Dec 2026) | Character collection and levelling, rings, red-ring revives (PR), bosses | Licensed Sonic roster, boss battles |

---

## 3. Per-app notes

**Subway Surfers (SYBO).** The genre leader: about 4.5B lifetime installs and 100-150M monthly players per SYBO ([PocketGamer.biz, 15 Jan 2026](http://www.pocketgamer.biz/how-subway-surfers-city-aims-to-expand-the-franchise-with-unique-ways-to-play/)). It was still #3 worldwide by downloads in Aug 2026 with 15.3M installs (AppMagic via [PocketGamer.biz, 9 Sep 2026](https://www.pocketgamer.biz/august-2026-mobile-game-charts/)), and it was "#5 top free arcade" on Play India on the check date. Core loop: 3-lane dash, dodge trains, collect coins, use power-ups (jetpack, magnet, sneakers, hoverboard as an extra life). In 2026 SYBO added Showdown, a permanent real-time race mode for up to 6 players with disruptive mystery-box items ([PocketGamer.biz, 26 Mar 2026](http://www.pocketgamer.biz/sybo-adds-permanent-competitive-race-mode-to-subway-surfers-after-player-demand/)). Player-reported pain points: interstitials on death, failed saves, a redesign of icons and art, and holiday content seen as US-centric. Player spending is small relative to its audience: PocketGamer.biz/AppMagic put the original's two-month store spending at about $882K versus City's $1.9M (Feb-Apr 2026). That number looks low and should be treated as **unverified** until checked against another source.

**Subway Surfers City (SYBO).** A sequel launched globally on 26 Feb 2026 with more than 7M pre-registrations. It earned $1.9M gross IAP in two months (about $1M Play, $881K iOS). The US was 32% of spend and **India led downloads** ([PocketGamer.biz, 27 Apr 2026](https://www.pocketgamer.biz/subway-surfers-city-runs-towards-2m-in-player-spending-in-two-months/)). It adds a finite "City Tour", districts unlocked by XP, token upgrades and new verbs (stomp, drones). Its ad design is aggressive: uncapped interstitials after every run from day 2, removed by any purchase ([Gamigion](https://www.gamigion.com/?p=31808)). Reviews flag low-end performance (30 fps caps, lag on older Oppo and Snapdragon 6-series phones), online requirements, Top Run reward fairness and pay-to-win progression. This is the clearest 2026 signal that the leader is moving toward **hybrid-casual depth plus heavier ads**.

**Temple Run 2 (Imangi).** 1B+ installs, rated 3+ and marketed as a "no WiFi game". It has strong nostalgia and is widely played in India; reviewers praise a jungle map with Indian temple motifs. Complaints centre on ads after every run, a 2026 menu and UI rework (runner list, profile navigation), maps that cannot be re-selected, Global Challenge progress lost when an ad crashes, and some content that needs a connection to download. Live-ops: Temple Pass plus Global Challenges, with seasonal maps about monthly.

**Subway Princess Runner (Ivy).** 821M installs from a close clone of Subway Surfers, with a large Indian and South Asian audience (many Hindi and Telugu reviews). Reviews are short and often low-information. The specific complaints are very frequent ads (mainly when online), no account or cloud backup (one player who spent over $360 points out a reinstall would lose it all), and lost high scores after crashes. It shows how much of the India market is served by "good enough" clones, and how badly they handle trust.

**Talking Tom Gold Run (Outfit7).** 3.2B downloads across platforms. Its 10th-anniversary update added **Arena Wipeout**, a 5-lane elimination tournament with shrinking safe zones, unlocked after the 4th run ([Outfit7, 29 Jul 2026](https://outfit7.com/blog/news/10-years-billions-of-runs-one-bold-new-direction)). A browser version launched on Poki in May 2026 (search result; not opened). The meta is home-building for Tom's friends, and players praise it. Complaints: ads at every step and rewarded ads that do not pay out, very expensive premium characters, a 16+ India rating driven by random items, the game pausing the player's own music, and an age gate players find intrusive.

**Sonic Dash (SEGA / HARDlight).** 528M Play installs and a 4.46 rating, carried by a beloved licence and boss fights. The 2025-26 economy changes are the main source of anger: card-based upgrades, a 24-hour spin-wheel cooldown, revives moved between rings and ads, and ad failures that leave the player with no reward. Praise centres on characters, cameos and events; players ask for more bosses and a graphics-quality setting.

**Temple Run (Imangi).** The 2012 original is still updated (12 Nov 2026) and has 971M page-data installs, with a lower rating (3.90). It shows how long the "classic" audience lasts.

**Zombie Tsunami (Mobigame).** A one-touch, side-scrolling horde runner with 300+ missions and 11 worlds. 500M+ installs. Rated 16+ in India because of random-item purchases.

**Talking Tom Hero Dash (Outfit7).** A superhero-themed runner (rescue friends, battle Rakoonz). 562M page-data installs. Last update 6 Oct 2026, so live-ops are slower than Gold Run.

**Going Balls (Supersonic).** A physics ball runner, hyper-casual with finish-line levels. 453M installs, updated 29 Nov 2026. It shows that **finite, level-based "runner-likes"** draw installs on par with classic endless runners.

**Jetpack Joyride (Halfbrick).** A side-scrolling one-touch runner with missions, a rank ladder, vehicles and outfits. 293M Play installs and still updated (Oct 2026).

**Count Masters (Freeplay).** A crowd runner: choose gates to grow your army, then clash at the end. 284M installs. Seasonal battles in the Dec 2026 update. A hybrid-casual "runner-like" with upgrade meta.

**Sonic Forces: PvP Race (SEGA).** Real-time 4-player runner races with clans and team rewards (listing). It shows the PvP-runner format is mature, and it is rated 16+ (users interact, random items).

**Sonic Boom Dash (SEGA).** The renamed Sonic Dash 2 sequel; listing copy pitches "tactical depth". Rated 16+ (random items).

**Rail Rush (Miniclip).** A mine-cart lane runner from 2012 with 107M installs, still updated (Sep 2026). Light live-ops.

**CookieRun: OvenBreak (Devsisters).** A side-scrolling runner with deep gacha meta (cookies, pets, treasures), real-time trophy races, and the only **subscription** found in this set: "Royal Club Membership", a monthly subscription with bonus currency (listing). 36M installs with very high engagement. A model of "runner as collection RPG".

**Alto's Odyssey (Noodlecake).** A premium-feeling one-touch snowboard and sandboard runner with a Zen Mode, weather and day-night cycles. Rated 4.60. Evidence that **atmosphere and calm** can sustain a runner.

**Little Singham Super Skater (Zapak).** An Indian kids' TV IP on a skateboard runner with micro-priced IAP (₹9.99–₹149). Rating 3.42 on only 9,979 ratings. Indian-themed runners exist, but at low production quality, so a quality bar for India-specific runners is still open.

---

## 4. Review themes

### 4a. Sample sizes (Google Play, English feed)

| App | Reviews coded | 1-2 star | 4-5 star | Date range of sample | Read manually |
|---|---|---|---|---|---|
| Subway Surfers | 962 | 444 | 518 | 2026-02-17 to 2026-11-30 | 115 |
| Temple Run 2 | 702 | 316 | 386 | 2025-12-05 to 2026-11-30 | 70 |
| Subway Princess Runner | 709 | 317 | 392 | 2025-12-03 to 2026-11-30 | 55 |
| Talking Tom Gold Run | 660 | 304 | 356 | 2025-05-04 to 2026-11-30 | 53 |
| Sonic Dash | 751 | 301 | 450 | 2025-08-12 to 2026-11-30 | 58 |
| Subway Surfers City (bonus) | 600 | 300 | 300 | 2026-04-30 to 2026-11-30 | 37 |
| iOS cross-check (SS, TR2, TTGR, SD) | 600 | 97 | 465 | 2025-10 to 2026-11 | 42 |

### 4b. Complaint themes (1-2 star), top 5 apps combined

Base: 1,682 low-star reviews, of which **586 named a specific issue**. Counts are reviews matching a theme; one review can match several. "% of specific" uses 586 as the base.

| Rank | Theme | Count | % of all 1-2★ | % of specific | Where it is worst | What players describe (paraphrased) |
|---|---|---|---|---|---|---|
| 1 | **Ad pressure** | 302 | 18% | ~52% | SS 28% of 1-2★, SD 22%, TTGR 16%, TR2 14% | Full-screen ads after every run or on death; 30 s to 2 min unskippable ads; ads that crash the game or redirect to the store; rewarded ads that fail and give nothing; buying "no ads" and still seeing ads |
| 2 | **Lost progress / unreliable cloud save** | 126 | 7% | ~22% | SS 20% (88 reviews) | Account resets despite Play Games or Facebook link; new phone shows a fresh save; whole runs or event progress lost after an ad crash or app switch; support does not respond |
| 3 | **Bugs, crashes, freezes** | 91 | 5% | ~16% | SS 11%; City 14% | Stuck on loading, black screens, falling through track, high score not recorded, update loops ("update" button never clears) |
| 4 | **Unwanted change ("old version was better")** | 60 (plus 83 "old version / classic / bring back" mentions across all stars and all 6 apps) | 4% | ~10% | TR2, SS, SD | Redesigned art and icons, removed map choice, removed mission keys, new runner list, cluttered menus, regional holidays that feel foreign |
| 5 | **Unfair economy** (pay-to-win, prices, grind, cooldowns, gambling-like wheels and boxes) | 28 pay-to-win + 14 grind (top 5, 1-2★). Across all stars and all 6 apps: 21 character-price and 56 wheel/box/random mentions | ~2.5% | ~7% (pay-to-win + grind only) | SS City 6% P2W; TTGR prices; SD cooldowns | Characters only for real money; premium skins near $100; season passes turning "grind" into "pay"; 2-24 hour cooldowns; spin wheels compared to gambling |
| 6 | Performance on low/mid-tier phones | 40 (top 5) + 35 (City) | 2% (City 12%) | ~7% | Subway Surfers City | Lag at speed causes deaths, heating, 30 fps caps, unplayable on 2020-era phones |
| 7 | Repetitive / no novelty | 38 | 2% | ~6% | TR2, TTGR | "Same thing every run", maps differ only in scenery, want new mechanics or more bosses |
| 8 | Rewards not granted | 28 | 2% | ~5% | SS, TTGR | Event rewards missing, purchases not delivered, leaderboard prizes not paid |
| 9 | Controls (swipe not registering, tilt, hitboxes) | 26 | 2% | ~4% | TR2 (tilt), TTGR (swipe) | Swipes ignored, ghost touches, deaths that feel unfair |
| 10 | Internet required | 24 | 1% | ~4% | SS City (went online-only), TR2 (map downloads) | Cannot play on bus or train without data |

Per-app snapshot (share of that app's 1-2★ sample):
- **Subway Surfers:** ads 28%, progress loss 20%, bugs 11%, update/redesign 6%, performance 4%, rewards not given 3%. One player put it this way: "intrusive ads on death, even fullscreen ones" (Play, Sep 2026; 227 people marked it helpful).
- **Temple Run 2:** ads 14%, unwanted update 4%, progress 3%, bugs 3%, repetitive 3%, controls 3% (tilt). iOS low-star reviews (45 of 150) repeat the ads (16) and "can't go back to worlds I earned" themes.
- **Subway Princess Runner:** ads 7%, performance 3%, bugs 3%. 87% of its 1-2★ reviews are non-specific. Notable: no cloud backup at all.
- **Talking Tom Gold Run:** ads 16% (including rewarded ads that fail), progress 4%, prices 3%, bugs 3%. Isolated but distinctive: the game pauses the player's own music; a 4-year-old made purchases.
- **Sonic Dash:** ads 22% (including deceptive redirects and age-inappropriate finance ads), bugs 5%, unwanted change 5% (cards, wheel cooldown, revive rules), lag and heat 3%.
- **Subway Surfers City:** ads 18%, bugs 14%, performance 12%, progress 9%, update 8%, pay-to-win 6%.

### 4c. Praise themes (4-5 star), top 5 apps combined

Base: 2,102 high-star reviews, of which **1,032 named something specific**.

| Rank | Theme | Count | % of all 4-5★ | Notes |
|---|---|---|---|---|
| 1 | Fun, addictive, time-killer | 685 | 33% | Bus rides, queues, holidays, car trips; "play daily" |
| 2 | Characters, boards, outfits | 231 | 11% | Strongest in Sonic Dash (19%) and Subway Surfers (16%); players enjoy *earning* them |
| 3 | Events, seasons, new content | 214 | 10% | World Tour (SS), holiday maps (TR2), bosses (SD), arena and homes (TTGR) |
| 4 | Nostalgia, played for years | 167 | 8% | "My childhood game", played with siblings and grandparents |
| 5 | Graphics, visuals, music | 133 | 6% | City and SS praised for art; TR2 for environments |
| 6 | Family and kids play together | 83 | 4% | Parents and children share the device |
| 7 | Simple, smooth controls | 76 | 4% | "Easy to play" |
| 8 | **Offline play** | 70 | 3% | Repeatedly praised in Indian reviews ("no network or no SIM card", "no data") |
| 9 | Relaxing, stress relief | 30 | 1% | "Calms me down" |
| 10 | Few ads / fair | 22 | 1% | Rare; mostly offline players who see no ads |

**Cultural signal (40 reviews across all stars and 6 apps mention a country, culture or holiday; many simply praise Halloween events).** Players ask for Diwali events, a Ramadan season, Pakistani trains and a Pakistan World Tour, and an "Indian festival" background. Others object that Halloween "is not our celebration". One TR2 reviewer praised Ganesha and Hanuman statues on a map; another objected to a Holi festival event. Takeaway: **regional festivals are wanted, but players need a way to opt out.**

---

## 5. Gaps (what players ask for that no current runner delivers well)

1. **Ads that never cost you a run.** Every top runner sampled uses forced full-screen ads or ads that can crash or redirect, and rewarded ads that sometimes do not pay. No major runner offers a clear "no interstitials, rewards always pay" promise. Evidence: ad pressure is about 52% of specific complaints. SS City's documented design shows uncapped interstitials after every run.
2. **Bulletproof progress.** Cloud saves exist but players cannot see whether they work. Device transfer fails, and runs in progress are lost on app switch or ad crash. Evidence: 126 progress complaints plus 48 "ad crashed / lost run" mentions; Subway Princess Runner has no backup at all.
3. **Novelty without taking things away.** Players want new mechanics, bosses and goals, and they also want to *keep* maps and features they earned (pick any world, classic options). Updates that remove or redesign trigger "old version was better" (83 mentions).
4. **Quality on low-end and mid-tier phones, in a small download.** India leads downloads for the category leader, yet the newest premium-looking runner (SS City) has the most performance complaints. Players ask for graphics settings; none of the top 5 listings advertises one.
5. **Cultural relevance for South Asia.** The largest download market gets Western holiday calendars. Indian runners that exist (Little Singham) are low quality. Players ask for local festivals, places and characters, and they need an opt-out.
6. **Fair, earnable progression and no gambling feel.** Premium-only characters, paid random items (which push India ratings to 16+), and cooldown-gated wheels draw anger. Teens say earning characters used to give them pride.
7. **Social without pressure.** Requests for friends, gifting and racing friends are few (19) but consistent. The industry answer in 2026 is real-time PvP (Showdown, Arena Wipeout). Nobody offers low-pressure asynchronous options (ghosts, shared daily routes) or **fair** leaderboards; cheating and unpaid leaderboard rewards are recurring complaints (38).
8. **Accessibility and comfort.** Swipe reliability, tilt dislike, own-music playback and reduced flashing come up. No top runner listing mentions accessibility settings. Evidence is thin in reviews (players rarely use that vocabulary) but consistent with general guidance (see §6).

---

## 6. Trends 2025-2026 and Google Play policy notes

### 6a. Genre and market trends

| Trend | Evidence (with date) | Implication for Comet Couriers |
|---|---|---|
| **Runners add real-time competitive modes** | SS Showdown, up to 6 players, permanent from 30 Mar 2026 ([PocketGamer.biz](http://www.pocketgamer.biz/sybo-adds-permanent-competitive-race-mode-to-subway-surfers-after-player-demand/)); TTGR Arena Wipeout, Jul 2026 ([Outfit7](https://outfit7.com/blog/news/10-years-billions-of-runs-one-bold-new-direction)); Sonic Forces 4-player PvP (listing) | Real-time PvP is now table stakes for big studios and expensive to run. An async, low-pressure alternative (ghosts) is open ground. |
| **Hybrid-casual depth on top of the runner core** | SS City: finite City Tour, token upgrades, XP districts ([PocketGamer.biz, 15 Jan 2026](http://www.pocketgamer.biz/how-subway-surfers-city-aims-to-expand-the-franchise-with-unique-ways-to-play/)). Hybrid-casual was the only segment with meaningful IAP growth in 2025, +20% YoY (Sensor Tower data summarised by [GameDevReports, 19 Mar 2026](https://gamedevreports.substack.com/p/sensor-tower-state-of-gaming-2026); a "$4.2B" total seen in another summary is **unverified**). It was again the growth driver in H1 2026 ([PocketGamer.biz, 30 Jul 2026](https://www.pocketgamer.biz/mobile-gaming-iap-dipped-2-as-ad-spend-climbed-in-h1-2026/)) | Add goals and meta (deliveries, rebuilding) without forcing paywalls |
| **Flat IAP, rising ad spend, falling installs** | 2025 mobile game IAP $82B, +1% ([Sensor Tower, 26 Feb 2026](https://sensortower.com/press/press-release-sensor-tower-state-of-gaming-gaming-drove-52-billion-downloads-82b-iap-revenue-on-mobile-and-12b-premium-revenue-on-steam)); H1 2026 downloads -12% to 24B, IAP -2% to $40B, gaming ad spend +8% to $7B (Sensor Tower index via [PocketGamer.biz, 30 Jul 2026](https://www.pocketgamer.biz/mobile-gaming-iap-dipped-2-as-ad-spend-climbed-in-h1-2026/)) | Retention and trust matter more than raw installs |
| **India and Pakistan are the growth markets; low price points and ads win there** | Deconstructor of Fun "State of Mobile 2026" (2 Feb 2026, [link](https://www.deconstructoroffun.com/blog/2026/2/2/state-of-mobile-2026)); India leads SS and SS City downloads ([PocketGamer.biz, 27 Apr 2026](https://www.pocketgamer.biz/subway-surfers-city-runs-towards-2m-in-player-spending-in-two-months/)) | Micro-priced IAP (₹10-₹99), offline play, low-end performance and local culture are the levers |
| **Sessions polarise (very short and very long grow, the middle shrinks)** | Deconstructor of Fun, 2 Feb 2026 | Offer 60-90 s complete runs alongside endless runs |
| **Brand collaborations and seasonal passes everywhere** | SS x Balatro season (Play "What's new", Nov 2026); TR2 Temple Pass (PR); SD seasons (listing) | A pass is expected; fairness of the pass is what differentiates |
| **Licensed runners are fragile** | Minion Rush delisted 30 Oct 2026, EOS 29 Jan 2027 ([PocketGamer.biz](https://www.pocketgamer.biz/minion-rush-to-end-online-services-in-january-2027/)) | Original IP is an asset: no licence clock |
| **Cross-surface distribution** | TTGR on Poki web (May 2026, search result only); SS and Subway Princess Runner on Google Play Games for PC (listings) | Later option: PC and web builds from Godot |
| **Live events: frequent and layered** | SS: 5 concurrent offers and events on 1 Dec 2026 (listing), World Tour about 3 weeks | Players like events (10% of praise) but hate clutter; keep a calm surface |
| **Personalisation** | Limited evidence: SS City pitches combining runner and board abilities "to play your way" (listing). No adaptive-difficulty claims found | **Unverified trend.** Consider assist options rather than hidden personalisation |
| **UGC / ghosts** | No runner among the 18 listings advertises ghosts, track sharing or UGC. UGC growth is concentrated in Roblox and Fortnite (DoF 2026) | Open opportunity with low competition (seeded routes and ghosts) |
| **Accessibility** | General guidance only (Game Accessibility Guidelines, WCAG 2.2; e.g. [Unity](https://unity.com/blog/video-game-accessibility-basics)). No top runner lists accessibility features | Differentiator; also helps the family and elderly audience |
| **Offline play remains a selling point** | "Offline" tag on SS, TR2, SD, TTGR, SPR listings; TR2 markets "No WiFi game"; offline praised in reviews; SS City complaints after it required a connection | Offline-first is required, not optional |

### 6b. Google Play policy and regulatory points that matter for a casual runner

1. **IP, impersonation and metadata.** Titles or icons "so similar ... that users may be misled", false implied affiliation, and "Official" without rights are violations ([Impersonation policy](https://support.google.com/googleplay/android-developer/answer/9888374?hl=en)). The Metadata policy bars misleading or irrelevant references to other apps, keyword stuffing, titles over 30 characters, and promo words like "Free" or "No Ads" in titles ([Metadata policy](https://support.google.com/googleplay/android-developer/answer/9898842?hl=en)). **Action:** never use "Subway", "Surfers" or any competitor name in the title, description, keywords, screenshots or ads. Keep the inspector-and-dog chase pattern, train-roof grinding and the SS colour palette out of key art.
2. **Ads policy ("Better Ads Experiences").** No unexpected full-screen interstitials during gameplay or at the start of a level. Interstitials must be closable after 15 s unless the user opted in. No video interstitials before the splash. No ads on exit. "Made for ads" patterns are banned. Ads must match the app's content rating ([Ads policy](https://support.google.com/googleplay/android-developer/answer/9857753?hl=en)). A rewarded-only design avoids most of this risk.
3. **Families and target audience.** If children are in the target audience: use only Families self-certified ad SDKs; no interest-based ads or remarketing; no AAID or other identifiers from kids; opt-in ads that interrupt play must be closable after 5 s (child-only apps); no interstitials at launch; no manipulative IAP tactics. Mixed-audience apps need a **neutral age screen**. Child-appealing art affects Google's assessment of the audience even if you declare an older one ([Families policy](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en)). A cute, colourful runner will be read as appealing to kids, so plan for mixed-audience compliance from day 1.
4. **Data safety.** The form must cover all SDK data collection (ads, analytics, Play Games). Competitors declare location and personal info sharing (SS, City, TTGR). Subway Princess Runner declares none, which is hard to square with ad SDKs. A minimal-data design (no account, no location) makes the label a selling point.
5. **IARC rating and random items.** On Play India, every listed runner with "In-Game Purchases (Includes Random Items)" carries a **16+** rating (SS City, TTGR, Zombie Tsunami, Sonic Boom Dash, Sonic Forces, OvenBreak). Those without random items sit at 3+ or 7+. This is an observed pattern, not a documented rule. Brazil banned paid loot boxes in games accessible to minors from 17 Mar 2026, with sanctions scheduled from Nov 2026 ([PocketGamer.biz](https://www.pocketgamer.biz/brazil-bans-loot-boxes-for-under-18s-in-online-child-safety-measure), [Mayer Brown, 23 Apr 2026](https://www.mayerbrown.com/en/insights/publications/2026/04/enforcement-of-brazils-eca-digital-introduces-new-obligations-for-companies)). **Action:** no paid randomness.
6. **Age Signals API and age-restricted features.** Since 1 Jan 2026, Age Signals data may only be used for age-appropriate experiences. From 28 Jan 2026, apps with matchmaking, dating, real-money gambling or contests must block minors via Play Console ([Play newsletter Jan 2026](https://developer.android.com/newsletter/play-monthly/2026/content/january)). The Age Signals API began a global rollout to all developers on 29 Jul 2026 ([Android Developers Blog](https://android-developers.googleblog.com/2026/07/google-play-age-signals-api-safer-experiences.html)). Check whether any prize-based "contest" or PvP matchmaking would fall under the age-restricted policy before shipping competitive features.
7. **India DPDP Rules 2025.** Notified 14 Nov 2025. Verifiable parental consent is required for processing personal data of under-18s, and the main obligations take effect about 18 months later, around May 2027 ([LiveLaw](https://www.livelaw.in/amp/top-stories/digital-personal-data-protection-rules-2025-notified-309928), [Legal500/Saga Legal](https://www.legal500.com/firms/237811-saga-legal/c-india/news-and-developments/the-privacy-timer-starts-now-analysing-the-dpdp-rules-and-its-18-month-countdown)). Exact commencement should be confirmed against the gazette. **Action:** collect no personal data by default; make accounts optional; use contextual ads only.
8. **Target API.** New apps and updates must target Android 16 (API 36) from 31 Aug 2026 ([Google Play target API](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)).
9. **Developer verification.** Enforcement began on 30 Sep 2026 for Brazil, Indonesia, Singapore and Thailand, with global rollout in 2027. Play apps are registered automatically ([Android Developers Blog, Jun 2026](https://android-developers.googleblog.com/2026/06/android-developer-verification.html)). Ensure the `com.ngstudio` account is verified before launch.

---

## 7. Candidate NEW features

**Baseline: what Subway Surfers already has (observed 2026-12-01).** 3-lane run; jump, roll and lane-change verbs; coins; jetpack, magnet, sneakers and multiplier power-ups; hoverboard as extra life; keys to revive; characters and outfits; boards with abilities; missions and multipliers; World Tour city rotation; seasons, season pass and Season Hunt; weekly Top Run leaderboard; Showdown real-time PvP; Floor is Lava mode; brand collabs; mystery boxes and wheels; rewarded ads; interstitials; cloud save through Play Games or Facebook; offline play; and, in the City sequel, City Tour levels, stomp, drones and Trials. A feature counts as **NEW** below only if it is absent from this baseline. Some items were not verified in-game and are marked.

Ratings: **Value** = player value (H/M/L). **Effort** = S (under 1 week), M (1-3 weeks), L (3-6 weeks), XL (over 6 weeks) for a small team on Godot 4.7.2 + Kotlin/Compose. **Risk** = delivery, fairness or revenue risk. **Monsoon** ✓ = suits the theme; ✓✓ = only makes sense with it.

| # | Feature | What it is | Finding it answers | New vs SS? | Value | Effort | Risk | Monsoon |
|---|---|---|---|---|---|---|---|---|
| F1 | **Fair-Ads Contract** | No interstitials ever (launch, mid-run, death, after run). Only opt-in rewarded ads with a visible daily cap. If an ad fails to load or crashes, **the reward is granted anyway**. One-time "Supporter" purchase turns every rewarded ad into an instant claim | Complaint #1 (~52% of specific complaints); failed-ad and no-reward reports (SD iOS, TTGR); "paid but still ads" | NEW: SS uses interstitials (PR) and has no fail-safe reward | H | S | M: lower ad revenue per user; offset by retention and rewarded opt-in | – |
| F2 | **Crash-safe Run Resume** | Snapshot run state every ~2 s and on pause or background. After a crash, call, ad failure or OS kill, resume exactly where you were, once per run | Lost-run complaints (48 ad-crash/lost-run mentions; SS player lost an 8-hour run; TR2 Global Challenge lost) | NEW: SS reviewers report runs are not saved on app close | H | M | L | – |
| F3 | **Save Health panel + recovery code** | Shows "last cloud sync" time and device; conflict picker (keep this device or keep cloud); offline transfer code or QR; no social-login dependency | Complaint #2 (126 mentions; device transfer; SPR has no backup) | Partly new: SS has cloud save; the transparency and recovery code are new | H | M | L-M: protect against code abuse with signatures | – |
| F4 | **Pick-Your-District** | Any unlocked bazaar district is selectable at any time. Festival variants return yearly and stay replayable afterwards | "Can't go back to worlds I earned" (TR2 iOS and Play); SS players ask to keep event maps | NEW: SS World Tour rotates with no free choice (PR) | H | S | L: slightly lower novelty pull; fix with weekly featured district | ✓ |
| F5 | **Monsoon Weather as gameplay** | Rain intensity changes within a run: puddle lanes splash and slow you, flooded stretches become boat or raft lanes, gusts push airborne pickups, lightning briefly reveals the obstacles ahead. A setting reduces flashes | Novelty gap ("same thing every run"; maps differ only in scenery) | NEW: SS weather is cosmetic | H | L | M: readability and fairness need playtests | ✓✓ |
| F6 | **Delivery Contracts** | Optional parcel per run with a rule: hot chai (limit jumps), glass bangles (fragile, no hard landings), kulfi (time limit), marigolds (collect for a festival). Deliver to a named stall for stars, story snippets and materials | Wish for purpose and progression; finite-goal trend (SS City Tour, TTGR "finish line") | NEW: no cargo-state runs in SS | H | M | L-M | ✓✓ |
| F7 | **Gali Shortcuts (branching routes)** | Occasional forks: main road or a risky alley, rooftop or canal shortcut with higher reward. A mini-map shows the district | Novelty; TR2 turning praised; requests for "open world" or "travel to other maps" (SD) | NEW: SS is a single linear corridor | M-H | L | M: procedural generation complexity | ✓ |
| F8 | **Kite Glide (Uttarayan / Makar Sankranti)** | Picking up a kite lets the courier glide on wind lanes. Optional kite duel: cut rival kites for a bonus | Novelty and local culture; replaces the jetpack archetype with a skill-based glide | NEW mechanic (SS has a jetpack) | M-H | M | L | ✓✓ |
| F9 | **Regional Festival Calendar with opt-out** | Diwali lanterns, Holi colours, Eid lights, Onam boat race, Pongal and Uttarayan kites, Durga Puja, Christmas. A setting hides festival décor. Festivals never gate core progression | 40 culture mentions: requests for Diwali, Ramadan, Pakistan; "Halloween isn't ours"; objection to Holi, hence the toggle | NEW in form: SS runs global seasonal events without a regional calendar or opt-out | H (South Asia) | M (content per festival) | M: cultural sensitivity; needs reviewers from each community | ✓✓ |
| F10 | **Friend Ghost Runs (async)** | Race a translucent ghost of a friend's best run or your own on a shared seed. Share a route code by link or WhatsApp. No real-time matchmaking, no chat | Social without pressure (gap 7); 2026 PvP trend is heavy; low-end and offline players excluded from real-time play | NEW: SS has real-time Showdown, not ghosts | M-H | L | M: needs deterministic simulation in Godot | ✓ (rival courier on a cycle) |
| F11 | **Daily Same-Route with replay check** | One seeded route per day for everyone. Leaderboard entries are verified by replaying recorded inputs (server or plausibility checks) | Leaderboard cheating and unpaid rewards (38 mentions; SS Top Run and Showdown complaints) | NEW: SS leaderboards are not seed-verified (unverified technically) | M | M (shares F10 work) | M | – |
| F12 | **Earn-Every-Courier with "time to earn" labels** | Every courier can be earned through play. The shop shows estimated play-hours to earn each one. Money only speeds things up or buys cosmetics | Character price complaints (21); premium-only characters (SS, TTGR); teens' pride in earning | NEW: SS sells real-money-only characters (PR) | H | S | M: revenue; balance with cosmetic sales | – |
| F13 | **No paid randomness** | No loot boxes, paid wheels or paid mystery boxes. All rewards shown before purchase. Free daily chests may be random but never sold | IARC 16+ pattern for random items in India; Brazil ban for minors; "gambling wheel" complaints (SS, SD) | NEW: SS has mystery boxes and wheels (PR) | M-H | S | L | – |
| F14 | **Lite / device-tier profiles** | Auto-detect tier; 30 or 60 fps; rain particle density slider; shadow quality; small base download plus optional HD district pack; battery saver; thermal-throttle detection | Performance complaints (SS City 12% of low-star reviews; requests for a graphics setting; 2020-era phones) | NEW (verify in-game): no SS graphics settings found in listing or reviews | H | M | L | ✓ (rain density) |
| F15 | **Accessibility pack + "Gentle Monsoon" assist** | One-hand tap-zone controls; swipe sensitivity and input buffer; colour-blind-safe obstacle silhouettes; lightning and flash reduction; reduced camera motion; haptics; text size; Hindi and regional languages; assist mode (slower speed, extra umbrella shield) for kids, beginners and older players | Swipe and tilt complaints; family play praise; accessibility gap | NEW (verify in-game) | H | M | L | ✓ |
| F16 | **Quiet Lobby** | At most 5 home buttons; no pop-up offers on launch; offers live only in the shop; one "What's new" card | Clutter complaints (40; SS "crowded menu", SS City home screen) | NEW as a guarantee (SS shows many concurrent offers) | M-H | S | L-M: lower offer conversion | – |
| F17 | **Own-music friendly audio** | Game audio ducks instead of pausing other apps; separate music, SFX and voice sliders; optional mute of game music while keeping SFX | TTGR complaints that the game pauses the player's music | Unverified whether SS does this; low cost | M | S | L | – |
| F18 | **Bazaar Rebuild meta** | Deliveries earn materials to restore flood-damaged stalls in each district. Each restored stall unlocks a perk, courier backstory or cosmetic. No timers, no energy | Progression-depth gap; TTGR home-building praised; cooldown complaints (SD 24 h wheel, SS City 2 h) | NEW vs SS | M-H | L | M: scope | ✓✓ |
| F19 | **Chai-Break Sprints** | 60-90 s complete runs with a finish line and full rewards, playable alongside endless mode; pause anywhere (uses F2) | Short-session trend (DoF 2026); praise for bus and queue play | NEW vs SS (endless only; City Trials are a different design) | M | S | L | ✓ |
| F20 | **Rain Rescue kindness actions** | Hold an umbrella over a stranded vendor, return a lost chappal, save paper boats. Helping builds a combo multiplier. The chaser is the storm front, not a guard | Family audience; Families policy prefers non-violent, non-manipulative content; theme differentiation | NEW | M | M | L | ✓✓ |
| F21 | **Family Mode** | Parent-gated profile (PIN or Play Age Signals where available): purchases off, contextual ads only, optional session-length reminder | Kids-spending complaints (14); DPDP parental-consent duties from ~May 2027; Age Signals rollout | Partly new: SS has an age-gated ad segment; a parent mode is unverified | M-H | M | L | – |
| F22 | **Postcard / Photo Mode** | Freeze frame in rainy bazaar scenes, add stickers, share to WhatsApp or Instagram with no account link | Visual praise; organic sharing matters (SYBO relies on viral content rather than paid UA, RevenueCat 2025) | NEW (verify in-game) | M | S-M | L | ✓ |
| F23 | **Zen Monsoon Ride** | A no-fail, relaxing ride through rain with ambient music; tiny or no rewards | "Relaxing / stress relief" praise (30); Alto's Zen Mode precedent | NEW vs SS | M | S | L | ✓✓ |
| F24 | *Offline-first guarantee* (variant) | Every mode except ghosts and leaderboards playable offline; events pre-cached; "needs internet" labels | SS City online-only complaints; offline praise (70) | Variant: SS is already offline-capable. Do not count toward the 50% | H | M | L | – |
| F25 | *Fair Monsoon Pass* (variant) | Free track contains a playable courier; pass finishable in about 15 min a day; past pass items return later | Battle-pass complaints ("grind becoming pay"; missed past passes) | Variant of the SS season pass. Do not count | M | S | M | ✓ |

**Count:** 23 of the 25 ideas are NEW against the SS baseline (F3 and F21 are partly new; F24 and F25 are variants). The ten recommended below are all new.

**Recommended top 10 NEW features (value, then effort and risk, then theme fit)**
1. F1 Fair-Ads Contract
2. F2 Crash-safe Run Resume
3. F5 Monsoon Weather as gameplay ✓✓
4. F6 Delivery Contracts ✓✓
5. F4 Pick-Your-District ✓
6. F12 + F13 Fair economy (earn every courier, no paid randomness)
7. F14 Lite / device-tier profiles
8. F15 Accessibility pack + Gentle Monsoon assist
9. F10 + F11 Friend Ghost Runs + Daily Same-Route
10. F9 Regional Festival Calendar with opt-out ✓✓ (F8 Kite Glide ships as its Uttarayan event)

---

## 8. Open questions

1. **Target audience declaration.** Will Comet Couriers declare children (under 13) in its target audience? This decides ad SDKs (Families self-certified only), the age screen, and whether F21 is required at launch. The art direction will likely be read as child-appealing.
2. **Revenue model under F1 and F12-F13.** Is rewarded-only ads plus a Supporter pack plus cosmetic passes enough? A simple ARPDAU model at Indian eCPMs is needed before committing.
3. **Determinism in Godot 4.7.2.** Can runs be replayed bit-exactly from seed plus inputs on different ARM devices (needed for F10, F11 and arguably F2)? A 2-day spike is recommended.
4. **Backend scope.** Play Games Services leaderboards and saved games, or a small custom server for ghosts, verification and recovery codes? Cost, privacy (DPDP) and Data safety implications differ.
5. **Device floor.** What minimum device (RAM, GPU) should the Lite profile target? Benchmark on the Realme RMX5313 test phone and at least one 3-4 GB RAM 2020-era phone.
6. **Cultural review.** Who reviews festival content (F9, F20) across Hindu, Muslim, Christian, Sikh and regional communities? Which Indian languages ship at launch?
7. **Baseline verification.** Before claiming "new", someone should check in-game whether Subway Surfers has graphics settings, a photo mode, a parent mode or audio ducking (F14, F15, F17, F21, F22 are marked "verify").
8. **Competitive features and policy.** Would prize-bearing daily leaderboards count as "contests" under Play's Age-Restricted Content policy (Jan 2026)? Read the full policy text before building F11 rewards.
9. **Data gaps in this report.** Reddit could not be accessed; iOS sample is US-only; no direct AppMagic or Sensor Tower dashboard access; the SS original's two-month IAP figure ($882K) needs a second source; Subway Surfers City's pass price is unverified; the Temple Pass and SS season-pass details are partly player-reported.
10. **Naming and ASO.** Confirm "Comet Couriers" has no trademark conflicts in India and globally. Plan keywords that describe the genre ("endless runner", "monsoon", "bazaar") without naming competitors.
