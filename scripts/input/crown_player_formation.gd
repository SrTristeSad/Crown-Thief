extends RefCounted
## Player-selected destination layouts. Commands carry the mode through
## the existing serialized CommandBus, not a local UI-only simulation.
const MODES: Array[StringName] = [&"classic", &"line", &"column", &"mixed"]
const MAX_MEMBERS := 64
const SPACING := 2.0
const ROW_SPACING := 2.5


static func valid_mode(mode: StringName) -> bool:
	return MODES.has(mode)


static func _row(entries: Array, width: int, first_depth: float) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for i: int in range(entries.size()):
		@warning_ignore("integer_division")
		var row: int = i / width
		var column: int = i % width
		var count: int = mini(width, entries.size() - row * width)
		slots.append({"unit": entries[i], "offset": Vector2((float(column) - float(count - 1) * 0.5) * SPACING, first_depth - float(row) * ROW_SPACING)})
	return slots


static func _role(unit: Unit) -> StringName:
	if unit.can_build():
		return &"support"
	if unit.is_siege():
		return &"ram" if unit.data.get("siege_kind", &"") == &"ram" else &"artillery"
	match unit.get_archetype():
		FactionDB.ARCH_RANGED:
			return &"ranged"
		FactionDB.ARCH_CAVALRY:
			return &"flank"
		_:
			return &"front"


static func offsets(units: Array[Unit], mode: StringName) -> Array[Dictionary]:
	var layout: Array[Dictionary] = []
	if units.is_empty() or units.size() > MAX_MEMBERS or mode == &"classic" or not valid_mode(mode):
		return layout
	if mode == &"line":
		layout = _row(units, 12, 0.0)
	elif mode == &"column":
		layout = _row(units, 2, 0.0)
	else:
		var groups: Dictionary = {&"front": [], &"ram": [], &"ranged": [], &"artillery": [], &"support": [], &"flank": []}
		for unit: Unit in units:
			groups[_role(unit)].append(unit)
		var depth: float = 0.0
		var widest: float = 0.0
		for role: StringName in [&"front", &"ram", &"ranged", &"artillery", &"support"]:
			var group: Array = groups[role]
			if group.is_empty():
				continue
			var row_slots: Array[Dictionary] = _row(group, 8, -depth)
			layout.append_array(row_slots)
			depth += ceili(float(group.size()) / 8.0) * ROW_SPACING
			widest = maxf(widest, float(mini(group.size(), 8) - 1) * SPACING * 0.5)
		var flanks: Array = groups[&"flank"]
		for i: int in range(flanks.size()):
			var side: float = -1.0 if i % 2 == 0 else 1.0
			@warning_ignore("integer_division")
			var row: int = i / 2
			layout.append({"unit": flanks[i], "offset": Vector2(side * (widest + SPACING), -float(row) * ROW_SPACING)})
	# Center the layout so a click describes its middle, not its first row.
	var mean := Vector2.ZERO
	for entry: Dictionary in layout:
		mean += entry["offset"]
	mean /= float(layout.size())
	for entry: Dictionary in layout:
		entry["offset"] = Vector2(entry["offset"]) - mean
	return layout


static func plan(actors: Array[Node], destination: Vector3, mode: StringName) -> Array[Dictionary]:
	if mode == &"classic" or not valid_mode(mode) or not destination.is_finite() or not NavSystem.is_ready_for_queries():
		return []
	var units: Array[Unit] = []
	var seen: Dictionary = {}
	var center := Vector3.ZERO
	for node: Node in actors:
		if not is_instance_valid(node) or not node is Unit or node.dead or seen.has(node.get_instance_id()):
			continue
		seen[node.get_instance_id()] = true
		units.append(node)
		center += node.global_position
	if units.is_empty() or units.size() > MAX_MEMBERS:
		return []
	center /= float(units.size())
	var forward: Vector3 = destination - center
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.01 else Vector3.FORWARD
	var right := Vector3(forward.z, 0.0, -forward.x)
	var layout: Array[Dictionary] = offsets(units, mode)
	for shift: Vector2 in [Vector2.ZERO, Vector2(2, 0), Vector2(-2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(4, 0), Vector2(-4, 0)]:
		var result: Array[Dictionary] = []
		var used: Array[Vector3] = []
		for entry: Dictionary in layout:
			var offset: Vector2 = entry["offset"] + shift
			var raw: Vector3 = destination + right * offset.x + forward * offset.y
			var point := Vector3(roundf(raw.x), 0, roundf(raw.z))
			if not NavSystem.area_inside_grid(point, Vector2.ONE) or not NavSystem.has_line_of_sight(point, point):
				break
			var separated: bool = true
			for other: Vector3 in used:
				if other.distance_squared_to(point) < 1.44:
					separated = false
					break
			if not separated:
				break
			used.append(point)
			result.append({"unit": entry["unit"], "point": point})
		if result.size() != layout.size():
			continue
		var reachable: bool = true
		for entry: Dictionary in result:
			var unit: Unit = entry["unit"]
			if NavSystem.find_path(unit.global_position, entry["point"]).is_empty():
				reachable = false
				break
		if reachable:
			return result
	return []


static func march_speed(layout: Array[Dictionary]) -> float:
	# Match the existing AI formation convention: sample the slowest
	# mobile member at order time. Immobile/stunned members must not
	# make every other member stop. Each actor still applies its own
	# current speed modifiers and can react to combat independently.
	var slowest: float = INF
	var mobile: int = 0
	for entry: Dictionary in layout:
		var node: Variant = entry.get("unit")
		if not is_instance_valid(node) or not node is Unit or node.dead:
			continue
		var speed: float = node.get_effective_move_speed()
		if not is_finite(speed) or speed <= 0.1:
			continue
		mobile += 1
		slowest = minf(slowest, speed)
	return slowest if mobile >= 2 else 0.0
