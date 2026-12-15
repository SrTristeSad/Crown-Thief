extends RefCounted
## Cosmetic supplies for existing building roles. The original building
## footprint, production queue, cost, resources and collisions remain the
## authoritative simulation. No prop is a new resource source.

const Art = preload("res://scripts/data/crown_art.gd")
const MAX_PROPS := 2
const FOUNDATION_TOP := 0.11
const CLEARANCE := 0.025

# Each entry is an ordered list of alternate meshes for one visual role.
# Prefer KayKit when installed; use the committed CC0 Kenney assets otherwise.
const PROFILES := {
	&"keep": [
		{"id": "Supplies", "models": ["medieval/decoration/props/crate_A_big.gltf", "kenney_survival/box-large.glb"]},
		{"id": "TreasuryChest", "models": ["kenney_survival/chest.glb"]},
	],
	&"farm": [
		{"id": "HarvestSupplies", "models": ["medieval/decoration/props/sack.gltf", "kenney_survival/box.glb"]},
		{"id": "WaterBucket", "models": ["medieval/decoration/props/bucket_water.gltf", "kenney_survival/bucket.glb"]},
	],
	&"mine": [
		{"id": "OreTransport", "models": ["medieval/decoration/props/wheelbarrow.gltf", "kenney_survival/box-open.glb"]},
		{"id": "MineSupplies", "models": ["resources/Wood_Planks_Stack_Small.gltf", "kenney_survival/resource-planks.glb"]},
	],
	&"barracks": [
		{"id": "EquipmentBench", "models": ["kenney_survival/workbench-anvil.glb", "kenney_survival/workbench.glb"]},
		{"id": "EquipmentCrate", "models": ["medieval/decoration/props/crate_long_A.gltf", "kenney_survival/box-large.glb"]},
	],
	&"archery": [
		{"id": "ArrowSupplies", "models": ["medieval/decoration/props/bucket_arrows.gltf", "kenney_survival/box.glb"]},
		{"id": "BowWorkbench", "models": ["kenney_survival/workbench-grind.glb"]},
	],
	&"stable": [
		{"id": "FeedSupplies", "models": ["medieval/decoration/props/sack.gltf", "kenney_survival/box.glb"]},
		{"id": "StableBucket", "models": ["medieval/decoration/props/bucket_water.gltf", "kenney_survival/bucket.glb"]},
	],
	&"siege_workshop": [
		{"id": "AssemblyBench", "models": ["kenney_survival/workbench-anvil.glb"]},
		{"id": "TimberStock", "models": ["kenney_survival/resource-planks.glb"]},
	],
	&"tower": [
		{"id": "RepairSupplies", "models": ["resources/Wood_Log_Stack.gltf", "kenney_survival/resource-wood.glb"]},
		{"id": "WatchSupplies", "models": ["medieval/decoration/props/barrel.gltf", "kenney_survival/barrel.glb"]},
	],
}


static func profile(role: StringName) -> Array:
	return (PROFILES.get(role, []) as Array).duplicate(true)


static func _existing_bounds(root: Node3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	# Collect in the visual root's local space. Its construction animation
	# may squash Y to near zero; that must not affect the finished layout.
	for child: Node in root.get_children():
		if child.name in [&"Foundation", &"CrownWorkyard"]:
			continue
		Art._collect_bounds(child, Transform3D.IDENTITY, boxes)
	return boxes


static func within_footprint(bounds: AABB, footprint: Vector2) -> bool:
	var half: Vector2 = footprint * 0.5 - Vector2.ONE * CLEARANCE
	return (
		bounds.position.x >= -half.x and bounds.end.x <= half.x
		and bounds.position.z >= -half.y and bounds.end.z <= half.y
		and bounds.position.y >= FOUNDATION_TOP - 0.001
	)


static func clear_of_existing(bounds: AABB, occupied: Array[AABB]) -> bool:
	var padded: AABB = bounds.grow(CLEARANCE)
	for other: AABB in occupied:
		if padded.intersects(other):
			return false
	return true


static func _try_model(paths: Array, width: float) -> Node3D:
	for path: String in paths:
		var imported: Node3D = Art._instantiate_art(path)
		if imported == null:
			continue
		if not Art._is_pure_visual(imported):
			imported.free()
			continue
		var wrapper := Node3D.new()
		wrapper.add_child(imported)
		if not Art.fit_nature(wrapper, width * 1.2, width):
			wrapper.free()
			continue
		wrapper.set_meta("crown_prop_path", path)
		return wrapper
	return null


static func _place(prop: Node3D, footprint: Vector2, occupied: Array[AABB], slot: int) -> bool:
	# Try a bounded, deterministic perimeter search. Never enlarge a
	# building's footprint or clip through the existing visible meshes.
	var base: Vector3 = prop.position + Vector3(0, FOUNDATION_TOP, 0)
	var offsets: Array[Vector2] = [
		Vector2(-0.35, -0.35), Vector2(0.35, -0.35),
		Vector2(-0.35, 0.35), Vector2(0.35, 0.35),
		Vector2(-0.35, 0), Vector2(0.35, 0),
		Vector2(0, -0.35), Vector2(0, 0.35),
		Vector2(-0.23, -0.35), Vector2(0.23, -0.35),
		Vector2(-0.23, 0.35), Vector2(0.23, 0.35),
	]
	for i: int in range(offsets.size()):
		var offset: Vector2 = offsets[(i + slot) % offsets.size()] * footprint
		prop.position = base + Vector3(offset.x, 0, offset.y)
		var bounds: AABB = Art.mesh_bounds(prop)
		if within_footprint(bounds, footprint) and clear_of_existing(bounds, occupied):
			occupied.append(bounds)
			return true
	return false


static func build(root: Node3D, footprint: Vector2, role: StringName) -> Node3D:
	if root == null or not footprint.is_finite() or minf(footprint.x, footprint.y) < 1.0:
		return null
	if root.has_node("CrownWorkyard"):
		return root.get_node("CrownWorkyard") as Node3D
	var entries: Array = profile(role)
	if entries.is_empty():
		return null
	var occupied: Array[AABB] = _existing_bounds(root)
	var yard := Node3D.new()
	yard.name = "CrownWorkyard"
	var preferred: float = clampf(minf(footprint.x, footprint.y) * 0.21, 0.40, 0.86)
	for slot: int in range(mini(entries.size(), MAX_PROPS)):
		var entry: Dictionary = entries[slot]
		# Smaller but still proportionate props can fit cramped producers.
		for fraction: float in [1.0, 0.75, 0.55]:
			var prop: Node3D = _try_model(entry["models"], preferred * fraction)
			if prop == null:
				break
			if _place(prop, footprint, occupied, slot):
				prop.name = String(entry["id"])
				yard.add_child(prop)
				break
			prop.free()
	if yard.get_child_count() == 0:
		yard.free()
		return null
	root.add_child(yard)
	return yard
