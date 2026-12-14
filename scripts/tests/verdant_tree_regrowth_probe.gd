extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_source_contract()
	_expect_grovekeeper_only_tree_regrowth()
	_expect_command_bus_authorizes_regrown_tree()
	_expect_placement_rejects_tree_stacking()
	_expect_tuskers_ignore_regrown_tree_blockers()
	_expect_match_save_persists_regrown_trees()
	_finish()


func _expect_source_contract() -> void:
	var unit_source: String = _read_source("res://scripts/core/unit.gd")
	var faction_source: String = _read_source("res://scripts/globals/faction_db.gd")
	var hud_source: String = _read_source("res://scripts/ui/hud.gd")
	var map_source: String = _read_source("res://scripts/maps/map_world_builder.gd")
	var save_source: String = _read_source("res://scripts/globals/match_save.gd")
	var verdant_doc: String = _read_source("res://docs/factions/verdant.md")
	var verdant_stitch: String = _read_source("res://docs/stitch_godot_tactical_rts/verdant.md")

	_expect(unit_source.contains("VERDANT_TREE_ID"), "Unit declares the Verdant tree build id")
	_expect(unit_source.contains("can_build_structure"), "Unit exposes structure-specific build authorization")
	_expect(unit_source.contains("_spawn_regrown_tree"), "Unit has a regrown-tree build path")
	_expect(faction_source.contains("KIND_PROP"), "FactionDB classifies non-building prop buildables")
	_expect(faction_source.contains("verdant_tree"), "FactionDB registers the Grovekeeper tree prop")
	_expect(hud_source.contains("_buildable_structure_ids"), "HUD builds contextual structure commands")
	_expect(hud_source.contains("VERDANT_TREE_ID"), "HUD exposes the Verdant tree command when selected")
	_expect(map_source.contains("spawn_tree_prop"), "MapWorldBuilder shares tree prop construction with runtime builds")
	_expect(map_source.contains("TREE_BLOCKER_COLLISION_LAYER"), "MapWorldBuilder isolates regrown tree collision")
	_expect(unit_source.contains("_ignores_tree_blockers"), "Unit has Tusker-specific tree blocker collision bypass")
	_expect(save_source.contains("_capture_tree_props"), "MatchSave captures dynamic tree props")
	_expect(save_source.contains("_restore_tree_props"), "MatchSave restores dynamic tree props")
	_expect(not verdant_doc.contains("planned implementation"), "Verdant root doc describes implemented tree regrowth")
	_expect(not verdant_stitch.contains("planned implementation"), "Verdant Stitch doc mirrors implemented tree regrowth")


func _expect_grovekeeper_only_tree_regrowth() -> void:
	var world := _new_world(&"verdant", &"dardanor", 1000)
	var grovekeeper: Unit = _spawn_unit(world, &"grovekeeper", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var mason: Unit = _spawn_unit(world, &"mason", GameState.TEAM_HORDE, Vector3(8, 0, 0))
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before_buildings: int = player.buildings.size()

	_expect(grovekeeper.has_method("can_build_structure"), "builders expose structure authorization")
	_expect(grovekeeper.can_build_structure(&"verdant_tree"), "Verdant Grovekeeper can regrow tree props")
	_expect(not mason.can_build_structure(&"verdant_tree"), "non-Verdant builders cannot regrow tree props")
	_expect(FactionDB.building(&"verdant_tree").get("kind", &"") == FactionDB.KIND_PROP, "regrown tree is catalogued as a prop")

	grovekeeper.start_build(&"verdant_tree", Vector3(4, 0, 0))
	grovekeeper._spawn_pending_building()
	var trees: Array = world.get_tree().get_nodes_in_group("regrown_trees")
	_expect(trees.size() == 1, "Grovekeeper creates one regrown tree prop")
	if not trees.is_empty():
		var tree: Node3D = trees[0] as Node3D
		_expect(tree != null, "regrown tree is a Node3D")
		if tree != null:
			_expect(tree.is_in_group("trees"), "regrown tree joins the shared trees group")
			_expect(tree.has_meta("regrown_tree") and bool(tree.get_meta("regrown_tree")), "regrown tree is save-tagged")
			_expect(tree.has_meta("team") and int(tree.get_meta("team")) == GameState.TEAM_KINGDOM, "regrown tree records owning team")
			_expect(_has_child_type(tree, "NavigationObstacle3D"), "regrown tree has a navigation obstacle")
			_expect(_has_child_type(tree, "StaticBody3D"), "regrown tree has blocking collision")
	_expect(player.buildings.size() == before_buildings, "regrown trees do not register as buildings")
	_expect(grovekeeper.state == Unit.STATE_IDLE, "Grovekeeper becomes idle after placing a tree prop")
	_free_world(world)


func _expect_command_bus_authorizes_regrown_tree() -> void:
	var world := _new_world(&"verdant", &"dardanor", 1000)
	var grovekeeper: Unit = _spawn_unit(world, &"grovekeeper", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy_mason: Unit = _spawn_unit(world, &"mason", GameState.TEAM_HORDE, Vector3(8, 0, 0))
	var human = GameState.get_player(GameState.TEAM_KINGDOM)
	var enemy = GameState.get_player(GameState.TEAM_HORDE)
	var cost: int = int(FactionDB.building(&"verdant_tree").get("cost", 0))
	var human_gold_before: int = human.gold
	var enemy_gold_before: int = enemy.gold

	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	var bus: Node = BusScript.new()
	world.add_child(bus)

	var enemy_units: Array[Node] = [enemy_mason]
	_expect(bus._apply_build_structure(enemy_units, GameState.TEAM_HORDE, Vector3(4, 0, 0), &"verdant_tree") == 0,
		"CommandBus rejects non-Verdant builders before spending")
	_expect(enemy.gold == enemy_gold_before, "rejected tree command does not spend gold")
	var grove_units: Array[Node] = [grovekeeper]
	_expect(bus._apply_build_structure(grove_units, GameState.TEAM_KINGDOM, Vector3(4, 0, 0), &"verdant_tree") == 1,
		"CommandBus accepts Grovekeeper tree regrowth")
	# Spend is deferred to Unit._spawn_pending_building so a redirected
	# worker doesn't burn gold for a tree that never starts.
	_expect(human.gold == human_gold_before, "accepted tree command defers the gold spend")
	_expect(grovekeeper.state == Unit.STATE_BUILD, "accepted tree command sends Grovekeeper to build")
	grovekeeper._spawn_pending_building()
	_expect(human.gold == human_gold_before - cost, "tree spend lands when the Grovekeeper builds")
	_free_world(world)


func _expect_placement_rejects_tree_stacking() -> void:
	var world := _new_world(&"verdant", &"dardanor", 1000)
	_spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var grovekeeper: Unit = _spawn_unit(world, &"grovekeeper", GameState.TEAM_KINGDOM, Vector3(3, 0, 0))
	Selection.clear()
	Selection.select_units([grovekeeper])

	var PlacementScript: GDScript = load("res://scripts/input/placement_ghost.gd")
	var placement: Node = PlacementScript.new()
	world.add_child(placement)
	placement._building_id = &"verdant_tree"
	placement._data = FactionDB.building(&"verdant_tree")
	MapWorldBuilder.spawn_tree_prop(world, Vector3(8, 0, 0), 0.0, 1.0, true, GameState.TEAM_KINGDOM)

	_expect(not placement._is_valid_placement(Vector3(8.25, 0, 0)), "placement rejects stacking regrown trees")
	_expect(placement._is_valid_placement(Vector3(14, 0, 0)), "placement accepts a clear tree site inside keep radius")
	_free_world(world)


func _expect_tuskers_ignore_regrown_tree_blockers() -> void:
	var world := _new_world(&"mirgath", &"dardanor", 1000)
	var tusker: Unit = _spawn_unit(world, &"tusker_rider", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var reaver: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_KINGDOM, Vector3(3, 0, 0))
	var tree_mask: int = MapWorldBuilder.TREE_BLOCKER_COLLISION_LAYER
	_expect((reaver.collision_mask & tree_mask) != 0, "normal Mirgath infantry collides with regrown tree blockers")
	_expect((tusker.collision_mask & tree_mask) == 0, "Mirgath Tusker Riders ignore regrown tree blockers")
	_free_world(world)


func _expect_match_save_persists_regrown_trees() -> void:
	var world := _new_world(&"verdant", &"dardanor", 1000)
	_spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_spawn_building(world, &"keep", GameState.TEAM_HORDE, Vector3(20, 0, 0))
	MapWorldBuilder.spawn_tree_prop(world, Vector3(6, 0, 3), 0.35, 1.1, true, GameState.TEAM_KINGDOM)

	var snapshot: Dictionary = MatchSave.capture_snapshot()
	_expect(_snapshot_has_regrown_tree(snapshot, GameState.TEAM_KINGDOM, Vector3(6, 0, 3)), "snapshot records regrown tree props")
	var restored_world := Node3D.new()
	get_tree().root.add_child(restored_world)
	var restore_result: Dictionary = MatchSave.restore_snapshot_into_scene(restored_world, snapshot)
	_expect(bool(restore_result.get("ok", false)), "MatchSave restores a snapshot with regrown trees")
	_expect(_world_has_regrown_tree(restored_world, GameState.TEAM_KINGDOM, Vector3(6, 0, 3)), "restore recreates regrown tree props")

	get_tree().root.remove_child(restored_world)
	restored_world.queue_free()
	_free_world(world)


func _snapshot_has_regrown_tree(snapshot: Dictionary, team: int, pos: Vector3) -> bool:
	for tree_value in snapshot.get("trees", []):
		if not (tree_value is Dictionary):
			continue
		var tree_data: Dictionary = tree_value as Dictionary
		if StringName(String(tree_data.get("id", ""))) != &"regrown_tree":
			continue
		if int(tree_data.get("team", 0)) != team:
			continue
		var saved_pos: Vector3 = _array_to_v3(tree_data.get("pos", []))
		if saved_pos.distance_to(pos) <= 0.05:
			return true
	return false


func _world_has_regrown_tree(world: Node, team: int, pos: Vector3) -> bool:
	for tree_value in world.get_tree().get_nodes_in_group("regrown_trees"):
		var tree: Node3D = tree_value as Node3D
		if tree == null:
			continue
		if not world.is_ancestor_of(tree):
			continue
		if int(tree.get_meta("team", 0)) != team:
			continue
		if tree.global_position.distance_to(pos) <= 0.05:
			return true
	return false


func _has_child_type(node: Node, type_name: String) -> bool:
	for child in node.get_children():
		if child.get_class() == type_name:
			return true
		if _has_child_type(child, type_name):
			return true
	return false


func _read_source(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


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


func _array_to_v3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func _free_world(world: Node) -> void:
	Selection.clear()
	if world != null and is_instance_valid(world):
		get_tree().root.remove_child(world)
		world.queue_free()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] Verdant tree regrowth probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
