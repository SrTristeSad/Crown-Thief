extends Node
## SettingsState (autoload)
##
## Owns player preferences for menus, audio, display, and camera feel.
## UI screens keep draft values locally, then commit through this singleton.

signal settings_changed(snapshot: Dictionary)

const SETTINGS_PATH := "user://settings.cfg"
const GraphicsPolicy = preload("res://scripts/ui/crown_graphics_policy.gd")
const MIN_CAMERA_SPEED := 0.5
const MAX_CAMERA_SPEED := 2.0

const DEFAULTS := {
	"master_volume": 0.84,
	"music_volume": 0.70,
	"sfx_volume": 0.92,
	"fullscreen": false,
	"adaptive_visuals": true,
	"render_scale_percent": 100,
	"shadow_quality": 3,
	"antialiasing": 0,
	"show_performance_monitor": false,
	"edge_scroll": true,
	"camera_speed": 1.0,
}

var master_volume: float = 0.84
var music_volume: float = 0.70
var sfx_volume: float = 0.92
var fullscreen: bool = false
var adaptive_visuals: bool = true
var render_scale_percent: int = 100
var shadow_quality: int = 3
var antialiasing: int = 0
# Benchmark-only temporary graphics override. Keep the saved values
# separate so even an explicit settings save cannot persist the preview.
var _benchmark_graphics_original: Dictionary = {}
var show_performance_monitor: bool = false
var edge_scroll: bool = true
var camera_speed: float = 1.0


# Adaptive UI scale: the canvas is authored at 2560x1440; without
# compensation a small or hidpi window shrinks every control physically.
# Scale the canvas by the OS screen scale (2.0 on retina), clamped so the
# visible canvas never drops below MIN_CANVAS_WIDTH design pixels. 1920 is
# the floor the 2560-authored screens actually compress to (and the width
# the official multiple-resolutions guide recommends designing at) — the
# earlier 1664 floor sat below several screens' real minimum and let
# columns overflow at fullscreen scale.
const MIN_CANVAS_WIDTH := 1920.0


func _ready() -> void:
	var err: int = load_settings(false)
	if err != OK:
		reset_defaults(false)
	apply_all(true)
	_apply_adaptive_ui_scale()
	var win: Window = get_window()
	if win != null and not win.size_changed.is_connected(_apply_adaptive_ui_scale):
		win.size_changed.connect(_apply_adaptive_ui_scale)


func _apply_adaptive_ui_scale() -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		return
	var win: Window = get_window()
	if win == null:
		return
	var screen_scale: float = DisplayServer.screen_get_scale()
	var max_factor: float = maxf(1.0, float(win.size.x) / MIN_CANVAS_WIDTH)
	win.content_scale_factor = clampf(screen_scale, 1.0, max_factor)
	# Official guidance: a minimum window size prevents layouts from being
	# crushed below their compressibility floor.
	win.min_size = Vector2i(1280, 720)


func to_dict() -> Dictionary:
	return {
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"fullscreen": fullscreen,
		"adaptive_visuals": adaptive_visuals,
		"render_scale_percent": render_scale_percent,
		"shadow_quality": shadow_quality,
		"antialiasing": antialiasing,
		"show_performance_monitor": show_performance_monitor,
		"edge_scroll": edge_scroll,
		"camera_speed": camera_speed,
	}


func apply_dict(data: Dictionary, apply_runtime: bool = true) -> void:
	if data.has("master_volume"):
		master_volume = _clamp_unit_float(data.master_volume)
	if data.has("music_volume"):
		music_volume = _clamp_unit_float(data.music_volume)
	if data.has("sfx_volume"):
		sfx_volume = _clamp_unit_float(data.sfx_volume)
	if data.has("fullscreen"):
		fullscreen = bool(data.fullscreen)
	if data.has("adaptive_visuals"):
		adaptive_visuals = bool(data.adaptive_visuals)
	var graphics: Dictionary = GraphicsPolicy.normalized({"render_scale_percent": data.get("render_scale_percent", render_scale_percent), "shadow_quality": data.get("shadow_quality", shadow_quality), "antialiasing": data.get("antialiasing", antialiasing)})
	render_scale_percent = int(graphics["render_scale_percent"])
	shadow_quality = int(graphics["shadow_quality"])
	antialiasing = int(graphics["antialiasing"])
	if data.has("show_performance_monitor"):
		show_performance_monitor = bool(data.show_performance_monitor)
	if data.has("edge_scroll"):
		edge_scroll = bool(data.edge_scroll)
	if data.has("camera_speed"):
		camera_speed = clampf(float(data.camera_speed), MIN_CAMERA_SPEED, MAX_CAMERA_SPEED)
	if apply_runtime:
		apply_all(true)
	_emit_changed()


func benchmark_graphics_snapshot() -> Dictionary:
	var values: Dictionary = GraphicsPolicy.normalized(to_dict())
	values["adaptive_visuals"] = adaptive_visuals
	return values


func begin_benchmark_graphics(values: Dictionary) -> bool:
	if not _benchmark_graphics_original.is_empty():
		return false
	_benchmark_graphics_original = benchmark_graphics_snapshot()
	var requested: Dictionary = _benchmark_graphics_original.duplicate()
	# Accept only graphics keys, never display mode, sound or controls.
	for key: String in _benchmark_graphics_original:
		if values.has(key):
			requested[key] = values[key]
	apply_dict(requested, false)
	apply_graphics()
	return true


func end_benchmark_graphics() -> void:
	if _benchmark_graphics_original.is_empty():
		return
	var original: Dictionary = _benchmark_graphics_original
	_benchmark_graphics_original = {}
	apply_dict(original, false)
	apply_graphics()


func reset_defaults(apply_runtime: bool = true) -> void:
	apply_dict(DEFAULTS.duplicate(true), apply_runtime)


func save_settings() -> int:
	return save_to_path(SETTINGS_PATH)


func load_settings(apply_runtime: bool = true) -> int:
	var err: int = load_from_path(SETTINGS_PATH, apply_runtime)
	if err == ERR_FILE_NOT_FOUND:
		reset_defaults(apply_runtime)
		return OK
	return err


func save_to_path(path: String) -> int:
	var cfg := ConfigFile.new()
	var snapshot := to_dict()
	# Save ordinary preferences, not the temporary benchmark profile.
	snapshot.merge(_benchmark_graphics_original, true)
	for key in snapshot.keys():
		cfg.set_value("settings", String(key), snapshot[key])
	return cfg.save(path)


func load_from_path(path: String, apply_runtime: bool = true) -> int:
	var cfg := ConfigFile.new()
	var err: int = cfg.load(path)
	if err != OK:
		return err
	var data := {}
	for key in DEFAULTS.keys():
		data[key] = cfg.get_value("settings", String(key), DEFAULTS[key])
	apply_dict(data, apply_runtime)
	return OK


func set_master_volume(value: float, apply_runtime: bool = true) -> void:
	master_volume = _clamp_unit_float(value)
	if apply_runtime:
		apply_audio()
	_emit_changed()


func set_music_volume(value: float, apply_runtime: bool = true) -> void:
	music_volume = _clamp_unit_float(value)
	if apply_runtime:
		apply_audio()
	_emit_changed()


func set_sfx_volume(value: float, apply_runtime: bool = true) -> void:
	sfx_volume = _clamp_unit_float(value)
	if apply_runtime:
		apply_audio()
	_emit_changed()


func set_fullscreen(value: bool, apply_runtime: bool = true) -> void:
	fullscreen = value
	if apply_runtime:
		apply_display()
	_emit_changed()


func set_edge_scroll(value: bool) -> void:
	edge_scroll = value
	_emit_changed()


func set_camera_speed(value: float) -> void:
	camera_speed = clampf(value, MIN_CAMERA_SPEED, MAX_CAMERA_SPEED)
	_emit_changed()


func apply_all(include_display: bool = true) -> void:
	apply_audio()
	if include_display:
		apply_display()
	apply_graphics()


func apply_graphics() -> void:
	if not is_inside_tree():
		return
	var values: Dictionary = to_dict()
	# Apply viewport state even to the root Window; no window resize,
	# UI scaling or camera bounds are changed. No graphics allocation
	# is needed in headless test sessions.
	if DisplayServer.get_name().to_lower() != "headless":
		GraphicsPolicy.apply_viewport(get_viewport(), values)
	for node: Node in get_tree().get_nodes_in_group(GraphicsPolicy.SUN_GROUP):
		if node is DirectionalLight3D:
			GraphicsPolicy.apply_sun(node, values)


func register_world_sun(sun: DirectionalLight3D) -> void:
	if not is_instance_valid(sun):
		return
	sun.add_to_group(GraphicsPolicy.SUN_GROUP)
	GraphicsPolicy.apply_sun(sun, to_dict())


func apply_audio() -> void:
	_apply_bus_volume("Master", master_volume)
	_apply_bus_volume("Music", music_volume)
	_apply_bus_volume("SFX", sfx_volume)


func apply_display() -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		return
	var mode: int = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func volume_to_db(value: float) -> float:
	var clamped := _clamp_unit_float(value)
	if clamped <= 0.0:
		return -80.0
	return linear_to_db(clamped)


func _apply_bus_volume(bus_name: String, value: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		return
	AudioServer.set_bus_volume_db(bus_idx, volume_to_db(value))


func _clamp_unit_float(value: Variant) -> float:
	return clampf(float(value), 0.0, 1.0)


func _emit_changed() -> void:
	settings_changed.emit(to_dict())
