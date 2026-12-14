extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_economy_buildings_are_harvest_sources()
	_expect_worker_harvest_loop_deposits_gold()
	_expect_command_controller_dispatches_harvesters()
	_expect_ai_dispatches_idle_builders_to_harvest()
	_expect_match_save_keeps_worker_cargo()
	_finish()


func _expect_economy_buildings_are_harvest_sources() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 100)
	var farm: Building = _spawn_building(world, &"farm", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before_gold: int = player.gold
	farm._physics_process(5.0)
	_expect(player.gold == before_gold, "finished economy buildings do not tick passive gold")
	_expect(farm.has_method("is_harvest_source") and farm.is_harvest_source(), "farm is an explicit harvest source")
	_expect(farm.has_method("harvest_worker_capacity") and farm.harvest_worker_capacity() > 0, "harvest source exposes worker capacity")
	_expect(farm.has_method("harvest_gold_per_second") and farm.harvest_gold_per_second() > 0.0, "harvest source exposes worker gather rate")
	_free_world(world)


func _expect_worker_harvest_loop_deposits_gold() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 100)
	_spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var farm: Building = _spawn_building(world, &"farm", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var worker: Unit = _spawn_unit(world, &"mason", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before_gold: int = player.gold

	_expect(worker.has_method("start_harvest") and worker.start_harvest(farm), "builder accepts harvest order on friendly economy building")
	_expect(worker.state == Unit.STATE_HARVEST, "builder enters HARVEST state")
	_expect(worker.has_method("is_harvesting") and worker.is_harvesting(), "builder reports active harvesting")
	_expect(farm.active_harvester_count() == 1, "farm tracks assigned harvester")
	worker._harvest_tick(4.0)
	_expect(worker.harvest_cargo() == Unit.HARVEST_CARGO_CAPACITY, "worker fills cargo at harvest source")
	worker._harvest_tick(0.1)
	_expect(player.gold == before_gold + Unit.HARVEST_CARGO_CAPACITY, "worker deposits cargo at nearest keep")
	_expect(worker.harvest_cargo() == 0, "worker cargo clears after deposit")

	worker.stop()
	_expect(farm.active_harvester_count() == 0, "stopping worker releases harvest slot")
	_free_world(world)


func _expect_command_controller_dispatches_harvesters() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 100)
	_spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var farm: Building = _spawn_building(world, &"farm", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var worker: Unit = _spawn_unit(world, &"mason", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var CommandScript: GDScript = load("res://scripts/input/command_controller.gd")
	var command: Node = CommandScript.new()
	world.add_child(command)
	Selection.select_units([worker])

	_expect(command.has_method("_try_harvest") and command._try_harvest(farm), "command controller dispatches selected builders to harvest")
	_expect(worker.state == Unit.STATE_HARVEST, "right-click harvest command puts builder in harvest state")
	Selection.clear()
	_free_world(world)


func _expect_ai_dispatches_idle_builders_to_harvest() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 100)
	_spawn_building(world, &"keep", GameState.TEAM_HORDE, Vector3.ZERO)
	var farm: Building = _spawn_building(world, &"farm", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	var worker: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	var AIScript: GDScript = load("res://scripts/ai/ai_controller.gd")
	var ai: Node = AIScript.new()
	ai.team = GameState.TEAM_HORDE
	world.add_child(ai)

	_expect(ai.has_method("_dispatch_harvesters"), "AI exposes harvester dispatch step")
	ai._dispatch_harvesters()
	_expect(worker.state == Unit.STATE_HARVEST, "AI sends idle builder to harvest from built economy")
	_expect(farm.active_harvester_count() == 1, "AI harvest assignment claims economy slot")
	_free_world(world)


func _expect_match_save_keeps_worker_cargo() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 100)
	_spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var farm: Building = _spawn_building(world, &"farm", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var worker: Unit = _spawn_unit(world, &"mason", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	worker.start_harvest(farm)
	worker._harvest_tick(2.0)

	var snapshot: Dictionary = MatchSave.capture_snapshot()
	_expect(_snapshot_has_worker_cargo(snapshot, &"mason", GameState.TEAM_KINGDOM, worker.harvest_cargo()), "snapshot records worker harvest cargo")
	_free_world(world)


func _snapshot_has_worker_cargo(snapshot: Dictionary, unit_id: StringName, team: int, cargo: int) -> bool:
	for unit_value in snapshot.get("units", []):
		if not (unit_value is Dictionary):
			continue
		var unit_data: Dictionary = unit_value as Dictionary
		if StringName(String(unit_data.get("id", ""))) != unit_id:
			continue
		if int(unit_data.get("team", 0)) != team:
			continue
		return int(unit_data.get("harvest_cargo", -1)) == cargo
	return false


func _new_world(human_faction: StringName, ai_faction: StringName, gold: int) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, gold)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, ai_faction, gold)
	var world := Node3D.new()
	get_tree().root.add_child(world)
	return world


func _spawn_building(parent: Node, building_id: StringName, team: int, pos: Vector3) -> Building:
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var building: Building = BuildingScript.new()
	building.setup(building_id, team, true)
	parent.add_child(building)
	building.global_position = pos
	return building


func _spawn_unit(parent: Node, unit_id: StringName, team: int, pos: Vector3) -> Unit:
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var unit: Unit = UnitScript.new()
	unit.setup(unit_id, team)
	parent.add_child(unit)
	unit.global_position = pos
	return unit


func _free_world(world: Node) -> void:
	if world != null and is_instance_valid(world):
		world.free()
	Selection.clear()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] explicit harvesting probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
