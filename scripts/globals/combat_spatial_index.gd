extends Node
## Incremental broad phase for combat. Cells contain actor centres on
## the XZ plane; the original callers still perform exact 3D distance
## tests, eligibility checks and damage. No simulation ticks or timers.
const CELL_SIZE := 8.0
const MAX_QUERY_CELLS := 144
const SMALL_GROUP := 8
const MAX_EMPTY_QUERIES := 128
const MAX_COORD := 1000000.0

# group -> {"cells": {Vector2i: {instance_id: Node3D}}, "count": int}
var _groups: Dictionary = {}
# instance_id -> {"group": StringName, "cell": Vector2i}
var _actors: Dictionary = {}
var _queries: int = 0
var _candidates: int = 0
var _full_scan: int = 0
var _fallbacks: int = 0
var _cell_changes: int = 0
var _empty_cache_hits: int = 0
var _cell_probes: int = 0
var _bucket_snapshot_hits: int = 0
var _bucket_snapshot_builds: int = 0
var _melee_distribution_checks: int = 0
var _melee_redirects: int = 0
var _melee_approach_checks: int = 0
var _melee_approach_planned: int = 0
var _ranged_approach_checks: int = 0
var _ranged_approach_planned: int = 0
var _ranged_screened_approaches: int = 0
var _siege_approach_checks: int = 0
var _ram_approach_planned: int = 0
var _catapult_approach_planned: int = 0
var _epoch: int = 0


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


static func _usable(point: Vector3) -> bool:
	return point.is_finite() and absf(point.x) <= MAX_COORD and absf(point.z) <= MAX_COORD


func reset_metrics() -> void:
	# Actor membership follows tree lifetime, not GameState.reset_match:
	# old actors may still be leaving the tree when a match is reset.
	_queries = 0
	_candidates = 0
	_full_scan = 0
	_fallbacks = 0
	_cell_changes = 0
	_empty_cache_hits = 0
	_cell_probes = 0
	_bucket_snapshot_hits = 0
	_bucket_snapshot_builds = 0
	_melee_distribution_checks = 0
	_melee_redirects = 0
	_melee_approach_checks = 0
	_melee_approach_planned = 0
	_ranged_approach_checks = 0
	_ranged_approach_planned = 0
	_ranged_screened_approaches = 0
	_siege_approach_checks = 0
	_ram_approach_planned = 0
	_catapult_approach_planned = 0
	_epoch += 1


func metrics() -> Dictionary:
	return {"queries": _queries, "candidates": _candidates, "full_scan": _full_scan,
		"fallbacks": _fallbacks, "cell_changes": _cell_changes, "empty_cache_hits": _empty_cache_hits,
		"cell_probes": _cell_probes, "bucket_snapshot_hits": _bucket_snapshot_hits,
		"bucket_snapshot_builds": _bucket_snapshot_builds, "melee_distribution_checks": _melee_distribution_checks,
		"melee_redirects": _melee_redirects, "melee_approach_checks": _melee_approach_checks,
		"melee_approach_planned": _melee_approach_planned, "ranged_approach_checks": _ranged_approach_checks,
		"ranged_approach_planned": _ranged_approach_planned, "ranged_screened_approaches": _ranged_screened_approaches, "siege_approach_checks": _siege_approach_checks,
		"ram_approach_planned": _ram_approach_planned, "catapult_approach_planned": _catapult_approach_planned, "epoch": _epoch}


func record_melee_distribution() -> void:
	_melee_distribution_checks += 1


func record_melee_redirect() -> void:
	_melee_redirects += 1


func record_melee_approach(planned: bool) -> void:
	_melee_approach_checks += 1
	if planned:
		_melee_approach_planned += 1


func record_ranged_approach(planned: bool, screened: bool) -> void:
	_ranged_approach_checks += 1
	if planned:
		_ranged_approach_planned += 1
		if screened:
			_ranged_screened_approaches += 1


func record_siege_approach(kind: StringName, planned: bool) -> void:
	_siege_approach_checks += 1
	if planned:
		if kind == &"ram":
			_ram_approach_planned += 1
		elif kind == &"catapult":
			_catapult_approach_planned += 1


func tracked_count() -> int:
	return _actors.size()


func sync_actor(actor: Node3D, group: StringName) -> void:
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return
	var id: int = actor.get_instance_id()
	var point: Vector3 = actor.global_position
	if not _usable(point) or not actor.is_in_group(group):
		unregister_actor(actor)
		return
	var cell: Vector2i = _cell(point)
	if _actors.has(id):
		var prior: Dictionary = _actors[id]
		if prior["group"] == group and prior["cell"] == cell:
			return # no allocation or bucket mutation within a cell
		_remove(id, prior)
	_cell_changes += 1
	if not _groups.has(group):
		_groups[group] = {"cells": {}, "count": 0, "empty_queries": {}, "bucket_snapshots": {}}
	var record: Dictionary = _groups[group]
	var cells: Dictionary = record["cells"]
	if not cells.has(cell):
		# Only a newly occupied cell can invalidate a cached empty rectangle.
		var empty_queries: Dictionary = record["empty_queries"]
		empty_queries.clear()
		cells[cell] = {}
	var bucket: Dictionary = cells[cell]
	bucket[id] = actor
	# Invalidate only the cell whose membership changed, not its neighbours.
	record["bucket_snapshots"].erase(cell)
	record["count"] = int(record["count"]) + 1
	_actors[id] = {"group": group, "cell": cell}


func unregister_actor(actor: Node3D) -> void:
	if not is_instance_valid(actor):
		return
	var id: int = actor.get_instance_id()
	if _actors.has(id):
		_remove(id, _actors[id])


func _remove(id: int, prior: Dictionary) -> void:
	var group: StringName = prior["group"]
	var cell: Vector2i = prior["cell"]
	var record: Dictionary = _groups[group]
	var cells: Dictionary = record["cells"]
	var bucket: Dictionary = cells[cell]
	bucket.erase(id)
	record["bucket_snapshots"].erase(cell)
	if bucket.is_empty():
		cells.erase(cell)
	record["count"] = int(record["count"]) - 1
	if int(record["count"]) <= 0:
		_groups.erase(group)
	_actors.erase(id)


func _fallback(group: StringName) -> Array[Node]:
	var all_nodes: Array[Node] = get_tree().get_nodes_in_group(group)
	_fallbacks += 1
	_candidates += all_nodes.size()
	return all_nodes


func _bucket_members(record: Dictionary, cell: Vector2i, bucket: Dictionary) -> Array:
	# Cache membership only. Each query still validates actors and checks
	# their live positions. There is at most one list per occupied cell,
	# and movement within a cell does not invalidate it.
	var snapshots: Dictionary = record["bucket_snapshots"]
	if snapshots.has(cell):
		_bucket_snapshot_hits += 1
		return snapshots[cell]
	var members: Array = bucket.values()
	members.make_read_only()
	snapshots[cell] = members
	_bucket_snapshot_builds += 1
	return members


func candidates(group: StringName, at: Vector3, radius: float, ordered: bool = true) -> Array[Node]:
	# Return a superset of the radius, not a new definition of attack
	# range. Callers retain their original < or <= distance semantics.
	_queries += 1
	var total: int = get_tree().get_node_count_in_group(group)
	_full_scan += total
	var result: Array[Node] = []
	if total <= 0 or radius < 0.0 or is_nan(radius) or not _usable(at):
		return result
	# Small groups are cheaper to scan directly. Also preserve support
	# for unregistered scene/group members, very large radius powers,
	# and invalid/unbounded coordinates without scanning enormous grids.
	var record: Dictionary = _groups.get(group, {})
	if total <= SMALL_GROUP or int(record.get("count", -1)) != total or not is_finite(radius) or radius > CELL_SIZE * 6.0:
		return _fallback(group)
	var minimum: Vector2i = _cell(at - Vector3(radius, 0.0, radius))
	var maximum: Vector2i = _cell(at + Vector3(radius, 0.0, radius))
	var width: int = maximum.x - minimum.x + 1
	var height: int = maximum.y - minimum.y + 1
	if width * height > MAX_QUERY_CELLS:
		return _fallback(group)
	var cells: Dictionary = record["cells"]
	var empty_queries: Dictionary = record["empty_queries"]
	var query_key := Vector4i(minimum.x, minimum.y, maximum.x, maximum.y)
	# Cache only empty cell rectangles, never distances or target identities.
	# Same-cell movement cannot make an empty rectangle nonempty.
	if empty_queries.has(query_key):
		_empty_cache_hits += 1
		return result
	for x: int in range(minimum.x, maximum.x + 1):
		for z: int in range(minimum.y, maximum.y + 1):
			var cell := Vector2i(x, z)
			_cell_probes += 1
			if not cells.has(cell):
				continue
			var bucket: Dictionary = cells[cell]
			for actor in _bucket_members(record, cell, bucket):
				if not is_instance_valid(actor) or not actor.is_inside_tree() or not actor.is_in_group(group):
					return _fallback(group)
				result.append(actor)
	# Side effects (e.g. splash and death hooks) retain scene-tree order.
	# For nearest searches the caller uses an explicit scene-order tie
	# break instead of sorting every candidate.
	if ordered and result.size() > 1:
		result.sort_custom(func(a: Node, b: Node) -> bool: return b.is_greater_than(a))
	if result.is_empty() and empty_queries.size() < MAX_EMPTY_QUERIES:
		empty_queries[query_key] = true
	_candidates += result.size()
	return result


static func earlier(candidate: Node, current: Node) -> bool:
	return is_instance_valid(candidate) and is_instance_valid(current) and candidate != current and current.is_greater_than(candidate)
