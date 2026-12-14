extends VBoxContainer
## Right-edge alert ticker. Caps at MAX_ENTRIES; oldest entries are
## removed (remove_child before queue_free — see push_alert_cap_probe
## for the trap this avoids).

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
const MAX_ENTRIES := 3


func _ready() -> void:
	name = "AlertTicker"
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -300
	offset_right = -HUDThemeScript.EDGE_GAP
	offset_top = HUDThemeScript.EDGE_GAP + 70
	offset_bottom = HUDThemeScript.EDGE_GAP + 200
	add_theme_constant_override("separation", 4)


func push(when: String, kind: String, text: String, italic: bool = false) -> void:
	var color: Color = _color_for_kind(kind)
	var p := Panel.new()
	p.add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(HUDThemeScript.PANEL_BG_STRONG, HUDThemeScript.BORDER, 1)
	)
	p.custom_minimum_size = Vector2(280, 26)
	var hb := HBoxContainer.new()
	hb.anchor_right = 1.0
	hb.anchor_bottom = 1.0
	hb.offset_left = 8
	hb.offset_right = -8
	hb.offset_top = 4
	hb.offset_bottom = -4
	hb.add_theme_constant_override("separation", 8)
	p.add_child(hb)
	var when_label := Label.new()
	when_label.text = when
	when_label.add_theme_font_size_override("font_size", 10)
	when_label.add_theme_color_override("font_color", color)
	hb.add_child(when_label)
	var msg := Label.new()
	msg.text = text
	msg.add_theme_font_size_override("font_size", 11)
	msg.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	if italic:
		# No italic font set globally; lean on muted color to imply flavor.
		msg.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(msg)
	add_child(p)
	# Cap at MAX_ENTRIES — drop the oldest. queue_free is deferred, so
	# remove_child *first* so the count drops this frame; otherwise the
	# loop spins infinitely (see push_alert_cap_probe).
	while get_child_count() > MAX_ENTRIES:
		var old: Node = get_child(0)
		remove_child(old)
		old.queue_free()


func _color_for_kind(kind: String) -> Color:
	match kind:
		"combat":
			return HUDThemeScript.RED
		"econ":
			return HUDThemeScript.MOSS
		"tech":
			return HUDThemeScript.GOLD
		"lore":
			return HUDThemeScript.TEXT_MUTED
		_:
			return HUDThemeScript.TEXT_MUTED
