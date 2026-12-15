extends Control
## Minimap
##
## Top-down 2D representation of the playable area. Drawn entirely with _draw()
## — no SubViewport, no second render pass. Reads camera bounds + group nodes
## (units, buildings) on a bounded presentation tick.
##
## Click (or drag) on the minimap recenters the camera at the corresponding
## world position. Camera bounds are clamped by the camera rig itself.
##
## Conventions:
## - Friendly team is GameState.human_team (blue dot).
## - Enemy units are red dots; neutral are grey.
## - Buildings draw as small squares tinted by team color.
## - Keeps draw larger with a white border so they stand out.
## - The current viewport rect is overlaid as a thin white quad (projected
##   from the inner Camera3D onto the y=0 plane).

const BG_COLOR := Color(0.088, 0.098, 0.070, 0.96)  # dark moss-earth ground tone
const BORDER_COLOR := Color(0.66, 0.52, 0.30, 0.95)
const INNER_BORDER_COLOR := Color(0.16, 0.13, 0.09, 1.0)
const GRID_COLOR := Color(0.38, 0.33, 0.22, 0.22)
const VIEWPORT_RECT_COLOR := Color(0.96, 0.88, 0.58, 0.95)
const FRIENDLY_COLOR := Color(0.36, 0.72, 0.96)
const ENEMY_COLOR := Color(0.94, 0.30, 0.26)
const NEUTRAL_COLOR := Color(0.62, 0.64, 0.58)
const KEEP_BORDER := Color(0.96, 0.88, 0.58, 0.95)
const TREE_COLOR := Color(0.30, 0.42, 0.22, 0.85)
const OBJECTIVE_COLOR := Color(0.96, 0.88, 0.58, 0.9)

const UNIT_DOT_RADIUS := 2.0
const BUILDING_SQUARE := 4.0
const KEEP_SQUARE := 7.0
const TREE_DOT_RADIUS := 1.6
const TREE_CACHE_INTERVAL := 3.0
const REDRAW_INTERVAL := 1.0 / 20.0

var _camera_rig: Node3D = null
var _bounds_min: Vector2 = Vector2(-60, -60)
var _bounds_max: Vector2 = Vector2(60, 60)
var _dragging: bool = false
var _tree_points: PackedVector2Array = PackedVector2Array()
var _background: Node2D
var _tree_cache_timer: float = 0.0
var _redraw_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# CanvasItem keeps its draw commands until queue_redraw(). Put the
	# static terrain on its own canvas item behind the live markers.
	_background = Node2D.new()
	_background.name = "StaticTerrain"
	_background.show_behind_parent = true
	_background.draw.connect(_draw_background)
	add_child(_background)
	resized.connect(_on_minimap_resized)
	_refresh_tree_cache()
	set_process(true)


func setup(camera_rig: Node3D) -> void:
	# Called by HUD after instantiation.
	_camera_rig = camera_rig
	if _camera_rig != null:
		# Both reads access @export Vector2 vars — typed, no inference issue.
		_bounds_min = _camera_rig.bounds_min
		_bounds_max = _camera_rig.bounds_max
	_tree_cache_timer = 0.0  # bounds changed — re-project cached trees
	if is_inside_tree():
		_refresh_tree_cache()
	if is_instance_valid(_background):
		_background.queue_redraw()
	queue_redraw()


func setup_bounds(bounds_min: Vector2, bounds_max: Vector2) -> void:
	# Used by editor / scenarios where map bounds are known but no camera
	# rig should drive panning. Leaves _camera_rig null so the camera
	# viewport overlay is skipped.
	_camera_rig = null
	_bounds_min = bounds_min
	_bounds_max = bounds_max
	_tree_cache_timer = 0.0  # bounds changed — re-project cached trees
	if is_inside_tree():
		_refresh_tree_cache()
	if is_instance_valid(_background):
		_background.queue_redraw()
	queue_redraw()


func _process(delta: float) -> void:
	# Keep the fog filter live in _draw, but bound the redraw frequency.
	# Camera dragging and resizing still redraw immediately.
	if not is_visible_in_tree():
		_tree_cache_timer = 0.0
		_redraw_timer = 0.0
		return
	_tree_cache_timer -= delta
	_redraw_timer -= delta
	if _tree_cache_timer <= 0.0:
		_tree_cache_timer = TREE_CACHE_INTERVAL
		_refresh_tree_cache()
	if _redraw_timer <= 0.0 or _dragging:
		_redraw_timer = REDRAW_INTERVAL
		queue_redraw()


func _on_minimap_resized() -> void:
	if not is_inside_tree():
		return
	_refresh_tree_cache()
	_tree_cache_timer = TREE_CACHE_INTERVAL
	_redraw_timer = 0.0
	if is_instance_valid(_background):
		_background.queue_redraw()
	queue_redraw()


func _refresh_tree_cache() -> bool:
	var next_points := PackedVector2Array()
	for n in get_tree().get_nodes_in_group(&"trees"):
		if n is Node3D:
			next_points.append(_world_to_minimap(_xz_of(n)))
	if next_points == _tree_points:
		return false
	_tree_points = next_points
	if is_instance_valid(_background):
		_background.queue_redraw()
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_pan_to(event.position)
			accept_event()
		else:
			_dragging = false
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_pan_to(event.position)
		accept_event()


func _pan_to(local_pos: Vector2) -> void:
	if _camera_rig == null:
		return
	var world: Vector2 = _minimap_to_world(local_pos)
	# Camera rig clamps internally on _translate_planar; mirror that here.
	var x: float = clamp(world.x, _bounds_min.x, _bounds_max.x)
	var z: float = clamp(world.y, _bounds_min.y, _bounds_max.y)
	_camera_rig.global_position = Vector3(x, _camera_rig.global_position.y, z)
	queue_redraw()


# --- Drawing ---


func _draw_background() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	_background.draw_rect(rect, BG_COLOR, true)
	_draw_grid(rect)
	_background.draw_rect(rect, INNER_BORDER_COLOR, false, 1.0)
	_background.draw_rect(rect.grow(-2.0), BORDER_COLOR, false, 1.5)
	for tp in _tree_points:
		_background.draw_circle(tp, TREE_DOT_RADIUS, TREE_COLOR)


func _draw() -> void:
	# Capturable objectives: gold diamonds so contested points read on
	# the map at a glance.
	for n in get_tree().get_nodes_in_group(&"map_objectives"):
		if not (n is Node3D):
			continue
		var op: Vector2 = _world_to_minimap(_xz_of(n))
		var diamond := PackedVector2Array([
			op + Vector2(0, -4), op + Vector2(4, 0), op + Vector2(0, 4), op + Vector2(-4, 0)
		])
		draw_colored_polygon(diamond, OBJECTIVE_COLOR)

	# Buildings (drawn beneath units). Skip enemies hidden by fog.
	for n in get_tree().get_nodes_in_group(&"buildings"):
		if not (n is Node3D):
			continue
		var b: Node3D = n
		if "_in_fog" in b and b._in_fog:
			continue
		var team: int = b.team if "team" in b else GameState.TEAM_NEUTRAL
		var color: Color = _team_color(team)
		var p: Vector2 = _world_to_minimap(_xz_of(b))
		var is_keep: bool = b.has_method("is_keep") and b.is_keep()
		var s: float = KEEP_SQUARE if is_keep else BUILDING_SQUARE
		var sq := Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s))
		draw_rect(sq, color, true)
		if is_keep:
			draw_rect(sq, KEEP_BORDER, false, 1.0)

	# Units. Skip enemies hidden by fog.
	for n in get_tree().get_nodes_in_group(&"units"):
		if not (n is Node3D):
			continue
		var u: Node3D = n
		if "_in_fog" in u and u._in_fog:
			continue
		var team: int = u.team if "team" in u else GameState.TEAM_NEUTRAL
		var p: Vector2 = _world_to_minimap(_xz_of(u))
		draw_circle(p, UNIT_DOT_RADIUS, _team_color(team))

	# Camera viewport rect.
	if _camera_rig != null:
		_draw_camera_rect()


func _draw_grid(rect: Rect2) -> void:
	for i in range(1, 4):
		var x: float = rect.position.x + rect.size.x * float(i) / 4.0
		var y: float = rect.position.y + rect.size.y * float(i) / 4.0
		_background.draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), GRID_COLOR, 1.0)
		_background.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), GRID_COLOR, 1.0)


func _draw_camera_rect() -> void:
	# Approximate the camera's footprint on the ground by projecting the four
	# screen corners through the camera onto the y=0 plane. The camera rig
	# exposes get_camera() returning the inner Camera3D.
	if not _camera_rig.has_method("get_camera"):
		return
	var cam: Camera3D = _camera_rig.get_camera()
	if cam == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 0 or vp_size.y <= 0:
		return
	var corners_screen: Array[Vector2] = [
		Vector2(0, 0),
		Vector2(vp_size.x, 0),
		Vector2(vp_size.x, vp_size.y),
		Vector2(0, vp_size.y),
	]
	var pts: PackedVector2Array = PackedVector2Array()
	for sp in corners_screen:
		var w: Variant = _project_to_ground(cam, sp)
		if w == null:
			return
		var w2: Vector2 = w
		pts.append(_world_to_minimap(w2))
	# Close the loop.
	pts.append(pts[0])
	for i in range(pts.size() - 1):
		draw_line(pts[i], pts[i + 1], VIEWPORT_RECT_COLOR, 1.0)


func _project_to_ground(cam: Camera3D, screen_pos: Vector2) -> Variant:
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var normal: Vector3 = cam.project_ray_normal(screen_pos)
	# Intersect with y = 0 plane. Bail if the ray is near-parallel.
	if abs(normal.y) < 0.0001:
		return null
	var t: float = -origin.y / normal.y
	if t < 0.0:
		return null
	var hit: Vector3 = origin + normal * t
	return Vector2(hit.x, hit.z)


# --- Math ---


func _xz_of(n: Node3D) -> Vector2:
	var p: Vector3 = n.global_position
	return Vector2(p.x, p.z)


func _world_to_minimap(world: Vector2) -> Vector2:
	var span: Vector2 = _bounds_max - _bounds_min
	if span.x <= 0 or span.y <= 0:
		return Vector2.ZERO
	var t: Vector2 = (world - _bounds_min) / span
	return Vector2(t.x * size.x, t.y * size.y)


func _minimap_to_world(local: Vector2) -> Vector2:
	var span: Vector2 = _bounds_max - _bounds_min
	if size.x <= 0 or size.y <= 0:
		return Vector2.ZERO
	var t: Vector2 = Vector2(local.x / size.x, local.y / size.y)
	return _bounds_min + t * span


func _team_color(team: int) -> Color:
	if team == GameState.human_team:
		return FRIENDLY_COLOR
	if team == GameState.TEAM_NEUTRAL:
		return NEUTRAL_COLOR
	return ENEMY_COLOR
