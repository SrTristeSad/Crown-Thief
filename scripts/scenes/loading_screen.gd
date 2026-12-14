extends Control
## LoadingScreen — bridge between strategic / setup screens and game.tscn.
##
## Ports the design at .../screens/loading.jsx — large faction banner
## centerpiece, archive tip on the left, milestone log on the right, master
## progress bar + Compact-factions pip row across the bottom. Progress is
## driven by an internal timer (LOAD_DURATION) since real scene-load happens
## in a single change_scene_to_file call at the end.

const LOAD_DURATION := 3.2  # seconds — the screen is mostly cosmetic

const COL_BG := Color("#0a0805")
const COL_INK := Color(0.078, 0.075, 0.060, 1.0)
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_MOSS := Color(0.420, 0.541, 0.290, 1.0)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

# Archive snippets — one is picked at random each load. Each tuple:
# (kicker label, body, attribution).
const TIPS: Array = [
	[
		"Compact lore · Year 0 → 214",
		"The Compact is not a peace treaty. It is a set of informal understandings between the Eight that the borders established by the Eight Wars are not worth re-litigating in major war. Held for two hundred and fourteen years.",
		"— Lothenor grove archive, copy 3 of 8",
	],
	[
		"Battlefield discipline",
		"The longbow is a slow weapon. It punishes the host that closes too eagerly and rewards the host that holds. The Dardanor line is built on this fact.",
		"— Captain's primer, Ulpian muster-house",
	],
	[
		"On gold",
		"Gold buys boots, boots buy ground, ground buys time. Reverse the order at your peril.",
		"— Skadar ledger appendix, year 198",
	],
	[
		"Of the Vault",
		"The Vault of the Old Crown was sealed by no one because no one will admit having sealed it. It opens, says the rumour, only to a banner of the eighth field.",
		"— Maugrad broadside, undated",
	],
	[
		"Throng wages",
		"A soldier idle costs nothing but bread. A soldier marching costs bread and silver. A soldier killed costs the realm a name.",
		"— Daorson throng-clerk's table",
	],
	[
		"Cold endurance",
		"A Granmar shieldwall thaws once per day, at noon, and reforms by dusk. Plan your assault for the hour between.",
		"— Sahanar field memo, year 211",
	],
]

# Milestone log lines — six rows that fill in sequence over LOAD_DURATION.
const MILESTONES: Array = [
	["Reading the wind",        "load · climate.tres"],
	["Sounding the river",      "load · salt_river.tres"],
	["Raising the keep",        "spawn · ulpian_keep"],
	["Marshalling the host",    "warm · 14 / 19 unit pools"],
	["Stitching banners",       "warm · 4 / 8 banner shaders"],
	["Striking the council bell", "wait · audio mix"],
]

# --- State ---
var _t: float = 0.0
var _milestone_bars: Array = []      # Array of [bar_fill, percent_label, line_kicker, log_label]
var _master_bar: ColorRect
var _master_label: Label
var _faction_pips: Array = []
var _has_routed: bool = false
var _player_id: StringName = &"dardanor"
var _factions: Dictionary = {}
var _faction_pip_entries: Array[Dictionary] = []


func _ready() -> void:
	_factions = FactionCatalogScript.faction_ui_map()
	_faction_pip_entries = FactionCatalogScript.faction_ui_entries()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player_id = FactionCatalogScript.normalize_faction_id(MapSession.selected_faction_design)
	if _player_id == &"":
		_player_id = &"dardanor"
	_build_background()
	_build_top_strip()
	_build_centerpiece()
	_build_tip_box()
	_build_milestone_log()
	_build_bottom_bar()
	set_process(true)


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Faded world map backdrop, very low alpha.
	var world := TextureRect.new()
	world.texture = load("res://maps/global/world.png")
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.modulate = Color(1, 1, 1, 0.12)
	add_child(world)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


func _build_top_strip() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 64
	hb.offset_bottom = 84
	add_child(hb)

	var left := Label.new()
	left.text = "LOADING MATCH"
	left.add_theme_font_size_override("font_size", 15)
	left.add_theme_color_override("font_color", COL_BONE_DIM)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)

	var right := Label.new()
	var fac: Dictionary = _factions.get(_player_id, _factions.get(&"dardanor", {}))
	var map_name := _resolve_map_display_name()
	right.text = "%s · %s" % [map_name.to_upper(), String(fac.name).to_upper()]
	right.add_theme_font_size_override("font_size", 15)
	right.add_theme_color_override("font_color", COL_BONE_DIM)
	hb.add_child(right)


func _resolve_map_display_name() -> String:
	if MapSession.selected_map_path != "":
		var stem: String = MapSession.selected_map_path.get_file().get_basename()
		var parts: PackedStringArray = stem.replace("-", "_").split("_")
		var out := ""
		for w in parts:
			if w.is_empty():
				continue
			out += " " + w.substr(0, 1).to_upper() + w.substr(1)
		return out.strip_edges()
	return "Forest Crossing"


func _build_centerpiece() -> void:
	var fac: Dictionary = _factions.get(_player_id, _factions.get(&"dardanor", {}))
	var card := Panel.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	card.offset_left = -320
	card.offset_right = 320
	card.offset_top = 130
	card.offset_bottom = 600
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(fac.field).darkened(0.4)
	sb.bg_color.a = 0.85
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", sb)
	add_child(card)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 56
	vb.offset_right = -56
	vb.offset_top = 32
	vb.offset_bottom = -32
	vb.add_theme_constant_override("separation", 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	var kicker := Label.new()
	kicker.text = "%s · %s" % [String(fac.name).to_upper(), String(fac.kicker).to_upper()]
	kicker.add_theme_font_size_override("font_size", 15)
	kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(kicker)

	var banner := _Banner.new()
	banner.field_color = Color(fac.field)
	banner.charge_color = Color(fac.charge)
	banner.accent_color = Color(fac.accent)
	banner.glyph = String(fac.glyph)
	banner.custom_minimum_size = Vector2(140, 200)
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(banner)

	var motto := Label.new()
	motto.text = "“%s”" % String(fac.motto)
	motto.add_theme_font_size_override("font_size", 22)
	motto.add_theme_color_override("font_color", COL_BONE_2)
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(motto)

	var attr := Label.new()
	attr.text = "— FIRST CLAUSE OF THE COMPACT"
	attr.add_theme_font_size_override("font_size", 15)
	attr.add_theme_color_override("font_color", COL_BONE_DIM)
	attr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(attr)


func _build_tip_box() -> void:
	var tip: Array = TIPS[randi() % TIPS.size()]
	var p := _make_panel(String(tip[0]), "FROM THE ARCHIVES")
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	p.offset_left = 64
	p.offset_top = -340
	p.offset_right = 64 + 700
	p.offset_bottom = -160
	add_child(p)

	var body: VBoxContainer = p.get_node("Body")
	var paragraph := Label.new()
	paragraph.text = String(tip[1])
	paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paragraph.add_theme_font_size_override("font_size", 16)
	paragraph.add_theme_color_override("font_color", COL_BONE_2)
	body.add_child(paragraph)

	var attr := Label.new()
	attr.text = String(tip[2])
	attr.add_theme_font_size_override("font_size", 15)
	attr.add_theme_color_override("font_color", COL_BONE_DIM)
	body.add_child(attr)


func _build_milestone_log() -> void:
	var p := _make_panel("Mustering the host", "BUILD · 0.4.7-ALPHA")
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.offset_left = -64 - 540
	p.offset_top = -340
	p.offset_right = -64
	p.offset_bottom = -160
	add_child(p)

	var body: VBoxContainer = p.get_node("Body")
	body.add_theme_constant_override("separation", 8)
	_milestone_bars.clear()
	for entry in MILESTONES:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		row.add_child(head)
		var label := Label.new()
		label.text = String(entry[0])
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", COL_BONE_DIM)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(label)
		var log := Label.new()
		log.text = String(entry[1])
		log.add_theme_font_size_override("font_size", 14)
		log.add_theme_color_override("font_color", COL_BONE_DIM)
		head.add_child(log)
		var pct := Label.new()
		pct.text = "0%"
		pct.add_theme_font_size_override("font_size", 15)
		pct.add_theme_color_override("font_color", COL_BRASS)
		pct.custom_minimum_size = Vector2(60, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(pct)

		# Track row.
		var track := Panel.new()
		track.custom_minimum_size = Vector2(0, 2)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = COL_OAK_LINE
		track.add_theme_stylebox_override("panel", tsb)
		row.add_child(track)
		var fill := ColorRect.new()
		fill.color = COL_BRASS
		fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fill.anchor_right = 0.0
		track.add_child(fill)

		body.add_child(row)
		_milestone_bars.append({"fill": fill, "track": track, "label": label, "pct": pct})


func _build_bottom_bar() -> void:
	var box := Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 64
	box.offset_right = -64
	box.offset_top = -130
	box.offset_bottom = -64
	add_child(box)

	var head := HBoxContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_bottom = 22
	box.add_child(head)
	var k := Label.new()
	k.text = "OVERALL"
	k.add_theme_font_size_override("font_size", 15)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(k)
	_master_label = Label.new()
	_master_label.text = "0%% · est. %d seconds" % int(LOAD_DURATION)
	_master_label.add_theme_font_size_override("font_size", 15)
	_master_label.add_theme_color_override("font_color", COL_BRASS)
	head.add_child(_master_label)

	# Master track.
	var track := Panel.new()
	track.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	track.offset_top = 30
	track.offset_bottom = 34
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = COL_OAK_LINE
	track.add_theme_stylebox_override("panel", tsb)
	box.add_child(track)
	_master_bar = ColorRect.new()
	_master_bar.color = COL_BRASS
	_master_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_master_bar.anchor_right = 0.0
	track.add_child(_master_bar)

	# Pip row + hint footer.
	var foot := HBoxContainer.new()
	foot.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	foot.offset_top = 50
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)

	_faction_pips.clear()
	for f in _faction_pip_entries:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(8, 8)
		pip.color = Color(0, 0, 0, 0)  # Filled in _process.
		# Diamond-shape hint via square; rotation looks wrong on small ColorRect,
		# so we just use a small charge-color square.
		pip.set_meta("charge", Color(f.charge))
		foot.add_child(pip)
		_faction_pips.append({"id": StringName(f.id), "node": pip})

	var pip_label := Label.new()
	pip_label.text = "0 / 8 BANNERS LOADED"
	pip_label.add_theme_font_size_override("font_size", 15)
	pip_label.add_theme_color_override("font_color", COL_BONE_DIM)
	pip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pip_label.name = "PipLabel"
	foot.add_child(pip_label)

	var hint := Label.new()
	hint.text = "PRESS ESC TO CANCEL"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", COL_BONE_DIM)
	foot.add_child(hint)


func _make_panel(title: String, kicker: String) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.92)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.name = "Body"
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 18
	vb.offset_right = -18
	vb.offset_top = 14
	vb.offset_bottom = -14
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", COL_BONE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var k := Label.new()
	k.text = kicker
	k.add_theme_font_size_override("font_size", 14)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	head.add_child(k)
	var sep := ColorRect.new()
	sep.color = COL_OAK_LINE
	sep.custom_minimum_size = Vector2(0, 1)
	vb.add_child(sep)
	return p


func _process(delta: float) -> void:
	_t += delta
	var t01: float = clamp(_t / LOAD_DURATION, 0.0, 1.0)
	# Master bar.
	if _master_bar != null:
		_master_bar.anchor_right = t01
	if _master_label != null:
		var remaining: float = max(0.0, LOAD_DURATION - _t)
		_master_label.text = "%d%% · est. %d second%s" % [
			int(t01 * 100.0), int(ceil(remaining)), "" if int(ceil(remaining)) == 1 else "s"
		]
	# Milestone bars — each row fills sequentially over its slice of total.
	var n: int = _milestone_bars.size()
	for i in range(n):
		var slice_start: float = float(i) / float(n)
		var slice_end: float = float(i + 1) / float(n)
		var local: float = clamp((t01 - slice_start) / max(0.001, slice_end - slice_start), 0.0, 1.0)
		var entry: Dictionary = _milestone_bars[i]
		(entry.fill as ColorRect).anchor_right = local
		(entry.fill as ColorRect).color = COL_MOSS if local >= 1.0 else COL_BRASS
		(entry.label as Label).add_theme_color_override(
			"font_color", COL_BONE if local > 0.0 else COL_BONE_DIM
		)
		(entry.pct as Label).text = "✓ done" if local >= 1.0 else "%d%%" % int(local * 100.0)
		(entry.pct as Label).add_theme_color_override(
			"font_color", COL_MOSS if local >= 1.0 else COL_BRASS
		)
	# Faction pips light up over time. Player + foe first, then the rest.
	var pip_count: int = _faction_pips.size()
	var lit_target: int = int(round(t01 * pip_count))
	# Reorder so player + Mirgath/Dardanor (canonical foe) lead.
	var ordered: Array = _faction_pips.duplicate()
	ordered.sort_custom(func(a, b):
		var rank_a: int = _pip_rank(a.id)
		var rank_b: int = _pip_rank(b.id)
		return rank_a < rank_b
	)
	for i in range(pip_count):
		var entry: Dictionary = ordered[i]
		var on: bool = i < lit_target
		var ring: Color = entry.node.get_meta("charge")
		entry.node.color = ring if on else Color(ring.r, ring.g, ring.b, 0.18)
	var pip_label_node: Node = find_child("PipLabel", true, false)
	if pip_label_node is Label:
		(pip_label_node as Label).text = "%d / 8 BANNERS LOADED" % lit_target
	# Done — route to game.
	if t01 >= 1.0 and not _has_routed:
		_has_routed = true
		set_process(false)
		_route_to_game()


func _pip_rank(id: StringName) -> int:
	if id == _player_id:
		return 0
	if id == &"mirgath" or id == &"dardanor":
		return 1
	return 2


func _route_to_game() -> void:
	SceneTransition.go("res://scenes/game.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			SceneTransition.go("res://scenes/main_menu.tscn")
			get_viewport().set_input_as_handled()


# --- Banner widget (inner class) — same draw style as faction_select. ---


class _Banner:
	extends Control
	var field_color: Color = Color.WHITE
	var charge_color: Color = Color.BLACK
	var accent_color: Color = Color.WHITE
	var glyph: String = "chevron"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var notch: float = h * 0.10
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(0, 0),
			Vector2(w, 0),
			Vector2(w, h - notch),
			Vector2(w * 0.5, h),
			Vector2(0, h - notch),
		])
		draw_colored_polygon(pts, field_color)
		var line_pts := pts.duplicate()
		line_pts.append(pts[0])
		draw_polyline(line_pts, accent_color, 1.5, true)
		draw_rect(Rect2(0, 0, w, max(2.0, h * 0.04)), accent_color)
		var cx: float = w * 0.5
		var cy: float = h * 0.45
		var r: float = min(w, h) * 0.28
		match glyph:
			"chevron":
				var top := Vector2(cx, cy - r)
				var l := Vector2(cx - r, cy + r * 0.4)
				var rr := Vector2(cx + r, cy + r * 0.4)
				var ml := Vector2(cx - r * 0.45, cy + r * 0.55)
				var mr := Vector2(cx + r * 0.45, cy + r * 0.55)
				draw_colored_polygon(PackedVector2Array([top, rr, mr, ml, l]), charge_color)
			"sun":
				draw_circle(Vector2(cx, cy), r * 0.9, charge_color)
				for i in range(8):
					var a: float = i * PI / 4.0
					var p1 := Vector2(cx + cos(a) * r, cy + sin(a) * r)
					var p2 := Vector2(cx + cos(a) * r * 1.45, cy + sin(a) * r * 1.45)
					draw_line(p1, p2, charge_color, max(1.5, r * 0.10))
			"oak":
				var top2 := Vector2(cx, cy - r * 1.1)
				var bl := Vector2(cx - r, cy + r * 0.7)
				var br := Vector2(cx + r, cy + r * 0.7)
				draw_colored_polygon(PackedVector2Array([top2, br, bl]), charge_color)
				draw_rect(Rect2(cx - r * 0.15, cy + r * 0.5, r * 0.3, r * 0.55), charge_color)
			"circle":
				draw_circle(Vector2(cx, cy), r, charge_color)
				draw_arc(Vector2(cx, cy), r * 0.55, 0, TAU, 32, accent_color, max(1.0, r * 0.08))
			"disc":
				draw_circle(Vector2(cx, cy), r, charge_color)
			"antler":
				var stem_top := Vector2(cx, cy - r * 0.9)
				var stem_bot := Vector2(cx, cy + r * 0.6)
				draw_line(stem_top, stem_bot, charge_color, max(2.0, r * 0.18))
				for sgn in [-1.0, 1.0]:
					var p_a := Vector2(cx, cy - r * 0.5)
					var p_b := Vector2(cx + sgn * r * 0.7, cy - r * 0.9)
					var p_c := Vector2(cx + sgn * r * 1.0, cy - r * 0.3)
					draw_line(p_a, p_b, charge_color, max(2.0, r * 0.14))
					draw_line(p_b, p_c, charge_color, max(2.0, r * 0.14))
			"cog":
				draw_circle(Vector2(cx, cy), r, charge_color)
				for i in range(8):
					var a2: float = i * PI / 4.0
					var tooth := Rect2(
						cx + cos(a2) * r - r * 0.18,
						cy + sin(a2) * r - r * 0.18,
						r * 0.36, r * 0.36
					)
					draw_rect(tooth, charge_color)
				draw_circle(Vector2(cx, cy), r * 0.35, field_color)
			"paw":
				draw_circle(Vector2(cx, cy + r * 0.2), r * 0.75, charge_color)
				for i in range(4):
					var a3: float = -PI * 0.85 + i * (PI * 0.7 / 3.0)
					draw_circle(Vector2(cx + cos(a3) * r * 0.85, cy + sin(a3) * r * 0.85), r * 0.28, charge_color)
			_:
				draw_circle(Vector2(cx, cy), r * 0.7, charge_color)
