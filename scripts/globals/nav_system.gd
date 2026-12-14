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

var astar: AStar3D = null
var _disabled_keys: Dictionary = {}  # "x,z" → Array of (point_id, dep_count) for ref counting
var _grid_built: bool = false
var _grid_half_x: int = 0
var _grid_half_z: int = 0
var _grid_width: int = 0
var _grid_height: int = 0


func is_ready_for_queries() -> bool:
	return _grid_built and astar != null


func build_grid(map_half_extent_x: float = -1.0, map_half_extent_z: float = -1.0) -> void:
	# Build a fresh AStar3D grid covering the map. Caller may pass map
	# half-extents (in metres); otherwise we use GRID_HALF_EXTENT.
	astar = AStar3D.new()
	_disabled_keys.clear()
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
			var id: int = _cell_id(ix, iz, width)
			astar.add_point(id, Vector3(x, Y_LEVEL, z))
	# Cardinal-only connections. Diagonal connections cause corner-cutting
	# through disabled cells (two enabled cells diagonally adjacent across a
	# disabled corner-cell would let A* clip the building corner). We drop
	# diagonals and let the LOS smoothing pass produce tangent paths instead.
	for ix in range(width):
		for iz in range(height):
			var id: int = _cell_id(ix, iz, width)
			if ix + 1 < width:
				astar.connect_points(id, _cell_id(ix + 1, iz, width))
			if iz + 1 < height:
				astar.connect_points(id, _cell_id(ix, iz + 1, width))
	_grid_built = true
	print("[nav-sys] grid built: %d points, half_extents=(%d, %d) cell=%.2f" % [
		width * height, half_x, half_z, CELL_SIZE,
	])
	grid_built.emit()


func disable_area(centre: Vector3, fp_x: float, fp_z: float) -> void:
	# Disable every grid cell whose centre falls inside a rectangle of
	# size (fp_x, fp_z) centred on `centre`. Used by buildings on
	# placement / construction complete. Idempotent — repeated calls
	# leave cells in the same "disabled" state.
	if not is_ready_for_queries():
		return
	var margin: float = CELL_SIZE * DISABLE_MARGIN_CELLS
	var min_x: float = centre.x - fp_x * 0.5 - margin
	var max_x: float = centre.x + fp_x * 0.5 + margin
	var min_z: float = centre.z - fp_z * 0.5 - margin
	var max_z: float = centre.z + fp_z * 0.5 + margin
	for id in _ids_in_rect(min_x, max_x, min_z, max_z):
		astar.set_point_disabled(id, true)


func enable_area(centre: Vector3, fp_x: float, fp_z: float) -> void:
	# Re-enable cells in a rectangle. Used when a building is destroyed.
	if not is_ready_for_queries():
		return
	var margin: float = CELL_SIZE * 0.5
	var min_x: float = centre.x - fp_x * 0.5 - margin
	var max_x: float = centre.x + fp_x * 0.5 + margin
	var min_z: float = centre.z - fp_z * 0.5 - margin
	var max_z: float = centre.z + fp_z * 0.5 + margin
	for id in _ids_in_rect(min_x, max_x, min_z, max_z):
		astar.set_point_disabled(id, false)


func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	if not is_ready_for_queries():
		return []
	# Snap to the nearest ENABLED cell on both ends so we can plan even
	# when the unit is standing inside a disabled footprint (just
	# finished construction, building dropped on top of it, etc) or
	# the destination click landed on an obstacle.
	var from_id: int = astar.get_closest_point(Vector3(from.x, Y_LEVEL, from.z), false)
	var to_id: int = astar.get_closest_point(Vector3(to.x, Y_LEVEL, to.z), false)
	if from_id == -1 or to_id == -1:
		return []
	var ids: PackedInt64Array = astar.get_id_path(from_id, to_id)
	if ids.is_empty():
		return []
	var pts: Array[Vector3] = []
	for id in ids:
		pts.append(astar.get_point_position(id))
	# Stamp the actual click destination on the tail so the unit
	# completes the move past the final grid-aligned cell.
	if pts.size() > 0 and pts[pts.size() - 1].distance_to(Vector3(to.x, Y_LEVEL, to.z)) > 0.1:
		pts.append(Vector3(to.x, Y_LEVEL, to.z))
	return _smooth_path(pts)


# --- internals ---


func _cell_id(ix: int, iz: int, width: int) -> int:
	return ix * width + iz


func _ids_in_rect(min_x: float, max_x: float, min_z: float, max_z: float) -> Array[int]:
	# AStar3D doesn't expose a "find points in AABB" query, so we walk
	# the discrete cell range covered by the rectangle and look up
	# their ids via get_closest_point at each cell centre. Cheaper than
	# brute-forcing every point.
	var out: Array[int] = []
	if astar == null:
		return out
	var x: float = floor(min_x / CELL_SIZE) * CELL_SIZE
	while x <= max_x + 0.001:
		var z: float = floor(min_z / CELL_SIZE) * CELL_SIZE
		while z <= max_z + 0.001:
			var id: int = astar.get_closest_point(Vector3(x, Y_LEVEL, z), true)
			if id != -1:
				out.append(id)
			z += CELL_SIZE
		x += CELL_SIZE
	return out


func _smooth_path(path: Array[Vector3]) -> Array[Vector3]:
	# String-pulling: walk the path and drop any waypoint whose neighbours
	# have line-of-sight through enabled cells. Produces tangent corners
	# instead of cardinal-only staircases.
	if path.size() < 3:
		return path
	var pts: Array[Vector3] = path.duplicate()
	var i: int = 0
	while i < pts.size() - 2:
		if has_line_of_sight(pts[i], pts[i + 2]):
			pts.remove_at(i + 1)
		else:
			i += 1
	return pts


func has_line_of_sight(from_world: Vector3, to_world: Vector3) -> bool:
	# Bresenham over the cell grid between two world positions. Returns
	# false the moment any sampled cell is disabled (or off-grid). Used
	# by the path smoother to decide whether two waypoints can be joined
	# by a straight segment.
	if not is_ready_for_queries():
		return false
	var from_cell: Vector2i = _world_to_cell(from_world)
	var to_cell: Vector2i = _world_to_cell(to_world)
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


func _world_to_cell(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		int(round(world_pos.x / CELL_SIZE)) + _grid_half_x,
		int(round(world_pos.z / CELL_SIZE)) + _grid_half_z,
	)


func _is_cell_walkable(ix: int, iz: int) -> bool:
	if ix < 0 or iz < 0 or ix >= _grid_width or iz >= _grid_height:
		return false
	var id: int = _cell_id(ix, iz, _grid_width)
	if not astar.has_point(id):
		return false
	return not astar.is_point_disabled(id)
