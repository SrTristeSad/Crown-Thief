extends Node3D
## Batched selected-order visualization. One mesh, no collision or physics.
const Model = preload("res://scripts/ui/crown_order_report.gd")
const INTERVAL := 0.15
const HEIGHT := 0.14
const WIDTH := 0.075
const MAX_DASHES := 24
var _mesh: ImmediateMesh
var _instance: MeshInstance3D
var _material: StandardMaterial3D
var _timer: float = 0.0
var _last_orders: Array[Dictionary] = []
var _mesh_rebuilds: int = 0


func _ready() -> void:
	name = "SelectedOrderIndicators"
	top_level = true
	global_transform = Transform3D.IDENTITY
	_mesh = ImmediateMesh.new()
	_instance = MeshInstance3D.new()
	_instance.name = "OrderMesh"
	_instance.mesh = _mesh
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_instance.material_override = _material
	add_child(_instance)
	Selection.selection_changed.connect(refresh_now)
	Selection.order_indicators_changed.connect(refresh_now)
	refresh_now()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = INTERVAL
		refresh_now()


func refresh_now() -> void:
	if _mesh == null:
		return
	# The report is read-only; compare the exact visual state, not an
	# approximate hash or a movement threshold. Stationary selections
	# keep their existing geometry until a route or marker really changes.
	var next_orders: Array[Dictionary] = []
	if GameState.match_active and Selection.show_order_indicators:
		next_orders = Model.selected_orders(Selection.units, Selection.building, GameState.human_team)
	if next_orders == _last_orders:
		return
	_last_orders = next_orders
	_mesh.clear_surfaces()
	_mesh_rebuilds += 1
	if _last_orders.is_empty():
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var markers: Dictionary = {}
	for order: Dictionary in _last_orders:
		var kind: StringName = order.kind
		var color: Color = Model.COLORS[kind]
		var origin: Vector3 = _ground(order.origin)
		var destination: Vector3 = _ground(order.destination)
		var path: Array[Vector3] = order.path
		var previous: Vector3 = origin
		if path.is_empty():
			# Dashed tethers are intentions, not calculated routes.
			_dashed(origin, destination, color)
		else:
			for waypoint: Vector3 in path:
				var point: Vector3 = _ground(waypoint)
				_segment(previous, point, color, WIDTH)
				previous = point
		var key := "%s:%d:%d" % [kind, roundi(destination.x * 4.0), roundi(destination.z * 4.0)]
		if not markers.has(key):
			markers[key] = true
			_marker(destination, float(order.radius), kind, color)
	_mesh.surface_end()


func _ground(point: Vector3) -> Vector3:
	return Vector3(point.x, HEIGHT, point.z)


func _vertex(point: Vector3, color: Color) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(point)


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_vertex(a, color)
	_vertex(b, color)
	_vertex(c, color)


func _segment(a: Vector3, b: Vector3, color: Color, width: float) -> void:
	var delta: Vector3 = b - a
	delta.y = 0.0
	if delta.length_squared() < 0.0025:
		return
	var side := Vector3(-delta.z, 0, delta.x).normalized() * width * 0.5
	_triangle(a - side, a + side, b + side, color)
	_triangle(a - side, b + side, b - side, color)


func _dashed(a: Vector3, b: Vector3, color: Color) -> void:
	var length: float = a.distance_to(b)
	if length < 0.1:
		return
	var count: int = clampi(ceili(length / 1.15), 1, MAX_DASHES)
	for i: int in range(count):
		var t0: float = float(i) / float(count)
		var t1: float = (float(i) + 0.58) / float(count)
		_segment(a.lerp(b, t0), a.lerp(b, t1), color, WIDTH)


func _marker(point: Vector3, radius: float, kind: StringName, color: Color) -> void:
	var sides: int = 4 if kind in [&"attack_move", &"build_structure", &"rally"] else 20
	var phase: float = PI * 0.25 if sides == 4 else 0.0
	for i: int in range(sides):
		var a: float = phase + TAU * float(i) / float(sides)
		var b: float = phase + TAU * float(i + 1) / float(sides)
		_segment(point + Vector3(cos(a), 0, sin(a)) * radius, point + Vector3(cos(b), 0, sin(b)) * radius, color, 0.13)
	if kind == &"attack_target":
		_segment(point + Vector3(-0.35, 0, -0.35), point + Vector3(0.35, 0, 0.35), color, 0.13)
		_segment(point + Vector3(0.35, 0, -0.35), point + Vector3(-0.35, 0, 0.35), color, 0.13)
	elif kind == &"rally":
		var tip: Vector3 = point + Vector3(0, 1.65, 0)
		var base: Vector3 = point + Vector3(0, 0.15, 0)
		# Thin raised flag and pole use triangles instead of a separate
		# scene/node per destination.
		_triangle(base - Vector3(0.045, 0, 0), base + Vector3(0.045, 0, 0), tip, color)
		_triangle(base - Vector3(0, 0, 0.045), base + Vector3(0, 0, 0.045), tip, color)
		_triangle(tip, tip + Vector3(0.75, -0.28, 0), tip + Vector3(0, -0.56, 0), color)
	else:
		_segment(point + Vector3(-0.24, 0, 0), point + Vector3(0.24, 0, 0), color, 0.10)
		_segment(point + Vector3(0, 0, -0.24), point + Vector3(0, 0, 0.24), color, 0.10)
