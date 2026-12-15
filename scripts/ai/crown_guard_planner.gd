extends RefCounted
## Mobile base defense using the existing combat and movement commands.
## This is a limited local patrol, not an extra army or a new unit type.

const POST_RADIUS := 32.0
const THREAT_RADIUS := 12.0
const LEASH_RADIUS := 42.0
const RETRY_SECONDS := 8.0


static func eligible(unit: Unit) -> bool:
	if not is_instance_valid(unit) or unit.dead or not unit.can_attack() or unit.can_build() or unit.is_siege():
		return false
	if unit.has_meta("temporary_summon") or unit.has_meta("mirage_decoy"):
		return false
	return unit.get_archetype() in [FactionDB.ARCH_MELEE, FactionDB.ARCH_RANGED, FactionDB.ARCH_CAVALRY]


static func quota(difficulty: StringName, regular_count: int, threatened: bool) -> int:
	var maximum: int = 2
	match difficulty:
		&"easy":
			maximum = 1
		&"hard":
			maximum = 3
	if threatened and regular_count >= 2:
		return mini(maximum, maxi(1, floori(float(regular_count) / 3.0)))
	return mini(maximum, floori(float(regular_count) / 4.0))


static func protected_assets(player: Player, home: Building, enemy_position: Vector3) -> Array[Building]:
	var assets: Array[Building] = []
	if player == null or not is_instance_valid(home) or home.dead:
		return assets
	for node in player.buildings:
		if not is_instance_valid(node) or not node is Building or node.dead or node.under_construction:
			continue
		var building: Building = node
		if building.team != player.team or building.global_position.distance_to(home.global_position) > POST_RADIUS:
			continue
		if building == home or building.is_gate() or building.get_building_id() in [&"farm", &"mine"]:
			assets.append(building)
	# Gate first, then exposed economic buildings, then the keep.
	assets.sort_custom(func(a: Building, b: Building) -> bool:
		var a_priority: int = 0 if a.is_gate() else (2 if a == home else 1)
		var b_priority: int = 0 if b.is_gate() else (2 if b == home else 1)
		if a_priority != b_priority:
			return a_priority < b_priority
		var da: float = a.global_position.distance_squared_to(enemy_position)
		var db: float = b.global_position.distance_squared_to(enemy_position)
		if not is_equal_approx(da, db):
			return da < db
		if not is_equal_approx(a.global_position.x, b.global_position.x):
			return a.global_position.x < b.global_position.x
		return a.global_position.z < b.global_position.z
	)
	return assets


static func nearby_threats(enemy: Player, home: Vector3, assets: Array[Building]) -> Array[Unit]:
	var threats: Array[Unit] = []
	if enemy == null:
		return threats
	for node in enemy.units:
		if not is_instance_valid(node) or not node is Unit or node.dead or not node.can_attack():
			continue
		var unit: Unit = node
		if unit.team != enemy.team or unit.global_position.distance_to(home) > LEASH_RADIUS:
			continue
		for asset: Building in assets:
			if unit.global_position.distance_to(asset.global_position) <= THREAT_RADIUS:
				threats.append(unit)
				break
	return threats


static func nearest_threat(guard: Unit, threats: Array[Unit]) -> Unit:
	var best: Unit = null
	var distance: float = INF
	for threat: Unit in threats:
		if not is_instance_valid(threat) or threat.dead or not guard.can_attack_target(threat):
			continue
		var d: float = guard.global_position.distance_squared_to(threat.global_position)
		if d < distance:
			distance = d
			best = threat
	return best


static func patrol_points(asset: Building, home: Vector3, enemy: Vector3) -> Array[Vector3]:
	var points: Array[Vector3] = []
	if not is_instance_valid(asset) or not NavSystem.is_ready_for_queries():
		return points
	var center: Vector3 = asset.global_position
	var inward: Vector3 = home - center
	inward.y = 0.0
	if inward.length_squared() < 0.1:
		inward = home - enemy
	if inward.length_squared() < 0.1:
		inward = Vector3.BACK
	# At a gate use its real normal, not a direction along the wall.
	var x_axis: bool = absf(inward.x) >= absf(inward.z)
	if asset.is_gate():
		x_axis = asset.get_building_id() == &"gate_ns"
	var normal: Vector3 = Vector3(signf(inward.x), 0, 0) if x_axis else Vector3(0, 0, signf(inward.z))
	if normal.length_squared() < 0.1:
		normal = Vector3.RIGHT if x_axis else Vector3.BACK
	var tangent: Vector3 = Vector3.BACK if x_axis else Vector3.RIGHT
	var fp: Vector2 = asset.get_footprint()
	var depth: float = fp.x if x_axis else fp.y
	var width: float = fp.y if x_axis else fp.x
	# All posts stay on the home-facing side of their protected object.
	for side: float in [-1.0, 1.0, 0.0]:
		var point: Vector3 = center + normal * (depth * 0.5 + 3.0) + tangent * side * minf(2.0, width * 0.5)
		point = Vector3(roundf(point.x), 0, roundf(point.z))
		if point.distance_to(home) > LEASH_RADIUS:
			continue
		if NavSystem.area_inside_grid(point, Vector2.ONE) and NavSystem.has_line_of_sight(point, point) and not points.has(point):
			points.append(point)
	return points
