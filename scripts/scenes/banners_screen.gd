extends Control
## Banners — per-faction wiki.
##
## Two views inside one scene:
##   1. Index. 4×2 grid of large banner cards covering all eight factions.
##   2. Detail. Hero header + Lore/Profile/Tactical-hook tri-column + tab
##      strip + 6-card roster grid, modelled on the Stitch
##      faction_detail_*/code.html pages bundled in
##      docs/stitch_godot_tactical_rts/.
##
## Distinct from Codex (cross-faction lore + calendar) and Faction Select
## (picks a banner for a match). Banners is the encyclopedia entry per
## faction.

const COL_BG := Color("#0a0805")
const COL_INK := Color(0.078, 0.075, 0.060, 1.0)
const COL_OAK := Color(0.165, 0.137, 0.106, 1.0)
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")
const FactionLoreCatalogScript := preload("res://scripts/data/faction_lore_catalog.gd")

const TABS: Array = ["Lore", "Units", "Structures", "Tactics", "History"]
const SHARED_STRUCTURES: Array[Dictionary] = [
	{"id": &"keep", "label": "Keep", "value": "Command, builders, heroes, defeat condition"},
	{"id": &"farm", "label": "Farm", "value": "100g, 5s build, explicit food-economy drop-off loop"},
	{"id": &"mine", "label": "Mine", "value": "250g, 8s build, explicit gold-economy drop-off loop"},
	{"id": &"barracks", "label": "Barracks", "value": "200g, melee roster and some hero gates"},
	{"id": &"archery", "label": "Archery", "value": "250g, ranged roster and precision research"},
	{"id": &"stable", "label": "Stable", "value": "350g, cavalry roster and mobility research"},
	{"id": &"tower", "label": "Watchtower", "value": "250g, defense, tier upgrades, ultimate gates"},
]

# --- View state ---
var _detail_id: StringName = &""  # empty == index view
var _active_detail_tab: String = "Lore"
var _factions_order: Array[StringName] = []
var _factions: Dictionary = {}


func _ready() -> void:
	_factions_order = FactionCatalogScript.faction_ids()
	_factions = FactionCatalogScript.faction_ui_map()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_repaint()


func _repaint() -> void:
	for c in get_children():
		c.queue_free()
	_build_background()
	if _detail_id == &"":
		_build_index()
	else:
		_build_detail(_detail_id)


# --- Background ---


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var world := TextureRect.new()
	world.texture = load("res://maps/global/world.png")
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.modulate = Color(1, 1, 1, 0.10)
	add_child(world)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


# --- Index view (8-card grid) ---


func _build_index() -> void:
	# Header.
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 32
	hb.offset_bottom = 96
	add_child(hb)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)
	var k := Label.new()
	k.text = "BANNERS · WIKI OF THE EIGHT"
	k.add_theme_font_size_override("font_size", 15)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	left.add_child(k)
	var t := Label.new()
	t.text = "Take any banner. Read its history."
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", COL_BONE)
	left.add_child(t)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	hb.add_child(actions)
	var meta := Label.new()
	meta.text = "8 FACTIONS · YEAR 214 OF THE COMPACT"
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", COL_BONE_DIM)
	actions.add_child(meta)
	var back := Button.new()
	back.text = "← Menu"
	back.flat = true
	back.add_theme_color_override("font_color", COL_BONE_DIM)
	back.add_theme_color_override("font_hover_color", COL_BONE)
	back.pressed.connect(_on_menu)
	actions.add_child(back)

	# 4×2 grid.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 64
	grid.offset_right = -64
	grid.offset_top = 130
	grid.offset_bottom = -64
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	add_child(grid)
	for fid in _factions_order:
		grid.add_child(_make_index_card(fid))


func _make_index_card(fid: StringName) -> Button:
	var f: Dictionary = _factions.get(fid, _factions.get(&"dardanor", {}))
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 280)
	btn.add_theme_stylebox_override("normal", _index_card_style(false, Color(f.charge)))
	btn.add_theme_stylebox_override("hover", _index_card_style(true, Color(f.charge)))
	btn.add_theme_stylebox_override("pressed", _index_card_style(true, Color(f.charge)))
	btn.pressed.connect(_open_detail.bind(fid))

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 18
	inner.offset_right = -18
	inner.offset_top = 18
	inner.offset_bottom = -18
	inner.add_theme_constant_override("separation", 12)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(inner)

	# Banner up top.
	var b := _Banner.new()
	b.field_color = Color(f.field)
	b.charge_color = Color(f.charge)
	b.accent_color = Color(f.accent)
	b.glyph = String(f.glyph)
	b.custom_minimum_size = Vector2(104, 144)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(b)

	var name_l := Label.new()
	name_l.text = String(f.short)
	name_l.add_theme_font_size_override("font_size", 26)
	name_l.add_theme_color_override("font_color", COL_BONE)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(name_l)

	var motto := Label.new()
	motto.text = "“%s”" % String(f.motto)
	motto.add_theme_font_size_override("font_size", 16)
	motto.add_theme_color_override("font_color", COL_BONE_2)
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(motto)

	var capital := Label.new()
	capital.text = "CAPITAL %s" % String(f.capital).to_upper()
	capital.add_theme_font_size_override("font_size", 11)
	capital.add_theme_color_override("font_color", COL_BONE_DIM)
	capital.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(capital)

	# Difficulty bar.
	var diff_box := VBoxContainer.new()
	diff_box.add_theme_constant_override("separation", 4)
	inner.add_child(diff_box)
	var dh := HBoxContainer.new()
	diff_box.add_child(dh)
	var dl := Label.new()
	dl.text = "DIFFICULTY"
	dl.add_theme_font_size_override("font_size", 11)
	dl.add_theme_color_override("font_color", COL_BONE_DIM)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(dl)
	var dv := Label.new()
	dv.text = String(f.diff_label).to_upper()
	dv.add_theme_font_size_override("font_size", 11)
	dv.add_theme_color_override("font_color", Color(f.charge))
	dh.add_child(dv)
	var track := Panel.new()
	track.custom_minimum_size = Vector2(0, 4)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = COL_OAK_LINE
	track.add_theme_stylebox_override("panel", tsb)
	var fill := ColorRect.new()
	fill.color = Color(f.charge)
	fill.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	fill.anchor_right = float(int(f.difficulty)) / 5.0
	track.add_child(fill)
	diff_box.add_child(track)

	return btn


func _index_card_style(hover: bool, charge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.118, 0.110, 0.086, 0.96) if hover else Color(0.098, 0.092, 0.072, 0.94)
	sb.border_color = charge if hover else COL_OAK_LINE
	var w: int = 2 if hover else 1
	sb.border_width_left = w
	sb.border_width_right = w
	sb.border_width_top = w
	sb.border_width_bottom = w
	return sb


# --- Detail view ---


func _build_detail(fid: StringName) -> void:
	var f: Dictionary = _factions.get(fid, _factions.get(&"dardanor", {}))
	# Hero header (top band).
	var hero := Panel.new()
	hero.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hero.offset_left = 0
	hero.offset_right = 0
	hero.offset_top = 0
	hero.offset_bottom = 320
	var hsb := StyleBoxFlat.new()
	var bg: Color = Color(f.field)
	bg.a = 0.55
	hsb.bg_color = bg
	hsb.border_color = Color(f.charge)
	hsb.border_color.a = 0.40
	hsb.border_width_bottom = 2
	hero.add_theme_stylebox_override("panel", hsb)
	add_child(hero)

	# Top action strip.
	var topbar := HBoxContainer.new()
	topbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	topbar.offset_left = 64
	topbar.offset_right = -64
	topbar.offset_top = 24
	topbar.offset_bottom = 56
	add_child(topbar)
	var k := Label.new()
	k.text = "BANNERS · YEAR 214 OF THE COMPACT"
	k.add_theme_font_size_override("font_size", 15)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topbar.add_child(k)
	var back := Button.new()
	back.text = "← All banners"
	back.flat = true
	back.add_theme_color_override("font_color", COL_BONE_DIM)
	back.add_theme_color_override("font_hover_color", COL_BONE)
	back.pressed.connect(_back_to_index)
	topbar.add_child(back)

	# Banner + name + motto inside hero band.
	var hero_row := HBoxContainer.new()
	hero_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hero_row.offset_left = 64
	hero_row.offset_right = -64
	hero_row.offset_top = 88
	hero_row.offset_bottom = 300
	hero_row.add_theme_constant_override("separation", 24)
	add_child(hero_row)

	var b := _Banner.new()
	b.field_color = Color(f.field)
	b.charge_color = Color(f.charge)
	b.accent_color = Color(f.accent)
	b.glyph = String(f.glyph)
	b.custom_minimum_size = Vector2(140, 200)
	hero_row.add_child(b)

	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.alignment = BoxContainer.ALIGNMENT_END
	meta.add_theme_constant_override("separation", 8)
	hero_row.add_child(meta)
	var caps := Label.new()
	caps.text = "CAPITAL %s · DIFFICULTY %s" % [
		String(f.capital).to_upper(), String(f.diff_label).to_upper()
	]
	caps.add_theme_font_size_override("font_size", 15)
	caps.add_theme_color_override("font_color", COL_BONE_DIM)
	meta.add_child(caps)
	var name_l := Label.new()
	name_l.text = String(f.name)
	name_l.add_theme_font_size_override("font_size", 56)
	name_l.add_theme_color_override("font_color", COL_BONE)
	meta.add_child(name_l)
	var motto := Label.new()
	motto.text = "“%s”" % String(f.motto)
	motto.add_theme_font_size_override("font_size", 22)
	motto.add_theme_color_override("font_color", COL_BONE_2)
	meta.add_child(motto)

	# Tab strip below hero.
	var tabs := HBoxContainer.new()
	tabs.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tabs.offset_left = 64
	tabs.offset_right = -64
	tabs.offset_top = 332
	tabs.offset_bottom = 372
	tabs.add_theme_constant_override("separation", 2)
	add_child(tabs)
	for tab_name in TABS:
		tabs.add_child(_make_tab_label(String(tab_name), Color(f.charge), String(tab_name) == _active_detail_tab))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	var deploy := _make_button("Deploy this banner →", true)
	deploy.pressed.connect(_deploy.bind(fid))
	tabs.add_child(deploy)

	# Body grid: lore (2/3) + command profile (1/3).
	var body := HBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 64
	body.offset_right = -64
	body.offset_top = 388
	body.offset_bottom = -260
	body.add_theme_constant_override("separation", 24)
	add_child(body)
	_build_banners_active_tab(body, f, fid)

	# Roster strip at the bottom.
	var roster_panel := _make_panel("Dardanor roster" if fid == &"dardanor" else "%s roster" % String(f.short), "SIX-CARD MUSTER")
	roster_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	roster_panel.offset_left = 64
	roster_panel.offset_right = -64
	roster_panel.offset_top = -240
	roster_panel.offset_bottom = -32
	add_child(roster_panel)
	var roster_body: VBoxContainer = roster_panel.get_node("Body")
	var roster_grid := GridContainer.new()
	roster_grid.columns = 6
	roster_grid.add_theme_constant_override("h_separation", 12)
	roster_grid.add_theme_constant_override("v_separation", 12)
	roster_body.add_child(roster_grid)
	for entry in (f.roster as Array):
		roster_grid.add_child(_make_unit_card(
			String(entry[0]), String(entry[1]), bool(entry[2]), Color(f.charge)
		))


func _build_banners_active_tab(body: HBoxContainer, f: Dictionary, fid: StringName) -> void:
	match _active_detail_tab:
		"Lore":
			_build_banners_lore_tab(body, f, fid)
		"Units":
			_build_banners_units_tab(body, f, fid)
		"Structures":
			_build_banners_structures_tab(body, f, fid)
		"Tactics":
			_build_banners_tactics_tab(body, f, fid)
		"History":
			_build_banners_history_tab(body, f, fid)
		_:
			_build_banners_lore_tab(body, f, fid)


func _build_banners_lore_tab(body: HBoxContainer, f: Dictionary, _fid: StringName) -> void:
	var lore := _make_panel("The %s legacy" % String(f.short), "LORE")
	lore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lore.size_flags_stretch_ratio = 2.0
	body.add_child(lore)
	var lore_body: VBoxContainer = lore.get_node("Body")
	lore_body.add_child(_make_wrapped_label(String(f.lore), 14, COL_BONE_2))
	_add_fact_rows(lore_body, [
		{"label": "Motto", "value": "“%s”" % String(f.motto)},
		{"label": "Capital", "value": String(f.capital)},
		{"label": "Signature", "value": String(f.signature)},
	], Color(f.charge))

	var col := _make_detail_side_column(body)
	col.add_child(_build_command_profile(f))
	col.add_child(_build_hook_card(f))


func _build_banners_units_tab(body: HBoxContainer, f: Dictionary, _fid: StringName) -> void:
	var roster := _make_panel("%s field roster" % String(f.short), "UNITS")
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster.size_flags_stretch_ratio = 2.0
	body.add_child(roster)
	var roster_body: VBoxContainer = roster.get_node("Body")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	roster_body.add_child(grid)
	var units: Dictionary = FactionCatalogScript.unit_definitions()
	for raw_id in (f.get("roster_unit_ids", []) as Array):
		var unit_data: Dictionary = units.get(StringName(raw_id), {})
		if not unit_data.is_empty():
			grid.add_child(_make_unit_detail_tile(unit_data, Color(f.charge)))

	var col := _make_detail_side_column(body)
	col.add_child(_build_command_profile(f))
	col.add_child(_build_signature_panel(f))


func _build_banners_structures_tab(body: HBoxContainer, f: Dictionary, fid: StringName) -> void:
	var structures := _make_panel("%s infrastructure" % String(f.short), "STRUCTURES")
	structures.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	structures.size_flags_stretch_ratio = 2.0
	body.add_child(structures)
	var structures_body: VBoxContainer = structures.get_node("Body")
	_add_fact_rows(structures_body, SHARED_STRUCTURES, Color(f.charge))
	var producer: Dictionary = FactionCatalogScript.signature_producer(fid)
	if not producer.is_empty():
		_add_fact_rows(structures_body, [
			{
				"label": "Elite producer",
				"value": "%s -> %s for %s" % [
					FactionLoreCatalogScript.building_display_name(StringName(producer.get("base", &""))),
					FactionLoreCatalogScript.building_display_name(StringName(producer.get("upgrade", &""))),
					String(f.signature),
				],
			},
		], Color(f.charge))

	var col := _make_detail_side_column(body)
	col.add_child(_build_signature_panel(f))
	col.add_child(_build_research_panel(fid, Color(f.charge)))


func _build_banners_tactics_tab(body: HBoxContainer, f: Dictionary, fid: StringName) -> void:
	var tactics := _make_panel("%s battle plan" % String(f.short), "TACTICS")
	tactics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tactics.size_flags_stretch_ratio = 2.0
	body.add_child(tactics)
	var tactics_body: VBoxContainer = tactics.get_node("Body")
	_add_fact_rows(tactics_body, FactionLoreCatalogScript.tactics_rows(fid), Color(f.charge))

	var col := _make_detail_side_column(body)
	col.add_child(_build_command_profile(f))
	col.add_child(_build_hook_card(f))


func _build_banners_history_tab(body: HBoxContainer, f: Dictionary, fid: StringName) -> void:
	var history := _make_panel("%s chronicle" % String(f.short), "HISTORY")
	history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history.size_flags_stretch_ratio = 2.0
	body.add_child(history)
	var history_body: VBoxContainer = history.get_node("Body")
	_add_fact_rows(history_body, FactionLoreCatalogScript.history_rows(fid), Color(f.charge))

	var col := _make_detail_side_column(body)
	col.add_child(_build_capital_panel(f, fid))
	col.add_child(_build_diplomacy_panel(f, fid))


func _make_tab_label(name_str: String, charge: Color, active: bool) -> Control:
	var btn := Button.new()
	btn.text = name_str.to_upper()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override(
		"font_color", COL_BONE if active else COL_BONE_DIM
	)
	btn.add_theme_color_override("font_hover_color", COL_BONE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = charge if active else Color(0, 0, 0, 0)
	sb.border_width_bottom = 2
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.pressed.connect(_select_detail_tab.bind(name_str))
	return btn


func _build_command_profile(f: Dictionary) -> PanelContainer:
	var p := _make_panel("Command profile", "STRATEGIC SHAPE")
	var body: VBoxContainer = p.get_node("Body")

	# Difficulty bar.
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 12)
	var dl := Label.new()
	dl.text = "DIFFICULTY"
	dl.add_theme_font_size_override("font_size", 14)
	dl.add_theme_color_override("font_color", COL_BONE_DIM)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_row.add_child(dl)
	var dv := Label.new()
	dv.text = String(f.diff_label).to_upper()
	dv.add_theme_font_size_override("font_size", 14)
	dv.add_theme_color_override("font_color", Color(f.charge))
	diff_row.add_child(dv)
	body.add_child(diff_row)
	var track := Panel.new()
	track.custom_minimum_size = Vector2(0, 6)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = COL_OAK_LINE
	track.add_theme_stylebox_override("panel", tsb)
	var fill := ColorRect.new()
	fill.color = Color(f.charge)
	fill.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	fill.anchor_right = float(int(f.difficulty)) / 5.0
	track.add_child(fill)
	body.add_child(track)

	# Trait bullets.
	for tr in (f.traits as Array):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var bullet := Label.new()
		bullet.text = "●"
		bullet.add_theme_font_size_override("font_size", 16)
		bullet.add_theme_color_override("font_color", COL_BRASS)
		hb.add_child(bullet)
		var l := Label.new()
		l.text = String(tr)
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", COL_BONE_2)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(l)
		body.add_child(hb)

	return p


func _build_hook_card(f: Dictionary) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.94)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 4
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	# Brass left edge to match the design's "brass-accent" rail.
	sb.border_color = COL_BRASS_DIM
	p.add_theme_stylebox_override("panel", sb)

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 16
	inner.offset_right = -14
	inner.offset_top = 14
	inner.offset_bottom = -14
	inner.add_theme_constant_override("separation", 4)
	p.add_child(inner)
	var k := Label.new()
	k.text = "TACTICAL HOOK"
	k.add_theme_font_size_override("font_size", 14)
	k.add_theme_color_override("font_color", COL_BRASS)
	inner.add_child(k)
	var n := Label.new()
	n.text = String(f.hook)
	n.add_theme_font_size_override("font_size", 18)
	n.add_theme_color_override("font_color", COL_BONE)
	inner.add_child(n)
	var body := Label.new()
	body.text = String(f.hook_body)
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", COL_BONE_2)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(body)
	return p


func _build_signature_panel(f: Dictionary) -> PanelContainer:
	var p := _make_panel("Elite unlock", "SIGNATURE")
	var body: VBoxContainer = p.get_node("Body")
	var producer: Dictionary = FactionCatalogScript.signature_producer(StringName(f.id))
	var producer_text: String = ""
	if not producer.is_empty():
		producer_text = "%s upgrades into %s and unlocks %s." % [
			FactionLoreCatalogScript.building_display_name(StringName(producer.get("base", &""))),
			FactionLoreCatalogScript.building_display_name(StringName(producer.get("upgrade", &""))),
			String(f.signature),
		]
	body.add_child(_make_wrapped_label(producer_text, 12, COL_BONE_2))
	return p


func _build_research_panel(fid: StringName, charge: Color) -> PanelContainer:
	var p := _make_panel("Research table", "UPGRADES")
	var body: VBoxContainer = p.get_node("Body")
	var rows: Array[Dictionary] = []
	for tech: Dictionary in FactionCatalogScript.tech_upgrades_for_faction(fid):
		rows.append({
			"label": String(tech.get("display_name", "")),
			"value": "%sg · %ss · %s" % [
				str(int(tech.get("cost", 0))),
				str(int(round(float(tech.get("research_time", 0.0))))),
				FactionLoreCatalogScript.building_display_name(StringName(tech.get("building", &""))),
			],
		})
	_add_fact_rows(body, rows, charge)
	return p


func _build_capital_panel(f: Dictionary, fid: StringName) -> PanelContainer:
	var p := _make_panel("Capital profile", String(f.capital).to_upper())
	var body: VBoxContainer = p.get_node("Body")
	var profile: Dictionary = FactionLoreCatalogScript.capital_profile(fid)
	_add_fact_rows(body, [
		{"label": "Seat", "value": String(profile.get("seat", f.capital))},
		{"label": "Terrain", "value": String(profile.get("terrain", ""))},
		{"label": "War room", "value": String(profile.get("war_room", ""))},
	], Color(f.charge))
	return p


func _build_diplomacy_panel(f: Dictionary, fid: StringName) -> PanelContainer:
	var p := _make_panel("Compact posture", "DIPLOMACY")
	var body: VBoxContainer = p.get_node("Body")
	_add_fact_rows(body, FactionLoreCatalogScript.diplomacy_rows(fid), Color(f.charge))
	return p


func _make_detail_side_column(body: HBoxContainer) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	col.add_theme_constant_override("separation", 14)
	body.add_child(col)
	return col


func _make_unit_detail_tile(unit_data: Dictionary, charge: Color) -> Control:
	var card := Panel.new()
	card.custom_minimum_size = Vector2(0, 72)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.137, 0.106, 0.88)
	var is_signature: bool = StringName(unit_data.get("slot", &"")) == &"signature"
	sb.border_color = charge if is_signature else COL_OAK_LINE
	sb.border_width_left = 2 if is_signature else 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 10
	vb.offset_right = -10
	vb.offset_top = 8
	vb.offset_bottom = -8
	vb.add_theme_constant_override("separation", 2)
	card.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)
	var slot := Label.new()
	slot.text = FactionLoreCatalogScript.slot_label(StringName(unit_data.get("slot", &""))).to_upper()
	slot.add_theme_font_size_override("font_size", 11)
	slot.add_theme_color_override("font_color", charge)
	top.add_child(slot)
	var name_l := Label.new()
	name_l.text = String(unit_data.get("display_name", ""))
	name_l.add_theme_font_size_override("font_size", 18)
	name_l.add_theme_color_override("font_color", COL_BONE)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	var meta := Label.new()
	meta.text = "T%d · %sg" % [
		int(unit_data.get("tier", 0)),
		str(int(unit_data.get("cost", 0))),
	]
	meta.add_theme_font_size_override("font_size", 11)
	meta.add_theme_color_override("font_color", COL_BONE_DIM)
	top.add_child(meta)
	var role := Label.new()
	role.text = "%s · %s" % [
		String(unit_data.get("role_text", "")),
		FactionLoreCatalogScript.requirement_text(unit_data),
	]
	role.add_theme_font_size_override("font_size", 14)
	role.add_theme_color_override("font_color", COL_BONE_2)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(role)
	return card


func _add_fact_rows(body: VBoxContainer, rows: Array[Dictionary], charge: Color) -> void:
	for row_data: Dictionary in rows:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var key_l := Label.new()
		key_l.text = String(row_data.get("label", "")).to_upper()
		key_l.custom_minimum_size = Vector2(112, 0)
		key_l.add_theme_font_size_override("font_size", 11)
		key_l.add_theme_color_override("font_color", charge)
		key_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(key_l)
		var value_l := Label.new()
		value_l.text = String(row_data.get("value", ""))
		value_l.add_theme_font_size_override("font_size", 16)
		value_l.add_theme_color_override("font_color", COL_BONE_2)
		value_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(value_l)
		body.add_child(hb)
		var line := ColorRect.new()
		line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.45)
		line.custom_minimum_size = Vector2(0, 1)
		body.add_child(line)


func _make_wrapped_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _make_unit_card(role: String, name_str: String, signature: bool, charge: Color) -> Control:
	var card := Panel.new()
	card.custom_minimum_size = Vector2(0, 168)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.137, 0.106, 0.92)
	sb.border_color = charge if signature else COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 0)
	card.add_child(vb)

	# Top art slot — tinted bone-dim block w/ stripe pattern + glyph
	# matching the role.
	var slot := Panel.new()
	slot.custom_minimum_size = Vector2(0, 96)
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.078, 0.075, 0.060, 1.0)
	ssb.border_color = COL_OAK_LINE
	ssb.border_width_bottom = 1
	slot.add_theme_stylebox_override("panel", ssb)
	vb.add_child(slot)
	var glyph := Label.new()
	glyph.text = _role_glyph(role, signature)
	glyph.add_theme_font_size_override("font_size", 32)
	glyph.add_theme_color_override(
		"font_color", charge if signature else COL_BONE_DIM
	)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.offset_left = -20
	glyph.offset_right = 20
	glyph.offset_top = -20
	glyph.offset_bottom = 20
	slot.add_child(glyph)
	if signature:
		var sig_badge := Label.new()
		sig_badge.text = " SIG. "
		sig_badge.add_theme_font_size_override("font_size", 11)
		sig_badge.add_theme_color_override("font_color", COL_INK)
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = charge
		bsb.content_margin_left = 6
		bsb.content_margin_right = 6
		bsb.content_margin_top = 2
		bsb.content_margin_bottom = 2
		sig_badge.add_theme_stylebox_override("normal", bsb)
		sig_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		sig_badge.offset_left = 8
		sig_badge.offset_top = 8
		sig_badge.offset_right = 48
		sig_badge.offset_bottom = 22
		slot.add_child(sig_badge)

	# Caption block.
	var caption := VBoxContainer.new()
	caption.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caption.add_theme_constant_override("separation", 2)
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(caption)
	var role_l := Label.new()
	role_l.text = role.to_upper()
	role_l.add_theme_font_size_override("font_size", 11)
	role_l.add_theme_color_override("font_color", COL_BONE_DIM)
	role_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_child(role_l)
	var name_label := Label.new()
	name_label.text = name_str
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", COL_BONE)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_child(name_label)
	return card


func _role_glyph(role: String, signature: bool) -> String:
	if signature:
		return "✦"
	match role:
		"Builder":   return "⌂"
		"Melee":     return "⛨"
		"Ranged":    return "⤚"
		"Cavalry":   return "♞"
		"Hero":      return "★"
		_:           return "●"


# --- Actions ---


func _open_detail(fid: StringName) -> void:
	_detail_id = fid
	_active_detail_tab = "Lore"
	_repaint()


func _back_to_index() -> void:
	_detail_id = &""
	_active_detail_tab = "Lore"
	_repaint()


func _select_detail_tab(name_str: String) -> void:
	_active_detail_tab = name_str
	_repaint()


func _on_menu() -> void:
	SceneTransition.go("res://scenes/main_menu.tscn")


func _deploy(fid: StringName) -> void:
	# Deploy this banner = jump straight into the strategic War Room with
	# this banner preselected — same effect as Campaign → Faction Select →
	# Take, just collapsed.
	MapSession.set_human_faction(fid)
	SceneTransition.go("res://scenes/war_room.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _detail_id == &"":
				_on_menu()
			else:
				_back_to_index()
			get_viewport().set_input_as_handled()


# --- Helpers ---


func _make_panel(title: String, kicker: String) -> PanelContainer:
	# PanelContainer so the frame grows with its body — a bare Panel has no
	# content-derived minimum size, so stacked panels collapse and their
	# full-rect bodies render on top of each other (the codex had the same bug).
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.94)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.name = "Body"
	vb.add_theme_constant_override("separation", 8)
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


func _make_button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_size_override("font_size", 16)
	b.focus_mode = Control.FOCUS_NONE
	var bg: Color = Color(0.345, 0.267, 0.122, 1.0) if primary else Color(0.227, 0.188, 0.141, 1.0)
	var border: Color = COL_BRASS_DIM if primary else COL_OAK_LINE
	var fc: Color = Color(0.965, 0.933, 0.804, 1.0) if primary else COL_BONE
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", _btn_style(bg, border))
	b.add_theme_stylebox_override("hover", _btn_style(bg.lerp(Color(1, 1, 1), 0.08), COL_BRASS))
	b.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.1), COL_BRASS))
	return b


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


# --- Banner widget (inner class) ---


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
