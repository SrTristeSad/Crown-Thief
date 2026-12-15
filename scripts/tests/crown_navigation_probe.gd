extends Node3D
const Catalog = preload("res://scripts/data/faction_catalog.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _unit(id: StringName, pos: Vector3) -> Unit:
	var unit := Unit.new()
	unit.setup(id, 1)
	add_child(unit)
	unit.global_position = pos
	unit.set_physics_process(false)
	return unit


func _ready() -> void:
	GameState.reset_match()
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(25, 18)
	# Open ground skips AStar, even with non-grid-aligned endpoints.
	var open: Array[Vector3] = NavSystem.find_path(Vector3(-8.2, 0, -4), Vector3(8.4, 0, -4))
	_expect(open.size() == 2 and open[-1] == Vector3(8.4, 0, -4), "open ground takes exact direct route")
	_expect(int(NavSystem.path_metrics()["astar_searches"]) == 0, "direct route skips AStar")
	NavSystem.reserve_area(101, Vector3.ZERO, 4.0, 8.0)
	var rev: int = NavSystem.path_revision()
	var start := Vector3(-12, 0, 0)
	var finish := Vector3(12, 0, 0)
	NavSystem.reset_path_metrics()
	var first: Array[Vector3] = NavSystem.find_walkable_path(start, finish)
	_expect(first.size() >= 3 and first[-1] == finish, "obstacle requires a detour")
	var second: Array[Vector3] = NavSystem.find_walkable_path(start, finish)
	_expect(first == second and NavSystem.path_metrics()["astar_searches"] == 1 and NavSystem.path_metrics()["cache_hits"] == 1, "identical route reuses cache")
	first.clear()
	_expect(not NavSystem.find_walkable_path(start, finish).is_empty(), "caller cannot mutate cached route")
	NavSystem.reserve_area(101, Vector3.ZERO, 4.0, 8.0)
	_expect(NavSystem.path_revision() == rev, "same reservation does not invalidate")
	NavSystem.reserve_area(102, Vector3.ZERO, 4.0, 8.0)
	_expect(NavSystem.path_revision() == rev, "overlapping owner does not change walkability")
	NavSystem.release_area(101)
	_expect(NavSystem.path_revision() == rev, "remaining owner keeps route cache valid")
	NavSystem.release_area(102)
	_expect(NavSystem.path_revision() > rev and NavSystem.path_metrics()["cached_routes"] == 0, "last owner release invalidates")
	_expect(NavSystem.find_walkable_path(start, finish).size() == 2, "opening restores direct route")
	# A blocked ground destination is snapped to a free cell; the
	# existing building-centre interaction contract remains available.
	NavSystem.reserve_area(103, Vector3.ZERO, 4.0, 4.0)
	var blocked_click: Array[Vector3] = NavSystem.find_walkable_path(start, Vector3.ZERO)
	var interaction: Array[Vector3] = NavSystem.find_path(start, Vector3.ZERO)
	_expect(not blocked_click.is_empty() and NavSystem.has_line_of_sight(blocked_click[-1], blocked_click[-1]), "movement stops at walkable edge")
	_expect(not interaction.is_empty() and interaction[-1] == Vector3.ZERO, "interaction endpoint unchanged")
	NavSystem.release_area(103)
	# Divide the entire map. Two identical unreachable requests should
	# run one AStar search, then safely wait for a gate/route to reopen.
	NavSystem.reserve_area(104, Vector3.ZERO, 2.0, 40.0)
	NavSystem.reset_path_metrics()
	var unreachable: Array[Vector3] = NavSystem.find_walkable_path(start, finish)
	_expect(unreachable.is_empty(), "no path through fully blocked map")
	_expect(NavSystem.find_walkable_path(start, finish).is_empty(), "negative result cached")
	_expect(NavSystem.path_metrics()["astar_searches"] == 1 and NavSystem.path_metrics()["cache_hits"] == 1, "negative cache avoids repeated search")
	var soldier: Unit = _unit(&"footguard", start)
	soldier.move_to(finish)
	_expect(soldier._route_waiting and soldier._custom_path.is_empty() and not soldier._custom_path_finished(), "blocked soldier waits instead of walking directly")
	var queries: int = NavSystem.path_metrics()["queries"]
	for i: int in range(10):
		soldier._plan_custom_path(finish)
	_expect(NavSystem.path_metrics()["queries"] == queries, "retry cooldown suppresses repeated requests")
	soldier._step_along_path()
	_expect(soldier.velocity == Vector3.ZERO and soldier.move_target == finish, "blocked soldier holds its order")
	NavSystem.release_area(104)
	soldier._step_along_path()
	_expect(not soldier._route_waiting and not soldier._custom_path.is_empty(), "map change wakes waiting soldier")
	# Existing route becomes invalid after a new wall crosses it.
	NavSystem.reserve_area(105, Vector3.ZERO, 4.0, 8.0)
	soldier._step_along_path()
	_expect(soldier._custom_path.size() >= 3 and soldier._remaining_route_clear(), "active route replanned when obstacle appears")
	NavSystem.release_area(105)
	soldier.move_to(finish)
	_expect(soldier._try_crowd_detour(), "crowd recovery finds a local side step")
	_expect(absf(soldier._custom_path[0].z) >= 1.0 and soldier.move_target == finish, "side step preserves strategic destination")
	_expect(soldier._remaining_route_clear(), "detour uses only valid grid segments")
	soldier.stop()
	_expect(not soldier._route_waiting and soldier._custom_path.is_empty(), "stop clears waiting and stale route")
	# Large group repeatedly requesting the same corridor.
	NavSystem.reserve_area(106, Vector3.ZERO, 4.0, 8.0)
	NavSystem.reset_path_metrics()
	for i: int in range(64):
		var route: Array[Vector3] = NavSystem.find_walkable_path(start, finish)
		_expect(not route.is_empty(), "large-group route available")
	var metrics: Dictionary = NavSystem.path_metrics()
	_expect(metrics.queries == 64 and metrics.astar_searches == 1 and metrics.cache_hits == 63, "64 identical queries need only one AStar search")
	print("[Crown Navigation metrics] ", metrics)
	NavSystem.release_area(106)
	_test_visibility_reuse()
	_test_crowd_recovery(soldier)
	_test_crowd_rejoin_progress(soldier)
	_test_passage_following(soldier)
	_test_passage_rejoin(soldier)
	for failure: String in failures:
		push_error(failure)
	print("[Crown Navigation] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _legacy_smooth(path: Array[Vector3]) -> Array[Vector3]:
	var pts: Array[Vector3] = path.duplicate()
	var i: int = 0
	while i < pts.size() - 2:
		if NavSystem._line_of_sight_cells(NavSystem._world_to_cell(pts[i]), NavSystem._world_to_cell(pts[i + 2])):
			pts.remove_at(i + 1)
		else:
			i += 1
	return pts


func _test_visibility_reuse() -> void:
	# Fresh isolated grid and obstacle; exact directed cell pairs are
	# reused even when the original world endpoints differ within a cell.
	NavSystem.build_grid(25, 18)
	NavSystem.reset_path_metrics()
	var origin := Vector3(-12, 0, -4)
	var goal := Vector3(12, 0, -4)
	_expect(NavSystem.has_line_of_sight(origin, goal), "long open corridor visible")
	var cold: Dictionary = NavSystem.path_metrics()
	for i: int in range(64):
		_expect(NavSystem.has_line_of_sight(origin + Vector3(0.1, 0, 0.2), goal + Vector3(-0.2, 0, 0.1)), "same-cell corridor remains visible")
	var warm: Dictionary = NavSystem.path_metrics()
	_expect(cold.los_cache_misses == 1 and warm.los_cache_hits == 64 and warm.los_cache_misses == 1, "64 repeated visibility checks reuse one grid traversal")
	var route: Array[Vector3] = NavSystem.find_walkable_path(origin, goal + Vector3(0.2, 0, 0.1))
	_expect(route.size() == 2 and route[-1] == goal + Vector3(0.2, 0, 0.1), "visibility cache preserves exact destination")
	NavSystem.reserve_area(901, Vector3(0, 0, -4), 4.0, 8.0)
	_expect(NavSystem.path_metrics().cached_los_segments == 0 and not NavSystem.has_line_of_sight(origin, goal), "new blocker invalidates cached clear corridor")
	_expect(not NavSystem.has_line_of_sight(origin, goal), "blocked corridor cached")
	var blocked: Dictionary = NavSystem.path_metrics()
	NavSystem.reserve_area(902, Vector3(0, 0, -4), 4.0, 8.0)
	NavSystem.release_area(901)
	_expect(NavSystem.path_metrics().revision == blocked.revision and not NavSystem.has_line_of_sight(origin, goal), "overlapping obstacle owners preserve valid cache")
	NavSystem.release_area(902)
	_expect(NavSystem.has_line_of_sight(origin, goal), "last owner release invalidates cached blocked corridor")
	NavSystem.reserve_area(903, Vector3.ZERO, 4.0, 8.0)
	# Compare against the unchanged directed traversal, including
	# reverse directions and smoothing around real blocked cells.
	for i: int in range(80):
		var from := Vector3(-20 + float(i % 9), 0, -16 + float(i % 33))
		var to := Vector3(14 + float(i % 8), 0, 16 - float((i * 7) % 33))
		_expect(NavSystem.has_line_of_sight(from, to) == NavSystem._line_of_sight_cells(NavSystem._world_to_cell(from), NavSystem._world_to_cell(to)), "cached forward visibility matches original traversal")
		_expect(NavSystem.has_line_of_sight(to, from) == NavSystem._line_of_sight_cells(NavSystem._world_to_cell(to), NavSystem._world_to_cell(from)), "cached reverse visibility matches original traversal")
		var ids: PackedInt64Array = NavSystem.astar.get_id_path(NavSystem._nearest_walkable_id(from), NavSystem._nearest_walkable_id(to))
		var path: Array[Vector3] = []
		for id: int in ids:
			path.append(NavSystem.astar.get_point_position(id))
		_expect(NavSystem._smooth_path(path) == _legacy_smooth(path), "linear waypoint compaction matches original smoothing")
	NavSystem.release_area(903)
	# Fill and cycle through the FIFO without growing beyond the limit.
	for x: int in range(-24, 25):
		for z: int in range(-18, 19):
			NavSystem.has_line_of_sight(Vector3(x, 0, z), Vector3(25, 0, 18))
			NavSystem.has_line_of_sight(Vector3(x, 0, z), Vector3(-25, 0, -18))
	_expect(NavSystem._los_cache.size() == NavSystem.LOS_CACHE_LIMIT and NavSystem._los_fifo.size() == NavSystem.LOS_CACHE_LIMIT, "visibility cache remains bounded under many distinct queries")
	NavSystem.build_grid(25, 18)
	_expect(NavSystem.path_metrics().cached_los_segments == 0 and NavSystem._los_cursor == 0, "grid rebuild clears visibility cache and eviction cursor")


func _test_crowd_recovery(soldier: Unit) -> void:
	NavSystem.build_grid(25, 18)
	var start := Vector3(-12, 0, 0)
	var finish := Vector3(12, 0, 0)
	soldier.global_position = start
	soldier.move_to(finish)
	soldier.set_formation_march_limit(2.0)
	var original: Array[Vector3] = soldier._custom_path.duplicate()
	var original_index: int = soldier._custom_path_index
	# Right of eastbound travel is negative Z; block only that side.
	var blocker: Unit = _unit(&"footguard", Vector3(-11, 0, -2))
	NavSystem.reset_path_metrics()
	soldier._stuck_retries = 1
	soldier._stuck_check_time = Unit.STUCK_TIME_LIMIT * 2.0
	soldier._check_stuck(0.01)
	var detour: Dictionary = NavSystem.path_metrics()
	_expect(detour.crowd_detours == 1 and detour.crowd_rejoins == 1 and detour.crowd_replans == 0 and detour.queries == 0, "repeated crowd stall reuses route without a full request")
	_expect(soldier._custom_path[0].z > 0.0, "occupied right side chooses free left side")
	_expect(soldier._custom_path.size() == original.size() - original_index + 1 and soldier._custom_path[-1] == original[-1], "side step preserves remaining waypoints and destination")
	_expect(soldier.global_position == start and soldier.move_target == finish and soldier.state == Unit.STATE_MOVE and soldier._remaining_route_clear(), "detour keeps movement order and does not teleport")
	_expect(soldier._crowd_rejoin_pending and soldier._agent.avoidance_enabled, "avoidance remains enabled during recovery")
	_expect(is_equal_approx(soldier._formation_march_limit, 2.0), "detour preserves formation march limit")
	var reuse_count: int = detour.crowd_rejoins
	# A stalled unfinished side step cannot accumulate another prefix.
	var before_retry: Array[Vector3] = soldier._custom_path.duplicate()
	_expect(not soldier._try_crowd_detour(), "unfinished side step refuses nested detour")
	_expect(NavSystem.path_metrics().crowd_rejoins == reuse_count and NavSystem.path_metrics().queries == 0 and soldier._custom_path == before_retry, "pending side step cannot grow route or request another path")
	blocker.free()
	soldier.global_position = start
	soldier.attack_move_to(finish)
	var right_blocker: Unit = _unit(&"footguard", Vector3(-11, 0, -2))
	var left_blocker: Unit = _unit(&"footguard", Vector3(-11, 0, 2))
	NavSystem.reset_path_metrics()
	soldier._stuck_retries = 1
	soldier._stuck_check_time = Unit.STUCK_TIME_LIMIT * 2.0
	soldier._check_stuck(0.01)
	var blocked: Dictionary = NavSystem.path_metrics()
	_expect(blocked.crowd_detours == 0 and blocked.crowd_replans == 1 and blocked.queries == 1, "both occupied sides fall back to normal route planning")
	_expect(soldier.state == Unit.STATE_ATTACK_MOVE and soldier.move_target == finish, "fallback preserves attack-move order")
	right_blocker.free()
	left_blocker.free()
	# A static wall changing the current route forces the authoritative
	# planner instead of reusing a stale suffix.
	soldier.global_position = start
	soldier.move_to(finish)
	NavSystem.reserve_area(999, Vector3.ZERO, 4.0, 8.0)
	NavSystem.reset_path_metrics()
	soldier._stuck_retries = 1
	soldier._stuck_check_time = Unit.STUCK_TIME_LIMIT * 2.0
	soldier._check_stuck(0.01)
	_expect(NavSystem.path_metrics().crowd_replans == 1 and soldier._remaining_route_clear() and soldier._route_revision == NavSystem.path_revision(), "stale route replanned when static obstacle changes")
	NavSystem.release_area(999)
	soldier.stop()
	_expect(not soldier._crowd_rejoin_pending and soldier._custom_path.is_empty(), "stop clears pending side step")


func _test_crowd_rejoin_progress(soldier: Unit) -> void:
	NavSystem.build_grid(25, 18)
	var start := Vector3(-12, 0, 0)
	var finish := Vector3(12, 0, 0)
	var right := Vector3(-11, 0, -2)
	var left := Vector3(-11, 0, 2)
	# Block one cell along the right rejoin, leaving the direct route,
	# both lateral approaches and the left rejoin walkable.
	NavSystem.reserve_area(1001, Vector3(-4, 0, -1), 0.1, 0.1)
	_expect(NavSystem.has_line_of_sight(start, finish) and NavSystem.has_line_of_sight(start, right) and NavSystem.has_line_of_sight(start, left), "side-step fixture has two reachable local points")
	_expect(not NavSystem.has_line_of_sight(right, finish) and NavSystem.has_line_of_sight(left, finish), "only left side can rejoin directly")
	soldier.global_position = start
	soldier.move_to(finish)
	soldier.set_formation_march_limit(2.0)
	NavSystem.reset_path_metrics()
	_expect(soldier._try_crowd_detour(), "free alternative reconnects to route")
	_expect(soldier._custom_path[0] == left and NavSystem.path_metrics().crowd_rejoins == 1 and NavSystem.path_metrics().queries == 0, "test both sides for route reuse before requesting a new path")
	# Simulate arrival positions explicitly, without claiming a full
	# physical battle or bypassing the actual movement update.
	soldier.global_position = left + Vector3(-0.8, 0, 0)
	soldier._step_along_path()
	_expect(soldier._crowd_rejoin_pending and soldier._custom_path_index == 0, "side step is not skipped at ordinary one-metre tolerance")
	soldier.global_position = left + Vector3(-0.1, 0, 0)
	soldier._step_along_path()
	_expect(not soldier._crowd_rejoin_pending and soldier._custom_path_index == 1 and soldier._current_custom_waypoint() == finish, "reaching lateral point resumes original route")
	_expect(soldier.move_target == finish and soldier.state == Unit.STATE_MOVE and soldier._agent.avoidance_enabled and is_equal_approx(soldier._formation_march_limit, 2.0), "movement, avoidance and formation pace unchanged")
	NavSystem.release_area(1001)
	soldier.stop()


func _test_passage_following(soldier: Unit) -> void:
	NavSystem.build_grid(25, 18)
	var start := Vector3(-4, 0, 0)
	var finish := Vector3(8, 0, 0)
	var forward := Vector3.RIGHT
	var desired: float = 2.5
	soldier.global_position = start
	soldier.move_to(finish)
	var leader: Unit = _unit(&"footguard", Vector3(-3, 0, 0))
	leader.move_to(finish)
	_expect(not NavSystem.is_narrow_passage(start, forward), "open terrain is not a passage")
	_expect(is_equal_approx(soldier._passage_follow_speed(forward, desired), desired), "open field preserves ordinary movement")
	NavSystem.reserve_area(1101, Vector3(0, 0, -2), 20.0, 0.1)
	_expect(not NavSystem.is_narrow_passage(start, forward), "one wall does not trigger single-file following")
	NavSystem.reserve_area(1102, Vector3(0, 0, 2), 20.0, 0.1)
	_expect(NavSystem.is_narrow_passage(start, forward), "opposing walls identify narrow passage")
	_expect(NavSystem.is_narrow_passage(start, -forward), "passage detection works in both travel directions")
	NavSystem.reset_path_metrics()
	soldier.set_formation_march_limit(desired)
	var limited: float = soldier._passage_follow_speed(forward, desired)
	_expect(limited >= 0.0 and limited < desired and NavSystem.path_metrics().passage_yields == 1, "close same-direction ally limits following speed")
	_expect(is_equal_approx(leader._passage_follow_speed(forward, desired), desired), "front unit never yields to a unit behind it")
	_expect(soldier.move_target == finish and soldier._agent.avoidance_enabled and is_equal_approx(soldier._formation_march_limit, desired), "steering preserves strategic order and avoidance")
	leader.move_to(Vector3(-10, 0, 0))
	_expect(is_equal_approx(soldier._passage_follow_speed(forward, desired), desired), "opposing traffic remains under ordinary avoidance")
	leader.global_position = Vector3(0, 0, 0)
	leader.move_to(finish)
	_expect(is_equal_approx(soldier._passage_follow_speed(forward, desired), desired), "distant leader does not limit speed")
	leader.global_position = Vector3(-3, 0, 0)
	leader.move_to(finish)
	NavSystem.reserve_area(1103, start, 0.1, 0.1)
	_expect(not NavSystem.is_narrow_passage(start, forward), "blocked origin cannot qualify as walkable passage")
	NavSystem.release_area(1103)
	_expect(NavSystem.is_narrow_passage(start, forward), "reopening a cell updates passage classification")
	NavSystem.release_area(1102)
	_expect(not NavSystem.is_narrow_passage(start, forward) and is_equal_approx(soldier._passage_follow_speed(forward, desired), desired), "widened passage restores unrestricted speed immediately")
	NavSystem.release_area(1101)
	leader.free()
	soldier.stop()


func _test_passage_rejoin(soldier: Unit) -> void:
	NavSystem.build_grid(25, 18)
	NavSystem.reserve_area(1201, Vector3(-5, 0, -2), 10.0, 0.1)
	NavSystem.reserve_area(1202, Vector3(-5, 0, 2), 10.0, 0.1)
	var start := Vector3(-4, 0, 0)
	var exit_point := Vector3(2, 0, 0)
	var slot := Vector3(10, 0, 5)
	soldier.global_position = start
	soldier.move_to(slot)
	soldier.set_formation_march_limit(2.0)
	# Controlled, valid corridor route with a redundant corner after exit.
	# Test the actual unit steering method using explicit positions,
	# not a claim that a physical army has crossed a fortress in CI.
	soldier._custom_path = [Vector3.ZERO, Vector3(5, 0, 0), slot]
	soldier._custom_path_index = 0
	_expect(soldier._remaining_route_clear(), "formation rejoin fixture route is valid")
	NavSystem.reset_path_metrics()
	soldier._step_along_path()
	_expect(soldier._passage_axis == Vector3.RIGHT and NavSystem.path_metrics().passage_exits == 0, "march records corridor axis")
	soldier._custom_path[0] = Vector3(-4, 0, 1)
	soldier._refresh_passage_route()
	_expect(soldier._passage_axis == Vector3.RIGHT and NavSystem.path_metrics().passage_exits == 0, "turning inside corridor is not mistaken for exit")
	soldier._custom_path[0] = Vector3.ZERO
	soldier.global_position = exit_point
	soldier._custom_path_index = 1
	_expect(NavSystem.has_line_of_sight(exit_point, slot), "assigned formation slot is directly reachable after exit")
	soldier._step_along_path()
	var rejoined: Dictionary = NavSystem.path_metrics()
	_expect(soldier._custom_path_index == 2 and soldier._current_custom_waypoint() == slot and rejoined.passage_exits == 1 and rejoined.passage_shortcuts == 1 and rejoined.queries == 0, "exit skips obsolete corner without another path request")
	_expect(soldier.state == Unit.STATE_MOVE and soldier.move_target == slot and soldier.global_position == exit_point and is_equal_approx(soldier._formation_march_limit, 2.0) and soldier._agent.avoidance_enabled, "formation slot, march speed and collisions remain unchanged")
	soldier._refresh_passage_route()
	_expect(NavSystem.path_metrics().passage_exits == 1, "exit counted once")
	# A blocked direct shortcut must preserve the safe intermediate
	# route, including for an attack-move order.
	NavSystem.reserve_area(1203, Vector3(6, 0, 2), 2.0, 2.0)
	soldier.global_position = start
	soldier.attack_move_to(slot)
	soldier._custom_path = [Vector3.ZERO, exit_point, Vector3(2, 0, 6), slot]
	soldier._custom_path_index = 0
	_expect(soldier._remaining_route_clear(), "obstructed shortcut fixture retains a valid route around wall")
	NavSystem.reset_path_metrics()
	soldier._refresh_passage_route()
	soldier.global_position = exit_point
	soldier._custom_path_index = 2
	var retained: Array[Vector3] = soldier._custom_path.duplicate()
	_expect(not NavSystem.has_line_of_sight(exit_point, slot), "new wall blocks direct route to slot")
	soldier._refresh_passage_route()
	_expect(soldier._custom_path == retained and soldier._custom_path_index == 2 and soldier.state == Unit.STATE_ATTACK_MOVE and soldier.move_target == slot, "blocked shortcut preserves attack-move and safe waypoints")
	_expect(NavSystem.path_metrics().passage_exits == 1 and NavSystem.path_metrics().passage_shortcuts == 0 and NavSystem.path_metrics().queries == 0, "blocked exit never requests speculative path")
	soldier.global_position = start
	soldier.move_to(slot)
	soldier._custom_path = [Vector3.ZERO, exit_point, Vector3(2, 0, 6), slot]
	soldier._custom_path_index = 0
	soldier._refresh_passage_route()
	_expect(soldier._passage_axis != Vector3.ZERO, "new march recognizes passage again")
	soldier.stop()
	_expect(soldier._passage_axis == Vector3.ZERO and soldier._custom_path.is_empty(), "stop clears passage state")
	NavSystem.release_area(1203)
	NavSystem.release_area(1202)
	NavSystem.release_area(1201)
