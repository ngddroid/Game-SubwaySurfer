# Festival Calendar (docs/MASTER_PLAN_V2.md N19)

Decorations only. Festivals never gate progress, never sell anything, and carry **no religious figures or symbols of worship**: only everyday celebration objects (lamps, colours, lights, flower carpets, kites, paper stars). Settings › Graphics › "Festival decorations" turns them all off. Debug builds can preview each one (Settings › Debug tools › Preview festival).

| Key | Festival | What the market shows | Window (main day) | Source of the date |
|---|---|---|---|---|
| `uttarayan` | Uttarayan / Makar Sankranti | Big kites high in the sky over both sides of the track | 14 Jan, −2…+2 days, every year | Fixed |
| `holi` | Holi | Colour-powder splashes and gulal mounds on the deck edges, floating clouds of colour | 2027-03-22, 2028-03-11, −2…+1 | Lunar: **TODO(owner) verify** |
| `eid` | Eid al-Fitr | Hanging crescent-and-star lights along the lanes | 2027-03-10, 2028-02-27, −1…+2 | Lunar, moon-sighting dependent: **TODO(owner) verify** |
| `onam` | Onam | Pookalam flower carpets with tall brass lamps beside the lanes | 2027-09-12, 2028-08-31, −3…+1 | Lunar: **TODO(owner) verify** |
| `diwali` | Diwali | A row of clay lamps (diyas) on both deck edges | 2026-11-08, 2027-10-29, 2028-10-17, −3…+2 | Lunar: **TODO(owner) verify** |
| `christmas` | Christmas | Paper star lanterns and warm lights | 25 Dec, −5…+6 days, every year | Fixed |

Code: dates in `app/src/main/java/com/ngstudio/cometcouriers/data/Festivals.kt`; decorations in `game/run/view.gd` (`set_festival`, `_update_festival`). Decorations are two MultiMeshes (one toy, one glow) placed in 6 m cells beside the lanes, never on them, so they never hide or look like obstacles.

**Before each release:** confirm the lunar dates for the coming year, and ask reviewers from each community to look at the decoration set (research §8 question 6).
