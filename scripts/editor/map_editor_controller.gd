extends Node
## MapEditorController
##
## Owns mouse/keyboard interaction for the editor: ground raycast, palette
## placement preview, click-to-place, click-to-select, drag-move, rotate,
## delete, duplicate. Pure helpers (`snap_world_pos`, `object_from_palette`)
## are testable without a scene.

signal object_clicked(editor_id: int)
signal background_clicked

@export var camera_path: NodePath
@export var grid_size: float = 1.0

var _camera: Camera3D
var _state: MapEditorState
var _world_root: Node3D
var _preview_factory: Object = null
var _preview_nodes: Dictionary = {}  # editor_id -> Node3D
var _placement_preview: Node3D = null
var _palette_kind: StringName = &""
var _palette_id: StringName = &""
var _palette_team: int = 0
var _drag_active: bool = false
var _bounds_size: Vector2 = Vector2(140, 140)


func setup(camera: Camera3D, state: MapEditorState, world_root: Node3D, bounds_size: Vector2) -> void:
	_camera = camera
	_state = state
	_world_root = world_root
	_bounds_size = bounds_size
	var PreviewScript: GDScript = load("res://scripts/editor/map_editor_preview.gd")
	_preview_factory = PreviewScript
	_state.changed.connect(_rebuild_previews)
	_state.selection_changed.connect(_refresh_selection_visual)
	_rebuild_previews()


func set_palette_item(kind: StringName, id: StringName, team: int = 0) -> void:
	_palette_kind = kind
	_palette_id = id
	_palette_team = team
	_clear_placement_preview()
	if _palette_kind != &"":
		var probe: Dictionary = object_from_palette(_palette_kind, _palette_id, _palette_team, Vector3.ZERO)
		_placement_preview = _preview_factory.create_preview(probe)
		_placement_preview.name = "PlacementPreview"
		_world_root.add_child(_placement_preview)


func clear_palette() -> void:
	_palette_kind = &""
	_palette_id = &""
	_palette_team = 0
	_clear_placement_preview()


# --- Pure helpers (testable without a running scene) ---


func snap_world_pos(pos: Vector3) -> Vector3:
	if grid_size <= 0.0:
		return pos
	return Vector3(round(pos.x / grid_size) * grid_size, pos.y, round(pos.z / grid_size) * grid_size)


func object_from_palette(kind: StringName, id: StringName, team: int, pos: Vector3) -> Dictionary:
	match kind:
		&"building":
			return {
				"type": "building",
				"id": String(id),
				"team": team,
				"pos": [pos.x, 0.0, pos.z],
				"rot_y": 0.0,
				"instant": true
			}
		&"unit":
			return {
				"type": "unit",
				"id": String(id),
				"team": team,
				"pos": [pos.x, 0.0, pos.z],
				"rot_y": 0.0
			}
		&"prop":
			return {
				"type": "prop",
				"id": String(id),
				"pos": [pos.x, 0.0, pos.z],
				"rot_y": 0.0,
				"scale": 1.0
			}
		&"objective":
			var obj: Dictionary = {
				"type": "objective",
				"id": String(id),
				"kind": String(id),
				"owner_team": 0,
				"pos": [pos.x, 0.0, pos.z],
				"rot_y": 0.0,
				"capture_radius": 8.0,
				"capture_time": 8.0
			}
			match id:
				&"vision":
					obj["vision_range"] = 24.0
				&"income":
					obj["income_per_tick"] = 10
					obj["income_interval"] = 25.0
				&"morale":
					obj["morale_kind"] = "damage_mult"
					obj["morale_value"] = 1.10
					obj["morale_duration"] = 3.5
					obj["morale_radius"] = 12.0
				&"forward_base":
					obj["vision_range"] = 24.0
					obj["income_per_tick"] = 8
					obj["income_interval"] = 25.0
			return obj
	return {}


# --- Frame loop ---


func _process(_delta: float) -> void:
	if _camera == null:
		return
	if _placement_preview != null:
		var hit: Dictionary = _raycast_ground()
		if hit.size() > 0:
			var snapped: Vector3 = snap_world_pos(hit.position)
			_placement_preview.position = snapped
			# Mark invalid if outside bounds.
			var hx: float = _bounds_size.x * 0.5
			var hz: float = _bounds_size.y * 0.5
			var invalid: bool = abs(snapped.x) > hx or abs(snapped.z) > hz
			_preview_factory.set_invalid_visual(_placement_preview, invalid)


# --- Input ---


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_lmb(event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_drag_active = false
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			# RMB clears the placement palette (mirrors game-side cancel).
			if _palette_kind != &"":
				clear_palette()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag_active:
		_handle_drag(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event)


func _handle_lmb(screen_pos: Vector2) -> void:
	# Placement mode.
	if _palette_kind != &"":
		var hit: Dictionary = _raycast_ground()
		if hit.size() == 0:
			return
		var pos: Vector3 = snap_world_pos(hit.position)
		var hx: float = _bounds_size.x * 0.5
		var hz: float = _bounds_size.y * 0.5
		if abs(pos.x) > hx or abs(pos.z) > hz:
			return
		var obj: Dictionary = object_from_palette(_palette_kind, _palette_id, _palette_team, pos)
		_state.add_object(obj)
		return
	# Selection mode: see if we hit a preview node.
	var picked: int = _pick_preview_at(screen_pos)
	if picked > 0:
		_state.select_object(picked)
		_drag_active = true
		object_clicked.emit(picked)
	else:
		_state.clear_selection()
		background_clicked.emit()


func _handle_drag(screen_pos: Vector2) -> void:
	if _state.selected_object_id < 0:
		return
	var hit: Dictionary = _raycast_ground()
	if hit.size() == 0:
		return
	var snapped: Vector3 = snap_world_pos(hit.position)
	_state.move_selected(snapped)


func _handle_key(event: InputEventKey) -> void:
	if event.keycode == KEY_DELETE or event.keycode == KEY_BACKSPACE:
		_state.delete_selected()
	elif event.keycode == KEY_R:
		var obj: Dictionary = _state.get_selected_object()
		if not obj.is_empty():
			var cur: float = float(obj.get("rot_y", 0.0))
			_state.rotate_selected(fmod(cur + 90.0, 360.0))
	elif event.keycode == KEY_D:
		_state.duplicate_selected()
	elif event.keycode == KEY_ESCAPE:
		if _palette_kind != &"":
			clear_palette()
		else:
			_state.clear_selection()


# --- Preview management ---


func _rebuild_previews() -> void:
	# Remove preview nodes for objects that no longer exist.
	var live_ids: Dictionary = {}
	for obj in _state.objects():
		live_ids[int(obj.get("_editor_id", -1))] = true
	for id in _preview_nodes.keys():
		if not live_ids.has(id):
			var n: Node = _preview_nodes[id]
			if is_instance_valid(n):
				n.queue_free()
			_preview_nodes.erase(id)
	# Add/refresh.
	for obj in _state.objects():
		var id: int = int(obj.get("_editor_id", -1))
		if id < 0:
			continue
		var existing: Node3D = _preview_nodes.get(id, null)
		if existing == null:
			var n: Node3D = _preview_factory.create_preview(obj)
			_world_root.add_child(n)
			_preview_nodes[id] = n
		else:
			existing.position = _v3(obj.get("pos", [0, 0, 0]))
			existing.rotation.y = deg_to_rad(float(obj.get("rot_y", 0.0)))
	_refresh_selection_visual()


func _refresh_selection_visual() -> void:
	for id in _preview_nodes.keys():
		_preview_factory.apply_selection_visual(_preview_nodes[id], id == _state.selected_object_id)


func _pick_preview_at(screen_pos: Vector2) -> int:
	# Pick by closest preview to the ray hit point on the ground. Cheap
	# alternative to per-node colliders for V1.
	var hit: Dictionary = _raycast_ground(screen_pos)
	if hit.size() == 0:
		return -1
	var p: Vector3 = hit.position
	var best_id: int = -1
	var best_d: float = 3.0  # max pick radius in world units
	for id in _preview_nodes.keys():
		var n: Node3D = _preview_nodes[id]
		if not is_instance_valid(n):
			continue
		var d: float = n.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			best_id = id
	return best_id


func _clear_placement_preview() -> void:
	if _placement_preview != null and is_instance_valid(_placement_preview):
		_placement_preview.queue_free()
	_placement_preview = null


func _raycast_ground(screen_pos: Vector2 = Vector2(-1, -1)) -> Dictionary:
	if _camera == null:
		return {}
	var pos: Vector2 = screen_pos
	if pos.x < 0:
		var vp := get_viewport()
		if vp == null:
			return {}
		pos = vp.get_mouse_position()
	var space := _camera.get_world_3d().direct_space_state
	var from := _camera.project_ray_origin(pos)
	var to := from + _camera.project_ray_normal(pos) * 1000.0
	var params := PhysicsRayQueryParameters3D.create(from, to, 0b1)
	params.collide_with_areas = false
	params.collide_with_bodies = true
	return space.intersect_ray(params)


func _v3(arr: Variant) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO
