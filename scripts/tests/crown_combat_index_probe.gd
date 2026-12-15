extends Node3D
const Catalog = preload("res://scripts/data/faction_catalog.gd")
const BenchmarkMetrics = preload("res://scripts/benchmark/crown_benchmark_metrics.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _unit(id: StringName, team: int, point: Vector3) -> Unit:
	var actor := Unit.new()
	actor.setup(id, team)
	add_child(actor)
	# Deliberately assign AFTER _ready, as the map builder and spawning
	# powers do; the next query must see this position immediately.
	actor.global_position = point
	actor.set_physics_process(false)
	return actor


func _building(id: StringName, team: int, point: Vector3) -> Building:
	var actor := Building.new()
	actor.setup(id, team, true)
	add_child(actor)
	actor.global_position = point
	actor.set_physics_process(false)
	return actor


func _legacy_nearest(actor: Unit, radius: float) -> Node3D:
	var nearest: Node3D = null
	var best: float = radius
	var enemy_team: int = GameState.enemy_team_of(actor.team)
	for group: String in ["team_%d" % enemy_team, "buildings_team_%d" % enemy_team]:
		for node in get_tree().get_nodes_in_group(group):
			if not is_instance_valid(node) or actor._is_dead(node):
				continue
			if group.begins_with("team_") and not actor.can_attack_target(node):
				continue
			var distance: float = actor.global_position.distance_to(node.global_position)
			if distance < best:
				best = distance
				nearest = node
	return nearest


func _ready() -> void:
	GameState.reset_match()
	GameState.human_team = 1
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(65, 50)
	var soldier: Unit = _unit(&"footguard", 1, Vector3.ZERO)
	var tower: Building = _building(&"tower", 1, Vector3.ZERO)
	var ram: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"ram"), 1, Vector3.ZERO)
	var first: Unit = _unit(&"pit_reaver", 2, Vector3(3, 0, 0))
	var second: Unit = _unit(&"pit_reaver", 2, Vector3(-3, 0, 0))
	var farm: Building = _building(&"farm", 2, Vector3(0, 0, 3))
	var far: Array[Unit] = []
	# 100 enemies total, with 98 well outside the local query region.
	for i: int in range(98):
		@warning_ignore("integer_division")
		var point := Vector3(30 + float(i % 10) * 2.1, 0, -36 + float(i / 10) * 7.2)
		far.append(_unit(&"pit_reaver", 2, point))
	_expect(CombatIndex.tracked_count() == 104, "all units and buildings registered")
	_expect(soldier._find_enemy_in_range(6.0) == first, "equal distances preserve original scene order and unit-before-building")
	_expect(tower._find_tower_target(6.0) == first, "tower uses same tie break")
	_expect(ram._find_enemy_in_range(6.0) == farm, "ram still selects only buildings")
	var ordered: Array[Node] = CombatIndex.candidates(&"team_2", Vector3.ZERO, 6.0)
	_expect(ordered == [first, second], "ordered local candidates match tree order")
	move_child(second, first.get_index())
	_expect(soldier._find_enemy_in_range(6.0) == second, "tie follows actual scene hierarchy, not insertion or cell order")
	_expect(tower._find_tower_target(6.0) == second, "tower tie follows updated scene hierarchy")
	_expect(CombatIndex.candidates(&"team_2", Vector3.ZERO, 6.0) == [second, first], "ordered query follows reordered tree")

	# Immediate movement, cell boundaries, vertical range and death.
	var teleported: Unit = far[0]
	teleported.global_position = Vector3(-0.5, 0, -0.5)
	_expect(soldier._find_enemy_in_range(6.0) == teleported, "same-frame teleport into negative cell indexed")
	teleported.global_position = Vector3(0, 10, 0)
	_expect(soldier._find_enemy_in_range(6.0) == second, "3D distance unchanged despite XZ index")
	teleported.global_position = Vector3(0.4, 0, 0.4)
	teleported.set_fog_visible(false)
	_expect(soldier._find_enemy_in_range(6.0) == teleported, "existing simulation targeting independent of local fog")
	teleported.state = Unit.STATE_DEAD
	_expect(soldier._find_enemy_in_range(6.0) == second, "dead unit ignored before tree removal")
	var previous: int = CombatIndex.tracked_count()
	teleported.free()
	_expect(CombatIndex.tracked_count() == previous - 1, "destroyed actor removed from index")
	first.global_position = Vector3(20, 0, 0)
	second.global_position = Vector3(6, 0, 0)
	farm.global_position = Vector3(6, 0, 0)
	_expect(soldier._find_enemy_in_range(6.0) == null, "strict radius excludes exact boundary")
	_expect(soldier._find_enemy_in_range(6.01) == second, "inclusive broad phase never loses just-inside target")
	farm.global_position = Vector3(-1, 0, 0)
	_expect(soldier._find_enemy_in_range(6.0) == farm, "closer building wins")
	farm.global_position = Vector3(30, 0, 10)
	first.global_position = Vector3(3, 0, 0)
	second.global_position = Vector3(-3, 0, 0)

	# The same results as the original full scan, with much less work
	# on a spread-out army. This is a candidate-count check, not FPS.
	CombatIndex.reset_metrics()
	for i: int in range(100):
		_expect(soldier._find_enemy_in_range(6.0) == _legacy_nearest(soldier, 6.0), "indexed nearest equals original scan")
	var data: Dictionary = CombatIndex.metrics()
	_expect(data.queries == 200 and data.full_scan == 10000 and data.candidates == 300, "100 searches examine 300 of 10000 original candidates")
	print("[Crown Combat Index metrics] ", data)

	# Unregistered group members must not disappear from compatibility
	# searches. A large query must also avoid unbounded cell iteration.
	var extra := Node3D.new()
	add_child(extra)
	extra.global_position = Vector3(0.5, 0, 0)
	extra.add_to_group(&"team_2")
	_expect(CombatIndex.candidates(&"team_2", Vector3.ZERO, 6.0).has(extra), "unregistered group member triggers safe full scan")
	extra.free()
	_expect(CombatIndex.candidates(&"team_2", Vector3.ZERO, 9999.0).size() == 99, "large radius falls back to full group")
	var recorder = BenchmarkMetrics.new()
	var baseline: Dictionary = CombatIndex.metrics()
	recorder.begin(1000, NavSystem.path_metrics(), baseline)
	soldier._find_enemy_in_range(6.0)
	recorder.record(2000)
	var sampled: Dictionary = recorder.finish(NavSystem.path_metrics(), false, CombatIndex.metrics())
	_expect(sampled.combat.queries == 2 and sampled.combat.candidates == 3, "benchmark measures combat query deltas")
	CombatIndex.reset_metrics()
	_expect(recorder.finish(NavSystem.path_metrics(), false, CombatIndex.metrics()).combat.queries == -1, "combat reset invalidates benchmark deltas")
	# Repeated empty rectangles skip cell probes without delaying target acquisition.
	var quiet := Vector3(-44, 0, -40)
	var prior_metrics: Dictionary = CombatIndex.metrics()
	_expect(CombatIndex.candidates(&"team_2", quiet, 2.0).is_empty(), "first empty query")
	var cold_metrics: Dictionary = CombatIndex.metrics()
	_expect(CombatIndex.candidates(&"team_2", quiet, 2.0).is_empty(), "cached empty query")
	var warm_metrics: Dictionary = CombatIndex.metrics()
	_expect(cold_metrics.cell_probes > prior_metrics.cell_probes and warm_metrics.cell_probes == cold_metrics.cell_probes and warm_metrics.empty_cache_hits == cold_metrics.empty_cache_hits + 1, "empty cache skips repeated cell checks")
	var original_position: Vector3 = first.global_position
	first.global_position = quiet + Vector3(1, 0, 0)
	_expect(CombatIndex.candidates(&"team_2", quiet, 2.0).has(first), "newly occupied cell invalidates cache in same frame")
	first.global_position = original_position
	_expect(CombatIndex.candidates(&"team_2", quiet, 2.0).is_empty(), "vacated cell becomes empty again")
	var reinforcement: Unit = _unit(&"pit_reaver", 2, quiet)
	_expect(CombatIndex.candidates(&"team_2", quiet, 2.0).has(reinforcement), "spawn invalidates cached empty region")
	reinforcement.free()
	# Verify actual movement/teleport callbacks stay consistent through
	# the next frame and that moving actors are not duplicated.
	await get_tree().process_frame
	_expect(soldier._find_enemy_in_range(6.0) == _legacy_nearest(soldier, 6.0), "deferred transform updates preserve results")
	_expect(CombatIndex.tracked_count() == previous - 1, "no duplicate registration")

	# Membership snapshots must not cache actor positions or targets.
	CombatIndex.candidates(&"team_2", Vector3.ZERO, 6.0, false)
	var warm: Dictionary = CombatIndex.metrics()
	first.global_position = Vector3(1, 0, 0)
	_expect(soldier._find_enemy_in_range(6.0) == first, "same-cell movement changes nearest target immediately")
	var same_cell: Dictionary = CombatIndex.metrics()
	_expect(same_cell.bucket_snapshot_builds == warm.bucket_snapshot_builds and same_cell.bucket_snapshot_hits >= warm.bucket_snapshot_hits + 2, "unchanged cell memberships reuse their lists")
	first.global_position = Vector3(-1, 0, 0)
	_expect(soldier._find_enemy_in_range(6.0) == first, "cross-cell movement changes membership immediately")
	var crossed: Dictionary = CombatIndex.metrics()
	_expect(crossed.bucket_snapshot_builds > same_cell.bucket_snapshot_builds, "modified cell snapshot rebuilt")
	first.global_position = Vector3(3, 0, 0)
	_expect(soldier._find_enemy_in_range(6.0) == second, "tree-order tie preserved after rebuilding snapshots")
	var local_reinforcement: Unit = _unit(&"pit_reaver", 2, Vector3(0.25, 0, 0))
	_expect(soldier._find_enemy_in_range(6.0) == local_reinforcement, "new actor in occupied cell invalidates its snapshot")
	local_reinforcement.free()
	_expect(soldier._find_enemy_in_range(6.0) == second, "removed actor cannot remain a cached target")
	# An already acquired nearby unit permits a smaller building query.
	# Exercise a real indexed building group rather than the small-group fallback.
	var extra_buildings: Array[Building] = []
	for i: int in range(9):
		extra_buildings.append(_building(&"farm", 2, Vector3(12 + float(i % 3) * 5.0, 0, 10 + floorf(float(i) / 3.0) * 5.0)))
	var original_candidates: int = CombatIndex.candidates(&"team_2", Vector3.ZERO, 30.0, false).size() + CombatIndex.candidates(&"buildings_team_2", Vector3.ZERO, 30.0, false).size()
	var before_narrow: Dictionary = CombatIndex.metrics()
	_expect(soldier._find_enemy_in_range(30.0) == _legacy_nearest(soldier, 30.0), "narrow building query preserves nearest result")
	var after_narrow: Dictionary = CombatIndex.metrics()
	_expect(after_narrow.candidates - before_narrow.candidates < original_candidates, "nearby unit reduces building candidate work")
	extra_buildings[0].global_position = Vector3(0.5, 0, 0)
	_expect(soldier._find_enemy_in_range(30.0) == extra_buildings[0], "closer building still wins immediately")
	for actor: Building in extra_buildings:
		actor.free()

	_test_melee_distribution()
	_test_melee_approach()
	_test_ranged_approach()

	for failure: String in failures:
		push_error(failure)
	print("[Crown Combat Index] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _test_melee_distribution() -> void:
	var origin := Vector3(-35, 0, 20)
	var attacker: Unit = _unit(&"footguard", 1, origin)
	var ally_a: Unit = _unit(&"footguard", 1, origin + Vector3(-0.5, 0, 0.5))
	var ally_b: Unit = _unit(&"footguard", 1, origin + Vector3(0, 0, -0.5))
	var reach: float = float(attacker.data.get("attack_range", 0.0))
	var radius: float = reach * Unit.AUTO_ACQUIRE_RANGE_MULT
	var nearest_point: Vector3 = origin + Vector3(reach * 0.65, 0, 0)
	var alternate_point: Vector3 = origin + Vector3(0, 0, reach * 0.65 + minf(0.25, reach * 0.2))
	var nearest: Unit = _unit(&"pit_reaver", 2, nearest_point)
	var alternate: Unit = _unit(&"pit_reaver", 2, alternate_point)
	_expect(reach > 0.0 and attacker._find_enemy_in_range(radius) == nearest, "melee fixture has distinct nearby targets")
	ally_a.attack_target(nearest)
	CombatIndex.reset_metrics()
	attacker.attack_move_to(origin + Vector3(8, 0, 0))
	_expect(attacker._try_auto_acquire_enemy() and attacker.target == nearest, "one allied attacker preserves focus fire")
	_expect(CombatIndex.metrics().melee_redirects == 0, "uncongested target not redirected")
	ally_b.attack_target(nearest)
	attacker.attack_move_to(origin + Vector3(8, 0, 0))
	_expect(attacker._uses_melee_distribution(), "ordinary advancing infantry eligible for spread")
	_expect(attacker._try_auto_acquire_enemy() and attacker.target == alternate and attacker.state == Unit.STATE_ATTACK, "crowded nearest enemy redirects to close unoccupied enemy")
	_expect(CombatIndex.metrics().melee_distribution_checks >= 2 and CombatIndex.metrics().melee_redirects == 1, "distribution metrics record actual redirected acquisition")
	_expect(attacker._find_enemy_in_range(radius) == nearest, "ordinary exact query remains unchanged")
	attacker.attack_target(nearest)
	_expect(attacker.target == nearest and not attacker._uses_melee_distribution(), "explicit attack preserves commanded enemy")
	ally_b.add_status_effect(&"stun", 0.0, 1.0)
	attacker.attack_move_to(origin + Vector3(8, 0, 0))
	_expect(attacker._try_auto_acquire_enemy() and attacker.target == nearest, "incapacitated ally does not count toward crowding")
	ally_b._tick_status_effects(1.1)
	alternate.global_position = origin + Vector3(0, 0, radius + 0.1)
	attacker.attack_move_to(origin + Vector3(8, 0, 0))
	_expect(attacker._try_auto_acquire_enemy() and attacker.target == nearest, "distribution never expands acquisition radius")
	nearest.global_position = origin + Vector3(reach * 0.95, 0, 0)
	alternate.global_position = origin + Vector3(0, 0, reach * 1.1)
	attacker.attack_move_to(origin + Vector3(8, 0, 0))
	_expect(attacker._try_auto_acquire_enemy() and attacker.target == nearest, "immediately attackable nearest enemy not replaced by chase")
	nearest.global_position = nearest_point
	alternate.global_position = alternate_point
	var archer: Unit = _unit(&"longbow_marshal", 1, origin)
	archer.attack_move_to(origin + Vector3(8, 0, 0))
	_expect(not archer._uses_melee_distribution(), "ranged target selection unaffected")
	attacker.stop()
	_expect(not attacker._uses_melee_distribution(), "idle defenders preserve existing acquisition")
	for unit: Unit in [attacker, ally_a, ally_b, nearest, alternate, archer]:
		unit.free()


func _test_melee_approach() -> void:
	# Isolated patch of the existing map: the two attackers approach the
	# same enemy from almost the same direction, without advancing time.
	var center := Vector3(-35, 0, -20)
	var foe: Unit = _unit(&"pit_reaver", 2, center)
	var first: Unit = _unit(&"footguard", 1, center + Vector3(-3.5, 0, 0))
	var second: Unit = _unit(&"footguard", 1, center + Vector3(-4.0, 0, 0.1))
	var reach: float = float(first.data["attack_range"])
	var initial: Vector3 = first.global_position
	CombatIndex.reset_metrics()
	NavSystem.reset_path_metrics()
	first.attack_target(foe)
	first._attack_tick(0.0)
	var point_a: Vector3 = first._melee_approach_point
	_expect(point_a.is_finite() and point_a.distance_to(center) < reach and NavSystem.has_line_of_sight(initial, point_a), "melee attacker chooses directly reachable position within reach")
	second.attack_target(foe)
	second._attack_tick(0.0)
	var point_b: Vector3 = second._melee_approach_point
	var clearance: float = first._agent.radius + second._agent.radius + Unit.MELEE_APPROACH_CLEARANCE
	_expect(point_b.is_finite() and point_b.distance_to(center) < float(second.data["attack_range"]) and point_a.distance_to(point_b) >= clearance - 0.001, "second attacker avoids ally approach reservation")
	_expect(first.target == foe and second.target == foe and first.move_target == center and first.global_position == initial, "manual attack target and actor position preserved")
	_expect(first._agent.avoidance_enabled and second._agent.avoidance_enabled, "approach retains normal RVO")
	_expect(CombatIndex.metrics().melee_approach_planned == 2 and NavSystem.path_metrics().queries == 0, "direct approaches require no A-star path request")
	# Moving enemy invalidates its previous approach location.
	foe.global_position = center + Vector3(1.25, 0, 0)
	first._attack_tick(0.0)
	_expect(first.target == foe and first.move_target == foe.global_position and first._melee_approach_point.is_finite() and first._melee_approach_point.distance_to(foe.global_position) < reach and first._melee_approach_point != point_a, "moving enemy refreshes approach without changing attack target")
	# Block the entire approach ring; no speculative point may cross
	# an obstacle. The existing attack planner remains the fallback.
	NavSystem.reserve_area(18001, foe.global_position, 4.0, 4.0)
	_expect(not first._remaining_route_clear(), "blocked approach invalidates existing shortcut")
	_expect(not first._choose_melee_approach(foe, reach).is_finite(), "blocked perimeter yields no direct approach")
	first._plan_attack_path(reach)
	_expect(not first._melee_approach_point.is_finite() and first.target == foe and first.state == Unit.STATE_ATTACK and NavSystem.path_metrics().queries > 0, "unavailable perimeter falls back to normal attack routing")
	NavSystem.release_area(18001)
	first._plan_attack_path(reach)
	_expect(first._melee_approach_point.is_finite(), "reopened approach can be chosen again")
	first.stop()
	_expect(not first._melee_approach_point.is_finite() and first._melee_approach_target_id == 0, "stop clears approach reservation")
	foe.state = Unit.STATE_DEAD
	second._attack_tick(0.0)
	_expect(second.target == null and second.state == Unit.STATE_IDLE and not second._melee_approach_point.is_finite(), "invalid target clears approach reservation")
	for actor: Unit in [first, second, foe]:
		actor.free()


func _test_ranged_approach() -> void:
	var center := Vector3(-35, 0, 0)
	var foe: Unit = _unit(&"pit_reaver", 2, center)
	var outward := Vector3.LEFT
	var screen_direction: Vector3 = outward.rotated(Vector3.UP, deg_to_rad(30.0))
	var front: Unit = _unit(&"footguard", 1, center + screen_direction * 4.8)
	front.attack_target(foe)
	var first: Unit = _unit(&"longbow_marshal", 1, center + outward * 20.0)
	var reach: float = float(first.data["attack_range"])
	var origin: Vector3 = center + outward * (reach + 3.0)
	var second: Unit = _unit(&"longbow_marshal", 1, origin + Vector3(0, 0, 0.1))
	CombatIndex.reset_metrics()
	first.attack_target(foe)
	first._attack_tick(0.0)
	_expect(not first._ranged_approach_point.is_finite() and CombatIndex.metrics().ranged_approach_checks == 0, "distant archer uses conventional navigation")
	# Enter the local planning envelope without issuing a new attack.
	first.global_position = origin
	NavSystem.reset_path_metrics()
	first._attack_tick(0.0)
	var point_a: Vector3 = first._ranged_approach_point
	_expect(point_a.is_finite() and point_a.distance_to(center) < reach and NavSystem.has_line_of_sight(origin, point_a), "nearby archer selects a reachable firing waypoint within range")
	_expect(absf(point_a.z - center.z) > 0.5 and CombatIndex.metrics().ranged_screened_approaches == 1, "infantry-screened angle preferred over unscreened straight approach")
	second.attack_target(foe)
	second._attack_tick(0.0)
	var point_b: Vector3 = second._ranged_approach_point
	var clearance: float = first._agent.radius + second._agent.radius + Unit.MELEE_APPROACH_CLEARANCE
	_expect(point_b.is_finite() and point_a.distance_to(point_b) >= clearance - 0.001, "second archer avoids reserved firing position")
	_expect(first.target == foe and second.target == foe and first.move_target == center and first.global_position == origin and first._agent.avoidance_enabled, "firing waypoint preserves target, position and avoidance")
	_expect(CombatIndex.metrics().ranged_approach_planned == 2 and NavSystem.path_metrics().queries == 0, "local ranged approaches avoid speculative A-star searches")
	# Enter attack range early. Do not force the archer to walk to the
	# suggested position, retreat, or change its existing attack rules.
	var in_range: Vector3 = center + outward * (reach - 1.0)
	first.global_position = in_range
	first.attack_cooldown_left = 1.0
	var checks: int = int(CombatIndex.metrics().ranged_approach_checks)
	first._attack_tick(0.0)
	_expect(first.target == foe and first.state == Unit.STATE_ATTACK and first.global_position == in_range and CombatIndex.metrics().ranged_approach_checks == checks, "already-in-range archer holds position")
	first.global_position = origin
	foe.global_position = center + Vector3(1.5, 0, 0)
	first._attack_tick(0.0)
	_expect(first.target == foe and first._ranged_approach_point.is_finite() and first._ranged_approach_point.distance_to(foe.global_position) < reach and first._ranged_approach_point != point_a, "moving enemy refreshes the firing approach")
	NavSystem.reserve_area(18002, foe.global_position, (reach + 1.0) * 2.0, (reach + 1.0) * 2.0)
	_expect(not first._remaining_route_clear() and first._choose_ranged_approach(foe, reach).is_empty(), "blocked firing ring rejects speculative waypoints")
	first._plan_attack_path(reach)
	_expect(not first._ranged_approach_point.is_finite() and first.target == foe and first._ranged_attempt_target_id == foe.get_instance_id() and NavSystem.path_metrics().queries > 0, "blocked approach falls back once to ordinary routing")
	NavSystem.release_area(18002)
	first.stop()
	_expect(first._ranged_approach_target_id == 0 and first._ranged_attempt_target_id == 0 and not first._ranged_approach_point.is_finite(), "stop clears temporary ranged approach state")
	var mounted: Unit = _unit(&"horse_archer", 1, origin)
	mounted.attack_target(foe)
	_expect(not mounted._uses_ranged_approach(), "mounted fire-while-moving units keep their original behavior")
	foe.state = Unit.STATE_DEAD
	second._attack_tick(0.0)
	_expect(second.state == Unit.STATE_IDLE and second.target == null and not second._ranged_approach_point.is_finite(), "dead target releases ranged reservation")
	for actor: Unit in [first, second, front, foe, mounted]:
		actor.free()
