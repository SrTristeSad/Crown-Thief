extends VBoxContainer
## Always-visible left build rail. Decorative locked pins stay here;
## active structure pins emit build_requested back to the HUD.

signal build_requested(building_id: StringName)

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")


func _ready() -> void:
	name = "LeftRail"
	anchor_left = 0.0
	anchor_top = 0.0
	offset_left = 14
	offset_top = 96
	add_theme_constant_override("separation", 6)

	for entry in [
		["Keep", "⌂", &"", true],
		["Watchtower", "◇", &"tower", false],
		["Barracks", "◈", &"barracks", false],
		["Archery", "⌬", &"archery", false],
		["Stable", "☗", &"stable", false],
		["Mine", "❖", &"mine", false],
		["Farm", "☖", &"farm", false],
		["Wall", "⌸", &"", true],
		["Field aid", "✚", &"", true],
		["Banner post", "⌖", &"", true],
		["Tier III", "✦", &"", true],
	]:
		var label: String = String(entry[0])
		var glyph: String = String(entry[1])
		var bid: StringName = StringName(String(entry[2]))
		var locked: bool = bool(entry[3])
		add_child(_make_rail_button(label, glyph, bid, locked))

	var hint := Label.new()
	hint.text = "B · BUILD\nT · TRAIN"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)


func _make_rail_button(name_str: String, glyph: String, bid: StringName, locked: bool) -> Control:
	var btn := Button.new()
	btn.text = glyph
	if locked:
		btn.tooltip_text = "%s locked" % name_str
	else:
		var bdata: Dictionary = FactionDB.building(bid)
		if not bdata.is_empty():
			btn.tooltip_text = "%s — %dg" % [name_str, int(bdata.cost)]
		else:
			btn.tooltip_text = name_str
	btn.custom_minimum_size = Vector2(46, 46)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED if locked else HUDThemeScript.GOLD)
	btn.add_theme_color_override("font_hover_color", HUDThemeScript.TEXT)
	btn.add_theme_color_override("font_disabled_color", HUDThemeScript.TEXT_MUTED)
	btn.add_theme_stylebox_override("normal", _rail_pin_style(locked, false))
	btn.add_theme_stylebox_override("hover", _rail_pin_style(locked, true))
	btn.add_theme_stylebox_override("pressed", _rail_pin_style(locked, true))
	btn.add_theme_stylebox_override("disabled", _rail_pin_style(locked, false))
	btn.disabled = locked
	if not locked and bid != &"":
		btn.pressed.connect(func() -> void:
			build_requested.emit(bid)
		)
	return btn


func _rail_pin_style(locked: bool, hover: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.039, 0.031, 0.020, 0.85) if locked else Color(0.165, 0.137, 0.106, 0.92)
	sb.border_color = HUDThemeScript.BORDER if locked else (
		HUDThemeScript.GOLD if hover else HUDThemeScript.BRASS_DIM
	)
	var w: int = 2 if hover else 1
	sb.border_width_left = w
	sb.border_width_right = w
	sb.border_width_top = w
	sb.border_width_bottom = w
	sb.corner_radius_top_left = 23
	sb.corner_radius_top_right = 23
	sb.corner_radius_bottom_left = 23
	sb.corner_radius_bottom_right = 23
	return sb
