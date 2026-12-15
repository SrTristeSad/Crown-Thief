extends Node3D
const AI = preload("res://scripts/ai/ai_controller.gd")
const Battle = preload("res://scripts/ai/crown_battle_planner.gd")
const Catalog = preload("res://scripts/data/faction_catalog.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _unit(id: StringName, team: int, pos: Vector3) -> Unit:
	var unit := Unit.new()
	unit.setup(id, team)
	add_child(unit)
	unit.global_position = pos
	unit.set_physics_process(false)
	return unit


func _building(id: StringName, team: int, pos: Vector3) -> Building:
	var building := Building.new()
	building.setup(id, team, true)
	add_child(building)
	building.global_position = pos
	building.set_physics_process(false)
	building._register_nav_obstacle()
	return building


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

	var soldier: Unit = _unit(&"footguard", 1, Vector3.ZERO)
	var archer: Unit = _unit(&"longbow_marshal", 1, Vector3.ZERO)
	var cavalry: Unit = _unit(&"lance_knight", 1, Vector3.ZERO)
	var foe_melee: Unit = _unit(&"pit_reaver", 2, Vector3(4, 0, 0))
	var foe_ranged: Unit = _unit(&"bone_slinger", 2, Vector3(0, 0, 4))
	var foe_cavalry: Unit = _unit(&"tusker_rider", 2, Vector3(-4, 0, 0))
	var foes: Array[Unit] = [foe_melee, foe_ranged, foe_cavalry]
	_expect(Battle.choose_target(soldier, foes, {}, false) == foe_cavalry, "infantry prefers favorable cavalry matchup")
	_expect(Battle.choose_target(archer, foes, {}, false) == foe_melee, "archer prefers favorable infantry matchup")
	_expect(Battle.choose_target(cavalry, foes, {}, false) == foe_ranged, "cavalry prefers favorable ranged matchup")
	_expect(Battle.estimated_hit(soldier, foe_cavalry) > Battle.estimated_hit(soldier, foe_melee), "existing counter bonus used in estimate")
	_expect(not Battle.valid_enemy(soldier, archer), "friendly unit cannot become tactical target")
	var other: Unit = _unit(&"footguard", 1, Vector3.ZERO)
	var third: Unit = _unit(&"footguard", 1, Vector3.ZERO)
	foe_melee.hp = 5
	foe_ranged.hp = foe_ranged.max_hp
	var infantry: Array[Unit] = [soldier, other, third]
	var weak_and_healthy: Array[Unit] = [foe_melee, foe_ranged]
	var no_enemies: Array[Unit] = []
	var empty_orders: Array[Dictionary] = Battle.allocate(infantry, infantry, no_enemies)
	_expect(empty_orders.size() == infantry.size(), "empty enemy list preserves one order per eligible participant")
	for i: int in range(empty_orders.size()):
		_expect(empty_orders[i]["unit"] == infantry[i] and empty_orders[i]["target"] == null and not empty_orders[i]["pressured"], "empty enemy order preserves participant, null target and no pressure")
	var orders: Array[Dictionary] = Battle.allocate(infantry, infantry, weak_and_healthy)
	var weak_count: int = 0
	var healthy_count: int = 0
	for order: Dictionary in orders:
		if order["target"] == foe_melee:
			weak_count += 1
		if order["target"] == foe_ranged:
			healthy_count += 1
	_expect(weak_count == 1 and healthy_count == 2, "next hit covers weak enemy; remaining troops choose healthy enemy")
	var only: Array[Unit] = [foe_melee]
	var single_orders: Array[Dictionary] = Battle.allocate(infantry, infantry, only)
	_expect(single_orders.size() == 3 and single_orders[2]["target"] == foe_melee, "single enemy never ignored due to saturation")
	other.attack_target(foe_melee)
	var one: Array[Unit] = [soldier]
	var outside_batch: Array[Dictionary] = Battle.allocate(one, infantry, weak_and_healthy)
	_expect(outside_batch[0]["target"] == foe_ranged, "existing attack outside current batch reserves estimated hit")
	var solo: Array[Unit] = [soldier]
	_expect(Battle.is_outnumbered(solo, foes), "local numerical disadvantage recognized")
	_expect(not Battle.is_outnumbered(infantry, foes), "equal strength not flagged")
	# The stronger travel penalty under pressure discourages a long
	# chase for a favorable type when a nearby combatant is available.
	foe_cavalry.global_position = Vector3(9, 0, 0)
	foe_melee.global_position = Vector3(1.5, 0, 0)
	foe_melee.hp = foe_melee.max_hp
	var pressured_targets: Array[Unit] = [foe_cavalry, foe_melee]
	_expect(Battle.choose_target(soldier, pressured_targets, {}, true) == foe_melee, "outnumbered infantry prefers immediate opponent")
	var index: Dictionary = Battle.index_units(foes)
	_expect(Battle.nearby(index, Vector3.ZERO, 2.0) == [foe_melee], "spatial index filters distant troops")

	# Actual wave integration. Distant troops bypass formation assembly,
	# and guards, builders and machines retain their separate jobs.
	var guard: Unit = _unit(&"footguard", 1, Vector3(-39, 0, 0))
	controller._guard_orders[guard.get_instance_id()] = {}
	var worker: Unit = _unit(&"mason", 1, Vector3(-38, 0, 6))
	var ram: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"ram"), 1, Vector3(-38, 0, -6))
	for unit: Unit in [soldier, other, third, archer, cavalry]:
		unit.stop()
	controller._send_attack_wave(enemy, controller._enemy_barriers(enemy))
	_expect(controller._formation_orders.is_empty(), "distant combatants do not rally at home")
	_expect(controller._wave_members.size() == 5, "ordinary attackers tracked")
	controller._manage_wave_combat(enemy)
	_expect(soldier.state == Unit.STATE_ATTACK and Battle.valid_enemy(soldier, soldier.target), "wave soldier engages nearby troop")
	_expect(guard.state == Unit.STATE_IDLE and worker.state == Unit.STATE_IDLE, "guard and worker untouched")
	_expect(ram.state == Unit.STATE_ATTACK and ram.target == gate, "ram retains strategic building target")
	var p := GameState.get_player(2) as Player
	for foe: Unit in foes:
		p.remove_unit(foe)
		foe.free()
	controller._manage_wave_combat(enemy)
	_expect(soldier.state == Unit.STATE_ATTACK_MOVE and soldier.move_target == gate.global_position and soldier.target == null, "soldier resumes breach after opponents disappear")
	soldier.stop()
	controller._manage_wave_combat(enemy)
	_expect(soldier.state == Unit.STATE_ATTACK_MOVE, "idle wave soldier resumes objective")
	var own := GameState.get_player(1) as Player
	own.remove_unit(third)
	third.free()
	controller._manage_wave_combat(enemy)
	_expect(controller._wave_members.size() == 4, "freed member pruned safely")
	own.kind = GameState.HUMAN
	controller._manage_wave_combat(enemy)
	_expect(controller._wave_members.is_empty(), "human team is never tactically controlled")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Battle AI] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
