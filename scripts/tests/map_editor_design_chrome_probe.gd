extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var source: String = _read_source("res://scripts/editor/map_editor_ui.gd")
	_expect(not source.is_empty(), "Map editor UI source opens")
	_expect(source.contains("COLOR_BORDER"), "Map editor UI owns explicit frame border color")
	_expect(source.contains("border_width_left = 2"), "Map editor panels use heavy iron-frame borders")
	_expect(not source.contains("corner_radius"), "Map editor panels keep hard 90-degree frame corners")
	_finish()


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
	print("[PASS] map editor design chrome probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
