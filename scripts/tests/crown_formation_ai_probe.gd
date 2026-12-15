extends Node3D
const AI = preload("res://scripts/ai/ai_controller.gd")
const Planner = preload("res://scripts/ai/crown_formation_planner.gd")
const Siege = preload("res://scripts/ai/crown_siege_planner.gd")
const Recovery = preload("res://scripts/ai/crown_recovery_planner.gd")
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
	NavSystem.build_grid(75, 50)
	var home: Building = _building(&"keep", 1, Vector3(-45, 0, 0))
	var enemy: Building = _building(&"keep", 2, Vector3(45, 0, 0))
	var gate: Building = _building(&"gate_ns", 2, Vector3(25, 0, 0))
	var ai := AI.new()
	ai.team = 1
	add_child(ai)
	ai.set_process(false)
	ai._keep = home
	GameState.match_time = 300.0
	var troops: Array[Unit] = []
	for n: int in range(4):
		troops.append(_unit(&"footguard", 1, Vector3(-39, 0, -5 + n * 2)))
	for n: int in range(2):
		troops.append(_unit(&"longbow_marshal", 1, Vector3(-41, 0, 3 + n * 2)))
		troops.append(_unit(&"lance_knight", 1, Vector3(-38, 0, 6 + n * 2)))
	var catapult: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"catapult"), 1, Vector3(-38, 0, -7))
	var ram: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"ram"), 1, Vector3(-41, 0, -8))
	troops.append(catapult)
	troops.append(ram)
	var worker: Unit = _unit(&"mason", 1, Vector3(-40, 0, 9))
	var guard: Unit = _unit(&"footguard", 1, Vector3(-39, 0, 10))
	ai._guard_orders[guard.get_instance_id()] = {"cursor": 0, "post": -1, "retry": 0.0}
	var layout: Array[Dictionary] = Planner.slots(troops)
	_expect(layout.size() == troops.size(), "every mixed participant receives a slot")
	var front: float = -INF
	var ranged: float = INF
	var artillery: float = INF
	var ram_depth: float = INF
	var flank_sides: Array[float] = []
	for entry: Dictionary in layout:
		var offset: Vector2 = entry["offset"]
		match entry["role"]:
			&"front":
				front = maxf(front, offset.y)
			&"ranged":
				ranged = offset.y
			&"artillery":
				artillery = offset.y
			&"ram":
				ram_depth = offset.y
			&"flank":
				flank_sides.append(offset.x)
	_expect(front > ram_depth and ram_depth > ranged and ranged > artillery, "front, ram, ranged, artillery ordered")
	_expect(flank_sides.size() == 2 and flank_sides[0] * flank_sides[1] < 0.0, "cavalry assigned opposite flanks")
	_test_breach_layout(troops, ram, catapult)
	var defenses: Array[Building] = ai._enemy_barriers(enemy)
	ai._send_attack_wave(enemy, defenses)
	_expect(ai._formation_orders.size() == troops.size(), "AI starts actual mixed formation")
	_expect(ai._formation_phase == Planner.PHASE_RALLY, "rally phase")
	_expect(not ai._in_formation(worker) and not ai._in_formation(guard), "worker and reserve excluded")
	if not ai._formation_orders.is_empty():
		var unique: Dictionary = {}
		for entry: Dictionary in ai._formation_orders:
			var unit: Unit = entry["unit"]
			var point: Vector3 = entry["rally"]
			unique[point] = true
			_expect(unit.move_target == point, "rally uses individual destination")
			_expect(bool(entry.get("breach_lane", false)), "closed fortress with ram uses siege formation")
			var rally_offset: Vector2 = entry["offset"]
			if entry["role"] in [&"front", &"ranged"]:
				_expect(absf(rally_offset.x) >= Planner.BREACH_LANE_HALF_WIDTH, "infantry and ranged rally outside central ram lane")
			elif entry["role"] == &"ram":
				_expect(is_zero_approx(rally_offset.x), "ram rallies on central axis")
			_expect(NavSystem.has_line_of_sight(point, point), "rally destination clear")
			_expect(unit.get_march_move_speed() == unit.get_effective_move_speed(), "rally has no forced speed cap")
			unit.global_position = point
			unit.state = Unit.STATE_IDLE
		_expect(unique.size() == troops.size(), "no two members share a rally destination")
		ai._tick_formation(enemy)
		_expect(ai._formation_phase == Planner.PHASE_APPROACH, "assembled army advances")
		for entry: Dictionary in ai._formation_orders:
			var unit: Unit = entry["unit"]
			_expect(unit.move_target == entry["approach"], "approach preserves siege formation assignment")
			_expect(NavSystem.has_line_of_sight(entry["approach"], entry["approach"]), "siege approach destination remains walkable")
		var speed: float = Planner.march_speed(ai._formation_orders)
		_expect(speed > 0.0 and is_equal_approx(speed, catapult.get_effective_move_speed()), "speed follows slowest machine")
		var soldier: Unit = troops[0]
		_expect(is_equal_approx(soldier.get_march_move_speed(), speed), "infantry marches at group pace")
		_expect(soldier.get_effective_move_speed() >= speed, "base movement stat unchanged")
		var invader: Unit = _unit(&"pit_reaver", 2, soldier.global_position + Vector3(2, 0, 0))
		soldier.attack_target(invader)
		ai._tick_formation(enemy)
		_expect(ai._formation_orders.is_empty(), "enemy contact releases formation")
		_expect(soldier.target == invader, "existing combat preserved")
		_expect(catapult.target == gate and ram.target == gate, "siege receives structural objective")
		_expect(is_equal_approx(soldier.get_march_move_speed(), soldier.get_effective_move_speed()), "march cap cleared")
		for unit: Unit in troops:
			unit.stop()
		ai._send_attack_wave(enemy, defenses)
		if not ai._formation_orders.is_empty():
			GameState.match_time = ai._formation_deadline + 1.0
			ai._tick_formation(enemy)
			_expect(ai._formation_orders.is_empty(), "timeout prevents permanent gathering")
	var small: Array[Unit] = [troops[0], catapult]
	_expect(Planner.slots(small).is_empty(), "small groups use normal attack orders")
	_expect(guard.state == Unit.STATE_IDLE and worker.state == Unit.STATE_IDLE, "reserved units not commanded")
	_test_crossing(ai, gate, enemy, troops, guard, worker)
	_test_crossing_waves(ai, gate, enemy, troops)
	_test_narrow_breach_fallback(troops[0], troops[1], troops[4], ram)
	_test_interior_targets(ai, gate, enemy, troops[0], ram, catapult)
	_test_siege_escorts(ai, enemy, troops, ram, guard, worker)
	_test_siege_recovery(ai, enemy, worker)
	_test_army_regroup(ai, enemy, guard, worker)
	_test_adaptive_siege(ai, enemy)
	for failure: String in failures:
		push_error(failure)
	print("[Crown Formation AI] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _test_breach_layout(troops: Array[Unit], ram: Unit, catapult: Unit) -> void:
	var specialized: Array[Dictionary] = Planner.slots(troops, true)
	var ordinary: Array[Dictionary] = Planner.slots(troops)
	_expect(specialized.size() == troops.size() and ordinary.size() == troops.size(), "siege layout retains every participant")
	var ram_depth: float = INF
	var front_depth: float = -INF
	var ranged_depth: float = INF
	var artillery_depth: float = INF
	var front_left: bool = false
	var front_right: bool = false
	for entry: Dictionary in specialized:
		var offset: Vector2 = entry["offset"]
		_expect(bool(entry.get("breach_lane", false)), "siege slot tagged as specialized")
		match entry["role"]:
			&"front":
				front_depth = maxf(front_depth, offset.y)
				front_left = front_left or offset.x <= -Planner.BREACH_LANE_HALF_WIDTH
				front_right = front_right or offset.x >= Planner.BREACH_LANE_HALF_WIDTH
				_expect(absf(offset.x) >= Planner.BREACH_LANE_HALF_WIDTH, "infantry wings leave central lane")
			&"ram":
				ram_depth = offset.y
				_expect(is_zero_approx(offset.x) and entry["unit"] == ram, "ram assigned to centre")
			&"ranged":
				ranged_depth = minf(ranged_depth, offset.y)
				_expect(absf(offset.x) >= Planner.BREACH_LANE_HALF_WIDTH, "ranged support leaves lane open")
			&"artillery":
				artillery_depth = offset.y
				_expect(entry["unit"] == catapult, "catapult remains rear artillery")
			&"flank":
				_expect(absf(offset.x) > Planner.BREACH_LANE_HALF_WIDTH, "cavalry remains on outside flank")
	_expect(front_left and front_right and front_depth > ram_depth and ram_depth > ranged_depth and ranged_depth > artillery_depth, "two infantry wings cover ram ahead of ranged and artillery")
	var no_ram: Array[Unit] = []
	for unit: Unit in troops:
		if unit != ram:
			no_ram.append(unit)
	_expect(Planner.slots(no_ram, true) == Planner.slots(no_ram), "catapult-only groups retain ordinary formation")
	_expect(not bool(ordinary[0].get("breach_lane", false)), "normal field formation unchanged")


func _test_narrow_breach_fallback(first: Unit, second: Unit, archer: Unit, ram: Unit) -> void:
	# Isolated narrow-grid fixture: normal two-infantry row fits,
	# but no lateral shift can fit both wings and the dedicated lane.
	NavSystem.build_grid(75, 2)
	var home := Vector3(-45, 0, 0)
	var objective := Vector3(25, 0, 0)
	var units: Array[Unit] = [first, second, archer, ram]
	for i: int in range(units.size()):
		units[i].stop()
		units[i].global_position = home + Vector3(4.0 + float(i) * 2.0, 0, 0)
	var wide: Array[Dictionary] = Planner.plan(units, home, objective, 2.0, true)
	var fallback: Array[Dictionary] = Planner.plan(units, home, objective, 2.0)
	_expect(wide.is_empty(), "wide siege formation rejected on narrow terrain")
	_expect(fallback.size() == units.size(), "ordinary formation still fits narrow terrain")
	for entry: Dictionary in fallback:
		_expect(not bool(entry.get("breach_lane", false)) and NavSystem.has_line_of_sight(entry["rally"], entry["rally"]) and NavSystem.has_line_of_sight(entry["approach"], entry["approach"]), "fallback retains valid individual waypoints")


func _test_crossing(ai: Node, gate: Building, enemy: Building, troops: Array[Unit], guard: Unit, worker: Unit) -> void:
	ai._clear_formation()
	NavSystem.build_grid(75, 50)
	ai._breach_units.clear()
	var chosen: Array[Unit] = [troops[0], troops[4], troops[5], troops[8], troops[9], guard, worker]
	for i: int in range(chosen.size()):
		var unit: Unit = chosen[i]
		unit.stop()
		unit.global_position = Vector3(15, 0, float(i) - 3.0)
		ai._breach_units.append(unit)
	var crossing: Array[Dictionary] = ai._plan_breach_crossing(gate, enemy)
	_expect(crossing.size() == 3, "crossing excludes siege, guards and workers")
	if crossing.size() == 3:
		_expect(crossing[0]["role"] == &"front" and crossing[1]["role"] == &"ranged" and crossing[2]["role"] == &"flank", "crossing uses infantry-led order")
		var front: Vector3 = crossing[0]["approach"]
		var rear: Vector3 = crossing[2]["approach"]
		_expect(front.x > rear.x and rear.x > gate.global_position.x, "distinct points beyond opening")
	gate._register_nav_obstacle()
	_expect(ai._plan_breach_crossing(gate, enemy).is_empty(), "closed passage rejects crossing")


func _test_crossing_waves(ai: Node, gate: Building, enemy: Building, troops: Array[Unit]) -> void:
	ai._clear_formation()
	ai._clear_crossing(null)
	NavSystem.build_grid(75, 50)
	ai._breach_units.clear()
	var chosen: Array[Unit] = [troops[0], troops[1], troops[2], troops[4], troops[5], troops[6], troops[7]]
	for i: int in range(chosen.size()):
		var unit: Unit = chosen[i]
		unit.stop()
		unit.global_position = Vector3(15, 0, float(i) - 3.0)
		ai._breach_units.append(unit)
	# A captured site remains usable after the destroyed barrier node is freed.
	var site: Dictionary = ai._capture_breach_site(gate)
	ai._queue_breach_crossing(site, null, enemy, enemy)
	_expect(ai._crossing_in_progress, "crossing starts from cached site")
	_expect(ai._formation_orders.size() == 3 and ai._crossing_pending.size() == 4, "only first three soldiers advance")
	_expect(ai._in_formation(troops[4]) and troops[4].state == Unit.STATE_IDLE, "waiting ranged unit is reserved")
	for entry: Dictionary in ai._formation_orders:
		_expect(entry["role"] == &"front", "first batch contains infantry")
	if ai._formation_orders.size() != 3:
		ai._clear_formation()
		ai._clear_crossing(null)
		return
	_expect(ai._crossing_reform, "open interior supports reassembly")
	var planned: Array[Dictionary] = ai._formation_orders.duplicate()
	planned.append_array(ai._crossing_pending)
	var interior: Dictionary = {}
	var front_depth: float = -INF
	var ranged_depth: float = -INF
	var infantry_width: float = 0.0
	var flank_width: float = INF
	for entry: Dictionary in planned:
		_expect(entry.has("interior"), "each crossing unit has a reserved interior position")
		if not entry.has("interior"):
			continue
		var point: Vector3 = entry["interior"]
		_expect(not interior.has(point), "interior positions remain unique between batches")
		interior[point] = true
		_expect(absf(point.z - gate.global_position.z) >= 4.0, "central passage remains free")
		match entry["role"]:
			&"front":
				front_depth = maxf(front_depth, point.x)
				infantry_width = maxf(infantry_width, absf(point.z))
			&"ranged":
				ranged_depth = maxf(ranged_depth, point.x)
				infantry_width = maxf(infantry_width, absf(point.z))
			&"flank":
				flank_width = minf(flank_width, absf(point.z))
	_expect(front_depth > ranged_depth and flank_width > infantry_width, "infantry leads, archers support and cavalry uses outer wings")
	_arrive_crossing_batch(ai, enemy)
	_expect(ai._crossing_deploying and ai._formation_orders.size() == 3, "first batch clears breach before deploying inside")
	if ai._crossing_deploying:
		_arrive_crossing_batch(ai, enemy)
	_expect(ai._formation_orders.is_empty() and ai._crossing_pending.size() == 4, "deployed batch clears route before next batch")
	_expect(ai._crossing_assembled.size() == 3 and ai._in_formation(troops[0]), "deployed infantry waits for remaining troops")
	ai._tick_crossing(enemy)
	_expect(ai._formation_orders.is_empty(), "interval prevents immediate release")
	GameState.match_time = ai._crossing_next_at + 0.1
	ai._tick_crossing(enemy)
	_expect(ai._formation_orders.size() == 3 and ai._crossing_pending.size() == 1, "second batch advances after interval")
	if ai._formation_orders.size() == 3:
		GameState.match_time = ai._formation_deadline + 0.1
		ai._tick_formation(enemy)
		_expect(not ai._crossing_in_progress and ai._crossing_pending.is_empty(), "failed crossing releases the waiting batch")
		_expect(not ai._in_formation(troops[7]), "waiting member no longer reserved after timeout")
		_expect(ai._crossing_assembled.is_empty() and not ai._in_formation(troops[0]), "timeout also releases deployed infantry")
	ai._clear_formation()
	ai._clear_crossing(null)

	# A complete crossing must release the assembled formation, including
	# a final batch with only one soldier.
	for i: int in range(chosen.size()):
		chosen[i].stop()
		chosen[i].global_position = Vector3(15, 0, float(i) - 3.0)
	ai._queue_breach_crossing(site, null, enemy, enemy)
	for batch_index: int in range(3):
		_expect(ai._formation_orders.size() == (1 if batch_index == 2 else 3), "correct batch size including final lone soldier")
		_arrive_crossing_batch(ai, enemy)
		if ai._crossing_deploying:
			_arrive_crossing_batch(ai, enemy)
		if ai._crossing_in_progress and not ai._crossing_pending.is_empty():
			GameState.match_time = ai._crossing_next_at + 0.1
			ai._tick_crossing(enemy)
	_expect(not ai._crossing_in_progress and ai._crossing_assembled.is_empty() and ai._crossing_pending.is_empty(), "complete crossing releases the entire interior formation")
	for unit: Unit in chosen:
		_expect(not ai._in_formation(unit), "completed crossing leaves no reserved unit")
		_expect(unit.get_march_move_speed() == unit.get_effective_move_speed(), "completed crossing removes march speed cap")
	ai._clear_formation()
	ai._clear_crossing(null)


func _arrive_crossing_batch(ai: Node, enemy: Building) -> void:
	for entry: Dictionary in ai._formation_orders:
		var unit: Unit = entry["unit"]
		unit.global_position = entry["approach"]
		unit.state = Unit.STATE_IDLE
	ai._tick_formation(enemy)


func _test_interior_targets(ai: Node, gate: Building, enemy: Building, soldier: Unit, ram: Unit, catapult: Unit) -> void:
	ai._clear_formation()
	ai._clear_crossing(null)
	ai._reset_interior_assault()
	NavSystem.build_grid(75, 50)
	var near_tower: Building = _building(&"tower", 2, Vector3(32, 0, 8))
	var far_tower: Building = _building(&"tower", 2, Vector3(43, 0, -12))
	var outside_tower: Building = _building(&"tower", 2, Vector3(20, 0, 0))
	var unfinished: Building = _building(&"tower", 2, Vector3(29, 0, -5))
	unfinished.under_construction = true
	var friendly: Building = _building(&"tower", 1, Vector3(29, 0, 5))
	var breach: Vector3 = gate.global_position
	var opponent := GameState.get_player(2) as Player
	_expect(not Siege.valid_interior_tower(outside_tower, enemy, breach), "outside tower excluded")
	_expect(not Siege.valid_interior_tower(unfinished, enemy, breach), "unfinished tower excluded")
	_expect(not Siege.valid_interior_tower(friendly, enemy, breach), "friendly tower excluded")
	_expect(Siege.choose_interior_tower(opponent, enemy, breach) == near_tower, "nearest interior defense prioritized")
	ai._breach_active = true
	ai._active_breach = gate
	ai._breach_site = ai._capture_breach_site(gate)
	ai._breach_units.clear()
	ai._siege_wave_units.clear()
	ai._siege_wave_units.append(ram)
	ai._siege_wave_units.append(catapult)
	ram.stop()
	catapult.stop()
	ram.global_position = Vector3(16, 0, -3)
	catapult.global_position = Vector3(16, 0, 3)
	var defenses: Array[Building] = [gate]
	ai._refresh_breach_orders(enemy, defenses)
	_expect(ai._current_wave_objective(enemy) == gate, "closed barrier remains first objective")
	gate.dead = true
	ai._refresh_breach_orders(enemy, defenses)
	ai._refresh_interior_orders(enemy)
	_expect(ai._interior_enabled and ai._current_wave_objective(enemy) == near_tower, "last breach activates tower assault")
	_expect(ram.target == near_tower and catapult.target == near_tower, "siege machines receive tower objective")
	soldier.stop()
	soldier.global_position = Vector3(29, 0, 0)
	ai._wave_members.clear()
	ai._wave_members[soldier.get_instance_id()] = true
	ai._manage_wave_combat(enemy)
	_expect(soldier.target == near_tower, "unengaged infantry attacks tower")
	var defender: Unit = _unit(&"pit_reaver", 2, Vector3(30, 0, 0))
	ai._manage_wave_combat(enemy)
	_expect(soldier.target == defender, "nearby defender takes precedence over tower")
	near_tower.dead = true
	ai._refresh_interior_orders(enemy)
	_expect(ai._current_wave_objective(enemy) == far_tower and ram.target == far_tower, "destroyed tower advances siege target")
	_expect(soldier.target == defender, "siege retarget preserves infantry combat")
	far_tower.dead = true
	ai._refresh_interior_orders(enemy)
	_expect(ai._current_wave_objective(enemy) == enemy and catapult.target == enemy, "keep becomes final objective")
	ai._reset_interior_assault()


func _test_siege_escorts(ai: Node, enemy: Building, troops: Array[Unit], ram: Unit, guard: Unit, worker: Unit) -> void:
	ai._clear_formation()
	ai._clear_crossing(null)
	ai._reset_interior_assault()
	ai._siege_escorts.clear()
	ai._wave_members.clear()
	ai._retreat_orders.clear()
	ai._siege_wave_units.clear()
	NavSystem.build_grid(75, 50)
	ram.stop()
	ram.global_position = Vector3(0, 0, 32)
	ai._siege_wave_units.append(ram)
	var escort: Unit = troops[0]
	var reserve: Unit = troops[1]
	var crossing: Unit = troops[2]
	var retreating: Unit = troops[3]
	var archer: Unit = troops[4]
	var candidates: Array[Unit] = [escort, reserve, crossing, retreating, archer, guard, worker]
	for unit: Unit in candidates:
		unit.stop()
		unit.global_position = Vector3(0, 0, 30)
		ai._wave_members[unit.get_instance_id()] = true
	escort.global_position = Vector3(0, 0, 27)
	reserve.global_position = Vector3(-8, 0, 32)
	crossing.global_position = Vector3(0, 0, 31)
	retreating.global_position = Vector3(1, 0, 32)
	ai._formation_orders.append({"unit": crossing})
	ai._retreat_orders[retreating.get_instance_id()] = {}
	ai._manage_siege_escorts(enemy)
	_expect(ai._siege_escorts.size() == 1 and ai._siege_escorts.has(escort.get_instance_id()), "escort budget reserves half of available infantry")
	_expect(not ai._siege_escorts.has(crossing.get_instance_id()) and not ai._siege_escorts.has(retreating.get_instance_id()) and not ai._siege_escorts.has(guard.get_instance_id()), "crossing troops, withdrawing units and guards excluded")
	_expect(not ai._siege_escorts.has(archer.get_instance_id()) and not ai._siege_escorts.has(worker.get_instance_id()), "ranged troops and workers excluded")
	var posts: Array[Vector3] = []
	var post: Vector3 = Siege.escort_post(escort, ram, enemy.global_position, -1.0, posts)
	_expect(post.is_finite() and NavSystem.has_line_of_sight(post, post), "flank position is navigable")
	if post.is_finite():
		posts.append(post)
		var alternate: Vector3 = Siege.escort_post(reserve, ram, enemy.global_position, 1.0, posts)
		_expect(alternate.is_finite() and alternate.distance_squared_to(post) >= 9.0, "opposing flank avoids occupied post")
	var decoy: Unit = _unit(&"pit_reaver", 2, Vector3(2, 0, 32))
	var attacker: Unit = _unit(&"pit_reaver", 2, Vector3(6, 0, 32))
	attacker.attack_target(ram)
	var threats: Array[Unit] = [decoy, attacker]
	_expect(Siege.escort_threat(escort, ram, threats) == attacker, "direct attacker outranks nearby threat")
	ai._manage_siege_escorts(enemy)
	_expect(escort.target == attacker, "escort intercepts attacker")
	ai._manage_wave_combat(enemy)
	_expect(escort.target == attacker, "ordinary combat does not overwrite escort interception")
	ram.state = Unit.STATE_DEAD
	_expect(ram.dead, "destroyed ram enters the native death state")
	ai._manage_siege_escorts(enemy)
	_expect(ai._siege_escorts.is_empty(), "destroyed machine releases escort")
	_expect(escort.target == attacker, "release preserves an active infantry fight")
	ai._clear_formation()
	ai._retreat_orders.clear()
	ai._siege_wave_units.clear()


func _test_siege_recovery(ai: Node, enemy: Building, worker: Unit) -> void:
	ai._clear_formation()
	ai._clear_crossing(null)
	ai._clear_siege_recovery(null)
	ai._reset_interior_assault()
	ai._siege_wave_units.clear()
	NavSystem.build_grid(75, 50)
	var machine: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"ram"), 1, Vector3(-10, 0, -25))
	var attacker: Unit = _unit(&"pit_reaver", 2, Vector3(-8, 0, -25))
	var healthy: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"catapult"), 1, Vector3(-10, 0, -22))
	machine.hp = maxi(1, int(float(machine.max_hp) * 0.25))
	machine.attack_target(enemy)
	healthy.attack_target(enemy)
	attacker.attack_target(machine)
	ai._siege_wave_units.append(machine)
	ai._siege_wave_units.append(healthy)
	var id: int = machine.get_instance_id()
	var before: int = machine.hp
	ai._manage_siege_recovery(enemy)
	_expect(ai._siege_recovery_orders.has(id) and ai._is_retreating(machine), "damaged threatened machine retreats")
	_expect(not ai._is_retreating(healthy), "healthy machine stays in battle")
	_expect(machine.hp == before, "retreat does not grant free healing")
	if not ai._siege_recovery_orders.has(id):
		return
	var point: Vector3 = ai._siege_recovery_orders[id]["point"]
	_expect(machine.state == Unit.STATE_MOVE and machine.move_target == point, "machine moves normally to safe post")
	machine.global_position = point
	machine.stop()
	worker.stop()
	worker.global_position = point + Vector3(1, 0, 0)
	ai._manage_siege_recovery(enemy)
	_expect(ai._siege_recovery_orders[id]["worker"] == worker and worker.state == Unit.STATE_REPAIR, "idle worker is assigned to machine repair")
	_expect(machine.hp == before, "waiting at safe post does not heal automatically")
	if worker.state == Unit.STATE_REPAIR:
		worker._repair_tick(1.0)
		_expect(machine.hp > before, "native worker repair restores machine HP")
	machine.hp = ceili(float(machine.max_hp) * 0.85)
	ai._manage_siege_recovery(enemy)
	_expect(not ai._is_retreating(machine) and machine.target == enemy, "repaired machine resumes strategic objective")
	_expect(worker.state != Unit.STATE_REPAIR, "worker released after recovery")
	machine.hp = maxi(1, int(float(machine.max_hp) * 0.15))
	machine.global_position = Vector3(-10, 0, -25)
	machine.attack_target(enemy)
	ai._manage_siege_recovery(enemy)
	if ai._siege_recovery_orders.has(id):
		GameState.match_time = float(ai._siege_recovery_orders[id]["deadline"]) + 0.1
		ai._manage_siege_recovery(enemy)
		_expect(not ai._is_retreating(machine) and ai._siege_recovery_retry.has(id), "expired withdrawal resumes with retry cooldown")
	else:
		_expect(false, "critically damaged machine can withdraw again after recovery")
	ai._clear_siege_recovery(null)
	ai._siege_wave_units.clear()


func _test_army_regroup(ai: Node, enemy: Building, guard: Unit, worker: Unit) -> void:
	_expect(not Recovery.should_regroup(5, 0), "small skirmishes do not trigger strategic regroup")
	_expect(not Recovery.should_regroup(8, 5), "majority of assault survives")
	_expect(Recovery.should_regroup(8, 4) and Recovery.should_regroup(8, 0), "half losses or total defeat trigger regroup")
	ai._clear_formation()
	ai._clear_crossing(null)
	ai._clear_siege_recovery(null)
	ai._clear_army_regroup()
	ai._reset_interior_assault()
	ai._wave_members.clear()
	ai._wave_attackers.clear()
	ai._siege_wave_units.clear()
	ai._retreat_orders.clear()
	ai._retreat_locks.clear()
	ai._siege_escorts.clear()
	# Isolate this final probe from enemies and troops in prior fixtures.
	var player := GameState.get_player(1) as Player
	var opponent := GameState.get_player(2) as Player
	for node in player.units:
		if is_instance_valid(node) and node is Unit and node != guard and node != worker:
			node.state = Unit.STATE_DEAD
	for node in opponent.units:
		if is_instance_valid(node) and node is Unit:
			node.state = Unit.STATE_DEAD
	NavSystem.build_grid(75, 50)
	GameState.match_time = 130.0
	var home: Vector3 = ai._keep.global_position
	guard.stop()
	guard.global_position = home + Vector3(0, 0, 7)
	var survivors: Array[Unit] = []
	for i: int in range(3):
		var soldier: Unit = _unit(&"footguard", 1, home + Vector3(35, 0, float(i) * 3.0))
		soldier.attack_move_to(enemy.global_position)
		ai._wave_members[soldier.get_instance_id()] = true
		ai._wave_attackers.append(soldier)
		survivors.append(soldier)
	var machine: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"ram"), 1, home + Vector3(35, 0, -6))
	machine.attack_target(enemy)
	ai._siege_wave_units.append(machine)
	ai._wave_peak = 8
	_expect(ai._manage_army_regroup(enemy) and ai._regroup_active, "heavy losses enter regroup phase")
	_expect(ai._regroup_orders.size() == 4, "survivors and healthy siege receive retreat posts")
	_expect(not ai._regroup_orders.has(guard.get_instance_id()) and guard.state == Unit.STATE_IDLE, "base guards are untouched")
	for soldier: Unit in survivors:
		_expect(soldier.state == Unit.STATE_MOVE and ai._is_retreating(soldier), "survivors withdraw using normal movement")
	var no_barriers: Array[Building] = []
	ai._send_attack_wave(enemy, no_barriers)
	_expect(ai._regroup_active and ai._formation_orders.is_empty(), "offensive wave blocked during regroup")
	for order: Dictionary in ai._regroup_orders.values():
		var unit: Unit = order["unit"]
		unit.global_position = order["point"]
		unit.stop()
	GameState.match_time = ai._regroup_started_at + Recovery.REGROUP_MIN_SECONDS + 0.1
	ai._manage_army_regroup(enemy)
	_expect(ai._regroup_active, "three surviving infantry cannot satisfy four-infantry quota")
	var reserve: Unit = _unit(&"footguard", 1, home + Vector3(-8, 0, 0))
	var distant: Unit = _unit(&"footguard", 1, home + Vector3(45, 0, -14))
	var injured: Unit = _unit(&"footguard", 1, home + Vector3(-8, 0, 4))
	injured.hp = maxi(1, int(float(injured.max_hp) * 0.25))
	ai._manage_army_regroup(enemy)
	_expect(not ai._regroup_active and ai._wave_members.has(reserve.get_instance_id()), "available reserve enables rebuilt assault")
	_expect(not ai._wave_members.has(distant.get_instance_id()) and not ai._wave_members.has(injured.get_instance_id()), "distant and wounded reserves do not join the prepared attack")
	_expect(ai._regroup_orders.is_empty(), "regroup reservations released")
	# A complete loss still pauses the next assault, but the pause expires
	# if normal production cannot meet the original composition requirement.
	ai._clear_formation()
	for soldier: Unit in survivors:
		soldier.state = Unit.STATE_DEAD
	reserve.state = Unit.STATE_DEAD
	ai._wave_members.clear()
	ai._wave_attackers.clear()
	ai._siege_wave_units.clear()
	ai._wave_peak = 8
	_expect(ai._manage_army_regroup(enemy) and ai._regroup_active, "total defeat triggers recovery pause")
	GameState.match_time = ai._regroup_deadline + 0.1
	ai._manage_army_regroup(enemy)
	_expect(not ai._regroup_active and ai._wave_peak == 0 and ai._regroup_orders.is_empty(), "expired regroup releases old wave without forcing another attack")


func _test_adaptive_siege(ai: Node, enemy: Building) -> void:
	ai._clear_formation()
	ai._clear_crossing(null)
	ai._clear_siege_recovery(null)
	ai._clear_army_regroup()
	ai._reset_interior_assault()
	ai._failed_approaches.clear()
	ai._assault_entry.clear()
	ai._adaptive_assault = false
	ai._breach_active = false
	ai._active_breach = null
	var opponent := GameState.get_player(2) as Player
	for node in opponent.buildings:
		if is_instance_valid(node) and node is Building and node != enemy:
			node.dead = true
	for node in opponent.units:
		if is_instance_valid(node) and node is Unit:
			node.state = Unit.STATE_DEAD
	NavSystem.build_grid(75, 50)
	var original: Building = _building(&"gate_ns", 2, Vector3(20, 0, 0))
	var north: Building = _building(&"gate_ns", 2, Vector3(20, 0, 20))
	var south: Building = _building(&"gate_ns", 2, Vector3(20, 0, -20))
	var tower: Building = _building(&"tower", 2, Vector3(12, 0, 26))
	var defenses: Array[Building] = [original, north, south]
	var home: Vector3 = ai._keep.global_position
	var target: Vector3 = enemy.global_position
	var now: float = GameState.match_time
	_expect(Siege.choose_breach(home, target, defenses) == original, "ordinary attack selects frontal gate")
	var history: Array[Dictionary] = []
	history = Siege.remember_failure(history, original.global_position, now)
	_expect(Siege.near_failed_approach(original.global_position + Vector3(2, 0, 0), history), "memory covers rebuilt barrier in same sector")
	_expect(Siege.choose_adaptive_breach(home, target, defenses, opponent, history, now) == south, "adaptive attack chooses less defended flank")
	var frontal_only: Array[Building] = [original]
	_expect(Siege.choose_adaptive_breach(home, target, frontal_only, opponent, history, now) == original, "single viable approach retains normal fallback")
	_expect(Siege.choose_adaptive_breach(home, target, defenses, opponent, history, now + Siege.FAILED_APPROACH_SECONDS + 1.0) == original, "expired failure restores ordinary choice")
	NavSystem.build_grid(75, 6)
	_expect(Siege.choose_adaptive_breach(home, target, defenses, opponent, history, now) == original, "unreachable flanks do not replace ordinary route")
	NavSystem.build_grid(75, 50)
	original._register_nav_obstacle()
	north._register_nav_obstacle()
	south._register_nav_obstacle()
	tower._register_nav_obstacle()
	ai._assault_entry = ai._capture_breach_site(original)
	ai._begin_army_regroup()
	_expect(ai._failed_approaches.size() == 1 and Siege.near_failed_approach(original.global_position, ai._failed_approaches), "defeat records failed approach before clearing assault state")
	ai._clear_army_regroup()
	ai._send_attack_wave(enemy, defenses)
	_expect(ai._adaptive_assault and ai._active_breach == south, "renewed wave uses chosen alternative")
	GameState.match_time += Siege.FAILED_APPROACH_SECONDS + 1.0
	ai._send_attack_wave(enemy, defenses)
	_expect(ai._active_breach == south and ai._adaptive_assault, "reinforcements preserve active direction after memory expiry")
	south.dead = true
	ai._refresh_breach_orders(enemy, defenses)
	_expect(not ai._breach_active and ai._interior_enabled, "opened flank does not redirect to original frontal gate")
	ai._send_attack_wave(enemy, defenses)
	_expect(not ai._breach_active and ai._adaptive_assault, "interior assault retains adapted direction")
	ai._clear_formation()
	ai._clear_crossing(null)
	ai._failed_approaches.clear()
	ai._assault_entry.clear()
	ai._adaptive_assault = false
	ai._reset_interior_assault()
