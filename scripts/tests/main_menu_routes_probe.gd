extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var source_file: FileAccess = FileAccess.open("res://scripts/scenes/main_menu.gd", FileAccess.READ)
	_expect(source_file != null, "Main menu source opens")
	if source_file != null:
		var source: String = source_file.get_as_text()
		source_file.close()
		_expect(not source.contains("Coming " + "soon"), "Main menu source does not keep coming-soon copy")
		_expect(source.contains("res://scenes/faction_select.tscn"), "Campaign routes into faction selection")
		_expect(source.contains("res://scenes/skirmish_setup.tscn"), "Skirmish routes into setup")
		_expect(source.contains("res://scenes/map_editor.tscn"), "Map Editor routes into editor")
		_expect(source.contains("res://scenes/settings_screen.tscn"), "Settings routes into settings screen")
		_expect(source.contains("res://scenes/banners_screen.tscn"), "Banners routes into banners screen")
		_expect(source.contains("res://scenes/codex_screen.tscn"), "Codex routes into codex screen")
		_expect(source.contains("_add_slab(primary, \"⛨\", \"CAMPAIGN\", _on_campaign, false)"), "Campaign slab is enabled")
		_expect(source.contains("_add_slab(primary, \"⚔\", \"SKIRMISH\", _on_skirmish, false)"), "Skirmish slab is enabled")
		_expect(source.contains("_add_slab(primary, \"▤\", \"MAP EDITOR\", _on_editor, false)"), "Map Editor slab is enabled")

	_finish()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] main menu routes probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
