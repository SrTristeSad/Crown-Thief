extends RefCounted
## Shared geometry for independent, passive walls and manually operated gates.
const Art = preload("res://scripts/data/crown_art.gd")
const GATE_LIFT := 2.25
const FOUNDATION := 0.11
const POST_SIZE := Vector3(0.5, 4.6, 0.9)
const POST_OFFSET := 1.75

static func is_barrier(id: StringName) -> bool:
	return id in [&"wall", &"wall_ns", &"gate", &"gate_ns"]


static func is_gate(id: StringName) -> bool:
	return id in [&"gate", &"gate_ns"]


static func north_south(id: StringName) -> bool:
	return id in [&"wall_ns", &"gate_ns"]


static func snap_position(pos: Vector3) -> Vector3:
	return Vector3(snappedf(pos.x, 1.0), 0.0, snappedf(pos.z, 1.0))


static func post_offset(id: StringName, side: float) -> Vector3:
	return Vector3(0, 0, POST_OFFSET * side) if north_south(id) else Vector3(POST_OFFSET * side, 0, 0)


static func post_footprint(id: StringName) -> Vector2:
	return Vector2(POST_SIZE.z, POST_SIZE.x) if north_south(id) else Vector2(POST_SIZE.x, POST_SIZE.z)


static func rect_at(pos: Vector3, fp: Vector2) -> Rect2:
	return Rect2(Vector2(pos.x, pos.z) - fp * 0.5, fp)


static func occupied(tree: SceneTree, pos: Vector3, fp: Vector2) -> bool:
	var area: Rect2 = rect_at(pos, fp).grow(0.55)
	for node: Node in tree.get_nodes_in_group("units"):
		if not is_instance_valid(node) or not node is Node3D:
			continue
		if "state" in node and int(node.get("state")) == 4:
			continue
		var point: Vector3 = (node as Node3D).global_position
		if area.has_point(Vector2(point.x, point.z)):
			return true
	return false


static func can_place(tree: SceneTree, pos: Vector3, fp: Vector2, check_units: bool = true) -> bool:
	if not pos.is_finite() or not fp.is_finite() or minf(fp.x, fp.y) <= 0.0:
		return false
	if not NavSystem.area_inside_grid(pos, fp):
		return false
	var area: Rect2 = rect_at(pos, fp)
	for node: Node in tree.get_nodes_in_group("buildings"):
		if not is_instance_valid(node) or not node is Node3D:
			continue
		if "dead" in node and bool(node.get("dead")):
			continue
		if not node.has_method("get_footprint"):
			continue
		var other: Vector2 = node.get_footprint()
		if area.intersects(rect_at((node as Node3D).global_position, other)):
			return false
	return not check_units or not occupied(tree, pos, fp)


static func _box(parent: Node3D, label: String, size: Vector3, center: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = center
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	instance.material_override = mat
	parent.add_child(instance)


static func _piece(parent: Node3D, label: String, path: String, size: Vector3, base: Vector3, color: Color) -> void:
	var imported: Node3D = Art._instantiate_art("kenney_castle/" + path + ".glb")
	if imported != null and Art._is_pure_visual(imported):
		var pivot := Node3D.new()
		var rotated := Node3D.new()
		pivot.add_child(rotated)
		rotated.add_child(imported)
		var initial: AABB = Art.mesh_bounds(rotated)
		# Long wall/gate axis is X in our shared layout.
		if size.x > size.z * 1.5 and initial.size.z > initial.size.x:
			rotated.rotation.y = PI * 0.5
		var bounds: AABB = Art.mesh_bounds(rotated)
		if minf(bounds.size.x, minf(bounds.size.y, bounds.size.z)) > 0.001:
			var scale_value: Vector3 = size / bounds.size
			pivot.scale = scale_value
			pivot.position = base - Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * scale_value
			pivot.name = label
			parent.add_child(pivot)
			return
		pivot.free()
	elif imported != null:
		imported.free()
	_box(parent, label, size, base + Vector3.UP * size.y * 0.5, color)


static func build(id: StringName, team_color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "CrownBarrier"
	if north_south(id):
		root.rotation.y = PI * 0.5
	var stone := Color(0.54, 0.53, 0.48)
	if is_gate(id):
		for side: float in [-1.0, 1.0]:
			_piece(root, "PostL" if side < 0.0 else "PostR", "wall-pillar", POST_SIZE,
				Vector3(side * POST_OFFSET, FOUNDATION, 0), stone)
		_box(root, "Lintel", Vector3(4.0, 0.22, 0.42), Vector3(0, FOUNDATION + 4.49, 0), stone)
		var leaf := Node3D.new()
		leaf.name = "GateLeaf"
		root.add_child(leaf)
		_piece(leaf, "Portcullis", "metal-gate", Vector3(3.0, 2.1, 0.28),
			Vector3(0, FOUNDATION, 0), Color(0.28, 0.24, 0.19))
	else:
		_piece(root, "WallMasonry", "wall-narrow", Vector3(4.0, 2.65, 2.0),
			Vector3(0, FOUNDATION, 0), stone)
	_box(root, "TeamFlag", Vector3(0.22, 0.48, 0.07),
		Vector3(-1.75, 2.0, -0.49 if is_gate(id) else -1.01), team_color)
	return root
