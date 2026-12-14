extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_source_contract()
	_expect_runtime_masks_and_tech()
	_finish()


func _expect_source_contract() -> void:
	var unit_source: String = _read_source("res://scripts/core/unit.gd")
	var catalog_source: String = _read_source("res://scripts/data/faction_catalog.gd")
	var construct: String = _read_source("res://CONSTRUCT.md")
	var checklist: String = _read_source("res://docs/v1-release-checklist.md")

	for token: String in [
		"const AVOIDANCE_LAYER_TEAM_KINGDOM",
		"const AVOIDANCE_LAYER_PASSTHROUGH_KINGDOM",
		"func _uses_pale_charger_pass_through() -> bool:",
		"func pale_charger_pass_through_distance() -> float:",
		"func _refresh_navigation_avoidance_contract() -> void:",
		"_agent.avoidance_layers = _avoidance_layers_for_unit()",
		"_agent.avoidance_mask = _avoidance_mask_for_unit()",
		"pass_through_distance_mult",
	]:
		_expect(unit_source.contains(token), "Unit implements Pale Charger pass-through token `%s`" % token)
	_expect(catalog_source.contains('"pass_through_distance_mult": 1.50'),
		"Pale Bridle catalog keeps the +50% pass-through distance effect")
	_expect(construct.contains("Pale Charger") and construct.contains("pass-through"),
		"CONSTRUCT documents Pale Charger pass-through behavior")
	_expect(checklist.contains("pale_charger_pass_through_probe"),
		"release checklist names the Pale Charger pass-through probe")


func _expect_runtime_masks_and_tech() -> void:
	var world := _new_world(&"ashen", &"dardanor", 1000)
	var charger: Unit = _spawn_unit(world, &"pale_charger", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var ally: Unit = _spawn_unit(world, &"husk_bearer", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var enemy: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_HORDE, Vector3(4, 0, 0))

	var charger_layers: int = charger._avoidance_layers_for_unit()
	var charger_mask: int = charger._avoidance_mask_for_unit()
	var ally_layers: int = ally._avoidance_layers_for_unit()
	var enemy_layers: int = enemy._avoidance_layers_for_unit()
	var ally_mask: int = ally._avoidance_mask_for_unit()
	var enemy_mask: int = enemy._avoidance_mask_for_unit()

	_expect(charger._uses_pale_charger_pass_through(), "Ashen Pale Charger enables pass-through")
	_expect((charger_mask & ally_layers) == 0, "Pale Charger ignores allied avoidance layers")
	_expect((charger_mask & enemy_layers) != 0, "Pale Charger still avoids enemy avoidance layers")
	_expect((ally_mask & charger_layers) == 0, "Allied units ignore same-team Pale Charger pass-through layers")
	_expect((enemy_mask & charger_layers) != 0, "Enemy units still avoid Pale Charger pass-through layers")
	_expect(charger._agent.avoidance_layers == charger_layers, "Pale Charger NavigationAgent uses pass-through layers")
	_expect(charger._agent.avoidance_mask == charger_mask, "Pale Charger NavigationAgent uses enemy-only mask")

	var base_distance: float = charger.pale_charger_pass_through_distance()
	charger.apply_researched_tech(&"pale_bridle")
	_expect(is_equal_approx(charger.pale_charger_pass_through_distance(), base_distance * 1.5),
		"Pale Bridle raises Pale Charger pass-through distance by 50%")
	_expect(is_equal_approx(charger._agent.neighbor_distance, charger.pale_charger_pass_through_distance()),
		"Pale Bridle refreshes the NavigationAgent pass-through distance")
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


func _free_world(world: Node) -> void:
	if world != null and is_instance_valid(world):
		world.free()
	GameState.reset_match()


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] Pale Charger pass-through probe")
	get_tree().quit(0)
