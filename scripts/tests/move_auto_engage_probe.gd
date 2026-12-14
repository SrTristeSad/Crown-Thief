extends Node

var _failures: PackedStringArray = []


func _ready() -> void:
	GameState.reset_match()

	await _expect_plain_move_does_not_auto_engage_enemy_unit()
	await _expect_plain_move_does_not_auto_engage_enemy_building()
	await _expect_attack_move_auto_engages_enemy_unit()
	await _expect_attack_move_auto_engages_enemy_building()
	await _expect_move_order_cancels_existing_attack_target()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return

	print("[PASS] move / attack-move engage probe")
	get_tree().quit(0)


func _expect_plain_move_does_not_auto_engage_enemy_unit() -> void:
	var friendly := Unit.new()
	friendly.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(friendly)
	var enemy := Unit.new()
	enemy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	add_child(enemy)
	await get_tree().process_frame

	friendly.global_position = Vector3.ZERO
	enemy.global_position = Vector3(2.0, 0, 0)
	friendly.move_to(Vector3(20, 0, 0))
	friendly._move_tick(0.016)

	_expect(friendly.state != Unit.STATE_ATTACK, "Plain move does not auto-engage enemy units inside acquisition range")
	_expect(friendly.target == null, "Plain move keeps the current attack target cleared")

	_free_unit(friendly)
	_free_unit(enemy)


func _expect_plain_move_does_not_auto_engage_enemy_building() -> void:
	var friendly := Unit.new()
	friendly.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(friendly)
	var enemy_building := Building.new()
	enemy_building.setup(&"farm", GameState.TEAM_HORDE, true)
	add_child(enemy_building)
	await get_tree().process_frame

	friendly.global_position = Vector3.ZERO
	enemy_building.global_position = Vector3(2.0, 0, 0)
	friendly.move_to(Vector3(20, 0, 0))
	friendly._move_tick(0.016)

	_expect(friendly.state != Unit.STATE_ATTACK, "Plain move does not auto-engage enemy buildings inside acquisition range")
	_expect(friendly.target == null, "Plain move keeps the current building attack target cleared")

	_free_unit(friendly)
	if is_instance_valid(enemy_building):
		remove_child(enemy_building)
		enemy_building.free()


func _expect_attack_move_auto_engages_enemy_unit() -> void:
	var friendly := Unit.new()
	friendly.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(friendly)
	var enemy := Unit.new()
	enemy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	add_child(enemy)
	await get_tree().process_frame

	friendly.global_position = Vector3.ZERO
	enemy.global_position = Vector3(2.0, 0, 0)
	friendly.attack_move_to(Vector3(20, 0, 0))
	friendly._attack_move_tick(0.016)

	_expect(friendly.state == Unit.STATE_ATTACK, "Attack-move auto-engages enemy units inside acquisition range")
	_expect(friendly.target == enemy, "Attack-move targets the nearby enemy unit")

	_free_unit(friendly)
	_free_unit(enemy)


func _expect_attack_move_auto_engages_enemy_building() -> void:
	var friendly := Unit.new()
	friendly.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(friendly)
	var enemy_building := Building.new()
	enemy_building.setup(&"farm", GameState.TEAM_HORDE, true)
	add_child(enemy_building)
	await get_tree().process_frame

	friendly.global_position = Vector3.ZERO
	enemy_building.global_position = Vector3(2.0, 0, 0)
	friendly.attack_move_to(Vector3(20, 0, 0))
	friendly._attack_move_tick(0.016)

	_expect(friendly.state == Unit.STATE_ATTACK, "Attack-move auto-engages enemy buildings inside acquisition range")
	_expect(friendly.target == enemy_building, "Attack-move targets the nearby enemy building")

	_free_unit(friendly)
	if is_instance_valid(enemy_building):
		remove_child(enemy_building)
		enemy_building.free()


func _expect_move_order_cancels_existing_attack_target() -> void:
	var friendly := Unit.new()
	friendly.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(friendly)
	var enemy := Unit.new()
	enemy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	add_child(enemy)
	await get_tree().process_frame

	friendly.global_position = Vector3.ZERO
	enemy.global_position = Vector3(2.0, 0, 0)
	friendly.attack_target(enemy)
	friendly.move_to(Vector3(20, 0, 0))
	friendly._move_tick(0.016)

	_expect(friendly.state != Unit.STATE_ATTACK, "RMB move-away cancels STATE_ATTACK")
	_expect(friendly.target == null, "RMB move-away clears the previous attack target")

	_free_unit(friendly)
	_free_unit(enemy)


func _free_unit(unit: Unit) -> void:
	if is_instance_valid(unit):
		remove_child(unit)
		unit.free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
