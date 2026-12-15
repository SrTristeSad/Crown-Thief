extends RefCounted
## Local tactical orders for conventional AI wave soldiers. Predicted
## damage is used only to allocate targets, never to inflict damage.
const CELL_SIZE := 12.0
const MAX_PER_TICK := 48
const PRESSURE_RADIUS := 12.0
const MAX_CHASE := 22.0


static func eligible(unit: Unit) -> bool:
	return is_instance_valid(unit) and not unit.dead and unit.can_attack() and not unit.can_build() and not unit.is_siege() and unit.get_archetype() in [FactionDB.ARCH_MELEE, FactionDB.ARCH_RANGED, FactionDB.ARCH_CAVALRY] and not unit.has_meta("temporary_summon") and not unit.has_meta("mirage_decoy")


static func valid_enemy(attacker: Unit, candidate: Variant) -> bool:
	return is_instance_valid(candidate) and candidate is Unit and not candidate.dead and candidate.team == GameState.enemy_team_of(attacker.team) and attacker.can_attack_target(candidate)


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


static func index_units(units: Array[Unit]) -> Dictionary:
	var buckets: Dictionary = {}
	for unit: Unit in units:
		if not is_instance_valid(unit) or unit.dead:
			continue
		var key: Vector2i = _cell(unit.global_position)
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(unit)
	return buckets


static func nearby(index: Dictionary, point: Vector3, radius: float) -> Array[Unit]:
	var result: Array[Unit] = []
	var first: Vector2i = _cell(point - Vector3(radius, 0, radius))
	var last: Vector2i = _cell(point + Vector3(radius, 0, radius))
	var distance_squared: float = radius * radius
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			for node in index.get(Vector2i(x, z), []):
				if not is_instance_valid(node) or not node is Unit or node.dead:
					continue
				if point.distance_squared_to(node.global_position) <= distance_squared:
					result.append(node)
	return result


static func search_radius(unit: Unit) -> float:
	return clampf(float(unit.data.get("attack_range", 1.0)) + 6.0, 10.0, 18.0)


static func estimated_hit(attacker: Unit, enemy: Unit) -> int:
	var base: int = maxi(1, int(attacker.data.get("damage", 1)))
	if enemy.has_status_effect(&"counter_immunity"):
		return base
	return maxi(1, FactionDB.damage_after_bonus(attacker.get_archetype(), enemy.get_archetype(), base, attacker.get_faction_id(), enemy.get_faction_id()))


static func is_outnumbered(friendlies: Array[Unit], enemies: Array[Unit]) -> bool:
	var friendly_count: int = 0
	var enemy_count: int = 0
	for unit: Unit in friendlies:
		if is_instance_valid(unit) and not unit.dead and unit.can_attack():
			friendly_count += 1
	for unit: Unit in enemies:
		if is_instance_valid(unit) and not unit.dead and unit.can_attack():
			enemy_count += 1
	return enemy_count > maxi(1, friendly_count) * 2


static func choose_target(attacker: Unit, candidates: Array[Unit], reserved: Dictionary, pressured: bool) -> Unit:
	var best: Unit = null
	var best_score: float = INF
	var reach: float = float(attacker.data.get("attack_range", 1.0))
	var speed: float = maxf(attacker.get_effective_move_speed(), 0.5)
	var base: float = maxf(1.0, float(attacker.data.get("damage", 1)))
	var radius: float = search_radius(attacker)
	for enemy: Unit in candidates:
		if not valid_enemy(attacker, enemy):
			continue
		var distance: float = attacker.global_position.distance_to(enemy.global_position)
		if distance > radius:
			continue
		var hit: int = estimated_hit(attacker, enemy)
		var hp: int = maxi(1, enemy.hp)
		var committed: int = int(reserved.get(enemy.get_instance_id(), 0))
		var travel: float = maxf(0.0, distance - reach) / speed
		var score: float = distance * 0.12 + travel * (4.0 if pressured else 1.6)
		score -= (float(hit) / base - 1.0) * 4.0
		if enemy.can_attack():
			score -= 2.0
		else:
			score += 2.0
		# Preserve productive focus fire, but strongly penalize targets
		# whose health is already covered by estimated incoming hits.
		if committed >= hp:
			score += 12.0 + minf(6.0, float(committed - hp) / float(hp))
		elif committed > 0:
			score -= 0.8
		if committed < hp and committed + hit >= hp:
			score -= 1.2
		if is_instance_valid(attacker.target) and attacker.target == enemy:
			score -= 1.5
			if distance <= reach:
				score -= 0.7
		# A direct obstruction matters most for a melee approach. This
		# is a preference, not a change to the original attack rules.
		if reach < 3.0 and distance > reach and NavSystem.is_ready_for_queries() and not NavSystem.has_line_of_sight(attacker.global_position, enemy.global_position):
			score += 2.5
		if score < best_score:
			best_score = score
			best = enemy
	return best


static func _reserve(reserved: Dictionary, attacker: Unit, target: Unit) -> void:
	var id: int = target.get_instance_id()
	reserved[id] = int(reserved.get(id, 0)) + estimated_hit(attacker, target)


static func allocate(participants: Array[Unit], allies: Array[Unit], enemies: Array[Unit]) -> Array[Dictionary]:
	var orders: Array[Dictionary] = []
	# With no enemy units, the controller still needs one null-target
	# order per eligible participant to resume its strategic objective.
	# No pressure, spatial indices or damage reservations are necessary.
	if enemies.is_empty():
		for unit: Unit in participants:
			if eligible(unit):
				orders.append({"unit": unit, "target": null, "pressured": false})
		return orders
	var active_ids: Dictionary = {}
	for unit: Unit in participants:
		if is_instance_valid(unit):
			active_ids[unit.get_instance_id()] = true
	var enemy_index: Dictionary = index_units(enemies)
	var ally_index: Dictionary = index_units(allies)
	var reserved: Dictionary = {}
	# Include attacks already committed by units outside this batch,
	# without changing those units' orders (including guards and siege).
	for unit: Unit in allies:
		if not is_instance_valid(unit) or unit.dead or not unit.can_attack() or active_ids.has(unit.get_instance_id()):
			continue
		var target: Variant = unit.target
		if unit.state == Unit.STATE_ATTACK and valid_enemy(unit, target) and unit.global_position.distance_to(target.global_position) <= search_radius(unit):
			_reserve(reserved, unit, target)
	for unit: Unit in participants:
		if not eligible(unit):
			continue
		var origin: Vector3 = unit.global_position
		var pressure: bool = is_outnumbered(nearby(ally_index, origin, PRESSURE_RADIUS), nearby(enemy_index, origin, PRESSURE_RADIUS))
		var candidates: Array[Unit] = nearby(enemy_index, origin, search_radius(unit))
		var target: Unit = choose_target(unit, candidates, reserved, pressure)
		if target != null:
			_reserve(reserved, unit, target)
		orders.append({"unit": unit, "target": target, "pressured": pressure})
	return orders
