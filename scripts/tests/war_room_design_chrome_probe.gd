extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var source: String = _read_source("res://scripts/scenes/war_room.gd")
	_expect(not source.is_empty(), "War Room source opens")
	_expect(source.contains("func _pin_style"), "War Room keeps map-pin styling separate from panel chrome")
	_expect(source.count("corner_radius") == 4, "War Room corner radii are limited to clickable map pins")
	_expect(source.contains("card.add_theme_stylebox_override(\"panel\", sb)"), "War Room detail card owns explicit frame styling")
	_expect(source.contains("frame.add_theme_stylebox_override(\"panel\", sb)"), "War Room map frame owns explicit frame styling")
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
	print("[PASS] War Room design chrome probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
