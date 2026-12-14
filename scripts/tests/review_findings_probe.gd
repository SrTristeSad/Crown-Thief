extends Node

var _failures: Array[String] = []
var _unit_signal_emitted: bool = false
var _building_signal_emitted: bool = false


func _ready() -> void:
	await _expect_fog_hides_clear_inspection()
	await _expect_enemy_inspection_not_saved_to_control_group()
	await _expect_selection_prune_emits_on_dead_refs()
	await _expect_double_click_selects_same_friendly_type()
	_expect_player_starts_are_validated()

	if _failures.is_empty():
		print("[PASS] review findings probe")
		get_tree().quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		get_tree().quit(1)


func _reset_players() -> void:
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 500)
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	Selection.clear()
	Selection.groups.clear()


func _expect_fog_hides_clear_inspection() -> void:
	_reset_players()

	var enemy := Unit.new()
	enemy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	add_child(enemy)
	await get_tree().process_frame

	Selection.select_units([enemy])
	enemy.set_fog_visible(false)
	_expect(not Selection.has_units(), "Fog-hidden inspected enemy unit clears selection")

	var enemy_building := Building.new()
	enemy_building.setup(&"farm", GameState.TEAM_HORDE, true)
	add_child(enemy_building)
	await get_tree().process_frame

	Selection.select_building(enemy_building)
	enemy_building.set_fog_visible(false)
	_expect(not Selection.has_building(), "Fog-hidden inspected enemy building clears selection")

	_free_node(enemy)
	_free_node(enemy_building)
	Selection.clear()


func _expect_enemy_inspection_not_saved_to_control_group() -> void:
	_reset_players()

	var friendly := Unit.new()
	friendly.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(friendly)
	var enemy := Unit.new()
	enemy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	add_child(enemy)
	await get_tree().process_frame

	Selection.select_units([enemy])
	Selection.assign_group(1)
	_expect(Selection.groups.get(1, []).is_empty(), "Enemy inspected unit is not stored in control groups")

	Selection.select_units([friendly])
	Selection.assign_group(2)
	_expect(Selection.groups.get(2, []).size() == 1 and Selection.groups[2][0] == friendly, "Friendly unit is still stored in control groups")

	_free_node(friendly)
	_free_node(enemy)
	Selection.clear()


func _expect_selection_prune_emits_on_dead_refs() -> void:
	_reset_players()

	var selected_unit := Unit.new()
	selected_unit.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(selected_unit)
	await get_tree().process_frame

	Selection.select_units([selected_unit])
	_unit_signal_emitted = false
	Selection.selection_changed.connect(_mark_unit_signal, CONNECT_ONE_SHOT)
	_free_node(selected_unit)
	_expect(not Selection.has_units(), "Invalid selected unit is not reported as selected")
	_expect(not _unit_signal_emitted, "Selection query does not emit while checking invalid unit")
	_expect(Selection.prune_invalid(), "Invalid selected unit is pruned explicitly")
	_expect(_unit_signal_emitted, "Explicit unit prune emits selection_changed")

	var selected_building := Building.new()
	selected_building.setup(&"farm", GameState.TEAM_KINGDOM, true)
	add_child(selected_building)
	await get_tree().process_frame

	Selection.select_building(selected_building)
	_building_signal_emitted = false
	Selection.selection_changed.connect(_mark_building_signal, CONNECT_ONE_SHOT)
	_free_node(selected_building)
	_expect(not Selection.has_building(), "Invalid selected building is not reported as selected")
	_expect(not _building_signal_emitted, "Selection query does not emit while checking invalid building")
	_expect(Selection.prune_invalid(), "Invalid selected building is pruned explicitly")
	_expect(_building_signal_emitted, "Explicit building prune emits selection_changed")

	Selection.clear()


func _expect_double_click_selects_same_friendly_type() -> void:
	_reset_players()

	var footguard_a := Unit.new()
	footguard_a.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(footguard_a)
	var footguard_b := Unit.new()
	footguard_b.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(footguard_b)
	var mason := Unit.new()
	mason.setup(&"mason", GameState.TEAM_KINGDOM)
	add_child(mason)
	var enemy_footguard := Unit.new()
	enemy_footguard.setup(&"footguard", GameState.TEAM_HORDE)
	add_child(enemy_footguard)
	await get_tree().process_frame

	var ControllerScript: GDScript = load("res://scripts/input/command_controller.gd")
	var controller: Node = ControllerScript.new()
	add_child(controller)

	controller.call("_select_unit", footguard_a, false, true)
	_expect(Selection.units.has(footguard_a), "Double-click keeps clicked unit selected")
	_expect(Selection.units.has(footguard_b), "Double-click selects same friendly unit type")
	_expect(not Selection.units.has(mason), "Double-click excludes other friendly unit types")
	_expect(not Selection.units.has(enemy_footguard), "Double-click excludes enemy inspected units")

	Selection.select_units([mason])
	controller.call("_select_unit", footguard_a, true, true)
	_expect(Selection.units.has(mason), "Shift double-click preserves existing friendly selection")
	_expect(Selection.units.has(footguard_a) and Selection.units.has(footguard_b), "Shift double-click adds same friendly unit type")

	_free_node(controller)
	_free_node(footguard_a)
	_free_node(footguard_b)
	_free_node(mason)
	_free_node(enemy_footguard)
	Selection.clear()


func _expect_player_starts_are_validated() -> void:
	var MapDataScript: GDScript = load("res://scripts/maps/map_data.gd")
	var map: Dictionary = MapDataScript.create_empty("bad_start", "Bad Start", Vector2(120, 120))
	map.players = [
		{"team": 1, "kind": "human", "faction": "argent", "starting_gold": 500, "start": [999.0, 0.0, 0.0]},
		{"team": 2, "kind": "ai", "faction": "iron", "starting_gold": 500, "start": [35.0, 0.0, -35.0]}
	]
	map.objects = [
		{"type": "building", "id": "keep", "team": 1, "pos": [-35.0, 0.0, 35.0], "rot_y": 0.0, "instant": true},
		{"type": "building", "id": "keep", "team": 2, "pos": [35.0, 0.0, -35.0], "rot_y": 0.0, "instant": true}
	]
	var result: Dictionary = MapDataScript.validate(map)
	_expect(not bool(result.ok), "Map validation rejects out-of-bounds player start")
	_expect(_errors_contain(result.errors, "start"), "Map validation reports player start errors")


func _errors_contain(errors: Array, needle: String) -> bool:
	for err in errors:
		if String(err).contains(needle):
			return true
	return false


func _mark_unit_signal() -> void:
	_unit_signal_emitted = true


func _mark_building_signal() -> void:
	_building_signal_emitted = true


func _free_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()


func _expect(value: bool, message: String) -> void:
	if not value:
		_failures.append(message)
