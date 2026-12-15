extends RefCounted
## Local graphics policy. No simulation, camera projection, UI scale,
## fog visibility or renderer backend selection is changed by this class.

const SUN_GROUP := &"crown_world_sun"
const SCALE_OPTIONS: Array[int] = [50, 60, 70, 80, 90, 100]
const SHADOW_OPTIONS: Array[String] = ["Off", "Low", "Medium", "High"]
const AA_OPTIONS: Array[String] = ["Off", "FXAA", "MSAA 2x", "MSAA 4x"]
const PRESET_NAMES: Array[String] = ["Native", "Performance", "Balanced", "Quality", "Custom"]
const CUSTOM := 4
const PRESETS: Array[Dictionary] = [
	{"render_scale_percent": 100, "shadow_quality": 3, "antialiasing": 0},
	{"render_scale_percent": 60, "shadow_quality": 1, "antialiasing": 0},
	{"render_scale_percent": 80, "shadow_quality": 2, "antialiasing": 1},
	{"render_scale_percent": 100, "shadow_quality": 3, "antialiasing": 3},
]


static func _number(value: Variant, fallback: int, minimum: int, maximum: int) -> int:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return fallback
	var number: float = float(value)
	if not is_finite(number):
		return fallback
	return roundi(clampf(number, float(minimum), float(maximum)))


static func normalized(data: Dictionary) -> Dictionary:
	var scale: int = _number(data.get("render_scale_percent", 100), 100, 50, 100)
	return {
		"render_scale_percent": clampi(roundi(float(scale) / 10.0) * 10, 50, 100),
		"shadow_quality": _number(data.get("shadow_quality", 3), 3, 0, 3),
		"antialiasing": _number(data.get("antialiasing", 0), 0, 0, 3),
	}


static func preset(index: int) -> Dictionary:
	if index < 0 or index >= PRESETS.size():
		return {}
	return PRESETS[index].duplicate(true)


static func matching_preset(data: Dictionary) -> int:
	var values: Dictionary = normalized(data)
	for index: int in range(PRESETS.size()):
		if values == PRESETS[index]:
			return index
	return CUSTOM


static func apply_viewport(viewport: Viewport, data: Dictionary) -> void:
	if not is_instance_valid(viewport):
		return
	var values: Dictionary = normalized(data)
	# Keep the 2D canvas and Window.content_scale_factor unchanged.
	# Bilinear scaling does not require temporal upscaling or a renderer switch.
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = float(values["render_scale_percent"]) / 100.0
	match int(values["antialiasing"]):
		1:
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		2:
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.msaa_3d = Viewport.MSAA_2X
		3:
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.msaa_3d = Viewport.MSAA_4X
		_:
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED


static func apply_sun(sun: DirectionalLight3D, data: Dictionary) -> void:
	if not is_instance_valid(sun):
		return
	var quality: int = int(normalized(data)["shadow_quality"])
	sun.shadow_enabled = quality > 0
	match quality:
		1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 48.0
		2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 80.0
		3:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_max_distance = 100.0
