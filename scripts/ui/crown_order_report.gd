extends RefCounted
## Read-only presentation of current selected actors and accepted commands.
## No path queries, orders, damage or simulation state are changed here.
const MAX_ACTORS := 32
const MAX_WAYPOINTS := 16
const COLORS: Dictionary = {
	&"move": Color(0.35, 0.76, 1.0, 0.85),
	&"attack_move": Color(1.0, 0.69, 0.23, 0.88),
	&"attack_target": Color(1.0, 0.28, 0.24, 0.88),
	&"harvest": Color(0.40, 0.88, 0.43, 0.85),
	&"repair": Color(0.39, 0.94, 0.88, 0.85),
	&"build_structure": Color(0.99, 0.85, 0.36, 0.85),
	&"rally": Color(0.76, 0.56, 1.0, 0.88),
}


static func _local(actor: Variant, team: int) -> bool:
	return is_instance_valid(actor) and actor is Node3D and "team" in actor and int(actor.team) == team and not ("dead" in actor and actor.dead) and actor.is_visible_in_tree()


static func _visible_target(target: Variant, team: int) -> bool:
	if not is_instance_valid(target) or not target is Node3D or ("dead" in target and target.dead):
		return false
	if "team" in target and int(target.team) == team:
		return true
	return target.is_visible_in_tree() and not ("_in_fog" in target and target._in_fog)


static func _radius(target: Variant) -> float:
	if is_instance_valid(target) and target is Building:
		var fp: Vector2 = target.get_footprint()
		return maxf(fp.x, fp.y) * 0.5 + 0.45
	return 0.85


static func unit_order(unit: Unit, team: int) -> Dictionary:
	if not _local(unit, team):
		return {}
	var kind: StringName = &""
	var destination: Vector3 = unit.move_target
	var target: Variant = null
	var show_path: bool = false
	match unit.state:
		Unit.STATE_MOVE:
			kind = &"move"
			show_path = true
		Unit.STATE_ATTACK_MOVE:
			kind = &"attack_move"
			show_path = true
		Unit.STATE_ATTACK:
			kind = &"attack_target"
			target = unit.target
			if not _visible_target(target, team):
				return {}
			destination = target.global_position
		Unit.STATE_HARVEST:
			kind = &"harvest"
			target = unit._harvest_dropoff if unit._harvest_returning else unit._harvest_target
			if not _local(target, team):
				return {}
			destination = target.global_position
			show_path = true
		Unit.STATE_REPAIR:
			kind = &"repair"
			target = unit._repair_target
			if not _local(target, team):
				return {}
			destination = target.global_position
			show_path = true
		Unit.STATE_BUILD:
			kind = &"build_structure"
			if is_instance_valid(unit._build_spawned):
				target = unit._build_spawned
				if not _local(target, team):
					return {}
				destination = target.global_position
			elif unit.pending_structure_id() != &"":
				destination = unit.pending_structure_position()
				show_path = true
			else:
				return {}
		_:
			return {}
	if not destination.is_finite() or not unit.global_position.is_finite():
		return {}
	var path: Array[Vector3] = []
	if show_path:
		path = unit.remaining_order_path(destination, MAX_WAYPOINTS)
	return {"kind": kind, "origin": unit.global_position, "destination": destination,
		"path": path, "radius": _radius(target), "actor": unit}


static func selected_orders(units: Array, building: Variant, team: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	for node in units:
		if not is_instance_valid(node) or not node is Unit or seen.has(node.get_instance_id()):
			continue
		seen[node.get_instance_id()] = true
		var order: Dictionary = unit_order(node, team)
		if not order.is_empty():
			result.append(order)
		if result.size() >= MAX_ACTORS:
			break
	if result.is_empty() and _local(building, team) and building is Building and building.has_rally and not building.under_construction and (building.is_keep() or building.is_producer()) and building.rally_point.is_finite():
		var path: Array[Vector3] = []
		result.append({"kind": &"rally", "origin": building.global_position, "destination": building.rally_point,
			"path": path, "radius": 1.05, "actor": building})
	return result


static func accepted_feedback(command: Dictionary, result: Dictionary, team: int) -> Dictionary:
	if int(command.get("team", -1)) != team or not bool(result.get("ok", false)) or int(result.get("applied", 0)) <= 0:
		return {}
	var kind := StringName(command.get("kind", ""))
	if not COLORS.has(kind):
		return {}
	var point: Vector3 = CommandBus.deserialize_vector3(command.get("world_pos", []))
	if kind in [&"attack_target", &"harvest", &"repair"]:
		var target: Node = CommandBus.resolve_ref(String(command.get("target_ref", "")))
		if not _visible_target(target, team):
			return {}
		if kind != &"attack_target" and not _local(target, team):
			return {}
		point = target.global_position
	if not point.is_finite():
		return {}
	return {"kind": kind, "point": point, "color": COLORS[kind]}
