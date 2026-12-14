extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var unit_source: String = _read_source("res://scripts/core/unit.gd")
	var building_source: String = _read_source("res://scripts/core/building.gd")
	var world_builder_source: String = _read_source("res://scripts/maps/map_world_builder.gd")
	var nav_source: String = _read_source("res://scripts/globals/nav_system.gd")
	var project: String = _read_source("res://project.godot")
	var construct: String = _read_source("res://CONSTRUCT.md")
	var plan: String = _read_source("res://docs/plans/v0.3.md")

	for token: String in [
		"const NAV_AGENT_PATH_DESIRED_DISTANCE := 0.9",
		"const NAV_AGENT_TARGET_DESIRED_DISTANCE := 1.35",
		"const NAV_AGENT_RADIUS := 0.45",
		"const NAV_AGENT_NEIGHBOR_DISTANCE := 3.0",
		"const NAV_AGENT_MAX_NEIGHBORS := 6",
		"const NAV_AGENT_TIME_HORIZON_AGENTS := 0.6",
		"const NAV_AGENT_TIME_HORIZON_OBSTACLES := 0.4",
	]:
		_expect(unit_source.contains(token), "Unit navigation tuning defines `%s`" % token)

	for token: String in [
		"_agent.path_desired_distance = NAV_AGENT_PATH_DESIRED_DISTANCE",
		"_agent.target_desired_distance = NAV_AGENT_TARGET_DESIRED_DISTANCE",
		"_agent.radius = NAV_AGENT_RADIUS",
		"_agent.neighbor_distance = NAV_AGENT_NEIGHBOR_DISTANCE",
		"_agent.max_neighbors = NAV_AGENT_MAX_NEIGHBORS",
		"_agent.time_horizon_agents = NAV_AGENT_TIME_HORIZON_AGENTS",
		"_agent.time_horizon_obstacles = NAV_AGENT_TIME_HORIZON_OBSTACLES",
		"_agent.use_3d_avoidance = false",
		"_agent.keep_y_velocity = false",
		"_agent.velocity_computed.connect(_on_nav_velocity_computed)",
	]:
		_expect(unit_source.contains(token), "Unit applies navigation tuning `%s`" % token)

	for token: String in [
		"func _apply_or_request_navigation_velocity(desired_velocity: Vector3) -> void:",
		"_nav_velocity_pending = true",
		"_agent.velocity = desired_velocity",
		"func _on_nav_velocity_computed(safe_velocity: Vector3) -> void:",
		"func _state_accepts_navigation_velocity() -> bool:",
		"func _apply_navigation_velocity(next_velocity: Vector3) -> void:",
		"move_and_slide()",
		"func _halt_navigation_velocity() -> void:",
		"_agent.velocity = Vector3.ZERO",
	]:
		_expect(unit_source.contains(token), "Unit uses NavigationAgent3D avoidance velocity `%s`" % token)

	_expect(plan.contains("scripts/tests/navigation_agent_tuning_probe.gd"),
		"v0.3 plan names the navigation tuning probe")
	_expect_nav_system_contract(unit_source, building_source, world_builder_source, nav_source, project, construct, plan)

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] navigation agent tuning probe")
	quit(0)


func _expect_nav_system_contract(unit_source: String, building_source: String,
		world_builder_source: String, nav_source: String, project: String,
		construct: String, plan: String) -> void:
	_expect(project.contains("NavSystem=\"*res://scripts/globals/nav_system.gd\""),
		"NavSystem grid autoload is registered")
	for token: String in [
		"extends Node",
		"var astar: AStar3D = null",
		"func build_grid(",
		"AStar3D.new()",
		"astar.connect_points",
		"astar.set_point_disabled",
		"func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:",
		"func has_line_of_sight(from_world: Vector3, to_world: Vector3) -> bool:",
	]:
		_expect(nav_source.contains(token), "NavSystem provides custom grid pathing token `%s`" % token)
	for token: String in [
		"const PATH_TRACE_ENABLED := false",
		"var _custom_path: Array[Vector3] = []",
		"func _plan_custom_path(world_pos: Vector3) -> void:",
		"NavSystem.find_path(global_position, world_pos)",
		"_custom_path.append(world_pos)",
		"agent around for RVO avoidance",
	]:
		_expect(unit_source.contains(token), "Unit uses NavSystem route contract `%s`" % token)
	for token: String in [
		"NavSystem.build_grid(size.x * 0.5, size.y * 0.5)",
		"not NavSystem.is_ready_for_queries()",
	]:
		_expect(world_builder_source.contains(token) or unit_source.contains(token),
			"NavSystem build/query fallback token `%s` is present" % token)
	_expect(not world_builder_source.contains("NavigationServer3D.set_debug_enabled(true)"),
		"MapWorldBuilder keeps the engine navigation debug overlay disabled by default")
	for token: String in [
		"call_deferred(&\"_register_nav_obstacle\")",
		"NavSystem.disable_area(global_position, fp.x, fp.y)",
		"NavSystem.enable_area(global_position, fp.x, fp.y)",
	]:
		_expect(building_source.contains(token), "Building releases NavSystem obstacle cells on death / setup `%s`" % token)
	_expect(construct.contains("NavSystem") and construct.contains("AStar3D"),
		"CONSTRUCT documents NavSystem AStar3D pathing")
	_expect(construct.contains("NavigationAgent3D remains only for RVO avoidance"),
		"CONSTRUCT documents the NavigationAgent3D RVO-only role")
	_expect(plan.contains("NavSystem") and plan.contains("custom AStar3D"),
		"v0.3 plan documents the custom AStar3D route layer")


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
