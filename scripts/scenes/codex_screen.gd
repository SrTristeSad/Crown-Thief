extends Control
## Codex — three-column lore browser.
##
## Ports .../screens/codex.jsx — sidebar of the eight factions + topic
## bookmarks, detail panel with header + tab strip, aside with Vault
## posture + calendar. Every faction tab is backed by the shared faction
## lore catalog so names, capitals, units, and diplomacy stay synchronized
## with the gameplay catalog.

const COL_BG := Color("#0a0805")
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_EMBER := Color(0.831, 0.388, 0.294, 1.0)
const COL_MOSS := Color(0.420, 0.541, 0.290, 1.0)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")
const FactionLoreCatalogScript := preload("res://scripts/data/faction_lore_catalog.gd")

const TOPICS: Array = [
	"The Old Crown", "The Hollow Years", "The Eight Wars",
	"The Compact", "The Vault", "Calendar",
]

const TABS: Array = ["Overview", "History", "Units", "Heroes", "Diplomacy", "Capital", "Music"]

const CALENDAR: Array = [
	["-280", "Old Crown falls"],
	["-210", "Volcanic eruptions · Ashen begins"],
	["-60",  "Mirgath council formalized"],
	["-18",  "Dardanor charter ratified"],
	["0",    "Compact begins"],
	["214",  "Vault unsealed"],
]


# --- State ---
var _selected_id: StringName = &"sahanar"
var _active_tab: String = "Overview"
var _active_topic: String = ""
var _factions_order: Array[StringName] = []
var _faction_data: Dictionary = {}
var _sidebar_buttons: Array = []
var _topic_buttons: Array = []
var _detail_root: VBoxContainer
var _aside_vault_paragraph: Label


func _ready() -> void:
	_factions_order = FactionCatalogScript.faction_ids()
	_faction_data = FactionCatalogScript.faction_ui_map()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# If we arrived from war_room/results with a selected banner, focus it.
	if MapSession.selected_faction_design != &"":
		_selected_id = FactionCatalogScript.normalize_faction_id(MapSession.selected_faction_design)
	_build_background()
	_build_header()
	_build_columns()
	_select_faction(_selected_id)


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


func _build_header() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 32
	hb.offset_bottom = 92
	add_child(hb)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)
	var k := Label.new()
	k.text = "CODEX OF CALENMARK"
	k.add_theme_font_size_override("font_size", 15)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	left.add_child(k)
	var t := Label.new()
	t.text = "The Eight, in their own words"
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", COL_BONE)
	left.add_child(t)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	hb.add_child(actions)
	var search := Panel.new()
	search.custom_minimum_size = Vector2(280, 32)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.30)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	search.add_theme_stylebox_override("panel", sb)
	var sl := Label.new()
	sl.text = "⌕  Search the codex…"
	sl.add_theme_font_size_override("font_size", 16)
	sl.add_theme_color_override("font_color", COL_BONE_DIM)
	sl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sl.offset_left = 12
	sl.offset_right = -12
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	search.add_child(sl)
	actions.add_child(search)
	var close := Button.new()
	close.text = "← Back"
	close.flat = true
	close.add_theme_color_override("font_color", COL_BONE_DIM)
	close.add_theme_color_override("font_hover_color", COL_BONE)
	close.pressed.connect(_on_back)
	actions.add_child(close)


func _build_columns() -> void:
	var grid := HBoxContainer.new()
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 64
	grid.offset_right = -64
	grid.offset_top = 130
	grid.offset_bottom = -36
	grid.add_theme_constant_override("separation", 18)
	add_child(grid)

	# Sidebar.
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size = Vector2(220, 0)
	sidebar.add_theme_constant_override("separation", 0)
	grid.add_child(sidebar)
	var head1 := Label.new()
	head1.text = "FACTIONS · 8"
	head1.add_theme_font_size_override("font_size", 14)
	head1.add_theme_color_override("font_color", COL_BONE_DIM)
	sidebar.add_child(head1)
	_sidebar_buttons.clear()
	for fid in _factions_order:
		var row := _make_sidebar_row(fid)
		_sidebar_buttons.append({"id": fid, "node": row})
		sidebar.add_child(row)
	var topics_head := Label.new()
	topics_head.text = "TOPICS"
	topics_head.add_theme_font_size_override("font_size", 14)
	topics_head.add_theme_color_override("font_color", COL_BONE_DIM)
	topics_head.add_theme_constant_override("margin_top", 14)
	sidebar.add_child(topics_head)
	_topic_buttons.clear()
	for t in TOPICS:
		var topic := _make_topic_row(String(t))
		_topic_buttons.append({"name": String(t), "node": topic})
		sidebar.add_child(topic)

	# Detail (center).
	_detail_root = VBoxContainer.new()
	_detail_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_root.add_theme_constant_override("separation", 14)
	grid.add_child(_detail_root)

	# Aside (right).
	var aside := VBoxContainer.new()
	aside.custom_minimum_size = Vector2(360, 0)
	aside.add_theme_constant_override("separation", 14)
	grid.add_child(aside)
	aside.add_child(_build_vault_panel())
	aside.add_child(_build_calendar_panel())


func _make_sidebar_row(fid: StringName) -> Button:
	var f: Dictionary = _faction_data.get(fid, _faction_data.get(&"dardanor", {}))
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, 48)
	btn.add_theme_stylebox_override("normal", _sidebar_style(false, Color(f.charge)))
	btn.add_theme_stylebox_override("hover", _sidebar_style(true, Color(f.charge)))
	btn.add_theme_stylebox_override("pressed", _sidebar_style(true, Color(f.charge)))
	btn.pressed.connect(_select_faction.bind(fid))

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_right = -12
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	var b := _Banner.new()
	b.field_color = Color(f.field)
	b.charge_color = Color(f.charge)
	b.accent_color = Color(f.accent)
	b.glyph = String(f.glyph)
	b.custom_minimum_size = Vector2(22, 32)
	hb.add_child(b)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	hb.add_child(col)
	var name_l := Label.new()
	name_l.text = String(f.short)
	name_l.add_theme_font_size_override("font_size", 18)
	name_l.add_theme_color_override("font_color", COL_BONE_2)
	col.add_child(name_l)
	var cap := Label.new()
	cap.text = String(f.capital).split(" ")[0].to_upper()
	cap.add_theme_font_size_override("font_size", 11)
	cap.add_theme_color_override("font_color", COL_BONE_DIM)
	col.add_child(cap)
	return btn


func _make_topic_row(topic_name: String) -> Button:
	var btn := Button.new()
	btn.text = topic_name
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, 28)
	btn.add_theme_color_override("font_color", COL_BONE_2)
	btn.add_theme_color_override("font_hover_color", COL_BONE)
	btn.pressed.connect(_select_topic.bind(topic_name))
	return btn


func _sidebar_style(active: bool, charge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = Color(0.788, 0.627, 0.384, 0.06)
		sb.border_color = charge
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(0, 0, 0, 0)
	sb.border_width_left = 3
	sb.border_width_right = 0
	sb.border_width_top = 0
	sb.border_width_bottom = 1
	# Bottom dashed-look approximation.
	if not active:
		sb.border_color = COL_OAK_LINE
		sb.border_width_left = 0
	return sb


func _select_faction(fid: StringName) -> void:
	_selected_id = fid
	_active_topic = ""
	for entry in _sidebar_buttons:
		var btn: Button = entry.node
		var f: Dictionary = _faction_data.get(entry.id, _faction_data.get(&"dardanor", {}))
		var active: bool = entry.id == fid
		btn.add_theme_stylebox_override("normal", _sidebar_style(active, Color(f.charge)))
	_repaint_topic_buttons()
	_repaint_detail()
	_repaint_vault()


func _select_topic(topic_name: String) -> void:
	_active_topic = topic_name
	for entry in _sidebar_buttons:
		var btn: Button = entry.node
		var f: Dictionary = _faction_data.get(entry.id, _faction_data.get(&"dardanor", {}))
		btn.add_theme_stylebox_override("normal", _sidebar_style(false, Color(f.charge)))
	_repaint_topic_buttons()
	_repaint_topic_detail()


func _repaint_topic_buttons() -> void:
	for entry in _topic_buttons:
		var btn: Button = entry.node
		var active: bool = String(entry.name) == _active_topic
		btn.add_theme_color_override("font_color", COL_BRASS if active else COL_BONE_2)


func _repaint_detail() -> void:
	for c in _detail_root.get_children():
		c.queue_free()
	if not _active_topic.is_empty():
		_repaint_topic_detail()
		return
	var f: Dictionary = _faction_data.get(_selected_id, _faction_data.get(&"dardanor", {}))

	# Faction header card.
	var header := Panel.new()
	header.custom_minimum_size = Vector2(0, 200)
	var hsb := StyleBoxFlat.new()
	var bg: Color = Color(f.field)
	bg.a = 0.30
	hsb.bg_color = bg
	hsb.border_color = Color(f.charge)
	hsb.border_color.a = 0.55
	hsb.border_width_left = 1
	hsb.border_width_right = 1
	hsb.border_width_top = 1
	hsb.border_width_bottom = 1
	header.add_theme_stylebox_override("panel", hsb)
	_detail_root.add_child(header)

	var inner := HBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 22
	inner.offset_right = -22
	inner.offset_top = 22
	inner.offset_bottom = -22
	inner.add_theme_constant_override("separation", 22)
	header.add_child(inner)
	var b := _Banner.new()
	b.field_color = Color(f.field)
	b.charge_color = Color(f.charge)
	b.accent_color = Color(f.accent)
	b.glyph = String(f.glyph)
	b.custom_minimum_size = Vector2(84, 116)
	inner.add_child(b)
	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", 6)
	inner.add_child(meta)
	var caps := Label.new()
	caps.text = "CAPITAL %s · FORMED %s · POP. %s" % [
		String(f.capital).to_upper(), String(f.formed).to_upper(), String(f.population)
	]
	caps.add_theme_font_size_override("font_size", 14)
	caps.add_theme_color_override("font_color", COL_BONE_DIM)
	meta.add_child(caps)
	var name_l := Label.new()
	name_l.text = String(f.name)
	name_l.add_theme_font_size_override("font_size", 36)
	name_l.add_theme_color_override("font_color", COL_BONE)
	meta.add_child(name_l)
	var motto := Label.new()
	motto.text = "“%s”" % String(f.motto)
	motto.add_theme_font_size_override("font_size", 18)
	motto.add_theme_color_override("font_color", COL_BONE_2)
	meta.add_child(motto)

	# Tab strip.
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 2)
	_detail_root.add_child(tab_row)
	for t in TABS:
		tab_row.add_child(_make_tab(String(t), Color(f.charge)))
	var sep := Control.new()
	sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(sep)
	var entries_l := Label.new()
	entries_l.text = "%d ENTRIES" % _entry_count_for_tab(f)
	entries_l.add_theme_font_size_override("font_size", 14)
	entries_l.add_theme_color_override("font_color", COL_BONE_DIM)
	tab_row.add_child(entries_l)

	# Active-tab content.
	var content := _make_panel(_active_tab, "%s" % String(f.short).to_upper())
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_root.add_child(content)
	var body: VBoxContainer = content.get_node("Body")
	_populate_active_tab(body, f)


func _repaint_topic_detail() -> void:
	for c in _detail_root.get_children():
		c.queue_free()
	var header := Panel.new()
	header.custom_minimum_size = Vector2(0, 160)
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.078, 0.075, 0.060, 0.92)
	hsb.border_color = COL_BRASS_DIM
	hsb.border_width_left = 1
	hsb.border_width_right = 1
	hsb.border_width_top = 1
	hsb.border_width_bottom = 1
	header.add_theme_stylebox_override("panel", hsb)
	_detail_root.add_child(header)

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 22
	inner.offset_right = -22
	inner.offset_top = 22
	inner.offset_bottom = -22
	inner.add_theme_constant_override("separation", 8)
	header.add_child(inner)
	var kicker := Label.new()
	kicker.text = "CODEX TOPIC"
	kicker.add_theme_font_size_override("font_size", 14)
	kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	inner.add_child(kicker)
	var title := Label.new()
	title.text = _active_topic
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", COL_BONE)
	inner.add_child(title)
	var count := Label.new()
	count.text = "%d ENTRIES" % FactionLoreCatalogScript.topic_rows(_active_topic).size()
	count.add_theme_font_size_override("font_size", 14)
	count.add_theme_color_override("font_color", COL_BRASS)
	inner.add_child(count)

	var content := _make_panel(_active_topic, "CALENMARK")
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_root.add_child(content)
	var body: VBoxContainer = content.get_node("Body")
	_add_fact_rows(body, FactionLoreCatalogScript.topic_rows(_active_topic), COL_BRASS)


func _populate_active_tab(body: VBoxContainer, f: Dictionary) -> void:
	match _active_tab:
		"Overview":
			_populate_overview_tab(body, f)
		"History":
			_populate_history_tab(body, f)
		"Units":
			_populate_units_tab(body, f)
		"Heroes":
			_populate_heroes_tab(body, f)
		"Diplomacy":
			_populate_diplomacy_tab(body, f)
		"Capital":
			_populate_capital_tab(body, f)
		"Music":
			_populate_music_tab(body, f)
		_:
			_populate_overview_tab(body, f)


func _populate_overview_tab(body: VBoxContainer, f: Dictionary) -> void:
	body.add_child(_make_body_label(String(f.ethos), 14, COL_BONE_2))
	_add_fact_rows(body, [
		{"label": "Doctrine", "value": String(f.trait)},
		{"label": "Signature", "value": String(f.signature)},
		{"label": "Silhouette", "value": String(f.silhouette).capitalize()},
		{"label": "Difficulty", "value": String(f.diff_label)},
	], Color(f.charge))
	_add_heraldry_swatches(body, f)


func _populate_history_tab(body: VBoxContainer, f: Dictionary) -> void:
	body.add_child(_make_body_label("TIMELINE", 10, COL_BONE_DIM))
	_add_fact_rows(body, FactionLoreCatalogScript.history_rows(_selected_id), Color(f.charge))


func _populate_units_tab(body: VBoxContainer, f: Dictionary) -> void:
	body.add_child(_make_body_label("FIELD ROSTER", 10, COL_BONE_DIM))
	_add_roster_rows(body, f, false)


func _populate_heroes_tab(body: VBoxContainer, f: Dictionary) -> void:
	body.add_child(_make_body_label("HERO MUSTER", 10, COL_BONE_DIM))
	_add_roster_rows(body, f, true)


func _populate_diplomacy_tab(body: VBoxContainer, f: Dictionary) -> void:
	body.add_child(_make_body_label("COMPACT POSTURE", 10, COL_BONE_DIM))
	_add_fact_rows(body, FactionLoreCatalogScript.diplomacy_rows(_selected_id), Color(f.charge))


func _populate_capital_tab(body: VBoxContainer, f: Dictionary) -> void:
	var profile: Dictionary = FactionLoreCatalogScript.capital_profile(_selected_id)
	_add_fact_rows(body, [
		{"label": "Seat", "value": String(profile.get("seat", f.capital))},
		{"label": "Terrain", "value": String(profile.get("terrain", ""))},
		{"label": "Civic profile", "value": String(profile.get("profile", ""))},
		{"label": "War room", "value": String(profile.get("war_room", ""))},
	], Color(f.charge))


func _populate_music_tab(body: VBoxContainer, f: Dictionary) -> void:
	body.add_child(_make_body_label("SCORE CUES", 10, COL_BONE_DIM))
	_add_fact_rows(body, FactionLoreCatalogScript.music_rows(_selected_id), Color(f.charge))


func _entry_count_for_tab(f: Dictionary) -> int:
	match _active_tab:
		"History":
			return FactionLoreCatalogScript.history_rows(_selected_id).size()
		"Units":
			return _count_roster_entries(f, false)
		"Heroes":
			return _count_roster_entries(f, true)
		"Diplomacy":
			return FactionLoreCatalogScript.diplomacy_rows(_selected_id).size()
		"Capital":
			return FactionLoreCatalogScript.capital_profile(_selected_id).keys().size()
		"Music":
			return FactionLoreCatalogScript.music_rows(_selected_id).size()
	return 4


func _count_roster_entries(f: Dictionary, heroes_only: bool) -> int:
	var units: Dictionary = FactionCatalogScript.unit_definitions()
	var roster_ids: Array = f.get("roster_unit_ids", []) as Array
	var count: int = 0
	for raw_id in roster_ids:
		var unit_data: Dictionary = units.get(StringName(raw_id), {})
		var is_hero: bool = unit_data.get("archetype", &"") == &"hero"
		if is_hero == heroes_only:
			count += 1
	return count


func _add_heraldry_swatches(body: VBoxContainer, f: Dictionary) -> void:
	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 8)
	for hex in [String(f.field), String(f.charge), String(f.accent)]:
		var sw := ColorRect.new()
		sw.color = Color(hex)
		sw.custom_minimum_size = Vector2(0, 32)
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(sw)
	body.add_child(hr)


func _add_roster_rows(body: VBoxContainer, f: Dictionary, heroes_only: bool) -> void:
	var units: Dictionary = FactionCatalogScript.unit_definitions()
	var roster_ids: Array = f.get("roster_unit_ids", []) as Array
	for raw_id in roster_ids:
		var unit_data: Dictionary = units.get(StringName(raw_id), {})
		if unit_data.is_empty():
			continue
		var is_hero: bool = unit_data.get("archetype", &"") == &"hero"
		if is_hero != heroes_only:
			continue
		body.add_child(_make_unit_summary_row(unit_data, Color(f.charge), heroes_only))


func _make_unit_summary_row(unit_data: Dictionary, charge: Color, heroes_tab: bool) -> Panel:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(0, 58)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.78)
	var is_signature: bool = StringName(unit_data.get("slot", &"")) == &"signature"
	sb.border_color = charge if is_signature else COL_OAK_LINE
	sb.border_width_left = 2 if is_signature else 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	row.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_right = -12
	hb.offset_top = 8
	hb.offset_bottom = -8
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)

	var slot := Label.new()
	slot.text = FactionLoreCatalogScript.slot_label(StringName(unit_data.get("slot", &""))).to_upper()
	slot.custom_minimum_size = Vector2(84, 0)
	slot.add_theme_font_size_override("font_size", 14)
	slot.add_theme_color_override("font_color", charge)
	slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(slot)

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 1)
	hb.add_child(main)
	var name_l := Label.new()
	name_l.text = String(unit_data.get("display_name", ""))
	name_l.add_theme_font_size_override("font_size", 16)
	name_l.add_theme_color_override("font_color", COL_BONE)
	main.add_child(name_l)
	var role_l := Label.new()
	role_l.text = String(unit_data.get("role_text", ""))
	role_l.add_theme_font_size_override("font_size", 15)
	role_l.add_theme_color_override("font_color", COL_BONE_2)
	main.add_child(role_l)

	var meta := Label.new()
	if heroes_tab:
		meta.text = "%sg · %s" % [
			str(int(unit_data.get("cost", 0))),
			FactionLoreCatalogScript.requirement_text(unit_data),
		]
	else:
		meta.text = "TIER %d · HP %d · DMG %d" % [
			int(unit_data.get("tier", 0)),
			int(unit_data.get("hp", 0)),
			int(unit_data.get("damage", 0)),
		]
	meta.add_theme_font_size_override("font_size", 14)
	meta.add_theme_color_override("font_color", COL_BONE_DIM)
	meta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(meta)
	return row


func _add_fact_rows(body: VBoxContainer, rows: Array[Dictionary], charge: Color) -> void:
	for row_data: Dictionary in rows:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		var key_l := Label.new()
		key_l.text = String(row_data.get("label", "")).to_upper()
		key_l.custom_minimum_size = Vector2(118, 0)
		key_l.add_theme_font_size_override("font_size", 14)
		key_l.add_theme_color_override("font_color", charge)
		key_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(key_l)
		var value_l := Label.new()
		value_l.text = String(row_data.get("value", ""))
		value_l.add_theme_font_size_override("font_size", 18)
		value_l.add_theme_color_override("font_color", COL_BONE_2)
		value_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(value_l)
		body.add_child(hb)
		var line := ColorRect.new()
		line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.45)
		line.custom_minimum_size = Vector2(0, 1)
		body.add_child(line)


func _make_body_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_tab(name_str: String, charge: Color) -> Control:
	var btn := Button.new()
	btn.text = name_str.to_upper()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	btn.custom_minimum_size = Vector2(0, 30)
	var active: bool = name_str == _active_tab
	btn.add_theme_color_override(
		"font_color", COL_BONE if active else COL_BONE_DIM
	)
	btn.add_theme_color_override("font_hover_color", COL_BONE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = charge if active else Color(0, 0, 0, 0)
	sb.border_width_bottom = 2
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.pressed.connect(_select_tab.bind(name_str))
	return btn


func _select_tab(name_str: String) -> void:
	_active_tab = name_str
	_active_topic = ""
	_repaint_topic_buttons()
	_repaint_detail()


func _build_vault_panel() -> PanelContainer:
	var p := _make_panel("At the Vault", "YEAR 214 · FACTION POSTURE")
	var body: VBoxContainer = p.get_node("Body")
	_aside_vault_paragraph = Label.new()
	_aside_vault_paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aside_vault_paragraph.add_theme_font_size_override("font_size", 18)
	_aside_vault_paragraph.add_theme_color_override("font_color", COL_BONE_2)
	body.add_child(_aside_vault_paragraph)
	# Compact clauses (static).
	var rule := Label.new()
	rule.text = "COMPACT CLAUSES UPHELD"
	rule.add_theme_font_size_override("font_size", 14)
	rule.add_theme_color_override("font_color", COL_BONE_DIM)
	body.add_child(rule)
	for entry in [
		["Borders of Year One", "kept", false],
		["Free movement", "kept", false],
		["No bonded labour", "kept", false],
		["Maugrad hearing", "ignored · 40y", true],
	]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		var k := Label.new()
		k.text = String(entry[0])
		k.add_theme_font_size_override("font_size", 15)
		k.add_theme_color_override("font_color", COL_BONE_2)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(k)
		var v := Label.new()
		v.text = String(entry[1]).to_upper()
		v.add_theme_font_size_override("font_size", 15)
		v.add_theme_color_override("font_color", COL_EMBER if bool(entry[2]) else COL_MOSS)
		hb.add_child(v)
		body.add_child(hb)
		var line := ColorRect.new()
		line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
		line.custom_minimum_size = Vector2(0, 1)
		body.add_child(line)
	return p


func _build_calendar_panel() -> PanelContainer:
	var p := _make_panel("Calendar", "ARGENT YEAR ONE = 0")
	var body: VBoxContainer = p.get_node("Body")
	for entry in CALENDAR:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var y := Label.new()
		y.text = String(entry[0])
		y.add_theme_font_size_override("font_size", 16)
		y.add_theme_color_override(
			"font_color", COL_EMBER if String(entry[0]) == "214" else COL_BRASS
		)
		y.custom_minimum_size = Vector2(54, 0)
		hb.add_child(y)
		var e := Label.new()
		e.text = String(entry[1])
		e.add_theme_font_size_override("font_size", 16)
		e.add_theme_color_override("font_color", COL_BONE_2)
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(e)
		body.add_child(hb)
		var line := ColorRect.new()
		line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
		line.custom_minimum_size = Vector2(0, 1)
		body.add_child(line)
	return p


func _repaint_vault() -> void:
	if _aside_vault_paragraph == null:
		return
	_aside_vault_paragraph.text = FactionLoreCatalogScript.vault_posture(_selected_id)


func _on_back() -> void:
	# Return to the previous structural screen if known, else main menu.
	if MapSession.last_match_winner_team != 0:
		SceneTransition.go("res://scenes/results_screen.tscn")
	else:
		SceneTransition.go("res://scenes/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_on_back()
			get_viewport().set_input_as_handled()


# --- Helpers ---


func _make_panel(title: String, kicker: String) -> PanelContainer:
	# PanelContainer so the frame grows with its body — a bare Panel has no
	# content-derived minimum size, which let stacked aside panels collapse
	# and their full-rect bodies render on top of each other.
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
