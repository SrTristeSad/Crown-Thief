extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_cog_tinker_installs_first_two_towers_instantly()
	_expect_cap_falls_back_to_normal_builder_walk()
	_expect_other_builders_still_walk_towers()
	_finish()


func _expect_cog_tinker_installs_first_two_towers_instantly() -> void:
	var world := _new_world(&"pirust", &"mirgath")
	var cog: Unit = _spawn_unit(world, &"cog_tinker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before: int = player.buildings.size()
	cog.start_build(&"tower", Vector3(8, 0, 0))
	_expect(player.buildings.size() == before + 1, "Cog-tinker instantly places first turret tower")
	var first_tower: Building = player.buildings[player.buildings.size() - 1] as Building
	_expect(first_tower != null, "instant turret is a Building node")
	if first_tower == null:
		_free_world(world)
		return
	_expect(first_tower.get_building_id() == &"tower", "instant turret uses shared tower building id")
	_expect(not first_tower.under_construction, "instant turret starts finished")
	_expect(first_tower.has_meta("instant_deployed_by") and first_tower.get_meta("instant_deployed_by") == &"cog_tinker",
		"instant turret is tagged as Cog-tinker deployment")
	_expect(cog.state == Unit.STATE_IDLE, "Cog-tinker remains free after instant turret deployment")

	cog.start_build(&"tower", Vector3(14, 0, 0))
	_expect(player.buildings.size() == before + 2, "Cog-tinker instantly places second turret tower")
	_free_world(world)


func _expect_cap_falls_back_to_normal_builder_walk() -> void:
	var world := _new_world(&"pirust", &"mirgath")
	var cog: Unit = _spawn_unit(world, &"cog_tinker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	cog.start_build(&"tower", Vector3(8, 0, 0))
	cog.start_build(&"tower", Vector3(14, 0, 0))
	var before_third: int = player.buildings.size()
	cog.start_build(&"tower", Vector3(20, 0, 0))
	_expect(player.buildings.size() == before_third, "third Cog-tinker tower is not instant after turret cap")
	_expect(cog.state == Unit.STATE_BUILD, "third Cog-tinker tower falls back to normal builder walk")
	_free_world(world)


func _expect_other_builders_still_walk_towers() -> void:
	var world := _new_world(&"dardanor", &"mirgath")
	var mason: Unit = _spawn_unit(world, &"mason", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before: int = player.buildings.size()
	mason.start_build(&"tower", Vector3(8, 0, 0))
	_expect(player.buildings.size() == before, "non-Pirust builder does not instantly place tower")
	_expect(mason.state == Unit.STATE_BUILD, "non-Pirust builder walks to tower site")
	_free_world(world)


func _new_world(human_faction: StringName, ai_faction: StringName) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, 1000)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, ai_faction, 1000)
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
	print("[PASS] Pirust turret deploy probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
