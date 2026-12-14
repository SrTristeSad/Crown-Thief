extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_fixed_step_sources()
	_finish()


func _expect_fixed_step_sources() -> void:
	var game_state: String = _read_source("res://scripts/globals/game_state.gd")
	var building: String = _read_source("res://scripts/core/building.gd")
	var unit: String = _read_source("res://scripts/core/unit.gd")
	var command_bus: String = _read_source("res://scripts/globals/command_bus.gd")
	_expect(not game_state.is_empty(), "GameState source opens")
	_expect(not building.is_empty(), "Building source opens")
	_expect(not unit.is_empty(), "Unit source opens")
	_expect(not command_bus.is_empty(), "CommandBus source opens")
	if game_state.is_empty() or building.is_empty() or unit.is_empty() or command_bus.is_empty():
		return

	_expect(game_state.contains("func _physics_process(delta: float) -> void:"), "GameState match clock advances on fixed physics ticks")
	_expect(not game_state.contains("func _process(delta: float) -> void:"), "GameState does not advance match clock on variable process ticks")
	_expect(building.contains("func _physics_process(delta: float) -> void:"), "Building production/construction timers advance on fixed physics ticks")
	_expect(not building.contains("func _process(delta: float) -> void:"), "Building timers do not advance on variable process ticks")
	_expect(unit.contains("func _physics_process(delta: float) -> void:"), "Unit state machine advances on fixed physics ticks")
	_expect(command_bus.contains("func _physics_process(delta: float) -> void:"), "CommandBus lockstep advances on fixed physics ticks")
	_expect(command_bus.contains("return _lockstep_tick * lockstep_step_msec()"), "Multiplayer checksum time is derived from lockstep tick")
	_expect(unit.contains("_deterministic_chance_roll"), "Unit chance combat uses deterministic roll helper")
	_expect(not unit.contains("randf(") and not unit.contains("randi("), "Unit simulation does not use global RNG")
	_expect(unit.contains("func deterministic_state_snapshot() -> Dictionary:"), "Unit owns deterministic runtime checksum state")
	_expect(command_bus.contains("deterministic_state_snapshot"), "CommandBus checksum includes unit runtime state")
	_expect(unit.contains("\"charge_first_hit_used\"") and unit.contains("\"dodge_first_attack_used\""), "One-shot tech state is saved and checksummed")


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] fixed step simulation probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
