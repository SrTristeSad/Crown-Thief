extends Node
## Selection (autoload)
##
## Tracks the player's current selection. Units (multi) OR a single building
## (mutually exclusive). HUD subscribes to selection_changed.

signal selection_changed
signal order_indicators_changed

var units: Array = []          # Array of Unit nodes
var building: Object = null    # single Building node, or null
var _building_was_selected: bool = false
# Control groups: idx 1..9 -> Array of Unit refs. Buildings are excluded.
var groups: Dictionary = {}
# Local UI preference. Explicitly serialized in movement commands only.
var command_formation: StringName = &"classic"
var show_order_indicators: bool = true:
	set(value):
		if show_order_indicators == value:
			return
		show_order_indicators = value
		order_indicators_changed.emit()


func clear() -> void:
	_clear_selection(true)


func _clear_selection(emit_changed: bool) -> void:
	for u in units:
		if is_instance_valid(u) and u.has_method("set_selected"):
			u.set_selected(false)
	if building != null and is_instance_valid(building) and building.has_method("set_selected"):
		building.set_selected(false)
	units.clear()
	building = null
	_building_was_selected = false
	if emit_changed:
		_emit_selection_changed()


func select_units(new_units: Array) -> void:
	_clear_selection(false)
	for u in new_units:
		if is_instance_valid(u):
			units.append(u)
			if u.has_method("set_selected"):
				u.set_selected(true)
	_emit_selection_changed()


func add_units(new_units: Array) -> void:
	if building != null:
		# can't mix building + units
		_clear_selection(false)
	for u in new_units:
		if is_instance_valid(u) and not units.has(u):
			units.append(u)
			if u.has_method("set_selected"):
				u.set_selected(true)
	_emit_selection_changed()


func select_building(b: Object) -> void:
	_clear_selection(false)
	if b == null or not is_instance_valid(b):
		_building_was_selected = false
		_emit_selection_changed()
		return
	building = b
	_building_was_selected = true
	if b.has_method("set_selected"):
		b.set_selected(true)
	_emit_selection_changed()


func has_units() -> bool:
	for u in units:
		if _is_available_unit(u):
			return true
	return false


func has_building() -> bool:
	return building != null and _is_available_building(building)


func prune_invalid() -> bool:
	var changed := _compact_building(false)
	changed = _compact_units(false) or changed
	if changed:
		_emit_selection_changed()
	return changed


func _compact_building(emit_changed: bool) -> bool:
	if building == null:
		if _building_was_selected:
			_building_was_selected = false
			if emit_changed:
				_emit_selection_changed()
			return true
		return false
	if building != null and not _is_available_building(building):
		if is_instance_valid(building) and building.has_method("set_selected"):
			building.set_selected(false)
		building = null
		_building_was_selected = false
		if emit_changed:
			_emit_selection_changed()
		return true
	return false


func _compact_units(emit_changed: bool = true) -> bool:
	# HUD calls this every frame. Allocate a replacement only when an
	# invalid entry actually appears; preserve order and signal semantics.
	var live: Array = []
	var changed: bool = false
	for i: int in range(units.size()):
		var u: Variant = units[i]
		if _is_available_unit(u):
			if changed:
				live.append(u)
		else:
			if not changed:
				live = units.slice(0, i)
				changed = true
			if is_instance_valid(u) and u.has_method("set_selected"):
				u.set_selected(false)
	if changed:
		units = live
		if emit_changed:
			_emit_selection_changed()
	return changed


func _emit_selection_changed() -> void:
	selection_changed.emit()


func assign_group(idx: int) -> void:
	if idx < 1 or idx > 9:
		return
	var snap: Array = []
	for u in units:
		if _is_control_group_unit(u):
			snap.append(u)
	groups[idx] = snap


func live_group_units(idx: int) -> Array:
	var live: Array = []
	for u in groups.get(idx, []):
		if _is_control_group_unit(u) and not live.has(u):
			live.append(u)
	return live


func recall_group(idx: int, additive: bool) -> void:
	if not groups.has(idx):
		return
	var live: Array = live_group_units(idx)
	groups[idx] = live  # prune dead refs in-place
	if live.is_empty():
		return
	if additive:
		add_units(live)
	else:
		select_units(live)


func _is_available_unit(u: Variant) -> bool:
	if not is_instance_valid(u):
		return false
	if not (u is Unit):
		return false
	if u.state == Unit.STATE_DEAD:
		return false
	if _is_hidden_enemy(u):
		return false
	return true


func _is_available_building(b: Variant) -> bool:
	if not is_instance_valid(b):
		return false
	if "dead" in b and b.dead:
		return false
	if _is_hidden_enemy(b):
		return false
	return true


func _is_control_group_unit(u: Variant) -> bool:
	return _is_available_unit(u) and u.team == GameState.human_team


func _is_hidden_enemy(obj: Variant) -> bool:
	if not is_instance_valid(obj):
		return false
	if not ("_in_fog" in obj and obj._in_fog):
		return false
	if "team" in obj:
		return obj.team != GameState.human_team
	return true
