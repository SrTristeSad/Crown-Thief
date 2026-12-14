extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var game_state: String = _read_source("res://scripts/globals/game_state.gd")
	var hud: String = _read_source("res://scripts/ui/hud.gd")
	var building: String = _read_source("res://scripts/core/building.gd")
	var unit: String = _read_source("res://scripts/core/unit.gd")
	var placement: String = _read_source("res://scripts/input/placement_ghost.gd")

	_expect(game_state.contains("signal building_completed(team: int, building_id: StringName)"),
		"GameState exposes building_completed alert signal")
	_expect(game_state.contains("signal unit_trained(team: int, unit_id: StringName)"),
		"GameState exposes unit_trained alert signal")
	_expect(game_state.contains("signal hero_leveled(team: int, unit_id: StringName, new_level: int)"),
		"GameState exposes hero_leveled alert signal")
	_expect(game_state.contains("signal placement_denied(team: int, building_id: StringName, reason: String)"),
		"GameState exposes placement_denied alert signal")
	_expect(game_state.contains("signal base_under_attack(team: int, attacker_team: int, target_id: StringName)"),
		"GameState exposes base_under_attack alert signal")
	_expect(game_state.contains("const BASE_UNDER_ATTACK_ALERT_COOLDOWN"),
		"GameState throttles base-under-attack alerts")
	_expect(game_state.contains("_base_under_attack_last_time.clear()"),
		"GameState clears base-under-attack throttle state between matches")

	_expect(building.contains("GameState.notify_building_completed(team, building_id)"),
		"Completed buildings notify GameState")
	_expect(building.contains("GameState.notify_unit_trained(team, uid)"),
		"Completed unit training notifies GameState")
	_expect(building.contains("GameState.notify_base_under_attack(team, _combat_source_team(source), building_id)"),
		"Building damage notifies base-under-attack alerts")
	_expect(unit.contains("GameState.notify_hero_leveled(team, unit_id, level)"),
		"Hero level-ups notify GameState")
	_expect(placement.contains("GameState.notify_placement_denied(GameState.human_team, _building_id, \"invalid placement\")"),
		"Invalid placement clicks notify GameState")
	_expect(placement.contains("GameState.notify_placement_denied(GameState.human_team, _building_id, \"not enough gold\")"),
		"Late affordability placement failures notify GameState")
	_expect(placement.contains("GameState.notify_placement_denied(GameState.human_team, _building_id, \"no builder selected\")"),
		"Missing/dead builder placement failures notify GameState")
	_expect(_source_window_contains(placement, "\"no builder selected\"", "cancel()"),
		"Missing/dead builder placement path cancels the ghost")

	_expect(hud.contains("GameState.building_completed.connect(_on_building_completed)"),
		"HUD subscribes to building completion alerts")
	_expect(hud.contains("GameState.unit_trained.connect(_on_unit_trained)"),
		"HUD subscribes to unit training alerts")
	_expect(hud.contains("GameState.hero_leveled.connect(_on_hero_leveled)"),
		"HUD subscribes to hero level alerts")
	_expect(hud.contains("GameState.placement_denied.connect(_on_placement_denied)"),
		"HUD subscribes to placement denial alerts")
	_expect(hud.contains("GameState.base_under_attack.connect(_on_base_under_attack)"),
		"HUD subscribes to base-under-attack alerts")
	_expect(hud.contains("Need %dg more for %s."),
		"HUD reports build affordability shortfall")
	_expect(hud.contains("func _on_building_completed(team: int, building_id: StringName) -> void:"),
		"HUD handles building completion alerts")
	_expect(hud.contains("func _on_unit_trained(team: int, unit_id: StringName) -> void:"),
		"HUD handles unit training alerts")
	_expect(hud.contains("func _on_hero_leveled(team: int, unit_id: StringName, new_level: int) -> void:"),
		"HUD handles hero level alerts")
	_expect(hud.contains("func _on_placement_denied(team: int, building_id: StringName, reason: String) -> void:"),
		"HUD handles placement denial alerts")
	_expect(hud.contains("func _on_base_under_attack(team: int, attacker_team: int, target_id: StringName) -> void:"),
		"HUD handles base-under-attack alerts")
	_expect(hud.contains("Base under attack: %s."),
		"HUD renders a base-under-attack ticker message")
	_expect(hud.contains("\"Victory secured.\"") and hud.contains("\"Defeat.\""),
		"HUD emits match result alerts before routing to results")

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] HUD event feedback probe")
	quit(0)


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


func _source_window_contains(source: String, anchor: String, needle: String, window: int = 360) -> bool:
	var anchor_index := source.find(anchor)
	if anchor_index < 0:
		return false
	var start_index: int = max(anchor_index - window, 0)
	var snippet := source.substr(start_index, window * 2)
	return snippet.contains(needle)
