extends RefCounted
## Bounded recovery doctrine. A retreat is an ordinary move order,
## not invulnerability, healing, teleportation or an extra unit.
const Battle = preload("res://scripts/ai/crown_battle_planner.gd")
const CRITICAL_HP := 0.30
const RECOVERED_HP := 0.55
const RESERVE_HP := 0.60
const MIN_HOME_DISTANCE := 18.0
const SAFE_RADIUS := 12.0
const ARRIVAL_RADIUS := 1.6
const TRAVEL_LIMIT := 42.0
const REST_SECONDS := 10.0
const MAX_REST := 24.0
const RETRY_SECONDS := 6.0
const REINFORCE_INTERVAL := 12.0
const MAX_SCAN := 48


static func profile(difficulty: StringName) -> Dictionary:
	match difficulty:
		&"easy":
			return {"retreat": 2, "reinforce": 1, "minimum": 1}
		&"hard":
			return {"retreat": 6, "reinforce": 3, "minimum": 2}
		_:
			return {"retreat": 4, "reinforce": 2, "minimum": 2}


static func health_ratio(unit: Unit) -> float:
	return float(unit.hp) / float(maxi(1, unit.max_hp))


static func combatants(units: Array[Unit]) -> int:
	var count: int = 0
	for unit: Unit in units:
		if is_instance_valid(unit) and not unit.dead and unit.can_attack():
			count += 1
	return count


static func is_safe(point: Vector3, enemy_index: Dictionary) -> bool:
	return combatants(Battle.nearby(enemy_index, point, SAFE_RADIUS)) == 0


# Cheap eligibility check before building spatial indices or allocating
# arrays of nearby combatants. Keep the full retreat predicate below.
static func can_consider_retreat(unit: Unit, home: Vector3) -> bool:
	if not Battle.eligible(unit) or health_ratio(unit) > CRITICAL_HP:
		return false
	if unit.state not in [Unit.STATE_ATTACK, Unit.STATE_ATTACK_MOVE]:
		return false
	return unit.global_position.distance_to(home) >= MIN_HOME_DISTANCE and unit.get_effective_move_speed() > 0.1


static func should_retreat(unit: Unit, home: Vector3, allies: Array[Unit], enemies: Array[Unit]) -> bool:
	return can_consider_retreat(unit, home) and combatants(enemies) >= 2 and Battle.is_outnumbered(allies, enemies)


static func safe_post(unit: Unit, home: Vector3, enemy_index: Dictionary, occupied: Array[Vector3]) -> Vector3:
	if not NavSystem.is_ready_for_queries():
		return Vector3.INF
	var outward: Vector3 = unit.global_position - home
	outward.y = 0.0
	outward = outward.normalized() if outward.length_squared() > 0.01 else Vector3.RIGHT
	var tangent := Vector3(-outward.z, 0, outward.x)
	# Search a small number of posts near the keep, including its rear.
	# All destinations must be walkable and reachable by normal movement.
	for depth: float in [8.0, 11.0, -8.0, 14.0]:
		for lateral: float in [0.0, 3.0, -3.0, 6.0, -6.0]:
			var raw: Vector3 = home + outward * depth + tangent * lateral
			var point := Vector3(roundf(raw.x), 0, roundf(raw.z))
			if not NavSystem.area_inside_grid(point, Vector2(2, 2)) or not NavSystem.has_line_of_sight(point, point) or not is_safe(point, enemy_index):
				continue
			var free: bool = true
			for other: Vector3 in occupied:
				if other.distance_squared_to(point) < 6.25:
					free = false
					break
			if free and not NavSystem.find_path(unit.global_position, point).is_empty():
				return point
	return Vector3.INF


static func eligible_reserve(unit: Unit, home: Vector3) -> bool:
	return Battle.eligible(unit) and health_ratio(unit) >= RESERVE_HP and unit.state == Unit.STATE_IDLE and unit.get_effective_move_speed() > 0.1 and unit.global_position.distance_to(home) <= 25.0


# An entire wave should regroup only after meaningful losses; a tiny
# skirmish is handled by the individual recovery doctrine instead.
const REGROUP_MIN_PEAK := 6
const REGROUP_SURVIVOR_RATIO := 0.50
const REGROUP_MIN_SECONDS := 12.0
const REGROUP_MAX_SECONDS := 90.0
const REGROUP_HOME_RADIUS := 25.0
const REGROUP_PLAN_BUDGET := 8


static func should_regroup(peak: int, survivors: int) -> bool:
	return peak >= REGROUP_MIN_PEAK and float(survivors) <= float(peak) * REGROUP_SURVIVOR_RATIO


static func regroup_ready(unit: Unit, home: Vector3, enemy_index: Dictionary) -> bool:
	return is_instance_valid(unit) and not unit.dead and unit.can_attack() and not unit.can_build() and not unit.is_siege() and not unit.has_meta("temporary_summon") and not unit.has_meta("mirage_decoy") and health_ratio(unit) >= RESERVE_HP and unit.global_position.distance_to(home) <= REGROUP_HOME_RADIUS and unit.state == Unit.STATE_IDLE and is_safe(unit.global_position, enemy_index)
