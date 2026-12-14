extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var theme: String = _read_source("res://scripts/ui/hud_theme.gd")
	var rail: String = _read_source("res://scripts/ui/hud_left_rail.gd")
	var hud: String = _read_source("res://scripts/ui/hud.gd")
	_expect(not theme.is_empty(), "HUD theme source opens")
	_expect(not rail.is_empty(), "HUD left rail source opens")
	_expect(not hud.is_empty(), "HUD orchestrator source opens")
	_expect(theme.contains("static func make_panel_style"), "HUDTheme owns explicit panel frame styling")
	_expect(theme.contains("border_width_left = border_width"), "HUD panel helper applies explicit frame borders")
	_expect(not theme.contains("func make_panel_style(bg_color: Color, border_color: Color, radius: int"),
		"HUD generic panel helper no longer accepts a radius")
	_expect(rail.contains("func _rail_pin_style"), "HUD keeps a separate rail-pin style for intentionally round quick actions")
	_expect(not hud.contains("corner_radius"), "HUD orchestrator has no corner-radius styling")
	_expect(rail.count("corner_radius") == 4, "HUD corner radii are limited to the intentional round rail-pin style")
	_expect_no_extra_hud_corner_radius()
	_finish()


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source


func _expect_no_extra_hud_corner_radius() -> void:
	var dir := DirAccess.open("res://scripts/ui")
	_expect(dir != null, "scripts/ui opens for HUD chrome inventory")
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if file_name.begins_with("hud_") and file_name.ends_with(".gd") and file_name != "hud_left_rail.gd":
			var source: String = _read_source("res://scripts/ui/%s" % file_name)
			_expect(not source.contains("corner_radius"), "%s keeps hard HUD frame corners" % file_name)
		file_name = dir.get_next()
	dir.list_dir_end()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] HUD design chrome probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
