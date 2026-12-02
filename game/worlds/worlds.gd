class_name Worlds
extends RefCounted
## Monsoon Market: the one theme of the game (chosen 2026-12-01). Its six districts are the levels (only the first is
## open on a fresh install). Same bazaar style everywhere; each district changes time of day, weather, palette and props.
## Ids are saved by the app: keep the order, append new districts at the end.

const IDS: Array[String] = ["spice", "lantern", "ghats", "kites", "temple", "storm"]

static func count() -> int:
	return IDS.size()

static func id_of(i: int) -> String:
	return IDS[clampi(i, 0, IDS.size() - 1)]

## Shared Monsoon Market style, overridden per district.
static func _base() -> Dictionary:
	return {
		deck = Color("9a8076"), deck_edge = Color("ffa41b"), lane_glow = Color("ffc057"),
		pods = [Color("2fb5b5"), Color("e5487a"), Color("ffa41b"), Color("4b4fa8")],
		build = [Color("ffa41b"), Color("e5487a"), Color("2fb5b5"), Color("6c63d9"), Color("f2d0a4"), Color("9be564"), Color("ff7b54")],
		trim = Color("fff1d6"), roof = Color("6b3f7a"), accent = Color("ffd23f"), prop = Color("ff6f3c"),
		rock = Color("8c6a5c"), turf = Color("5aa65f"), leaf = Color("2f8f4e"),
		lantern_cols = [Color("e8321e"), Color("ff9a00"), Color("e01e6a"), Color("ffc400"), Color("ff5a1f")],
		hazard_low = "fruit_cart", hazard_high = "awning", hazard_block = "rickshaw",
		weather = "rain", rain = 0.45, wet = 0.5, night = false, lit = 0.35, kites = 0, stars = 0.0, aurora = 0.0,
		clouds = 0.85, curve_side = 0.0005, lightning = false,
	}

static func def(i: int) -> Dictionary:
	var d := _base()
	match clampi(i, 0, 5):
		0:
			d.merge({
				name = "Spice Lane", tagline = "Sunset bazaar in a light drizzle",
				sky_top = Color("2b3566"), sky_horizon = Color("e48c6c"), sky_bottom = Color("3a2f55"),
				sun = Color("ffc79a"), sun_energy = 0.95, sun_dir = Vector3(0.6, -0.42, -0.7),
				ambient = Color("8f80b8"), ambient_energy = 0.62, fog = Color("b08694"), fog_begin = 70.0, fog_end = 260.0,
				water = Color("54618f"), music = "spice",
			}, true)
		1:
			d.merge({
				name = "Lantern Night", tagline = "The night market lights up",
				sky_top = Color("0b0a2a"), sky_horizon = Color("4a2a6e"), sky_bottom = Color("140f33"),
				sun = Color("a9b4ff"), sun_energy = 0.45, sun_dir = Vector3(-0.4, -0.6, -0.6),
				ambient = Color("6b5ab8"), ambient_energy = 0.7, fog = Color("2c1c4f"), fog_begin = 60.0, fog_end = 230.0,
				deck = Color("6e5e78"), weather = "fireflies", rain = 0.0, wet = 0.3, night = true, lit = 0.9, stars = 1.0, clouds = 0.3,
				water = Color("1b1640"), music = "lantern",
			}, true)
		2:
			d.merge({
				name = "Rainy Ghats", tagline = "Riverside steps in a heavy shower",
				sky_top = Color("2f4a63"), sky_horizon = Color("a3b9c4"), sky_bottom = Color("3d5566"),
				sun = Color("dfe8ff"), sun_energy = 0.7, sun_dir = Vector3(0.2, -0.8, -0.5),
				ambient = Color("8aa1b8"), ambient_energy = 0.75, fog = Color("8ea3ae"), fog_begin = 45.0, fog_end = 200.0,
				deck = Color("8f8a86"), build = [Color("e0b354"), Color("c9846a"), Color("6fb3b0"), Color("e6d3b3"), Color("b56b8f"), Color("7f9fd4")],
				weather = "heavy_rain", rain = 1.0, wet = 1.0, lit = 0.45, clouds = 1.0,
				water = Color("4f7a7a"), music = "ghats",
			}, true)
		3:
			d.merge({
				name = "Kite Festival", tagline = "A bright day, the sky full of kites",
				sky_top = Color("2f86ea"), sky_horizon = Color("ffe1b0"), sky_bottom = Color("7cc6e8"),
				sun = Color("fff1d2"), sun_energy = 1.1, sun_dir = Vector3(-0.5, -0.7, -0.5),
				ambient = Color("b7c9ff"), ambient_energy = 0.55, fog = Color("ffe9c9"), fog_begin = 100.0, fog_end = 320.0,
				deck = Color("c7a98c"), weather = "none", rain = 0.0, wet = 0.0, lit = 0.0, kites = 24, clouds = 0.5,
				water = Color("3fa9c9"), music = "kites",
			}, true)
		4:
			d.merge({
				name = "Temple Hill", tagline = "Golden morning on the old hill",
				sky_top = Color("5b9ae0"), sky_horizon = Color("ffd28a"), sky_bottom = Color("e8b77a"),
				sun = Color("ffe0a8"), sun_energy = 1.05, sun_dir = Vector3(0.7, -0.35, -0.6),
				ambient = Color("c8b4a0"), ambient_energy = 0.58, fog = Color("f6d3a0"), fog_begin = 80.0, fog_end = 280.0,
				deck = Color("c9a87e"), build = [Color("f2c46d"), Color("e8946a"), Color("f6e6c8"), Color("d77a8f"), Color("8fc79a"), Color("e3b04b")],
				weather = "petals", rain = 0.0, wet = 0.0, lit = 0.1, clouds = 0.45,
				water = Color("6aa3b8"), music = "temple",
			}, true)
		_:
			d.merge({
				name = "Storm Bazaar", tagline = "Thunder over the rooftops",
				sky_top = Color("141c2b"), sky_horizon = Color("4e5f73"), sky_bottom = Color("1d2633"),
				sun = Color("c8d6ff"), sun_energy = 0.6, sun_dir = Vector3(0.3, -0.7, -0.6),
				ambient = Color("5d6f8a"), ambient_energy = 0.8, fog = Color("3b4757"), fog_begin = 40.0, fog_end = 190.0,
				deck = Color("6f6a70"), weather = "storm", rain = 1.0, wet = 1.0, night = true, lit = 0.7, clouds = 1.0, lightning = true,
				water = Color("2b3a46"), music = "storm",
			}, true)
	return d
