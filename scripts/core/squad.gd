extends Node
## Squad — battalion coordinator (BFME TODO P1-1, entity layer).
##
## Units stay the simulation actors; the squad tracks membership keyed by
## Unit.squad_id (an instance tag set by the map loader, the training batch
## spawn path, or save restore), exposes aggregate state for selection/HUD,
## and frees itself when the last member dies. Squads parent under the same
## node as their first member so they free with the match world.

signal membership_changed
signal wiped(squad_id: StringName)

var squad_id: StringName = &""
var team: int = 0
var members: Array = []  # Array of Unit nodes

# "team:squad_id" -> Squad. Entries lazily dropped when their node frees;
# tags are unique per spawn so cross-match collisions cannot occur.
static var _registry: Dictionary = {}
# Monotonic serial for training-spawned squads. Deterministic under
# lockstep (both peers run the same spawn sequence); never reset — tags
# only need uniqueness, not compactness.
static var _serial: int = 0


static func next_training_tag(p_team: int) -> StringName:
	_serial += 1
	return StringName("trained_%d_%d" % [p_team, _serial])


static func assign(unit: Node) -> Node:
	if unit == null or not is_instance_valid(unit):
		return null
	var tag: StringName = unit.get("squad_id")
	if tag == &"" or not unit.is_inside_tree():
		return null
	var p_team: int = int(unit.get("team"))
	var squad: Node = lookup(p_team, tag)
	if squad == null:
		var SquadScript: GDScript = load("res://scripts/core/squad.gd")
		squad = SquadScript.new()
		squad.squad_id = tag
		squad.team = p_team
		squad.name = "Squad_%s" % String(tag)
		unit.get_parent().add_child(squad)
		squad.add_to_group("squads")
		squad.add_to_group("squad_team_%d" % p_team)
		_registry[_key(p_team, tag)] = squad
	squad.call("_add_member", unit)
	return squad


static func lookup(p_team: int, tag: StringName) -> Node:
	var key: String = _key(p_team, tag)
	var squad: Variant = _registry.get(key)
	if squad is Node and is_instance_valid(squad):
		return squad
	_registry.erase(key)
	return null


static func for_unit(unit: Node) -> Node:
	if unit == null or not is_instance_valid(unit):
		return null
	var tag: StringName = unit.get("squad_id")
	if tag == &"":
		return null
	return lookup(int(unit.get("team")), tag)


static func _key(p_team: int, tag: StringName) -> String:
	return "%d:%s" % [p_team, String(tag)]


func _add_member(unit: Node) -> void:
	if members.has(unit):
		return
	members.append(unit)
	if unit.has_signal("died") and not unit.died.is_connected(_on_member_died):
		unit.died.connect(_on_member_died)
	membership_changed.emit()


func _on_member_died(unit: Node) -> void:
	members.erase(unit)
	membership_changed.emit()
	if alive_members().is_empty():
		wiped.emit(squad_id)
		_registry.erase(_key(team, squad_id))
		queue_free()


func alive_members() -> Array:
	var out: Array = []
	for m in members:
		if m is Node and is_instance_valid(m) and not bool(m.get("dead")):
			out.append(m)
	return out


func aggregate_hp() -> Vector2i:
	var hp_sum: int = 0
	var max_sum: int = 0
	for m in alive_members():
		hp_sum += int(m.get("hp"))
		max_sum += int(m.get("max_hp"))
	return Vector2i(hp_sum, max_sum)
