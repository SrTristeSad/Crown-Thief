extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_multiplayer_rejoin_contract()
	_expect_match_save_auto_resync_contract()
	_expect_hud_rejoin_surface()
	_finish()


func _expect_multiplayer_rejoin_contract() -> void:
	var StateScript: GDScript = load("res://scripts/globals/multiplayer_state.gd")
	_expect(StateScript != null, "MultiplayerState script loads")
	if StateScript == null:
		return
	var state: Node = StateScript.new()
	_expect(state.has_signal("reconnect_state_changed"), "MultiplayerState emits reconnect_state_changed")
	_expect(state.has_signal("rejoin_resync_requested"), "MultiplayerState emits rejoin_resync_requested")
	_expect(state.has_method("schedule_reconnect"), "MultiplayerState exposes schedule_reconnect")
	_expect(state.has_method("cancel_reconnect"), "MultiplayerState exposes cancel_reconnect")
	_expect(state.has_method("reconnect_summary"), "MultiplayerState exposes reconnect_summary")
	_expect(state.has_method("needs_rejoin_resync"), "MultiplayerState exposes needs_rejoin_resync")
	_expect(state.has_method("mark_rejoin_resync_complete"), "MultiplayerState exposes mark_rejoin_resync_complete")
	state.call("configure_lan_join", "127.0.0.1", 24580, &"mirgath", &"dardanor", "res://maps/forest_crossing.json", 77)
	state.set("status", &"connected")
	state.call("set_local_ready", true)
	state.call("set_remote_ready", true, state.call("match_config_digest"))
	state.call("_on_server_disconnected")
	var reconnect: Dictionary = state.call("reconnect_summary")
	_expect(bool(reconnect.get("active", false)), "joiner schedules automatic reconnect after server disconnect")
	_expect(StringName(String(state.get("status"))) == &"reconnecting", "joiner enters reconnecting status")
	_expect(not bool(state.call("can_advance_simulation")), "reconnecting LAN session cannot advance simulation")
	state.call("_on_connected_to_server")
	_expect(bool(state.call("needs_rejoin_resync")), "reconnected joiner marks resync required")
	state.call("mark_rejoin_resync_complete", "probe")
	_expect(not bool(state.call("needs_rejoin_resync")), "resync completion clears rejoin flag")


func _expect_match_save_auto_resync_contract() -> void:
	var source: String = _read_source("res://scripts/globals/match_save.gd")
	_expect(source.contains("MultiplayerState.rejoin_resync_requested.connect"), "MatchSave listens for rejoin resync requests")
	_expect(source.contains("MultiplayerState.ready_state_changed.connect"), "MatchSave retries rejoin resync when ready state changes")
	_expect(source.contains("_on_rejoin_resync_requested"), "MatchSave has rejoin resync request handler")
	_expect(source.contains("_try_send_rejoin_resync"), "MatchSave has automatic rejoin resync sender")
	_expect(source.contains("request_remote_resume_snapshot(0, capture_snapshot())"), "MatchSave resyncs rejoined peers from the live snapshot")
	_expect(source.contains("mark_rejoin_resync_complete"), "MatchSave marks rejoin resync complete after remote resume starts")


func _expect_hud_rejoin_surface() -> void:
	var source: String = _read_source("res://scripts/ui/hud.gd")
	_expect(source.contains("MultiplayerState.reconnect_state_changed.connect"), "HUD listens for reconnect state changes")
	_expect(source.contains("_on_reconnect_state_changed"), "HUD handles reconnect state changes")
	_expect(source.contains("Simulation paused"), "HUD tells the player simulation paused after disconnect")
	_expect(source.contains("Reconnected; resync pending"), "HUD tells the player resync is pending after reconnect")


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
	print("[PASS] LAN rejoin resync probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
