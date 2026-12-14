extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_multiplayer_pause_contract()
	_expect_simulation_sources_check_gate()
	_finish()


func _expect_multiplayer_pause_contract() -> void:
	var StateScript: GDScript = load("res://scripts/globals/multiplayer_state.gd")
	_expect(StateScript != null, "MultiplayerState script loads")
	if StateScript == null:
		return
	var state: Node = StateScript.new()
	_expect(state.has_method("can_advance_simulation"), "MultiplayerState exposes can_advance_simulation")
	state.call("configure_lan_host", 24580, &"dardanor", &"mirgath", "res://maps/forest_crossing.json", 77)
	state.set("status", &"connected")
	state.call("set_local_ready", true)
	state.call("set_remote_ready", true, state.call("match_config_digest"))
	_expect(bool(state.call("can_advance_simulation")), "ready connected LAN match can advance simulation")
	state.call("_on_peer_disconnected", 2)
	_expect(not bool(state.get("remote_ready")), "peer disconnect clears remote ready")
	_expect(not bool(state.call("can_advance_simulation")), "disconnected LAN match cannot advance simulation")


func _expect_simulation_sources_check_gate() -> void:
	var game_state: String = _read_source("res://scripts/globals/game_state.gd")
	var unit: String = _read_source("res://scripts/core/unit.gd")
	var building: String = _read_source("res://scripts/core/building.gd")
	_expect(game_state.contains("MultiplayerState.can_advance_simulation"), "GameState clock checks LAN simulation gate")
	_expect(unit.contains("MultiplayerState.can_advance_simulation"), "Unit physics checks LAN simulation gate")
	_expect(building.contains("MultiplayerState.can_advance_simulation"), "Building physics checks LAN simulation gate")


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
	print("[PASS] LAN disconnect pause probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
