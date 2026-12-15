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
	# Identical presentation resources are shared, but each vehicle
	# still owns its transforms and faction identification.
	var blue: Node3D = Siege.model(&"ram", Color.BLUE)
	var red: Node3D = Siege.model(&"ram", Color.RED)
	var blue_stripe: MeshInstance3D = blue.get_node("TeamStripe") as MeshInstance3D
	var red_stripe: MeshInstance3D = red.get_node("TeamStripe") as MeshInstance3D
	_expect(blue_stripe.mesh == red_stripe.mesh, "identical stripe geometry shared")
	_expect(blue_stripe.material_override != red_stripe.material_override, "distinct team colors preserved")
	var old_position: Vector3 = red_stripe.position
	blue_stripe.position.x += 1.0
	_expect(red_stripe.position == old_position, "vehicle part transforms remain independent")
	_expect(Siege._shared_wheel() == Siege._shared_wheel() and Siege._shared_stone() == Siege._shared_stone(), "wheel and projectile meshes reused")
	_expect(is_equal_approx(Siege._shared_wheel().height, 0.16) and is_equal_approx(Siege._shared_stone().radius, 0.16), "original wheel and projectile dimensions")
	_expect(Siege._shared_material(Color.BLUE) == blue_stripe.material_override, "matching materials reused")
	_expect(Siege._shared_material(Color.BLUE, 1.0) != blue_stripe.material_override, "different roughness retains distinct resource")
	blue.free()
	red.free()
	_test_siege_approaches(cat_id, ram_id)
	for failure: String in failures:
		push_error(failure)
	print("[Crown Siege] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _test_siege_approaches(cat_id: StringName, ram_id: StringName) -> void:
	NavSystem.build_grid(65, 50)
	var center := Vector3(30, 0, 20)
	var structure: Building = _building(&"wall", GameState.TEAM_HORDE, center)
	var ram_a: Unit = _unit(ram_id, GameState.TEAM_KINGDOM, center + Vector3(-8, 0, 0))
	var ram_b: Unit = _unit(ram_id, GameState.TEAM_KINGDOM, center + Vector3(-9, 0, 0.1))
	var cat: Unit = _unit(cat_id, GameState.TEAM_KINGDOM, center + Vector3(-28, 0, 0))
	var ram_reach: float = float(ram_a.data["attack_range"]) + ram_a._building_edge_radius(structure)
	var cat_reach: float = float(cat.data["attack_range"]) + cat._building_edge_radius(structure)
	ram_a.global_position = center + Vector3(-(ram_reach + 2.5), 0, 0)
	ram_b.global_position = center + Vector3(-(ram_reach + 3.5), 0, 0.1)
	var ram_origin: Vector3 = ram_a.global_position
	var structure_hp: int = structure.hp
	CombatIndex.reset_metrics()
	NavSystem.reset_path_metrics()
	ram_a.attack_target(structure)
	ram_a._attack_tick(0.0)
	var first_point: Vector3 = ram_a._siege_approach_point
	_expect(first_point.is_finite() and first_point.distance_to(center) < ram_reach and NavSystem.has_line_of_sight(ram_origin, first_point), "ram finds a reachable point outside wall within existing range")
	ram_b.attack_target(structure)
	ram_b._attack_tick(0.0)
	var second_point: Vector3 = ram_b._siege_approach_point
	var separation: float = ram_a._agent.radius + ram_b._agent.radius + Unit.SIEGE_APPROACH_CLEARANCE
	_expect(second_point.is_finite() and second_point.distance_to(first_point) >= separation - 0.001, "second ram avoids first approach reservation")
	_expect(ram_a.target == structure and ram_a.move_target == center and ram_a.global_position == ram_origin and ram_a._agent.avoidance_enabled and structure.hp == structure_hp, "approach does not teleport, deal damage or alter target")
	_expect(CombatIndex.metrics().ram_approach_planned == 2 and NavSystem.path_metrics().queries == 0, "clear ram approaches require no full path request")
	cat.attack_target(structure)
	cat.global_position = center + Vector3(-(cat_reach + Unit.SIEGE_APPROACH_EXTRA_DISTANCE + 2.0), 0, 0)
	cat._attack_tick(0.0)
	_expect(not cat._siege_approach_point.is_finite() and CombatIndex.metrics().catapult_approach_planned == 0, "distant catapult uses ordinary navigation")
	cat.global_position = center + Vector3(-(cat_reach + 3.0), 0, 0)
	NavSystem.reset_path_metrics()
	cat._attack_tick(0.0)
	var firing_point: Vector3 = cat._siege_approach_point
	_expect(firing_point.is_finite() and firing_point.distance_to(center) < cat_reach and firing_point.distance_to(center) > ram_reach + 5.0, "catapult uses its longer firing radius")
	_expect(CombatIndex.metrics().catapult_approach_planned == 1 and NavSystem.path_metrics().queries == 0, "local artillery approach uses direct navigation")
	var in_range: Vector3 = center + Vector3(-(cat_reach - 1.0), 0, 0)
	cat.global_position = in_range
	cat.attack_cooldown_left = 1.0
	var checks: int = CombatIndex.metrics().siege_approach_checks
	cat._attack_tick(0.0)
	_expect(cat.global_position == in_range and cat.target == structure and CombatIndex.metrics().siege_approach_checks == checks, "catapult already in range holds position")
	# Close off the whole near perimeter. A clear direct point must
	# never be manufactured inside the blocked area.
	NavSystem.reserve_area(18003, center, (ram_reach + 1.0) * 2.0, (ram_reach + 1.0) * 2.0)
	_expect(not ram_a._remaining_route_clear() and not ram_a._choose_siege_approach(structure, ram_reach).is_finite(), "blocked ram perimeter rejects direct shortcuts")
	ram_a._plan_attack_path(ram_reach)
	_expect(not ram_a._siege_approach_point.is_finite() and ram_a.target == structure and ram_a.state == Unit.STATE_ATTACK and NavSystem.path_metrics().queries > 0, "unavailable ram approach uses existing attack planner")
	NavSystem.release_area(18003)
	ram_a._plan_attack_path(ram_reach)
	_expect(ram_a._siege_approach_point.is_finite(), "ram can select approach after obstacle removal")
	ram_a.stop()
	_expect(not ram_a._siege_approach_point.is_finite() and ram_a._siege_attempt_target_id == 0 and ram_a._siege_approach_target_id == 0, "stop clears siege approach state")
	var enemy: Unit = _unit(&"pit_reaver", GameState.TEAM_HORDE, center + Vector3(0, 0, 4))
	cat.attack_target(enemy)
	_expect(not cat._uses_siege_approach() and not cat._siege_approach_point.is_finite() and not ram_a.can_attack_target(enemy), "catapult unit attacks and ram restrictions unchanged")
	structure.apply_damage(structure.hp + 1)
	ram_b._attack_tick(0.0)
	_expect(ram_b.target == null and ram_b.state == Unit.STATE_IDLE and not ram_b._siege_approach_point.is_finite(), "destroyed structure releases approach")
