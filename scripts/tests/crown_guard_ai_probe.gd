extends Node3D
const AI = preload("res://scripts/ai/ai_controller.gd")
const Planner = preload("res://scripts/ai/crown_guard_planner.gd")
const Catalog = preload("res://scripts/data/faction_catalog.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _building(id: StringName, team: int, pos: Vector3) -> Building:
	var b := Building.new()
	b.setup(id, team, true)
	add_child(b)
	b.global_position = pos
	b.set_physics_process(false)
	b._register_nav_obstacle()
	return b


func _unit(id: StringName, team: int, pos: Vector3) -> Unit:
	var u := Unit.new()
	u.setup(id, team)
	add_child(u)
	u.global_position = pos
	u.set_physics_process(false)
	return u


func _ready() -> void:
	GameState.reset_match()
	GameState.register_player(1, GameState.AI, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(65, 40)
	var home: Building = _building(&"keep", 1, Vector3(-30, 0, 0))
	var enemy: Building = _building(&"keep", 2, Vector3(30, 0, 0))
	var farm: Building = _building(&"farm", 1, Vector3(-24, 0, 8))
	var gate: Building = _building(&"gate_ns", 1, Vector3(-18, 0, 0))
	var mine: Building = _building(&"mine", 1, Vector3(-30, 0, -9))
	var builder: Unit = _unit(&"mason", 1, Vector3(-26, 0, -5))
	var ram: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"ram"), 1, Vector3(-26, 0, -7))
	var ai := AI.new()
	ai.team = 1
	add_child(ai)
	ai.set_process(false)
	ai._keep = home
	GameState.match_time = 150.0
	var p := GameState.get_player(1) as Player
	var foe := GameState.get_player(2) as Player
	var assets: Array[Building] = Planner.protected_assets(p, home, enemy.global_position)
	_expect(assets.size() == 4 and assets[0] == gate and assets[1] == farm, "gate and exposed economic assets prioritized")
	_expect(assets.has(mine), "mine protected")
	_expect(not Planner.eligible(builder) and not Planner.eligible(ram), "builders and siege excluded")
	_expect(Planner.quota(&"easy", 20, true) == 1 and Planner.quota(&"hard", 20, true) == 3, "difficulty caps reserve")
	_expect(Planner.quota(&"normal", 1, true) == 0, "last soldier is not held back")
	var soldiers: Array[Unit] = []
	for n: int in range(4):
		soldiers.append(_unit(&"footguard", 1, Vector3(-24, 0, float(n - 2))))
	ai._manage_base_guards(enemy)
	_expect(ai._guard_orders.is_empty(), "minimum first wave is not starved")
	soldiers.append(_unit(&"footguard", 1, Vector3(-24, 0, 4)))
	ai._manage_base_guards(enemy)
	_expect(ai._guard_orders.size() == 1, "one surplus soldier retained")
	var guard: Unit = null
	for soldier: Unit in soldiers:
		if ai._is_guard(soldier):
			guard = soldier
			break
	_expect(guard != null, "guard selected from ordinary local troops")
	if guard != null:
		var first: Vector3 = guard.move_target
		_expect(guard.state == Unit.STATE_MOVE and first.x < gate.global_position.x, "patrol stays inside gate")
		_expect(NavSystem.has_line_of_sight(first, first), "patrol destination walkable")
		_expect(not NavSystem.find_path(guard.global_position, first).is_empty(), "patrol destination reachable")
		ai._manage_base_guards(enemy)
		_expect(guard.move_target == first, "moving patrol not restarted")
		guard.global_position = first
		guard.state = Unit.STATE_IDLE
		ai._manage_base_guards(enemy)
		_expect(guard.move_target != first, "patrol advances to second post")
		ai._maybe_send_wave()
		var advancing: int = 0
		for soldier: Unit in soldiers:
			if soldier != guard and soldier.state == Unit.STATE_ATTACK_MOVE:
				advancing += 1
		_expect(advancing == 4 and guard.state == Unit.STATE_MOVE, "original four soldier wave departs without guard")
		var distant: Unit = _unit(&"pit_reaver", 2, Vector3(28, 0, 10))
		_expect(Planner.nearby_threats(foe, home.global_position, assets).is_empty(), "distant attacker ignored")
		distant.global_position = farm.global_position + Vector3(3, 0, 0)
		ai._manage_base_guards(enemy)
		_expect(guard.state == Unit.STATE_ATTACK and guard.target == distant, "guard intercepts attacker near farm")
		_expect(ai._guard_orders.size() == 1, "outgoing soldiers are not recalled")
		distant.global_position = Vector3(30, 0, 20)
		ai._manage_base_guards(enemy)
		_expect(guard.state == Unit.STATE_MOVE and guard.target == null, "guard returns instead of distant pursuit")
		p.remove_unit(guard)
		guard.free()
		ai._manage_base_guards(enemy)
		_expect(ai._guard_orders.is_empty(), "dead or freed guard pruned")
	_expect(not ai._is_guard(builder) and not ai._is_guard(ram), "worker and machine never assigned patrol")
	p.kind = GameState.HUMAN
	ai._manage_base_guards(enemy)
	_expect(ai._guard_orders.is_empty(), "human team never controlled by guard AI")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Guard AI] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
