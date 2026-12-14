extends Control
## SkirmishSetup — three-column setup screen.
##
## Ports .../screens/skirmish-setup.jsx — left map list, center preview +
## combatants row, right settings stack, footer with Muster the host. Bound
## to MapCatalog; every design entry has a validated JSON map and asset
## metadata so the setup screen, War Room, and registry stay in sync.

const COL_BG := Color("#0a0805")
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_EMBER := Color(0.831, 0.388, 0.294, 1.0)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")
const MapCatalogScript := preload("res://scripts/data/map_catalog.gd")

const FALLBACK_MAP := "res://maps/forest_crossing.json"
const SKIRMISH_PRESET_PATH := "user://skirmish_setup_preset.cfg"
const SKIRMISH_PRESET_SECTION := "skirmish"
const MATCH_MODE_AI := &"ai"
const MATCH_MODE_LAN_HOST := &"lan_host"
const MATCH_MODE_LAN_JOIN := &"lan_join"

# --- State ---
var _selected_map_index: int = 0
var _player_faction_id: StringName = &"dardanor"
var _foe_faction_id: StringName = &"mirgath"
var _seed: int = 0
var _ai_difficulty: StringName = &"normal"
var _difficulty_value_label: Label = null
var _faction_popover: Control = null
var _match_mode: StringName = MATCH_MODE_AI
var _mp_address: String = "127.0.0.1"
var _mp_port: int = MultiplayerState.DEFAULT_PORT
var _maps: Array[Dictionary] = []
var _faction_order: Array[StringName] = []
var _factions: Dictionary = {}
var _map_buttons: Array = []
var _preview_panel: PanelContainer
var _combatant_row: HBoxContainer
var _seed_label: Label
var _est_label: Label
var _mp_mode_button: Button
var _mp_address_edit: LineEdit
var _mp_port_spin: SpinBox
var _mp_status_label: Label
var _lobby_scan_button: Button
var _lobby_host_list: ItemList
var _lobby_status_label: Label
var _muster_button: Button
var _starting_match: bool = false
var _discovered_hosts: Array = []


func _ready() -> void:
	_maps = MapCatalogScript.skirmish_ui_maps()
	_faction_order = FactionCatalogScript.faction_ids()
	_factions = FactionCatalogScript.faction_ui_map()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if MapSession.selected_faction_design != &"":
		_player_faction_id = FactionCatalogScript.normalize_faction_id(MapSession.selected_faction_design)
	# Pick a default foe opposite the player.
	_foe_faction_id = &"dardanor" if _player_faction_id != &"dardanor" else &"mirgath"
	_ai_difficulty = MapSession.normalize_ai_difficulty(MapSession.selected_ai_difficulty)
	_seed = randi() & 0xFFFFFFF
	_build_background()
	_build_header()
	_build_columns()
	_build_footer()
	var lobby_cb: Callable = Callable(self, "_on_multiplayer_lobby_changed")
	if not MultiplayerState.lobby_changed.is_connected(lobby_cb):
		MultiplayerState.lobby_changed.connect(lobby_cb)
	var ready_cb: Callable = Callable(self, "_on_multiplayer_ready_changed")
	if not MultiplayerState.ready_state_changed.is_connected(ready_cb):
		MultiplayerState.ready_state_changed.connect(ready_cb)
	var hosts_cb: Callable = Callable(self, "_on_lobby_hosts_changed")
	if not LobbyDiscovery.hosts_changed.is_connected(hosts_cb):
		LobbyDiscovery.hosts_changed.connect(hosts_cb)
	var discovery_cb: Callable = Callable(self, "_on_lobby_discovery_status_changed")
	if not LobbyDiscovery.discovery_status_changed.is_connected(discovery_cb):
		LobbyDiscovery.discovery_status_changed.connect(discovery_cb)
	_select_map(0)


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
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


func _build_header() -> void:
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
	k.text = "STEP 3 OF 3 · MARSHALL THE FIELD"
	k.add_theme_font_size_override("font_size", 15)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	left.add_child(k)
	var t := Label.new()
	t.text = "Skirmish"
	t.add_theme_font_size_override("font_size", 38)
	t.add_theme_color_override("font_color", COL_BONE)
	left.add_child(t)

	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 18)
	hb.add_child(right)
	var step := Label.new()
	step.text = "3 / 3"
	step.add_theme_font_size_override("font_size", 15)
	step.add_theme_color_override("font_color", COL_BONE_DIM)
	right.add_child(step)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	right.add_child(pips)
	for _i in range(3):
		var pip := ColorRect.new()
		pip.color = COL_BRASS
		pip.custom_minimum_size = Vector2(28, 4)
		pips.add_child(pip)
	var back := Button.new()
	back.text = "← Back"
	back.add_theme_font_size_override("font_size", 16)
	back.add_theme_color_override("font_color", COL_BONE_DIM)
	back.add_theme_color_override("font_hover_color", COL_BONE)
	back.flat = true
	back.pressed.connect(_on_back)
	right.add_child(back)


func _build_columns() -> void:
	var grid := HBoxContainer.new()
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 64
	grid.offset_right = -64
	grid.offset_top = 160
	grid.offset_bottom = -120
	grid.add_theme_constant_override("separation", 18)
	add_child(grid)

	# Left: map list.
	var left_panel := _make_panel("Maps", "EIGHT · ONE PER CLIMATE")
	left_panel.custom_minimum_size = Vector2(480, 0)
	grid.add_child(left_panel)
	var list_body: VBoxContainer = left_panel.get_node("Body")
	list_body.add_theme_constant_override("separation", 0)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_body.add_child(scroll)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 0)
	scroll.add_child(list_vb)
	_map_buttons.clear()
	for i in range(_maps.size()):
		var row := _make_map_row(_maps[i], i)
		_map_buttons.append(row)
		list_vb.add_child(row)

	# Center: preview + combatants.
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 18)
	grid.add_child(center)
	_preview_panel = _make_panel("Map preview", "SPAWN N/S")
	_preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(_preview_panel)
	var combatants_panel := _make_panel("Combatants", "ONE VS ONE · 2P")
	combatants_panel.custom_minimum_size = Vector2(0, 212)
	center.add_child(combatants_panel)
	_combatant_row = HBoxContainer.new()
	_combatant_row.add_theme_constant_override("separation", 18)
	combatants_panel.get_node("Body").add_child(_combatant_row)

	# Right: settings.
	var right_panel := _make_panel("Match settings", "ADJUST BEFORE MUSTERING")
	right_panel.name = "MatchSettingsPanel"
	right_panel.custom_minimum_size = Vector2(380, 0)
	grid.add_child(right_panel)
	# Settings rows live in a scroll region so mode changes that add rows
	# (LAN Join: scan button, host list, join hint) can never stretch the
	# panel past the column into the footer.
	var settings_body: VBoxContainer = right_panel.get_node("Body")
	var settings_scroll := ScrollContainer.new()
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_body.add_child(settings_scroll)
	var sb := VBoxContainer.new()
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.add_theme_constant_override("separation", 8)
	settings_scroll.add_child(sb)
	for entry in [
		["Objective",      "Raze enemy Keep", []],
		["Mode",           "1v1 skirmish",    []],
		["Roster",         "All eight playable", []],
		["Fog of war",     "Enabled",         []],
	]:
		sb.add_child(_make_setting_row(String(entry[0]), String(entry[1]), entry[2]))
	# AI difficulty cycler.
	sb.add_child(_make_difficulty_row())
	# Seed row (mono + reroll).
	sb.add_child(_make_seed_row())
	sb.add_child(_make_multiplayer_box())
	# Ban list rule + chips.
	var rule := HBoxContainer.new()
	rule.add_theme_constant_override("separation", 10)
	var line_l := ColorRect.new()
	line_l.color = COL_OAK_LINE
	line_l.custom_minimum_size = Vector2(0, 1)
	line_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.add_child(line_l)
	var rule_lab := Label.new()
	rule_lab.text = "BAN LIST"
	rule_lab.add_theme_font_size_override("font_size", 14)
	rule_lab.add_theme_color_override("font_color", COL_BONE_DIM)
	rule.add_child(rule_lab)
	var line_r := ColorRect.new()
	line_r.color = COL_OAK_LINE
	line_r.custom_minimum_size = Vector2(0, 1)
	line_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.add_child(line_r)
	sb.add_child(rule)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	sb.add_child(chips)
	for fid in _faction_order:
		chips.add_child(_make_faction_chip(fid))


func _make_map_row(m: Dictionary, idx: int) -> Control:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 56)
	btn.add_theme_stylebox_override("normal", _row_style(false))
	btn.add_theme_stylebox_override("hover", _row_style(true))
	btn.add_theme_stylebox_override("pressed", _row_style(true))
	btn.pressed.connect(_select_map.bind(idx))

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 10
	hb.offset_right = -10
	hb.offset_top = 8
	hb.offset_bottom = -8
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)

	# Thumb — solid swatch with a sketched coastline.
	var thumb := _MapThumb.new()
	thumb.tint_color = Color(m.tint)
	thumb.custom_minimum_size = Vector2(54, 38)
	hb.add_child(thumb)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	hb.add_child(col)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	col.add_child(name_row)
	var nm := Label.new()
	nm.text = String(m.name)
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", COL_BONE)
	name_row.add_child(nm)
	if m.get("flag", false):
		var flag := Label.new()
		flag.text = "Y214"
		flag.add_theme_font_size_override("font_size", 11)
		flag.add_theme_color_override("font_color", COL_EMBER)
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0, 0, 0, 0)
		fsb.border_color = COL_EMBER
		fsb.border_width_left = 1
		fsb.border_width_right = 1
		fsb.border_width_top = 1
		fsb.border_width_bottom = 1
		fsb.content_margin_left = 5
		fsb.content_margin_right = 5
		fsb.content_margin_top = 1
		fsb.content_margin_bottom = 1
		flag.add_theme_stylebox_override("normal", fsb)
		name_row.add_child(flag)
	var meta := Label.new()
	meta.text = "%s · %s" % [String(m.zone).to_upper(), String(m.size).to_upper()]
	meta.add_theme_font_size_override("font_size", 14)
	meta.add_theme_color_override("font_color", COL_BONE_DIM)
	col.add_child(meta)

	var sig := Label.new()
	sig.text = String(m.sig).to_upper()
	sig.add_theme_font_size_override("font_size", 14)
	sig.add_theme_color_override("font_color", COL_BONE_DIM)
	hb.add_child(sig)

	return btn


func _row_style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if selected:
		sb.bg_color = Color(0.788, 0.627, 0.384, 0.06)
		sb.border_color = COL_BRASS
		sb.border_width_left = 2
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(0, 0, 0, 0)
		sb.border_width_left = 2
	sb.border_width_right = 0
	sb.border_width_top = 0
	sb.border_width_bottom = 1
	sb.border_color = COL_BRASS if selected else COL_OAK_LINE
	return sb


func _select_map(idx: int) -> void:
	_selected_map_index = idx
	for i in range(_map_buttons.size()):
		var btn: Button = _map_buttons[i]
		btn.add_theme_stylebox_override("normal", _row_style(i == idx))
	_repaint_preview()
	_repaint_combatants()


func _repaint_preview() -> void:
	var body: VBoxContainer = _preview_panel.get_node("Body")
	for c in body.get_children():
		c.queue_free()
	var m: Dictionary = _maps[_selected_map_index]
	# Repaint header text on the panel (name + kicker).
	var head: HBoxContainer = _preview_panel.get_node_or_null("Body").get_parent().find_child("HeaderRow", true, false)
	if head == null:
		# Re-look up by walking children of Body's parent panel — simpler: replace the kicker labels on the panel head we already built. We'll just add a row inside Body.
		pass
	var kicker := Label.new()
	kicker.text = "%s · %s · %s" % [String(m.zone).to_upper(), String(m.size).to_upper(), "SPAWN N/S"]
	kicker.add_theme_font_size_override("font_size", 14)
	kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	body.add_child(kicker)
	var name_l := Label.new()
	name_l.text = String(m.name)
	name_l.add_theme_font_size_override("font_size", 22)
	name_l.add_theme_color_override("font_color", COL_BONE)
	body.add_child(name_l)
	var preview_path: String = String(m.get("preview_asset", ""))
	var preview_frame := Panel.new()
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.custom_minimum_size = Vector2(0, 220)
	var psb := StyleBoxFlat.new()
	var tint: Color = Color(m.tint)
	tint.a = 0.14
	psb.bg_color = tint
	psb.border_color = COL_OAK_LINE
	psb.border_width_left = 1
	psb.border_width_right = 1
	psb.border_width_top = 1
	psb.border_width_bottom = 1
	preview_frame.add_theme_stylebox_override("panel", psb)
	body.add_child(preview_frame)
	var preview := TextureRect.new()
	preview.name = "MapPreviewTexture"
	var preview_texture: Texture2D = null
	if preview_path != "":
		preview_texture = load(preview_path) as Texture2D
	preview.texture = preview_texture
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.offset_left = 1
	preview.offset_top = 1
	preview.offset_right = -1
	preview.offset_bottom = -1
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.modulate = Color(1, 1, 1, 0.92)
	preview_frame.add_child(preview)
	var caption := Label.new()
	caption.name = "MapPreviewCaption"
	caption.text = "TACTICAL PREVIEW"
	caption.tooltip_text = preview_path
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", COL_BONE_DIM)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.add_child(caption)
	# Spawn markers.
	body.add_child(_make_spawn_row())
	# Terrain icon row.
	var terrain := HBoxContainer.new()
	terrain.add_theme_constant_override("separation", 14)
	for t in ["Forest", "River", "Bridge", "Hill x2", "Ruin"]:
		var tag := Label.new()
		tag.text = "● " + String(t).to_upper()
		tag.add_theme_font_size_override("font_size", 14)
		tag.add_theme_color_override("font_color", COL_BONE_DIM)
		terrain.add_child(tag)
	body.add_child(terrain)


func _make_spawn_row() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	# P1
	var p1_box := HBoxContainer.new()
	p1_box.add_theme_constant_override("separation", 6)
	hb.add_child(p1_box)
	var p1_banner := _Banner.new()
	var p_data: Dictionary = _factions.get(_player_faction_id, _factions.get(&"dardanor", {}))
	p1_banner.field_color = Color(p_data.field)
	p1_banner.charge_color = Color(p_data.charge)
	p1_banner.accent_color = Color(p_data.accent)
	p1_banner.glyph = String(p_data.glyph)
	p1_banner.custom_minimum_size = Vector2(26, 36)
	p1_box.add_child(p1_banner)
	var p1_lbl := Label.new()
	p1_lbl.text = "P1"
	p1_lbl.add_theme_font_size_override("font_size", 15)
	p1_lbl.add_theme_color_override("font_color", COL_BONE)
	p1_box.add_child(p1_lbl)
	# Spacer
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	# P2
	var p2_box := HBoxContainer.new()
	p2_box.add_theme_constant_override("separation", 6)
	hb.add_child(p2_box)
	var p2_lbl := Label.new()
	p2_lbl.text = "P2"
	p2_lbl.add_theme_font_size_override("font_size", 15)
	p2_lbl.add_theme_color_override("font_color", COL_BONE)
	p2_box.add_child(p2_lbl)
	var p2_banner := _Banner.new()
	var f_data: Dictionary = _factions.get(_foe_faction_id, _factions.get(&"mirgath", _factions.get(&"dardanor", {})))
	p2_banner.field_color = Color(f_data.field)
	p2_banner.charge_color = Color(f_data.charge)
	p2_banner.accent_color = Color(f_data.accent)
	p2_banner.glyph = String(f_data.glyph)
	p2_banner.custom_minimum_size = Vector2(26, 36)
	p2_box.add_child(p2_banner)
	return hb


func _repaint_combatants() -> void:
	for c in _combatant_row.get_children():
		c.queue_free()
	_combatant_row.add_child(_make_combatant_slot("P1", _player_faction_id, "You", "A", true))
	var vs := VBoxContainer.new()
	vs.alignment = BoxContainer.ALIGNMENT_CENTER
	vs.custom_minimum_size = Vector2(80, 0)
	_combatant_row.add_child(vs)
	var vs_label := Label.new()
	vs_label.text = "vs"
	vs_label.add_theme_font_size_override("font_size", 28)
	vs_label.add_theme_color_override("font_color", COL_BRASS)
	vs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.add_child(vs_label)
	var vs_kicker := Label.new()
	vs_kicker.text = "MATCH"
	vs_kicker.add_theme_font_size_override("font_size", 14)
	vs_kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	vs_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.add_child(vs_kicker)
	_combatant_row.add_child(_make_combatant_slot("P2", _foe_faction_id, _foe_controller_label(), "B", false))


func _make_combatant_slot(side: String, fid: StringName, controller: String, team: String, is_player: bool) -> Control:
	var f: Dictionary = _factions.get(fid, _factions.get(&"dardanor", {}))
	var p := Panel.new()
	p.clip_contents = true
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 148)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.30)
	var border: Color = Color(f.charge)
	border.a = 0.55
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 14
	inner.offset_right = -14
	inner.offset_top = 12
	inner.offset_bottom = -12
	inner.add_theme_constant_override("separation", 12)
	p.add_child(inner)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	inner.add_child(hb)
	var b := _Banner.new()
	b.field_color = Color(f.field)
	b.charge_color = Color(f.charge)
	b.accent_color = Color(f.accent)
	b.glyph = String(f.glyph)
	b.custom_minimum_size = Vector2(48, 66)
	hb.add_child(b)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	hb.add_child(col)
	var k := Label.new()
	k.text = "%s · TEAM %s" % [side, team]
	k.add_theme_font_size_override("font_size", 14)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	col.add_child(k)
	var nm := Label.new()
	nm.text = String(f.short)
	nm.add_theme_font_size_override("font_size", 22)
	nm.add_theme_color_override("font_color", COL_BONE)
	col.add_child(nm)
	var ctrl := Label.new()
	ctrl.text = controller.to_upper()
	ctrl.add_theme_font_size_override("font_size", 14)
	ctrl.add_theme_color_override("font_color", COL_BONE_DIM)
	col.add_child(ctrl)

	# Faction selection opens a styled in-canvas popover (our chrome, not
	# the native OptionButton popup) — eight always-visible chips per card
	# did not fit narrow adaptive canvases.
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	inner.add_child(actions)
	var change := _make_button("Change banner ▾", false)
	change.name = "FactionPopoverButton"
	change.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	change.clip_text = true
	change.pressed.connect(_open_faction_popover.bind(is_player, change))
	actions.add_child(change)
	# The mode switch only exists on the foe card — on P1 it was a
	# permanently disabled stub that clipped at narrow card widths.
	if not is_player:
		var ai := _make_button("AI…", false)
		ai.name = "MultiplayerSlotModeButton"
		ai.text = "Mode"
		ai.pressed.connect(_cycle_match_mode)
		actions.add_child(ai)
	return p


func _open_faction_popover(is_player: bool, anchor: Control) -> void:
	_close_faction_popover()
	# Full-screen catch layer: any click outside the list closes it.
	var catcher := Control.new()
	catcher.name = "FactionPopover"
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_faction_popover()
	)
	add_child(catcher)
	_faction_popover = catcher

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.080, 0.064, 0.99)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 12
	panel.add_theme_stylebox_override("panel", sb)
	catcher.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)
	var head := Label.new()
	head.text = "TAKE A BANNER" if is_player else "FOE BANNER"
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", COL_BONE_DIM)
	vb.add_child(head)
	for fac_id in _faction_order:
		vb.add_child(_make_popover_row(fac_id, is_player))

	# Place beside the trigger, clamped to the canvas.
	await get_tree().process_frame
	if not is_instance_valid(panel) or not is_instance_valid(anchor):
		return
	var canvas: Vector2 = size
	var want: Vector2 = anchor.global_position + Vector2(0, anchor.size.y + 6)
	want.x = clampf(want.x, 12.0, maxf(12.0, canvas.x - panel.size.x - 12.0))
	want.y = clampf(want.y, 12.0, maxf(12.0, canvas.y - panel.size.y - 12.0))
	panel.position = want


func _close_faction_popover() -> void:
	if _faction_popover != null and is_instance_valid(_faction_popover):
		_faction_popover.queue_free()
	_faction_popover = null


func _make_popover_row(fac_id: StringName, is_player: bool) -> Button:
	var fd: Dictionary = _factions.get(fac_id, _factions.get(&"dardanor", {}))
	var selected: bool = (is_player and fac_id == _player_faction_id) \
		or (not is_player and fac_id == _foe_faction_id)
	var taken: bool = not is_player and fac_id == _player_faction_id
	var charge := Color(fd.charge)
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(300, 44)
	btn.disabled = taken
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _popover_row_style(selected, charge, false))
	btn.add_theme_stylebox_override("hover", _popover_row_style(selected, charge, true))
	btn.add_theme_stylebox_override("pressed", _popover_row_style(true, charge, true))
	btn.add_theme_stylebox_override("disabled", _popover_row_style(false, COL_OAK_LINE, false))
	btn.pressed.connect(_on_popover_faction_chosen.bind(fac_id, is_player))

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.offset_right = -8
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	var b := _Banner.new()
	b.field_color = Color(fd.field)
	b.charge_color = charge
	b.accent_color = Color(fd.accent)
	b.glyph = String(fd.glyph)
	b.custom_minimum_size = Vector2(22, 30)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if taken:
		b.modulate = Color(1, 1, 1, 0.35)
	hb.add_child(b)
	var name_l := Label.new()
	name_l.text = String(fd.get("short", String(fac_id).capitalize()))
	name_l.add_theme_font_size_override("font_size", 16)
	name_l.add_theme_color_override("font_color", COL_BONE if not taken else COL_BONE_DIM)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(name_l)
	var mark := Label.new()
	mark.text = "●" if selected else ("P1" if taken else "")
	mark.add_theme_font_size_override("font_size", 12)
	mark.add_theme_color_override("font_color", charge if selected else COL_BONE_DIM)
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mark)
	return btn


func _popover_row_style(selected: bool, charge: Color, hover: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var bg_a: float = 0.20 if selected else (0.10 if hover else 0.0)
	sb.bg_color = Color(charge.r, charge.g, charge.b, bg_a)
	if selected or hover:
		sb.border_color = charge
		sb.border_width_left = 2
	return sb


func _on_popover_faction_chosen(fac_id: StringName, is_player: bool) -> void:
	_close_faction_popover()
	_apply_faction_choice(fac_id, is_player)


func _apply_faction_choice(fac_id: StringName, is_player: bool) -> void:
	if is_player:
		if fac_id == _player_faction_id:
			return
		_player_faction_id = fac_id
		if _foe_faction_id == _player_faction_id:
			var keys: Array = _faction_order.duplicate()
			keys.erase(_player_faction_id)
			if not keys.is_empty():
				_foe_faction_id = keys[0]
		MapSession.selected_faction_design = _player_faction_id
		MapSession.selected_faction_gameplay = _player_faction_id
	else:
		if fac_id == _foe_faction_id or fac_id == _player_faction_id:
			return
		_foe_faction_id = fac_id
	_repaint_preview()
	_repaint_combatants()


func _cycle_foe_faction() -> void:
	var keys: Array = _faction_order.duplicate()
	keys.erase(_player_faction_id)
	var i: int = keys.find(_foe_faction_id)
	_foe_faction_id = keys[(i + 1) % keys.size()]
	_repaint_preview()
	_repaint_combatants()


func _cycle_player_faction() -> void:
	var keys: Array = _faction_order
	if keys.is_empty():
		return
	var i: int = keys.find(_player_faction_id)
	_player_faction_id = keys[(i + 1) % keys.size()]
	# Foe must remain distinct from player; advance if it collides.
	if _foe_faction_id == _player_faction_id:
		var foe_keys: Array = keys.duplicate()
		foe_keys.erase(_player_faction_id)
		_foe_faction_id = foe_keys[0]
	# Sync MapSession so subsequent screens pick up the change.
	MapSession.selected_faction_design = _player_faction_id
	MapSession.selected_faction_gameplay = _player_faction_id
	_repaint_preview()
	_repaint_combatants()


func _make_setting_row(label: String, value: String, options: Array) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.custom_minimum_size = Vector2(0, 32)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", COL_BONE_2)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	if options.is_empty():
		if value == "On" or value == "Off":
			var toggle := HBoxContainer.new()
			toggle.add_theme_constant_override("separation", 0)
			hb.add_child(toggle)
			var on_seg := _make_seg("ON", value == "On")
			var off_seg := _make_seg("OFF", value == "Off")
			toggle.add_child(on_seg)
			toggle.add_child(off_seg)
		else:
			var static_value := Label.new()
			static_value.text = value
			static_value.add_theme_font_size_override("font_size", 18)
			static_value.add_theme_color_override("font_color", COL_BONE)
			static_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			hb.add_child(static_value)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		hb.add_child(row)
		var prev_arrow := Label.new()
		prev_arrow.text = "‹"
		prev_arrow.add_theme_color_override("font_color", COL_BONE_DIM)
		row.add_child(prev_arrow)
		var v := Label.new()
		v.text = value
		v.add_theme_font_size_override("font_size", 18)
		v.add_theme_color_override("font_color", COL_BONE)
		row.add_child(v)
		var next_arrow := Label.new()
		next_arrow.text = "›"
		next_arrow.add_theme_color_override("font_color", COL_BONE_DIM)
		row.add_child(next_arrow)
	# Dashed under-rule.
	var wrap := VBoxContainer.new()
	wrap.add_child(hb)
	var line := ColorRect.new()
	line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	return wrap


func _make_difficulty_row() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.custom_minimum_size = Vector2(0, 32)
	var l := Label.new()
	l.text = "AI difficulty"
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", COL_BONE_2)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	hb.add_child(row)
	var prev := Button.new()
	prev.name = "DifficultyPrevButton"
	prev.text = "‹"
	prev.flat = true
	prev.focus_mode = Control.FOCUS_NONE
	prev.add_theme_color_override("font_color", COL_BONE_DIM)
	prev.pressed.connect(_cycle_difficulty.bind(-1))
	row.add_child(prev)
	_difficulty_value_label = Label.new()
	_difficulty_value_label.name = "DifficultyValueLabel"
	_difficulty_value_label.text = _difficulty_display(_ai_difficulty)
	_difficulty_value_label.custom_minimum_size = Vector2(64, 0)
	_difficulty_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_difficulty_value_label.add_theme_font_size_override("font_size", 18)
	_difficulty_value_label.add_theme_color_override("font_color", COL_BONE)
	row.add_child(_difficulty_value_label)
	var next := Button.new()
	next.name = "DifficultyNextButton"
	next.text = "›"
	next.flat = true
	next.focus_mode = Control.FOCUS_NONE
	next.add_theme_color_override("font_color", COL_BONE_DIM)
	next.pressed.connect(_cycle_difficulty.bind(1))
	row.add_child(next)
	var wrap := VBoxContainer.new()
	wrap.add_child(hb)
	var line := ColorRect.new()
	line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	return wrap


func _cycle_difficulty(dir: int) -> void:
	var order: Array[StringName] = [&"easy", &"normal", &"hard"]
	var idx: int = order.find(_ai_difficulty)
	if idx < 0:
		idx = 1
	idx = posmod(idx + dir, order.size())
	_ai_difficulty = order[idx]
	if _difficulty_value_label != null:
		_difficulty_value_label.text = _difficulty_display(_ai_difficulty)


func _difficulty_display(difficulty_id: StringName) -> String:
	return String(difficulty_id).capitalize()


func _make_seg(text: String, active: bool) -> Control:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BRASS if active else Color(0, 0, 0, 0)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.078, 0.075, 0.060) if active else COL_BONE_DIM)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.offset_left = -16
	l.offset_right = 16
	l.offset_top = -8
	l.offset_bottom = 8
	p.add_child(l)
	return p


func _make_seed_row() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.custom_minimum_size = Vector2(0, 32)
	var l := Label.new()
	l.text = "Map seed"
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", COL_BONE_2)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	_seed_label = Label.new()
	_seed_label.text = "0x%X" % _seed
	_seed_label.add_theme_font_size_override("font_size", 16)
	_seed_label.add_theme_color_override("font_color", COL_BONE)
	hb.add_child(_seed_label)
	var reroll := Button.new()
	reroll.text = "↻"
	reroll.flat = true
	reroll.add_theme_color_override("font_color", COL_BRASS)
	reroll.pressed.connect(_reroll_seed)
	hb.add_child(reroll)
	var wrap := VBoxContainer.new()
	wrap.add_child(hb)
	var line := ColorRect.new()
	line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	return wrap


func _make_multiplayer_box() -> Control:
	var wrap := VBoxContainer.new()
	wrap.name = "MultiplayerSettings"
	wrap.add_theme_constant_override("separation", 8)

	var rule := HBoxContainer.new()
	rule.add_theme_constant_override("separation", 10)
	wrap.add_child(rule)
	var line_l := ColorRect.new()
	line_l.color = COL_OAK_LINE
	line_l.custom_minimum_size = Vector2(0, 1)
	line_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.add_child(line_l)
	var label := Label.new()
	label.text = "MULTIPLAYER"
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", COL_BONE_DIM)
	rule.add_child(label)
	var line_r := ColorRect.new()
	line_r.color = COL_OAK_LINE
	line_r.custom_minimum_size = Vector2(0, 1)
	line_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.add_child(line_r)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 12)
	wrap.add_child(mode_row)
	var mode_l := Label.new()
	mode_l.text = "Opponent"
	mode_l.add_theme_font_size_override("font_size", 18)
	mode_l.add_theme_color_override("font_color", COL_BONE_2)
	mode_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mode_l)
	_mp_mode_button = _make_button("", false)
	_mp_mode_button.name = "MultiplayerModeButton"
	_mp_mode_button.pressed.connect(_cycle_match_mode)
	mode_row.add_child(_mp_mode_button)

	var address_row := HBoxContainer.new()
	address_row.add_theme_constant_override("separation", 12)
	wrap.add_child(address_row)
	var address_l := Label.new()
	address_l.text = "Address"
	address_l.add_theme_font_size_override("font_size", 18)
	address_l.add_theme_color_override("font_color", COL_BONE_2)
	address_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address_row.add_child(address_l)
	_mp_address_edit = LineEdit.new()
	_mp_address_edit.name = "MultiplayerAddressEdit"
	_mp_address_edit.text = _mp_address
	_mp_address_edit.custom_minimum_size = Vector2(142, 30)
	_mp_address_edit.text_changed.connect(func(text: String) -> void:
		_mp_address = text.strip_edges()
		_update_multiplayer_controls()
	)
	address_row.add_child(_mp_address_edit)

	var port_row := HBoxContainer.new()
	port_row.add_theme_constant_override("separation", 12)
	wrap.add_child(port_row)
	var port_l := Label.new()
	port_l.text = "Port"
	port_l.add_theme_font_size_override("font_size", 18)
	port_l.add_theme_color_override("font_color", COL_BONE_2)
	port_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_row.add_child(port_l)
	_mp_port_spin = SpinBox.new()
	_mp_port_spin.name = "MultiplayerPortSpinBox"
	_mp_port_spin.min_value = MultiplayerState.MIN_PORT
	_mp_port_spin.max_value = MultiplayerState.MAX_PORT
	_mp_port_spin.step = 1
	_mp_port_spin.value = _mp_port
	_mp_port_spin.custom_minimum_size = Vector2(118, 30)
	_mp_port_spin.value_changed.connect(func(value: float) -> void:
		_mp_port = int(value)
		_update_multiplayer_controls()
	)
	port_row.add_child(_mp_port_spin)

	_mp_status_label = Label.new()
	_mp_status_label.name = "MultiplayerStatusLabel"
	_mp_status_label.add_theme_font_size_override("font_size", 14)
	_mp_status_label.add_theme_color_override("font_color", COL_BONE_DIM)
	_mp_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wrap.add_child(_mp_status_label)

	var scan_row := HBoxContainer.new()
	scan_row.name = "LobbyDiscoveryRow"
	scan_row.add_theme_constant_override("separation", 8)
	wrap.add_child(scan_row)
	_lobby_scan_button = _make_button("Scan LAN", false)
	_lobby_scan_button.name = "LobbyScanButton"
	_lobby_scan_button.pressed.connect(_on_lobby_scan_pressed)
	scan_row.add_child(_lobby_scan_button)
	_lobby_status_label = Label.new()
	_lobby_status_label.name = "LobbyDiscoveryStatusLabel"
	_lobby_status_label.text = "No hosts discovered."
	_lobby_status_label.add_theme_font_size_override("font_size", 14)
	_lobby_status_label.add_theme_color_override("font_color", COL_BONE_DIM)
	_lobby_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scan_row.add_child(_lobby_status_label)

	_lobby_host_list = ItemList.new()
	_lobby_host_list.name = "LobbyHostList"
	_lobby_host_list.custom_minimum_size = Vector2(0, 92)
	_lobby_host_list.select_mode = ItemList.SELECT_SINGLE
	_lobby_host_list.item_selected.connect(_on_lobby_host_selected)
	wrap.add_child(_lobby_host_list)

	_update_multiplayer_controls()
	return wrap


func _cycle_match_mode() -> void:
	if _match_mode == MATCH_MODE_AI:
		_set_match_mode(MATCH_MODE_LAN_HOST)
	elif _match_mode == MATCH_MODE_LAN_HOST:
		_set_match_mode(MATCH_MODE_LAN_JOIN)
	else:
		_set_match_mode(MATCH_MODE_AI)


func _set_match_mode(mode: StringName) -> void:
	_match_mode = mode
	if _match_mode != MATCH_MODE_LAN_JOIN:
		LobbyDiscovery.stop_scanning()
	_update_multiplayer_controls()
	_repaint_combatants()


func _update_multiplayer_controls() -> void:
	if _mp_mode_button != null:
		_mp_mode_button.text = _match_mode_label()
	if _mp_address_edit != null:
		_mp_address_edit.editable = _match_mode == MATCH_MODE_LAN_JOIN
		_mp_address_edit.modulate.a = 1.0 if _mp_address_edit.editable else 0.45
	if _mp_port_spin != null:
		_mp_port_spin.editable = _match_mode != MATCH_MODE_AI
		_mp_port_spin.modulate.a = 1.0 if _match_mode != MATCH_MODE_AI else 0.45
	if _mp_status_label != null:
		_mp_status_label.text = _multiplayer_status_text()
		_mp_status_label.add_theme_color_override("font_color", COL_BONE_DIM)
	if _lobby_scan_button != null:
		_lobby_scan_button.visible = _match_mode == MATCH_MODE_LAN_JOIN
		_lobby_scan_button.disabled = _starting_match
	if _lobby_host_list != null:
		_lobby_host_list.visible = _match_mode == MATCH_MODE_LAN_JOIN
	if _lobby_status_label != null:
		_lobby_status_label.visible = _match_mode == MATCH_MODE_LAN_JOIN
	if _muster_button != null:
		match _match_mode:
			MATCH_MODE_LAN_HOST:
				_muster_button.text = "Host + ready →" if not MultiplayerState.local_ready else "Waiting for guest"
			MATCH_MODE_LAN_JOIN:
				_muster_button.text = "Join + ready →" if not MultiplayerState.local_ready else "Waiting for host"
			_:
				_muster_button.text = "Muster the host →"
		_muster_button.disabled = _starting_match


func _match_mode_label() -> String:
	match _match_mode:
		MATCH_MODE_LAN_HOST:
			return "LAN Host"
		MATCH_MODE_LAN_JOIN:
			return "LAN Join"
		_:
			return "AI"


func _foe_controller_label() -> String:
	match _match_mode:
		MATCH_MODE_LAN_HOST:
			return "LAN Guest"
		MATCH_MODE_LAN_JOIN:
			return "LAN Host"
		_:
			return "AI · Standard"


func _multiplayer_status_text() -> String:
	if MultiplayerState.has_multiplayer_match() and MultiplayerState.mode == _match_mode:
		var ready: Dictionary = MultiplayerState.ready_summary()
		if not bool(ready.get("config_match", true)):
			return "Lobby mismatch: map, seed, or factions differ from the remote peer."
		if bool(ready.get("start_allowed", false)):
			return "Both players ready. Loading match..."
		if bool(ready.get("local_ready", false)):
			return "Ready sent. Waiting for %s." % ("guest" if _match_mode == MATCH_MODE_LAN_HOST else "host")
		return "Connected lobby prepared. Press ready when both sides match."
	match _match_mode:
		MATCH_MODE_LAN_HOST:
			return "Hosts team A on port %d; guest controls team B." % _mp_port
		MATCH_MODE_LAN_JOIN:
			if _mp_address.strip_edges() == "":
				return "Enter host address before mustering."
			return "Joins %s:%d as team B." % [_mp_address.strip_edges(), _mp_port]
		_:
			return "Offline skirmish: team B is faction AI."


func _reroll_seed() -> void:
	_seed = randi() & 0xFFFFFFF
	if _seed_label != null:
		_seed_label.text = "0x%X" % _seed


func _make_faction_chip(fid: StringName) -> Control:
	var f: Dictionary = _factions.get(fid, _factions.get(&"dardanor", {}))
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pc.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	pc.add_child(hb)
	var swatch := ColorRect.new()
	swatch.color = Color(f.field)
	swatch.custom_minimum_size = Vector2(8, 8)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(swatch)
	var name_l := Label.new()
	name_l.text = String(f.short)
	name_l.add_theme_font_size_override("font_size", 15)
	name_l.add_theme_color_override("font_color", COL_BONE_DIM)
	hb.add_child(name_l)
	return pc


func _build_footer() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = -64
	hb.offset_bottom = -32
	add_child(hb)

	_est_label = Label.new()
	_est_label.text = "ESTIMATED MATCH · 18 MINUTES · ONE MATCH · NO CAMPAIGN CONTINUITY"
	_est_label.add_theme_font_size_override("font_size", 15)
	_est_label.add_theme_color_override("font_color", COL_BONE_DIM)
	_est_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_est_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	hb.add_child(actions)
	var save_preset := _make_button("Save preset", false)
	save_preset.name = "SavePresetButton"
	save_preset.pressed.connect(_save_preset)
	actions.add_child(save_preset)
	var load_preset := _make_button("Load preset", false)
	load_preset.name = "LoadPresetButton"
	load_preset.pressed.connect(_load_preset)
	actions.add_child(load_preset)
	var reroll := _make_button("Reroll seed", false)
	reroll.pressed.connect(_reroll_seed)
	actions.add_child(reroll)
	_muster_button = _make_button("Muster the host →", true)
	_muster_button.name = "MusterButton"
	_muster_button.pressed.connect(_on_muster)
	actions.add_child(_muster_button)


func _on_back() -> void:
	LobbyDiscovery.stop_all()
	SceneTransition.go("res://scenes/main_menu.tscn")


func _on_muster() -> void:
	if _starting_match:
		return
	var m: Dictionary = _maps[_selected_map_index]
	var path: String = _selected_map_path()
	var map_name: String = String(m.get("name", path.get_file().get_basename()))
	MapSession.select_builtin(path)
	MapSession.select_factions(_player_faction_id, _foe_faction_id)
	MapSession.select_ai_difficulty(_ai_difficulty)
	var result: Dictionary = _prepare_multiplayer_state(path, map_name)
	if not bool(result.get("ok", false)):
		if _mp_status_label != null:
			_mp_status_label.text = String(result.get("errors", []))
			_mp_status_label.add_theme_color_override("font_color", COL_EMBER)
		return
	if _match_mode == MATCH_MODE_AI:
		_start_loading_scene()
		return
	MultiplayerState.set_local_ready(true)
	_update_multiplayer_controls()
	if MultiplayerState.start_allowed():
		_start_loading_scene()
	elif _mp_status_label != null:
		_mp_status_label.text = _multiplayer_status_text()


func _prepare_multiplayer_state(path: String, map_name: String = "") -> Dictionary:
	match _match_mode:
		MATCH_MODE_LAN_HOST:
			var host_result: Dictionary = MultiplayerState.host_lan(_mp_port, _player_faction_id, _foe_faction_id, path, _seed)
			if bool(host_result.get("ok", false)):
				var discovery_result: Dictionary = LobbyDiscovery.start_advertising(_mp_port, _player_faction_id, _foe_faction_id, path, _seed, map_name)
				if not bool(discovery_result.get("ok", false)):
					var warnings: Array = host_result.get("warnings", []) as Array
					warnings.append("lobby discovery failed: %s" % String(discovery_result.get("errors", [])))
					host_result["warnings"] = warnings
			return host_result
		MATCH_MODE_LAN_JOIN:
			LobbyDiscovery.stop_advertising()
			var join_result: Dictionary = MultiplayerState.join_lan(_mp_address, _mp_port, _player_faction_id, _foe_faction_id, path, _seed)
			if bool(join_result.get("ok", false)):
				LobbyDiscovery.stop_scanning()
			return join_result
		_:
			LobbyDiscovery.stop_all()
			return MultiplayerState.configure_offline(_player_faction_id, _foe_faction_id, path, _seed)


func _on_multiplayer_lobby_changed(_snapshot: Dictionary) -> void:
	_update_multiplayer_controls()
	if _match_mode != MATCH_MODE_AI and MapSession.selected_map_path != "" and MultiplayerState.start_allowed():
		_start_loading_scene()


func _on_multiplayer_ready_changed(_summary: Dictionary) -> void:
	_update_multiplayer_controls()
	if _match_mode != MATCH_MODE_AI and MapSession.selected_map_path != "" and MultiplayerState.start_allowed():
		_start_loading_scene()


func _on_lobby_scan_pressed() -> void:
	if _match_mode != MATCH_MODE_LAN_JOIN:
		return
	if _lobby_scan_button != null:
		_lobby_scan_button.disabled = true
	var result: Dictionary = LobbyDiscovery.start_scanning()
	if _lobby_scan_button != null:
		_lobby_scan_button.disabled = false
	if bool(result.get("ok", false)):
		if _lobby_status_label != null:
			_lobby_status_label.text = "Scanning UDP %d for LAN hosts." % int(result.get("port", LobbyDiscovery.DISCOVERY_PORT))
			_lobby_status_label.add_theme_color_override("font_color", COL_BONE_DIM)
	else:
		if _lobby_status_label != null:
			_lobby_status_label.text = "Scan failed: %s" % String(result.get("errors", []))
			_lobby_status_label.add_theme_color_override("font_color", COL_EMBER)


func _on_lobby_hosts_changed(hosts: Array) -> void:
	_discovered_hosts = hosts.duplicate(true)
	_repaint_lobby_hosts()


func _on_lobby_discovery_status_changed(_status: StringName, message: String) -> void:
	if _lobby_status_label == null:
		return
	_lobby_status_label.text = message
	_lobby_status_label.add_theme_color_override("font_color", COL_BONE_DIM)


func _repaint_lobby_hosts() -> void:
	if _lobby_host_list == null:
		return
	_lobby_host_list.clear()
	for host in _discovered_hosts:
		if not (host is Dictionary):
			continue
		var h: Dictionary = host as Dictionary
		var label: String = "%s:%d  %s  %s" % [
			String(h.get("address", "")),
			int(h.get("listen_port", 0)),
			String(h.get("map_name", h.get("map_path", "Unknown"))),
			String(h.get("host_faction", "")).to_upper(),
		]
		_lobby_host_list.add_item(label)
	if _lobby_status_label != null:
		_lobby_status_label.text = "%d LAN host%s discovered." % [_discovered_hosts.size(), "" if _discovered_hosts.size() == 1 else "s"]


func _on_lobby_host_selected(index: int) -> void:
	if index < 0 or index >= _discovered_hosts.size():
		return
	var host: Dictionary = _discovered_hosts[index] as Dictionary
	_apply_discovered_host(host)


func _apply_discovered_host(host: Dictionary) -> void:
	_mp_address = String(host.get("address", _mp_address))
	_mp_port = int(host.get("listen_port", _mp_port))
	_foe_faction_id = FactionCatalogScript.normalize_faction_id(StringName(String(host.get("host_faction", _foe_faction_id))))
	_player_faction_id = FactionCatalogScript.normalize_faction_id(StringName(String(host.get("guest_faction", _player_faction_id))))
	_seed = int(host.get("match_seed", _seed))
	_select_map_path(String(host.get("map_path", "")))
	if _mp_address_edit != null:
		_mp_address_edit.text = _mp_address
	if _mp_port_spin != null:
		_mp_port_spin.value = _mp_port
	if _seed_label != null:
		_seed_label.text = "0x%X" % _seed
	_repaint_preview()
	_repaint_combatants()
	_update_multiplayer_controls()


func _save_preset() -> void:
	var result: Dictionary = _save_preset_to_path(SKIRMISH_PRESET_PATH)
	if bool(result.get("ok", false)):
		_set_footer_status("PRESET SAVED · %s" % _selected_map_path().get_file().get_basename().to_upper(), false)
	else:
		_set_footer_status("PRESET SAVE FAILED · %s" % String(result.get("errors", [])), true)


func _load_preset() -> void:
	var result: Dictionary = _load_preset_from_path(SKIRMISH_PRESET_PATH)
	if bool(result.get("ok", false)):
		_set_footer_status("PRESET LOADED · %s" % _selected_map_path().get_file().get_basename().to_upper(), false)
	else:
		_set_footer_status("PRESET LOAD FAILED · %s" % String(result.get("errors", [])), true)


func _save_preset_to_path(path: String) -> Dictionary:
	var errors: Array[String] = []
	if path.strip_edges() == "":
		errors.append("empty preset path")
		return {"ok": false, "errors": errors}
	var config := ConfigFile.new()
	config.set_value(SKIRMISH_PRESET_SECTION, "map_path", _selected_map_path())
	config.set_value(SKIRMISH_PRESET_SECTION, "player_faction", String(_player_faction_id))
	config.set_value(SKIRMISH_PRESET_SECTION, "foe_faction", String(_foe_faction_id))
	config.set_value(SKIRMISH_PRESET_SECTION, "seed", _seed)
	config.set_value(SKIRMISH_PRESET_SECTION, "ai_difficulty", String(_ai_difficulty))
	config.set_value(SKIRMISH_PRESET_SECTION, "match_mode", String(_match_mode))
	config.set_value(SKIRMISH_PRESET_SECTION, "mp_address", _mp_address.strip_edges())
	config.set_value(SKIRMISH_PRESET_SECTION, "mp_port", _mp_port)
	var err: int = config.save(path)
	if err != OK:
		errors.append("save failed: %s" % error_string(err))
		return {"ok": false, "errors": errors}
	return {"ok": true, "path": path}


func _load_preset_from_path(path: String) -> Dictionary:
	var errors: Array[String] = []
	if path.strip_edges() == "":
		errors.append("empty preset path")
		return {"ok": false, "errors": errors}
	var config := ConfigFile.new()
	var err: int = config.load(path)
	if err != OK:
		errors.append("load failed: %s" % error_string(err))
		return {"ok": false, "errors": errors}

	var loaded_player: StringName = _normalize_known_faction(config.get_value(SKIRMISH_PRESET_SECTION, "player_faction", _player_faction_id), _player_faction_id)
	var loaded_foe: StringName = _normalize_known_faction(config.get_value(SKIRMISH_PRESET_SECTION, "foe_faction", _foe_faction_id), _foe_faction_id)
	if loaded_player == loaded_foe:
		loaded_foe = _first_faction_except(loaded_player)
	_player_faction_id = loaded_player
	_foe_faction_id = loaded_foe

	_seed = int(config.get_value(SKIRMISH_PRESET_SECTION, "seed", _seed)) & 0xFFFFFFF
	_ai_difficulty = MapSession.normalize_ai_difficulty(config.get_value(SKIRMISH_PRESET_SECTION, "ai_difficulty", String(_ai_difficulty)))
	if _difficulty_value_label != null:
		_difficulty_value_label.text = _difficulty_display(_ai_difficulty)
	_match_mode = _normalize_match_mode(config.get_value(SKIRMISH_PRESET_SECTION, "match_mode", _match_mode))
	_mp_address = String(config.get_value(SKIRMISH_PRESET_SECTION, "mp_address", _mp_address)).strip_edges()
	if _mp_address == "":
		_mp_address = "127.0.0.1"
	_mp_port = clampi(int(config.get_value(SKIRMISH_PRESET_SECTION, "mp_port", _mp_port)), MultiplayerState.MIN_PORT, MultiplayerState.MAX_PORT)

	var map_path: String = String(config.get_value(SKIRMISH_PRESET_SECTION, "map_path", _selected_map_path()))
	if map_path != "" and not _select_map_path(map_path):
		errors.append("map unavailable: %s" % map_path)
		_select_map_path(FALLBACK_MAP)
	if _match_mode != MATCH_MODE_LAN_JOIN:
		LobbyDiscovery.stop_scanning()
	if _seed_label != null:
		_seed_label.text = "0x%X" % _seed
	if _mp_address_edit != null:
		_mp_address_edit.text = _mp_address
	if _mp_port_spin != null:
		_mp_port_spin.value = _mp_port
	_repaint_preview()
	_repaint_combatants()
	_update_multiplayer_controls()
	return {"ok": errors.is_empty(), "errors": errors, "path": path}


func _selected_map_path() -> String:
	if _selected_map_index >= 0 and _selected_map_index < _maps.size():
		var m: Dictionary = _maps[_selected_map_index]
		var path: String = String(m.get("path", ""))
		if path != "":
			return path
	return FALLBACK_MAP


func _normalize_known_faction(value: Variant, fallback: StringName) -> StringName:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(StringName(String(value)))
	if _factions.has(normalized):
		return normalized
	if _factions.has(fallback):
		return fallback
	if not _faction_order.is_empty():
		return _faction_order[0]
	return &"dardanor"


func _first_faction_except(fid: StringName) -> StringName:
	for candidate: StringName in _faction_order:
		if candidate != fid:
			return candidate
	return &"mirgath" if fid != &"mirgath" else &"dardanor"


func _normalize_match_mode(value: Variant) -> StringName:
	var mode: StringName = StringName(String(value))
	match mode:
		MATCH_MODE_AI, MATCH_MODE_LAN_HOST, MATCH_MODE_LAN_JOIN:
			return mode
		_:
			return MATCH_MODE_AI


func _set_footer_status(message: String, is_error: bool) -> void:
	if _est_label == null:
		return
	_est_label.text = message
	_est_label.add_theme_color_override("font_color", COL_EMBER if is_error else COL_BONE_DIM)


func _select_map_path(path: String) -> bool:
	if path == "":
		return false
	for i in range(_maps.size()):
		var map: Dictionary = _maps[i]
		if String(map.get("path", "")) == path:
			_select_map(i)
			return true
	return false


func _start_loading_scene() -> void:
	if _starting_match:
		return
	_starting_match = true
	LobbyDiscovery.stop_all()
	SceneTransition.go("res://scenes/loading_screen.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _faction_popover != null:
				_close_faction_popover()
			else:
				_on_back()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_on_muster()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			_reroll_seed()
			get_viewport().set_input_as_handled()


# --- Helpers ---


func _make_panel(title: String, kicker: String) -> PanelContainer:
	# PanelContainer so the frame tracks its body (bare Panels let content
	# bleed across columns at narrow adaptive-canvas widths), and clipped so
	# any residual overflow stays inside its own frame.
	var p := PanelContainer.new()
	p.clip_contents = true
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
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 16)
	b.focus_mode = Control.FOCUS_NONE
	var bg: Color = Color(0.345, 0.267, 0.122, 1.0) if primary else Color(0.227, 0.188, 0.141, 1.0)
	var border: Color = COL_BRASS_DIM if primary else COL_OAK_LINE
	var fc: Color = Color(0.965, 0.933, 0.804, 1.0) if primary else COL_BONE
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", COL_BONE_DIM)
	b.add_theme_stylebox_override("normal", _btn_style(bg, border))
	b.add_theme_stylebox_override("hover", _btn_style(bg.lerp(Color(1, 1, 1), 0.08), COL_BRASS))
	b.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.1), COL_BRASS))
	b.add_theme_stylebox_override("disabled", _btn_style(Color(0.078, 0.075, 0.060, 0.74), Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.7)))
	return b


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


# --- Map thumb (inner class) — abstract sketch per zone tint. ---


class _MapThumb:
	extends Control
	var tint_color: Color = Color(0.290, 0.239, 0.173)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.1, 0.094, 0.075))
		# Sketched coast / river curve.
		var y0: float = h * 0.55
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(0, int(w) + 1, 4):
			var x: float = float(i)
			var y: float = y0 + sin(x * 0.18) * 4.0
			pts.append(Vector2(x, y))
		draw_polyline(pts, tint_color, 1.4, true)
		# Two spawn dots.
		draw_circle(Vector2(w * 0.18, h * 0.30), 1.6, tint_color)
		draw_circle(Vector2(w * 0.82, h * 0.78), 1.6, tint_color)


# --- Banner widget (inner class) — same draw as faction_select. ---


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
		draw_polyline(line_pts, accent_color, 1.2, true)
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
					draw_line(p1, p2, charge_color, max(1.0, r * 0.10))
			"oak":
				var top2 := Vector2(cx, cy - r * 1.1)
				var bl := Vector2(cx - r, cy + r * 0.7)
				var br := Vector2(cx + r, cy + r * 0.7)
				draw_colored_polygon(PackedVector2Array([top2, br, bl]), charge_color)
				draw_rect(Rect2(cx - r * 0.15, cy + r * 0.5, r * 0.3, r * 0.55), charge_color)
			"circle":
				draw_circle(Vector2(cx, cy), r, charge_color)
				draw_arc(Vector2(cx, cy), r * 0.55, 0, TAU, 24, accent_color, max(1.0, r * 0.08))
			"disc":
				draw_circle(Vector2(cx, cy), r, charge_color)
			"antler":
				var stem_top := Vector2(cx, cy - r * 0.9)
				var stem_bot := Vector2(cx, cy + r * 0.6)
				draw_line(stem_top, stem_bot, charge_color, max(1.5, r * 0.18))
				for sgn in [-1.0, 1.0]:
					var p_a := Vector2(cx, cy - r * 0.5)
					var p_b := Vector2(cx + sgn * r * 0.7, cy - r * 0.9)
					var p_c := Vector2(cx + sgn * r * 1.0, cy - r * 0.3)
					draw_line(p_a, p_b, charge_color, max(1.5, r * 0.14))
					draw_line(p_b, p_c, charge_color, max(1.5, r * 0.14))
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
