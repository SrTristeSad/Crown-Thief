extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _faction_db: Variant = null


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_faction_db = get_tree().root.get_node("/root/FactionDB")
	_expect_catalog_is_faction_complete()
	_expect_research_flow_applies_to_existing_and_future_units()
	_expect_wrong_faction_and_duplicate_research_are_rejected()
	_expect_special_research_hooks_change_runtime_behavior()
	_finish()


func _expect_catalog_is_faction_complete() -> void:
	for faction_id: StringName in FactionCatalog.faction_ids():
		var entries: Array = _faction_db.techs_for_faction(faction_id)
		_expect(entries.size() >= 5, "%s has its documented research table" % String(faction_id))
		for entry in entries:
			var tech: Dictionary = entry
			_expect(StringName(tech.get("faction", &"")) == faction_id, "%s research belongs to its faction" % String(tech.get("id", &"")))
			_expect(int(tech.get("cost", 0)) > 0, "%s research has a gold cost" % String(tech.get("id", &"")))
			_expect(float(tech.get("research_time", 0.0)) > 0.0, "%s research has a duration" % String(tech.get("id", &"")))
			_expect(not Array(tech.get("targets", [])).is_empty(), "%s research has affected units" % String(tech.get("id", &"")))
			_expect(not Dictionary(tech.get("effects", {})).is_empty(), "%s research has runtime effects" % String(tech.get("id", &"")))
	_expect(not _faction_db.tech(&"plated_surcoat").is_empty(), "Dardanor renamed tech id exists")
	_expect(not _faction_db.tech(&"wolf_bound").is_empty(), "Houndar renamed tech id exists")


func _expect_research_flow_applies_to_existing_and_future_units() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var barracks: Building = _spawn_building(world, &"barracks", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var existing: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var base_hp: int = existing.max_hp
	var before_gold: int = int(player.gold)
	_expect(barracks.can_research_tech(&"plated_surcoat"), "finished Dardanor barracks can research Plated Surcoat")
	_expect(barracks.start_research_tech(&"plated_surcoat"), "research starts and spends gold")
	_expect(int(player.gold) == before_gold - 300, "research spends documented cost up front")
	_expect(not barracks.start_research_tech(&"plated_surcoat"), "active research cannot start a duplicate")
	barracks._tech_research_tick(25.0)
	_expect(player.has_researched_tech(&"plated_surcoat"), "completed research is recorded on the player")
	_expect(existing.max_hp == int(round(float(base_hp) * 1.25)), "completed HP research updates existing units")
	_expect(existing.hp == existing.max_hp, "full-health existing unit remains full after max HP research")
	var future: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_KINGDOM, Vector3(4, 0, 0))
	_expect(future.max_hp == existing.max_hp, "future trained units inherit completed research")
	_expect(barracks.start_research_tech(&"tempered_steel"), "second barracks research starts after first completes")
	barracks._tech_research_tick(25.0)
	_expect(existing.data.damage == int(round(10.0 * 1.25)), "damage research updates existing unit data")
	var future_damage: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_KINGDOM, Vector3(6, 0, 0))
	_expect(future_damage.data.damage == existing.data.damage, "future units inherit damage research")
	_free_world(world)


func _expect_wrong_faction_and_duplicate_research_are_rejected() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var barracks: Building = _spawn_building(world, &"barracks", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_expect(not barracks.can_research_tech(&"rust_edge_iron"), "Dardanor barracks cannot research Mirgath tech")
	_expect(not barracks.start_research_tech(&"rust_edge_iron"), "wrong-faction research does not spend")
	_expect(barracks.start_research_tech(&"plated_surcoat"), "research can start once")
	barracks._tech_research_tick(25.0)
	_expect(not barracks.can_research_tech(&"plated_surcoat"), "completed research cannot be repeated")
	_expect(not barracks.start_research_tech(&"plated_surcoat"), "completed duplicate research is rejected")
	_free_world(world)


func _expect_special_research_hooks_change_runtime_behavior() -> void:
	var world := _new_world(&"ashen", &"mirgath", 1000)
	var reliquary: Building = _spawn_building(world, &"crypt_reliquary", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_expect(reliquary.start_research_tech(&"three_bound_vow"), "upgraded Ashen producer can research Three-Bound Vow")
	reliquary._tech_research_tick(32.0)
	var reaver: Unit = _spawn_unit(world, &"bone_reaver", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var before_units: int = GameState.get_player(GameState.TEAM_KINGDOM).units.size()
	reaver.apply_damage(999, reaver)
	var after_units: int = GameState.get_player(GameState.TEAM_KINGDOM).units.size()
	_expect(after_units == before_units + 2, "Three-Bound Vow changes Bone Reaver death split from 2 husks to 3 total")
	_free_world(world)

	world = _new_world(&"houndar", &"mirgath", 1000)
	var stable: Building = _spawn_building(world, &"stable", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_expect(stable.start_research_tech(&"wolf_bound"), "Houndar stable can research Wolf-Bound")
	stable._tech_research_tick(28.0)
	var rider: Unit = _spawn_unit(world, &"ridgeback", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	_spawn_unit(world, &"pup_handler", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	rider.target = target
	var before_hp: int = target.hp
	rider._perform_attack()
	_expect(before_hp - target.hp == 16, "Wolf-Bound raises Ridgeback pack bonus from +10% to +12% per nearby ally")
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
	print("[PASS] faction tech upgrades probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
