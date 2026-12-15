extends Node3D
const AI = preload("res://scripts/ai/ai_controller.gd")
const Recovery = preload("res://scripts/ai/crown_recovery_planner.gd")
const Battle = preload("res://scripts/ai/crown_battle_planner.gd")
const Catalog = preload("res://scripts/data/faction_catalog.gd")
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


func _ready() -> void:
	GameState.reset_match()
	GameState.register_player(1, GameState.AI, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(75, 50)
	var home: Building = _building(&"keep", 1, Vector3(-45, 0, 0))
	var enemy: Building = _building(&"keep", 2, Vector3(45, 0, 0))
	var gate: Building = _building(&"gate_ns", 2, Vector3(25, 0, 0))
	var controller := AI.new()
	controller.team = 1
	add_child(controller)
	controller.set_process(false)
	controller._keep = home
	GameState.match_time = 300.0
	var own := GameState.get_player(1) as Player
	var foe := GameState.get_player(2) as Player
	var wounded: Unit = _unit(&"footguard", 1, Vector3(0, 0, 0))
	var wounded_two: Unit = _unit(&"longbow_marshal", 1, Vector3(0, 0, 3))
	var front: Unit = _unit(&"footguard", 1, Vector3(-17, 0, -2))
	var front_two: Unit = _unit(&"lance_knight", 1, Vector3(-17, 0, 3))
	var guard: Unit = _unit(&"footguard", 1, Vector3(-37, 0, 5))
	controller._guard_orders[guard.get_instance_id()] = {}
	var worker: Unit = _unit(&"mason", 1, Vector3(-38, 0, 6))
	var ram: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"ram"), 1, Vector3(-35, 0, -5))
	var foes: Array[Unit] = []
	for i: int in range(6):
		foes.append(_unit(&"pit_reaver", 2, Vector3(4, 0, float(i - 2) * 1.8)))
	var defenses: Array[Building] = controller._enemy_barriers(enemy)
	controller._send_attack_wave(enemy, defenses)
	_expect(controller._formation_orders.is_empty(), "distant wave not held in rally")
	wounded.hp = 12
	wounded_two.hp = 9
	var local: Array[Unit] = [wounded, wounded_two]
	_expect(Recovery.should_retreat(wounded, home.global_position, local, foes), "critically wounded outnumbered attacker qualifies")
	_expect(not Recovery.should_retreat(front, home.global_position, local, foes), "healthy unit holds position")
	_expect(not Recovery.should_retreat(wounded, home.global_position, local, [foes[0]] as Array[Unit]), "one enemy does not trigger retreat")
	_expect(not Recovery.eligible_reserve(worker, home.global_position) and not Recovery.eligible_reserve(ram, home.global_position), "workers and machines excluded from reserve")
	controller._manage_wave_recovery(enemy)
	_expect(controller._retreat_orders.size() == 2, "two wounded members retreat")
	_expect(controller._is_retreating(wounded) and controller._is_retreating(wounded_two), "both wounded assigned safe posts")
	if controller._is_retreating(wounded) and controller._is_retreating(wounded_two):
		var first: Vector3 = controller._retreat_orders[wounded.get_instance_id()]["point"]
		var second: Vector3 = controller._retreat_orders[wounded_two.get_instance_id()]["point"]
		_expect(first != second and first.distance_to(second) >= 2.5, "separate rally positions")
		_expect(wounded.state == Unit.STATE_MOVE and wounded.move_target == first, "retreat uses non-attacking move")
		_expect(NavSystem.has_line_of_sight(first, first) and not NavSystem.find_path(wounded.global_position, first).is_empty(), "reachable safe post")
		_expect(wounded.hp == 12 and wounded_two.hp == 9, "no artificial healing")
		controller._manage_wave_combat(enemy)
		_expect(wounded.state == Unit.STATE_MOVE and wounded.move_target == first, "tactical orders do not cancel retreat")
		controller._send_attack_wave(enemy, defenses)
		_expect(wounded.state == Unit.STATE_MOVE and wounded.move_target == first, "new wave preserves retreat")
		_expect(gate.set_gate_open(true), "gate opens during retreat")
		controller._refresh_breach_orders(enemy, controller._enemy_barriers(enemy))
		_expect(wounded.state == Unit.STATE_MOVE and wounded.move_target == first, "breach retargeting preserves retreat")
		# Reserve units arrive through existing recruitment in real matches;
		# the probe creates them explicitly as healthy, idle local units.
		var reserve_a: Unit = _unit(&"footguard", 1, Vector3(-37, 0, -9))
		var reserve_b: Unit = _unit(&"longbow_marshal", 1, Vector3(-39, 0, 9))
		var reserve_c: Unit = _unit(&"footguard", 1, Vector3(-34, 0, 10))
		front.state = Unit.STATE_ATTACK_MOVE
		front_two.state = Unit.STATE_ATTACK_MOVE
		GameState.match_time = controller._reinforce_next_at + 0.1
		var gold: int = own.gold
		controller._manage_wave_recovery(enemy)
		_expect(controller._wave_members.has(reserve_a.get_instance_id()) and controller._wave_members.has(reserve_b.get_instance_id()), "normal AI dispatches two existing reserves")
		_expect(not controller._wave_members.has(reserve_c.get_instance_id()), "reinforcement batch bounded")
		_expect(reserve_a.state == Unit.STATE_ATTACK_MOVE and reserve_b.state == Unit.STATE_ATTACK_MOVE, "reinforcements advance toward surviving frontline")
		_expect(own.gold == gold, "no extra recruitment or cost")
		controller._manage_wave_recovery(enemy)
		_expect(not controller._wave_members.has(reserve_c.get_instance_id()), "cooldown prevents repeated dispatch")
		wounded.global_position = first
		wounded_two.global_position = second
		wounded.state = Unit.STATE_IDLE
		wounded_two.state = Unit.STATE_IDLE
		controller._manage_wave_recovery(enemy)
		_expect(controller._is_retreating(wounded), "arrival begins regrouping")
		var original_deadline: float = controller._retreat_orders[wounded.get_instance_id()]["deadline"]
		# An interrupted rest does not permit indefinitely extending the regroup.
		wounded.global_position = first + Vector3(0, 0, 2.0)
		controller._manage_wave_recovery(enemy)
		wounded.global_position = first
		wounded.state = Unit.STATE_IDLE
		controller._manage_wave_recovery(enemy)
		_expect(is_equal_approx(float(controller._retreat_orders[wounded.get_instance_id()]["deadline"]), original_deadline), "repeat arrival preserves deadline")
		GameState.match_time += Recovery.REST_SECONDS + 0.1
		controller._manage_wave_recovery(enemy)
		_expect(not controller._is_retreating(wounded) and wounded.state == Unit.STATE_ATTACK_MOVE, "regrouped soldier resumes strategic attack")
		_expect(wounded.move_target == enemy.global_position and wounded.hp == 12, "objective updated without healing")
		wounded.global_position = Vector3.ZERO
		wounded.attack_target(foes[0])
		controller._manage_wave_recovery(enemy)
		_expect(not controller._is_retreating(wounded), "unhealed soldier cannot repeatedly retreat")
		wounded.heal(wounded.max_hp)
		controller._manage_wave_recovery(enemy)
		_expect(not controller._retreat_locks.has(wounded.get_instance_id()), "existing healing resets retreat lock")
		wounded.hp = 12
		controller._manage_wave_recovery(enemy)
		_expect(controller._is_retreating(wounded), "recovered then wounded unit can retreat again")
		var removed_id: int = wounded.get_instance_id()
		own.remove_unit(wounded)
		wounded.free()
		controller._manage_wave_recovery(enemy)
		_expect(not controller._retreat_orders.has(removed_id) and not controller._retreat_locks.has(removed_id), "removed soldier records cleaned")
	_expect(not controller._is_retreating(guard) and guard.state == Unit.STATE_IDLE and worker.state == Unit.STATE_IDLE, "defenders and economy untouched")
	_expect(ram.state == Unit.STATE_ATTACK, "machine retains structural order")
	_expect(int(Recovery.profile(&"easy")["retreat"]) == 2 and int(Recovery.profile(&"hard")["reinforce"]) == 3, "difficulty limits")
	own.kind = GameState.HUMAN
	controller._manage_wave_recovery(enemy)
	_expect(controller._retreat_orders.is_empty() and controller._retreat_locks.is_empty(), "human team never automated")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Recovery AI] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
