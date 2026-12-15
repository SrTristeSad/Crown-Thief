extends Control
## Top HUD objective/resource band. Owns layout and display refresh;
## emits intent signals back to the HUD orchestrator for gameplay actions.

signal tech_requested
signal economy_requested
signal military_requested
signal pause_requested
signal help_requested
signal faction_power_requested(power_id: StringName)

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
const HudFactionPowerBarScript: Script = preload("res://scripts/ui/hud_faction_power_bar.gd")

var _gold_label: Label = null
var _time_label: Label = null
var _faction_power_bar: HBoxContainer = null


func _ready() -> void:
	name = "TopBar"
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_objective_banner()
	_build_resource_band()
	refresh_gold()
	refresh_time()


func refresh_time() -> void:
	if _time_label == null or not GameState.match_active:
		return
	var t: float = GameState.match_time
	@warning_ignore("integer_division")
	var m := int(t) / 60
	var s := int(t) % 60
	_time_label.text = "%02d:%02d" % [m, s]


func refresh_gold() -> void:
	if _gold_label == null:
		return
	var p = GameState.get_player(GameState.human_team)
	var gold: int = p.gold if p != null else 0
	_gold_label.text = "%s" % _format_thousands(gold)


func refresh_faction_power() -> void:
	if _faction_power_bar != null:
		_faction_power_bar.call("_refresh")


func flash_gold(color: Color = HUDThemeScript.RED) -> void:
	if _gold_label == null:
		return
	var orig := _gold_label.get_theme_color("font_color")
	_gold_label.add_theme_color_override("font_color", color)
	var t := create_tween()
	t.tween_interval(0.4)
	t.tween_callback(func() -> void:
		_gold_label.add_theme_color_override("font_color", orig)
	)


func _build_objective_banner() -> void:
	var panel := Panel.new()
	panel.name = "ObjectiveBanner"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = 0
	panel.offset_bottom = 60
	panel.add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(
			HUDThemeScript.PANEL_BG_STRONG, HUDThemeScript.BRASS_DIM, 1
		)
	)
	add_child(panel)

	var vb := VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.offset_left = 28
	vb.offset_right = -28
	vb.offset_top = 6
	vb.offset_bottom = -6
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var kicker := Label.new()
	kicker.text = "OBJECTIVE · HOLD THE FIELD"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", HUDThemeScript.GOLD)
	vb.add_child(kicker)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)

	_time_label = Label.new()
	_time_label.text = "00:00"
	_time_label.add_theme_font_size_override("font_size", 13)
	_time_label.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	row.add_child(_time_label)

	row.add_child(_make_separator(Vector2(1, 14)))

	var map_label := Label.new()
	map_label.text = _resolve_map_display_name()
	map_label.add_theme_font_size_override("font_size", 18)
	map_label.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	row.add_child(map_label)

	row.add_child(_make_separator(Vector2(1, 14)))

	var foe_label := Label.new()
	foe_label.text = "FOE TIER II"
	foe_label.add_theme_font_size_override("font_size", 11)
	foe_label.add_theme_color_override("font_color", HUDThemeScript.RED)
	row.add_child(foe_label)

	var orders := HBoxContainer.new()
	orders.name = "OrdersRibbon"
	orders.anchor_left = 0.5
	orders.anchor_right = 0.5
	orders.offset_left = -260
	orders.offset_right = 260
	orders.offset_top = 64
	orders.offset_bottom = 84
	orders.alignment = BoxContainer.ALIGNMENT_CENTER
	orders.add_theme_constant_override("separation", 6)
	add_child(orders)

	for entry in [
		{"t": "Hold the line", "on": true},
		{"t": "Train your roster", "on": true},
		{"t": "Reach Tier II"},
		{"t": "Raze enemy keep", "primary": true},
	]:
		orders.add_child(_make_order_chip(entry))


func _build_resource_band() -> void:
	var bar := Panel.new()
	bar.name = "ResourceBand"
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.offset_left = -900
	bar.offset_right = -HUDThemeScript.EDGE_GAP
	bar.offset_top = HUDThemeScript.EDGE_GAP
	bar.offset_bottom = HUDThemeScript.EDGE_GAP + 52
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(
			HUDThemeScript.PANEL_BG_STRONG, HUDThemeScript.BORDER, 1
		)
	)
	add_child(bar)

	var hb := HBoxContainer.new()
	hb.anchor_right = 1.0
	hb.anchor_bottom = 1.0
	hb.offset_left = 12
	hb.offset_right = -8
	hb.offset_top = 6
	hb.offset_bottom = -6
	hb.add_theme_constant_override("separation", 10)
	bar.add_child(hb)

	var gold_col := VBoxContainer.new()
	gold_col.add_theme_constant_override("separation", 1)
	hb.add_child(gold_col)
	var gold_head := HBoxContainer.new()
	gold_head.add_theme_constant_override("separation", 6)
	gold_col.add_child(gold_head)
	var gold_glyph := Label.new()
	gold_glyph.text = "◆"
	gold_glyph.add_theme_color_override("font_color", HUDThemeScript.GOLD)
	gold_glyph.add_theme_font_size_override("font_size", 11)
	gold_head.add_child(gold_glyph)
	var gold_kicker := Label.new()
	gold_kicker.text = "GOLD"
	gold_kicker.add_theme_font_size_override("font_size", 9)
	gold_kicker.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	gold_head.add_child(gold_kicker)
	_gold_label = Label.new()
	_gold_label.text = "0"
	_gold_label.add_theme_font_size_override("font_size", 16)
	_gold_label.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	gold_col.add_child(_gold_label)

	var economy_button := _make_action_button("ECO", "Kingdom economy, workers and queues", Vector2(58, 30))
	economy_button.name = "EconomyButton"
	economy_button.pressed.connect(func() -> void: economy_requested.emit())
	hb.add_child(economy_button)
	var military_button := _make_action_button("ARMY", "Military categories, control groups and formations", Vector2(66, 30))
	military_button.name = "MilitaryButton"
	military_button.pressed.connect(func() -> void: military_requested.emit())
	hb.add_child(military_button)

	hb.add_child(_make_separator(Vector2(1, 36)))

	_faction_power_bar = HudFactionPowerBarScript.new()
	_faction_power_bar.name = "FactionPowerBar"
	_faction_power_bar.power_requested.connect(func(power_id: StringName) -> void:
		faction_power_requested.emit(power_id)
	)
	hb.add_child(_faction_power_bar)

	hb.add_child(_make_separator(Vector2(1, 36)))
	hb.add_child(_make_speed_box())
	hb.add_child(_make_separator(Vector2(1, 36)))
	var tech_btn := _make_action_button("TECH", "Show tech tree  [T]", Vector2(64, 30))
	tech_btn.pressed.connect(func() -> void: tech_requested.emit())
	hb.add_child(tech_btn)
	var pause_btn := _make_action_button("PAUSE", "Pause the match  [Esc]", Vector2(70, 30))
	pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	hb.add_child(pause_btn)
	var help_btn := _make_action_button("?", "Keybind reference  [?]", Vector2(34, 30))
	help_btn.pressed.connect(func() -> void: help_requested.emit())
	hb.add_child(help_btn)


func _make_action_button(text: String, tooltip: String, size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.tooltip_text = tooltip
	HUDThemeScript.style_command_button(btn, size, true)
	return btn


func _make_speed_box() -> HBoxContainer:
	var speed_box := HBoxContainer.new()
	speed_box.add_theme_constant_override("separation", 0)
	for speed in ["½", "1×", "2×", "4×"]:
		var pill := Panel.new()
		var active: bool = (speed == "1×")
		var border: Color = HUDThemeScript.BRASS_DIM if active else HUDThemeScript.BORDER
		pill.add_theme_stylebox_override(
			"panel", HUDThemeScript.make_panel_style(
				HUDThemeScript.BUTTON_PRESSED if active else HUDThemeScript.PANEL_BG_SOFT,
				border,
				1
			)
		)
		pill.custom_minimum_size = Vector2(28, 20)
		var lbl := Label.new()
		lbl.text = speed
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override(
			"font_color", HUDThemeScript.TEXT if active else HUDThemeScript.TEXT_MUTED
		)
		lbl.anchor_right = 1.0
		lbl.anchor_bottom = 1.0
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_child(lbl)
		speed_box.add_child(pill)
	return speed_box


func _make_order_chip(entry: Dictionary) -> Control:
	var primary: bool = bool(entry.get("primary", false))
	var on: bool = bool(entry.get("on", false))
	var p := Panel.new()
	var border: Color = HUDThemeScript.RED if primary else (
		HUDThemeScript.BRASS_DIM if on else HUDThemeScript.BORDER
	)
	p.add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(HUDThemeScript.PANEL_BG_STRONG, border, 1)
	)
	var l := Label.new()
	l.text = String(entry.get("t", ""))
	l.add_theme_font_size_override("font_size", 10)
	var fc: Color = HUDThemeScript.RED if primary else (
		HUDThemeScript.TEXT if on else HUDThemeScript.TEXT_MUTED
	)
	l.add_theme_color_override("font_color", fc)
	l.anchor_right = 1.0
	l.anchor_bottom = 1.0
	l.offset_left = 8
	l.offset_right = -8
	l.offset_top = 2
	l.offset_bottom = -2
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.custom_minimum_size = Vector2(120, 18)
	return p


func _make_separator(size: Vector2) -> Control:
	var sep := ColorRect.new()
	sep.color = HUDThemeScript.BORDER
	sep.custom_minimum_size = size
	return sep


func _resolve_map_display_name() -> String:
	if MapSession != null and MapSession.selected_map_path != "":
		var stem: String = MapSession.selected_map_path.get_file().get_basename()
		var parts: PackedStringArray = stem.replace("-", "_").split("_")
		var out := ""
		for w in parts:
			if w.is_empty():
				continue
			out += " " + w.substr(0, 1).to_upper() + w.substr(1)
		return out.strip_edges()
	return "Battlefield"


func _format_thousands(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	var i := 0
	for j in range(s.length() - 1, -1, -1):
		out = s[j] + out
		i += 1
		if i % 3 == 0 and j > 0:
			out = "," + out
	return ("-" + out) if n < 0 else out
