extends Node
## SceneTransition (autoload)
##
## Frostpunk-style smoke wipe between scenes: a wind-driven bank of cold
## ash smoke sweeps across the frame, the screen is fully obscured by a
## synchronized haze at the moment the scene swaps, then the smoke thins
## and clears. Two CPUParticles2D layers (lighter blue-grey back, near-
## black front) give the bank depth; CPUParticles2D keeps it debuggable.
##
## Set the BOTE_TRANSITION_DEMO env var to auto-fire a transition shortly
## after boot — used for visual tuning via --write-movie captures.

const PUFF_TEXTURE_SIZE := 256
const LIFETIME := 1.3
const FADE_IN_TIME := 0.35
const HOLD_TIME := 0.1
const FADE_OUT_TIME := 0.55

const HAZE_COLOR := Color("#0b0d0f")
const SMOKE_BACK_LIT := Color("#3c4148")    # cold iron-blue, catches the light
const SMOKE_BACK_DEEP := Color("#262a2f")
const SMOKE_FRONT := Color("#121417")       # near-black ash bank

var _layer: CanvasLayer = null
var _smoke_back: CPUParticles2D = null
var _smoke_front: CPUParticles2D = null
var _haze: ColorRect = null
var _puff_tex: ImageTexture = null
var _busy: bool = false
var _incremental_match_request: bool = false
var _boot_label: Label
# Own outstanding requests across screen cancellation. Godot's loader
# cannot cancel a threaded request; harvest completed abandoned loads
# without blocking or retaining their PackedScene.
var _scene_requests: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child(_layer)

	_haze = ColorRect.new()
	_haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_haze.color = Color(HAZE_COLOR.r, HAZE_COLOR.g, HAZE_COLOR.b, 0.0)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_haze)

	_puff_tex = _build_puff_texture()
	_smoke_back = _make_smoke_layer(false)
	_layer.add_child(_smoke_back)
	_smoke_front = _make_smoke_layer(true)
	_layer.add_child(_smoke_front)
	_boot_label = Label.new()
	_boot_label.anchor_left = 0.0
	_boot_label.anchor_right = 1.0
	_boot_label.anchor_top = 0.5
	_boot_label.anchor_bottom = 0.5
	_boot_label.offset_top = -24.0
	_boot_label.offset_bottom = 24.0
	_boot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boot_label.add_theme_font_size_override("font_size", 22)
	_boot_label.add_theme_color_override("font_color", Color("#d4c6aa"))
	_boot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_label.hide()
	_layer.add_child(_boot_label)

	if not OS.get_environment("BOTE_TRANSITION_DEMO").is_empty():
		_demo_loop()


func go(scene_path: String) -> void:
	_run(scene_path)


func go_packed(scene: PackedScene, warmed: Array[PackedScene] = [], incremental_match: bool = false) -> void:
	if scene != null:
		# Keep strong references until match construction has finished.
		_run("", scene, warmed.duplicate(), incremental_match)


func consume_incremental_match_request() -> bool:
	var requested: bool = _incremental_match_request
	_incremental_match_request = false
	return requested


func request_scene_preload(path: String) -> Error:
	if _scene_requests.has(path):
		_scene_requests[path] = false
		return OK
	var error: Error = ResourceLoader.load_threaded_request(path, "PackedScene")
	if error == OK:
		_scene_requests[path] = false
	return error


func poll_scene_preload(path: String) -> Dictionary:
	if not _scene_requests.has(path):
		return {"status": ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "progress": 0.0}
	var progress: Array = []
	var status: int = ResourceLoader.load_threaded_get_status(path, progress)
	var result: Dictionary = {"status": status, "progress": float(progress[0]) if not progress.is_empty() else 0.0}
	if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
		var scene: PackedScene = ResourceLoader.load_threaded_get(path) as PackedScene
		_scene_requests.erase(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED and scene != null:
			result["scene"] = scene
			result["progress"] = 1.0
		else:
			result["status"] = ResourceLoader.THREAD_LOAD_FAILED
	elif status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_scene_requests.erase(path)
	return result


func discard_scene_preload(path: String) -> void:
	if _scene_requests.has(path):
		_scene_requests[path] = true


func _process(_delta: float) -> void:
	for path: String in _scene_requests.keys():
		if bool(_scene_requests[path]):
			poll_scene_preload(path)


func is_busy() -> bool:
	return _busy


func _run(scene_path: String, packed: PackedScene = null, warmed: Array[PackedScene] = [], incremental_match: bool = false) -> void:
	if _busy:
		return
	_busy = true
	# Swallow clicks while the smoke owns the screen.
	_haze.mouse_filter = Control.MOUSE_FILTER_STOP
	_arm_sweep_direction()
	_smoke_back.restart()
	_smoke_front.restart()
	_smoke_back.emitting = true
	_smoke_front.emitting = true
	# The haze guarantees full cover at the swap even where the particle
	# bank is thin; the smoke supplies the motion and texture.
	var cover := create_tween()
	cover.tween_property(_haze, "color:a", 1.0, FADE_IN_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(FADE_IN_TIME).timeout
	_incremental_match_request = incremental_match
	var error: Error = get_tree().change_scene_to_packed(packed) if packed != null else get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_warning("Scene transition failed: %s" % error_string(error))
	elif incremental_match:
		await get_tree().scene_changed
		var next_scene: Node = get_tree().current_scene
		# Stop emitting smoke while the opaque haze covers the preparation.
		_smoke_back.emitting = false
		_smoke_front.emitting = false
		_boot_label.show()
		while is_instance_valid(next_scene) and bool(next_scene.get_meta("match_boot_pending", false)):
			_boot_label.text = String(next_scene.get_meta("match_boot_status", "Preparing battlefield"))
			await get_tree().process_frame
		_boot_label.hide()
	_incremental_match_request = false
	await get_tree().create_timer(HOLD_TIME).timeout
	# Keep the strong references through every incremental batch.
	warmed.clear()
	_smoke_back.emitting = false
	_smoke_front.emitting = false
	var clear := create_tween()
	clear.tween_property(_haze, "color:a", 0.0, FADE_OUT_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(FADE_OUT_TIME).timeout
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func _make_smoke_layer(front: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.texture = _puff_tex
	p.amount = 56 if front else 44
	p.lifetime = LIFETIME
	p.explosiveness = 0.35
	p.randomness = 1.0
	p.one_shot = false
	p.emitting = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(40.0, 540.0)  # resized per sweep
	p.direction = Vector2(1, 0)
	p.spread = 22.0
	p.gravity = Vector2(0, -140)  # smoke rises as it crosses
	p.initial_velocity_min = 2300.0 if front else 1700.0
	p.initial_velocity_max = 3400.0 if front else 2600.0
	p.angular_velocity_min = -12.0
	p.angular_velocity_max = 12.0
	p.scale_amount_min = 2.6 if front else 3.4
	p.scale_amount_max = 4.4 if front else 5.6
	p.damping_min = 450.0
	p.damping_max = 750.0

	var ramp := Gradient.new()
	if front:
		ramp.add_point(0.0, Color(SMOKE_FRONT.r, SMOKE_FRONT.g, SMOKE_FRONT.b, 0.0))
		ramp.add_point(0.14, Color(SMOKE_FRONT.r, SMOKE_FRONT.g, SMOKE_FRONT.b, 0.95))
		ramp.add_point(0.62, Color(SMOKE_FRONT.r, SMOKE_FRONT.g, SMOKE_FRONT.b, 0.9))
		ramp.add_point(1.0, Color(SMOKE_FRONT.r, SMOKE_FRONT.g, SMOKE_FRONT.b, 0.0))
	else:
		ramp.add_point(0.0, Color(SMOKE_BACK_LIT.r, SMOKE_BACK_LIT.g, SMOKE_BACK_LIT.b, 0.0))
		ramp.add_point(0.18, Color(SMOKE_BACK_LIT.r, SMOKE_BACK_LIT.g, SMOKE_BACK_LIT.b, 0.8))
		ramp.add_point(0.55, Color(SMOKE_BACK_DEEP.r, SMOKE_BACK_DEEP.g, SMOKE_BACK_DEEP.b, 0.85))
		ramp.add_point(1.0, Color(SMOKE_BACK_DEEP.r, SMOKE_BACK_DEEP.g, SMOKE_BACK_DEEP.b, 0.0))
	p.color_ramp = ramp

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.45))
	scale_curve.add_point(Vector2(0.3, 0.95))
	scale_curve.add_point(Vector2(1.0, 1.5))
	p.scale_amount_curve = scale_curve
	return p


func _arm_sweep_direction() -> void:
	# Wind-driven horizontal sweep only — smoke blowing sideways reads as
	# weather; smoke falling from the sky reads as a bug.
	var size: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	var from_left: bool = randi() % 2 == 0
	var dir := Vector2(1, 0) if from_left else Vector2(-1, 0)
	var pos := Vector2(-size.x * 0.10, size.y * 0.55) if from_left \
		else Vector2(size.x * 1.10, size.y * 0.55)
	for p: CPUParticles2D in [_smoke_back, _smoke_front]:
		p.direction = dir
		p.position = pos
		p.emission_rect_extents = Vector2(48.0, size.y * 0.62)


func _build_puff_texture() -> ImageTexture:
	var size: int = PUFF_TEXTURE_SIZE
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var centre: Vector2 = Vector2(size, size) * 0.5
	var max_r: float = float(size) * 0.5
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	noise.seed = randi()
	for y in size:
		for x in size:
			var d: float = Vector2(x, y).distance_to(centre) / max_r
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.4
			var a: float = 1.0 - smoothstep(0.55, 0.95, d + n)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _demo_loop() -> void:
	# Visual-tuning hook (BOTE_TRANSITION_DEMO=1): fire a transition into
	# the settings screen shortly after boot so --write-movie can record it.
	await get_tree().create_timer(0.8).timeout
	go("res://scenes/settings_screen.tscn")
