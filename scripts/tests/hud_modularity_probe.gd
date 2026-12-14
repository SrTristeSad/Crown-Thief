extends SceneTree
## Static guard for the v0.3 HUD split target.

const HUD_LINE_BUDGET := 600
const REQUIRED_HELPERS: Array[String] = [
	"scripts/ui/hud_top_bar.gd",
	"scripts/ui/hud_left_rail.gd",
	"scripts/ui/hud_placement_banner.gd",
	"scripts/ui/hud_minimap_panel.gd",
	"scripts/ui/hud_selection_panel.gd",
	"scripts/ui/hud_build_panel.gd",
	"scripts/ui/hud_alerts.gd",
]

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var plan: String = _read_source("res://docs/plans/v0.3.md")
	var hud: String = _read_source("res://scripts/ui/hud.gd")
	_expect(plan.contains("Target: `hud.gd` under 600 lines"), "v0.3 plan documents the HUD line budget")
	_expect(_line_count(hud) <= HUD_LINE_BUDGET,
		"hud.gd stays under %d lines (got %d)" % [HUD_LINE_BUDGET, _line_count(hud)])
	for helper_path: String in REQUIRED_HELPERS:
		_expect(FileAccess.file_exists("res://%s" % helper_path), "HUD helper exists: %s" % helper_path)
		_expect(hud.contains(helper_path), "HUD orchestrator preloads `%s`" % helper_path)
	_expect(not hud.contains("func _style_command_button"),
		"HUD orchestrator delegates shared styling to hud_theme.gd")
	_finish()


func _line_count(source: String) -> int:
	if source.is_empty():
		return 0
	return source.split("\n", false).size()


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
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
	print("[PASS] HUD modularity probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
