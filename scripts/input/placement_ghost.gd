extends Node3D
## PlacementGhost
##
## Lives under the game scene. While inactive, invisible.
## When activated with `begin(building_id)`, follows the mouse cursor along
## the ground and paints a translucent preview box. Left-click confirms,
## right-click / Esc cancels (handled in CommandController).

signal placed(building_id: StringName, world_pos: Vector3)
signal cancelled

const CrownBarrierScript = preload("res://scripts/maps/crown_barriers.gd")

@export var camera_path: NodePath

var _camera: Camera3D = null
var _active: bool = false
var _building_id: StringName = &""
var _data: Dictionary = {}
var _ghost_root: Node3D
var _ghost_mesh: MeshInstance3D
var _ghost_pole: MeshInstance3D
var _ghost_ring: MeshInstance3D
var _build_zone: MeshInstance3D  # Translucent disc on the ground showing where you may build.
var _ghost_height: float = 3.0
var _valid: bool = true

const BUILD_RADIUS_FROM_KEEP := 60.0
const SAHANAR_BUILD_RADIUS_MULT := 1.5
const REGROWN_TREE_MIN_SPACING := 2.25


func _ready() -> void:
	if camera_path != NodePath(""):
		var rig := get_node_or_null(camera_path)
		if rig != null and rig.has_method("get_camera"):
			_camera = rig.get_camera()
	_ghost_root = Node3D.new()
	_ghost_root.visible = false
	add_child(_ghost_root)

	_ghost_mesh = MeshInstance3D.new()
	_ghost_root.add_child(_ghost_mesh)

	# Tall pole so the ghost is visible even when the camera is far away.
	_ghost_pole = MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.15
	pole_mesh.bottom_radius = 0.15
	pole_mesh.height = 30.0
	_ghost_pole.mesh = pole_mesh
	_ghost_pole.position.y = 15.0
	_ghost_root.add_child(_ghost_pole)

	# Ground ring for clarity.
	_ghost_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.6
	ring_mesh.outer_radius = 2.0
	_ghost_ring.mesh = ring_mesh
	_ghost_ring.position.y = 0.05
	_ghost_root.add_child(_ghost_ring)


func is_active() -> bool:
	return _active


func begin(p_building_id: StringName) -> void:
	_building_id = p_building_id
	_data = FactionDB.building(_building_id)
	if _data.is_empty():
		print("[placement] begin: no data for ", p_building_id)
		return
	# Affordability check is done by HUD before calling begin(); we only
	# preview here. Lock placement to within build radius of human keep.
	_active = true
	_build_ghost_mesh()
	_show_build_zone(true)
	_ghost_root.visible = true
	print("[placement] begin: building=", p_building_id, " radius=", _effective_build_radius(), " camera=", _camera != null)


func cancel() -> void:
	if not _active:
		return
	_active = false
	_ghost_root.visible = false
	_show_build_zone(false)
	_data = {}
	_building_id = &""
	cancelled.emit()


func _show_build_zone(visible_flag: bool) -> void:
	if not visible_flag:
		if _build_zone != null:
			_build_zone.visible = false
		return
	var keeps := get_tree().get_nodes_in_group("keep_team_%d" % GameState.human_team)
	if keeps.is_empty():
		return
	var keep: Node3D = keeps[0]
	if _build_zone == null:
		_build_zone = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		var zone_radius: float = _effective_build_radius()
		disc.top_radius = zone_radius
		disc.bottom_radius = zone_radius
		disc.height = 0.05
		_build_zone.mesh = disc
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.85, 1.0, 0.18)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_build_zone.material_override = mat
		add_child(_build_zone)
	else:
		var disc_mesh := _build_zone.mesh as CylinderMesh
		if disc_mesh != null:
			var updated_radius: float = _effective_build_radius()
			disc_mesh.top_radius = updated_radius
			disc_mesh.bottom_radius = updated_radius
	_build_zone.global_position = Vector3(keep.global_position.x, 0.03, keep.global_position.z)
	_build_zone.visible = true


func _build_ghost_mesh() -> void:
	var box := BoxMesh.new()
	var fp: Vector2 = _data.footprint
	var height := 3.0
	if _data.kind == FactionDB.KIND_PRODUCER:
		height = 4.0
	elif _data.kind == FactionDB.KIND_PROP:
		height = 3.6
	if CrownBarrierScript.is_barrier(_building_id):
		height = 4.6 if CrownBarrierScript.is_gate(_building_id) else 2.65
		box.size = Vector3(fp.x, height, fp.y)
	else:
		box.size = Vector3(fp.x * 0.85, height, fp.y * 0.85)
	_ghost_height = height
	_ghost_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 1.0, 0.4, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_mesh.material_override = mat
	_ghost_mesh.position.y = height * 0.5

	# Pole and ring share a brighter unshaded material so they read at any zoom.
	var beacon := StandardMaterial3D.new()
	beacon.albedo_color = Color(0.4, 1.0, 0.4, 0.95)
	beacon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_pole.material_override = beacon
	_ghost_ring.material_override = beacon


func _process(_delta: float) -> void:
	if not _active or _camera == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var mp := vp.get_mouse_position()
	var hit := _raycast_ground(mp)
	if hit.size() == 0:
		_ghost_root.visible = false
		return
	_ghost_root.visible = true
	var pos: Vector3 = hit.position
	pos.y = 0.0
	if CrownBarrierScript.is_barrier(_building_id):
		pos = CrownBarrierScript.snap_position(pos)
	_ghost_root.global_position = pos
	_valid = _is_valid_placement(pos)
	var color := Color(0.4, 1.0, 0.4, 0.55) if _valid else Color(1.0, 0.3, 0.3, 0.6)
	var beacon_color := Color(0.4, 1.0, 0.4, 0.95) if _valid else Color(1.0, 0.3, 0.3, 0.95)
	var mat: StandardMaterial3D = _ghost_mesh.material_override
	if mat != null:
		mat.albedo_color = color
	var pmat: StandardMaterial3D = _ghost_pole.material_override
	if pmat != null:
		pmat.albedo_color = beacon_color
	var rmat: StandardMaterial3D = _ghost_ring.material_override
	if rmat != null:
		rmat.albedo_color = beacon_color


func try_place_at(screen_pos: Vector2) -> void:
	if not _active:
		print("[placement] try_place_at: not active")
		return
	var hit := _raycast_ground(screen_pos)
	if hit.size() == 0:
		print("[placement] try_place_at: ground raycast missed at ", screen_pos)
		GameState.notify_placement_denied(GameState.human_team, _building_id, "invalid placement")
		return
	var world_pos: Vector3 = hit.position
	world_pos.y = 0.0
	if CrownBarrierScript.is_barrier(_building_id):
		world_pos = CrownBarrierScript.snap_position(world_pos)
	var keeps := get_tree().get_nodes_in_group("keep_team_%d" % GameState.human_team)
	var dist := -1.0
	if not keeps.is_empty():
		var keep: Node3D = keeps[0]
		dist = world_pos.distance_to(keep.global_position)
	print("[placement] try_place_at: world=", world_pos, " keep_dist=", dist, " radius=", _effective_build_radius(), " valid=", _is_valid_placement(world_pos))
	if not _is_valid_placement(world_pos):
		GameState.notify_placement_denied(GameState.human_team, _building_id, "invalid placement")
		return
	var builder: Unit = _find_selected_builder()
	if builder == null:
		print("[placement] try_place_at: no builder selected — cancelling")
		GameState.notify_placement_denied(GameState.human_team, _building_id, "no builder selected")
		cancel()
		return
	if not GameState.can_afford(GameState.human_team, int(_data.cost)):
		print("[placement] try_place_at: cannot afford ", _data.cost)
		GameState.notify_placement_denied(GameState.human_team, _building_id, "not enough gold")
		cancel()
		return
	var result: Dictionary = CommandBus.submit_local_command(&"build_structure", GameState.human_team, [builder], null, world_pos, {"building_id": _building_id})
	if not bool(result.get("ok", false)):
		print("[placement] try_place_at: command rejected ", result)
		GameState.notify_placement_denied(GameState.human_team, _building_id, "command rejected")
		cancel()
		return
	print("[placement] DISPATCHED builder=", builder.unit_id, " bid=", _building_id, " at ", world_pos)
	placed.emit(_building_id, world_pos)
	_active = false
	_ghost_root.visible = false
	_show_build_zone(false)
	_data = {}
	_building_id = &""


func _find_selected_builder() -> Unit:
	# Prefer an idle (non-building) builder so back-to-back placements split
	# work across multiple builders instead of queuing on the first one.
	var fallback: Unit = null
	for u in Selection.units:
		if not is_instance_valid(u):
			continue
		if not (u is Unit):
			continue
		var unit_node: Unit = u
		if unit_node.team != GameState.human_team:
			continue
		if not (unit_node.has_method("can_build") and unit_node.can_build()):
			continue
		if _building_id != &"" and unit_node.has_method("can_build_structure") and not unit_node.can_build_structure(_building_id):
			continue
		if unit_node.state != Unit.STATE_BUILD:
			return unit_node
		if fallback == null:
			fallback = unit_node
	return fallback


func _is_valid_placement(world_pos: Vector3) -> bool:
	# Must be within build radius of human keep
	var keeps := get_tree().get_nodes_in_group("keep_team_%d" % GameState.human_team)
	if keeps.is_empty():
		return false
	var keep: Node3D = keeps[0]
	if world_pos.distance_to(keep.global_position) > _effective_build_radius():
		return false
	# No overlap with other buildings
	var fp: Vector2 = _data.footprint
	if CrownBarrierScript.is_barrier(_building_id):
		return CrownBarrierScript.can_place(get_tree(), world_pos, fp)
	var half := Vector2(fp.x * 0.5, fp.y * 0.5)
	for b in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(b):
			continue
		var other_fp: Vector2 = b.get_footprint() if b.has_method("get_footprint") else Vector2(2, 2)
		var other_half := Vector2(other_fp.x * 0.5, other_fp.y * 0.5)
		var dx: float = abs(world_pos.x - b.global_position.x)
		var dz: float = abs(world_pos.z - b.global_position.z)
		if dx < (half.x + other_half.x) and dz < (half.y + other_half.y):
			return false
	if _building_id == Unit.VERDANT_TREE_ID:
		for tree in get_tree().get_nodes_in_group("trees"):
			if not is_instance_valid(tree):
				continue
			var tree_node := tree as Node3D
			if tree_node == null:
				continue
			var tree_pos: Vector3 = tree_node.global_position
			tree_pos.y = world_pos.y
			if world_pos.distance_to(tree_pos) < REGROWN_TREE_MIN_SPACING:
				return false
	return true


func _effective_build_radius() -> float:
	var builder: Unit = _find_selected_builder()
	if builder != null and builder.get_unit_id() == &"wayfarer" and builder.get_faction_id() == &"sahanar":
		return BUILD_RADIUS_FROM_KEEP * SAHANAR_BUILD_RADIUS_MULT
	return BUILD_RADIUS_FROM_KEEP


func _raycast_ground(screen_pos: Vector2) -> Dictionary:
	if _camera == null:
		return {}
	var space := _camera.get_world_3d().direct_space_state
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * 1000.0
	var params := PhysicsRayQueryParameters3D.create(from, to, 0b1)
	params.collide_with_areas = false
	params.collide_with_bodies = true
	return space.intersect_ray(params)
