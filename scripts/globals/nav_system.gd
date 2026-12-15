extends Node
## NavigationSystem (autoload)
##
## Custom grid-based pathfinding using Godot's AStar3D. The map's
## walkable area is a square grid of CELL_SIZE quanta; obstacle
## footprints (buildings, props, etc.) disable the cells they cover
## via set_point_disabled, so adding/removing obstacles never
## requires a navmesh rebake. Paths are A* on the grid, then RDP-
## simplified so multi-cell straights collapse into single segments.
##
## Designed for a flat-ground RTS — fixes Y = 0 and operates only
## on the X/Z plane. Built per-map by NavigationSystem.build_grid().

signal grid_built

const CELL_SIZE := 1.0            # metres per grid cell — finer = better in narrow gaps
const GRID_HALF_EXTENT := 90      # cells from origin to map edge (per axis)
# Disable-area margin in cells. 0.5 gives ~0.5 m clearance from the
# collider — enough for the 0.4 m unit capsule without forcing the
# planner to carve a detour just because two buildings are placed
# next to each other (overlapping margins used to lock paths up).
const DISABLE_MARGIN_CELLS := 0.5
const Y_LEVEL := 0.0              # ground plane
const PATH_CACHE_LIMIT := 384
const PATH_CACHE_MAX_POINTS := 256
const LOS_CACHE_LIMIT := 2048
const LOS_CACHE_MIN_SPAN := 4
const PASSAGE_CACHE_LIMIT := 1024

var astar: AStar3D = null
var _disabled_keys: Dictionary = {}  # cell id -> number of owner reservations
var _owner_cells: Dictionary = {}  # local owner id -> Array[int]
var _legacy_disabled: Dictionary = {}  # preserve idempotent anonymous API
var _grid_built: bool = false
var _grid_half_x: int = 0
var _grid_half_z: int = 0
var _grid_width: int = 0
var _grid_height: int = 0
# Cached grid-only routes (including failed searches). Exact world
# endpoints are never cached, and callers receive independent copies.
var _path_cache: Dictionary = {}
var _path_cache_fifo: Array[Vector2i] = []
# Directed grid-cell segments: Bresenham tie choices need not be symmetric.
var _los_cache: Dictionary = {}
var _los_fifo: Array[Vector4i] = []
var _los_cursor: int = 0
var _los_cache_hits: int = 0
var _los_cache_misses: int = 0
var _crowd_detours: int = 0
var _crowd_rejoins: int = 0
var _crowd_replans: int = 0
var _passage_cache: Dictionary = {}
var _passage_yields: int = 0
var _passage_exits: int = 0
var _passage_shortcuts: int = 0
var _revision: int = 0
var _path_queries: int = 0
var _direct_hits: int = 0
var _cache_hits: int = 0
var _astar_searches: int = 0
var _metrics_epoch: int = 0
var _benchmark_path_timing: bool = false
var _timed_queries: int = 0
var _timed_usec: int = 0


func is_ready_for_queries() -> bool:
	return _grid_built and astar != null


func build_grid(map_half_extent_x: float = -1.0, map_half_extent_z: float = -1.0) -> void:
	# Build a fresh AStar3D grid covering the map. Caller may pass map
	# half-extents (in metres); otherwise we use GRID_HALF_EXTENT.
	astar = AStar3D.new()
	_invalidate_paths()
	reset_path_metrics()
	_disabled_keys.clear()
	_owner_cells.clear()
	_legacy_disabled.clear()
	var half_x: int = GRID_HALF_EXTENT if map_half_extent_x <= 0.0 else int(ceil(map_half_extent_x / CELL_SIZE))
	var half_z: int = GRID_HALF_EXTENT if map_half_extent_z <= 0.0 else int(ceil(map_half_extent_z / CELL_SIZE))
	var width: int = 2 * half_x + 1
	var height: int = 2 * half_z + 1
	_grid_half_x = half_x
	_grid_half_z = half_z
	_grid_width = width
	_grid_height = height
	astar.reserve_space(width * height)
	# First pass: add every point at world (x*CELL, 0, z*CELL).
	for ix in range(width):
		for iz in range(height):
			var x: float = float(ix - half_x) * CELL_SIZE
			var z: float = float(iz - half_z) * CELL_SIZE
			var id: int = _cell_id(ix, iz, height)
			astar.add_point(id, Vector3(x, Y_LEVEL, z))
	# Cardinal-only connections. Diagonal connections cause corner-cutting
	# through disabled cells (two enabled cells diagonally adjacent across a
	# disabled corner-cell would let A* clip the building corner). We drop
	# diagonals and let the LOS smoothing pass produce tangent paths instead.
	for ix in range(width):
		for iz in range(height):
			var id: int = _cell_id(ix, iz, height)
			if ix + 1 < width:
				astar.connect_points(id, _cell_id(ix + 1, iz, height))
			if iz + 1 < height:
				astar.connect_points(id, _cell_id(ix, iz + 1, height))
	_grid_built = true
	print("[nav-sys] grid built: %d points, half_extents=(%d, %d) cell=%.2f" % [
		width * height, half_x, half_z, CELL_SIZE,
	])
	grid_built.emit()


func _area_cells(centre: Vector3, fp_x: float, fp_z: float) -> Array[int]:
	var margin: float = CELL_SIZE * DISABLE_MARGIN_CELLS
	return _ids_in_rect(centre.x - fp_x * 0.5 - margin, centre.x + fp_x * 0.5 + margin,
		centre.z - fp_z * 0.5 - margin, centre.z + fp_z * 0.5 + margin)


func _refresh_cell(id: int) -> void:
	if astar != null and astar.has_point(id):
		var blocked: bool = int(_disabled_keys.get(id, 0)) > 0 or _legacy_disabled.has(id)
		if astar.is_point_disabled(id) != blocked:
			astar.set_point_disabled(id, blocked)
			_invalidate_paths()


func disable_area(centre: Vector3, fp_x: float, fp_z: float) -> void:
	if not is_ready_for_queries():
		return
	for id: int in _area_cells(centre, fp_x, fp_z):
		_legacy_disabled[id] = true
		_refresh_cell(id)


func enable_area(centre: Vector3, fp_x: float, fp_z: float) -> void:
	if not is_ready_for_queries():
		return
	for id: int in _area_cells(centre, fp_x, fp_z):
		_legacy_disabled.erase(id)
		_refresh_cell(id)


func reserve_area(owner: int, centre: Vector3, fp_x: float, fp_z: float) -> void:
	# Each building/post has its own reservation. Re-registering the same
	# owner is idempotent, even after a save restore or deferred setup.
	if owner <= 0 or not is_ready_for_queries():
		return
	var cells: Array[int] = _area_cells(centre, fp_x, fp_z)
	if _owner_cells.has(owner) and _owner_cells[owner] == cells:
		return
	release_area(owner)
	_owner_cells[owner] = cells
	for id: int in cells:
		_disabled_keys[id] = int(_disabled_keys.get(id, 0)) + 1
		_refresh_cell(id)


func release_area(owner: int) -> void:
	if not _owner_cells.has(owner):
		return
	var cells: Array = _owner_cells[owner]
	_owner_cells.erase(owner)
	for id: int in cells:
		var count: int = int(_disabled_keys.get(id, 0)) - 1
		if count <= 0:
			_disabled_keys.erase(id)
		else:
			_disabled_keys[id] = count
		_refresh_cell(id)


func area_inside_grid(centre: Vector3, fp: Vector2) -> bool:
	if not is_ready_for_queries():
		return true
	return absf(centre.x) + fp.x * 0.5 <= _grid_half_x * CELL_SIZE and absf(centre.z) + fp.y * 0.5 <= _grid_half_z * CELL_SIZE


func construction_site_clear(centre: Vector3, fp: Vector2) -> bool:
	if not is_ready_for_queries() or not area_inside_grid(centre, fp):
		return false
	var half := Vector2(maxf(0.0, fp.x * 0.5 - 0.75), maxf(0.0, fp.y * 0.5 - 0.75))
	var ids: Array[int] = _ids_in_rect(centre.x - half.x, centre.x + half.x, centre.z - half.y, centre.z + half.y)
	if ids.is_empty():
		return false
	for id: int in ids:
		if astar.is_point_disabled(id):
			return false
	return true


func path_revision() -> int:
	return _revision


func _invalidate_paths() -> void:
	_revision += 1
	_passage_cache.clear()
	if not _path_cache.is_empty():
		_path_cache.clear()
		_path_cache_fifo.clear()
	if not _los_cache.is_empty():
		_los_cache.clear()
		_los_fifo.clear()
		_los_cursor = 0


func reset_path_metrics() -> void:
	_metrics_epoch += 1
	_path_queries = 0
	_direct_hits = 0
	_cache_hits = 0
	_astar_searches = 0
	_timed_queries = 0
	_timed_usec = 0
	_los_cache_hits = 0
	_los_cache_misses = 0
	_crowd_detours = 0
	_crowd_rejoins = 0
	_crowd_replans = 0
	_passage_yields = 0
	_passage_exits = 0
	_passage_shortcuts = 0


func record_passage_exit(shortcut: bool) -> void:
	_passage_exits += 1
	if shortcut:
		_passage_shortcuts += 1


func record_passage_yield() -> void:
	_passage_yields += 1


func record_crowd_detour(reused: bool) -> void:
	_crowd_detours += 1
	if reused:
		_crowd_rejoins += 1


func record_crowd_replan() -> void:
	_crowd_replans += 1


func set_benchmark_path_timing(enabled: bool) -> void:
	_benchmark_path_timing = enabled


func path_metrics() -> Dictionary:
	return {"queries": _path_queries, "direct": _direct_hits, "cache_hits": _cache_hits,
		"astar_searches": _astar_searches, "timed_queries": _timed_queries, "timed_usec": _timed_usec, "cached_routes": _path_cache.size(), "los_cache_hits": _los_cache_hits,
		"los_cache_misses": _los_cache_misses, "crowd_detours": _crowd_detours,
		"crowd_rejoins": _crowd_rejoins, "crowd_replans": _crowd_replans,
		"passage_yields": _passage_yields, "passage_exits": _passage_exits,
		"passage_shortcuts": _passage_shortcuts, "cached_los_segments": _los_cache.size(), "revision": _revision, "epoch": _metrics_epoch}


func _nearest_walkable_id(point: Vector3) -> int:
	# Ordinary queries do not need to scan AStar's full point set.
	var cell: Vector2i = _world_to_cell(point)
	if _is_cell_walkable(cell.x, cell.y):
		return _cell_id(cell.x, cell.y, _grid_height)
	return astar.get_closest_point(Vector3(point.x, Y_LEVEL, point.z), false)


func _grid_route(from_id: int, to_id: int) -> Array[Vector3]:
	var key := Vector2i(from_id, to_id)
	if _path_cache.has(key):
		_cache_hits += 1
		var stored: Array[Vector3] = _path_cache[key]
		return stored.duplicate()
	_astar_searches += 1
	var ids: PackedInt64Array = astar.get_id_path(from_id, to_id)
	var points: Array[Vector3] = []
	for id: int in ids:
		points.append(astar.get_point_position(id))
	points = _smooth_path(points)
	if points.size() <= PATH_CACHE_MAX_POINTS:
		if _path_cache_fifo.size() >= PATH_CACHE_LIMIT:
			var oldest: Vector2i = _path_cache_fifo.pop_front()
			_path_cache.erase(oldest)
		_path_cache[key] = points.duplicate()
		_path_cache_fifo.append(key)
	return points


func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	# Keep the original interaction contract: building-centre requests
	# can terminate at the requested centre for range-based work/combat.
	return _find_path(from, to, true)


func find_walkable_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	# Ground movement must end in a walkable cell, never inside a wall.
	return _find_path(from, to, false)


func _find_path(from: Vector3, to: Vector3, allow_blocked_endpoint: bool) -> Array[Vector3]:
	if not _benchmark_path_timing:
		return _find_path_impl(from, to, allow_blocked_endpoint)
	var started: int = Time.get_ticks_usec()
	var path: Array[Vector3] = _find_path_impl(from, to, allow_blocked_endpoint)
	_timed_usec += Time.get_ticks_usec() - started
	_timed_queries += 1
	return path


func _find_path_impl(from: Vector3, to: Vector3, allow_blocked_endpoint: bool) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if not is_ready_for_queries() or not from.is_finite() or not to.is_finite():
		return result
	_path_queries += 1
	var origin := Vector3(from.x, Y_LEVEL, from.z)
	var requested := Vector3(to.x, Y_LEVEL, to.z)
	if has_line_of_sight(origin, requested):
		_direct_hits += 1
		result.append(origin)
		if origin.distance_squared_to(requested) > 0.0001:
			result.append(requested)
		return result
	var from_id: int = _nearest_walkable_id(origin)
	var to_id: int = _nearest_walkable_id(requested)
	if from_id < 0 or to_id < 0:
		return result
	result = _grid_route(from_id, to_id)
	if result.is_empty():
		return result
	# Do not modify the cached route. Append the exact requested target
	# only if it is walkable, or when an interaction explicitly needs it.
	if result[-1].distance_to(requested) > 0.1 and (allow_blocked_endpoint or has_line_of_sight(result[-1], requested)):
		result.append(requested)
	return result


# --- internals ---


func _cell_id(ix: int, iz: int, height: int) -> int:
	return ix * height + iz


func _ids_in_rect(min_x: float, max_x: float, min_z: float, max_z: float) -> Array[int]:
	# Enumerate actual cell centres, clipped to the rectangular grid.
	# Do not snap outside points onto the border or count one cell twice.
	var out: Array[int] = []
	if astar == null:
		return out
	var first_x: int = maxi(0, ceili(min_x / CELL_SIZE) + _grid_half_x)
	var last_x: int = mini(_grid_width - 1, floori(max_x / CELL_SIZE) + _grid_half_x)
	var first_z: int = maxi(0, ceili(min_z / CELL_SIZE) + _grid_half_z)
	var last_z: int = mini(_grid_height - 1, floori(max_z / CELL_SIZE) + _grid_half_z)
	for ix: int in range(first_x, last_x + 1):
		for iz: int in range(first_z, last_z + 1):
			out.append(_cell_id(ix, iz, _grid_height))
	return out


func _smooth_path(path: Array[Vector3]) -> Array[Vector3]:
	# String-pulling: walk the path and drop any waypoint whose neighbours
	# have line-of-sight through enabled cells. Produces tangent corners
	# instead of cardinal-only staircases.
	if path.size() < 3:
		return path
	# The original algorithm removed the middle waypoint on every
	# successful test, shifting the tail of the array each time. Keep
	# the same ordered tests and corners, but append committed points.
	var pts: Array[Vector3] = [path[0]]
	var anchor: int = 0
	for lookahead: int in range(2, path.size()):
		if not has_line_of_sight(path[anchor], path[lookahead]):
			anchor = lookahead - 1
			pts.append(path[anchor])
	pts.append(path[-1])
	return pts


func has_line_of_sight(from_world: Vector3, to_world: Vector3) -> bool:
	# Bresenham over the cell grid between two world positions. Returns
	# false the moment any sampled cell is disabled (or off-grid). Used
	# by the path smoother to decide whether two waypoints can be joined
	# by a straight segment.
	if not is_ready_for_queries() or not from_world.is_finite() or not to_world.is_finite():
		return false
	var from_cell: Vector2i = _world_to_cell(from_world)
	var to_cell: Vector2i = _world_to_cell(to_world)
	# The result depends only on directed endpoints and grid walkability.
	# Cheap local tests bypass the cache; exact world endpoints are never
	# reused as movement targets. Every actual grid edit clears the cache.
	if maxi(absi(to_cell.x - from_cell.x), absi(to_cell.y - from_cell.y)) < LOS_CACHE_MIN_SPAN:
		return _line_of_sight_cells(from_cell, to_cell)
	var key := Vector4i(from_cell.x, from_cell.y, to_cell.x, to_cell.y)
	if _los_cache.has(key):
		_los_cache_hits += 1
		return bool(_los_cache[key])
	_los_cache_misses += 1
	var clear: bool = _line_of_sight_cells(from_cell, to_cell)
	if _los_fifo.size() < LOS_CACHE_LIMIT:
		_los_fifo.append(key)
	else:
		_los_cache.erase(_los_fifo[_los_cursor])
		_los_fifo[_los_cursor] = key
		_los_cursor = (_los_cursor + 1) % LOS_CACHE_LIMIT
	_los_cache[key] = clear
	return clear


func _line_of_sight_cells(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	var dx: int = abs(to_cell.x - from_cell.x)
	var dz: int = abs(to_cell.y - from_cell.y)
	var sx: int = 1 if from_cell.x < to_cell.x else -1
	var sz: int = 1 if from_cell.y < to_cell.y else -1
	var err: int = dx - dz
	var cx: int = from_cell.x
	var cz: int = from_cell.y
	while true:
		if not _is_cell_walkable(cx, cz):
			return false
		if cx == to_cell.x and cz == to_cell.y:
			return true
		var e2: int = err * 2
		var step_x: bool = e2 > -dz
		var step_z: bool = e2 < dx
		# Diagonal step: also block if either cardinal neighbour we'd graze
		# is unwalkable (mirrors the corner-cutting rule from A*).
		if step_x and step_z:
			if not _is_cell_walkable(cx + sx, cz) or not _is_cell_walkable(cx, cz + sz):
				return false
		if step_x:
			err -= dz
			cx += sx
		if step_z:
			err += dx
			cz += sz
	return true


func is_narrow_passage(at: Vector3, forward: Vector3) -> bool:
	# This is a conservative steering hint, NOT a passability or
	# collision override. Only nearly cardinal travel between nearby
	# obstacles on both sides qualifies (e.g. an open gate's posts).
	if not is_ready_for_queries() or not at.is_finite() or not forward.is_finite():
		return false
	if _disabled_keys.is_empty() and _legacy_disabled.is_empty():
		return false
	var axis: int = 0 if absf(forward.x) >= absf(forward.z) else 1
	if maxf(absf(forward.x), absf(forward.z)) < 0.85:
		return false
	var cell: Vector2i = _world_to_cell(at)
	var key := Vector3i(cell.x, cell.y, axis)
	if _passage_cache.has(key):
		return bool(_passage_cache[key])
	var lateral := Vector2i(0, 1) if axis == 0 else Vector2i(1, 0)
	var narrow: bool = false
	if _is_cell_walkable(cell.x, cell.y):
		var a: Vector2i = cell + lateral
		var b: Vector2i = cell - lateral
		var a_far: Vector2i = cell + lateral * 2
		var b_far: Vector2i = cell - lateral * 2
		narrow = (not _is_cell_walkable(a.x, a.y) or not _is_cell_walkable(a_far.x, a_far.y)) and (not _is_cell_walkable(b.x, b.y) or not _is_cell_walkable(b_far.x, b_far.y))
	if _passage_cache.size() < PASSAGE_CACHE_LIMIT:
		_passage_cache[key] = narrow
	return narrow


func _world_to_cell(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		int(round(world_pos.x / CELL_SIZE)) + _grid_half_x,
		int(round(world_pos.z / CELL_SIZE)) + _grid_half_z,
	)


func _is_cell_walkable(ix: int, iz: int) -> bool:
	if ix < 0 or iz < 0 or ix >= _grid_width or iz >= _grid_height:
		return false
	var id: int = _cell_id(ix, iz, _grid_height)
	if not astar.has_point(id):
		return false
	return not astar.is_point_disabled(id)
