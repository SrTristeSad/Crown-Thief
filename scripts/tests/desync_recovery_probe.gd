extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_command_bus_desync_lock()
	_expect_hud_recovery_surface()
	_finish()


func _expect_command_bus_desync_lock() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	_expect(BusScript != null, "CommandBus script loads")
	if BusScript == null:
		return
	var bus: Node = BusScript.new()
	get_tree().root.add_child(bus)
	_expect(bus.has_method("is_desync_locked"), "CommandBus exposes is_desync_locked")
	_expect(bus.has_method("clear_desync_lock"), "CommandBus exposes clear_desync_lock")
	_expect(not bool(bus.call("is_desync_locked")), "CommandBus starts without desync lock")

	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.HUMAN, &"mirgath", 500)
	GameState.start_match()
	var heartbeat: Dictionary = bus.call("make_sync_heartbeat")
	heartbeat["checksum"] = int(heartbeat.get("checksum", 0)) + 1
	var report: Dictionary = bus.call("validate_remote_heartbeat", heartbeat)
	_expect(not bool(report.get("ok", true)), "checksum mismatch reports desync")
	_expect(bool(bus.call("is_desync_locked")), "desync mismatch locks command bus")
	bus.call("clear_desync_lock")
	_expect(not bool(bus.call("is_desync_locked")), "clear_desync_lock releases command bus lock")

	get_tree().root.remove_child(bus)
	bus.queue_free()
	GameState.reset_match()


func _expect_hud_recovery_surface() -> void:
	var hud_source: String = _read_source("res://scripts/ui/hud.gd")
	var overlay_source: String = _read_source("res://scripts/ui/hud_desync_overlay.gd")
	_expect(not hud_source.is_empty(), "HUD source opens")
	_expect(not overlay_source.is_empty(), "desync overlay source opens")
	_expect(hud_source.contains("CommandBus.desync_detected.connect"), "HUD listens for desync_detected")
	_expect(hud_source.contains("HudDesyncOverlayScript"), "HUD instantiates the extracted desync overlay")
	_expect(hud_source.contains("_on_desync_detected"), "HUD exposes desync panel show path")
	_expect(hud_source.contains("show_report"), "HUD delegates desync report rendering to the overlay")
	_expect(overlay_source.contains("DesyncRecoveryPanel"), "desync overlay has the recovery panel name")
	_expect(overlay_source.contains("_on_return_pressed"), "desync overlay owns the return-to-menu action")
	_expect(overlay_source.contains("MultiplayerState.reset_session"), "desync overlay resets LAN session state")
	_expect(overlay_source.contains("LAN DESYNC DETECTED"), "desync overlay labels desync state clearly")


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
		get_tree().quit(1)
		return
	print("[PASS] desync recovery probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
