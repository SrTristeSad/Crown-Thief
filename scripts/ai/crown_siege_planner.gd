extends RefCounted
const CrownBattlePlanner = preload("res://scripts/ai/crown_battle_planner.gd")
## Bounded siege doctrine for the existing scripted AI. Uses the same
## world-state knowledge as the original AI, not a new scouting system.
const BASE_RADIUS := 48.0
const CORRIDOR_WIDTH := 10.0


static func is_blocking_barrier(building: Building) -> bool:
	return is_instance_valid(building) and not building.dead and building.is_fortification() and not (building.is_gate() and building.gate_open)


static func barriers(enemy: Player, keep: Building) -> Array[Building]:
	var result: Array[Building] = []
	if enemy == null or not is_instance_valid(keep) or keep.dead:
		return result
	for node in enemy.buildings:
		if not is_instance_valid(node) or not node is Building:
			continue
		var building: Building = node
		if is_blocking_barrier(building) and building.global_position.distance_to(keep.global_position) <= BASE_RADIUS:
			result.append(building)
	return result


static func threat_score(defenses: Array[Building]) -> int:
	var score: int = 0
	for building: Building in defenses:
		if is_blocking_barrier(building):
			score += 2 if building.is_gate() else 1
	return score


static func earliest_workshop_time(difficulty: StringName) -> float:
	match difficulty:
		&"easy":
			return 120.0
		&"hard":
			return 75.0
		_:
			return 90.0


static func quotas(difficulty: StringName, score: int) -> Dictionary:
	if score < 2:
		return {}
	match difficulty:
		&"easy":
			return {&"catapult": 1, &"ram": 0}
		&"hard":
			return {&"catapult": 2, &"ram": 1}
		_:
			return {&"catapult": 1, &"ram": 1}


static func choose_breach(origin: Vector3, destination: Vector3, defenses: Array[Building]) -> Building:
	# Rank fortifications near the direct approach corridor. This is a
	# deterministic tactical heuristic, not a complete enclosure solver.
	var start := Vector2(origin.x, origin.z)
	var finish := Vector2(destination.x, destination.z)
	var segment: Vector2 = finish - start
	var length_squared: float = segment.length_squared()
	if length_squared < 0.01:
		return null
	var best: Building = null
	var best_score: float = INF
	for building: Building in defenses:
		if not is_blocking_barrier(building):
			continue
		var p := Vector2(building.global_position.x, building.global_position.z)
		var progress: float = (p - start).dot(segment) / length_squared
		if progress <= 0.0 or progress >= 1.0:
			continue
		var lateral: float = p.distance_to(start + segment * progress)
		if lateral > CORRIDOR_WIDTH:
			continue
		var score: float = lateral * 2.0 + start.distance_to(p) * 0.25
		score += float(building.hp) * 0.012
		if building.is_gate():
			score -= 5.0
		if score < best_score:
			best_score = score
			best = building
	return best


# After the final blocking barrier has fallen, remove completed defensive
# towers on the keep side of the breach before committing to the keep.
# This uses the existing AI world knowledge and does not change fog of war.
static func valid_interior_tower(building: Building, keep: Building, breach: Vector3) -> bool:
	if not is_instance_valid(building) or building.dead or building.under_construction or not is_instance_valid(keep) or keep.dead:
		return false
	if building.team != keep.team or building.get_building_id() != &"tower":
		return false
	var forward: Vector3 = keep.global_position - breach
	forward.y = 0.0
	if forward.length_squared() < 1.0:
		return false
	var delta: Vector3 = building.global_position - breach
	delta.y = 0.0
	return delta.dot(forward.normalized()) >= 0.0 and building.global_position.distance_to(keep.global_position) <= BASE_RADIUS and delta.length() <= BASE_RADIUS


static func choose_interior_tower(enemy: Player, keep: Building, breach: Vector3) -> Building:
	if enemy == null:
		return null
	var best: Building = null
	var best_score: float = INF
	for node in enemy.buildings:
		if not is_instance_valid(node) or not node is Building:
			continue
		var building: Building = node
		if not valid_interior_tower(building, keep, breach):
			continue
		# Nearby defenses first; partially damaged towers are preferred
		# when distances are comparable.
		var score: float = breach.distance_to(building.global_position) + float(building.hp) * 0.012
		if score < best_score:
			best = building
			best_score = score
	return best


# Close protection for siege machines. These distances are game units,
# not changes to weapon range or movement statistics.
const ESCORT_RADIUS := 16.0
const ESCORT_THREAT_RADIUS := 12.0
const ESCORT_OFFSET := 4.0
const MAX_ESCORTS := 4


static func escort_threat(escort: Unit, machine: Unit, enemies: Array[Unit]) -> Unit:
	var best: Unit = null
	var best_score: float = INF
	for enemy: Unit in enemies:
		if not CrownBattlePlanner.valid_enemy(escort, enemy) or not enemy.can_attack() or not enemy.can_attack_target(machine):
			continue
		var distance: float = machine.global_position.distance_to(enemy.global_position)
		if distance > ESCORT_THREAT_RADIUS or escort.global_position.distance_to(enemy.global_position) > ESCORT_RADIUS:
			continue
		var score: float = distance + escort.global_position.distance_to(enemy.global_position) * 0.35
		if enemy.state == Unit.STATE_ATTACK and enemy.target == machine:
			score -= 20.0
		if score < best_score:
			best = enemy
			best_score = score
	return best


static func escort_post(escort: Unit, machine: Unit, objective: Vector3, side: float, occupied: Array[Vector3]) -> Vector3:
	if not NavSystem.is_ready_for_queries():
		return Vector3.INF
	var forward: Vector3 = objective - machine.global_position
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.01 else Vector3.FORWARD
	var right := Vector3(forward.z, 0, -forward.x)
	# Avoid occupying the machine's advance lane; try alternate wing depths
	# if a wall, building or another escort makes the primary post unusable.
	for offset: Vector2 in [Vector2(side * ESCORT_OFFSET, 1.0), Vector2(side * 5.0, -2.0), Vector2(side * 3.0, -3.0)]:
		var point: Vector3 = machine.global_position + right * offset.x + forward * offset.y
		point = Vector3(roundf(point.x), 0.0, roundf(point.z))
		if not NavSystem.area_inside_grid(point, Vector2(2, 2)) or not NavSystem.has_line_of_sight(point, point):
			continue
		var clear: bool = true
		for other: Vector3 in occupied:
			if point.distance_squared_to(other) < 9.0:
				clear = false
				break
		if clear and (escort.global_position.distance_to(point) <= 1.8 or not NavSystem.find_path(escort.global_position, point).is_empty()):
			return point
	return Vector3.INF


# A failed approach is a temporary preference, not a permanent ban.
# Positions survive destruction and reconstruction of the same wall.
const FAILED_APPROACH_SECONDS := 180.0
const FAILED_APPROACH_RADIUS := 12.0
const MAX_FAILED_APPROACHES := 3
const ALTERNATE_CORRIDOR_WIDTH := 28.0
const MAX_ALTERNATE_CHECKS := 8


static func recent_failures(history: Array[Dictionary], now: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in history:
		if now < float(entry["until"]):
			result.append(entry)
	return result


static func remember_failure(history: Array[Dictionary], point: Vector3, now: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = recent_failures(history, now)
	for i: int in range(result.size() - 1, -1, -1):
		var previous: Vector3 = result[i]["point"]
		if previous.distance_to(point) <= FAILED_APPROACH_RADIUS:
			result.remove_at(i)
	result.append({"point": point, "until": now + FAILED_APPROACH_SECONDS})
	while result.size() > MAX_FAILED_APPROACHES:
		result.pop_front()
	return result


static func near_failed_approach(point: Vector3, history: Array[Dictionary]) -> bool:
	for entry: Dictionary in history:
		var previous: Vector3 = entry["point"]
		if previous.distance_to(point) <= FAILED_APPROACH_RADIUS:
			return true
	return false


static func _approach_point(origin: Vector3, building: Building) -> Vector3:
	var centre: Vector3 = building.global_position
	var forward: Vector3 = centre - origin
	forward.y = 0.0
	if forward.length_squared() < 1.0:
		return Vector3.INF
	forward = forward.normalized()
	var right := Vector3(forward.z, 0, -forward.x)
	var footprint: Vector2 = building.get_footprint()
	var radius: float = maxf(footprint.x, footprint.y) * 0.5
	for lateral: float in [0.0, -4.0, 4.0]:
		var raw: Vector3 = centre - forward * (radius + 4.0) + right * lateral
		var point := Vector3(roundf(raw.x), 0, roundf(raw.z))
		if not NavSystem.area_inside_grid(point, Vector2(2, 2)) or not NavSystem.has_line_of_sight(point, point):
			continue
		var path: Array[Vector3] = NavSystem.find_walkable_path(origin, point)
		if not path.is_empty() and path[-1].distance_to(point) <= 1.5:
			return point
	return Vector3.INF


static func choose_adaptive_breach(origin: Vector3, destination: Vector3, defenses: Array[Building], enemy: Player, history: Array[Dictionary], now: float) -> Building:
	var fallback: Building = choose_breach(origin, destination, defenses)
	var failures: Array[Dictionary] = recent_failures(history, now)
	if failures.is_empty() or not NavSystem.is_ready_for_queries():
		return fallback
	var forward: Vector3 = destination - origin
	forward.y = 0.0
	var distance: float = forward.length()
	if distance < 1.0:
		return fallback
	forward = forward.normalized()
	var ranked: Array[Dictionary] = []
	for building: Building in defenses:
		if not is_instance_valid(building) or not is_blocking_barrier(building):
			continue
		var point: Vector3 = building.global_position
		var delta: Vector3 = point - origin
		delta.y = 0.0
		var progress: float = delta.dot(forward)
		var lateral: float = (delta - forward * progress).length()
		if progress <= 0.0 or progress >= distance or lateral > ALTERNATE_CORRIDOR_WIDTH or point.distance_to(destination) > BASE_RADIUS:
			continue
		if near_failed_approach(point, failures):
			continue
		var score: float = delta.length() * 0.25 + lateral * 0.5 + float(building.hp) * 0.012
		if building.is_gate():
			score -= 5.0
		ranked.append({"building": building, "score": score})
	if ranked.is_empty():
		return fallback
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	var towers: Array[Building] = []
	var enemies: Array[Unit] = []
	if enemy != null:
		for node in enemy.buildings:
			if is_instance_valid(node) and node is Building and not node.dead and not node.under_construction and node.get_building_id() == &"tower":
				towers.append(node)
		for node in enemy.units:
			if is_instance_valid(node) and node is Unit and not node.dead and node.can_attack():
				enemies.append(node)
	var enemy_index: Dictionary = CrownBattlePlanner.index_units(enemies)
	var best: Building = null
	var best_score: float = INF
	# Only a bounded shortlist requires path searches and local danger checks.
	for i: int in range(mini(MAX_ALTERNATE_CHECKS, ranked.size())):
		var entry: Dictionary = ranked[i]
		var building: Building = entry["building"]
		var point: Vector3 = _approach_point(origin, building)
		if not point.is_finite():
			continue
		var score: float = float(entry["score"])
		for tower: Building in towers:
			if tower.global_position.distance_to(point) <= 16.0:
				score += 12.0
		score += float(CrownBattlePlanner.nearby(enemy_index, point, 12.0).size()) * 4.0
		if score < best_score:
			best_score = score
			best = building
	return best if is_instance_valid(best) else fallback
