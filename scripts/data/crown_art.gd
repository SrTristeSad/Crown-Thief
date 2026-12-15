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
const CLIP_CACHE_LIMIT := 128
static var _clip_tables: Dictionary = {}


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
	var fit_footprint: Vector2 = footprint
	var reserve_yard: bool = role in [&"farm", &"mine", &"barracks", &"archery"]
	if reserve_yard:
		fit_footprint.y *= 0.74
	if not fit_building(wrapper, fit_footprint):
		wrapper.free()
		return null
	if reserve_yard:
		# Leave a front service strip inside the original foundation.
		wrapper.position.z += footprint.y * 0.11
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

# Explicit roster assignments: mounted units, heroes and specialist roles
# retain their original visuals until there are suitable models for them.
const UNIT_PROFILES := {
	&"mason": {"model": "adventurers/characters/Rogue.glb", "height": 1.85, "work": true,
		"gear": [{"slot": "r", "path": "kenney_survival/tool-hammer.glb", "scale": 4.7, "offset": Vector3(0, -0.12, 0)}]},
	&"footguard": {"model": "adventurers/characters/Knight.glb", "height": 1.90,
		"gear": [{"slot": "r", "path": "adventurers/equipment/sword_1handed.gltf", "scale": 0.78},
			{"slot": "l", "path": "adventurers/equipment/shield_badge.gltf", "scale": 0.85}]},
	&"longbow_marshal": {"model": "adventurers/characters/Ranger.glb", "height": 1.85,
		"gear": [{"slot": "l", "path": "adventurers/equipment/bow_withString.gltf", "scale": 0.75}]},
	&"pit_reaver": {"model": "adventurers/characters/Barbarian.glb", "height": 1.90,
		"gear": [{"slot": "r", "path": "adventurers/equipment/axe_1handed.gltf", "scale": 0.85}]},
	&"thornblade": {"model": "adventurers/characters/Rogue_Hooded.glb", "height": 1.85,
		"gear": [{"slot": "r", "path": "adventurers/equipment/sword_1handed.gltf", "scale": 0.75}]},
	&"husk_bearer": {"model": "skeletons/characters/Skeleton_Warrior.glb", "height": 1.90,
		"gear": [{"slot": "r", "path": "skeletons/equipment/Skeleton_Blade.gltf", "scale": 0.85},
			{"slot": "l", "path": "skeletons/equipment/Skeleton_Shield_Small_A.gltf", "scale": 0.90}]},
}


static func unit_profile(unit_id: StringName, mounted: bool = false) -> Dictionary:
	if mounted:
		return {}
	return UNIT_PROFILES.get(unit_id, {})


static func _instantiate_art(relative_path: String) -> Node3D:
	var path: String = ROOT + relative_path
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	if not _scenes.has(path):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed == null:
			return null
		_scenes[path] = packed
	var scene: PackedScene = _scenes[path]
	var instance: Node = scene.instantiate()
	if not instance is Node3D:
		instance.free()
		return null
	return instance as Node3D


static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = find_skeleton(child)
		if found != null:
			return found
	return null


static func find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = find_player(child)
		if found != null:
			return found
	return null


# The mapping depends only on the ordered clip names and naming policy.
# Share immutable metadata, never AnimationPlayer or Skeleton3D state.
static func resolve_unit_clips(player: AnimationPlayer, crown_model: bool = true) -> Dictionary:
	if player == null:
		return {}
	var names: PackedStringArray = player.get_animation_list()
	var key: Array = [crown_model, names]
	if _clip_tables.has(key):
		return _clip_tables[key]
	var resolved: Dictionary = {}
	for logical: String in ["idle", "walk", "attack", "work", "death"]:
		var clip: StringName = _resolve_clip_from_names(names, logical, crown_model)
		if clip != &"":
			resolved[logical] = clip
	resolved.make_read_only()
	if _clip_tables.size() < CLIP_CACHE_LIMIT:
		_clip_tables[key] = resolved
	return resolved


static func resolve_unit_clip(player: AnimationPlayer, logical: String) -> StringName:
	return resolve_unit_clips(player).get(logical, &"")


static func _resolve_clip_from_names(names: PackedStringArray, logical: String, crown_model: bool) -> StringName:
	if not crown_model:
		# Preserve legacy Blender suffix matching and list order.
		for clip: String in names:
			var lower: String = clip.to_lower()
			if lower == logical or lower.ends_with("|" + logical) or lower.ends_with("_" + logical):
				return StringName(clip)
		return &""
	# KayKit FREE has movement and interaction clips, not weapon attacks.
	# Never substitute an unrelated action for a sword swing or bow shot.
	var aliases: Dictionary = {
		"idle": ["idle_a", "idle", "idle_b"],
		"walk": ["walking_a", "walk", "walking"],
		"work": ["use_item", "interact"],
		"death": ["death_a", "death"],
	}
	for candidate: String in aliases.get(logical, []):
		for clip: String in names:
			var name_lower: String = clip.to_lower().get_file().get_slice("|", clip.count("|"))
			if name_lower == candidate:
				return StringName(clip)
	return &""

static func _normalized_bone_name(value: String) -> String:
	return value.to_lower().replace(".", "").replace("_", "").replace("-", "").replace(" ", "")


static func hand_bone(skeleton: Skeleton3D, side: String) -> int:
	if skeleton == null or not side in ["r", "l"]:
		return -1
	var wanted: String = "handslot" + side
	for index: int in range(skeleton.get_bone_count()):
		if _normalized_bone_name(skeleton.get_bone_name(index)) == wanted:
			return index
	return -1


static func attach_item(skeleton: Skeleton3D, side: String, item: Node3D) -> BoneAttachment3D:
	var index: int = hand_bone(skeleton, side)
	if index < 0 or item == null or item.get_parent() != null:
		return null
	var attachment := BoneAttachment3D.new()
	attachment.name = "CrownHand_" + side
	skeleton.add_child(attachment)
	attachment.bone_name = skeleton.get_bone_name(index)
	attachment.bone_idx = index
	attachment.add_child(item)
	return attachment


static func fit_unit(wrapper: Node3D, target_height: float) -> bool:
	# KayKit rigs face +Z, matching Unit._face(). Keep the rig's
	# horizontal origin, rather than shifting it to an asymmetric weapon.
	var bounds: AABB = mesh_bounds(wrapper)
	if bounds.size.y <= 0.001 or target_height <= 0.001:
		return false
	var factor: float = target_height / bounds.size.y
	if not is_finite(factor) or factor < 0.01 or factor > 100.0:
		return false
	wrapper.scale = Vector3.ONE * factor
	wrapper.position.y = -bounds.position.y * factor
	return true


static func unit_model(unit_id: StringName, mounted: bool = false) -> Node3D:
	var profile: Dictionary = unit_profile(unit_id, mounted)
	if profile.is_empty():
		return null
	var model: Node3D = _instantiate_art(String(profile["model"]))
	if model == null:
		return null
	var wrapper := Node3D.new()
	wrapper.add_child(model)
	var skeleton: Skeleton3D = find_skeleton(model)
	var player: AnimationPlayer = find_player(model)
	var clips: Dictionary = resolve_unit_clips(player)
	if skeleton == null or not clips.has("idle") or not clips.has("walk"):
		wrapper.free()
		return null
	if bool(profile.get("work", false)) and not clips.has("work"):
		wrapper.free()
		return null
	if not fit_unit(wrapper, float(profile["height"])):
		wrapper.free()
		return null
	# All required equipment must be available. Fall back to the original
	# armed rig, not an incomplete/unarmed replacement.
	for gear: Dictionary in profile["gear"]:
		var item: Node3D = _instantiate_art(String(gear["path"]))
		if item == null:
			wrapper.free()
			return null
		item.scale *= float(gear.get("scale", 1.0))
		item.position += Vector3(gear.get("offset", Vector3.ZERO))
		if attach_item(skeleton, String(gear["slot"]), item) == null:
			item.free()
			wrapper.free()
			return null
	wrapper.set_meta("crown_unit", true)
	return wrapper

# Landscape art stays purely decorative. Never add a collider, navigation
# source or gameplay resource to a model imported from an asset pack.
const NATURE_PROFILES := {
	&"tree": {
		"height": 4.67, "width": 2.8,
		"models": ["medieval/decoration/nature/tree_single_A.gltf", "medieval/decoration/nature/tree_single_B.gltf",
			"kenney_survival/tree.glb", "kenney_survival/tree-tall.glb"],
		"marsh": ["kenney_survival/tree-autumn.glb", "kenney_survival/tree-autumn-tall.glb"],
		"glacier": ["kenney_platformer/tree-snow.glb", "kenney_platformer/tree-pine-snow.glb"],
	},
	&"pine_tree": {
		"height": 5.0, "width": 2.8,
		"models": ["kenney_platformer/tree-pine.glb", "kenney_platformer/tree-pine-small.glb"],
		"glacier": ["kenney_platformer/tree-pine-snow.glb", "kenney_platformer/tree-pine-snow-small.glb"],
	},
	&"rock": {
		"height": 0.8, "width": 1.2,
		"models": ["medieval/decoration/nature/rock_single_A.gltf", "medieval/decoration/nature/rock_single_B.gltf",
			"medieval/decoration/nature/rock_single_C.gltf", "medieval/decoration/nature/rock_single_D.gltf",
			"medieval/decoration/nature/rock_single_E.gltf", "kenney_survival/rock-a.glb",
			"kenney_survival/rock-b.glb", "kenney_survival/rock-c.glb"],
		"desert": ["kenney_survival/rock-sand-a.glb", "kenney_survival/rock-sand-b.glb",
			"kenney_survival/rock-sand-c.glb"],
	},
	&"grass": {
		"height": 0.38, "width": 0.7,
		"models": ["kenney_survival/grass.glb", "kenney_survival/grass-large.glb"],
	},
}


static func nature_candidates(kind: StringName, climate: String, position: Vector3) -> Array[String]:
	var profile: Dictionary = NATURE_PROFILES.get(kind, {})
	var result: Array[String] = []
	if profile.is_empty():
		return result
	# A snow-covered tree must not silently become a summer tree, and a
	# desert rock must not become a lush prop. Missing climate-specific
	# artwork instead falls back to the original climate-aware geometry.
	var paths: Array = profile.get(climate, profile.get("models", []))
	if paths.is_empty():
		return result
	# Stable cosmetic variation without consuming the simulation RNG.
	var variation: int = posmod(floori(position.x * 10.0) * 73856093 + floori(position.z * 10.0) * 19349663, paths.size())
	for i: int in range(paths.size()):
		result.append(String(paths[(variation + i) % paths.size()]))
	return result


static func _is_pure_visual(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D or node is NavigationObstacle3D or node is NavigationRegion3D or node is NavigationLink3D:
		return false
	if node.get_script() != null or node.is_in_group(&"navmesh_source") or node.is_in_group(&"trees"):
		return false
	for child: Node in node.get_children():
		if not _is_pure_visual(child):
			return false
	return true


static func fit_nature(wrapper: Node3D, height: float, width: float) -> bool:
	var bounds: AABB = mesh_bounds(wrapper)
	if minf(bounds.size.x, minf(bounds.size.y, bounds.size.z)) <= 0.001 or minf(height, width) <= 0.001:
		return false
	var factor: float = minf(height / bounds.size.y, width / maxf(bounds.size.x, bounds.size.z))
	if not is_finite(factor) or factor < 0.001 or factor > 100.0:
		return false
	var center: Vector3 = bounds.get_center()
	wrapper.scale = Vector3.ONE * factor
	wrapper.position = Vector3(-center.x * factor, -bounds.position.y * factor, -center.z * factor)
	return true


static func nature_model(kind: StringName, climate: String, position: Vector3, scale: float = 1.0) -> Node3D:
	if not is_finite(scale) or scale <= 0.0:
		return null
	var profile: Dictionary = NATURE_PROFILES.get(kind, {})
	if profile.is_empty():
		return null
	for path: String in nature_candidates(kind, climate, position):
		var imported: Node3D = _instantiate_art(path)
		if imported == null:
			continue
		if not _is_pure_visual(imported):
			imported.free()
			continue
		var wrapper := Node3D.new()
		wrapper.name = "CrownNature"
		wrapper.add_child(imported)
		if not fit_nature(wrapper, float(profile["height"]) * scale, float(profile["width"]) * scale):
			wrapper.free()
			continue
		wrapper.set_meta("crown_nature_path", path)
		return wrapper
	return null
