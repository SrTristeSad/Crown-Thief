extends Node3D
## MapEditor (root)
##
## Owns the editor state, world preview, controller, camera, and UI layer.
## Loads the requested map from MapSession or creates an empty one. Handles
## save/open/playtest/back through the UI signals.

signal discard_dialog_answered(confirmed: bool)

const DEFAULT_NEW_SIZE := Vector2(140, 140)
const DEFAULT_NEW_ID := "untitled_map"
const DEFAULT_NEW_NAME := "Untitled Map"

var _state: MapEditorState
var _ui: MapEditorUI
var _controller: Node
var _camera_rig: Node3D
var _camera: Camera3D
var _world_root: Node3D


func _ready() -> void:
	_state = MapEditorState.new()
	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_load_initial_map()
	_build_environment_for_state()
	_build_camera_rig()
	_build_ui()
	_build_controller()


func _load_initial_map() -> void:
	# Prefer playtest dict (return path), then user map id, then explicit
	# path, then a fresh empty one.
	var MapRegistryScript: GDScript = load("res://scripts/maps/map_registry.gd")
	if MapSession.playtest_map.size() > 0:
		_state.load_map(MapSession.playtest_map)
		return
	if MapSession.selected_user_map_id != "":
		var r: Dictionary = MapRegistryScript.load_user_map(MapSession.selected_user_map_id)
		if r.ok:
			_state.load_map(r.map)
			return
	if MapSession.selected_map_path != "":
		var r2: Dictionary = MapRegistryScript.load_map_path(MapSession.selected_map_path)
		if r2.ok:
			_state.load_map(r2.map)
			return
	_state.new_map(DEFAULT_NEW_ID, DEFAULT_NEW_NAME, DEFAULT_NEW_SIZE)


func _build_environment_for_state() -> void:
	# Wipe and rebuild terrain whenever map size changes (rare).
	for child in _world_root.get_children():
		child.queue_free()
	var MapWorldBuilderScript: GDScript = load("res://scripts/maps/map_world_builder.gd")
	MapWorldBuilderScript.build_editor_preview_world(_world_root, _state.map)


func _build_camera_rig() -> void:
	var Camera := load("res://scripts/camera/rts_camera.gd")
	_camera_rig = Camera.new()
	_camera_rig.name = "EditorCamera"
	var MapWorldBuilderScript: GDScript = load("res://scripts/maps/map_world_builder.gd")
	var bounds: Dictionary = MapWorldBuilderScript.map_bounds(_state.map)
	_camera_rig.bounds_min = bounds.min
	_camera_rig.bounds_max = bounds.max
	add_child(_camera_rig)
	if _camera_rig.has_method("get_camera"):
		_camera = _camera_rig.get_camera()
	# Aim at map center.
	_camera_rig.global_position = Vector3(0, 0, 0)


func _build_ui() -> void:
	_ui = MapEditorUI.new()
	_ui.name = "EditorUI"
	add_child(_ui)
	_ui.setup(_state)
	_ui.new_pressed.connect(_on_new)
	_ui.open_pressed.connect(_on_open)
	_ui.save_pressed.connect(_on_save)
	_ui.playtest_pressed.connect(_on_playtest)
	_ui.back_pressed.connect(_on_back)
	_ui.palette_item_selected.connect(_on_palette_selected)
	_ui.delete_pressed.connect(func() -> void: _state.delete_selected())
	_ui.duplicate_pressed.connect(func() -> void: _state.duplicate_selected())
	_ui.rotate_pressed.connect(_on_rotate_delta)
	_state.changed.connect(_on_state_changed)
	_state.dirty_changed.connect(func(_d: bool) -> void: _refresh_validation())
	_refresh_validation()


func _build_controller() -> void:
	var ControllerScript: GDScript = load("res://scripts/editor/map_editor_controller.gd")
	_controller = ControllerScript.new()
	_controller.name = "EditorController"
	_controller.camera_path = _camera_rig.get_path() if _camera_rig != null else NodePath()
	add_child(_controller)
	var size_arr: Array = _state.map.get("size", [140.0, 140.0])
	_controller.setup(_camera, _state, _world_root, Vector2(float(size_arr[0]), float(size_arr[1])))


# --- Signal handlers ---


func _on_new() -> void:
	if _state.dirty:
		var discard: bool = await _confirm_discard()
		if not discard:
			return
	_state.new_map(DEFAULT_NEW_ID, DEFAULT_NEW_NAME, DEFAULT_NEW_SIZE)
	_build_environment_for_state()
	if _controller != null and _controller.has_method("setup"):
		_controller.setup(_camera, _state, _world_root, DEFAULT_NEW_SIZE)
	_refresh_validation()


func _on_open(map_path: String) -> void:
	if _state.dirty:
		var discard: bool = await _confirm_discard()
		if not discard:
			return
	var MapRegistryScript: GDScript = load("res://scripts/maps/map_registry.gd")
	var r: Dictionary = MapRegistryScript.load_map_path(map_path)
	if not r.ok:
		_ui.set_status("Open failed: %s" % str(r.errors), MapEditorUI.COLOR_RED)
		return
	_state.load_map(r.map)
	_build_environment_for_state()
	var size_arr: Array = _state.map.get("size", [140.0, 140.0])
	if _controller != null and _controller.has_method("setup"):
		_controller.setup(_camera, _state, _world_root, Vector2(float(size_arr[0]), float(size_arr[1])))
	_refresh_validation()


func save_current_map() -> Dictionary:
	var MapRegistryScript: GDScript = load("res://scripts/maps/map_registry.gd")
	var exported: Dictionary = _state.export_map()
	var validation: Dictionary = MapData.validate(exported)
	if not validation.ok:
		_ui.set_validation(validation)
		return {"ok": false, "errors": validation.errors}
	var r: Dictionary = MapRegistryScript.save_user_map(exported)
	if r.ok:
		_state.dirty = false
		_state.dirty_changed.emit(false)
		_ui.set_status("Saved to %s" % r.path, MapEditorUI.COLOR_GREEN)
	else:
		_ui.set_status("Save failed: %s" % str(r.errors), MapEditorUI.COLOR_RED)
	return r


func _on_save() -> void:
	save_current_map()


func _on_playtest() -> void:
	var exported: Dictionary = _state.export_map()
	var validation: Dictionary = MapData.validate(exported)
	if not validation.ok:
		_ui.set_validation(validation)
		return
	MapSession.set_playtest_map(exported)
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _on_back() -> void:
	if _state.dirty:
		var discard: bool = await _confirm_discard()
		if not discard:
			return
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_palette_selected(kind: StringName, id: StringName, team: int) -> void:
	if _controller != null and _controller.has_method("set_palette_item"):
		_controller.set_palette_item(kind, id, team)


func _on_rotate_delta(delta_deg: float) -> void:
	var obj: Dictionary = _state.get_selected_object()
	if obj.is_empty():
		return
	var cur: float = float(obj.get("rot_y", 0.0))
	_state.rotate_selected(fmod(cur + delta_deg, 360.0))


func _on_state_changed() -> void:
	_refresh_validation()


func _refresh_validation() -> void:
	if _ui == null:
		return
	_ui.set_validation(_state.validate())


func _confirm_discard() -> bool:
	if _ui == null:
		return true
	_show_discard_modal()
	return await discard_dialog_answered


func _show_discard_modal() -> void:
	var existing: Node = _ui.get_node_or_null("DiscardChangesModal")
	if existing != null:
		existing.queue_free()

	var overlay := Control.new()
	overlay.name = "DiscardChangesModal"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.58)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(420, 0)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -210
	panel.offset_right = 210
	panel.offset_top = -86
	panel.offset_bottom = 86
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = MapEditorUI.COLOR_BG_STRONG
	panel_style.border_color = MapEditorUI.COLOR_GOLD
	panel_style.border_width_left = 1
	panel_style.border_width_right = 1
	panel_style.border_width_top = 1
	panel_style.border_width_bottom = 1
	panel_style.content_margin_left = 20
	panel_style.content_margin_right = 20
	panel_style.content_margin_top = 18
	panel_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", panel_style)
	overlay.add_child(panel)

	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 20
	body.offset_right = -20
	body.offset_top = 18
	body.offset_bottom = -18
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)

	var title := Label.new()
	title.text = "Discard unsaved map?"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", MapEditorUI.COLOR_TEXT)
	body.add_child(title)

	var message := Label.new()
	message.text = "Your current map changes have not been saved."
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", 13)
	message.add_theme_color_override("font_color", MapEditorUI.COLOR_MUTED)
	body.add_child(message)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	body.add_child(buttons)

	var keep := Button.new()
	keep.text = "Keep Editing"
	_style_modal_button(keep, false)
	keep.pressed.connect(func() -> void: _answer_discard_modal(overlay, false))
	buttons.add_child(keep)

	var discard := Button.new()
	discard.text = "Discard Changes"
	_style_modal_button(discard, true)
	discard.pressed.connect(func() -> void: _answer_discard_modal(overlay, true))
	buttons.add_child(discard)

	keep.grab_focus()


func _style_modal_button(button: Button, destructive: bool) -> void:
	button.custom_minimum_size = Vector2(132, 34)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", MapEditorUI.COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = MapEditorUI.COLOR_RED if destructive else MapEditorUI.COLOR_BG
	style.border_color = MapEditorUI.COLOR_RED if destructive else MapEditorUI.COLOR_BORDER
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style.duplicate())
	button.add_theme_stylebox_override("pressed", style.duplicate())


func _answer_discard_modal(overlay: Control, confirmed: bool) -> void:
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	discard_dialog_answered.emit(confirmed)


# --- Public API used by probes / scripted tests ---


func new_map(id: String, display_name: String, size: Vector2) -> void:
	_state.new_map(id, display_name, size)


func load_map(map: Dictionary) -> void:
	_state.load_map(map)


func playtest_current_map() -> void:
	_on_playtest()
