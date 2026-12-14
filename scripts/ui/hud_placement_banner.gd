extends Panel
## Transient placement-mode banner.

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")

var _label: Label = null


func _ready() -> void:
	name = "PlacementBanner"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.0
	offset_left = -240
	offset_right = 240
	offset_top = 56
	offset_bottom = 96
	visible = false
	add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(
			HUDThemeScript.PANEL_BG_STRONG, HUDThemeScript.GOLD, 2
		)
	)

	_label = Label.new()
	_label.anchor_right = 1.0
	_label.anchor_bottom = 1.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", HUDThemeScript.GOLD)
	add_child(_label)


func show_building(display_name: String) -> void:
	if _label == null:
		return
	_label.text = "Placing %s - LMB to build, RMB / Esc to cancel" % display_name.to_upper()
	visible = true


func hide_banner() -> void:
	visible = false
