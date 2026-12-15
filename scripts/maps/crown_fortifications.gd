extends RefCounted
## Optional modular CC0 architecture for Dardanor. Parts are purely
## visual; the original keep/tower simulation and foundation stay intact.

const Art = preload("res://scripts/data/crown_art.gd")
const ROOT := "kenney_castle/"
const SIEGE_MODELS := {
	&"ballista": "siege-ballista",
	&"catapult": "siege-catapult",
	&"trebuchet": "siege-trebuchet",
	&"ram": "siege-ram",
	&"siege_tower": "siege-tower",
}
const KEEP_PARTS: Array[String] = [
	"tower-square-base", "tower-square-mid-windows", "tower-square-top",
	"tower-square-top-roof", "wall-narrow", "wall-narrow-gate", "gate",
]
const TOWER_PARTS: Array[String] = [
	"tower-square-base", "tower-square-mid-windows", "tower-square-top", "siege-ballista",
]


static func siege_path(kind: StringName, demolished: bool = false) -> String:
	if not SIEGE_MODELS.has(kind):
		return ""
	var stem: String = SIEGE_MODELS[kind]
	return ROOT + stem + ("-demolished" if demolished else "") + ".glb"


static func _load_piece(relative_path: String) -> Node3D:
	var imported: Node3D = Art._instantiate_art(relative_path)
	if imported == null:
		return null
	if not Art._is_pure_visual(imported):
		imported.free()
		return null
	var bounds: AABB = Art.mesh_bounds(imported)
	if minf(bounds.size.x, minf(bounds.size.y, bounds.size.z)) <= 0.001:
		imported.free()
		return null
	# Normalize the base and center without changing the imported meshes.
	# Keep a separate pivot so later rotation is around the actual center.
	var piece := Node3D.new()
	var centered := Node3D.new()
	centered.position = Vector3(-bounds.get_center().x, -bounds.position.y, -bounds.get_center().z)
	piece.add_child(centered)
	centered.add_child(imported)
	return piece


static func siege_model(kind: StringName, demolished: bool = false) -> Node3D:
	var path: String = siege_path(kind, demolished)
	if path.is_empty():
		return null
	var model: Node3D = _load_piece(path)
	if model != null:
		model.set_meta("siege_kind", kind)
		model.set_meta("demolished", demolished)
	return model


static func _part(root: Node3D, label: String, asset: String, pos: Vector3, yaw: float = 0.0, factor: float = 1.0) -> bool:
	var piece: Node3D = _load_piece(ROOT + asset + ".glb")
	if piece == null:
		return false
	piece.name = label
	piece.position = pos
	piece.rotation.y = yaw
	piece.scale = Vector3.ONE * factor
	root.add_child(piece)
	return true


static func _stack(root: Node3D, label: String, origin: Vector3, floors: int, roof: bool, factor: float = 1.0) -> bool:
	var stack := Node3D.new()
	stack.name = label
	stack.position = origin
	stack.scale = Vector3.ONE * factor
	root.add_child(stack)
	if not _part(stack, "Base", "tower-square-base", Vector3.ZERO):
		return false
	for i: int in range(floors):
		if not _part(stack, "Floor%d" % (i + 1), "tower-square-mid-windows", Vector3(0, 1.0 + i, 0)):
			return false
	var top: String = "tower-square-top-roof" if roof else "tower-square-top"
	return _part(stack, "Top", top, Vector3(0, 1.0 + floors, 0))


static func _assemble_keep(root: Node3D) -> bool:
	if not _stack(root, "CentralKeep", Vector3.ZERO, 2, true, 1.15):
		return false
	# Five native module widths across, with connected outer wall pieces.
	for x: int in [-2, 2]:
		for z: int in [-2, 2]:
			if not _stack(root, "Corner_%d_%d" % [x, z], Vector3(x, 0, z), 1, false):
				return false
	for i: int in range(-1, 2):
		if not _part(root, "BackWall%d" % i, "wall-narrow", Vector3(i, 0, 2), PI * 0.5):
			return false
		if not _part(root, "LeftWall%d" % i, "wall-narrow", Vector3(-2, 0, i)):
			return false
		if not _part(root, "RightWall%d" % i, "wall-narrow", Vector3(2, 0, i)):
			return false
		var front: String = "wall-narrow-gate" if i == 0 else "wall-narrow"
		if not _part(root, "Gatehouse" if i == 0 else "FrontWall%d" % i, front, Vector3(i, 0, -2), PI * 0.5):
			return false
	# Closed ornamental gate. It does not promise a traversable opening in
	# the original keep's solid collision footprint.
	return _part(root, "ClosedGate", "gate", Vector3(0, 0, -2.22), PI * 0.5)


static func _assemble_tower(root: Node3D) -> bool:
	if not _stack(root, "Watchtower", Vector3.ZERO, 2, false):
		return false
	var ballista: Node3D = siege_model(&"ballista")
	if ballista == null:
		return false
	var pivot := Node3D.new()
	pivot.name = "BallistaPivot"
	# The native deck is 0.21 units above the top module origin.
	pivot.position.y = 3.21
	root.add_child(pivot)
	ballista.scale = Vector3.ONE * 0.38
	pivot.add_child(ballista)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	# The original Kenney bolt points in +X.
	muzzle.position = Vector3(0.33, 0.19, 0)
	pivot.add_child(muzzle)
	return true


static func build(faction_id: StringName, role: StringName, footprint: Vector2) -> Node3D:
	if faction_id != &"dardanor" or not role in [&"keep", &"tower"]:
		return null
	if not footprint.is_finite() or minf(footprint.x, footprint.y) <= 0.1:
		return null
	var model := Node3D.new()
	var success: bool = _assemble_keep(model) if role == &"keep" else _assemble_tower(model)
	var max_height: float = 6.4 if role == &"keep" else 6.8
	if not success or not Art.fit_nature(model, max_height, minf(footprint.x, footprint.y) * 0.9):
		model.free()
		return null
	model.position.y += 0.11
	model.set_meta("crown_art", true)
	model.set_meta("crown_fortification", true)
	return model


static func aim_ballista(pivot: Node3D, world_target: Vector3) -> bool:
	if not is_instance_valid(pivot) or not pivot.is_inside_tree():
		return false
	var parent := pivot.get_parent() as Node3D
	if parent == null:
		return false
	var direction: Vector3 = parent.to_local(world_target) - pivot.position
	if Vector2(direction.x, direction.z).length_squared() < 0.0001:
		return false
	pivot.rotation.y = atan2(-direction.z, direction.x)
	return true
