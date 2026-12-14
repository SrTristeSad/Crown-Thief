extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	var source_file: FileAccess = FileAccess.open("res://scripts/scenes/skirmish_setup.gd", FileAccess.READ)
	_expect(source_file != null, "Skirmish setup source opens")
	if source_file != null:
		var source: String = source_file.get_as_text()
		source_file.close()
		_expect(source.contains("SKIRMISH_PRESET_PATH"), "Skirmish setup defines a persistent preset path")
		_expect(source.contains("_save_preset_to_path"), "Skirmish setup exposes a testable preset save helper")
		_expect(source.contains("_load_preset_from_path"), "Skirmish setup exposes a testable preset load helper")
		_expect(source.contains("SavePresetButton"), "Skirmish setup renders a named save preset button")
		_expect(source.contains("LoadPresetButton"), "Skirmish setup renders a named load preset button")
		_expect(not source.contains("Preset save/load " + "lands later"), "Skirmish setup does not expose deferred preset copy")
		_expect(not source.contains("preset.disabled = true"), "Skirmish setup preset controls are active")
		_expect(not source.contains("color.disabled = true"), "Skirmish setup does not expose disabled color customization chrome")

	var ScreenScript: GDScript = load("res://scripts/scenes/skirmish_setup.gd")
	_expect(ScreenScript != null, "Skirmish setup script loads")
	if ScreenScript != null:
		var screen: Control = ScreenScript.new()
		get_tree().root.add_child(screen)
		await get_tree().process_frame
		_expect(_exercise_preset_round_trip(screen), "Skirmish setup preset round-trips map, mode, seed, and renamed faction aliases")
		await _exercise_faction_popover(screen)
		await _exercise_lan_join_layout(screen)
		get_tree().root.remove_child(screen)
		screen.queue_free()

	_finish()


func _exercise_preset_round_trip(screen: Control) -> bool:
	var maps: Array = screen.get("_maps") as Array
	if maps.is_empty():
		return false
	var map_index: int = 1 if maps.size() > 1 else 0
	var map: Dictionary = maps[map_index] as Dictionary
	var expected_map_path: String = String(map.get("path", ""))
	if expected_map_path == "":
		return false

	screen.set("_selected_map_index", map_index)
	screen.set("_player_faction_id", &"verdant")
	screen.set("_foe_faction_id", &"ashen")
	screen.set("_seed", 0x12345)
	screen.set("_match_mode", &"lan_host")
	screen.set("_mp_address", "10.0.0.9")
	screen.set("_mp_port", MultiplayerState.MIN_PORT + 9)

	var preset_path := "user://skirmish_setup_preset_probe.cfg"
	var save_result: Dictionary = screen.call("_save_preset_to_path", preset_path) as Dictionary
	if not bool(save_result.get("ok", false)):
		return false

	var config := ConfigFile.new()
	if config.load(preset_path) != OK:
		return false
	if String(config.get_value("skirmish", "map_path", "")) != expected_map_path:
		return false
	if String(config.get_value("skirmish", "player_faction", "")) != "verdant":
		return false
	if String(config.get_value("skirmish", "foe_faction", "")) != "ashen":
		return false

	config.set_value("skirmish", "player_faction", "argent_dominion")
	config.set_value("skirmish", "foe_faction", "iron_horde")
	config.set_value("skirmish", "seed", 0xFEDCBA)
	config.set_value("skirmish", "match_mode", "lan_join")
	config.set_value("skirmish", "mp_address", "")
	config.set_value("skirmish", "mp_port", MultiplayerState.MAX_PORT + 999)
	if config.save(preset_path) != OK:
		return false

	screen.set("_player_faction_id", &"sahanar")
	screen.set("_foe_faction_id", &"granmar")
	screen.set("_seed", 0)
	screen.set("_match_mode", &"ai")
	screen.set("_mp_address", "192.0.2.1")
	screen.set("_mp_port", MultiplayerState.MIN_PORT)
	var load_result: Dictionary = screen.call("_load_preset_from_path", preset_path) as Dictionary
	if not bool(load_result.get("ok", false)):
		return false
	return (
		screen.get("_player_faction_id") == &"dardanor"
		and screen.get("_foe_faction_id") == &"mirgath"
		and screen.get("_seed") == (0xFEDCBA & 0xFFFFFFF)
		and screen.get("_match_mode") == &"lan_join"
		and String(screen.get("_mp_address")) == "127.0.0.1"
		and int(screen.get("_mp_port")) == MultiplayerState.MAX_PORT
		and String(screen.call("_selected_map_path")) == expected_map_path
	)


func _exercise_faction_popover(screen: Control) -> void:
	# The faction picker is a styled in-canvas popover, not a native popup.
	screen.call("_open_faction_popover", true, screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var popover: Control = screen.get("_faction_popover")
	_expect(popover != null and is_instance_valid(popover), "faction popover opens")
	if popover == null:
		return
	var rows: Array = []
	_collect_buttons(popover, rows)
	_expect(rows.size() == 8, "popover lists all eight banners (got %d)" % rows.size())
	var before: StringName = screen.get("_player_faction_id")
	# Pick a banner that is not the current selection.
	screen.call("_on_popover_faction_chosen", &"granmar" if before != &"granmar" else &"pirust", true)
	_expect(screen.get("_player_faction_id") != before, "popover pick changes the player faction")
	_expect(screen.get("_faction_popover") == null, "popover closes after a pick")


func _exercise_lan_join_layout(screen: Control) -> void:
	# LAN Join adds rows (scan, host list, join hint); the settings panel
	# must scroll internally rather than stretch past its column into the
	# footer (regression: 2026-06-11 screenshot).
	screen.call("_set_match_mode", screen.get("MATCH_MODE_LAN_JOIN"))
	await get_tree().process_frame
	await get_tree().process_frame
	var panel: Control = screen.find_child("MatchSettingsPanel", true, false)
	_expect(panel != null, "match settings panel is findable by name")
	if panel == null:
		return
	var bottom: float = panel.global_position.y + panel.size.y
	var limit: float = screen.size.y - 100.0
	_expect(bottom <= limit,
		"LAN Join settings stay inside the column (bottom %.0f <= %.0f)" % [bottom, limit])


func _collect_buttons(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is Button:
			out.append(child)
		_collect_buttons(child, out)


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] skirmish setup preset probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
