extends Node3D
## RTS camera rig. Pan with WASD/arrows/edge-scroll, zoom with wheel,
## rotate with middle-mouse drag. Pivot is at ground; camera is on a
## SpringArm3D so terrain doesn't poke through.

@export var pan_speed: float = 24.0
@export var edge_scroll_margin: int = 16
@export var edge_scroll_speed: float = 22.0
@export var min_zoom: float = 8.0
@export var max_zoom: float = 120.0
@export var zoom_step: float = 4.0
@export var rotate_speed: float = 0.005
## Keyboard rotation speed in radians/second (Q/E). Separate from rotate_speed
## (which is per-mouse-pixel) so QE can feel responsive without making MMB jittery.
@export var key_rotate_speed: float = 1.6
## Multiplier from screen-pixel mouse delta → world-units when Space-drag panning.
## Tuned so a 720px viewport drag traverses roughly the visible world height.
@export var drag_pan_speed: float = 0.05
## Mac trackpad pinch sensitivity. macOS magnify gestures report fractional
## "factor" deltas (~0.02 per slow pinch tick); scale them up into zoom_step
## territory so a normal pinch zooms a meaningful amount.
@export var pinch_zoom_speed: float = 30.0
## Mac trackpad two-finger pan: world units per pixel of gesture delta. Same
## ballpark as drag_pan_speed but slightly slower because two-finger swipes
## travel more total pixels than mouse-drags.
@export var trackpad_pan_speed: float = 0.04

@export var bounds_min: Vector2 = Vector2(-60, -60)
@export var bounds_max: Vector2 = Vector2(60, 60)

var _spring: SpringArm3D
var _cam: Camera3D
var _zoom: float = 28.0
var _yaw: float = 0.0
var _rotating: bool = false
var _drag_panning: bool = false


func _ready() -> void:
	_spring = SpringArm3D.new()
	_spring.spring_length = _zoom
	# Tilt down: rotate around X axis so camera looks down at ~55deg
	_spring.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	add_child(_spring)

	_cam = Camera3D.new()
	_cam.current = true
	_cam.fov = 55.0
	_spring.add_child(_cam)

	# Don't collide spring with selection or unit/building layers
	_spring.collision_mask = 0


func _process(delta: float) -> void:
	_handle_pan(delta)
	_handle_edge_scroll(delta)
	_handle_key_rotate(delta)


func _handle_key_rotate(delta: float) -> void:
	var yaw_dir: float = 0.0
	if Input.is_action_pressed("camera_rotate_left"):
		yaw_dir += 1.0
	if Input.is_action_pressed("camera_rotate_right"):
		yaw_dir -= 1.0
	if yaw_dir == 0.0:
		return
	_yaw += yaw_dir * key_rotate_speed * delta
	rotation.y = _yaw


func _handle_pan(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_action_pressed("camera_pan_left"):
		dir.x -= 1.0
	if Input.is_action_pressed("camera_pan_right"):
		dir.x += 1.0
	if Input.is_action_pressed("camera_pan_up"):
		dir.y -= 1.0
	if Input.is_action_pressed("camera_pan_down"):
		dir.y += 1.0
	if dir == Vector2.ZERO:
		return
	dir = dir.normalized()
	_translate_planar(dir, effective_pan_speed() * delta)


func _handle_edge_scroll(delta: float) -> void:
	if not edge_scroll_enabled():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var mp := vp.get_mouse_position()
	var size := vp.get_visible_rect().size
	# Skip edge-scroll if mouse is outside the window (e.g. in menu/hud focus)
	if mp.x < 0.0 or mp.y < 0.0 or mp.x > size.x or mp.y > size.y:
		return
	var dir := Vector2.ZERO
	if mp.x < edge_scroll_margin:
		dir.x -= 1.0
	elif mp.x > size.x - edge_scroll_margin:
		dir.x += 1.0
	if mp.y < edge_scroll_margin:
		dir.y -= 1.0
	elif mp.y > size.y - edge_scroll_margin:
		dir.y += 1.0
	if dir == Vector2.ZERO:
		return
	dir = dir.normalized()
	_translate_planar(dir, effective_edge_scroll_speed() * delta)


func edge_scroll_enabled() -> bool:
	return bool(SettingsState.edge_scroll)


func effective_pan_speed() -> float:
	return pan_speed * float(SettingsState.camera_speed)


func effective_edge_scroll_speed() -> float:
	return edge_scroll_speed * float(SettingsState.camera_speed)


func _translate_planar(dir: Vector2, distance: float) -> void:
	# Move on the XZ plane, accounting for camera yaw
	var basis_y := Basis(Vector3.UP, _yaw)
	var local := basis_y * Vector3(dir.x, 0.0, dir.y)
	global_position += local * distance
	global_position.x = clamp(global_position.x, bounds_min.x, bounds_max.x)
	global_position.z = clamp(global_position.z, bounds_min.y, bounds_max.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_set_zoom(_zoom - zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_set_zoom(_zoom + zoom_step)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_rotating = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			# Alt + LMB = rotate (Mac trackpad fallback for MMB-drag yaw).
			# Checked BEFORE the Space-drag branch so Alt wins if both are held.
			if event.pressed and event.alt_pressed:
				_rotating = true
			elif not event.pressed and _rotating:
				_rotating = false
			# Space + LMB = drag-pan. Only start when both are held; release on LMB up.
			elif event.pressed and Input.is_action_pressed("camera_drag_pan"):
				_drag_panning = true
				Input.set_default_cursor_shape(Input.CURSOR_DRAG)
			elif not event.pressed and _drag_panning:
				_drag_panning = false
				Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	elif event is InputEventMouseMotion:
		if _rotating:
			_yaw -= event.relative.x * rotate_speed
			rotation.y = _yaw
		elif _drag_panning:
			# Drag the world under the cursor: invert mouse delta, scale by zoom
			# so panning feels consistent at any height.
			var pan_scale := drag_pan_speed * (_zoom / 28.0)
			var dir := Vector2(-event.relative.x, -event.relative.y) * pan_scale
			_translate_planar(dir, 1.0)
	elif event is InputEventKey:
		# Show grab cursor while Space is held (even before LMB press)
		if event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE:
			if event.pressed and not event.echo:
				Input.set_default_cursor_shape(Input.CURSOR_DRAG if _drag_panning else Input.CURSOR_POINTING_HAND)
			elif not event.pressed:
				if not _drag_panning:
					Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	elif event is InputEventMagnifyGesture:
		# Mac trackpad pinch. event.factor is >1.0 when pinching out (zoom in)
		# and <1.0 when pinching in (zoom out). Convert to a delta around 1.0
		# and feed the existing zoom step.
		var pinch_delta: float = (event.factor - 1.0) * pinch_zoom_speed
		_set_zoom(_zoom - pinch_delta)
	elif event is InputEventPanGesture:
		# Mac trackpad two-finger swipe (without click). Pan the camera over
		# the world using the gesture delta, scaled by current zoom so feel
		# stays consistent at any height.
		var pan_scale: float = trackpad_pan_speed * (_zoom / 28.0)
		var dir: Vector2 = event.delta * pan_scale
		_translate_planar(dir, 1.0)


func _set_zoom(value: float) -> void:
	_zoom = clamp(value, min_zoom, max_zoom)
	if _spring != null:
		_spring.spring_length = _zoom


func get_camera() -> Camera3D:
	return _cam
