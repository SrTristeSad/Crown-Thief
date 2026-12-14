extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	MapSession.clear()
	MapSession.select_factions(&"granmar", &"houndar")

	var MapWorldBuilderScript: GDScript = load("res://scripts/maps/map_world_builder.gd")
	var map: Dictionary = _load_json("res://maps/salt_river_bend.json")
	var world := Node3D.new()
	get_tree().root.add_child(world)

	var result: Dictionary = MapWorldBuilderScript.build_match_world(world, map)
	_expect(bool(result.get("ok", false)), "map world builder returns ok")

	var human = GameState.get_player(1)
	var ai = GameState.get_player(2)
	_expect(human != null and human.faction_id == &"granmar", "human team uses selected faction")
	_expect(ai != null and ai.faction_id == &"houndar", "ai team uses selected faction")
	_expect(_has_unit(human, &"hearthward"), "human starting builder is translated to Granmar")
	_expect(not _has_unit(human, &"mason"), "human does not keep map-default Dardanor builder after override")
	_expect(_has_unit(ai, &"pup_handler"), "ai starting builder is translated to Houndar")
	_expect(not _has_unit(ai, &"drudge"), "ai does not keep map-default Mirgath builder after override")

	world.queue_free()
	MapSession.clear()
	GameState.reset_match()
	_expect_forest_crossing_squad_spawn(MapWorldBuilderScript)
	_finish()


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}


func _has_unit(player: Object, unit_id: StringName) -> bool:
	if player == null:
		return false
	for unit in player.units:
		if is_instance_valid(unit) and unit.has_method("get_unit_id") and unit.get_unit_id() == unit_id:
			return true
	return false


func _expect_forest_crossing_squad_spawn(MapWorldBuilderScript: GDScript) -> void:
	MapSession.clear()
	Selection.clear()
	Selection.groups.clear()
	GameState.reset_match()

	var map: Dictionary = _load_json("res://maps/forest_crossing.json")
	var world := Node3D.new()
	get_tree().root.add_child(world)
	var result: Dictionary = MapWorldBuilderScript.build_match_world(world, map)
	_expect(bool(result.get("ok", false)), "forest_crossing world build returns ok for squad spawn probe")

	var group_one: Array = Selection.groups.get(1, []) as Array
	_expect(group_one.size() == 8, "forest_crossing assigns the Stagrider squad to control group 1")
	var expected_squad: StringName = &""
	var squad_units: int = 0
	for unit_value in group_one:
		if not (unit_value is Unit) or not is_instance_valid(unit_value):
			continue
		var unit: Unit = unit_value as Unit
		if expected_squad == &"":
			expected_squad = unit.squad_id
		_expect(unit.team == GameState.human_team, "control group 1 only contains human-team units")
		_expect(unit.get_unit_id() == &"stagrider", "control group 1 contains the authored Stagrider squad")
		_expect(unit.squad_id != &"", "Stagrider squad member has a non-empty squad_id")
		_expect(unit.squad_id == expected_squad, "Stagrider squad members share the same squad_id")
		squad_units += 1
	_expect(squad_units == 8, "forest_crossing realizes all eight Stagrider squad members")
	_expect(_count_units(world, &"grovekeeper", GameState.human_team) == 2, "forest_crossing count field realizes both Grovekeeper builders")

	get_tree().root.remove_child(world)
	world.queue_free()
	Selection.clear()
	Selection.groups.clear()
	GameState.reset_match()
	MapSession.clear()


func _count_units(root_node: Node, unit_id: StringName, team: int) -> int:
	var count: int = 0
	for child: Node in root_node.get_children():
		if child is Unit and child.has_method("get_unit_id") and child.get_unit_id() == unit_id and int(child.get("team")) == team:
			count += 1
	return count


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] map session world builder faction probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
