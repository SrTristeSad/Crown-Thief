extends Panel
## Small optional non-modal diagnostic overlay. Hidden by default.
const Report = preload("res://scripts/ui/crown_performance_report.gd")
const ThemeTokens = preload("res://scripts/ui/hud_theme.gd")
var _sampler = Report.new()
var _timer: float = 0.0
var _last: Dictionary = {}
var _body: Label
var _copy: Button


func _ready() -> void:
	name = "PerformanceMonitor"
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -440
	offset_right = -ThemeTokens.EDGE_GAP
	offset_top = 226
	offset_bottom = 570
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	ThemeTokens.style_panel(self, true)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_right = -12
	box.offset_top = 8
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_body = Label.new()
	_body.name = "PerformanceMetrics"
	ThemeTokens.style_body_label(_body)
	_body.add_theme_font_size_override("font_size", 12)
	_body.add_theme_constant_override("line_spacing", 2)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_body)
	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(footer)
	var note := Label.new()
	note.text = "F10 to hide"
	ThemeTokens.style_body_label(note, true)
	note.add_theme_font_size_override("font_size", 11)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(note)
	_copy = Button.new()
	_copy.name = "CopyPerformanceReport"
	_copy.text = "Copy report"
	_copy.tooltip_text = "Copy the displayed metrics to the clipboard (no automatic upload)."
	ThemeTokens.style_command_button(_copy, Vector2(100, 28), true)
	_copy.pressed.connect(_copy_report)
	footer.add_child(_copy)
	SettingsState.settings_changed.connect(_on_settings_changed)
	GameState.match_started.connect(_on_match_started)
	GameState.match_ended.connect(_on_match_ended)
	hide()
	set_process(false)
	_sync_visibility()


func _on_settings_changed(_snapshot: Dictionary) -> void:
	_sync_visibility()


func _on_match_started() -> void:
	_sampler.reset()
	_last.clear()
	_sync_visibility()


func _on_match_ended(_winner: int) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	var wanted: bool = SettingsState.show_performance_monitor and GameState.match_active
	if wanted == visible:
		set_process(wanted)
		return
	visible = wanted
	set_process(wanted)
	_sampler.reset()
	_last.clear()
	_timer = 0.0
	if wanted:
		refresh_now()


func _process(delta: float) -> void:
	if not GameState.match_active:
		_sync_visibility()
		return
	_timer -= delta
	if _timer <= 0.0:
		refresh_now()


func refresh_now() -> void:
	if not visible:
		return
	_timer = Report.SAMPLE_SECONDS
	_last = _sampler.capture(get_viewport(), GameState.get_player(GameState.human_team) as Player, get_tree().paused)
	_body.text = "\n".join(Report.lines(_last))


func report_text() -> String:
	return Report.report_text(_last) if not _last.is_empty() else ""


func _copy_report() -> void:
	if _last.is_empty() or DisplayServer.get_name().to_lower() == "headless":
		return
	DisplayServer.clipboard_set(report_text())
