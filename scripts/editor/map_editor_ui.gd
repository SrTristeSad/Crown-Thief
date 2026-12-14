extends CanvasLayer
class_name MapEditorUI
## MapEditorUI
##
## Code-built editor chrome: top toolbar, left palette, right inspector,
## bottom status bar. Emits signals; the editor root wires them to the
## state model and controller.

signal new_pressed
signal open_pressed(map_id: String)
signal save_pressed
signal playtest_pressed
signal back_pressed
signal palette_item_selected(kind: StringName, id: StringName, team: int)
signal delete_pressed
signal duplicate_pressed
signal rotate_pressed(delta_deg: float)
signal map_meta_changed(id: String, display_name: String)

# Banners of the Eight design tokens (CONSTRUCT chrome) — matched to
# shared/styles.css in the design bundle.
const COLOR_BG := Color(0.165, 0.137, 0.106, 0.92)        # oak @92
const COLOR_BG_STRONG := Color(0.078, 0.075, 0.060, 0.96) # ink @96
const COLOR_BORDER := Color(0.290, 0.239, 0.173, 1.0)     # oak-line
const COLOR_TEXT := Color(0.925, 0.894, 0.816, 1.0)       # bone
const COLOR_MUTED := Color(0.545, 0.506, 0.439, 1.0)      # bone-dim
const COLOR_GOLD := Color(0.788, 0.627, 0.384, 1.0)       # brass
const COLOR_RED := Color(0.831, 0.388, 0.294, 1.0)        # ember
const COLOR_GREEN := Color(0.420, 0.541, 0.290, 1.0)      # moss

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")
const MapDataScript := preload("res://scripts/maps/map_data.gd")

const PROP_DISPLAY_NAMES := {
	&"tree": "Tree",
	&"rock": "Rock",
	&"ground_patch": "Ground Patch",
	&"ulpian_castle": "Ulpian Castle",
	&"daorson_keep": "Daorson Keep",
	&"palm_tree": "Palm Tree",
	&"pine_tree": "Pine Tree",
	&"dead_tree": "Dead Tree",
	&"lava_pool": "Lava Pool",
	&"water_pool": "Water Pool",
	&"snow_patch": "Snow Patch",
	&"bone_pile": "Bone Pile",
	&"ruins_column": "Ruins Column",
	&"brass_pipe": "Brass Pipe",
	&"bush": "Bush",
	&"cactus": "Cactus",
	&"dune": "Dune",
	&"totem_post": "Totem Post",
}

const OBJECTIVE_DISPLAY_NAMES := {
	&"vision": "Vision Objective",
	&"income": "Income Objective",
	&"morale": "Morale Objective",
	&"forward_base": "Forward Base",
}

var _toolbar: Panel
var _palette: Panel
var _palette_box: VBoxContainer
var _inspector: Panel
var _inspector_box: VBoxContainer
var _status: Panel
var _status_label: Label
var _title_label: Label
var _open_list: ItemList = null

var _last_state: MapEditorState = null
var _active_building_team: int = 1


func setup(state: MapEditorState) -> void:
	_last_state = state
	state.changed.connect(_refresh_inspector)
	state.selection_changed.connect(_refresh_inspector)
	state.dirty_changed.connect(_on_dirty_changed)
	_refresh_inspector()
	_refresh_title()


func _ready() -> void:
	_build_toolbar()
	_build_palette()
	_build_inspector()
	_build_status()


# --- Toolbar (top) ---


func _build_toolbar() -> void:
	_toolbar = Panel.new()
	_toolbar.name = "Toolbar"
	_toolbar.anchor_right = 1.0
	_toolbar.offset_top = 0
	_toolbar.offset_bottom = 56
	_style_panel(_toolbar, true)
	add_child(_toolbar)

	var hb := HBoxContainer.new()
	hb.anchor_right = 1.0
	hb.anchor_bottom = 1.0
	hb.offset_left = 14
	hb.offset_right = -14
	hb.offset_top = 8
	hb.offset_bottom = -8
	hb.add_theme_constant_override("separation", 10)
	_toolbar.add_child(hb)

	_title_label = Label.new()
	_title_label.text = "CONSTRUCT  ·  MAP EDITOR"
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", COLOR_GOLD)
	hb.add_child(_title_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)

	_add_tool_button(hb, "New", func() -> void: new_pressed.emit())
	_add_tool_button(hb, "Open", _show_open_dialog)
	_add_tool_button(hb, "Save", func() -> void: save_pressed.emit())
	_add_tool_button(hb, "Playtest", func() -> void: playtest_pressed.emit())
	_add_tool_button(hb, "Back", func() -> void: back_pressed.emit())


func _add_tool_button(parent: Container, label: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	_style_button(btn)
	btn.pressed.connect(cb)
	parent.add_child(btn)
	return btn


# --- Palette (left) ---


func _build_palette() -> void:
	_palette = Panel.new()
	_palette.name = "Palette"
	_palette.anchor_top = 0.0
	_palette.anchor_bottom = 1.0
	_palette.offset_top = 60
	_palette.offset_left = 8
	_palette.offset_right = 240
	_palette.offset_bottom = -52
	_style_panel(_palette)
	add_child(_palette)

	var sc := ScrollContainer.new()
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.offset_left = 8
	sc.offset_right = -8
	sc.offset_top = 8
	sc.offset_bottom = -8
	_palette.add_child(sc)

	_palette_box = VBoxContainer.new()
	_palette_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_palette_box.add_theme_constant_override("separation", 6)
	sc.add_child(_palette_box)

	_palette_section("PLACE FOR TEAM")
	var team_hb := HBoxContainer.new()
	team_hb.add_theme_constant_override("separation", 4)
	_palette_box.add_child(team_hb)
	var t1_btn := Button.new()
	t1_btn.text = "Team 1"
	t1_btn.toggle_mode = true
	t1_btn.button_pressed = true
	_style_button(t1_btn)
	team_hb.add_child(t1_btn)
	var t2_btn := Button.new()
	t2_btn.text = "Team 2"
	t2_btn.toggle_mode = true
	_style_button(t2_btn)
	team_hb.add_child(t2_btn)
	t1_btn.pressed.connect(func() -> void:
		_active_building_team = 1
		t2_btn.button_pressed = false
	)
	t2_btn.pressed.connect(func() -> void:
		_active_building_team = 2
		t1_btn.button_pressed = false
	)

	_palette_section("BUILDINGS")
	for bid in [&"keep", &"farm", &"mine", &"barracks", &"archery", &"stable", &"tower"]:
		_palette_button_dynamic_team(&"building", bid, FactionDB.building(bid).get("display_name", String(bid)))

	_palette_section("UNITS")
	for fid in FactionCatalogScript.faction_ids():
		var faction: Dictionary = FactionDB.faction(fid)
		for uid in faction.get("core_unit_ids", []):
			var udata: Dictionary = FactionDB.unit(uid)
			if udata.is_empty():
				continue
			_palette_button_dynamic_team(&"unit", uid, "%s · %s" % [String(faction.short_name), String(udata.display_name)])

	_palette_section("PROPS")
	for prop_id in MapDataScript.PROP_IDS:
		var prop_name: StringName = StringName(String(prop_id))
		_palette_button(&"prop", prop_name, 0, _prop_display_name(prop_name))

	_palette_section("OBJECTIVES")
	for objective_kind in MapDataScript.OBJECTIVE_KINDS:
		var objective_name: StringName = StringName(String(objective_kind))
		_palette_button(&"objective", objective_name, 0, _objective_display_name(objective_name))


func _prop_display_name(prop_id: StringName) -> String:
	return String(PROP_DISPLAY_NAMES.get(prop_id, String(prop_id).capitalize()))


func _objective_display_name(objective_kind: StringName) -> String:
	return String(OBJECTIVE_DISPLAY_NAMES.get(objective_kind, String(objective_kind).capitalize()))


func _palette_section(title: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", COLOR_GOLD)
	_palette_box.add_child(lbl)


func _palette_button(kind: StringName, id: StringName, team: int, label: String) -> void:
	var btn := Button.new()
	btn.text = label
	btn.tooltip_text = label if team <= 0 else "%s — team %d" % [label, team]
	_style_button(btn)
	btn.pressed.connect(func() -> void: palette_item_selected.emit(kind, id, team))
	_palette_box.add_child(btn)


func _palette_button_dynamic_team(kind: StringName, id: StringName, label: String) -> void:
	# Buildings/units pick team from the active toggle at click time so the
	# user can switch sides without rebuilding the palette.
	var btn := Button.new()
	btn.text = label
	btn.tooltip_text = "%s — uses active team toggle" % label
	_style_button(btn)
	btn.pressed.connect(func() -> void: palette_item_selected.emit(kind, id, _active_building_team))
	_palette_box.add_child(btn)


# --- Inspector (right) ---


func _build_inspector() -> void:
	_inspector = Panel.new()
	_inspector.name = "Inspector"
	_inspector.anchor_left = 1.0
	_inspector.anchor_right = 1.0
	_inspector.anchor_bottom = 1.0
	_inspector.offset_left = -260
	_inspector.offset_right = -8
	_inspector.offset_top = 60
	_inspector.offset_bottom = -52
	_style_panel(_inspector)
	add_child(_inspector)

	var sc := ScrollContainer.new()
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.offset_left = 8
	sc.offset_right = -8
	sc.offset_top = 8
	sc.offset_bottom = -8
	_inspector.add_child(sc)

	_inspector_box = VBoxContainer.new()
	_inspector_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_box.add_theme_constant_override("separation", 6)
	sc.add_child(_inspector_box)


func _refresh_inspector() -> void:
	if _inspector_box == null:
		return
	for c in _inspector_box.get_children():
		c.queue_free()
	if _last_state == null:
		return
	var sel: Dictionary = _last_state.get_selected_object()
	if sel.is_empty():
		_inspector_label("INSPECTOR", true)
		_inspector_label("(no selection)", false)
		_inspector_label("Click a placed object to edit it.", false, true)
		return
	_inspector_label("SELECTED", true)
	_inspector_label("type: %s" % String(sel.get("type", "")))
	_inspector_label("id: %s" % String(sel.get("id", "")))
	if sel.has("team"):
		_inspector_label("team: %d" % int(sel.team))
	if String(sel.get("type", "")) == "objective":
		_inspector_label("kind: %s" % String(sel.get("kind", "")))
		_inspector_label("owner: team %d" % int(sel.get("owner_team", 0)))
		_inspector_label("capture: %.1fs @ %.1fm" % [
			float(sel.get("capture_time", 0.0)),
			float(sel.get("capture_radius", 0.0)),
		])
	var pos: Array = sel.get("pos", [0, 0, 0])
	_inspector_label("x: %.1f  z: %.1f" % [float(pos[0]), float(pos[2])])
	_inspector_label("rot: %.0f°" % float(sel.get("rot_y", 0.0)))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	_inspector_box.add_child(hb)
	var rotate_btn := Button.new()
	rotate_btn.text = "Rotate 90°"
	_style_button(rotate_btn)
	rotate_btn.pressed.connect(func() -> void: rotate_pressed.emit(90.0))
	hb.add_child(rotate_btn)
	var dup_btn := Button.new()
	dup_btn.text = "Duplicate"
	_style_button(dup_btn)
	dup_btn.pressed.connect(func() -> void: duplicate_pressed.emit())
	hb.add_child(dup_btn)
	var del_btn := Button.new()
	del_btn.text = "Delete"
	_style_button(del_btn)
	del_btn.pressed.connect(func() -> void: delete_pressed.emit())
	hb.add_child(del_btn)


func _inspector_label(text: String, header: bool = false, dim: bool = false) -> void:
	var lbl := Label.new()
	lbl.text = text
	if header:
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", COLOR_GOLD)
	elif dim:
		lbl.add_theme_color_override("font_color", COLOR_MUTED)
	else:
		lbl.add_theme_color_override("font_color", COLOR_TEXT)
	_inspector_box.add_child(lbl)


# --- Status bar (bottom) ---


func _build_status() -> void:
	_status = Panel.new()
	_status.name = "StatusBar"
	_status.anchor_top = 1.0
	_status.anchor_right = 1.0
	_status.anchor_bottom = 1.0
	_status.offset_top = -44
	_status.offset_bottom = -8
	_status.offset_left = 8
	_status.offset_right = -8
	_style_panel(_status, true)
	add_child(_status)

	_status_label = Label.new()
	_status_label.anchor_right = 1.0
	_status_label.anchor_bottom = 1.0
	_status_label.offset_left = 12
	_status_label.offset_right = -12
	_status_label.offset_top = 6
	_status_label.offset_bottom = -6
	_status_label.add_theme_color_override("font_color", COLOR_TEXT)
	_status_label.text = "Ready."
	_status.add_child(_status_label)


func set_validation(result: Dictionary) -> void:
	if _status_label == null:
		return
	if result.get("ok", false):
		_status_label.add_theme_color_override("font_color", COLOR_GREEN)
		_status_label.text = "Map valid."
	else:
		_status_label.add_theme_color_override("font_color", COLOR_RED)
		var errs: Array = result.get("errors", [])
		_status_label.text = "Invalid: %s%s" % [String(errs[0]) if errs.size() > 0 else "unknown", "  (+%d more)" % (errs.size() - 1) if errs.size() > 1 else ""]


func set_status(text: String, color: Color = COLOR_TEXT) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)


func _on_dirty_changed(_dirty: bool) -> void:
	_refresh_title()


func _refresh_title() -> void:
	if _title_label == null or _last_state == null:
		return
	var name_str: String = String(_last_state.map.get("display_name", "Untitled"))
	var id_str: String = String(_last_state.map.get("id", ""))
	var dirty_mark: String = "*" if _last_state.dirty else ""
	_title_label.text = "CONSTRUCT  ·  %s%s  [%s]" % [name_str, dirty_mark, id_str]


# --- Open dialog ---


func _show_open_dialog() -> void:
	# Toggle a tiny modal listing user maps. Built-in maps stay available too.
	if _open_list != null and is_instance_valid(_open_list):
		_open_list.queue_free()
		_open_list = null
		return
	_open_list = ItemList.new()
	_open_list.anchor_left = 0.5
	_open_list.anchor_top = 0.5
	_open_list.anchor_right = 0.5
	_open_list.anchor_bottom = 0.5
	_open_list.offset_left = -200
	_open_list.offset_right = 200
	_open_list.offset_top = -160
	_open_list.offset_bottom = 160
	add_child(_open_list)

	var MapRegistryScript: GDScript = load("res://scripts/maps/map_registry.gd")
	var entries: Array = []
	entries.append_array(MapRegistryScript.list_builtin_maps())
	entries.append_array(MapRegistryScript.list_user_maps())
	for entry in entries:
		_open_list.add_item("%s  (%s)" % [String(entry.get("display_name", entry.id)), String(entry.source)])
		_open_list.set_item_metadata(_open_list.item_count - 1, entry)
	if _open_list.item_count == 0:
		_open_list.add_item("(no maps found)")
		_open_list.set_item_disabled(0, true)
	_open_list.item_activated.connect(func(index: int) -> void:
		var meta = _open_list.get_item_metadata(index)
		if meta == null:
			return
		open_pressed.emit(String(meta.path))
		if _open_list != null and is_instance_valid(_open_list):
			_open_list.queue_free()
			_open_list = null
	)


# --- Style ---


func _style_panel(panel: Panel, strong: bool = false) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_BG_STRONG if strong else COLOR_BG
	sb.border_color = COLOR_BORDER
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)


func _style_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_color_override("font_color", COLOR_TEXT)
	btn.add_theme_color_override("font_hover_color", COLOR_GOLD)
	btn.custom_minimum_size = Vector2(0, 30)
