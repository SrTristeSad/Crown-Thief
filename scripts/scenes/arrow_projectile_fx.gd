extends RefCounted
class_name ArrowProjectileFx
## Cosmetic ranged-attack tracer: a small arrow that arcs from the
## shooter's bow height to the (already-resolved) hit position, then
## spawns the impact spark on arrival and returns to a scene-owned pool.
##
## PRESENTATION ONLY — damage is applied instantly by the simulation in
## Unit._perform_attack; this never touches gameplay state, so lockstep
## determinism is unaffected by its tweens.

const HitFxScript: Script = preload("res://scripts/scenes/hit_fx.gd")
const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const Pool = preload("res://scripts/scenes/crown_fx_pool.gd")

const FLIGHT_SPEED := 26.0          # m/s — fast enough to read as an arrow
const MIN_FLIGHT_TIME := 0.10
const MAX_FLIGHT_TIME := 0.55
const ARC_HEIGHT_PER_METER := 0.06  # subtle lob, not a mortar
const SHAFT_COLOR := Color(0.62, 0.48, 0.30)   # ashwood
const HEAD_COLOR := Color(0.78, 0.80, 0.78)    # steel
const FLETCH_ALPHA := 0.9
const MATERIAL_CACHE_LIMIT := 32
static var _shaft_mesh: BoxMesh
static var _head_mesh: BoxMesh
static var _fletch_mesh: BoxMesh
static var _materials: Dictionary = {}


static func spawn(parent: Node, from: Vector3, to: Vector3, fletch_color: Color) -> void:
	if not from.is_finite() or not to.is_finite():
		return
	var distance: float = from.distance_to(to)
	# If a tracer is too distant or its pool is full, retain a simple
	# impact cue when the destination itself is visible and affordable.
	if distance < 0.5 or not Budget.can_spawn(parent, (from + to) * 0.5, &"arrow"):
		HitFxScript.spawn(parent, to)
		return

	var arrow: Node3D = Pool.acquire(parent, &"arrow", _make_arrow)
	arrow.global_position = from
	var fc: Color = fletch_color
	fc.a = FLETCH_ALPHA
	var fletch := arrow.get_node("Fletch") as MeshInstance3D
	fletch.material_override = _flat_material(fc)

	var flight_time: float = clampf(distance / FLIGHT_SPEED, MIN_FLIGHT_TIME, MAX_FLIGHT_TIME)
	var arc_peak: float = distance * ARC_HEIGHT_PER_METER

	var tween := arrow.create_tween()
	tween.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(arrow):
				return
			var pos: Vector3 = from.lerp(to, t)
			pos.y += sin(t * PI) * arc_peak
			# Aim along the flight direction (sampled slightly ahead).
			var ahead: float = minf(1.0, t + 0.05)
			var next: Vector3 = from.lerp(to, ahead)
			next.y += sin(ahead * PI) * arc_peak
			arrow.global_position = pos
			if next.distance_to(pos) > 0.001:
				arrow.look_at(next, Vector3.UP, true)
	, 0.0, 1.0, flight_time)
	tween.tween_callback(func() -> void:
		if is_instance_valid(parent):
			HitFxScript.spawn(parent, to)
		if is_instance_valid(arrow):
			Pool.release(arrow, &"arrow")
	)


static func _make_arrow() -> Node3D:
	var arrow := Node3D.new()
	arrow.name = "ArrowFx"
	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	shaft.mesh = _shared_part_mesh(&"shaft")
	shaft.material_override = _flat_material(SHAFT_COLOR)
	arrow.add_child(shaft)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = _shared_part_mesh(&"head")
	head.position = Vector3(0, 0, 0.36)
	head.material_override = _flat_material(HEAD_COLOR)
	arrow.add_child(head)
	var fletch := MeshInstance3D.new()
	fletch.name = "Fletch"
	fletch.mesh = _shared_part_mesh(&"fletch")
	fletch.position = Vector3(0, 0, -0.26)
	arrow.add_child(fletch)
	return arrow


# Geometry and colour are immutable for a tracer's entire flight.
# Keep its transform, tween and impact callback independent.
static func _shared_part_mesh(kind: StringName) -> BoxMesh:
	match kind:
		&"shaft":
			if _shaft_mesh == null:
				_shaft_mesh = BoxMesh.new()
				_shaft_mesh.size = Vector3(0.035, 0.035, 0.62)
			return _shaft_mesh
		&"head":
			if _head_mesh == null:
				_head_mesh = BoxMesh.new()
				_head_mesh.size = Vector3(0.07, 0.07, 0.14)
			return _head_mesh
		&"fletch":
			if _fletch_mesh == null:
				_fletch_mesh = BoxMesh.new()
				_fletch_mesh.size = Vector3(0.12, 0.02, 0.14)
			return _fletch_mesh
	return null


static func _flat_material(color: Color) -> StandardMaterial3D:
	if _materials.has(color):
		return _materials[color]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _materials.size() < MATERIAL_CACHE_LIMIT:
		_materials[color] = mat
	return mat
