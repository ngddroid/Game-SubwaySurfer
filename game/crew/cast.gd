class_name Cast
extends RefCounted
## The courier crew (docs/MASTER_GAME_PLAN.md §3.4). Ids are saved by the app; keep the order, append new ones.
## Each courier has 3 outfits (0 = default, 1-2 = colour/accessory variants).

const IDS: Array[String] = ["zia", "kenji", "pip", "rani", "volt", "yeti", "marina", "cinder"]

static func count() -> int:
	return IDS.size()

static func def(i: int, outfit := 0) -> Dictionary:
	var d := _base(clampi(i, 0, IDS.size() - 1))
	d.id = IDS[clampi(i, 0, IDS.size() - 1)]
	var o: Array = d.outfits
	if outfit > 0 and outfit <= o.size():
		d.merge(o[outfit - 1], true)
	return d

static func _base(i: int) -> Dictionary:
	match i:
		0:
			return {name = "Zia", scale = 1.0, skin = Color("c98e6b"), hair = Color("2b1d1a"), top = Color("ff7a2f"), top2 = Color("ffd166"),
				bottom = Color("27355e"), shoe = Color("f5f7fa"), shoe2 = Color("2fc6c0"), bag = Color("8b5a2b"), acc = Color("2fc6c0"),
				hair_style = "ponytail", hat = "goggles", extra = "satchel", eyes = Color("2b1d1a"),
				outfits = [{top = Color("8b5cf6"), top2 = Color("f9a8d4"), acc = Color("f472b6")}, {top = Color("10b981"), top2 = Color("fef08a"), bottom = Color("1f2937"), acc = Color("fbbf24")}]}
		1:
			return {name = "Kenji", scale = 1.06, skin = Color("e0b18e"), hair = Color("1c1c22"), top = Color("4caf50"), top2 = Color("e8f5e9"),
				bottom = Color("b5a07a"), shoe = Color("222222"), shoe2 = Color("ef4444"), bag = Color("374151"), acc = Color("111827"),
				hair_style = "short", hat = "bucket", extra = "headphones", eyes = Color("1c1c22"),
				outfits = [{top = Color("3b82f6"), hat_color = Color("fde047")}, {top = Color("f43f5e"), bottom = Color("111827"), acc = Color("f43f5e")}]}
		2:
			return {name = "Pip", scale = 0.86, skin = Color("f2c9a5"), hair = Color("d9822b"), top = Color("38bdf8"), top2 = Color("ffffff"),
				bottom = Color("f97316"), shoe = Color("ef4444"), shoe2 = Color("ffffff"), bag = Color("fbbf24"), acc = Color("ef4444"),
				hair_style = "curly", hat = "propeller", extra = "backpack", eyes = Color("2b1d1a"),
				outfits = [{top = Color("a3e635"), bottom = Color("3b82f6")}, {top = Color("f472b6"), acc = Color("8b5cf6")}]}
		3:
			return {name = "Rani", scale = 1.0, skin = Color("a8704f"), hair = Color("1a1210"), top = Color("ffd23f"), top2 = Color("ffa41b"),
				bottom = Color("4b4fa8"), shoe = Color("e5487a"), shoe2 = Color("ffffff"), bag = Color("e5487a"), acc = Color("ffa41b"),
				hair_style = "braid", hat = "hood", extra = "umbrella", eyes = Color("1a1210"),
				outfits = [{top = Color("2fb5b5"), acc = Color("ffd23f")}, {top = Color("e5487a"), top2 = Color("ffd23f")}]}
		4:
			return {name = "Volt", scale = 1.04, skin = Color("c7d2e0"), hair = Color("94a3b8"), top = Color("e2e8f0"), top2 = Color("33f0ff"),
				bottom = Color("64748b"), shoe = Color("334155"), shoe2 = Color("33f0ff"), bag = Color("475569"), acc = Color("33f0ff"),
				hair_style = "none", hat = "antenna", extra = "screen", eyes = Color("33f0ff"), robot = true,
				outfits = [{top = Color("fde68a"), acc = Color("ff3ea5"), top2 = Color("ff3ea5"), eyes = Color("ff3ea5")}, {top = Color("1e293b"), acc = Color("b6ff3b"), top2 = Color("b6ff3b"), eyes = Color("b6ff3b")}]}
		5:
			return {name = "Yeti Jr.", scale = 1.08, skin = Color("f8fafc"), hair = Color("e2e8f0"), top = Color("f8fafc"), top2 = Color("ef4444"),
				bottom = Color("f1f5f9"), shoe = Color("94a3b8"), shoe2 = Color("cbd5e1"), bag = Color("ef4444"), acc = Color("ef4444"),
				hair_style = "fluff", hat = "beanie", extra = "scarf", eyes = Color("1e293b"), furry = true,
				outfits = [{top2 = Color("3b82f6"), acc = Color("3b82f6"), bag = Color("3b82f6")}, {skin = Color("fde4cf"), top = Color("fde4cf"), bottom = Color("fde4cf"), top2 = Color("16a34a"), acc = Color("16a34a")}]}
		6:
			return {name = "Marina", scale = 1.0, skin = Color("8d5a3b"), hair = Color("f97316"), top = Color("14b8a6"), top2 = Color("fbbf24"),
				bottom = Color("0f766e"), shoe = Color("fbbf24"), shoe2 = Color("0f766e"), bag = Color("fbbf24"), acc = Color("ccfbf1"),
				hair_style = "bob", hat = "fishbowl", extra = "tank", eyes = Color("1a1210"),
				outfits = [{top = Color("ec4899"), bottom = Color("831843"), shoe = Color("fde047")}, {top = Color("6366f1"), bottom = Color("312e81")}]}
		_:
			return {name = "Cinder", scale = 1.02, skin = Color("b07a55"), hair = Color("3f1d0b"), top = Color("57534e"), top2 = Color("d9a441"),
				bottom = Color("292524"), shoe = Color("44403c"), shoe2 = Color("ff4d1a"), bag = Color("8c5a3c"), acc = Color("ff7b39"),
				hair_style = "spiky", hat = "welder", extra = "apron", eyes = Color("1c1917"), glow_hands = true,
				outfits = [{top = Color("7f1d1d"), acc = Color("fde047")}, {top = Color("1e3a8a"), top2 = Color("93c5fd"), acc = Color("38bdf8")}]}
