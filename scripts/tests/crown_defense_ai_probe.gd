extends Node3D
const AI = preload("res://scripts/ai/ai_controller.gd")
const Planner = preload("res://scripts/ai/crown_defense_planner.gd")
const Barrier = preload("res://scripts/maps/crown_barriers.gd")
var failures: Array[String] = []


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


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


func _finish_pending(builder: Unit, home: Vector3) -> Building:
	var id: StringName = builder.pending_structure_id()
	if id == &"":
		return null
	var pos: Vector3 = builder.pending_structure_position()
	var normal := Vector3.RIGHT if Barrier.north_south(id) else Vector3.BACK
	if (home - pos).dot(normal) < 0.0:
		normal = -normal
	builder.global_position = pos + normal * 2.9
	builder._spawn_pending_building()
	var result: Building = null
	for node in GameState.get_player(builder.team).buildings:
		if is_instance_valid(node) and node is Building and node.get_building_id() == id and node.global_position.distance_squared_to(pos) < 0.01:
			result = node
			break
	if result != null:
		result.set_physics_process(false)
		result._register_nav_obstacle()
		result._construction_tick(100.0)
		builder._build_tick(0.0)
	return result


func _ready() -> void:
	GameState.reset_match()
	GameState.register_player(1, GameState.AI, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(55, 40)
	var home: Building = _building(&"keep", 1, Vector3(-30, 0, 0))
	var enemy: Building = _building(&"keep", 2, Vector3(30, 0, 0))
	_building(&"farm", 1, Vector3(-30, 0, 8))
	_building(&"farm", 1, Vector3(-30, 0, -8))
	_building(&"mine", 1, Vector3(-38, 0, 8))
	_building(&"barracks", 1, Vector3(-38, 0, 0))
	_building(&"tower", 1, Vector3(-38, 0, -8))
	var builder: Unit = _unit(&"mason", 1, Vector3(-25, 0, 0))
	var controller := AI.new()
	controller.team = 1
	controller.difficulty_level = "Normal"
	add_child(controller)
	controller.set_process(false)
	controller._keep = home
	var p := GameState.get_player(1) as Player
	GameState.match_time = 179.0
	_expect(not controller._try_defensive_line(enemy), "no premature defenses")
	GameState.match_time = 180.0
	var gold: int = p.gold
	var plan: Array[Dictionary] = Planner.choose_layout(get_tree(), 1, home.global_position, enemy.global_position, 1)
	_expect(plan.size() == 3, "normal front has gate and two walls")
	var horizontal: Array[Dictionary] = Planner.slots_at(Vector3(0, 0, 10), false, 2)
	_expect(horizontal.size() == 5 and horizontal[0]["id"] == &"gate" and horizontal[4]["position"] == Vector3(8, 0, 10), "hard horizontal front has five correctly spaced segments")
	_expect(int(Planner.profile(&"easy")["half"]) == 1 and float(Planner.profile(&"easy")["at"]) > float(Planner.profile(&"normal")["at"]), "easy builds later")
	if plan.size() == 3:
		_expect(plan[0]["id"] == &"gate_ns", "front faces enemy along X")
		var center: Vector3 = plan[0]["position"]
		_expect(Planner.slot_status(get_tree(), 1, plan[0]) == Planner.EMPTY, "clear center")
		NavSystem.disable_area(center, 1, 1)
		_expect(Planner.slot_status(get_tree(), 1, plan[0]) == Planner.BLOCKED, "static grid obstacle rejected")
		NavSystem.enable_area(center, 1, 1)
	p.gold = 279
	_expect(not controller._try_defensive_line(enemy), "budget buffer prevents fortification")
	p.gold = gold
	_expect(controller._try_defensive_line(enemy), "AI dispatches a gate")
	_expect(builder.pending_structure_id() == &"gate_ns", "gate first")
	_expect(p.gold == gold and controller._pending_build_cost() == 100, "gate cost reserved, not charged twice")
	_expect(not controller._try_defensive_line(enemy), "no duplicate while traveling")
	if not controller._defense_plan.is_empty():
		var reserved: Vector3 = controller._defense_plan[1]["position"]
		_expect(not controller._spot_clear(reserved, Vector2.ONE), "ordinary buildings respect planned defensive sites")
	var gate: Building = _finish_pending(builder, home.global_position)
	_expect(gate != null and p.gold == gold - 100, "gate constructed and paid once")
	if gate != null:
		controller._manage_defense_gates()
		_expect(gate.gate_open, "peaceful gate opens")
		var center: Vector3 = gate.global_position
		_expect(NavSystem.has_line_of_sight(center - Vector3(5, 0, 0), center + Vector3(5, 0, 0)), "friendly passage remains clear")
		_expect(controller._try_defensive_line(enemy), "next wall dispatched")
		var wall: Building = _finish_pending(builder, home.global_position)
		_expect(wall != null and p.gold == gold - 160, "first wall constructed")
		_expect(controller._try_defensive_line(enemy), "second wall dispatched")
		var other: Building = _finish_pending(builder, home.global_position)
		_expect(other != null and p.gold == gold - 220, "second wall constructed")
		_expect(controller._defense_count() == 3 and not controller._try_defensive_line(enemy), "normal limit prevents unlimited walls")
		var recovered: Array[Dictionary] = Planner.choose_layout(get_tree(), 1, home.global_position, enemy.global_position, 1)
		_expect(not recovered.is_empty() and recovered[0]["position"] == center, "layout recovered from existing structures")
		var raider: Unit = _unit(&"pit_reaver", 2, center + Vector3(8, 0, 0))
		builder.global_position = center
		controller._manage_defense_gates()
		_expect(gate.gate_open, "occupied passage prevents closure")
		builder.global_position = center - Vector3(4, 0, 0)
		controller._manage_defense_gates()
		_expect(not gate.gate_open, "approaching combat unit closes gate")
		_expect(not NavSystem.has_line_of_sight(center - Vector3(5, 0, 0), center + Vector3(5, 0, 0)), "closed gate blocks navigation")
		raider.global_position = center + Vector3(12, 0, 0)
		controller._manage_defense_gates()
		_expect(not gate.gate_open, "hysteresis prevents premature reopening")
		raider.global_position = center + Vector3(16, 0, 0)
		controller._manage_defense_gates()
		_expect(gate.gate_open, "gate opens once threats retreat")
		if wall != null:
			var wp: Vector3 = wall.global_position
			_expect(not NavSystem.has_line_of_sight(wp - Vector3(5, 0, 0), wp + Vector3(5, 0, 0)), "opening gate preserves neighboring wall")
		p.kind = GameState.HUMAN
		raider.global_position = center + Vector3(8, 0, 0)
		controller._manage_defense_gates()
		_expect(gate.gate_open, "human gate is never automated")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Defense AI] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
