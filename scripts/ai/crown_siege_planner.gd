extends RefCounted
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
