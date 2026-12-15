extends RefCounted
class_name MapData
## Map schema constants, factory, and validation helpers.
##
## V1 maps are flat JSON: top-level metadata + ground decoration + players +
## objects (buildings/units/props). Validation runs before save and before
## playtest to keep bad data out of the runtime.

const SCHEMA_VERSION := 1
const MIN_MAP_SIZE := 80.0
const MAX_MAP_SIZE := 220.0
const KEEP_CLEAR_RADIUS := 18.0  # min distance between any two keeps' positions
const PROP_IDS: Array = [
	&"tree", &"rock", &"ground_patch",
	&"ulpian_castle", &"daorson_keep",
	&"palm_tree", &"pine_tree", &"dead_tree",
	&"lava_pool", &"water_pool", &"snow_patch",
	&"bone_pile", &"ruins_column", &"brass_pipe",
	&"bush", &"cactus", &"dune", &"totem_post",
]
const OBJECTIVE_KINDS: Array = [&"vision", &"income", &"morale", &"forward_base"]
const PLAYER_KINDS: Array = [&"human", &"ai"]
const MIN_UNIT_SPAWN_COUNT := 1
const MAX_UNIT_SPAWN_COUNT := 32
const CONTROL_GROUP_MIN := 1
const CONTROL_GROUP_MAX := 9


static func create_empty(id: String, display_name: String, size: Vector2) -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"id": id,
		"display_name": display_name,
		"size": [float(size.x), float(size.y)],
		"seed": 0,
		"ground": {"base_color": "#526b47", "patches": []},
		"players": [],
		"objects": []
	}


static func validate(map: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	_validate_required(map, errors)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}
	_validate_size(map, errors)
	_validate_players(map, errors)
	_validate_objects(map, errors)
	_validate_keeps(map, errors)
	_validate_building_overlaps(map, errors)
	return {"ok": errors.is_empty(), "errors": errors}


static func _validate_required(map: Dictionary, errors: Array[String]) -> void:
	for k in ["schema_version", "id", "display_name", "size", "players", "objects"]:
		if not map.has(k):
			errors.append("missing required field: %s" % k)
	if map.get("schema_version", -1) != SCHEMA_VERSION:
		errors.append("unsupported schema_version (need %d)" % SCHEMA_VERSION)
	var id_str: String = String(map.get("id", ""))
	if id_str.strip_edges().is_empty():
		errors.append("id is empty")


static func _validate_size(map: Dictionary, errors: Array[String]) -> void:
	var size: Array = map.get("size", [])
	if size.size() != 2:
		errors.append("size must be [x, z]")
		return
	var sx: float = float(size[0])
	var sz: float = float(size[1])
	if sx < MIN_MAP_SIZE or sx > MAX_MAP_SIZE:
		errors.append("size.x out of range [%d..%d]" % [int(MIN_MAP_SIZE), int(MAX_MAP_SIZE)])
	if sz < MIN_MAP_SIZE or sz > MAX_MAP_SIZE:
		errors.append("size.z out of range [%d..%d]" % [int(MIN_MAP_SIZE), int(MAX_MAP_SIZE)])


static func _validate_players(map: Dictionary, errors: Array[String]) -> void:
	var players: Array = map.get("players", [])
	var map_size_value: Variant = map.get("size", [])
	var map_size: Array = map_size_value if map_size_value is Array else []
	if players.size() < 2:
		errors.append("need at least 2 players")
	var kinds: Dictionary = {}
	var teams: Dictionary = {}
	for p in players:
		if not (p is Dictionary):
			errors.append("player entry must be a dictionary")
			continue
		var kind := StringName(String(p.get("kind", "")))
		if not (kind in PLAYER_KINDS):
			errors.append("unknown player kind: %s" % kind)
			continue
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		var team: int = int(p.get("team", 0))
		if team <= 0:
			errors.append("player team must be > 0")
		if teams.has(team):
			errors.append("duplicate team id: %d" % team)
		teams[team] = true
		var faction := StringName(String(p.get("faction", "")))
		if FactionDB.faction(faction).is_empty():
			errors.append("unknown faction: %s" % faction)
		var start: Variant = p.get("start", null)
		if start == null or not (start is Array) or start.size() < 3:
			errors.append("player team %d missing start[3]" % team)
		elif not _pos_inside_bounds(start, map_size):
			errors.append("player team %d start out of bounds: %s" % [team, str(start)])
	if int(kinds.get(&"human", 0)) != 1:
		errors.append("need exactly 1 human player")
	if int(kinds.get(&"ai", 0)) < 1:
		errors.append("need at least 1 ai player")


static func _validate_objects(map: Dictionary, errors: Array[String]) -> void:
	var size: Array = map.get("size", [140.0, 140.0])
	var objective_ids: Dictionary = {}
	for raw_obj in map.get("objects", []):
		if not (raw_obj is Dictionary):
			errors.append("object entry must be a dictionary")
			continue
		var obj: Dictionary = raw_obj as Dictionary
		var t: String = String(obj.get("type", ""))
		var id := StringName(String(obj.get("id", "")))
		match t:
			"building":
				if FactionDB.building(id).is_empty():
					errors.append("unknown building id: %s" % id)
				elif FactionDB.building(id).get("kind") == FactionDB.KIND_FORTIFICATION and absf(sin(deg_to_rad(float(obj.get("rot_y", 0.0))))) > 0.001:
					errors.append("fortification orientation is selected by ID (wall/gate or wall_ns/gate_ns): %s" % id)
			"unit":
				if FactionDB.unit(id).is_empty():
					errors.append("unknown unit id: %s" % id)
				_validate_unit_spawn_fields(obj, errors)
			"prop":
				if not (id in PROP_IDS):
					errors.append("unknown prop id: %s" % id)
			"objective":
				_validate_objective_fields(obj, objective_ids, errors)
			_:
				errors.append("unknown object type: %s" % t)
		var pos: Variant = obj.get("pos", null)
		if pos == null or not (pos is Array) or pos.size() < 3:
			errors.append("object missing pos[3]")
			continue
		if not _pos_inside_bounds(pos, size):
			errors.append("object out of bounds: %s" % str(pos))


static func _validate_objective_fields(obj: Dictionary, objective_ids: Dictionary, errors: Array[String]) -> void:
	var objective_id: String = String(obj.get("id", "")).strip_edges()
	if objective_id.is_empty():
		errors.append("objective id is empty")
	elif objective_ids.has(objective_id):
		errors.append("duplicate objective id: %s" % objective_id)
	else:
		objective_ids[objective_id] = true

	var kind: StringName = StringName(String(obj.get("kind", "")))
	if not (kind in OBJECTIVE_KINDS):
		errors.append("unknown objective kind: %s" % String(kind))

	var owner_raw: Variant = obj.get("owner_team", 0)
	if not _is_integral_number(owner_raw):
		errors.append("objective owner_team must be an integer")
	elif int(owner_raw) < 0:
		errors.append("objective owner_team must be >= 0")

	_validate_positive_number_field(obj, "capture_radius", errors, "objective capture_radius")
	_validate_positive_number_field(obj, "capture_time", errors, "objective capture_time")

	match kind:
		&"vision":
			_validate_required_positive_number_field(obj, "vision_range", errors, "vision objective vision_range")
		&"income":
			_validate_required_positive_integer_field(obj, "income_per_tick", errors, "income objective income_per_tick")
			_validate_required_positive_number_field(obj, "income_interval", errors, "income objective income_interval")
		&"morale":
			if String(obj.get("morale_kind", "")).strip_edges().is_empty():
				errors.append("morale objective morale_kind is empty")
			_validate_required_positive_number_field(obj, "morale_value", errors, "morale objective morale_value")
			_validate_required_positive_number_field(obj, "morale_duration", errors, "morale objective morale_duration")
			_validate_required_positive_number_field(obj, "morale_radius", errors, "morale objective morale_radius")
		&"forward_base":
			_validate_required_positive_number_field(obj, "vision_range", errors, "forward_base objective vision_range")
			_validate_required_positive_integer_field(obj, "income_per_tick", errors, "forward_base objective income_per_tick")
			_validate_required_positive_number_field(obj, "income_interval", errors, "forward_base objective income_interval")


static func _validate_required_positive_number_field(obj: Dictionary, field: String, errors: Array[String], label: String) -> void:
	if not obj.has(field):
		errors.append("%s is required" % label)
		return
	_validate_positive_number_field(obj, field, errors, label)


static func _validate_positive_number_field(obj: Dictionary, field: String, errors: Array[String], label: String) -> void:
	if not obj.has(field):
		return
	var raw: Variant = obj.get(field)
	if not _is_number(raw):
		errors.append("%s must be a number" % label)
	elif float(raw) <= 0.0:
		errors.append("%s must be > 0" % label)


static func _validate_required_positive_integer_field(obj: Dictionary, field: String, errors: Array[String], label: String) -> void:
	if not obj.has(field):
		errors.append("%s is required" % label)
		return
	var raw: Variant = obj.get(field)
	if not _is_integral_number(raw):
		errors.append("%s must be an integer" % label)
	elif int(raw) <= 0:
		errors.append("%s must be > 0" % label)


static func _validate_unit_spawn_fields(obj: Dictionary, errors: Array[String]) -> void:
	var count: int = MIN_UNIT_SPAWN_COUNT
	var raw_count: Variant = obj.get("count", MIN_UNIT_SPAWN_COUNT)
	if not _is_integral_number(raw_count):
		errors.append("unit spawn count must be an integer")
	else:
		count = int(raw_count)
		if count < MIN_UNIT_SPAWN_COUNT or count > MAX_UNIT_SPAWN_COUNT:
			errors.append("unit spawn count out of range [%d..%d]" % [MIN_UNIT_SPAWN_COUNT, MAX_UNIT_SPAWN_COUNT])

	var raw_group: Variant = obj.get("group", 0)
	if not _is_integral_number(raw_group):
		errors.append("unit control group must be an integer")
	else:
		var group_idx: int = int(raw_group)
		if group_idx != 0 and (group_idx < CONTROL_GROUP_MIN or group_idx > CONTROL_GROUP_MAX):
			errors.append("unit control group must be 0 or [%d..%d]" % [CONTROL_GROUP_MIN, CONTROL_GROUP_MAX])

	var raw_squad: Variant = obj.get("squad", false)
	if not (raw_squad is bool):
		errors.append("unit squad flag must be a bool")
	elif bool(raw_squad) and count <= 1:
		errors.append("squad unit spawn count must be > 1")


static func _is_integral_number(value: Variant) -> bool:
	match typeof(value):
		TYPE_INT:
			return true
		TYPE_FLOAT:
			var f: float = float(value)
			return is_equal_approx(f, float(int(f)))
	return false


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _validate_keeps(map: Dictionary, errors: Array[String]) -> void:
	var teams_with_keep: Dictionary = {}
	var keep_positions: Array = []
	for obj in map.get("objects", []):
		if String(obj.get("type", "")) != "building":
			continue
		if String(obj.get("id", "")) != "keep":
			continue
		var team: int = int(obj.get("team", 0))
		teams_with_keep[team] = true
		keep_positions.append(obj.get("pos", [0, 0, 0]))
	for p in map.get("players", []):
		var team: int = int(p.get("team", 0))
		if team > 0 and not teams_with_keep.has(team):
			errors.append("team %d has no keep" % team)
	# Keeps must be reasonably separated.
	for i in range(keep_positions.size()):
		for j in range(i + 1, keep_positions.size()):
			var a: Vector3 = _v3(keep_positions[i])
			var b: Vector3 = _v3(keep_positions[j])
			if a.distance_to(b) < KEEP_CLEAR_RADIUS:
				errors.append("keeps too close: %s vs %s" % [str(keep_positions[i]), str(keep_positions[j])])


static func _validate_building_overlaps(map: Dictionary, errors: Array[String]) -> void:
	var rects: Array = []
	for obj in map.get("objects", []):
		if String(obj.get("type", "")) != "building":
			continue
		var rect: Dictionary = _building_rect(obj)
		if rect.is_empty():
			continue
		for r in rects:
			if _rects_overlap(rect, r):
				errors.append("buildings overlap at %s and %s" % [str(rect.pos), str(r.pos)])
				break
		rects.append(rect)


static func _pos_inside_bounds(pos: Array, size: Array) -> bool:
	if pos.size() < 3 or size.size() < 2:
		return false
	var hx: float = float(size[0]) * 0.5
	var hz: float = float(size[1]) * 0.5
	var x: float = float(pos[0])
	var z: float = float(pos[2])
	return x >= -hx and x <= hx and z >= -hz and z <= hz


static func _building_rect(obj: Dictionary) -> Dictionary:
	var bdata: Dictionary = FactionDB.building(StringName(String(obj.get("id", ""))))
	if bdata.is_empty():
		return {}
	var fp: Vector2 = bdata.footprint
	var p: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	return {"pos": p, "half": Vector2(fp.x * 0.5, fp.y * 0.5)}


static func _rects_overlap(a: Dictionary, b: Dictionary) -> bool:
	var dx: float = abs(a.pos.x - b.pos.x)
	var dz: float = abs(a.pos.z - b.pos.z)
	return dx < (a.half.x + b.half.x) and dz < (a.half.y + b.half.y)


static func _v3(arr: Variant) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO
