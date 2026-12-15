extends Panel
## In-match settings overlay (display, audio, gameplay). Owns its own
## draft dictionary and pending-change counter — the HUD doesn't have
## to know about any of it. Always-processed so it remains usable
## while the match is paused.
##
## open() opens the overlay (refreshing the draft from current state).
## Emits opened / closed so the HUD can coordinate pause state and
## mutual exclusion with the tech/help overlays.

signal opened
signal closed

const SettingsScreenScript: GDScript = preload("res://scripts/scenes/settings_screen.gd")
const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
const GraphicsControls = preload("res://scripts/ui/crown_graphics_controls.gd")

var _draft: Dictionary = {}
var _pending_label: Label = null


func _ready() -> void:
	name = "HudSettingsPanel"
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -330
	offset_right = 330
	offset_top = -340
	offset_bottom = 340
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	HUDThemeScript.style_panel(self, true)
	_draft = SettingsState.to_dict().duplicate(true)
	_populate()


func open() -> void:
	_draft = SettingsState.to_dict().duplicate(true)
	_populate()
	visible = true
	opened.emit()


func close() -> void:
	visible = false
	closed.emit()


func _populate() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

	var scroll := ScrollContainer.new()
	scroll.name = "HudSettingsScroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24
	scroll.offset_right = -24
	scroll.offset_top = 18
	scroll.offset_bottom = -78
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)

	var hdr := Label.new()
	hdr.text = "SETTINGS"
	HUDThemeScript.style_title(hdr, 22)
	vb.add_child(hdr)

	var display_rule := Label.new()
	display_rule.text = "DISPLAY"
	HUDThemeScript.style_title(display_rule, 13)
	vb.add_child(display_rule)
	vb.add_child(_make_toggle("Fullscreen", "fullscreen", "HudFullscreenToggle"))
	vb.add_child(_make_toggle("Adaptive visuals", "adaptive_visuals", "HudAdaptiveVisualsToggle"))
	var graphics := GraphicsControls.new()
	graphics.configure(_draft, "Hud")
	graphics.changed.connect(_refresh_pending_label)
	vb.add_child(graphics)

	var audio_rule := Label.new()
	audio_rule.text = "AUDIO"
	HUDThemeScript.style_title(audio_rule, 13)
	vb.add_child(audio_rule)
	vb.add_child(_make_slider("Master", "master_volume", "HudMasterVolumeSlider", 0.0, 100.0, 1.0, true))
	vb.add_child(_make_slider("Music", "music_volume", "HudMusicVolumeSlider", 0.0, 100.0, 1.0, true))
	vb.add_child(_make_slider("Battle SFX", "sfx_volume", "HudSfxVolumeSlider", 0.0, 100.0, 1.0, true))

	var gameplay_rule := Label.new()
	gameplay_rule.text = "GAMEPLAY"
	HUDThemeScript.style_title(gameplay_rule, 13)
	vb.add_child(gameplay_rule)
	vb.add_child(_make_toggle("Edge scroll", "edge_scroll", "HudEdgeScrollToggle"))
	vb.add_child(_make_slider("Camera speed", "camera_speed", "HudCameraSpeedSlider",
		SettingsState.MIN_CAMERA_SPEED, SettingsState.MAX_CAMERA_SPEED, 0.05, false))

	_pending_label = Label.new()
	_pending_label.name = "HudSettingsPendingLabel"
	_pending_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pending_label.add_theme_font_size_override("font_size", 11)
	_pending_label.anchor_right = 1.0
	_pending_label.anchor_top = 1.0
	_pending_label.anchor_bottom = 1.0
	_pending_label.offset_top = -73
	_pending_label.offset_bottom = -48
	add_child(_pending_label)
	_refresh_pending_label()

	var actions := HBoxContainer.new()
	actions.anchor_left = 0.0
	actions.anchor_right = 1.0
	actions.anchor_top = 1.0
	actions.anchor_bottom = 1.0
	actions.offset_left = 24
	actions.offset_right = -24
	actions.offset_top = -46
	actions.offset_bottom = -10
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)

	var defaults := Button.new()
	defaults.text = "Defaults"
	HUDThemeScript.style_command_button(defaults, Vector2(120, 34), true)
	defaults.pressed.connect(_restore_defaults)
	actions.add_child(defaults)

	var close_btn := Button.new()
	close_btn.text = "Close"
	HUDThemeScript.style_command_button(close_btn, Vector2(120, 34), true)
	close_btn.pressed.connect(close)
	actions.add_child(close_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)

	var apply := Button.new()
	apply.text = "Apply"
	HUDThemeScript.style_command_button(apply, Vector2(130, 34), true)
	apply.pressed.connect(_apply)
	actions.add_child(apply)


func _make_toggle(label: String, key: String, node_name: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, 30)

	var text := Label.new()
	text.text = label
	HUDThemeScript.style_body_label(text)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)

	var toggle := CheckButton.new()
	SettingsScreenScript._style_toggle(toggle)
	toggle.name = node_name
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.button_pressed = bool(_draft.get(key, false))
	toggle.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	toggle.toggled.connect(func(value: bool) -> void:
		_draft[key] = value
		_refresh_pending_label()
	)
	row.add_child(toggle)
	return row


func _make_slider(label: String, key: String, node_name: String, min_value: float, max_value: float, step: float, percent: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, 30)

	var text := Label.new()
	text.text = label
	HUDThemeScript.style_body_label(text)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)

	var slider := HSlider.new()
	SettingsScreenScript._style_slider(slider)
	slider.name = node_name
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size = Vector2(180, 0)
	slider.value = _slider_value_from_draft(key, percent)
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(54, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", 12)
	value_label.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	value_label.text = _format_slider_value(slider.value, percent)
	row.add_child(value_label)

	slider.value_changed.connect(func(value: float) -> void:
		_draft[key] = value / 100.0 if percent else value
		value_label.text = _format_slider_value(value, percent)
		_refresh_pending_label()
	)
	return row


func _slider_value_from_draft(key: String, percent: bool) -> float:
	var value: float = float(_draft.get(key, 0.0))
	return value * 100.0 if percent else value


func _format_slider_value(value: float, percent: bool) -> String:
	if percent:
		return "%d%%" % int(round(value))
	return "%.2fx" % value


func _apply() -> void:
	SettingsState.apply_dict(_draft, true)
	SettingsState.save_settings()
	_draft = SettingsState.to_dict().duplicate(true)
	_refresh_pending_label()
	close()


func _restore_defaults() -> void:
	SettingsState.reset_defaults(true)
	SettingsState.save_settings()
	_draft = SettingsState.to_dict().duplicate(true)
	_populate()


func _refresh_pending_label() -> void:
	if _pending_label == null:
		return
	var count := _pending_count()
	_pending_label.add_theme_color_override("font_color",
		HUDThemeScript.GOLD if count > 0 else HUDThemeScript.TEXT_MUTED)
	if count == 0:
		_pending_label.text = "0 CHANGED"
	elif count == 1:
		_pending_label.text = "1 CHANGE"
	else:
		_pending_label.text = "%d CHANGES" % count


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
