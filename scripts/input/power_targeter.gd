extends Node3D
## PowerTargeter
##
## Hero-power targeting indicator. When `begin(unit, power_id)` is called,
## a flat ring follows the cursor on the ground and clicking confirms the
## cast. Right-click or Esc cancels.
##
## Distinct from PlacementGhost (which validates building footprints) — this
## just shows the area-of-effect radius and confirms a single point.
##
## Wired by game_setup.gd. CommandController routes LMB world-clicks here
## while is_active() is true (similar to placement).

signal cast(unit: Object, power_id: StringName, world_pos: Vector3)
signal faction_cast(team: int, power_id: StringName, world_pos: Vector3)
signal cancelled

@export var camera_path: NodePath

var _camera: Camera3D = null
var _ring: MeshInstance3D
var _mat: StandardMaterial3D
var _active: bool = false
var _hero: Object = null
var _team: int = 0
var _power_id: StringName = &""
var _radius: float = 1.0
var _mode: StringName = &"hero"


func _ready() -> void:
	if camera_path != NodePath(""):
		var rig := get_node_or_null(camera_path)
		if rig != null and rig.has_method("get_camera"):
			_camera = rig.get_camera()
	_build_ring()
	visible = false
	set_process(false)
	set_process_input(false)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.0
	_ring.mesh = torus
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(1, 1, 1, 0.8)
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = _mat
	_ring.position.y = 0.08
	add_child(_ring)


func begin(hero: Object, power_id: StringName) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	var pdata: Dictionary = FactionDB.power(power_id)
	if pdata.is_empty():
		return
	_hero = hero
	_team = 0
	_power_id = power_id
	_mode = &"hero"
	_begin_targeting(pdata)
	print("[trace] power_targeter: begin power=", power_id, " radius=", _radius)


func begin_faction_power(team: int, power_id: StringName) -> void:
	var pdata: Dictionary = FactionDB.faction_power(power_id)
	if pdata.is_empty():
		return
	_hero = null
	_team = team
	_power_id = power_id
	_mode = &"faction"
	_begin_targeting(pdata)
	print("[trace] power_targeter: begin faction power=", power_id, " radius=", _radius)


func _begin_targeting(pdata: Dictionary) -> void:
	_radius = max(1.0, float(pdata.get("radius", 1.0)))
	var color: Color = pdata.get("color", Color(0.92, 0.74, 0.30))
	_mat.albedo_color = Color(color.r, color.g, color.b, 0.8)
	var torus := _ring.mesh as TorusMesh
	torus.inner_radius = max(0.1, _radius - 0.2)
	torus.outer_radius = _radius
	_active = true
	visible = true
	set_process(true)
	set_process_input(true)
	if not is_in_group(&"power_targeting"):
		add_to_group(&"power_targeting")


func cancel() -> void:
	if not _active:
		return
	_active = false
	visible = false
	set_process(false)
	set_process_input(false)
	if is_in_group(&"power_targeting"):
		remove_from_group(&"power_targeting")
	cancelled.emit()
	_hero = null
	_team = 0
	_power_id = &""
	_mode = &"hero"


func is_active() -> bool:
	return _active


func _process(_delta: float) -> void:
	if not _active or _camera == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = _raycast_ground(mouse)
	if hit != null:
		var p: Vector3 = hit
		global_position = Vector3(p.x, 0.0, p.z)


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			# Confirm cast at current ring position.
			_confirm()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("cancel_placement"):
			cancel()
			get_viewport().set_input_as_handled()


func _confirm() -> void:
	if _mode == &"hero" and (_hero == null or not is_instance_valid(_hero)):
		cancel()
		return
	var world_pos := global_position
	var hero := _hero
	var team := _team
	var power_id := _power_id
	var mode := _mode
	# Reset state before emitting so listeners can re-trigger if needed.
	_active = false
	visible = false
	set_process(false)
	set_process_input(false)
	if is_in_group(&"power_targeting"):
		remove_from_group(&"power_targeting")
	if mode == &"faction":
		faction_cast.emit(team, power_id, world_pos)
	else:
		cast.emit(hero, power_id, world_pos)
	_hero = null
	_team = 0
	_power_id = &""
	_mode = &"hero"


func _raycast_ground(screen_pos: Vector2) -> Variant:
	if _camera == null:
		return null
	var origin := _camera.project_ray_origin(screen_pos)
	var normal := _camera.project_ray_normal(screen_pos)
	if abs(normal.y) < 0.0001:
		return null
	var t: float = -origin.y / normal.y
	if t < 0.0:
		return null
	return origin + normal * t
