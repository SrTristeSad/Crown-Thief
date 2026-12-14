extends SceneTree
## ai_difficulty_wiring_probe — guards the skirmish UI → MapSession →
## game_setup → AIController difficulty path (BFME TODO P0-1).
##
## The Easy/Normal/Hard profiles existed in ai_controller.gd but were
## unreachable: game_setup never set `difficulty_level`, so every match ran
## Normal. This probe pins the full wiring so it cannot silently regress.

const PRESET_TEST_PATH := "user://ai_difficulty_wiring_probe_preset.cfg"

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_map_session_contract()
	_check_ai_controller_contract()
	_check_game_setup_wiring()
	await _check_skirmish_preset_round_trip()
	_finish()


func _check_map_session_contract() -> void:
	var SessionScript: GDScript = load("res://scripts/globals/map_session.gd")
	_expect(SessionScript != null, "MapSession script loads")
	if SessionScript == null:
		return
	_expect(SessionScript.normalize_ai_difficulty(&"hard") == &"hard", "normalize keeps hard")
	_expect(SessionScript.normalize_ai_difficulty("Easy") == &"easy", "normalize lowercases Easy")
	_expect(SessionScript.normalize_ai_difficulty("nonsense") == &"normal", "normalize falls back to normal")
	var session: Node = SessionScript.new()
	_expect(StringName(session.get("selected_ai_difficulty")) == &"normal", "MapSession defaults to normal")
	session.call("select_ai_difficulty", &"hard")
	_expect(StringName(session.get("selected_ai_difficulty")) == &"hard", "select_ai_difficulty stores hard")
	session.call("select_ai_difficulty", &"bogus")
	_expect(StringName(session.get("selected_ai_difficulty")) == &"normal", "select_ai_difficulty normalizes bogus input")
	session.call("select_ai_difficulty", &"easy")
	session.call("clear")
	_expect(StringName(session.get("selected_ai_difficulty")) == &"normal", "clear() resets difficulty to normal")
	session.free()


func _check_ai_controller_contract() -> void:
	var AIScript: GDScript = load("res://scripts/ai/ai_controller.gd")
	_expect(AIScript != null, "AIController script loads")
	if AIScript == null:
		return
	for id in [&"easy", &"normal", &"hard"]:
		var label: String = AIScript.difficulty_label_from_id(id)
		_expect(AIScript.difficulty_id_from_label(label) == id, "label/id round-trips %s" % id)
	var easy: Dictionary = AIScript.difficulty_profile(&"easy")
	var hard: Dictionary = AIScript.difficulty_profile(&"hard")
	_expect(easy.hash() != hard.hash(), "easy and hard profiles differ")
	var ai: Node = AIScript.new()
	ai.set("difficulty_level", AIScript.difficulty_label_from_id(&"hard"))
	_expect(StringName(ai.call("_difficulty_id")) == &"hard", "AI instance resolves Hard label to hard profile id")
	ai.free()


func _check_game_setup_wiring() -> void:
	var source: String = _read_source("res://scripts/scenes/game_setup.gd")
	_expect(source != "", "game_setup source opens")
	_expect(source.contains("ai.difficulty_level"), "game_setup assigns ai.difficulty_level")
	_expect(source.contains("MapSession.selected_ai_difficulty"), "game_setup reads MapSession.selected_ai_difficulty")
	var setup_source: String = _read_source("res://scripts/scenes/skirmish_setup.gd")
	_expect(setup_source.contains("MapSession.select_ai_difficulty"), "skirmish setup pushes difficulty into MapSession on muster")
	_expect(setup_source.contains("DifficultyValueLabel"), "skirmish setup renders a named difficulty value label")
	_expect(setup_source.contains("DifficultyPrevButton") and setup_source.contains("DifficultyNextButton"), "skirmish setup renders difficulty cycle buttons")


func _check_skirmish_preset_round_trip() -> void:
	var ScreenScript: GDScript = load("res://scripts/scenes/skirmish_setup.gd")
	_expect(ScreenScript != null, "Skirmish setup script loads")
	if ScreenScript == null:
		return
	var screen: Control = ScreenScript.new()
	root.add_child(screen)
	await process_frame
	screen.set("_ai_difficulty", &"hard")
	var saved: Dictionary = screen.call("_save_preset_to_path", PRESET_TEST_PATH)
	_expect(bool(saved.get("ok", false)), "preset saves with difficulty")
	screen.set("_ai_difficulty", &"normal")
	var loaded: Dictionary = screen.call("_load_preset_from_path", PRESET_TEST_PATH)
	_expect(bool(loaded.get("ok", false)), "preset loads back")
	_expect(StringName(screen.get("_ai_difficulty")) == &"hard", "preset round-trips ai_difficulty=hard")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PRESET_TEST_PATH))
	root.remove_child(screen)
	screen.queue_free()


func _read_source(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text: String = f.get_as_text()
	f.close()
	return text


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
	else:
		_failures.append(label)
		printerr("FAIL: %s" % label)


func _finish() -> void:
	if _failures.is_empty():
		print("ai_difficulty_wiring_probe: ALL PASS")
		quit(0)
	else:
		printerr("ai_difficulty_wiring_probe: %d failure(s)" % _failures.size())
		quit(1)
