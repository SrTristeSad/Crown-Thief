extends Node3D
const Catalog = preload("res://scripts/data/faction_catalog.gd")
const Art = preload("res://scripts/data/crown_art.gd")
const Siege = preload("res://scripts/core/crown_siege.gd")
var failures: Array[String] = []


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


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
	return building


func _ready() -> void:
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 2000)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 2000)
	_expect(FactionDB.placeable_building_ids().has(&"siege_workshop"), "workshop is constructible")
	for faction: StringName in Catalog.faction_ids():
		var options: Array[StringName] = FactionDB.producer_units(faction, &"siege_workshop")
		_expect(options.size() == 2, "%s workshop has two siege units" % faction)
		for id: StringName in options:
			var data: Dictionary = FactionDB.unit(id)
			_expect(data.get("faction") == faction and data.get("archetype") == FactionDB.ARCH_SIEGE, "faction-specific siege identity")
			_expect(not FactionDB.producer_units(faction, &"barracks").has(id), "ordinary roster unchanged")
			var visual: Node3D = Siege.model(data["siege_kind"], Color.BLUE)
			_expect(visual != null and Art._is_pure_visual(visual), "siege visual has no additional colliders")
			if visual != null:
				visual.free()
	var cat_id: StringName = Catalog.siege_unit_id(&"dardanor", &"catapult")
	var ram_id: StringName = Catalog.siege_unit_id(&"dardanor", &"ram")
	_expect(not FactionDB.unit_unlocked(GameState.TEAM_KINGDOM, cat_id), "workshop required")
	var workshop: Building = _building(&"siege_workshop", GameState.TEAM_KINGDOM, Vector3(-15, 0, 0))
	_expect(FactionDB.unit_unlocked(GameState.TEAM_KINGDOM, cat_id), "completed workshop unlocks siege")
	_expect(workshop.has_node("VisualRoot/WorkshopBack"), "distinct workshop visual")
	var gold_before: int = GameState.get_player(GameState.TEAM_KINGDOM).gold
	_expect(workshop.enqueue_unit(cat_id) and workshop.enqueue_unit(ram_id), "both units enter workshop queue")
	_expect(workshop.queue == [cat_id, ram_id], "training queue order")
	_expect(GameState.get_player(GameState.TEAM_KINGDOM).gold == gold_before - 630, "correct recruitment cost")
	_expect(is_equal_approx(workshop.current_train_left, 18.0), "catapult train time")
	_expect(not workshop.enqueue_unit(Catalog.siege_unit_id(&"mirgath", &"ram")), "cannot recruit another faction's unit")
	var catapult: Unit = _unit(cat_id, GameState.TEAM_KINGDOM, Vector3(-8, 0, 0))
	var ram: Unit = _unit(ram_id, GameState.TEAM_KINGDOM, Vector3(-3, 0, 0))
	var wall: Building = _building(&"wall", GameState.TEAM_HORDE, Vector3.ZERO)
	var enemy: Unit = _unit(&"pit_reaver", GameState.TEAM_HORDE, Vector3(0, 0, 1.5))
	var ally: Unit = _unit(&"footguard", GameState.TEAM_KINGDOM, Vector3(0, 0, -1.5))
	_expect(catapult.has_node("VisualRoot/SiegeVisual") and ram.has_node("VisualRoot/SiegeVisual"), "live siege uses vehicle visuals")
	_expect(not ram.can_attack_target(enemy) and ram.can_attack_target(wall), "ram targets structures only")
	_expect(not catapult.can_attack_target(ally), "catapult cannot attack allies")
	var blocked: Dictionary = CommandBus.submit_local_command(&"attack_target", GameState.TEAM_KINGDOM, [ram], enemy)
	_expect(not bool(blocked.get("ok", false)), "command rejects ram attacking soldier")
	var enemy_hp: int = enemy.hp
	var ally_hp: int = ally.hp
	var wall_hp: int = wall.hp
	catapult.attack_target(wall)
	catapult._perform_attack()
	_expect(wall.hp == wall_hp - 100, "catapult delivers 100 base structure damage")
	_expect(enemy.hp == enemy_hp - 12, "catapult limited splash hits enemy troop")
	_expect(ally.hp == ally_hp, "no allied splash damage")
	var after_catapult: int = wall.hp
	ram.attack_target(wall)
	ram._perform_attack()
	_expect(wall.hp == after_catapult - 90, "ram delivers 90 base structure damage")
	var start := Vector3(0, 1, 0)
	var finish := Vector3(10, 0, 0)
	_expect(Siege.stone_position(start, finish, 0.0).is_equal_approx(start), "projectile begins at source")
	_expect(Siege.stone_position(start, finish, 1.0).is_equal_approx(finish), "projectile ends at impact")
	_expect(Siege.stone_position(start, finish, 0.5).y > start.lerp(finish, 0.5).y, "projectile arc")
	var corpses_before: int = get_tree().get_nodes_in_group("corpses").size()
	ram.apply_damage(10000)
	_expect(get_tree().get_nodes_in_group("corpses").size() == corpses_before, "machine does not create reanimatable corpse")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Siege] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
