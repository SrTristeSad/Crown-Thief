extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_ready_contract()
	_expect_command_sync_contract()
	_finish()


func _expect_ready_contract() -> void:
	var StateScript: GDScript = load("res://scripts/globals/multiplayer_state.gd")
	_expect(StateScript != null, "MultiplayerState script loads")
	if StateScript == null:
		return
	var state: Node = StateScript.new()
	_expect(state.has_method("set_local_ready"), "MultiplayerState exposes set_local_ready")
	_expect(state.has_method("set_remote_ready"), "MultiplayerState exposes set_remote_ready")
	_expect(state.has_method("both_players_ready"), "MultiplayerState exposes both_players_ready")
	_expect(state.has_method("start_allowed"), "MultiplayerState exposes start_allowed")
	_expect(state.has_method("ready_summary"), "MultiplayerState exposes ready_summary")
	_expect(state.has_method("match_config_digest"), "MultiplayerState exposes match_config_digest")

	state.call("configure_lan_host", 24580, &"dardanor", &"mirgath", "res://maps/forest_crossing.json", 42)
	_expect(not bool(state.call("both_players_ready")), "LAN lobby does not start ready")
	_expect(not bool(state.call("start_allowed")), "LAN lobby requires both players ready")
	state.call("set_local_ready", true)
	_expect(not bool(state.call("both_players_ready")), "one ready player is not enough")
	state.call("set_remote_ready", true)
	_expect(bool(state.call("both_players_ready")), "both ready players satisfy ready gate")
	_expect(bool(state.call("start_allowed")), "ready LAN lobby can start")
	var summary: Dictionary = state.call("ready_summary")
	_expect(bool(summary.get("local_ready", false)), "ready summary includes local ready flag")
	_expect(bool(summary.get("remote_ready", false)), "ready summary includes remote ready flag")
	_expect(String(summary.get("config_digest", "")) != "", "ready summary includes deterministic config digest")

	var host_state: Node = StateScript.new()
	host_state.call("configure_lan_host", 24580, &"dardanor", &"mirgath", "res://maps/forest_crossing.json", 42)
	var join_state: Node = StateScript.new()
	join_state.call("configure_lan_join", "127.0.0.1", 24580, &"mirgath", &"dardanor", "res://maps/forest_crossing.json", 42)
	_expect(String(host_state.call("match_config_digest")) == String(join_state.call("match_config_digest")), "host and join compute the same role-neutral config digest")

	state.call("configure_offline", &"verdant", &"ashen", "res://maps/forest_crossing.json", 99)
	_expect(bool(state.call("start_allowed")), "offline setup can start without remote ready")


func _expect_command_sync_contract() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	_expect(BusScript != null, "CommandBus script loads")
	if BusScript == null:
		return
	var bus: Node = BusScript.new()
	get_tree().root.add_child(bus)
	_expect(bus.has_method("make_sync_heartbeat"), "CommandBus exposes make_sync_heartbeat")
	_expect(bus.has_method("validate_remote_heartbeat"), "CommandBus exposes validate_remote_heartbeat")
	_expect(bus.has_method("simulation_checksum"), "CommandBus exposes simulation_checksum")
	_expect(bus.has_method("sync_history"), "CommandBus exposes sync_history")
	_expect(bus.has_method("last_desync_report"), "CommandBus exposes last_desync_report")
	_expect(bus.has_method("reset_sync_state"), "CommandBus exposes reset_sync_state")

	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.HUMAN, &"mirgath", 500)
	GameState.start_match(12.345)
	var heartbeat: Dictionary = bus.call("make_sync_heartbeat")
	_expect(int(heartbeat.get("checksum", 0)) != 0, "sync heartbeat carries a non-zero checksum")
	_expect(int(heartbeat.get("local_team", 0)) == GameState.human_team, "sync heartbeat records local team")
	_expect(bool(bus.call("validate_remote_heartbeat", heartbeat).get("ok", false)), "identical heartbeat validates cleanly")
	var mismatch: Dictionary = heartbeat.duplicate(true)
	mismatch["checksum"] = int(heartbeat.get("checksum", 0)) + 1
	var report: Dictionary = bus.call("validate_remote_heartbeat", mismatch)
	_expect(not bool(report.get("ok", true)), "mismatched heartbeat reports desync")
	_expect(String(bus.call("last_desync_report").get("reason", "")) == "checksum mismatch", "last desync report records mismatch reason")
	_expect((bus.call("sync_history") as Array).size() >= 2, "sync history records heartbeat checks")
	bus.call("reset_sync_state")
	_expect((bus.call("sync_history") as Array).is_empty(), "reset_sync_state clears sync history")
	get_tree().root.remove_child(bus)
	bus.queue_free()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] multiplayer ready/desync probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
