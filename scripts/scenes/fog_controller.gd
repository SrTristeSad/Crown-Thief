extends Node
class_name FogController
## FogController
##
## Single-player fog of war. From the human player's perspective, enemy units
## and buildings are hidden (mesh + collision layer) unless any friendly is
## within its vision_range. AI bypasses fog — its decision-making reads unit
## refs directly, so this only affects what the human sees and can click.

const TICK_INTERVAL := 0.2
const VISION_CELL_SIZE := 24.0
const MAX_INDEXED_RANGE := 64.0
const MAX_INDEXED_COORD := 1000000.0
const SMALL_VISION_GROUP := 8

# Vision range per source (meters).
const VISION_UNIT_DEFAULT := 18.0
const VISION_UNIT_HERO := 22.0
const VISION_UNIT_BUILDER := 14.0
const VISION_BUILDING_KEEP := 30.0
const VISION_BUILDING_DEFENSE_BONUS := 4.0  # added to tower's effective range
const VISION_BUILDING_PRODUCER := 22.0
const VISION_BUILDING_ECONOMY := 16.0
const VISION_BUILDING_DEFAULT := 18.0

@export var human_team: int = 1

var _t: float = 0.0
var _revealed_enemy_base_ids: Dictionary = {}
var _coverage_key: Array[Vector4i] = []
var _coverage_cache: Dictionary = {}
var _coverage_rebuilds: int = 0


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_INTERVAL
	_update()


func _update() -> void:
	var enemy_team: int = GameState.enemy_team_of(human_team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return
	# Snapshot friendlies and their vision ranges once per tick.
	var friendlies_pos: PackedVector3Array = PackedVector3Array()
	var friendlies_range: PackedFloat32Array = PackedFloat32Array()
	_collect_friendlies(human_team, friendlies_pos, friendlies_range)
	var coverage: Dictionary = _coverage_for_snapshot(friendlies_pos, friendlies_range)
	# Update enemy units.
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		_apply(n, friendlies_pos, friendlies_range, coverage)
	# Update enemy buildings.
	for n in get_tree().get_nodes_in_group("buildings_team_%d" % enemy_team):
		_apply(n, friendlies_pos, friendlies_range, coverage)


func _collect_friendlies(team: int, out_pos: PackedVector3Array, out_range: PackedFloat32Array) -> void:
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if "dead" in n and n.dead:
			continue
		if n is Unit and n.state == Unit.STATE_DEAD:
			continue
		out_pos.append(n.global_position)
		out_range.append(_unit_vision(n))
	for n in get_tree().get_nodes_in_group("buildings_team_%d" % team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if "dead" in n and n.dead:
			continue
		out_pos.append(n.global_position)
		out_range.append(_building_vision(n))
	for n in get_tree().get_nodes_in_group("vision_markers_team_%d" % team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		out_pos.append(n.global_position)
		out_range.append(float(n.get_meta("vision_range", 0.0)))


func _unit_vision(u: Node) -> float:
	var vision: float = VISION_UNIT_DEFAULT
	if u is Unit:
		var unit_node: Unit = u
		if unit_node.has_method("can_build") and unit_node.can_build():
			vision = VISION_UNIT_BUILDER
		elif unit_node.has_method("is_hero") and unit_node.is_hero():
			vision = VISION_UNIT_HERO
		if unit_node.has_method("get_effective_vision_range"):
			return unit_node.get_effective_vision_range(vision)
	return vision


func _building_vision(b: Node) -> float:
	if b is Building:
		var bld: Building = b
		if bld.is_keep():
			return VISION_BUILDING_KEEP
		if bld.is_defense():
			return bld.get_effective_range() + VISION_BUILDING_DEFENSE_BONUS
		if bld.is_producer():
			return VISION_BUILDING_PRODUCER
		if bld.is_economy():
			return VISION_BUILDING_ECONOMY
	return VISION_BUILDING_DEFAULT


# Build conservative XZ coverage from each source's actual range.
# A target still needs the original exact 3D distance comparison.
static func _indexable(point: Vector3) -> bool:
	return point.is_finite() and absf(point.x) <= MAX_INDEXED_COORD and absf(point.z) <= MAX_INDEXED_COORD


static func _vision_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / VISION_CELL_SIZE), floori(point.z / VISION_CELL_SIZE))


# The index stores source indices, not exact coordinates. An ordered
# list of conservative cell rectangles fully describes its contents.
# Fresh positions and ranges are still used for every 3D vision test.
static func _coverage_signature(positions: PackedVector3Array, ranges: PackedFloat32Array) -> Array[Vector4i]:
	var signature: Array[Vector4i] = []
	if positions.size() <= SMALL_VISION_GROUP:
		return signature
	signature.resize(positions.size())
	for i: int in range(positions.size()):
		var point: Vector3 = positions[i]
		var radius: float = ranges[i]
		if not _indexable(point) or not is_finite(radius) or radius < 0.0 or radius > MAX_INDEXED_RANGE:
			# Inverted rectangle represents a full-scan fallback source.
			signature[i] = Vector4i(1, 1, 0, 0)
			continue
		var extent := Vector3(radius + 0.125, 0.0, radius + 0.125)
		var lo: Vector2i = _vision_cell(point - extent)
		var hi: Vector2i = _vision_cell(point + extent)
		signature[i] = Vector4i(lo.x, lo.y, hi.x, hi.y)
	return signature


static func _coverage_from_signature(signature: Array[Vector4i]) -> Dictionary:
	if signature.is_empty():
		return {}
	var cells: Dictionary = {}
	var fallback: Array[int] = []
	for i: int in range(signature.size()):
		var bounds: Vector4i = signature[i]
		if bounds.x > bounds.z or bounds.y > bounds.w:
			fallback.append(i)
			continue
		for x: int in range(bounds.x, bounds.z + 1):
			for z: int in range(bounds.y, bounds.w + 1):
				var key := Vector2i(x, z)
				if not cells.has(key):
					cells[key] = []
				cells[key].append(i)
	return {"cells": cells, "fallback": fallback}


static func _build_coverage(positions: PackedVector3Array, ranges: PackedFloat32Array) -> Dictionary:
	return _coverage_from_signature(_coverage_signature(positions, ranges))


func _coverage_for_snapshot(positions: PackedVector3Array, ranges: PackedFloat32Array) -> Dictionary:
	var signature: Array[Vector4i] = _coverage_signature(positions, ranges)
	if signature != _coverage_key:
		_coverage_key = signature
		_coverage_cache = _coverage_from_signature(signature)
		_coverage_rebuilds += 1
	return _coverage_cache


static func _within_vision(point: Vector3, positions: PackedVector3Array, ranges: PackedFloat32Array, coverage: Dictionary) -> bool:
	if coverage.is_empty() or not _indexable(point):
		for i: int in range(positions.size()):
			if positions[i].distance_to(point) <= ranges[i]:
				return true
		return false
	var cells: Dictionary = coverage["cells"]
	for i: int in cells.get(_vision_cell(point), []):
		if positions[i].distance_to(point) <= ranges[i]:
			return true
	for i: int in coverage["fallback"]:
		if positions[i].distance_to(point) <= ranges[i]:
			return true
	return false


func _apply(node: Node, friendlies_pos: PackedVector3Array, friendlies_range: PackedFloat32Array, coverage: Dictionary = {}) -> void:
	if not is_instance_valid(node) or not (node is Node3D):
		return
	if not node.has_method("set_fog_visible"):
		return
	var pos: Vector3 = node.global_position
	var visible_now: bool = _within_vision(pos, friendlies_pos, friendlies_range, coverage)
	if visible_now and node.has_method("is_camouflaged_from_team") and node.is_camouflaged_from_team(human_team):
		visible_now = false
	node.set_fog_visible(visible_now)
	if visible_now:
		_register_enemy_base_reveal(node)


func _register_enemy_base_reveal(node: Node) -> void:
	if not (node is Building):
		return
	var building: Building = node
	if building.team == human_team or not building.is_keep():
		return
	var instance_id: int = int(building.get_instance_id())
	if bool(_revealed_enemy_base_ids.get(instance_id, false)):
		return
	_revealed_enemy_base_ids[instance_id] = true
	if has_node("/root/AudioDirector"):
		AudioDirector.on_fog_enemy_base_revealed(building.get_faction_id())
