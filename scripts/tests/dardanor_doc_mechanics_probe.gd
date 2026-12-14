extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_docs_no_longer_mark_dardanor_stat_hooks_as_backlog()
	_expect_unit_source_exposes_dardanor_stat_hooks()
	_expect_longbow_opening_shot_reliability()
	_expect_dardanor_stirrup_resets_on_new_charge_order()
	_expect_theoda_footguard_aura_levels_and_radius()
	_expect_theoda_charge_hit_resets_on_new_charge_order()
	_expect_banner_discipline_honors_any_dardanor_hero()
	_finish()


func _expect_docs_no_longer_mark_dardanor_stat_hooks_as_backlog() -> void:
	for path: String in [
		"res://docs/factions/dardanor.md",
		"res://docs/stitch_godot_tactical_rts/dardanor.md",
	]:
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		_expect(file != null, "%s opens" % path)
		if file == null:
			continue
		var text: String = file.get_as_text()
		file.close()
		_expect(not text.contains("not " + "yet in the engine"), "%s does not describe implemented hooks as backlog" % path)
		_expect(text.contains("opening-shot damage"), "%s documents how Longbow Marshal accuracy is represented" % path)


func _expect_unit_source_exposes_dardanor_stat_hooks() -> void:
	var file: FileAccess = FileAccess.open("res://scripts/core/unit.gd", FileAccess.READ)
	_expect(file != null, "Unit source opens")
	if file == null:
		return
	var source: String = file.get_as_text()
	file.close()
	for token: String in [
		"LONGBOW_OPENING_SHOT_DAMAGE_MULT",
		"THEODA_CHARGE_HIT_DAMAGE_MULT",
		"THEODA_FOOTGUARD_RADIUS",
		"_dardanor_roster_damage_multiplier",
		"_reset_charge_window",
		"longbow_opening_shot_used",
	]:
		_expect(source.contains(token), "Unit source contains %s" % token)


func _expect_longbow_opening_shot_reliability() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var longbow: Unit = _spawn_unit(world, &"longbow_marshal", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(4, 0, 0))
	longbow.target = target
	var before: int = target.hp
	longbow._perform_attack()
	_expect(before - target.hp == 17, "Longbow Marshal opening shot converts +20% accuracy into deterministic damage")
	before = target.hp
	longbow._perform_attack()
	_expect(before - target.hp == 14, "Longbow Marshal opening-shot bonus is consumed after the first shot")
	var save: Dictionary = longbow.to_save_dict()
	_expect(bool(save.get("longbow_opening_shot_used", false)), "Longbow opening-shot state is saved for resume determinism")
	_expect(bool(longbow.deterministic_state_snapshot().get("longbow_opening_shot_used", false)), "Longbow opening-shot state participates in checksums")
	_free_world(world)


func _expect_dardanor_stirrup_resets_on_new_charge_order() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 5000)
	var stable: Building = _spawn_building(world, &"stable", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_expect(stable.start_research_tech(&"dardanor_stirrup"), "Dardanor Stable starts Dardanor Stirrup research")
	stable._tech_research_tick(30.0)
	var rider: Unit = _spawn_unit(world, &"lance_knight", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var first_target: Unit = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	var second_target: Unit = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	var third_target: Unit = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(3, 0, 0))
	_set_hp(first_target, 200)
	_set_hp(second_target, 200)
	_set_hp(third_target, 200)

	rider.target = first_target
	var before: int = first_target.hp
	rider._perform_attack()
	_expect(before - first_target.hp == 42, "Dardanor Stirrup adds +50% to the first charged counter-hit")
	before = first_target.hp
	rider._perform_attack()
	_expect(before - first_target.hp == 28, "Dardanor Stirrup does not repeat inside the same charge window")

	rider.move_to(Vector3(0, 0, 4))
	rider.target = second_target
	before = second_target.hp
	rider._perform_attack()
	_expect(before - second_target.hp == 42, "Move orders reset Dardanor Stirrup for the next charge")

	rider.attack_move_to(Vector3(0, 0, 8))
	rider.target = third_target
	before = third_target.hp
	rider._perform_attack()
	_expect(before - third_target.hp == 42, "Attack-move orders reset Dardanor Stirrup for the next charge")
	_free_world(world)


func _expect_theoda_footguard_aura_levels_and_radius() -> void:
	for entry: Dictionary in [
		{"level": 1, "expected": 115},
		{"level": 2, "expected": 120},
		{"level": 3, "expected": 125},
	]:
		var world := _new_world(&"dardanor", &"mirgath", 1000)
		var theoda: Unit = _spawn_unit(world, &"marshal_theoda", GameState.TEAM_KINGDOM, Vector3.ZERO)
		theoda.level = int(entry["level"])
		var footguard: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
		var target: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(3, 0, 0))
		footguard.data = footguard.data.duplicate(true)
		footguard.data["damage"] = 100
		_set_hp(target, 300)
		footguard.target = target
		var before: int = target.hp
		footguard._perform_attack()
		_expect(before - target.hp == int(entry["expected"]), "Theoda level %d buffs nearby Footguard damage" % int(entry["level"]))
		_free_world(world)

	var outside_world := _new_world(&"dardanor", &"mirgath", 1000)
	_spawn_unit(outside_world, &"marshal_theoda", GameState.TEAM_KINGDOM, Vector3(40, 0, 0))
	var outside_footguard: Unit = _spawn_unit(outside_world, &"footguard", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var outside_target: Unit = _spawn_unit(outside_world, &"drudge", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	outside_footguard.data = outside_footguard.data.duplicate(true)
	outside_footguard.data["damage"] = 100
	_set_hp(outside_target, 300)
	outside_footguard.target = outside_target
	var outside_before: int = outside_target.hp
	outside_footguard._perform_attack()
	_expect(outside_before - outside_target.hp == 100, "Theoda Footguard aura does not apply outside radius")
	_free_world(outside_world)


func _expect_theoda_charge_hit_resets_on_new_charge_order() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var theoda: Unit = _spawn_unit(world, &"marshal_theoda", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var first_target: Unit = _spawn_unit(world, &"tusker_rider", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	var second_target: Unit = _spawn_unit(world, &"tusker_rider", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_set_hp(first_target, 300)
	_set_hp(second_target, 300)
	theoda.target = first_target
	var before: int = first_target.hp
	theoda._perform_attack()
	_expect(before - first_target.hp == 54, "Theoda deals +50% damage on her opening charge hit")
	before = first_target.hp
	theoda._perform_attack()
	_expect(before - first_target.hp == 36, "Theoda charge damage does not repeat inside the same charge window")
	theoda.move_to(Vector3(0, 0, 4))
	theoda.target = second_target
	before = second_target.hp
	theoda._perform_attack()
	_expect(before - second_target.hp == 54, "Theoda charge damage resets after a new move order")
	_free_world(world)


func _expect_banner_discipline_honors_any_dardanor_hero() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var defender: Unit = _spawn_unit(world, &"longbow_marshal", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_spawn_unit(world, &"marshal_theoda", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var attacker: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(4, 0, 0))
	var before: int = defender.hp
	defender.apply_damage(10, attacker)
	_expect(before - defender.hp == 9, "Banner Discipline is projected by any nearby Dardanor hero")
	_free_world(world)


func _new_world(human_faction: StringName, ai_faction: StringName, gold: int) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, gold)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, ai_faction, gold)
	var world := Node3D.new()
	get_tree().root.add_child(world)
	return world


func _spawn_unit(parent: Node, unit_id: StringName, team: int, pos: Vector3) -> Unit:
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var unit: Unit = UnitScript.new()
	unit.setup(unit_id, team)
	parent.add_child(unit)
	unit.global_position = pos
	return unit


func _spawn_building(parent: Node, building_id: StringName, team: int, pos: Vector3) -> Building:
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var building: Building = BuildingScript.new()
	building.setup(building_id, team, true)
	parent.add_child(building)
	building.global_position = pos
	return building


func _set_hp(unit: Unit, value: int) -> void:
	unit.max_hp = value
	unit.hp = value


func _free_world(world: Node) -> void:
	if world != null and is_instance_valid(world):
		world.free()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] Dardanor doc mechanics probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
