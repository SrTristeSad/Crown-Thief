extends Node
# InputLogger — autoload diagnostic. Toggle with F12.
# Prints every mouse button press/release and wheel event with modifier state.
# Off by default to avoid log spam during normal play.

var enabled: bool = false

const BUTTON_NAMES := {
	MOUSE_BUTTON_LEFT: "LMB",
	MOUSE_BUTTON_RIGHT: "RMB",
	MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "WHEEL_UP",
	MOUSE_BUTTON_WHEEL_DOWN: "WHEEL_DOWN",
	MOUSE_BUTTON_WHEEL_LEFT: "WHEEL_LEFT",
	MOUSE_BUTTON_WHEEL_RIGHT: "WHEEL_RIGHT",
	MOUSE_BUTTON_XBUTTON1: "X1",
	MOUSE_BUTTON_XBUTTON2: "X2",
}

const TRACKED_ACTIONS := [
	&"camera_drag_pan",
	&"attack_move",
	&"stop_command",
	&"cancel_placement",
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# We hook _input so we see events before they're consumed.
	set_process_input(true)
	print("[input-log] InputLogger ready. Press F12 to toggle.")

func _input(event: InputEvent) -> void:
	# Always listen for the F12 toggle, regardless of enabled state.
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		if k.physical_keycode == KEY_F12:
			enabled = not enabled
			print("[input-log] enabled=%s" % str(enabled))
			get_viewport().set_input_as_handled()
			return

	if not enabled:
		return

	if event is InputEventMouseButton:
		_log_mouse_button(event)
	elif event is InputEventMouseMotion:
		_log_mouse_motion(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		_log_key(event)

func _log_mouse_button(e: InputEventMouseButton) -> void:
	var name: String = BUTTON_NAMES.get(e.button_index, "BTN%d" % e.button_index)
	var phase: String = "down" if e.pressed else "up  "
	var mods: String = _mods(e)
	var pos: Vector2 = e.position
	var verdict: String = _classify_mouse(e)
	print("[input-log] mouse %s %s @(%d,%d)%s%s" % [phase, name, int(pos.x), int(pos.y), mods, verdict])

func _log_mouse_motion(e: InputEventMouseMotion) -> void:
	# Only log motion when a button is held (drag) — otherwise it's pure spam.
	if e.button_mask == 0:
		return
	var held: Array[String] = []
	if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		held.append("LMB")
	if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		held.append("RMB")
	if e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		held.append("MMB")
	var mods: String = _mods(e)
	print("[input-log] drag  [%s] rel=(%+d,%+d)%s" % [", ".join(held), int(e.relative.x), int(e.relative.y), mods])

func _log_key(e: InputEventKey) -> void:
	# Print the key plus any input-map actions it matches that we care about.
	var label: String = OS.get_keycode_string(e.physical_keycode)
	if label.is_empty():
		label = "code=%d" % e.physical_keycode
	var mods: String = _mods(e)
	var actions: Array[String] = []
	for a in TRACKED_ACTIONS:
		if e.is_action_pressed(a):
			actions.append(String(a))
	var suffix: String = ""
	if not actions.is_empty():
		suffix = "  → " + ", ".join(actions)
	print("[input-log] key   %s%s%s" % [label, mods, suffix])

func _mods(e: InputEvent) -> String:
	var bits: Array[String] = []
	# InputEventWithModifiers covers both key and mouse events.
	if e is InputEventWithModifiers:
		var m: InputEventWithModifiers = e
		if m.shift_pressed: bits.append("shift")
		if m.ctrl_pressed:  bits.append("ctrl")
		if m.alt_pressed:   bits.append("alt")
		if m.meta_pressed:  bits.append("meta")
	if bits.is_empty():
		return ""
	return "  [" + "+".join(bits) + "]"

func _classify_mouse(e: InputEventMouseButton) -> String:
	# Annotate the BFME-style semantic the controller will apply.
	if not e.pressed:
		return ""
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.ctrl_pressed:
			return "  → RMB-fallback (Mac trackpad)"
		if Input.is_action_pressed(&"camera_drag_pan"):
			return "  → camera-pan (Space held)"
		if e.shift_pressed:
			return "  → additive-select"
		return "  → select / build-place"
	if e.button_index == MOUSE_BUTTON_RIGHT:
		if Input.is_action_pressed(&"attack_move"):
			return "  → attack-move (X held)"
		return "  → move / attack / rally"
	if e.button_index == MOUSE_BUTTON_MIDDLE:
		return "  → camera-yaw"
	if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		return "  → zoom"
	return ""
