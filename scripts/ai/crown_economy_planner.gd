extends RefCounted
## AI economy. Existing collection, gold deposits and costs remain authoritative.

static func worker_cap(difficulty: StringName) -> int:
	match difficulty:
		&"easy":
			return 4
		&"hard":
			return 8
		_:
			return 6


static func worker_target(capacity: int, difficulty: StringName) -> int:
	return clampi(capacity + 1, 2, worker_cap(difficulty))


static func workers(player: Player) -> Array[Unit]:
	var result: Array[Unit] = []
	if player == null:
		return result
	for node in player.units:
		if is_instance_valid(node) and node is Unit and not node.dead and node.team == player.team and node.can_build():
			result.append(node)
	return result


static func sources(player: Player) -> Array[Building]:
	var result: Array[Building] = []
	if player == null:
		return result
	for node in player.buildings:
		if is_instance_valid(node) and node is Building and node.team == player.team and node.is_harvest_source():
			result.append(node)
	return result


static func capacity(player: Player, projected: bool = true) -> int:
	var total: int = 0
	if player == null:
		return total
	for node in player.buildings:
		if not is_instance_valid(node) or not node is Building or node.dead or node.team != player.team:
			continue
		if node.is_harvest_source() or (projected and node.is_economy()):
			total += node.harvest_worker_capacity()
	if projected:
		for worker: Unit in workers(player):
			var pending: Dictionary = FactionDB.building(worker.pending_structure_id())
			if pending.get("kind", &"") == FactionDB.KIND_ECONOMY:
				total += int(pending.get("harvest_capacity", 0))
	return total


static func recovery_needed(projected: int, peak: int) -> bool:
	return projected < (2 if peak >= 2 else 1)


static func route_length(from: Vector3, to: Vector3) -> float:
	if not NavSystem.is_ready_for_queries():
		return from.distance_to(to)
	if NavSystem.has_line_of_sight(from, to):
		return from.distance_to(to)
	var path: Array[Vector3] = NavSystem.find_path(from, to)
	if path.is_empty():
		return INF
	var total: float = 0.0
	var previous: Vector3 = from
	for point: Vector3 in path:
		total += previous.distance_to(point)
		previous = point
	return total


static func yield_estimate(worker: Unit, source: Building, keep: Building) -> float:
	if not is_instance_valid(worker) or not is_instance_valid(source) or not is_instance_valid(keep):
		return 0.0
	if not source.can_accept_harvester(worker) or source.team != worker.team or keep.team != worker.team or keep.dead or keep.under_construction:
		return 0.0
	var speed: float = worker.get_effective_move_speed()
	var rate: float = source.harvest_gold_per_second()
	if speed <= 0.1 or rate <= 0.0:
		return 0.0
	var cargo: float = float(Unit.HARVEST_CARGO_CAPACITY)
	# The centres are blocked by the buildings. Snapping AStar endpoints
	# at their centres can choose the far side and invent a detour.
	# Estimate real trips between free cells inside interaction range.
	var source_points: Array[Vector3] = interaction_points(source, Unit.HARVEST_RANGE)
	var keep_points: Array[Vector3] = interaction_points(keep, Unit.HARVEST_DROPOFF_RANGE)
	var best_time: float = INF
	for gather: Vector3 in source_points:
		var initial: float = route_length(worker.global_position, gather)
		if not is_finite(initial):
			continue
		for deposit: Vector3 in keep_points:
			var trip: float = route_length(gather, deposit)
			if not is_finite(trip):
				continue
			best_time = minf(best_time, cargo / rate + 2.0 * trip / speed + initial / (2.0 * speed))
	return cargo / best_time if is_finite(best_time) and best_time > 0.0 else 0.0


static func interaction_points(building: Building, reach: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var fp: Vector2 = building.get_footprint()
	var radius: float = maxf(fp.x, fp.y) * 0.5 + reach
	var center: Vector3 = building.global_position
	for direction: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var raw: Vector3 = center + direction * floorf(radius)
		var point := Vector3(roundf(raw.x), 0, roundf(raw.z))
		var planar_center := Vector3(center.x, 0, center.z)
		if point.distance_to(planar_center) > radius + 0.01:
			continue
		if NavSystem.is_ready_for_queries() and not NavSystem.has_line_of_sight(point, point):
			continue
		if not points.has(point):
			points.append(point)
	return points


static func best_source(worker: Unit, options: Array[Building], keep: Building) -> Building:
	var best: Building = null
	var best_rate: float = 0.0
	for source: Building in options:
		var rate: float = yield_estimate(worker, source, keep)
		if rate > best_rate:
			best_rate = rate
			best = source
	return best


static func repair_priority(building: Building) -> int:
	if not is_instance_valid(building) or building.dead or building.under_construction or building.hp >= building.max_hp:
		return 0
	var ratio: float = float(building.hp) / float(maxi(1, building.max_hp))
	if building.is_keep() and ratio <= 0.75:
		return 3
	if (building.is_economy() or building.is_producer() or building.is_defense() or building.is_fortification()) and ratio <= 0.55:
		return 2
	return 1 if ratio <= 0.80 else 0


static func repair_score(worker: Unit, building: Building) -> float:
	var priority: int = repair_priority(building)
	if priority == 0:
		return -INF
	var distance: float = route_length(worker.global_position, building.global_position)
	if not is_finite(distance):
		return -INF
	return float(priority) * 100.0 + (1.0 - float(building.hp) / float(maxi(1, building.max_hp))) * 20.0 - distance * 0.25
