extends Panel
## Bottom-left minimap wrapper.

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
const MinimapScript: Script = preload("res://scripts/ui/minimap.gd")

var _camera_rig: Node3D = null
var _minimap: Control = null


func _ready() -> void:
	name = "MinimapPanel"
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = HUDThemeScript.EDGE_GAP
	offset_right = HUDThemeScript.SIDE_DOCK_WIDTH - 50
	offset_top = -HUDThemeScript.BOTTOM_HEIGHT - HUDThemeScript.EDGE_GAP
	offset_bottom = -HUDThemeScript.EDGE_GAP
	HUDThemeScript.style_panel(self)

	_minimap = MinimapScript.new()
	_minimap.name = "Minimap"
	_minimap.anchor_right = 1.0
	_minimap.anchor_bottom = 1.0
	_minimap.offset_left = 8
	_minimap.offset_top = 8
	_minimap.offset_right = -8
	_minimap.offset_bottom = -8
	add_child(_minimap)
	_apply_camera()


func setup_camera(camera_rig: Node3D) -> void:
	_camera_rig = camera_rig
	_apply_camera()


func _apply_camera() -> void:
	if _camera_rig != null and _minimap != null and _minimap.has_method("setup"):
		_minimap.setup(_camera_rig)
