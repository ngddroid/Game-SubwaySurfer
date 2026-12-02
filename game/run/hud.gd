class_name RunHud
extends CanvasLayer
## The in-run HUD (docs/MASTER_GAME_PLAN.md §8.11), drawn by Godot so it stays in sync with the run.
## Base canvas is 720 x 1600 (stretch mode canvas_items, aspect expand); offsets respect the display's safe area.

signal pause_pressed

const FONT_DISPLAY := preload("res://fonts/LilitaOne.ttf")
const FONT_BODY := preload("res://fonts/Nunito.ttf")

var root: Control
var score_lbl: Label
var mult_lbl: Label
var coin_lbl: Label
var dist_lbl: Label
var rush_lbl: Label
var ticket: PanelContainer
var dizzy_bar: ProgressBar
var drop_chip: PanelContainer
var drop_lbl: Label
var cushion_lbl: Label
var _slots: Array = []           # bottom slot first
var _stack_pop := 0.0
var _shown_stack := -1           # HUD widgets only change when their value does (re-styling every frame cost frames)
var _shown_cushion := -1
var _shown_drop := ""
var _shown_drop_col := Color.TRANSPARENT
var _shown_mult := -1
var _shown_coins := -1
var _shown_rush := ""
var banner: Label
var sub_banner: Label
var hint: Label
var combo_bar: HBoxContainer
var power_box: VBoxContainer
var crate_lbl: Label
var ghost_lbl: Label
var contract_pill: PanelContainer
var contract_lbl: Label
var contract_bar: ProgressBar
var pause_btn: Button
var debug_lbl: Label
var _power_rows := {}
var _shown_score := 0.0
var _coin_pop := 0.0
var _banner_t := 0.0
var _hint_t := 0.0
var accent := Color("2fc6c0")
const INK := Color("3b2a1a")
const PAPER := Color("fff1d6")
const MARIGOLD := Color("ffb020")
const TEAL := Color("1f8f8a")
const PARCEL_COLS := [Color("d9a066"), Color("e5487a"), Color("c9ced6"), Color("ffa41b")]

func _ready() -> void:
	# v3 layout (docs/MASTER_PLAN_V3.md V5): a paper delivery ticket top-left, pause top-right with the tips under it,
	# the next-drop arrow top-centre, the Head-Load gauge (your multiplier) down the left edge, crates bottom-right.
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var top := _safe_top()
	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.add_theme_font_override("font", FONT_DISPLAY)
	pause_btn.add_theme_font_size_override("font_size", 40)
	pause_btn.add_theme_color_override("font_color", PAPER)
	pause_btn.add_theme_stylebox_override("normal", _round_box(Color(INK, 0.8), 46, PAPER))
	pause_btn.add_theme_stylebox_override("pressed", _round_box(Color(INK, 0.95), 46, PAPER))
	pause_btn.add_theme_stylebox_override("hover", _round_box(Color(INK, 0.8), 46, PAPER))
	pause_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	pause_btn.anchor_left = 1.0
	pause_btn.anchor_right = 1.0
	pause_btn.offset_left = -120
	pause_btn.offset_right = -28
	pause_btn.offset_top = top + 22
	pause_btn.offset_bottom = top + 114
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	root.add_child(pause_btn)
	# on the phone the app draws the pause button (touches go to the Compose layer)
	pause_btn.visible = not Bridge.is_native()
	# delivery ticket (top left): score, Rush tier and distance on paper
	ticket = PanelContainer.new()
	var tsb := _round_box(PAPER, 10, MARIGOLD, 0)
	tsb.border_width_left = 10
	tsb.border_color = MARIGOLD
	tsb.set_corner_radius_all(10)
	tsb.shadow_color = Color(0, 0, 0, 0.3)
	tsb.shadow_size = 6
	tsb.shadow_offset = Vector2(0, 4)
	ticket.add_theme_stylebox_override("panel", tsb)
	ticket.position = Vector2(26, top + 22)
	ticket.custom_minimum_size = Vector2(300, 0)
	ticket.rotation = -0.02
	ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ticket)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -8)
	ticket.add_child(tv)
	var cap := _ink_label("DELIVERY TICKET", 20, Color(INK, 0.55), FONT_BODY)
	tv.add_child(cap)
	score_lbl = _ink_label("0", 56, INK)
	tv.add_child(score_lbl)
	rush_lbl = _ink_label("RUSH 1", 26, TEAL, FONT_BODY)
	dist_lbl = rush_lbl
	tv.add_child(rush_lbl)
	# dizzy timer (after a stumble): a thin orange bar under the ticket
	dizzy_bar = ProgressBar.new()
	dizzy_bar.show_percentage = false
	dizzy_bar.position = Vector2(30, top + 178)
	dizzy_bar.custom_minimum_size = Vector2(250, 12)
	dizzy_bar.size = Vector2(250, 12)
	dizzy_bar.add_theme_stylebox_override("background", _round_box(Color(0, 0, 0, 0.35), 6))
	dizzy_bar.add_theme_stylebox_override("fill", _round_box(Color("ff8a1f"), 6))
	dizzy_bar.visible = false
	root.add_child(dizzy_bar)
	# tips (coins) under the pause button
	var coin_panel := PanelContainer.new()
	coin_panel.add_theme_stylebox_override("panel", _round_box(Color(INK, 0.7), 22))
	coin_panel.anchor_left = 1.0
	coin_panel.anchor_right = 1.0
	coin_panel.offset_left = -230
	coin_panel.offset_right = -26
	coin_panel.offset_top = top + 128
	coin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(coin_panel)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_END
	coin_panel.add_child(crow)
	coin_lbl = _label("0", 40, Color("ffe08a"))
	crow.add_child(coin_lbl)
	crow.add_child(_coin_icon())
	# next doorstep drop (top centre)
	drop_chip = PanelContainer.new()
	drop_chip.add_theme_stylebox_override("panel", _round_box(Color(INK, 0.72), 26, PAPER, 3))
	drop_chip.anchor_left = 0.5
	drop_chip.anchor_right = 0.5
	drop_chip.offset_left = -110
	drop_chip.offset_right = 110
	drop_chip.offset_top = top + 210
	drop_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_chip.visible = false
	root.add_child(drop_chip)
	drop_lbl = _label("", 34, PAPER)
	drop_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drop_chip.add_child(drop_lbl)
	# Head-Load gauge (left edge): eight parcel slots filled from the bottom, the multiplier on top
	var gauge := VBoxContainer.new()
	gauge.position = Vector2(22, top + 250)
	gauge.add_theme_constant_override("separation", 6)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(gauge)
	mult_lbl = _label("x1", 44, MARIGOLD)
	gauge.add_child(mult_lbl)
	_slots.clear()
	for i in RunSim.MAX_STACK:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(64, 34)
		slot.add_theme_stylebox_override("panel", _round_box(Color(0, 0, 0, 0.3), 7, Color(PAPER, 0.5), 2))
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gauge.add_child(slot)
		_slots.push_front(slot)
	cushion_lbl = _label("CUSHION", 20, Color("7ee8a8"), FONT_BODY)
	gauge.add_child(cushion_lbl)
	# ghost race status (N20)
	ghost_lbl = _label("", 28, Color("bfe3ff"), FONT_BODY)
	ghost_lbl.anchor_left = 0.5
	ghost_lbl.anchor_right = 0.5
	ghost_lbl.offset_left = -200
	ghost_lbl.offset_right = 200
	ghost_lbl.offset_top = top + 290
	ghost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ghost_lbl.visible = false
	root.add_child(ghost_lbl)
	# Delivery Contract badge (docs/MASTER_PLAN_V2.md N17), right column under the tips
	contract_pill = PanelContainer.new()
	contract_pill.add_theme_stylebox_override("panel", _round_box(Color(INK, 0.7), 22, MARIGOLD, 3))
	contract_pill.anchor_left = 1.0
	contract_pill.anchor_right = 1.0
	contract_pill.offset_left = -270
	contract_pill.offset_right = -26
	contract_pill.offset_top = top + 214
	contract_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contract_pill.visible = false
	root.add_child(contract_pill)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	contract_pill.add_child(cv)
	contract_lbl = _label("", 25, Color.WHITE, FONT_BODY)
	cv.add_child(contract_lbl)
	contract_bar = ProgressBar.new()
	contract_bar.show_percentage = false
	contract_bar.custom_minimum_size = Vector2(200, 10)
	contract_bar.add_theme_stylebox_override("background", _round_box(Color(1, 1, 1, 0.2), 5))
	contract_bar.add_theme_stylebox_override("fill", _round_box(MARIGOLD, 5))
	cv.add_child(contract_bar)
	# banners
	banner = _label("", 86, Color.WHITE)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.anchor_left = 0.0
	banner.anchor_right = 1.0
	banner.offset_top = 470
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.pivot_offset = Vector2(360, 50)
	banner.modulate.a = 0.0
	root.add_child(banner)
	sub_banner = _label("", 38, MARIGOLD)
	sub_banner.anchor_left = 0.0
	sub_banner.anchor_right = 1.0
	sub_banner.offset_top = 580
	sub_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_banner.modulate.a = 0.0
	root.add_child(sub_banner)
	hint = _label("", 46, Color.WHITE)
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -560
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.offset_left = 40
	hint.offset_right = -40
	hint.modulate.a = 0.0
	root.add_child(hint)
	# power-up timers (right column)
	power_box = VBoxContainer.new()
	power_box.anchor_left = 1.0
	power_box.anchor_right = 1.0
	power_box.offset_left = -210
	power_box.offset_right = -26
	power_box.offset_top = top + 330
	power_box.add_theme_constant_override("separation", 12)
	power_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(power_box)
	# shave combo meter (bottom centre)
	combo_bar = HBoxContainer.new()
	combo_bar.anchor_left = 0.5
	combo_bar.anchor_right = 0.5
	combo_bar.anchor_top = 1.0
	combo_bar.anchor_bottom = 1.0
	combo_bar.offset_left = -150
	combo_bar.offset_right = 150
	combo_bar.offset_top = -150
	combo_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	combo_bar.add_theme_constant_override("separation", 10)
	combo_bar.modulate.a = 0.0
	for i in 5:
		var seg := Panel.new()
		seg.custom_minimum_size = Vector2(48, 16)
		seg.add_theme_stylebox_override("panel", _round_box(Color(1, 1, 1, 0.25), 8))
		combo_bar.add_child(seg)
	root.add_child(combo_bar)
	# Restock Crates (G6), bottom right
	crate_lbl = _label("", 28, PAPER, FONT_BODY)
	crate_lbl.anchor_left = 1.0
	crate_lbl.anchor_right = 1.0
	crate_lbl.anchor_top = 1.0
	crate_lbl.anchor_bottom = 1.0
	crate_lbl.offset_left = -330
	crate_lbl.offset_right = -30
	crate_lbl.offset_top = -120
	crate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(crate_lbl)
	debug_lbl = _label("", 22, Color(1, 1, 1, 0.8), FONT_BODY)
	debug_lbl.anchor_top = 1.0
	debug_lbl.anchor_bottom = 1.0
	debug_lbl.offset_left = 20
	debug_lbl.offset_top = -46
	root.add_child(debug_lbl)

func _safe_top() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	var vp := get_viewport().get_visible_rect().size
	return float(safe.position.y) * vp.y / float(win.y)

func _label(text: String, size: int, col: Color, font: Font = FONT_DISPLAY) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = maxi(4, size / 7)
	ls.outline_color = Color(0.04, 0.05, 0.12, 0.85)
	ls.shadow_size = 2
	ls.shadow_color = Color(0, 0, 0, 0.35)
	ls.shadow_offset = Vector2(0, 4)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Dark text on the paper ticket (no outline).
func _ink_label(text: String, size: int, col: Color, font: Font = FONT_DISPLAY) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = col
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _round_box(bg: Color, radius: int, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if bw > 0 or border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(maxi(bw, 3))
	sb.anti_aliasing = true
	return sb

func _coin_icon() -> Control:
	var c := Panel.new()
	c.custom_minimum_size = Vector2(40, 40)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ffc928")
	sb.set_corner_radius_all(20)
	sb.border_color = Color("ff9a1a")
	sb.set_border_width_all(5)
	c.add_theme_stylebox_override("panel", sb)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func set_accent(c: Color) -> void:
	accent = c

func show_run_ui(on: bool) -> void:
	root.visible = on
	_shown_stack = -1
	_shown_mult = -1
	_shown_coins = -1
	_shown_rush = ""
	_shown_drop = ""
	if not on:
		ghost_lbl.visible = false

func ghost_status(name: String, ahead: float, alive: bool) -> void:
	ghost_lbl.visible = true
	if not alive:
		ghost_lbl.text = "Beat %s!" % name
	elif ahead > 1.0:
		ghost_lbl.text = "%s +%d m ahead" % [name, int(ahead)]
	else:
		ghost_lbl.text = "You lead %s by %d m" % [name, int(-ahead)]

# ------------------------------------------------------------------ per frame

func update(sim: RunSim, dt: float) -> void:
	_shown_score = lerpf(_shown_score, sim.score, clampf(dt * 12.0, 0.0, 1.0))
	if absf(_shown_score - sim.score) < 1.0:
		_shown_score = sim.score
	score_lbl.text = _fmt(int(_shown_score))
	var m := sim.score_multiplier()
	if m != _shown_mult:
		_shown_mult = m
		mult_lbl.text = "x%d" % m
	if sim.coins != _shown_coins:
		_shown_coins = sim.coins
		coin_lbl.text = _fmt(sim.coins)
	var rt := "RUSH %d  ·  %s m" % [sim.tier, _fmt(int(sim.dp) / 10 * 10)]
	if rt != _shown_rush:
		_shown_rush = rt
		rush_lbl.text = rt
	_coin_pop = maxf(0.0, _coin_pop - dt * 4.0)
	coin_lbl.scale = Vector2.ONE * (1.0 + _coin_pop * 0.25)
	# Head-Load gauge
	_stack_pop = maxf(0.0, _stack_pop - dt * 3.0)
	mult_lbl.scale = Vector2.ONE * (1.0 + _stack_pop * 0.3)
	if sim.stack != _shown_stack:
		_shown_stack = sim.stack
		for i in _slots.size():
			var slot: Panel = _slots[i]
			var sb := slot.get_theme_stylebox("panel") as StyleBoxFlat
			sb.bg_color = PARCEL_COLS[i % PARCEL_COLS.size()] if i < sim.stack else Color(0, 0, 0, 0.3)
		var cu := 1 if sim.stack >= RunSim.CUSHION_MIN else 0
		if cu != _shown_cushion:
			_shown_cushion = cu
			cushion_lbl.modulate.a = float(cu)
	var dz := sim.stumble_t > 0.0 and sim.alive
	if dizzy_bar.visible != dz:
		dizzy_bar.visible = dz
	if dz:
		dizzy_bar.value = roundf(100.0 * sim.dizzy())
	# next doorstep drop
	var next: TrackGen.Pickup = null
	for pk: TrackGen.Pickup in sim.live_pickups:
		if pk.kind == "drop" and not pk.taken and pk.d > sim.dp and (next == null or pk.d < next.d):
			next = pk
	var show_drop := next != null and next.d - sim.dp < 160.0 and sim.alive
	if drop_chip.visible != show_drop:
		drop_chip.visible = show_drop
	if show_drop:
		var dd := int(next.d - sim.dp)
		var lane_ok := sim.lane == next.lane
		var txt := ("◀ %d m" % dd) if next.lane == 0 else ("%d m ▶" % dd)
		if txt != _shown_drop:
			_shown_drop = txt
			drop_lbl.text = txt
		var col := Color("7ee8a8") if lane_ok else (PAPER if sim.stack > 0 else Color(PAPER, 0.5))
		if col != _shown_drop_col:
			_shown_drop_col = col
			drop_lbl.label_settings.font_color = col
	# power-up timers
	for k: String in sim.powers.keys():
		if not _power_rows.has(k):
			_power_rows[k] = _power_row(k)
		var row: Control = _power_rows[k]
		var bar: ProgressBar = row.get_node("Bar")
		bar.value = 100.0 * float(sim.powers[k]) / maxf(float(sim.power_len.get(k, 1.0)), 0.01)
	for k: String in _power_rows.keys():
		if not sim.powers.has(k):
			(_power_rows[k] as Control).queue_free()
			_power_rows.erase(k)
	# combo meter
	var show_combo := sim.combo > 0 or sim.comet > 0.0
	combo_bar.modulate.a = lerpf(combo_bar.modulate.a, 1.0 if show_combo else 0.0, clampf(dt * 8.0, 0.0, 1.0))
	for i in 5:
		var seg: Panel = combo_bar.get_child(i)
		var on := i < sim.combo or sim.comet > 0.0
		(seg.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("7cf7ff") if on else Color(1, 1, 1, 0.25)
	var ct := ("CRATES x%d · double-tap" % sim.crates) if sim.crates > 0 and sim.stack < RunSim.MAX_STACK else ""
	if ct != crate_lbl.text:
		crate_lbl.text = ct
	contract_pill.visible = not sim.contract.is_empty()
	if contract_pill.visible:
		var names := {chai = "HOT CHAI", mithai = "SWEET BOX", bangles = "GLASS BANGLES", marigold = "MARIGOLDS", kite = "KITE STRING"}
		var pr: Array = sim.contract_progress()
		var head: String = names.get(str(sim.contract.get("kind", "")), "CONTRACT")
		match sim.contract_state:
			"done":
				contract_lbl.text = head + "  ✓ DELIVERED"
			"fail":
				contract_lbl.text = head + "  ✗ missed"
			_:
				contract_lbl.text = "%s  %s" % [head, pr[0]]
		contract_bar.value = 100.0 * float(pr[1])
	# banners fade
	if _banner_t > 0.0:
		_banner_t -= dt
		var a := clampf(_banner_t / 0.35, 0.0, 1.0)
		banner.modulate.a = a
		sub_banner.modulate.a = a
	if _hint_t > 0.0:
		_hint_t -= dt
		hint.modulate.a = clampf(_hint_t / 0.3, 0.0, 1.0)

func _power_row(k: String) -> Control:
	var names := {magnet = "MAGNET", glider = "KITE", dash = "DASH", twine = "LUCKY TWINE", time = "SLOW-MO"}
	var cols := {magnet = Color("ef4444"), glider = Color("38bdf8"), dash = Color("fb923c"), twine = Color("ff6b5e"), time = Color("a78bfa")}
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(names.get(k, k.to_upper()), 26, cols.get(k, Color.WHITE))
	box.add_child(l)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(170, 14)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.4)
	bg.set_corner_radius_all(7)
	var fg := StyleBoxFlat.new()
	fg.bg_color = cols.get(k, Color.WHITE)
	fg.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	power_box.add_child(box)
	return box

func on_event(e: Dictionary) -> void:
	match e.t:
		"coin":
			_coin_pop = 1.0
		"tier":
			show_banner("RUSH %d!" % e.tier, "Faster! Keep going!", accent)
		"shave":
			show_banner("SHAVE!" if e.n <= 1 else "SHAVE x%d" % e.n, "", Color("7cf7ff"), 0.8)
		"comet":
			show_banner("COMET MODE!", "x2 score - smash through!", Color("ffd166"))
		"deliver":
			_stack_pop = 1.0
			show_banner("DELIVERED!" if e.streak < 3 else "DROP STREAK x%d" % e.streak, "+%d tip" % e.tip, Color("34d399"), 0.9)
		"drop_miss":
			if e.get("empty", false):
				show_banner("NO PARCEL!", "Grab parcels to deliver", Color(PAPER, 0.9), 0.8)
		"parcel":
			_stack_pop = 1.0
			if e.get("full", false):
				show_banner("STACK FULL!", "Deliver to make room", MARIGOLD, 0.7)
		"restock":
			_stack_pop = 1.0
			show_banner("RESTOCK!", "+3 parcels", MARIGOLD, 0.9)
		"cushion":
			_stack_pop = 1.0
			show_banner("CUSHIONED!", "The parcels broke your fall", Color("7ee8a8"), 1.2)
		"bounce":
			pass
		"power":
			var names := {magnet = "STAR MAGNET", glider = "KITE GLIDE", dash = "COMET DASH", twine = "LUCKY TWINE", time = "TIME BUBBLE"}
			show_banner(names.get(e.kind, "POWER UP"), "", Color("ffd166"), 1.0)
		"gem":
			show_banner("GEM!", "", Color("22d3ee"), 0.8)
		"shield_pop":
			show_banner("SAVED!", "", Color.WHITE, 0.8)
		"stumble":
			_stack_pop = 1.0
			show_banner("WOBBLE!", ("-%d parcels · careful!" % e.lost) if e.get("lost", 0) > 0 else "Dizzy - careful!", Color("ff8a1f"), 1.0)
		"splash":
			if e.n >= 2:
				show_banner("SPLASH x%d" % e.n, "", Color("7dd3fc"), 0.7)
		"splash_bonus":
			show_banner("PUDDLE PRO!", "+15 coins", Color("7dd3fc"), 1.0)
		"contract":
			if e.ok:
				show_banner("DELIVERED!", "Contract complete", Color("34d399"), 1.6)
			else:
				show_banner("OH NO!", "Contract missed - keep running!", Color("ff8a1f"), 1.3)
		"bump":
			show_banner("OOPS!", "", Color.WHITE, 0.5)
		"finish":
			show_banner("FINISH!", "Chai break well spent" if e.mode == "sprint" else "What a ride", Color("ffd166"), 2.0)

func show_banner(text: String, sub: String, col: Color, secs := 1.4) -> void:
	banner.text = text
	banner.label_settings.font_color = col
	sub_banner.text = sub
	_banner_t = secs
	banner.modulate.a = 1.0
	sub_banner.modulate.a = 1.0
	banner.scale = Vector2.ONE * 1.35
	var tw := create_tween()
	tw.tween_property(banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func show_hint(text: String, secs := 1.6) -> void:
	hint.text = text
	_hint_t = secs
	hint.modulate.a = 1.0

static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
