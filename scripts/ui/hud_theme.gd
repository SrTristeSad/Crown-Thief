extends RefCounted
class_name HUDTheme
## Shared HUD design tokens + Control style helpers.
##
## All functions are static — no instance state. Sub-panels and the HUD
## orchestrator call into this without keeping a reference. Colors mirror
## shared/styles.css (Banners of the Eight design tokens).

const EDGE_GAP := 10.0
const SIDE_DOCK_WIDTH := 260.0
const BOTTOM_HEIGHT := 196.0

const PANEL_BG := Color(0.165, 0.137, 0.106, 0.92)        # oak @92
const PANEL_BG_STRONG := Color(0.078, 0.075, 0.060, 0.96) # ink @96
const PANEL_BG_SOFT := Color(0.114, 0.106, 0.083, 0.88)   # oak-2 @88
const BORDER := Color(0.290, 0.239, 0.173, 1.0)           # oak-line
const BORDER_DARK := Color(0.039, 0.031, 0.020, 1.0)
const TEXT := Color(0.925, 0.894, 0.816, 1.0)             # bone
const TEXT_MUTED := Color(0.545, 0.506, 0.439, 1.0)       # bone-dim
const GOLD := Color(0.788, 0.627, 0.384, 1.0)             # brass
const BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)        # brass-dim
const RED := Color(0.831, 0.388, 0.294, 1.0)              # ember
const MOSS := Color(0.420, 0.541, 0.290, 1.0)             # moss
const BUTTON_BG := Color(0.165, 0.137, 0.106, 0.95)
const BUTTON_HOVER := Color(0.227, 0.188, 0.141, 0.98)
const BUTTON_PRESSED := Color(0.345, 0.267, 0.122, 1.0)
const BUTTON_DISABLED := Color(0.078, 0.075, 0.060, 0.74)


static func make_panel_style(bg_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	sb.shadow_color = Color(0, 0, 0, 0.38)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func make_button_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = make_panel_style(bg_color, border_color, 1)
	sb.shadow_size = 0
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


static func style_panel(panel: Panel, strong: bool = false) -> void:
	var bg: Color = PANEL_BG_STRONG if strong else PANEL_BG
	panel.add_theme_stylebox_override("panel", make_panel_style(bg, BORDER, 2))


static func style_command_button(btn: Button, min_size: Vector2 = Vector2(112, 44), compact: bool = false) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = true
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", 12 if compact else 14)
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", GOLD)
	btn.add_theme_color_override("font_pressed_color", GOLD)
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	btn.add_theme_stylebox_override("normal", make_button_style(BUTTON_BG, BORDER_DARK))
	btn.add_theme_stylebox_override("hover", make_button_style(BUTTON_HOVER, BORDER))
	btn.add_theme_stylebox_override("pressed", make_button_style(BUTTON_PRESSED, GOLD))
	btn.add_theme_stylebox_override("disabled", make_button_style(BUTTON_DISABLED, Color(0.16, 0.14, 0.11, 0.7)))


static func style_title(label: Label, font_size: int = 13) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func style_body_label(label: Label, muted: bool = false) -> void:
	label.add_theme_color_override("font_color", TEXT_MUTED if muted else TEXT)


static func hp_color(ratio: float) -> Color:
	if ratio > 0.6:
		return MOSS
	if ratio > 0.3:
		return GOLD
	return RED


static func style_stat_bar(bar: ProgressBar, fill_color: Color, height: float = 10.0) -> void:
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = PANEL_BG_STRONG
	bg.border_color = BORDER_DARK
	bg.border_width_left = 1
	bg.border_width_right = 1
	bg.border_width_top = 1
	bg.border_width_bottom = 1
	bar.add_theme_stylebox_override("background", bg)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_color
	bar.add_theme_stylebox_override("fill", fg)


static func archetype_glyph(arch: StringName) -> String:
	match arch:
		&"melee":
			return "⚔"
		&"ranged":
			return "➶"
		&"siege":
			return "◆"
		&"cavalry":
			return "♞"
		&"builder":
			return "⚒"
		&"hero":
			return "★"
		_:
			return "◆"
