extends Node3D
const AI = preload("res://scripts/ai/ai_controller.gd")
const Planner = preload("res://scripts/ai/crown_siege_planner.gd")
const Catalog = preload("res://scripts/data/faction_catalog.gd")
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


func _unit(id: StringName, team: int, pos: Vector3) -> Unit:
	var unit := Unit.new()
	unit.setup(id, team)
	add_child(unit)
	unit.global_position = pos
	unit.set_physics_process(false)
	return unit


func _ready() -> void:
	GameState.reset_match()
	GameState.register_player(1, GameState.AI, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(48, 36)
	var own: Building = _building(&"keep", 1, Vector3(-24, 0, 0))
	var enemy: Building = _building(&"keep", 2, Vector3(24, 0, 0))
	_building(&"farm", 1, Vector3(-24, 0, 7))
	_building(&"farm", 1, Vector3(-24, 0, -7))
	_building(&"barracks", 1, Vector3(-32, 0, 0))
	var builder: Unit = _unit(&"mason", 1, Vector3(-19, 0, 0))
	var controller := AI.new()
	controller.team = 1
	add_child(controller)
	controller.set_process(false)
	controller._keep = own
	GameState.match_time = 150.0
	_expect(controller._enemy_keep() == enemy, "AI team one targets enemy, not human team/self")
	_expect(not controller._needs_siege_workshop(0), "no early siege without fortifications")
	var gate: Building = _building(&"gate_ns", 2, Vector3(12, 0, 0))
	var wall: Building = _building(&"wall_ns", 2, Vector3(12, 0, 4))
	var far: Building = _building(&"wall_ns", 2, Vector3(12, 0, 19))
	var defenses: Array[Building] = controller._enemy_barriers(enemy)
	_expect(Planner.threat_score(defenses) == 4, "closed gate and walls detected")
	_expect(Planner.choose_breach(own.global_position, enemy.global_position, defenses) == gate, "approach gate preferred to off-axis walls")
	_expect(controller._needs_siege_workshop(4), "core economy enables workshop against defenses")
	var p := GameState.get_player(1) as Player
	var initial: int = p.gold
	_expect(controller._try_siege_workshop(), "AI dispatches workshop builder")
	_expect(p.gold == initial, "no gold spent at dispatch")
	_expect(controller._pending_build_count(&"siege_workshop") == 1, "one reserved workshop order")
	_expect(controller._pending_build_cost() == 400, "pending cost reserved")
	_expect(not controller._can_spend(initial - 399), "other spending respects reservation")
	_expect(not controller._needs_siege_workshop(4), "no duplicate workshop while builder travels")
	builder.global_position = builder.pending_structure_position() + Vector3(0, 0, -2.9)
	builder._spawn_pending_building()
	_expect(p.gold == initial - 400, "construction paid exactly once")
	_expect(controller._pending_build_cost() == 0, "reservation cleared when foundation exists")
	var workshop: Building = null
	for node in p.buildings:
		if is_instance_valid(node) and node.get_building_id() == &"siege_workshop":
			workshop = node as Building
	_expect(workshop != null, "actual foundation exists")
	if workshop != null:
		workshop.set_physics_process(false)
		workshop._construction_tick(100.0)
		_expect(not workshop.under_construction, "workshop finishes")
		controller._train_siege_units(4)
		var cat_id: StringName = Catalog.siege_unit_id(&"dardanor", &"catapult")
		var ram_id: StringName = Catalog.siege_unit_id(&"dardanor", &"ram")
		_expect(workshop.queue == [cat_id], "first machine is catapult")
		controller._train_siege_units(4)
		_expect(workshop.queue.size() == 1, "workshop queue bounded")
		# Exercise the same production routine used in real matches.
		workshop._producer_tick(100.0)
		var catapult: Unit = null
		for node in p.units:
			if is_instance_valid(node) and node is Unit and node.unit_id == cat_id:
				catapult = node
				break
		_expect(catapult != null, "queue produces a live catapult")
		controller._train_siege_units(4)
		_expect(workshop.queue == [ram_id], "normal difficulty adds a ram after catapult")
		_expect(controller._siege_count(&"catapult") == 1 and controller._siege_count(&"ram") == 1, "counts live plus queued machines")
		var escort: Unit = _unit(&"footguard", 1, Vector3(-13, 0, 0))
		controller._send_attack_wave(enemy, defenses)
		if catapult != null:
			_expect(catapult.target == gate and catapult.state == Unit.STATE_ATTACK, "siege explicitly attacks breach")
		_expect(escort.state == Unit.STATE_ATTACK_MOVE and escort.move_target == gate.global_position, "escort advances with attack-move")
		_expect(builder.state == Unit.STATE_BUILD, "builder not sent to attack")
		_expect(gate.set_gate_open(true), "gate can open")
		_expect(not Planner.is_blocking_barrier(gate), "open gate is not a breach target")
		controller._refresh_breach_orders(enemy, controller._enemy_barriers(enemy))
		if catapult != null:
			_expect(catapult.target == wall, "next blocking wall chosen after gate opens")
		GameState.get_player(2).remove_building(wall)
		wall.free()
		controller._refresh_breach_orders(enemy, controller._enemy_barriers(enemy))
		if catapult != null:
			_expect(catapult.target == enemy, "army advances to enemy keep after corridor clears")
	_expect(Planner.quotas(&"easy", 4).get(&"catapult") == 1 and Planner.quotas(&"easy", 4).get(&"ram") == 0, "easy quota")
	_expect(Planner.quotas(&"hard", 4).get(&"catapult") == 2 and Planner.quotas(&"hard", 4).get(&"ram") == 1, "hard quota")
	_expect(Planner.quotas(&"normal", 1).is_empty(), "single isolated wall does not require siege")
	_expect(is_instance_valid(far), "off-axis wall remains untouched by corridor heuristic")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Siege AI] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
