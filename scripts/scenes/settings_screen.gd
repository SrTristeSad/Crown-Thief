extends Control
## Settings screen backed by SettingsState.
##
## The screen keeps a draft copy while the user edits controls. Apply commits
## the draft to the runtime singleton and persists it to user://settings.cfg.

const COL_BG := Color("#0a0805")
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_INK := Color(0.078, 0.075, 0.060, 1.0)
const COL_OAK := Color(0.165, 0.137, 0.106, 0.94)
const COL_RED := Color(0.831, 0.388, 0.294, 1.0)

const TABS: Array[String] = ["Controls", "Display", "Audio", "Gameplay"]
const GraphicsControls = preload("res://scripts/ui/crown_graphics_controls.gd")

const KEYBINDINGS: Array = [
	["Selection", [
		["Select / box-select", "LMB / Drag"],
		["Add to selection", "Shift + LMB"],
		["Select same type", "Double-click LMB"],
		["Select all combat units", "Ctrl + A"],
	]],
	["Movement orders", [
		["Move", "RMB"],
		["Attack-move", "X + RMB"],
		["Stop", "S"],
		["Pause / cancel", "Esc"],
	]],
	["Camera", [
		["Pan", "WASD / Arrows"],
		["Drag pan", "Space + LMB drag"],
		["Yaw camera", "MMB drag / Alt + LMB drag"],
		["Zoom", "Mouse wheel / Pinch"],
		["Trackpad right-click fallback", "Ctrl + LMB"],
	]],
	["Build", [
		["Open tech tree", "T"],
		["Faction powers", "F1..F5"],
		["Open help", "? / H"],
		["In-match settings", "K"],
		["Performance monitor", "F10"],
	]],
	["Groups", [
		["Assign group 1-9", "Ctrl + 1..9"],
		["Recall group 1-9", "1..9"],
		["Add to group 1-9", "Shift + 1..9"],
	]],
]

var _active_tab: String = "Controls"
var _draft: Dictionary = {}
var _pending_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draft = SettingsState.to_dict().duplicate(true)
	_rebuild()


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_build_background()
	_build_header()
	_build_tabs()
	_build_body()
	_build_footer()
	_refresh_pending_label()


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


func _build_header() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 32
	hb.offset_bottom = 92
	add_child(hb)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)

	var kicker := Label.new()
	kicker.text = "SETTINGS"
	kicker.add_theme_font_size_override("font_size", 15)
	kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	left.add_child(kicker)

	var title := Label.new()
	title.text = "Council preferences"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", COL_BONE)
	left.add_child(title)

	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 12)
	hb.add_child(right)

	var profile := Label.new()
	profile.text = "PROFILE  LOCAL"
	profile.add_theme_font_size_override("font_size", 15)
	profile.add_theme_color_override("font_color", COL_BONE_DIM)
	right.add_child(profile)

	var back := Button.new()
	back.text = "Back"
	back.flat = true
	back.add_theme_color_override("font_color", COL_BONE_DIM)
	back.add_theme_color_override("font_hover_color", COL_BONE)
	back.pressed.connect(_on_back)
	right.add_child(back)


func _build_tabs() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 130
	hb.offset_bottom = 174
	hb.add_theme_constant_override("separation", 2)
	add_child(hb)

	for tab_name: String in TABS:
		hb.add_child(_make_tab(tab_name))

	var sep := Control.new()
	sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sep)

	_pending_label = Label.new()
	_pending_label.name = "PendingChangesLabel"
	_pending_label.add_theme_font_size_override("font_size", 14)
	_pending_label.add_theme_color_override("font_color", COL_BONE_DIM)
	hb.add_child(_pending_label)

	var rule := ColorRect.new()
	rule.color = COL_OAK_LINE
	rule.anchor_left = 0.0
	rule.anchor_right = 1.0
	rule.offset_left = 64
	rule.offset_right = -64
	rule.offset_top = 174
	rule.offset_bottom = 175
	add_child(rule)


func _make_tab(tab_name: String) -> Button:
	var btn := Button.new()
	btn.text = tab_name.to_upper()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	btn.custom_minimum_size = Vector2(0, 38)
	var active := tab_name == _active_tab
	btn.add_theme_color_override("font_color", COL_BONE if active else COL_BONE_DIM)
	btn.add_theme_color_override("font_hover_color", COL_BONE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = COL_BRASS if active else Color(0, 0, 0, 0)
	sb.border_width_bottom = 2
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.pressed.connect(_select_tab.bind(tab_name))
	return btn


func _select_tab(tab_name: String) -> void:
	_active_tab = tab_name
	_rebuild()


func _build_body() -> void:
	var grid := HBoxContainer.new()
	grid.name = "SettingsContent"
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 64
	grid.offset_right = -64
	grid.offset_top = 196
	grid.offset_bottom = -96
	grid.add_theme_constant_override("separation", 18)
	add_child(grid)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.4
	left.add_theme_constant_override("separation", 14)
	grid.add_child(left)
	var active: Panel = _build_active_panel()
	if _active_tab == "Controls":
		left.add_child(active)
	else:
		var active_scroll := ScrollContainer.new()
		active_scroll.name = "ActiveSettingsScroll"
		active_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		active_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		left.add_child(active_scroll)
		active.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		active_scroll.add_child(active)

	var right_scroll := ScrollContainer.new()
	right_scroll.name = "OtherSettingsScroll"
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_stretch_ratio = 1.0
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid.add_child(right_scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	right_scroll.add_child(right)
	_build_settings_stack(right, _active_tab)


func _build_active_panel() -> Panel:
	match _active_tab:
		"Display":
			return _build_display_panel(true)
		"Audio":
			return _build_audio_panel(true)
		"Gameplay":
			return _build_gameplay_panel(true)
		_:
			return _build_controls_panel()


func _build_settings_stack(parent: VBoxContainer, exclude_tab: String) -> void:
	if exclude_tab != "Display":
		parent.add_child(_build_display_panel(false))
	if exclude_tab != "Audio":
		parent.add_child(_build_audio_panel(false))
	if exclude_tab != "Gameplay":
		parent.add_child(_build_gameplay_panel(false))


func _build_controls_panel() -> Panel:
	var panel := _make_panel("Keybindings", "STANDARD LAYOUT")
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body: VBoxContainer = panel.get_node("Body")

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 14)
	scroll.add_child(inner)

	for entry in KEYBINDINGS:
		var group_name: String = String(entry[0])
		var rows: Array = entry[1]
		inner.add_child(_make_rule(group_name))
		for row in rows:
			inner.add_child(_make_keybind_row(String(row[0]), String(row[1])))
	return panel


func _build_display_panel(expanded: bool) -> Panel:
	var panel := _make_panel("Display", "WINDOW")
	if expanded:
		panel.custom_minimum_size = Vector2(0, 300)
	var body: VBoxContainer = panel.get_node("Body")
	body.add_child(_make_toggle_row("Fullscreen", "fullscreen", "FullscreenToggle"))
	body.add_child(_make_toggle_row("Adaptive visuals", "adaptive_visuals", "AdaptiveVisualsToggle"))
	var graphics := GraphicsControls.new()
	graphics.configure(_draft)
	graphics.changed.connect(_refresh_pending_label)
	body.add_child(graphics)
	_fit_settings_panel(panel)
	return panel


func _build_audio_panel(expanded: bool) -> Panel:
	var panel := _make_panel("Audio", "MIX")
	if expanded:
		panel.custom_minimum_size = Vector2(0, 300)
	var body: VBoxContainer = panel.get_node("Body")
	body.add_child(_make_slider_row("Master", "master_volume", "MasterVolumeSlider", 0.0, 100.0, 1.0, true))
	body.add_child(_make_slider_row("Music", "music_volume", "MusicVolumeSlider", 0.0, 100.0, 1.0, true))
	body.add_child(_make_slider_row("Battle SFX", "sfx_volume", "SfxVolumeSlider", 0.0, 100.0, 1.0, true))
	_fit_settings_panel(panel)
	return panel


func _build_gameplay_panel(expanded: bool) -> Panel:
	var panel := _make_panel("Gameplay", "CAMERA")
	if expanded:
		panel.custom_minimum_size = Vector2(0, 300)
	var body: VBoxContainer = panel.get_node("Body")
	body.add_child(_make_toggle_row("Edge scroll", "edge_scroll", "EdgeScrollToggle"))
	body.add_child(_make_slider_row("Camera speed", "camera_speed", "CameraSpeedSlider", SettingsState.MIN_CAMERA_SPEED, SettingsState.MAX_CAMERA_SPEED, 0.05, false))
	body.add_child(_make_value_row("Fog of war", "Standard"))
	body.add_child(_make_value_row("Command style", "Classic RTS"))
	_fit_settings_panel(panel)
	return panel


func _fit_settings_panel(panel: Panel) -> void:
	var body: VBoxContainer = panel.get_node("Body")
	panel.custom_minimum_size.y = maxf(panel.custom_minimum_size.y, body.get_combined_minimum_size().y + 44.0)
	# Recalculate if wrapped labels change height after the first layout.
	body.minimum_size_changed.connect(func() -> void:
		panel.custom_minimum_size.y = body.get_combined_minimum_size().y + 44.0
	)


func _make_toggle_row(label: String, key: String, node_name: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size = Vector2(0, 52)

	var text := Label.new()
	text.text = label
	text.add_theme_font_size_override("font_size", 18)
	text.add_theme_color_override("font_color", COL_BONE_2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)

	var toggle := CheckButton.new()
	toggle.name = node_name
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.button_pressed = bool(_draft.get(key, false))
	toggle.add_theme_color_override("font_color", COL_BONE)
	_style_toggle(toggle)
	toggle.toggled.connect(func(value: bool) -> void:
		_draft[key] = value
		_refresh_pending_label()
	)
	row.add_child(toggle)
	return _wrap_with_rule(row)


func _make_slider_row(label: String, key: String, node_name: String, min_value: float, max_value: float, step: float, percent: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size = Vector2(0, 52)

	var text := Label.new()
	text.text = label
	text.add_theme_font_size_override("font_size", 18)
	text.add_theme_color_override("font_color", COL_BONE_2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)

	var slider := HSlider.new()
	slider.name = node_name
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	_style_slider(slider)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = _slider_value_from_draft(key, percent)
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(72, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 16)
	value_label.add_theme_color_override("font_color", COL_BONE)
	value_label.text = _format_slider_value(slider.value, percent)
	row.add_child(value_label)

	slider.value_changed.connect(func(value: float) -> void:
		_draft[key] = value / 100.0 if percent else value
		value_label.text = _format_slider_value(value, percent)
		_refresh_pending_label()
	)
	return _wrap_with_rule(row)


func _make_value_row(label: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size = Vector2(0, 44)

	var text := Label.new()
	text.text = label
	text.add_theme_font_size_override("font_size", 18)
	text.add_theme_color_override("font_color", COL_BONE_2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)

	var value_label := Label.new()
	value_label.text = value
	value_label.add_theme_font_size_override("font_size", 18)
	value_label.add_theme_color_override("font_color", COL_BONE)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	return _wrap_with_rule(row)


func _slider_value_from_draft(key: String, percent: bool) -> float:
	var value: float = float(_draft.get(key, 0.0))
	return value * 100.0 if percent else value


func _format_slider_value(value: float, percent: bool) -> String:
	if percent:
		return "%d%%" % int(round(value))
	return "%.2fx" % value


func _wrap_with_rule(control: Control) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_child(control)
	var line := ColorRect.new()
	line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	return wrap


func _make_rule(label: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l1 := ColorRect.new()
	l1.color = COL_OAK_LINE
	l1.custom_minimum_size = Vector2(0, 1)
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l1)
	var lab := Label.new()
	lab.text = label.to_upper()
	lab.add_theme_font_size_override("font_size", 14)
	lab.add_theme_color_override("font_color", COL_BONE_DIM)
	row.add_child(lab)
	var l2 := ColorRect.new()
	l2.color = COL_OAK_LINE
	l2.custom_minimum_size = Vector2(0, 1)
	l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l2)
	return row


func _make_keybind_row(label: String, combo: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size = Vector2(0, 28)

	var text := Label.new()
	text.text = label
	text.add_theme_font_size_override("font_size", 18)
	text.add_theme_color_override("font_color", COL_BONE_2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)

	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	var parts := combo.split(" + ")
	for i in range(parts.size()):
		var part: String = parts[i]
		chips.add_child(_make_chip(part))
		if i < parts.size() - 1:
			var plus := Label.new()
			plus.text = "+"
			plus.add_theme_font_size_override("font_size", 15)
			plus.add_theme_color_override("font_color", COL_BONE_DIM)
			chips.add_child(plus)
	row.add_child(chips)
	return _wrap_with_rule(row)


func _make_chip(text: String) -> Control:
	var panel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_OAK
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", COL_BONE)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var width: float = max(28.0, float(text.length()) * 8.0 + 14.0)
	panel.custom_minimum_size = Vector2(width, 22)
	label.offset_left = -width * 0.5
	label.offset_right = width * 0.5
	label.offset_top = -10
	label.offset_bottom = 10
	panel.add_child(label)
	return panel


func _build_footer() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = -64
	hb.offset_bottom = -32
	add_child(hb)

	var note := Label.new()
	note.text = "SETTINGS APPLY IMMEDIATELY AFTER SAVE"
	note.add_theme_font_size_override("font_size", 15)
	note.add_theme_color_override("font_color", COL_BONE_DIM)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(note)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	hb.add_child(actions)

	var defaults := _make_button("Restore defaults", false)
	defaults.name = "RestoreDefaultsButton"
	defaults.pressed.connect(_on_restore_defaults)
	actions.add_child(defaults)

	var discard := _make_button("Discard", false)
	discard.pressed.connect(_on_discard)
	actions.add_child(discard)

	var apply := _make_button("Apply changes", true)
	apply.name = "ApplySettingsButton"
	apply.pressed.connect(_on_apply)
	actions.add_child(apply)


func _on_restore_defaults() -> void:
	SettingsState.reset_defaults(true)
	SettingsState.save_settings()
	_draft = SettingsState.to_dict().duplicate(true)
	_rebuild()


func _on_discard() -> void:
	_draft = SettingsState.to_dict().duplicate(true)
	_rebuild()


func _on_apply() -> void:
	SettingsState.apply_dict(_draft, true)
	var err: int = SettingsState.save_settings()
	_refresh_pending_label()
	if err != OK and _pending_label != null:
		_pending_label.text = "SAVE FAILED %d" % err
		_pending_label.add_theme_color_override("font_color", COL_RED)


func _on_back() -> void:
	SceneTransition.go("res://scenes/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_on_back()
			get_viewport().set_input_as_handled()


func _refresh_pending_label() -> void:
	if _pending_label == null:
		return
	var changed := _pending_count()
	_pending_label.add_theme_color_override("font_color", COL_BRASS if changed > 0 else COL_BONE_DIM)
	if changed == 0:
		_pending_label.text = "0 CHANGED"
	elif changed == 1:
		_pending_label.text = "1 CHANGE"
	else:
		_pending_label.text = "%d CHANGES" % changed


func _pending_count() -> int:
	var current: Dictionary = SettingsState.to_dict()
	var count := 0
	for key in SettingsState.DEFAULTS.keys():
		if _values_differ(_draft.get(key), current.get(key)):
			count += 1
	return count


func _values_differ(a: Variant, b: Variant) -> bool:
	var a_type := typeof(a)
	var b_type := typeof(b)
	if a_type == TYPE_FLOAT or a_type == TYPE_INT or b_type == TYPE_FLOAT or b_type == TYPE_INT:
		return not is_equal_approx(float(a), float(b))
	return a != b



static func _style_toggle(toggle: CheckButton) -> void:
	# Stock CheckButton art is desktop-tiny in the 2560 design space — swap
	# in generated 64x32 hard-corner switch icons and a generous hit area.
	toggle.add_theme_icon_override("checked", _toggle_icon(true))
	toggle.add_theme_icon_override("unchecked", _toggle_icon(false))
	toggle.custom_minimum_size = Vector2(76, 44)
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func _style_slider(slider: HSlider) -> void:
	# Thick track + large square grabber; brass fill marks the set portion.
	slider.custom_minimum_size = Vector2(260, 40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var track := StyleBoxFlat.new()
	track.bg_color = COL_INK
	track.border_color = COL_OAK_LINE
	track.border_width_left = 1
	track.border_width_right = 1
	track.border_width_top = 1
	track.border_width_bottom = 1
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	slider.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_BRASS_DIM
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	slider.add_theme_stylebox_override("grabber_area", fill)
	var fill_hl := StyleBoxFlat.new()
	fill_hl.bg_color = COL_BRASS
	fill_hl.content_margin_top = 6
	fill_hl.content_margin_bottom = 6
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hl)
	slider.add_theme_icon_override("grabber", _grabber_icon(false))
	slider.add_theme_icon_override("grabber_highlight", _grabber_icon(true))
	slider.add_theme_icon_override("grabber_disabled", _grabber_icon(false))


static func _toggle_icon(on: bool) -> ImageTexture:
	var w: int = 64
	var h: int = 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(COL_BRASS if on else COL_OAK_LINE)
	var track: Color = Color(COL_BRASS_DIM.r, COL_BRASS_DIM.g, COL_BRASS_DIM.b, 0.45) if on \
		else Color(COL_INK.r, COL_INK.g, COL_INK.b, 1.0)
	_fill_rect(img, 1, 1, w - 2, h - 2, track)
	var knob_x: int = (w - 27) if on else 4
	_fill_rect(img, knob_x, 4, 24, 24, Color(COL_INK.r, COL_INK.g, COL_INK.b, 1.0))
	_fill_rect(img, knob_x + 1, 5, 22, 22, COL_BONE if on else COL_BONE_DIM)
	return ImageTexture.create_from_image(img)


static func _grabber_icon(highlighted: bool) -> ImageTexture:
	var s: int = 24
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(COL_INK.r, COL_INK.g, COL_INK.b, 1.0))
	_fill_rect(img, 1, 1, s - 2, s - 2, COL_BRASS if highlighted else COL_BONE)
	return ImageTexture.create_from_image(img)


static func _fill_rect(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			img.set_pixel(xx, yy, color)


func _make_panel(title: String, kicker: String) -> Panel:
	var panel := Panel.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_INK
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	panel.add_theme_stylebox_override("panel", sb)

	var body := VBoxContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 28
	body.offset_right = -28
	body.offset_top = 22
	body.offset_bottom = -22
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	body.add_child(head)

	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", COL_BONE)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)

	var kicker_label := Label.new()
	kicker_label.text = kicker
	kicker_label.add_theme_font_size_override("font_size", 14)
	kicker_label.add_theme_color_override("font_color", COL_BONE_DIM)
	head.add_child(kicker_label)

	var sep := ColorRect.new()
	sep.color = COL_OAK_LINE
	sep.custom_minimum_size = Vector2(0, 1)
	body.add_child(sep)
	return panel


func _make_button(text: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 36)
	button.add_theme_font_size_override("font_size", 16)
	button.focus_mode = Control.FOCUS_NONE
	var bg: Color = Color(0.345, 0.267, 0.122, 1.0) if primary else Color(0.227, 0.188, 0.141, 1.0)
	var border: Color = COL_BRASS_DIM if primary else COL_OAK_LINE
	var font_color: Color = Color(0.965, 0.933, 0.804, 1.0) if primary else COL_BONE
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_stylebox_override("normal", _button_style(bg, border))
	button.add_theme_stylebox_override("hover", _button_style(bg.lerp(Color(1, 1, 1), 0.08), COL_BRASS))
	button.add_theme_stylebox_override("pressed", _button_style(bg.darkened(0.1), COL_BRASS))
	return button


func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb
