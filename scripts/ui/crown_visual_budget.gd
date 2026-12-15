extends RefCounted
## Presentation-only quality policy. Never read by movement, damage,
## AI, resource collection, save-game state or lockstep checksums.
const FULL := 0
const REDUCED := 1
const DISTANT := 2
const OUTSIDE := 3
const FULL_DISTANCE := 46.0
const REDUCED_DISTANCE := 82.0
const HYSTERESIS := 5.0
const SCREEN_MARGIN := 128.0
const GROUP_PREFIX := "crown_cosmetic_"
const CAPS: Dictionary = {
	&"trail": 64,
	&"hit": 96,
	&"arrow": 48,
	&"muzzle": 40,
	&"build": 16,
	&"siege_stone": 24,
	&"wreck": 16,
	&"damage_number": 96,
	&"power": 24,
}


static func tier_from_view(distance: float, in_view: bool, visible: bool, selected: bool, enabled: bool, previous: int = FULL) -> int:
	if not visible:
		return OUTSIDE
	if not enabled:
		return FULL
	if not in_view:
		return OUTSIDE
	if selected:
		return FULL
	var near_limit: float = FULL_DISTANCE + HYSTERESIS if previous == FULL else FULL_DISTANCE - HYSTERESIS
	var middle_limit: float = REDUCED_DISTANCE + HYSTERESIS if previous <= REDUCED else REDUCED_DISTANCE - HYSTERESIS
	if distance <= near_limit:
		return FULL
	if distance <= middle_limit:
		return REDUCED
	return DISTANT


static func tier_for(point: Vector3, camera: Camera3D, visible: bool = true, selected: bool = false, previous: int = FULL) -> int:
	if not point.is_finite() or not visible:
		return OUTSIDE
	if not SettingsState.adaptive_visuals or not is_instance_valid(camera):
		return FULL
	var viewport: Viewport = camera.get_viewport()
	if viewport == null:
		return FULL
	var in_view: bool = false
	# Padded screen bounds keep tall units/trees and near-edge shadows
	# from flickering as the camera moves. The engine still does culling.
	if not camera.is_position_behind(point):
		in_view = viewport.get_visible_rect().grow(SCREEN_MARGIN).has_point(camera.unproject_position(point))
	return tier_from_view(camera.global_position.distance_to(point), in_view, visible, selected, true, previous)


static func animation_interval(tier: int) -> float:
	match tier:
		REDUCED:
			return 1.0 / 15.0
		DISTANT:
			return 1.0 / 8.0
		OUTSIDE:
			return INF
		_:
			return 0.0


static func apply_animation_tier(player: AnimationPlayer, tier: int, original_callback: int, original_active: bool) -> void:
	if not is_instance_valid(player):
		return
	if tier == OUTSIDE:
		# Disable track evaluation without destroying the rig or changing
		# the current animation. Resume it when returning into view.
		player.active = false
		return
	player.callback_mode_process = original_callback if tier == FULL else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.active = original_active


static func capture_shadows(root: Node) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	_collect_shadows(root, records)
	return records


static func _collect_shadows(node: Node, records: Array[Dictionary]) -> void:
	if not is_instance_valid(node):
		return
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		records.append({"mesh": node, "mode": node.cast_shadow})
	for child: Node in node.get_children():
		_collect_shadows(child, records)


static func set_shadows(records: Array[Dictionary], enabled: bool) -> void:
	for record: Dictionary in records:
		var node: Variant = record.get("mesh")
		if is_instance_valid(node) and (node is MeshInstance3D or node is MultiMeshInstance3D):
			node.cast_shadow = record["mode"] if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func cap_for(kind: StringName) -> int:
	return int(CAPS.get(kind, 0))


static func effect_allowed_at_tier(kind: StringName, tier: int) -> bool:
	if tier == OUTSIDE or cap_for(kind) <= 0:
		return false
	if kind == &"trail":
		return tier == FULL
	if kind in [&"muzzle", &"arrow", &"siege_stone", &"wreck"]:
		return tier <= REDUCED
	return true


static func can_spawn(parent: Node, point: Vector3, kind: StringName) -> bool:
	if not is_instance_valid(parent) or not parent.is_inside_tree() or not point.is_finite() or DisplayServer.get_name().to_lower() == "headless":
		return false
	var maximum: int = cap_for(kind)
	if maximum <= 0:
		return false
	var viewport: Viewport = parent.get_viewport()
	var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
	if not effect_allowed_at_tier(kind, tier_for(point, camera)):
		return false
	return parent.get_tree().get_node_count_in_group(StringName(GROUP_PREFIX + String(kind))) < maximum


static func track_effect(node: Node, kind: StringName) -> void:
	if not is_instance_valid(node):
		return
	node.add_to_group(StringName(GROUP_PREFIX + String(kind)))
	# Short-lived cosmetic meshes should not enter the shadow pass.
	set_shadows(capture_shadows(node), false)
