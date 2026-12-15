extends Node
## CommandController
##
## Wires the SelectionBox overlay to selection + commands.
## - Left click  : select unit/building (shift = add to selection)
## - Left drag   : box-select friendly units
## - Right click : move / attack-target / harvest / repair / set rally
## - X then RMB  : attack-move (or hold X while right-clicking)
## - S           : stop selected units
## - Esc         : cancel build placement
##
## Owns a reference to the camera (for raycasts) and the SelectionBox (for input).

const CommandPingScript: Script = preload("res://scripts/scenes/command_ping.gd")
const CrownOrderOverlay = preload("res://scripts/ui/crown_order_overlay.gd")
const CrownOrderReport = preload("res://scripts/ui/crown_order_report.gd")

@export var camera_path: NodePath
@export var selection_box_path: NodePath

var _camera: Camera3D = null
var _box: Control = null
var _placement: Node = null  # set by HUD when entering build mode
var _power_targeter: Node = null  # set when hero-power cast is armed


func _ready() -> void:
	var indicators := CrownOrderOverlay.new()
	add_child(indicators)
	CommandBus.command_applied.connect(_on_command_applied)
	if camera_path != NodePath(""):
		var rig := get_node_or_null(camera_path)
		if rig != null and rig.has_method("get_camera"):
			_camera = rig.get_camera()
	if selection_box_path != NodePath(""):
		_box = get_node_or_null(selection_box_path)
	if _box != null:
		_box.click_at.connect(_on_click)
		_box.box_finished.connect(_on_box_finished)
	print("[trace] command: _ready camera=", _camera != null, " box=", _box != null, " sel_path=", selection_box_path)


func set_placement(p: Node) -> void:
	_placement = p


func set_power_targeter(t: Node) -> void:
	_power_targeter = t


func _is_targeter_active() -> bool:
	return _power_targeter != null and _power_targeter.has_method("is_active") and _power_targeter.is_active()


func _input(event: InputEvent) -> void:
	# Highest-priority: if a hero power is armed, the targeter owns input.
	# Don't fire selection clicks or RMB world commands while it's active.
	if _is_targeter_active():
		return

	# Highest-priority cancel: if we're placing a building, RMB or Esc cancels
	# immediately, regardless of what else is processing input. This MUST run
	# in _input (not _unhandled_input) because some other node may swallow the
	# event before _unhandled_input fires.
	if _placement != null and _placement.has_method("is_active") and _placement.is_active():
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _placement.has_method("cancel"):
				_placement.cancel()
			get_viewport().set_input_as_handled()
			return
		# Ctrl+LMB acts as RMB fallback for Mac trackpad users.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.ctrl_pressed:
			if _placement.has_method("cancel"):
				_placement.cancel()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.is_action_pressed("cancel_placement"):
			if _placement.has_method("cancel"):
				_placement.cancel()
			get_viewport().set_input_as_handled()
			return

	# RMB world commands run in _input (not _unhandled_input) because HUD Controls
	# have default mouse_filter=STOP and silently eat the event before
	# _unhandled_input fires. We bail when the press is over an actual GUI control
	# (button, panel) so HUD buttons still work — but RMB on the world (or on
	# transparent regions of the HUD) reaches us.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if _is_over_real_gui(event.position):
			print("[trace] command: RMB over GUI at ", event.position, " — ignored")
			return
		print("[trace] command: RMB at ", event.position, " (via _input)")
		_on_right_click(event.position)
		get_viewport().set_input_as_handled()
		return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		# Ctrl+LMB → treat as RMB. SelectionBox swallows the LMB press when
		# Ctrl is held, so this doesn't double-fire with a selection click.
		# RMB itself is handled in _input above (HUD Controls eat unhandled).
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.ctrl_pressed:
			print("[trace] command: Ctrl+LMB → routing as RMB at ", event.position)
			_on_right_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		# Control groups: Ctrl+1..9 assigns current unit selection; bare 1..9
		# recalls; Shift+1..9 adds the group to current selection.
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_9:
			var idx: int = kc - KEY_0
			if event.ctrl_pressed or event.meta_pressed:
				Selection.assign_group(idx)
				print("[trace] command: ASSIGN group ", idx, " size=", Selection.units.size())
				get_viewport().set_input_as_handled()
				return
			Selection.recall_group(idx, event.shift_pressed)
			print("[trace] command: RECALL group ", idx, " additive=", event.shift_pressed)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("stop_command"):
			_stop_selected()
		elif event.is_action_pressed("cancel_placement"):
			if _placement != null and _placement.has_method("cancel"):
				_placement.cancel()


# --- Selection ---


func _on_click(pos: Vector2, shift: bool, double_click: bool = false) -> void:
	# If we're placing a building, route the click to placement instead.
	var placing: bool = _placement != null and _placement.has_method("is_active") and _placement.is_active()
	print("[trace] command: _on_click pos=", pos, " shift=", shift, " double=", double_click, " placement_active=", placing)
	if placing:
		if _placement.has_method("try_place_at"):
			_placement.try_place_at(pos)
		return
	var hit := _raycast_pickable(pos)
	if hit.is_empty():
		print("[trace] command: pickable raycast missed — clearing selection (shift=", shift, ")")
		if not shift:
			Selection.clear()
		return
	var node: Node = hit.collider
	if node == null:
		print("[trace] command: pickable hit but collider was null")
		return
	if node is Unit:
		print("[trace] command: SELECT unit team=", node.team, " name=", node.name)
		_select_unit(node, shift, double_click)
	elif node is Building:
		print("[trace] command: SELECT building team=", node.team, " id=", node.get_building_id() if node.has_method("get_building_id") else "?")
		Selection.select_building(node)
	else:
		print("[trace] command: hit non-Unit non-Building collider ", node.get_class(), " name=", node.name)


func _select_unit(u: Unit, shift: bool, double_click: bool = false) -> void:
	if u.team != GameState.human_team:
		# Enemy left-click is inspection-only. It replaces the current selection
		# and command helpers filter it out so the player cannot issue orders.
		Selection.select_units([u])
		return
	if double_click:
		var same_type_units: Array = _friendly_units_of_same_type(u)
		if shift:
			Selection.add_units(same_type_units)
		else:
			Selection.select_units(same_type_units)
		return
	# BFME-style squad: clicking any squadmate selects the whole squad.
	var picked: Array = _friendly_squadmates(u) if u.squad_id != &"" else [u]
	if shift:
		Selection.add_units(picked)
	else:
		Selection.select_units(picked)


func _friendly_squadmates(seed: Unit) -> Array:
	var picked: Array = []
	if seed == null or not is_instance_valid(seed):
		return picked
	for candidate in get_tree().get_nodes_in_group("team_%d" % GameState.human_team):
		if candidate is Unit and is_instance_valid(candidate):
			if candidate.team == GameState.human_team and candidate.squad_id == seed.squad_id and candidate.state != Unit.STATE_DEAD:
				picked.append(candidate)
	return picked


func _friendly_units_of_same_type(seed: Unit) -> Array:
	var picked: Array = []
	if seed == null or not is_instance_valid(seed):
		return picked
	for candidate in get_tree().get_nodes_in_group("team_%d" % GameState.human_team):
		if candidate is Unit and is_instance_valid(candidate):
			if candidate.team == GameState.human_team and candidate.unit_id == seed.unit_id and candidate.state != Unit.STATE_DEAD:
				picked.append(candidate)
	return picked


func _on_box_finished(rect: Rect2) -> void:
	print("[trace] command: _on_box_finished rect=", rect)
	if _camera == null:
		print("[trace] command: box ignored — no camera")
		return
	var picked: Array = []
	for u in get_tree().get_nodes_in_group("team_%d" % GameState.human_team):
		if not is_instance_valid(u):
			continue
		if u is Unit and u.state == Unit.STATE_DEAD:
			continue
		var screen_pos: Vector2 = _camera.unproject_position(u.global_position)
		if rect.has_point(screen_pos):
			picked.append(u)
	print("[trace] command: box picked ", picked.size(), " unit(s)")
	if picked.is_empty():
		# Empty box: behave like an empty click (clear selection).
		Selection.clear()
		return
	picked = _expand_squads(picked)
	var shift: bool = _box != null and _box.is_shift_pressed()
	if shift:
		Selection.add_units(picked)
	else:
		Selection.select_units(picked)


func _expand_squads(units: Array) -> Array:
	# If any picked unit belongs to a squad, pull the whole squad in
	# (BFME-style horde) — touching one rider grabs the formation.
	var seen_squads: Dictionary = {}
	var out: Array = []
	var seen_units: Dictionary = {}
	for u in units:
		if not (u is Unit) or not is_instance_valid(u):
			continue
		if u.squad_id != &"":
			if seen_squads.has(u.squad_id):
				continue
			seen_squads[u.squad_id] = true
			for mate in _friendly_squadmates(u):
				if not seen_units.has(mate):
					seen_units[mate] = true
					out.append(mate)
		else:
			if not seen_units.has(u):
				seen_units[u] = true
				out.append(u)
	return out


# --- Commands ---


func _on_right_click(pos: Vector2) -> void:
	print("[trace] command: _on_right_click pos=", pos, " sel_units=", Selection.units.size(), " sel_building=", Selection.building != null)
	if _placement != null and _placement.has_method("is_active") and _placement.is_active():
		# Right-click cancels placement.
		print("[trace] command: RMB while placing → cancel placement")
		if _placement.has_method("cancel"):
			_placement.cancel()
		return

	# Building selected, friendly: set rally
	if Selection.has_building():
		var b: Building = Selection.building
		if b != null and b.team == GameState.human_team and (b.is_producer() or b.is_keep()):
			var rally_ground := _raycast_ground(pos)
			if rally_ground.size() > 0:
				print("[trace] command: SET RALLY at ", rally_ground.position)
				CommandBus.submit_local_command(&"rally", GameState.human_team, [], b, rally_ground.position)
			else:
				print("[trace] command: rally raycast missed ground")
		return

	if not _has_commandable_units():
		print("[trace] command: RMB ignored — no commandable units selected")
		return

	var attack_move_held := Input.is_action_pressed("attack_move")
	var hit := _raycast_pickable(pos)
	if not hit.is_empty():
		var node: Node = hit.collider
		# Right-click on enemy unit/building -> attack
		if node is Unit and node.team != GameState.human_team:
			print("[trace] command: ATTACK enemy unit ", node.name)
			_command_attack(node)
			return
		if node is Building and node.team != GameState.human_team:
			print("[trace] command: ATTACK enemy building ", node.name)
			_command_attack(node)
			return
		# Right-click on damaged friendly building -> dispatch any selected
		# builders to repair it. Falls through to "move toward it" if no
		# builders are in the selection or the building is at full HP.
		if node is Building and node.team == GameState.human_team:
			if not node.under_construction and node.hp < node.max_hp:
				if _try_repair(node):
					print("[trace] command: REPAIR friendly building ", node.name)
					return
			if not node.under_construction and node.has_method("is_harvest_source") and node.is_harvest_source():
				if _try_harvest(node):
					print("[trace] command: HARVEST friendly economy ", node.name)
					return
		# Right-click on friendly building or unit -> just move toward it (a-move if held)
	var ground := _raycast_ground(pos)
	if ground.size() == 0:
		print("[trace] command: RMB ground raycast missed — no command issued")
		return
	if attack_move_held:
		print("[trace] command: ATTACK-MOVE to ", ground.position)
		_command_attack_move(ground.position)
	else:
		print("[trace] command: MOVE to ", ground.position)
		_command_move(ground.position)


func _formation_command_data() -> Dictionary:
	return {} if Selection.command_formation == &"classic" else {"formation": String(Selection.command_formation)}


func _command_move(world_pos: Vector3) -> void:
	CommandBus.submit_local_command(&"move", GameState.human_team, _commandable_units(), null, world_pos, _formation_command_data())


func _command_attack_move(world_pos: Vector3) -> void:
	CommandBus.submit_local_command(&"attack_move", GameState.human_team, _commandable_units(), null, world_pos, _formation_command_data())


func _command_attack(target: Node3D) -> void:
	CommandBus.submit_local_command(&"attack_target", GameState.human_team, _commandable_units(), target, target.global_position)



func _on_command_applied(command: Dictionary, result: Dictionary) -> void:
	if not GameState.match_active:
		return
	var feedback: Dictionary = CrownOrderReport.accepted_feedback(command, result, GameState.human_team)
	if feedback.is_empty():
		return
	CommandPingScript.spawn(_effect_parent(), feedback.point, feedback.color)


func _effect_parent() -> Node:
	# Guard the tree access: probes issue commands while the controller
	# is outside the tree, where get_tree() is null. Ping spawns
	# null-check their parent, so returning null skips the cosmetic.
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root


func _try_repair(b: Node) -> bool:
	var result: Dictionary = CommandBus.submit_local_command(&"repair", GameState.human_team, _commandable_units(), b, Vector3.ZERO)
	return bool(result.get("ok", false))


func _try_harvest(source: Node) -> bool:
	var result: Dictionary = CommandBus.submit_local_command(&"harvest", GameState.human_team, _commandable_units(), source, Vector3.ZERO)
	return bool(result.get("ok", false))


func _stop_selected() -> void:
	if not _has_commandable_units():
		return
	CommandBus.submit_local_command(&"stop", GameState.human_team, _commandable_units(), null, Vector3.ZERO)


func _has_commandable_units() -> bool:
	for u in Selection.units:
		if _is_commandable_unit(u):
			return true
	return false


func _is_commandable_unit(u: Variant) -> bool:
	return is_instance_valid(u) and u is Unit and u.team == GameState.human_team


func _commandable_units() -> Array:
	var out: Array = []
	for u in Selection.units:
		if _is_commandable_unit(u):
			out.append(u)
	return out


func _offset_for_formation(center: Vector3, u: Node) -> Vector3:
	# Spread units in a small ring so they don't pile on one waypoint.
	var idx := Selection.units.find(u)
	if idx <= 0:
		return center
	var ring := int(ceil(sqrt(float(Selection.units.size()))))
	var step := 1.5
	var col := idx % ring
	@warning_ignore("integer_division")
	var row := idx / ring
	return center + Vector3(col * step - (ring - 1) * step * 0.5, 0, row * step)


# --- Raycasts ---


func _is_over_real_gui(_pos: Vector2) -> bool:
	# Returns true if the mouse is over an actual GUI control that wants the
	# event (HUD button, panel). Returns false when over the transparent
	# SelectionBox overlay or empty viewport. Used to gate RMB commands so
	# they don't fire when the user clicks an HUD button.
	var vp := get_viewport()
	if vp == null:
		return false
	var hovered := vp.gui_get_hovered_control()
	if hovered == null:
		return false
	# SelectionBox is MOUSE_FILTER_IGNORE so it shouldn't be reported as
	# hovered, but guard anyway in case future code changes that.
	if _box != null and hovered == _box:
		return false
	return true


func _raycast_pickable(screen_pos: Vector2) -> Dictionary:
	# Mask: layer 2 (Selectable). Returns Dictionary or {}.
	return _raycast(screen_pos, 0b10)


func _raycast_ground(screen_pos: Vector2) -> Dictionary:
	# Mask: layer 1 (World).
	return _raycast(screen_pos, 0b1)


func _raycast(screen_pos: Vector2, mask: int) -> Dictionary:
	if _camera == null:
		return {}
	var space := _camera.get_world_3d().direct_space_state
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * 1000.0
	var params := PhysicsRayQueryParameters3D.create(from, to, mask)
	params.collide_with_areas = false
	params.collide_with_bodies = true
	return space.intersect_ray(params)
