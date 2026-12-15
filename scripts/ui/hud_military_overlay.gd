extends Panel
## Stable local-only military management controls.
const ThemeTokens = preload("res://scripts/ui/hud_theme.gd")
const Report = preload("res://scripts/ui/crown_military_report.gd")
const Formation = preload("res://scripts/input/crown_player_formation.gd")
const REFRESH_INTERVAL := 0.5
var _timer: float = 0.0
var _summary: Label = null
var _category_buttons: Dictionary = {}
var _recall_buttons: Dictionary = {}
var _assign_buttons: Dictionary = {}
var _formation_buttons: Dictionary = {}
var _formation_note: Label = null
var _indicators: CheckButton = null


func _ready() -> void:
	name = "MilitaryPanel"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -330
	offset_right = 330
	offset_top = -290
	offset_bottom = 290
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	ThemeTokens.style_panel(self, true)
	hide()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 18
	box.offset_right = -18
	box.offset_top = 14
	box.offset_bottom = -14
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title: Label = _label("ARMY MANAGEMENT", 20)
	ThemeTokens.style_title(title, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn: Button = _button("Close", Vector2(84, 34))
	close_btn.pressed.connect(close)
	header.add_child(close_btn)
	_summary = _label("", 15)
	box.add_child(_summary)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	scroll.add_child(content)
	content.add_child(_heading("SELECT BY CATEGORY"))
	var categories := GridContainer.new()
	categories.columns = 2
	categories.add_theme_constant_override("h_separation", 6)
	categories.add_theme_constant_override("v_separation", 5)
	content.add_child(categories)
	for i: int in range(Report.CATEGORIES.size()):
		var category: StringName = Report.CATEGORIES[i]
		var btn: Button = _button(Report.LABELS[i], Vector2(0, 37))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_select_category.bind(category))
		categories.add_child(btn)
		_category_buttons[category] = btn
	content.add_child(_heading("CONTROL GROUPS  1 - 9"))
	content.add_child(_label("Assign the current selection; recall a saved group to command it.", 13, true))
	var groups := GridContainer.new()
	groups.columns = 3
	groups.add_theme_constant_override("h_separation", 6)
	groups.add_theme_constant_override("v_separation", 6)
	content.add_child(groups)
	for i: int in range(1, 10):
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		groups.add_child(row)
		var recall: Button = _button("", Vector2(0, 34))
		recall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		recall.pressed.connect(_recall_group.bind(i))
		row.add_child(recall)
		_recall_buttons[i] = recall
		var assign: Button = _button("Set", Vector2(56, 34))
		assign.pressed.connect(_assign_group.bind(i))
		row.add_child(assign)
		_assign_buttons[i] = assign
	content.add_child(_heading("MOVEMENT FORMATION"))
	var modes := HBoxContainer.new()
	content.add_child(modes)
	for mode: StringName in Formation.MODES:
		var btn: Button = _button(String(mode).capitalize(), Vector2(0, 36))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.toggle_mode = true
		btn.pressed.connect(_set_formation.bind(mode))
		modes.add_child(btn)
		_formation_buttons[mode] = btn
	_formation_note = _label("", 13, true)
	_formation_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_formation_note)
	_indicators = CheckButton.new()
	_indicators.text = "Show selected orders and rally points"
	_indicators.toggled.connect(_set_indicators)
	content.add_child(_indicators)
	var legend: Label = _label("Blue: move | Orange: attack-move | Red: attack | Green: gather | Cyan: repair | Gold: build | Purple: rally", 12, true)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(legend)
	refresh_now()


func _button(value: String, minimum: Vector2) -> Button:
	var btn := Button.new()
	btn.text = value
	ThemeTokens.style_command_button(btn, minimum, true)
	return btn


func _label(value: String, font_size: int, muted: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	ThemeTokens.style_body_label(label, muted)
	return label


func _heading(value: String) -> Label:
	var label: Label = _label(value, 14)
	ThemeTokens.style_title(label, 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_INTERVAL
		refresh_now()


func open() -> void:
	refresh_now()
	show()


func close() -> void:
	hide()


func refresh_now() -> void:
	if _summary == null:
		return
	var player := GameState.get_player(GameState.human_team) as Player
	var selected: Array[Unit] = Report.selected_local()
	_summary.text = "%d combat units   |   %d selected" % [Report.roster(player, &"all").size(), selected.size()]
	for i: int in range(Report.CATEGORIES.size()):
		var category: StringName = Report.CATEGORIES[i]
		var count: int = Report.roster(player, category).size()
		var btn: Button = _category_buttons[category]
		btn.text = "%s  (%d)" % [Report.LABELS[i], count]
		btn.disabled = count == 0
	for i: int in range(1, 10):
		var count: int = Selection.live_group_units(i).size()
		var recall: Button = _recall_buttons[i]
		recall.text = "%d  [%d]" % [i, count]
		recall.disabled = count == 0
		var assign: Button = _assign_buttons[i]
		assign.disabled = selected.is_empty()
	for mode: StringName in Formation.MODES:
		var btn: Button = _formation_buttons[mode]
		btn.set_pressed_no_signal(Selection.command_formation == mode)
	_indicators.set_pressed_no_signal(Selection.show_order_indicators)
	_formation_note.text = "Mode: %s. Applied to right-click move and attack-move destinations (up to 64 units). If the layout does not fit, normal movement is used." % String(Selection.command_formation).capitalize()


func _select_category(category: StringName) -> void:
	var player := GameState.get_player(GameState.human_team) as Player
	var units: Array[Unit] = Report.roster(player, category)
	if not units.is_empty():
		Selection.select_units(units)
		close()


func _assign_group(index: int) -> void:
	if not Report.selected_local().is_empty():
		Selection.assign_group(index)
	refresh_now()


func _recall_group(index: int) -> void:
	if not Selection.live_group_units(index).is_empty():
		Selection.recall_group(index, false)
		close()


func _set_formation(mode: StringName) -> void:
	if Formation.valid_mode(mode):
		Selection.command_formation = mode
	refresh_now()


func _set_indicators(enabled: bool) -> void:
	Selection.show_order_indicators = enabled
