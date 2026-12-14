extends RefCounted
## Optional CC0 art. This adapter owns presentation only, never collision,
## navigation, stats, construction costs or faction mechanics.

const ROOT := "res://assets/crown_art/"
const COLORS := {
	&"dardanor": "blue",
	&"mirgath": "red",
	&"verdant": "green",
	&"sahanar": "yellow",
}
const BUILDINGS := {
	&"keep": "castle",
	&"barracks": "barracks",
	&"archery": "archeryrange",
	&"mine": "mine",
	&"tower": "tower_A",
}
static var _scenes: Dictionary = {}


static func building_path(faction_id: StringName, role: StringName) -> String:
	# The other four factions keep their original architecture for now.
	if not COLORS.has(faction_id):
		return ""
	if role == &"farm":
		return ROOT + "medieval/buildings/neutral/building_grain.gltf"
	if not BUILDINGS.has(role):
		return ""
	var color: String = COLORS[faction_id]
	return ROOT + "medieval/buildings/%s/building_%s_%s.gltf" % [color, BUILDINGS[role], color]


static func building_model(faction_id: StringName, role: StringName, footprint: Vector2) -> Node3D:
	var path: String = building_path(faction_id, role)
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		return null
	if not _scenes.has(path):
		var loaded := ResourceLoader.load(path, "PackedScene") as PackedScene
		if loaded == null:
			return null
		_scenes[path] = loaded
	var packed: PackedScene = _scenes[path]
	var imported: Node = packed.instantiate()
	if not imported is Node3D:
		imported.free()
		return null
	var wrapper := Node3D.new()
	wrapper.add_child(imported)
	if not fit_building(wrapper, footprint):
		wrapper.free()
		return null
	wrapper.set_meta("crown_art", true)
	return wrapper


static func _collect_bounds(node: Node, parent_transform: Transform3D, boxes: Array[AABB]) -> void:
	var local_transform: Transform3D = parent_transform
	if node is Node3D:
		local_transform = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		if instance.mesh != null:
			boxes.append(local_transform * instance.get_aabb())
	for child: Node in node.get_children():
		_collect_bounds(child, local_transform, boxes)


static func mesh_bounds(root: Node3D) -> AABB:
	var boxes: Array[AABB] = []
	_collect_bounds(root, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var bounds: AABB = boxes[0]
	for i: int in range(1, boxes.size()):
		bounds = bounds.merge(boxes[i])
	return bounds


static func fit_building(wrapper: Node3D, footprint: Vector2) -> bool:
	# Wrapper is fresh and identity-transformed. Fit uniformly to the
	# existing footprint; place the lowest mesh point on the foundation.
	var bounds: AABB = mesh_bounds(wrapper)
	if minf(bounds.size.x, minf(bounds.size.y, bounds.size.z)) <= 0.001:
		return false
	if minf(footprint.x, footprint.y) <= 0.001:
		return false
	var factor: float = minf(footprint.x * 0.9 / bounds.size.x, footprint.y * 0.9 / bounds.size.z)
	if not is_finite(factor) or factor <= 0.0:
		return false
	var center: Vector3 = bounds.get_center()
	wrapper.scale = Vector3.ONE * factor
	wrapper.position = Vector3(-center.x * factor, 0.11 - bounds.position.y * factor, -center.z * factor)
	return true
