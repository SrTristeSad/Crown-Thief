extends Node3D
const AI = preload("res://scripts/ai/ai_controller.gd")
const Economy = preload("res://scripts/ai/crown_economy_planner.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _building(id: StringName, team: int, pos: Vector3) -> Building:
	var building := Building.new()
	building.setup(id, team, true)
	add_child(building)
	building.global_position = pos
	building.set_physics_process(false)
	building._register_nav_obstacle()
	return building


func _worker(pos: Vector3) -> Unit:
	var worker := Unit.new()
	worker.setup(&"mason", 1)
	add_child(worker)
	worker.global_position = pos
	worker.set_physics_process(false)
	return worker


func _ready() -> void:
	GameState.reset_match()
	GameState.register_player(1, GameState.AI, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(60, 45)
	var home: Building = _building(&"keep", 1, Vector3(-25, 0, 0))
	_building(&"keep", 2, Vector3(35, 0, 0))
	var mine: Building = _building(&"mine", 1, Vector3(-17, 0, 0))
	var farm: Building = _building(&"farm", 1, Vector3(-25, 0, 8))
	var far_farm: Building = _building(&"farm", 1, Vector3(-25, 0, -19))
	var worker: Unit = _worker(Vector3(-20, 0, 3))
	var controller := AI.new()
	controller.team = 1
	controller.difficulty_level = "Normal"
	add_child(controller)
	controller.set_process(false)
	controller._keep = home
	var p := GameState.get_player(1) as Player
	_expect(Economy.capacity(p) == 3, "one slot per finished economy site")
	# The synchronous placement snapshot must preserve the original
	# clearance rules and include buildings of both teams.
	var footprint: Vector2 = FactionDB.building(&"farm").footprint
	var half: Vector2 = footprint * 0.5
	var blocked: Array[Vector4] = controller._placement_footprints()
	_expect(not controller._spot_clear_with_footprints(home.global_position, half, blocked), "own keep blocks placement")
	_expect(not controller._spot_clear_with_footprints(Vector3(35, 0, 0), half, blocked), "enemy keep blocks placement")
	_expect(not controller._spot_clear_with_footprints(Vector3(1000, 0, 0), half, blocked), "outside grid rejected")
	var open_point: Vector3 = controller._find_free_spot(footprint)
	_expect(open_point.is_finite() and controller._spot_clear(open_point, half), "spiral finds legal site")
	var obstacle: Building = _building(&"farm", 2, open_point)
	_expect(not controller._spot_clear(open_point, half), "next snapshot sees new enemy construction")
	obstacle.free()
	_expect(controller._spot_clear(open_point, half), "next snapshot sees removed construction")
	_expect(Economy.worker_target(3, &"normal") == 4, "three productive workers plus builder")
	_expect(Economy.worker_target(10, &"easy") == 4 and Economy.worker_target(10, &"hard") == 8, "difficulty caps")
	_expect(Economy.worker_target(0, &"normal") == 2, "minimum workforce")
	for i: int in range(4):
		controller._train_builder_if_low()
	_expect(home.queue.size() == 3, "live and queued workers counted")
	_expect(Economy.yield_estimate(worker, mine, home) > Economy.yield_estimate(worker, farm, home), "nearby higher-rate mine preferred")
	_expect(Economy.yield_estimate(worker, farm, home) > Economy.yield_estimate(worker, far_farm, home), "transport time reduces yield")
	var worker_two: Unit = _worker(Vector3(-22, 0, 3))
	var worker_three: Unit = _worker(Vector3(-21, 0, -4))
	var spare: Unit = _worker(Vector3(-28, 0, 5))
	controller._dispatch_harvesters()
	_expect(worker._harvest_target == mine, "first worker uses productive mine")
	_expect(mine.active_harvester_count() == 1 and farm.active_harvester_count() == 1 and far_farm.active_harvester_count() == 1, "all sites staffed within capacity")
	_expect(spare.state == Unit.STATE_IDLE and worker._custom_path.size() > 0, "spare worker and initialized harvest path")
	farm.hp = farm.max_hp - 1
	controller._dispatch_repairs()
	_expect(spare.state == Unit.STATE_IDLE and worker.is_harvesting(), "minor damage ignored")
	home.hp = int(home.max_hp * 0.50)
	controller._dispatch_repairs()
	_expect(spare.state == Unit.STATE_REPAIR and spare._repair_target == home, "spare repairs critical keep")
	_expect(spare._custom_path.size() > 0, "repair path initialized")
	_expect(worker.is_harvesting() and worker_two.is_harvesting() and worker_three.is_harvesting(), "production preserved")
	spare.stop()
	home.hp = home.max_hp
	controller._economy_peak = Economy.capacity(p, false)
	var displaced: Array[Unit] = []
	for collector: Unit in [worker, worker_two, worker_three]:
		if collector._harvest_target == farm or collector._harvest_target == far_farm:
			displaced.append(collector)
			collector._harvest_cargo = 7
	_expect(displaced.size() == 2, "two workers actually assigned to lost farms")
	farm._die()
	far_farm._die()
	for collector: Unit in displaced:
		collector._harvest_tick(0.0)
		_expect(collector.harvest_cargo() == 7 and collector.state == Unit.STATE_IDLE, "lost source releases worker without deleting cargo")
	_expect(Economy.capacity(p) == 1 and controller._needs_economy_recovery(), "loss of established economy detected")
	var gold: int = p.gold
	p.gold = 99
	_expect(not controller._try_economy_recovery() and controller._spending_floor == 100, "reserve replacement budget")
	_expect(not controller._can_spend(1), "other spending blocked")
	p.gold = gold
	controller._spending_floor = 0
	_expect(controller._try_economy_recovery(), "replacement farm ordered")
	_expect(controller._pending_build_count(&"farm") == 1 and Economy.capacity(p) == 2, "pending capacity counted")
	_expect(int(controller._pending_build_counts().get(&"farm", 0)) == 1, "single scan counts pending farm")
	for candidate: Unit in [worker, worker_two, worker_three, spare]:
		if candidate.pending_structure_id() == &"farm":
			_expect(not controller._spot_clear(candidate.pending_structure_position(), half), "pending structure blocks duplicate placement")
	_expect(not controller._needs_economy_recovery() and p.gold == gold, "no duplicate order or double payment")
	_expect(not Economy.recovery_needed(1, 1), "first-source opening preserved")
	p.kind = GameState.HUMAN
	_expect(not controller._needs_economy_recovery(), "human economy not automated")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Economy AI] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
