extends Panel
## Hotkeys / keybinds overlay. Always-processed (visible during pause).
## The HUD owns mutual-exclusion with tech/settings — this script just
## controls its own visibility via set_open(v).

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")

const KEYBIND_LINES: Array[String] = [
	"LMB / Drag  —  Select unit  /  box-select",
	"Shift + LMB  —  Add to selection",
	"Double-click LMB  —  Select visible friendly units of same type",
	"Ctrl + A  —  Select visible friendly combat units",
	"RMB  —  Move  /  attack  /  rally  /  repair (with builder)",
	"X + RMB  —  Attack-move",
	"S  —  Stop selected units",
	"Esc  —  Cancel placement, cast, or open menus / Pause",
	"Ctrl + 1..9  (Cmd on Mac)  —  Assign control group",
	"1..9  —  Recall group   |   Shift + 1..9 — additive",
	"F1..F5  —  Faction power track",
	"T  —  Tech tree  |  ? / H  —  This menu",
	"K  —  In-match settings while paused",
	"F10  —  Toggle performance monitor",
	"WASD / Arrows  —  Pan camera",
	"Space + LMB drag  —  Pan camera (Figma-style)",
	"MMB drag  /  Alt + LMB drag  —  Yaw camera",
	"Mouse wheel / Pinch  —  Zoom",
	"Ctrl + LMB  —  Trackpad right-click fallback",
]


func _ready() -> void:
	name = "HelpPanel"
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -340
	offset_right = 340
	offset_top = -260
	offset_bottom = 260
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	HUDThemeScript.style_panel(self, true)

	var vb := VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.offset_left = 24
	vb.offset_right = -24
	vb.offset_top = 18
	vb.offset_bottom = -54
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var hdr := Label.new()
	hdr.text = "KEYBINDS"
	HUDThemeScript.style_title(hdr, 22)
	vb.add_child(hdr)

	for s in KEYBIND_LINES:
		var line := Label.new()
		line.text = s
		HUDThemeScript.style_body_label(line)
		vb.add_child(line)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.anchor_left = 0.5
	close_btn.anchor_right = 0.5
	close_btn.anchor_top = 1.0
	close_btn.anchor_bottom = 1.0
	close_btn.offset_left = -70
	close_btn.offset_right = 70
	close_btn.offset_top = -42
	close_btn.offset_bottom = -10
	HUDThemeScript.style_command_button(close_btn, Vector2(140, 32))
	close_btn.pressed.connect(set_open.bind(false))
	add_child(close_btn)


func set_open(v: bool) -> void:
	visible = v
