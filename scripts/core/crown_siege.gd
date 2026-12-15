extends RefCounted
## Presentation of the siege roster. Animation, wrecks and stones do not
## carry damage, collision or simulation state.
const Art = preload("res://scripts/data/crown_art.gd")
const Fort = preload("res://scripts/maps/crown_fortifications.gd")
const HitFx = preload("res://scripts/scenes/hit_fx.gd")
const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const SPLASH_RADIUS := 2.6
const SPLASH_LIMIT := 5
const SPLASH_FRACTION := 0.12


static func _mesh(parent: Node3D, label: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = box
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	node.material_override = mat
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
				var cylinder := CylinderMesh.new()
				cylinder.top_radius = 0.26
				cylinder.bottom_radius = 0.26
				cylinder.height = 0.16
				wheel.mesh = cylinder
				wheel.rotation.z = PI * 0.5
				wheel.position = Vector3(x, 0.26, z)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("#4b4030")
				wheel.material_override = mat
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


static func launch(parent: Node, start: Vector3, finish: Vector3) -> void:
	if not Budget.can_spawn(parent, (start + finish) * 0.5, &"siege_stone"):
		HitFx.spawn(parent, finish)
		return
	var stone := MeshInstance3D.new()
	stone.name = "CrownSiegeStoneFx"
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	mesh.radial_segments = 8
	mesh.rings = 4
	stone.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#77736b")
	stone.material_override = mat
	parent.add_child(stone)
	Budget.track_effect(stone, &"siege_stone")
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
			stone.queue_free()
	)


static func wreck(parent: Node, kind: StringName, color: Color, at: Vector3, yaw: float) -> void:
	if not Budget.can_spawn(parent, at, &"wreck"):
		return
	var debris: Node3D = model(kind, color, true)
	if debris == null:
		return
	debris.name = "SiegeWreckFx"
	parent.add_child(debris)
	Budget.track_effect(debris, &"wreck")
	debris.global_position = at
	debris.rotation.y = yaw
	debris.get_tree().create_timer(12.0).timeout.connect(func() -> void:
		if is_instance_valid(debris):
			debris.queue_free()
	)
