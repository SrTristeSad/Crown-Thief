extends Node3D
## A standalone world containing actual Unit instances, not copies of
## their meshes. The benchmark is the only caller of this scene helper.
const Plan = preload("res://scripts/benchmark/crown_benchmark_plan.gd")
const World = preload("res://scripts/maps/map_world_builder.gd")
var _entries: Array[Dictionary] = []
var _units: Array[Unit] = []
var mode: StringName = &"march"
var initial_count: int = 0


func prepare(count: int, workload: StringName) -> bool:
	if not is_inside_tree() or initial_count != 0 or not Plan.valid(count, workload):
		return false
	_entries = Plan.entries(count, workload)
	mode = workload
	initial_count = count
	# The scene is entered from the menu, never layered over a match.
	# Reset offline state; do not touch saved matches or settings.
	MultiplayerState.reset_session()
	Selection.clear()
	Selection.groups.clear()
	MapSession.clear()
	GameState.reset_match()
	GameState.human_team = 1
	GameState.ai_team = 2
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 0)
	GameState.register_player(2, GameState.AI, &"mirgath", 0)
	NavSystem.build_grid(Plan.HALF_X, Plan.HALF_Z)
	var context: Dictionary = World.build_match_environment(self, Plan.world_data())
	if not bool(context.get("ok", false)):
		return false
	var region: NavigationRegion3D = context.get("nav_region")
	if is_instance_valid(region):
		region.bake_navigation_mesh(false)
	return true


func spawn_batch(limit: int = Plan.SPAWN_BATCH) -> int:
	var count: int = mini(maxi(0, limit), initial_count - _units.size())
	for i: int in range(count):
		var entry: Dictionary = _entries[_units.size()]
		var unit := Unit.new()
		unit.setup(entry["id"], int(entry["team"]))
		unit.position = entry["start"]
		unit.rotation.y = float(entry["yaw"])
		add_child(unit)
		# Keep the starting workload stable during incremental creation.
		unit.set_physics_process(false)
		_units.append(unit)
	return count


func spawned_count() -> int:
	return _units.size()


func begin_warmup() -> bool:
	if initial_count <= 0 or _units.size() != initial_count:
		return false
	# No normal AI controller, victory objective or HUD is present.
	GameState.start_match()
	for unit: Unit in _units:
		if is_instance_valid(unit):
			unit.set_physics_process(true)
	return true


func issue_orders() -> int:
	var applied: int = 0
	for i: int in range(_units.size()):
		var node: Variant = _units[i]
		if not is_instance_valid(node) or not node is Unit or node.dead:
			continue
		var unit: Unit = node
		if mode == &"battle":
			unit.attack_move_to(_entries[i]["goal"])
		else:
			unit.move_to(_entries[i]["goal"])
		applied += 1
	return applied


func counts() -> Dictionary:
	var data: Dictionary = {"alive": 0, "team1": 0, "team2": 0, "moving": 0, "fighting": 0, "waiting": 0, "arrived": 0}
	for i: int in range(_units.size()):
		var node: Variant = _units[i]
		if not is_instance_valid(node) or not node is Unit or node.dead:
			continue
		var unit: Unit = node
		data.alive += 1
		if unit.team == 1:
			data.team1 += 1
		else:
			data.team2 += 1
		if unit.state in [Unit.STATE_MOVE, Unit.STATE_ATTACK_MOVE]:
			data.moving += 1
		elif unit.state == Unit.STATE_ATTACK:
			data.fighting += 1
		if unit._route_waiting:
			data.waiting += 1
		if unit.global_position.distance_to(_entries[i]["goal"]) <= 1.6:
			data.arrived += 1
	return data


func freeze() -> void:
	# Only after the measurement/abort: do not leave the test fighting
	# or consuming physics while the user reads the results.
	GameState.match_active = false
	for node in _units:
		if is_instance_valid(node) and node is Unit and not node.dead:
			node.stop()
			node.set_physics_process(false)
			if is_instance_valid(node._agent):
				node._agent.avoidance_enabled = false
	process_mode = Node.PROCESS_MODE_DISABLED


func _exit_tree() -> void:
	# The whole arena is a disposable scene. A subsequent skirmish
	# creates a fresh map/grid and normal match state.
	GameState.reset_match()
	Selection.clear()
	Selection.groups.clear()
