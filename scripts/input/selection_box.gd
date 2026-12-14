extends Control
## Drag-box selection overlay. Reports the screen rect each frame the
## left mouse button is held. Drawn on top of the 3D viewport.

signal box_started(start: Vector2)
signal box_updated(rect: Rect2)
signal box_finished(rect: Rect2)
signal click_at(pos: Vector2, shift: bool, double_click: bool)

const DRAG_THRESHOLD := 6.0

var _start: Vector2 = Vector2.ZERO
var _end: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _is_drag: bool = false
var _shift_at_press: bool = false
var _double_click_at_press: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Cover the whole viewport
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_right = 0.0
	offset_bottom = 0.0


func _gui_input(_event: InputEvent) -> void:
	pass


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		# When a hero power is armed, the targeter owns LMB. Don't start a
		# selection or fire click_at; otherwise the LMB that confirms the
		# cast would also box-select or deselect.
		if not get_tree().get_nodes_in_group(&"power_targeting").is_empty():
			print("[trace] selection_box: LMB swallowed by power_targeting")
			_dragging = false
			_is_drag = false
			return
		# When Space is held, the camera owns LMB for drag-pan. Don't start
		# a selection or fire click_at; otherwise releasing the pan would
		# deselect everything.
		if event.pressed and Input.is_action_pressed("camera_drag_pan"):
			print("[trace] selection_box: LMB press swallowed by camera_drag_pan")
			_dragging = false
			_is_drag = false
			return
		# Ctrl+LMB is the Mac trackpad fallback for "right-click" — let the
		# CommandController treat it as RMB. We swallow it here so it doesn't
		# also fire a selection click on release.
		if event.pressed and event.ctrl_pressed:
			print("[trace] selection_box: LMB press swallowed by ctrl (RMB fallback)")
			_dragging = false
			_is_drag = false
			return
		# Alt+LMB = camera yaw (Mac trackpad fallback for MMB-drag rotate).
		# Swallow same as Ctrl+LMB so it doesn't deselect on release.
		if event.pressed and event.alt_pressed:
			print("[trace] selection_box: LMB press swallowed by alt (yaw drag)")
			_dragging = false
			_is_drag = false
			return
		# If the press lands on a HUD Control (button, panel), ignore it —
		# the GUI will handle it. Otherwise the same click would also fire
		# a world click (e.g. clicking the "Farm" button would immediately
		# try to place a farm at the button's screen position and fail).
		if event.pressed and _is_over_gui(event.position):
			print("[trace] selection_box: LMB press over GUI at ", event.position, " — swallowed")
			_dragging = false
			_is_drag = false
			return
		if event.pressed:
			_start = event.position
			_end = event.position
			_dragging = true
			_is_drag = false
			_shift_at_press = event.shift_pressed
			_double_click_at_press = event.double_click
			print("[trace] selection_box: LMB press at ", event.position, " shift=", _shift_at_press, " double=", _double_click_at_press)
		else:
			if not _dragging:
				print("[trace] selection_box: LMB release ignored (not dragging — press was swallowed)")
				return
			_end = event.position
			_dragging = false
			if _is_drag:
				print("[trace] selection_box: LMB release → BOX_FINISHED ", _rect())
				box_finished.emit(_rect())
			else:
				print("[trace] selection_box: LMB release → CLICK_AT ", event.position, " shift=", _shift_at_press, " double=", _double_click_at_press)
				click_at.emit(event.position, _shift_at_press, _double_click_at_press)
			_is_drag = false
			_double_click_at_press = false
			queue_redraw()
	elif event is InputEventMouseMotion and _dragging:
		_end = event.position
		if not _is_drag and _start.distance_to(_end) > DRAG_THRESHOLD:
			_is_drag = true
			print("[trace] selection_box: drag threshold crossed → BOX_STARTED ", _start)
			box_started.emit(_start)
		if _is_drag:
			box_updated.emit(_rect())
			queue_redraw()


func _is_over_gui(_pos: Vector2) -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var hovered := vp.gui_get_hovered_control()
	# Treat any hovered control that isn't this overlay as "over GUI".
	return hovered != null and hovered != self


func _rect() -> Rect2:
	var p1 := _start
	var p2 := _end
	var lo := Vector2(min(p1.x, p2.x), min(p1.y, p2.y))
	var hi := Vector2(max(p1.x, p2.x), max(p1.y, p2.y))
	return Rect2(lo, hi - lo)


func _draw() -> void:
	if not _is_drag:
		return
	var r := _rect()
	draw_rect(r, Color(0.3, 1.0, 0.4, 0.18), true)
	draw_rect(r, Color(0.3, 1.0, 0.4, 0.9), false, 1.5)


func is_shift_pressed() -> bool:
	return _shift_at_press
