extends RefCounted
## Limited defensive front, not a closed enclosure. A straight line
## faces the opponent, with a central gate and open flanks.
const Barrier = preload("res://scripts/maps/crown_barriers.gd")
const CLOSE_RADIUS := 10.0
const REOPEN_RADIUS := 15.0
const SEGMENT_LENGTH := 4.0
const EMPTY := 0
const OWN := 1
const PENDING := 2
const BLOCKED := 3


static func profile(difficulty: StringName) -> Dictionary:
	match difficulty:
		&"easy":
			return {"at": 240.0, "half": 1, "buffer": 200}
		&"hard":
			return {"at": 150.0, "half": 2, "buffer": 150}
		_:
			return {"at": 180.0, "half": 1, "buffer": 180}


static func slots_at(center: Vector3, north_south: bool, half: int) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	var gate_id: StringName = &"gate_ns" if north_south else &"gate"
	var wall_id: StringName = &"wall_ns" if north_south else &"wall"
	var tangent := Vector3.BACK if north_south else Vector3.RIGHT
	center = Barrier.snap_position(center)
	slots.append({"id": gate_id, "position": center})
	for n: int in range(1, clampi(half, 1, 2) + 1):
		for side: float in [-1.0, 1.0]:
			slots.append({"id": wall_id, "position": center + tangent * SEGMENT_LENGTH * float(n) * side})
	return slots


static func slot_status(tree: SceneTree, team: int, slot: Dictionary) -> int:
	var id: StringName = slot["id"]
	var pos: Vector3 = slot["position"]
	var fp: Vector2 = FactionDB.building(id).footprint
	var area: Rect2 = Barrier.rect_at(pos, fp)
	if not NavSystem.area_inside_grid(pos, fp):
		return BLOCKED
	var matched: bool = false
	for node in tree.get_nodes_in_group("buildings"):
		if not is_instance_valid(node) or not node is Building or node.dead:
			continue
		var building: Building = node
		if not area.intersects(Barrier.rect_at(building.global_position, building.get_footprint())):
			continue
		if building.team == team and building.get_building_id() == id and building.global_position.distance_squared_to(pos) < 0.01:
			matched = true
		else:
			return BLOCKED
	if matched:
		return OWN
	var pending: bool = false
	for node in tree.get_nodes_in_group("units"):
		if not is_instance_valid(node) or not node is Unit or node.dead:
			continue
		var unit: Unit = node
		var other_id: StringName = unit.pending_structure_id()
		if other_id == &"":
			continue
		var other: Dictionary = FactionDB.building(other_id)
		if other.is_empty():
			continue
		var other_pos: Vector3 = unit.pending_structure_position()
		if not area.intersects(Barrier.rect_at(other_pos, other.footprint)):
			continue
		if unit.team == team and other_id == id and other_pos.distance_squared_to(pos) < 0.01:
			pending = true
		else:
			return BLOCKED
	if pending:
		return PENDING
	# Check the interior only; the margins of adjacent wall segments
	# intentionally touch in the navigation grid.
	if not NavSystem.construction_site_clear(pos, fp):
		return BLOCKED
	return EMPTY


static func choose_layout(tree: SceneTree, team: int, home: Vector3, enemy: Vector3, half: int) -> Array[Dictionary]:
	var best: Array[Dictionary] = []
	var delta: Vector3 = enemy - home
	delta.y = 0.0
	if delta.length() < 28.0 or not NavSystem.is_ready_for_queries():
		return best
	var ns: bool = absf(delta.x) >= absf(delta.z)
	var normal := Vector3(signf(delta.x), 0, 0) if ns else Vector3(0, 0, signf(delta.z))
	var tangent := Vector3.BACK if ns else Vector3.RIGHT
	var best_matches: int = -1
	for distance: float in [12.0, 16.0, 20.0, 24.0]:
		if distance > delta.dot(normal) * 0.55:
			continue
		for offset: float in [0.0, 4.0, -4.0, 8.0, -8.0]:
			var center: Vector3 = Barrier.snap_position(home + normal * distance + tangent * offset)
			var candidate: Array[Dictionary] = slots_at(center, ns, half)
			var legal: bool = true
			var matches: int = 0
			for slot: Dictionary in candidate:
				var status: int = slot_status(tree, team, slot)
				if status == BLOCKED:
					legal = false
					break
				if status == OWN or status == PENDING:
					matches += 1
			if not legal:
				continue
			# Both ends retain at least a local free space. This prevents
			# intentionally joining the front to the map boundary.
			for side: float in [-1.0, 1.0]:
				var flank: Vector3 = center + tangent * (float(half) * SEGMENT_LENGTH + 4.0) * side
				if not NavSystem.area_inside_grid(flank, Vector2(2, 2)) or not NavSystem.has_line_of_sight(flank, flank):
					legal = false
					break
			if legal and matches > best_matches:
				best = candidate
				best_matches = matches
	return best


static func gate_order(gate: Building, enemy: Player) -> int:
	# -1: no change; 0: close; 1: open. The 5m hysteresis avoids
	# repeatedly opening/closing at a single distance threshold.
	if not is_instance_valid(gate) or not gate.is_gate() or gate.dead or gate.under_construction:
		return -1
	var nearest: float = INF
	if enemy != null:
		for node in enemy.units:
			if not is_instance_valid(node) or not node is Unit or node.dead or not node.can_attack():
				continue
			nearest = minf(nearest, gate.global_position.distance_to(node.global_position))
	if gate.gate_open and nearest <= CLOSE_RADIUS:
		return 0
	if not gate.gate_open and nearest >= REOPEN_RADIUS:
		return 1
	return -1
