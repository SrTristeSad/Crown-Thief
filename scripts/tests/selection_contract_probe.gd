extends Node

var _failures: PackedStringArray = []
var _signal_count: int = 0


func _ready() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	Selection.clear()
	if not Selection.selection_changed.is_connected(_on_selection_changed):
		Selection.selection_changed.connect(_on_selection_changed)

	await _expect_queries_are_pure()
	await _expect_prune_invalid_emits_once()

	Selection.clear()
	if Selection.selection_changed.is_connected(_on_selection_changed):
		Selection.selection_changed.disconnect(_on_selection_changed)

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] selection contract probe")
	get_tree().quit(0)


func _expect_queries_are_pure() -> void:
	var unit := Unit.new()
	unit.setup(&"mason", GameState.TEAM_KINGDOM)
	add_child(unit)
	await get_tree().process_frame

	_signal_count = 0
	Selection.select_units([unit])
	_expect(_signal_count == 1, "Selecting units emits one selection_changed signal")

	_signal_count = 0
	Selection.has_units()
	Selection.has_building()
	_expect(_signal_count == 0, "Selection query helpers do not emit signals")
	var stable: Array = Selection.units
	for i: int in range(10):
		_expect(not Selection.prune_invalid(), "valid selection needs no compaction")
	_expect(is_same(Selection.units, stable), "valid selection preserves array identity")
	_expect(_signal_count == 0, "unchanged selection compaction stays silent")

	Selection.clear()
	remove_child(unit)
	unit.free()


func _expect_prune_invalid_emits_once() -> void:
	var unit := Unit.new()
	unit.setup(&"mason", GameState.TEAM_KINGDOM)
	add_child(unit)
	await get_tree().process_frame
	Selection.select_units([unit])

	remove_child(unit)
	unit.free()
	await get_tree().process_frame

	_signal_count = 0
	Selection.has_units()
	Selection.has_building()
	_expect(_signal_count == 0, "Selection query helpers stay silent with stale refs")
	_expect(Selection.units.size() == 1, "Selection query helpers do not mutate stale refs")

	var changed: bool = Selection.prune_invalid()
	_expect(changed, "Selection.prune_invalid reports stale refs")
	_expect(_signal_count == 1, "Selection.prune_invalid emits one signal when it changes selection")


func _on_selection_changed() -> void:
	_signal_count += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
