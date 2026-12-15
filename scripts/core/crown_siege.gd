extends RefCounted
## Presentation of the siege roster. Animation, wrecks and stones do not
## carry damage, collision or simulation state.
const Art = preload("res://scripts/data/crown_art.gd")
const Fort = preload("res://scripts/maps/crown_fortifications.gd")
const HitFx = preload("res://scripts/scenes/hit_fx.gd")
const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const Pool = preload("res://scripts/scenes/crown_fx_pool.gd")
const SPLASH_RADIUS := 2.6
const SPLASH_LIMIT := 5
const SPLASH_FRACTION := 0.12
const RESOURCE_CACHE_LIMIT := 64
const WRECK_DURATION := 12.0
static var _box_meshes: Dictionary = {}
static var _materials: Dictionary = {}
static var _wheel_mesh: CylinderMesh
static var _stone_mesh: SphereMesh


static func _shared_box(size: Vector3) -> BoxMesh:
	if _box_meshes.has(size):
		return _box_meshes[size]
	var box := BoxMesh.new()
	box.size = size
	if _box_meshes.size() < RESOURCE_CACHE_LIMIT:
		_box_meshes[size] = box
	return box


static func _shared_material(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var key: Array = [color, roughness]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if _materials.size() < RESOURCE_CACHE_LIMIT:
		_materials[key] = mat
	return mat


static func _shared_wheel() -> CylinderMesh:
	if _wheel_mesh == null:
		_wheel_mesh = CylinderMesh.new()
		_wheel_mesh.top_radius = 0.26
		_wheel_mesh.bottom_radius = 0.26
		_wheel_mesh.height = 0.16
	return _wheel_mesh


static func _shared_stone() -> SphereMesh:
	if _stone_mesh == null:
		_stone_mesh = SphereMesh.new()
		_stone_mesh.radius = 0.16
		_stone_mesh.height = 0.32
		_stone_mesh.radial_segments = 8
		_stone_mesh.rings = 4
	return _stone_mesh


static func _mesh(parent: Node3D, label: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = _shared_box(size)
	node.position = pos
	node.material_override = _shared_material(color)
	parent.add_child(node)
	return node


static func model(kind: StringName, color: Color, demolished: bool = false) -> Node3D:
	if not kind in [&"catapult", &"ram"]:
		return null
	var root := Node3D.new()
	root.name = "SiegeModel"
	var piece: Node3D = Fort.siege_model(kind, demolished)
	if piece != null:
		var bounds: AABB = Art.mesh_bounds(piece)
		# Native Castle Kit vehicles are aligned along the long axis.
		# Rotate X-long meshes into the unit's +Z forward convention.
		if bounds.size.x > bounds.size.z:
			piece.rotation.y = -PI * 0.5
		root.add_child(piece)
		if not Art.fit_nature(root, 1.65, 2.0):
			root.remove_child(piece)
			piece.free()
			piece = null
	if piece == null:
		root.position = Vector3.ZERO
		root.scale = Vector3.ONE
		_mesh(root, "Frame", Vector3(1.0, 0.30, 1.65), Vector3(0, 0.38, 0), Color("#805836"))
		for x: float in [-0.53, 0.53]:
			for z: float in [-0.52, 0.52]:
				var wheel := MeshInstance3D.new()
				wheel.mesh = _shared_wheel()
				wheel.rotation.z = PI * 0.5
				wheel.position = Vector3(x, 0.26, z)
				wheel.material_override = _shared_material(Color("#4b4030"), 1.0)
				root.add_child(wheel)
		if kind == &"ram":
			_mesh(root, "RamBeam", Vector3(0.30, 0.30, 1.95), Vector3(0, 0.77, 0.08), Color("#4f3725"))
			_mesh(root, "RamHead", Vector3(0.35, 0.35, 0.25), Vector3(0, 0.77, 0.99), Color("#8e969b"))
			_mesh(root, "Shelter", Vector3(1.15, 0.20, 1.45), Vector3(0, 1.42, 0), Color("#937047"))
		else:
			_mesh(root, "Support", Vector3(0.45, 0.85, 0.40), Vector3(0, 0.81, -0.12), Color("#805836"))
			var arm: MeshInstance3D = _mesh(root, "Arm", Vector3(0.18, 0.18, 1.20), Vector3(0, 1.0, -0.13), Color("#a27949"))
			arm.rotation.x = -0.55
		if demolished:
			root.rotation.z = 0.35
	# Mount the identification stripe outside the scaled model, so its
	# size stays readable even when source meshes use different units.
	var outer := Node3D.new()
	outer.name = "SiegeVisual"
	outer.add_child(root)
	if not demolished:
		_mesh(outer, "TeamStripe", Vector3(0.68, 0.16, 0.05), Vector3(0, 0.57, -0.95), color)
	outer.set_meta("siege_kind", kind)
	return outer


static func stone_position(start: Vector3, finish: Vector3, t: float) -> Vector3:
	var p: Vector3 = start.lerp(finish, clampf(t, 0.0, 1.0))
	p.y += sin(clampf(t, 0.0, 1.0) * PI) * maxf(1.0, start.distance_to(finish) * 0.18)
	return p


static func _make_stone() -> MeshInstance3D:
	var stone := MeshInstance3D.new()
	stone.name = "CrownSiegeStoneFx"
	stone.mesh = _shared_stone()
	stone.material_override = _shared_material(Color("#77736b"), 1.0)
	return stone


static func launch(parent: Node, start: Vector3, finish: Vector3) -> void:
	if not Budget.can_spawn(parent, (start + finish) * 0.5, &"siege_stone"):
		HitFx.spawn(parent, finish)
		return
	var stone: Node3D = Pool.acquire(parent, &"siege_stone", _make_stone)
	stone.global_position = start
	var flight: float = clampf(start.distance_to(finish) / 19.0, 0.22, 0.9)
	var tween := stone.create_tween()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(stone):
			stone.global_position = stone_position(start, finish, t)
	, 0.0, 1.0, flight)
	tween.tween_callback(func() -> void:
		if is_instance_valid(parent):
			HitFx.spawn(parent, finish)
		if is_instance_valid(stone):
			Pool.release(stone, &"siege_stone")
	)


static func _make_wreck(kind: StringName, color: Color) -> Node3D:
	var debris: Node3D = model(kind, color, true)
	if debris != null:
		debris.name = "SiegeWreckFx"
	return debris


static func wreck(parent: Node, kind: StringName, color: Color, at: Vector3, yaw: float) -> void:
	if not kind in [&"catapult", &"ram"] or not Budget.can_spawn(parent, at, &"wreck"):
		return
	# Demolished models have no team stripe. Keep separate model variants
	# in the same eight-entry idle budget and preserve the 12-second life.
	var debris: Node3D = Pool.acquire(parent, &"wreck", func() -> Node3D: return _make_wreck(kind, color), kind)
	if debris == null:
		return
	debris.global_position = at
	debris.rotation.y = yaw
	var lifetime := debris.create_tween()
	lifetime.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	lifetime.tween_interval(WRECK_DURATION)
	lifetime.tween_callback(func() -> void:
		if is_instance_valid(debris):
			Pool.release(debris, &"wreck")
	)
