extends RefCounted
## Modular CC0 architecture for the Crown Thief factions. The models
## are visual only; existing footprints, stats and navigation stay intact.

const Art = preload("res://scripts/data/crown_art.gd")
const ROOT := "kenney_castle/"
const FACTIONS: Array[StringName] = [&"dardanor", &"mirgath", &"verdant", &"ashen", &"sahanar", &"granmar", &"pirust", &"houndar"]
const KEEP_ROOFS := {
	&"dardanor": "tower-square-top-roof",
	&"mirgath": "tower-square-top-roof-high",
	&"verdant": "tower-square-top-roof-rounded",
	&"ashen": "tower-square-top-roof-high-windows",
	&"sahanar": "tower-square-top-roof-rounded",
	&"granmar": "tower-square-top-roof-high",
	&"pirust": "tower-square-top-roof-high-windows",
	&"houndar": "tower-square-top-roof",
}
const PRODUCER_ROLES: Array[StringName] = [&"farm", &"mine", &"barracks", &"archery", &"stable", &"siege_workshop"]
# All source meshes below are already committed in the two selected CC0
# Kenney kits. Each layout is a small, deterministic visual composition.
# Rows: node label, relative model path, ground position, maximum width,
# maximum height, yaw. No extra collision, resource production or units.
const PRODUCER_LAYOUTS := {
	&"farm": [
		["HarvestShelter", "kenney_survival/tent.glb", Vector3(-0.78, 0, 0.58), 1.45, 1.6, 0.0],
		["HarvestCrate", "kenney_survival/box-large.glb", Vector3(-0.82, 0, -0.48), 0.68, 0.65, 0.0],
		["WaterBucket", "kenney_survival/bucket.glb", Vector3(-0.11, 0, -0.48), 0.37, 0.45, 0.0],
		["FieldA", "kenney_survival/grass-large.glb", Vector3(0.68, 0, -0.52), 0.70, 0.43, 0.0],
		["FieldB", "kenney_survival/grass-large.glb", Vector3(0.68, 0, 0.25), 0.70, 0.43, 0.0],
		["FieldFence", "kenney_survival/fence.glb", Vector3(0.78, 0, 0.94), 1.15, 0.65, 0.0],
	],
	&"mine": [
		["MineEntrance", "kenney_castle/wall-doorway.glb", Vector3(0, 0, 0.36), 1.72, 2.25, PI * 0.5],
		["RockLeft", "kenney_survival/rock-a.glb", Vector3(-0.84, 0, 0.50), 1.0, 1.24, 0.0],
		["RockRight", "kenney_survival/rock-b.glb", Vector3(0.84, 0, 0.50), 1.0, 1.24, PI * 0.5],
		["OreStock", "kenney_survival/resource-stone.glb", Vector3(0.77, 0, -0.80), 0.78, 0.62, 0.0],
		["MineCrate", "kenney_survival/box-open.glb", Vector3(-0.78, 0, -0.79), 0.65, 0.60, 0.0],
	],
	&"barracks": [
		["GuardHall", "kenney_castle/tower-square.glb", Vector3(-0.60, 0, 0.35), 1.60, 2.5, 0.0],
		["TrainingShelter", "kenney_survival/structure-roof.glb", Vector3(0.73, 0, 0.47), 1.25, 1.7, 0.0],
		["EquipmentCrate", "kenney_survival/box-large.glb", Vector3(0.67, 0, -0.68), 0.67, 0.6, 0.0],
		["TrainingBench", "kenney_survival/workbench.glb", Vector3(-0.73, 0, -0.78), 0.82, 0.70, 0.0],
	],
	&"archery": [
		["RangeShelter", "kenney_survival/structure-roof.glb", Vector3(-0.80, 0, 0.57), 1.38, 1.8, 0.0],
		["RangeWall", "kenney_castle/wall-half.glb", Vector3(0.71, 0, 0.78), 1.25, 1.4, 0.0],
		["RangeFence", "kenney_survival/fence.glb", Vector3(1.04, 0, -0.35), 1.35, 0.58, PI * 0.5],
		["BowBench", "kenney_survival/workbench-grind.glb", Vector3(-0.78, 0, -0.65), 0.82, 0.75, 0.0],
		["ArrowCrate", "kenney_survival/box.glb", Vector3(0.63, 0, -0.54), 0.50, 0.55, 0.0],
	],
	&"stable": [
		["StallLeft", "kenney_survival/structure-roof.glb", Vector3(-0.72, 0, 0.53), 1.40, 1.9, 0.0],
		["StallRight", "kenney_survival/structure-roof.glb", Vector3(0.72, 0, 0.53), 1.40, 1.9, 0.0],
		["PaddockLeft", "kenney_survival/fence.glb", Vector3(-1.16, 0, -0.66), 1.25, 0.65, PI * 0.5],
		["PaddockRight", "kenney_survival/fence.glb", Vector3(1.16, 0, -0.66), 1.25, 0.65, PI * 0.5],
		["StableBucket", "kenney_survival/bucket.glb", Vector3(0.63, 0, -0.75), 0.43, 0.52, 0.0],
	],
	&"siege_workshop": [
		["AssemblyHall", "kenney_survival/structure-roof.glb", Vector3(-0.64, 0, 0.46), 1.66, 2.3, 0.0],
		["AssemblyBench", "kenney_survival/workbench-anvil.glb", Vector3(0.64, 0, 0.52), 1.05, 0.95, 0.0],
		["TimberStock", "kenney_survival/resource-planks.glb", Vector3(0.66, 0, -0.64), 0.98, 0.68, 0.0],
		["ToolChest", "kenney_survival/chest.glb", Vector3(-0.82, 0, -0.78), 0.66, 0.60, 0.0],
	],
}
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


static func _stack(root: Node3D, label: String, origin: Vector3, floors: int, roof: bool, factor: float = 1.0, roof_variant: String = "") -> bool:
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
	var top: String = roof_variant if roof and not roof_variant.is_empty() else ("tower-square-top-roof" if roof else "tower-square-top")
	return _part(stack, "Top", top, Vector3(0, 1.0 + floors, 0))


static func _assemble_keep(root: Node3D, faction_id: StringName) -> bool:
	var roof: String = KEEP_ROOFS.get(faction_id, "tower-square-top-roof")
	if not _stack(root, "CentralKeep", Vector3.ZERO, 2, true, 1.15, roof):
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
	if not faction_id in FACTIONS or not role in [&"keep", &"tower"]:
		return null
	if not footprint.is_finite() or minf(footprint.x, footprint.y) <= 0.1:
		return null
	var model := Node3D.new()
	var success: bool = _assemble_keep(model, faction_id) if role == &"keep" else _assemble_tower(model)
	var max_height: float = 6.4 if role == &"keep" else 6.8
	if not success or not Art.fit_nature(model, max_height, minf(footprint.x, footprint.y) * 0.9):
		model.free()
		return null
	model.position.y += 0.11
	model.set_meta("crown_art", true)
	model.set_meta("crown_fortification", true)
	model.set_meta("crown_faction", faction_id)
	return model



static func _producer_piece(root: Node3D, spec: Array) -> bool:
	var model: Node3D = _load_piece(String(spec[1]))
	if model == null:
		return false
	var bounds: AABB = Art.mesh_bounds(model)
	var width: float = float(spec[3])
	var height: float = float(spec[4])
	var factor: float = minf(width / maxf(bounds.size.x, bounds.size.z), height / bounds.size.y)
	if not is_finite(factor) or factor <= 0.0:
		model.free()
		return false
	model.name = String(spec[0])
	model.scale = Vector3.ONE * factor
	model.position = spec[2]
	model.rotation.y = float(spec[5])
	model.set_meta("crown_source", String(spec[1]))
	root.add_child(model)
	return true


static func build_producer(faction_id: StringName, role: StringName, footprint: Vector2) -> Node3D:
	if not faction_id in FACTIONS or not role in PRODUCER_ROLES or not footprint.is_finite() or minf(footprint.x, footprint.y) <= 0.1:
		return null
	var root := Node3D.new()
	for spec: Array in PRODUCER_LAYOUTS[role]:
		if not _producer_piece(root, spec):
			root.free()
			return null
	# Keep a margin for the original foundation and team markers.
	if not Art.fit_nature(root, 3.5, minf(footprint.x, footprint.y) * 0.86):
		root.free()
		return null
	root.position.y += 0.11
	root.set_meta("crown_art", true)
	root.set_meta("crown_modular_producer", role)
	root.set_meta("crown_faction", faction_id)
	return root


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
