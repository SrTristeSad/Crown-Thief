extends Node

var _failures: PackedStringArray = []


func _ready() -> void:
	GameState.reset_match()
	Selection.clear()

	var enemy := Unit.new()
	enemy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	add_child(enemy)
	await get_tree().process_frame

	var CommandControllerScript: GDScript = load("res://scripts/input/command_controller.gd")
	var command: Variant = CommandControllerScript.new()

	command._select_unit(enemy, false)
	_expect(Selection.has_units(), "Enemy click selects an inspectable unit")
	_expect(Selection.units.size() == 1 and Selection.units[0] == enemy, "Enemy unit is stored as the active inspected selection")

	Selection.clear()
	Selection.select_units([enemy])
	command._command_move(Vector3(10, 0, 10))
	_expect(enemy.state != Unit.STATE_MOVE, "Enemy inspected selection cannot be issued move commands")

	Selection.clear()
	if is_instance_valid(enemy):
		remove_child(enemy)
		enemy.free()
	if command != null and is_instance_valid(command):
		command.free()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return

	print("[PASS] enemy selection probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
