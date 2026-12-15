extends RefCounted
## Bounded, deterministic formations for AI attack waves. Each actor
## retains its own collision, pathfinder, attacks and health.

const SPACING := 2.4
const ROW_SPACING := 2.8
const MAX_COLUMNS := 5
const BREACH_LANE_HALF_WIDTH := 3.0
const MAX_MEMBERS := 24
const MIN_MEMBERS := 4
const LOCAL_RADIUS := 32.0
const ARRIVAL_RADIUS := 1.8
const PHASE_RALLY := 1
const PHASE_APPROACH := 2


static func role(unit: Unit) -> StringName:
	if unit.is_siege():
		return &"ram" if unit.data.get("siege_kind", &"") == &"ram" else &"artillery"
	match unit.get_archetype():
		FactionDB.ARCH_RANGED:
			return &"ranged"
		FactionDB.ARCH_CAVALRY:
			return &"flank"
		_:
			return &"front"


static func eligible(unit: Unit, home: Vector3) -> bool:
	return is_instance_valid(unit) and not unit.dead and unit.can_attack() and not unit.can_build() and unit.state == Unit.STATE_IDLE and unit.get_effective_move_speed() > 0.1 and unit.global_position.distance_to(home) <= LOCAL_RADIUS and not unit.has_meta("temporary_summon") and not unit.has_meta("mirage_decoy")


static func slots(units: Array[Unit], breach_lane: bool = false) -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	var groups: Dictionary = {&"front": [], &"ram": [], &"ranged": [], &"artillery": [], &"flank": []}
	var present: Dictionary = {}
	for unit: Unit in units:
		if not is_instance_valid(unit):
			continue
		var kind: StringName = role(unit)
		groups[kind].append(unit)
		present[kind] = true
	if units.size() < MIN_MEMBERS or present.size() < 2 or groups[&"front"].is_empty():
		return output
	# A dedicated central approach is only useful if there is a ram.
	# Catapult-only and ordinary field formations keep the old layout.
	var lane: bool = breach_lane and not groups[&"ram"].is_empty()
	var depth: float = 0.0
	var widest: float = 0.0
	for kind: StringName in [&"front", &"ram", &"ranged", &"artillery"]:
		var group: Array = groups[kind]
		if group.is_empty():
			continue
		# Rams advance in single file. Infantry and ranged troops form
		# two wings instead of occupying the central siege approach.
		var row_width: int = 1 if lane and kind == &"ram" else MAX_COLUMNS
		var row_count: int = ceili(float(group.size()) / float(row_width))
		for row: int in range(row_count):
			var columns: int = mini(row_width, group.size() - row * row_width)
			for col: int in range(columns):
				var lateral: float = (float(col) - float(columns - 1) * 0.5) * SPACING
				if lane and kind in [&"front", &"ranged"]:
					# Alternate the extra member of an odd row between
					# wings, keeping the lane centred on the objective.
					var left_count: int = ceili(float(columns) * 0.5) if row % 2 == 0 else floori(float(columns) * 0.5)
					if col < left_count:
						lateral = -(BREACH_LANE_HALF_WIDTH + float(left_count - col - 1) * SPACING)
					else:
						lateral = BREACH_LANE_HALF_WIDTH + float(col - left_count) * SPACING
				widest = maxf(widest, absf(lateral))
				output.append({"unit": group[row * row_width + col], "role": kind, "offset": Vector2(lateral, -depth - float(row) * ROW_SPACING), "breach_lane": lane})
		depth += float(row_count) * ROW_SPACING
	var flanks: Array = groups[&"flank"]
	for i: int in range(flanks.size()):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var rear: float = float(i / 2) * ROW_SPACING
		output.append({"unit": flanks[i], "role": &"flank", "offset": Vector2(side * (widest + SPACING), -rear), "breach_lane": lane})
	# Center the complete formation around its anchor without changing the
	# relative front/rear order. Artillery never occupies the infantry row.
	var min_depth: float = 0.0
	var max_depth: float = 0.0
	for entry: Dictionary in output:
		var offset: Vector2 = entry["offset"]
		min_depth = minf(min_depth, offset.y)
		max_depth = maxf(max_depth, offset.y)
	var middle: float = (min_depth + max_depth) * 0.5
	for entry: Dictionary in output:
		var offset: Vector2 = entry["offset"]
		offset.y -= middle
		entry["offset"] = offset
	return output


static func point_at(anchor: Vector3, forward: Vector3, offset: Vector2) -> Vector3:
	var right := Vector3(forward.z, 0, -forward.x)
	var point: Vector3 = anchor + right * offset.x + forward * offset.y
	return Vector3(roundf(point.x), 0.0, roundf(point.z))


static func _valid_points(layout: Array[Dictionary], anchor: Vector3, forward: Vector3, start_key: String) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for entry: Dictionary in layout:
		var unit: Unit = entry["unit"]
		var point: Vector3 = point_at(anchor, forward, entry["offset"])
		if not NavSystem.area_inside_grid(point, Vector2(2, 2)) or not NavSystem.has_line_of_sight(point, point):
			return []
		for other: Vector3 in result:
			if point.distance_squared_to(other) < 2.25:
				return []
		var origin: Vector3 = unit.global_position if start_key.is_empty() else entry[start_key]
		if NavSystem.find_path(origin, point).is_empty():
			return []
		result.append(point)
	return result


static func plan(units: Array[Unit], home: Vector3, objective: Vector3, objective_radius: float, breach_lane: bool = false) -> Array[Dictionary]:
	if not NavSystem.is_ready_for_queries():
		return []
	var direction: Vector3 = objective - home
	direction.y = 0.0
	var distance: float = direction.length()
	if distance < 35.0:
		return []
	var forward: Vector3 = direction.normalized()
	var right := Vector3(forward.z, 0, -forward.x)
	var layout: Array[Dictionary] = slots(units, breach_lane)
	if layout.is_empty():
		return []
	var forward_extent: float = 0.0
	for entry: Dictionary in layout:
		var offset: Vector2 = entry["offset"]
		forward_extent = maxf(forward_extent, absf(offset.y))
	var rally: Array[Vector3] = []
	var rally_anchor := Vector3.ZERO
	# Bounded candidate search; an unavailable formation falls back to
	# ordinary attack orders, not a forced move through an obstruction.
	for along: float in [10.0, 14.0, 18.0, 22.0]:
		if along + forward_extent >= distance * 0.5:
			continue
		for lateral: float in [0.0, 5.0, -5.0, 10.0, -10.0]:
			var anchor: Vector3 = home + forward * along + right * lateral
			rally = _valid_points(layout, anchor, forward, "")
			if not rally.is_empty():
				rally_anchor = anchor
				break
		if not rally.is_empty():
			break
	if rally.is_empty():
		return []
	for i: int in range(layout.size()):
		layout[i]["rally"] = rally[i]
	var approach: Array[Vector3] = []
	var stand_off: float = maxf(12.0, objective_radius + forward_extent + 5.0)
	for extra: float in [0.0, 4.0, 8.0]:
		var along: float = distance - stand_off - extra
		if along <= 0.0:
			continue
		for lateral: float in [0.0, 5.0, -5.0, 10.0, -10.0]:
			var anchor: Vector3 = home + forward * along + right * lateral
			if (anchor - rally_anchor).dot(forward) < 7.0:
				continue
			approach = _valid_points(layout, anchor, forward, "rally")
			if not approach.is_empty():
				break
		if not approach.is_empty():
			break
	if approach.is_empty():
		return []
	for i: int in range(layout.size()):
		layout[i]["approach"] = approach[i]
	return layout


static func march_speed(layout: Array[Dictionary]) -> float:
	var speed: float = INF
	for entry: Dictionary in layout:
		var node: Variant = entry.get("unit")
		if is_instance_valid(node) and node is Unit and not node.dead:
			var value: float = node.get_effective_move_speed()
			if value > 0.1:
				speed = minf(speed, value)
	return speed if is_finite(speed) else 0.0


static func phase_timeout(layout: Array[Dictionary], key: String, speed: float) -> float:
	var longest: float = 0.0
	for entry: Dictionary in layout:
		var node: Variant = entry.get("unit")
		if is_instance_valid(node) and node is Unit and not node.dead:
			longest = maxf(longest, node.global_position.distance_to(entry[key]))
	return clampf(longest / maxf(speed, 0.5) + 7.0, 10.0, 32.0)
