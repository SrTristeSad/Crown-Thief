extends Panel
## Full-screen "LAN desync detected" recovery overlay. Shown when a
## multiplayer checksum mismatch fires GameState.desync_detected.
##
## Self-contained: builds its UI, caches the latest report for the
## Copy Report button, and owns the Return-to-Menu cleanup. Emits
## report_copied and returning_to_menu so the HUD can push user-
## facing alerts via the alerts panel without poking at internals.
##
## show_report(report) pauses the tree and reveals the panel — the
## caller should hide other overlays first.

signal report_copied
signal returning_to_menu

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")

var _body: Label = null
var _report: Dictionary = {}


func _ready() -> void:
	name = "DesyncRecoveryPanel"
	anchor_right = 1.0
	anchor_bottom = 1.0
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(Color(0.078, 0.075, 0.060, 0.88), HUDThemeScript.RED, 2)
	)

	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_top = 0.5
	col.anchor_right = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = -360
	col.offset_right = 360
	col.offset_top = -220
	col.offset_bottom = 220
	col.add_theme_constant_override("separation", 14)
	add_child(col)

	var kicker := Label.new()
	kicker.text = "LAN DESYNC DETECTED"
	kicker.add_theme_font_size_override("font_size", 12)
	kicker.add_theme_color_override("font_color", HUDThemeScript.RED)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(kicker)

	var title := Label.new()
	title.text = "MATCH STATE DIVERGED"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_body = Label.new()
	_body.text = ""
	_body.add_theme_font_size_override("font_size", 15)
	_body.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(660, 168)
	col.add_child(_body)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	col.add_child(actions)

	var copy_btn := Button.new()
	copy_btn.name = "DesyncCopyReportButton"
	copy_btn.text = "Copy Report"
	HUDThemeScript.style_command_button(copy_btn, Vector2(160, 42), true)
	copy_btn.pressed.connect(_on_copy_pressed)
	actions.add_child(copy_btn)

	var menu_btn := Button.new()
	menu_btn.name = "DesyncReturnToMenuButton"
	menu_btn.text = "Return to Menu"
	HUDThemeScript.style_command_button(menu_btn, Vector2(180, 42), true)
	menu_btn.pressed.connect(_on_return_pressed)
	actions.add_child(menu_btn)


func show_report(report: Dictionary) -> void:
	_report = report.duplicate(true)
	if _body != null:
		_body.text = _format_report(report)
	get_tree().paused = true
	visible = true


func _format_report(report: Dictionary) -> String:
	return "Reason: %s\nLocal checksum: %d    Remote checksum: %d\nLocal tick: %d    Remote tick: %d\nLocal order: %d    Remote order: %d\nCommands: %d local / %d remote\nPending: %d local / %d remote" % [
		str(report.get("reason", "unknown")),
		int(report.get("local_checksum", 0)),
		int(report.get("remote_checksum", 0)),
		int(report.get("local_lockstep_tick", 0)),
		int(report.get("remote_lockstep_tick", 0)),
		int(report.get("local_order_checksum", 0)),
		int(report.get("remote_order_checksum", 0)),
		int(report.get("command_count", 0)),
		int(report.get("remote_command_count", 0)),
		int(report.get("pending_command_count", 0)),
		int(report.get("remote_pending_command_count", 0)),
	]


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(JSON.stringify(_report, "\t"))
	report_copied.emit()


func _on_return_pressed() -> void:
	get_tree().paused = false
	MultiplayerState.reset_session()
	GameState.reset_match()
	returning_to_menu.emit()
	SceneTransition.go("res://scenes/main_menu.tscn")
