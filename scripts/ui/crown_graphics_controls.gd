extends VBoxContainer
## Shared draft controls for the main menu and in-match settings.
## Only the parent's Apply action commits the draft to SettingsState.
signal changed

const Graphics = preload("res://scripts/ui/crown_graphics_policy.gd")
const Tokens = preload("res://scripts/ui/hud_theme.gd")
var _draft: Dictionary = {}
var _prefix: String = ""
var _preset: OptionButton
var _scale: OptionButton
var _shadow: OptionButton
var _aa: OptionButton
var _monitor: CheckButton


func configure(draft: Dictionary, prefix: String = "") -> void:
	_draft = draft
	_prefix = prefix


func _ready() -> void:
	name = _prefix + "GraphicsControls"
	add_theme_constant_override("separation", 6)
	_preset = _choice("Graphics preset", "GraphicsPreset", Graphics.PRESET_NAMES)
	_preset.set_item_disabled(Graphics.CUSTOM, true)
	var scale_names: Array[String] = []
	for percent: int in Graphics.SCALE_OPTIONS:
		scale_names.append("%d%%" % percent)
	_scale = _choice("3D resolution", "RenderScale", scale_names)
	_shadow = _choice("Shadows", "ShadowQuality", Graphics.SHADOW_OPTIONS)
	_aa = _choice("Antialiasing", "Antialiasing", Graphics.AA_OPTIONS)
	_monitor = CheckButton.new()
	_monitor.name = _prefix + "PerformanceMonitorToggle"
	_monitor.text = "Performance monitor (F10)"
	_monitor.toggled.connect(_choose_monitor)
	add_child(_monitor)
	var note := Label.new()
	note.text = "Only the 3D scene is scaled. UI and controls keep their resolution. Apply to save."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Tokens.style_body_label(note, true)
	note.add_theme_font_size_override("font_size", 13)
	add_child(note)
	_preset.item_selected.connect(_choose_preset)
	_scale.item_selected.connect(_choose_scale)
	_shadow.item_selected.connect(_choose_shadow)
	_aa.item_selected.connect(_choose_aa)
	refresh()


func _choice(title: String, node_name: String, options: Array[String]) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size.y = 36
	add_child(row)
	var label := Label.new()
	label.text = title
	Tokens.style_body_label(label)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button := OptionButton.new()
	button.name = _prefix + node_name
	for option: String in options:
		button.add_item(option)
	Tokens.style_command_button(button, Vector2(150, 36), true)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(button)
	return button


func refresh() -> void:
	if _preset == null:
		return
	var values: Dictionary = Graphics.normalized(_draft)
	_preset.select(Graphics.matching_preset(values))
	_scale.select(Graphics.SCALE_OPTIONS.find(int(values["render_scale_percent"])))
	_shadow.select(int(values["shadow_quality"]))
	_aa.select(int(values["antialiasing"]))
	_monitor.set_pressed_no_signal(bool(_draft.get("show_performance_monitor", false)))


func _choose_preset(index: int) -> void:
	var values: Dictionary = Graphics.preset(index)
	if values.is_empty():
		refresh()
		return
	_draft.merge(values, true)
	refresh()
	changed.emit()


func _choose_scale(index: int) -> void:
	if index < 0 or index >= Graphics.SCALE_OPTIONS.size():
		return
	_draft["render_scale_percent"] = Graphics.SCALE_OPTIONS[index]
	refresh()
	changed.emit()


func _choose_shadow(index: int) -> void:
	if index < 0 or index >= Graphics.SHADOW_OPTIONS.size():
		return
	_draft["shadow_quality"] = index
	refresh()
	changed.emit()


func _choose_aa(index: int) -> void:
	if index < 0 or index >= Graphics.AA_OPTIONS.size():
		return
	_draft["antialiasing"] = index
	refresh()
	changed.emit()


func _choose_monitor(enabled: bool) -> void:
	_draft["show_performance_monitor"] = enabled
	changed.emit()
