extends Panel
## Full-screen "VICTORY / DEFEAT" overlay shown when GameState.match_ended
## fires. Kept around as a one-frame fallback in case the post-match
## scene change to results is interrupted (e.g. user quits mid-transition).
##
## show_outcome(winner_team, human_team) flips it visible and tints the
## label gold for a win, red for a loss.

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")

var _label: Label = null
var _button: Button = null


func _ready() -> void:
	name = "EndScreen"
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	visible = false
	add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), 0)
	)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	var vb := VBoxContainer.new()
	vb.anchor_left = 0.5
	vb.anchor_top = 0.5
	vb.anchor_right = 0.5
	vb.anchor_bottom = 0.5
	vb.offset_left = -180
	vb.offset_right = 180
	vb.offset_top = -90
	vb.offset_bottom = 90
	vb.add_theme_constant_override("separation", 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(vb)

	_label = Label.new()
	_label.text = ""
	_label.add_theme_font_size_override("font_size", 36)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_label)

	_button = Button.new()
	_button.text = "Return to Menu"
	HUDThemeScript.style_command_button(_button, Vector2(220, 46))
	_button.pressed.connect(func() -> void:
		SceneTransition.go("res://scenes/main_menu.tscn")
	)
	vb.add_child(_button)


func show_outcome(winner_team: int, human_team: int) -> void:
	visible = true
	if winner_team == human_team:
		_label.text = "VICTORY"
		_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
	else:
		_label.text = "DEFEAT"
		_label.add_theme_color_override("font_color", Color(1, 0.4, 0.4))
