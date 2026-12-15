extends StaticBody3D
class_name Building
## Base building. Static, has HP, can be selected. Subtypes:
##   - economy: worker harvest source
##   - producer: trains units (queue + rally point)
##   - keep: lose-condition target + can train builders/heroes

signal died(building: Building)
signal build_progress(ratio: float)
signal build_complete
signal queue_changed

const SquadScript: GDScript = preload("res://scripts/core/squad.gd")
const CrownArtScript = preload("res://scripts/data/crown_art.gd")
const CrownWorkyardScript = preload("res://scripts/maps/crown_workyard.gd")
const CrownFortScript = preload("res://scripts/maps/crown_fortifications.gd")
const CrownBarrierScript = preload("res://scripts/maps/crown_barriers.gd")
const CrownArrowFx = preload("res://scripts/scenes/arrow_projectile_fx.gd")
const BuildCompleteFxScript: Script = preload("res://scripts/scenes/build_complete_fx.gd")

@export var building_id: StringName = &""
@export var team: int = 0

var data: Dictionary = {}
var hp: int = 1
var max_hp: int = 1
var dead: bool = false
var _combat_index_group: StringName = &""
var selected: bool = false

# Construction state
var under_construction: bool = true
var build_time_left: float = 0.0
# BFME-style stepped visual rise. Build progress is bucketed into
# CONSTRUCTION_STAGES quanta so the building visibly grows in
# discrete chunks rather than smoothly lerping. RISE_LERP_SPEED
# controls how fast we settle into the next bucket.
const CONSTRUCTION_STAGES := 5
const RISE_LERP_SPEED := 6.0

# Navmesh rebake debounce. Several buildings completing in rapid
# succession would otherwise schedule N back-to-back bakes (each one a
# full mesh regen on a worker thread). One bake per ~NAVMESH_REBAKE_DELAY
# is plenty — agents query the latest mesh when their path is re-planned.
const NAVMESH_REBAKE_DELAY := 0.4
static var _navmesh_rebake_scheduled: bool = false

# Production queue (producer-only)
var queue: Array[StringName] = []
# Squad tag per queue entry (parallel to `queue`). Batch-trained entries
# share one tag so the spawned members form a Squad; single spawns are &"".
var queue_squad_tags: Array[StringName] = []
var current_train_left: float = 0.0
var upgrading_producer: bool = false
var producer_upgrade_left: float = 0.0
var _producer_upgrade_target: StringName = &""
var researching_tech: bool = false
var tech_research_left: float = 0.0
var _tech_research_target: StringName = &""
var _train_speed_buffs: Array = []

var rally_point: Vector3 = Vector3.ZERO
var has_rally: bool = false

var _visual_root: Node3D
var _crown_workyard: Node3D = null
var _crown_ballista: Node3D = null
var gate_open: bool = false
var _gate_leaf: Node3D = null
var _gate_post_ids: Array[int] = []
var _nav_obstacle: NavigationObstacle3D = null
var _visual_materials: Array[StandardMaterial3D] = []
var _visual_base_colors: Array[Color] = []
var _mesh: MeshInstance3D
var _ring: MeshInstance3D
var _hpbar_bg: MeshInstance3D
var _hpbar_fg: MeshInstance3D
var _build_ring: MeshInstance3D
var _shape: CollisionShape3D
var _assigned_harvesters: Array = []

# Cache of faction model PackedScenes keyed by "<faction>/<building>". Loading
# the .blend once per resource path keeps Godot's import cache hot and avoids
# re-resolving on every building placement.
static var _faction_model_cache: Dictionary = {}
const VISUAL_GEOMETRY_CACHE_LIMIT := 256
static var _box_geometry: Dictionary = {}
static var _ring_geometry: Dictionary = {}
static var _health_background: QuadMesh
var _hpbar_last_ratio: float = -1.0


static func _faction_model_packed(faction_id: StringName, visual_id: StringName) -> PackedScene:
	if faction_id == &"" or visual_id == &"":
		return null
	var key: String = "%s/%s" % [faction_id, visual_id]
	if _faction_model_cache.has(key):
		return _faction_model_cache[key]
	var path: String = "res://assets/factions/%s/buildings/%s.blend" % [faction_id, visual_id]
	if not ResourceLoader.exists(path):
		_faction_model_cache[key] = null
		return null
	var packed: PackedScene = load(path)
	_faction_model_cache[key] = packed
	return packed


func setup(p_building_id: StringName, p_team: int, instant: bool = false) -> void:
	building_id = p_building_id
	team = p_team
	data = FactionDB.building(building_id)
	if not data.is_empty():
		max_hp = get_effective_max_hp()
		# starts at low HP while under construction; reaches max at completion
		@warning_ignore("integer_division")
		var build_start_hp: int = max_hp / 10
		hp = max(1, build_start_hp)
	if instant:
		under_construction = false
		hp = max_hp
		build_time_left = 0.0
	else:
		under_construction = data.build_time > 0.0
		build_time_left = data.build_time


func apply_builder_build_speed(multiplier: float) -> void:
	if not under_construction or multiplier <= 0.0:
		return
	var total_time: float = max(0.001, float(data.get("build_time", build_time_left)))
	var remaining_ratio: float = clampf(build_time_left / total_time, 0.0, 1.0)
	data = data.duplicate(true)
	data["build_time"] = max(0.001, total_time / multiplier)
	build_time_left = float(data.get("build_time", total_time)) * remaining_ratio


func _ready() -> void:
	if data.is_empty():
		data = FactionDB.building(building_id)
		if not data.is_empty() and max_hp <= 1:
			max_hp = get_effective_max_hp()
			hp = max_hp
			under_construction = false
	if data.is_empty():
		push_error("Building has no data: %s" % building_id)
		return

	_setup_collision()
	_setup_visuals()
	_setup_hpbar()
	_setup_build_ring()

	add_to_group("buildings")
	add_to_group("buildings_team_%d" % team)
	_enable_combat_index()
	if data.kind == FactionDB.KIND_KEEP:
		add_to_group("keeps")
		add_to_group("keep_team_%d" % team)

	# Default rally point a few units in front of the building
	rally_point = global_position + Vector3(0, 0, 4)

	# Tell the AStar3D nav grid that this building's footprint is now
	# impassable. Deferred to next frame so global_position is set first
	# (map spawn does add_child before assigning position).
	if NavSystem != null and not data.is_empty():
		call_deferred(&"_register_nav_obstacle")

	var p = GameState.get_player(team)
	if p != null:
		p.add_building(self)
	refresh_effective_max_hp()
	var command_bus := get_node_or_null("/root/CommandBus")
	if command_bus != null and command_bus.has_method("register_node"):
		command_bus.register_node(self, &"building")


func _setup_collision() -> void:
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	var fp: Vector2 = data.footprint
	box.size = Vector3(fp.x, 4.0, fp.y)
	_shape.shape = box
	_shape.position.y = 2.0
	add_child(_shape)
	collision_layer = 0b11  # World + Selectable
	if team == GameState.TEAM_KINGDOM:
		collision_layer |= 0b10000  # BuildingsTeam1
	elif team == GameState.TEAM_HORDE:
		collision_layer |= 0b100000  # BuildingsTeam2
	collision_mask = 0

	# Nav obstacle — both feeds the navigation mesh bake (so paths route
	# around the building) and contributes to runtime velocity-avoidance
	# (so agents already in transit don't ram the wall). Dynamic-only
	# avoidance is not enough on its own: it nudges velocity but the
	# planned path still goes straight through the obstacle, and units
	# get stuck against the wall when the avoidance vector can't escape.
	# Per-building bakes are debounced via _request_navmesh_rebake().
	var nav_obstacle := NavigationObstacle3D.new()
	_nav_obstacle = nav_obstacle
	var bldg_height: float = 6.0 if data.kind == FactionDB.KIND_KEEP else (4.0 if data.kind == FactionDB.KIND_PRODUCER else (7.0 if data.kind == FactionDB.KIND_DEFENSE else 3.0))
	nav_obstacle.radius = max(fp.x, fp.y) * 0.55  # bounding-circle approx
	nav_obstacle.height = bldg_height
	nav_obstacle.position.y = bldg_height * 0.5
	nav_obstacle.affect_navigation_mesh = true
	nav_obstacle.avoidance_enabled = true
	add_child(nav_obstacle)
	if is_gate():
		# The main body remains selectable when open. Two permanent posts
		# have their own world-only colliders and path reservations.
		for side: float in [-1.0, 1.0]:
			var post := StaticBody3D.new()
			post.name = "GatePostLeft" if side < 0.0 else "GatePostRight"
			post.collision_layer = 1
			post.collision_mask = 0
			post.position = CrownBarrierScript.post_offset(building_id, side)
			var shape := CollisionShape3D.new()
			var post_box := BoxShape3D.new()
			var post_fp: Vector2 = CrownBarrierScript.post_footprint(building_id)
			post_box.size = Vector3(post_fp.x, CrownBarrierScript.POST_SIZE.y, post_fp.y)
			shape.shape = post_box
			shape.position.y = CrownBarrierScript.POST_SIZE.y * 0.5 + CrownBarrierScript.FOUNDATION
			post.add_child(shape)
			add_child(post)
			_gate_post_ids.append(post.get_instance_id())


func _setup_visuals() -> void:
	var fp: Vector2 = data.footprint
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)
	# Start the visual root squashed flat if the building is going to be
	# constructed — the BFME-style stepped rise in _construction_tick
	# inflates scale.y back to 1.0 in 20% buckets.
	if under_construction:
		_visual_root.scale.y = 0.001

	var fac: Dictionary = FactionDB.faction_for_team(team)
	var base_color: Color = fac.color if not fac.is_empty() else Color(0.7, 0.7, 0.7)
	var stone_color := base_color.darkened(0.24)
	var wall_color := base_color.darkened(0.06)
	var wood_color := Color(0.38, 0.26, 0.15)
	var roof_color := base_color.darkened(0.38)
	var gold_color := Color(0.92, 0.74, 0.30)
	var asset_profile: Dictionary = _faction_asset_profile()

	_add_box_mesh(_visual_root, "Foundation", Color(0.18, 0.16, 0.13), Vector3.ZERO, Vector3(fp.x, 0.22, fp.y))
	if is_fortification():
		var barrier: Node3D = CrownBarrierScript.build(building_id, GameState.team_overlay_color(team))
		_visual_root.add_child(barrier)
		_gate_leaf = barrier.get_node_or_null("GateLeaf") as Node3D
		_update_gate_visual()
		if under_construction:
			_apply_construction_look(true)
		return

	var visual_id: StringName = FactionDB.base_producer_for(building_id)
	var faction_visual_id: StringName = get_faction_id()
	var glb_instance: Node3D = CrownFortScript.build(faction_visual_id, visual_id, fp)
	if glb_instance == null:
		glb_instance = CrownArtScript.building_model(faction_visual_id, visual_id, fp)
	if glb_instance == null:
		var glb_packed: PackedScene = _faction_model_packed(faction_visual_id, visual_id)
		if glb_packed != null:
			glb_instance = glb_packed.instantiate()
	if glb_instance != null:
		_visual_root.add_child(glb_instance)
		glb_instance.name = "FactionModel"
		if visual_id == &"tower":
			var bounds: AABB = CrownArtScript.mesh_bounds(glb_instance)
			_tier_mark = _add_box_mesh(_visual_root, "TierMark", gold_color, Vector3(0, maxf(0.8, bounds.end.y - 1.35), bounds.position.z - 0.035), Vector3(0.22, 0.66, 0.05))
			_refresh_tier_mark()
			_crown_ballista = glb_instance.get_node_or_null("BallistaPivot") as Node3D
		if glb_instance.has_meta("crown_art"):
			_add_team_overlay(fp)
		_add_faction_sigil_plate(asset_profile, fp, gold_color)
		if bool(data.get("producer_upgrade", false)):
			_add_box_mesh(_visual_root, "UpgradeCrest", gold_color.lightened(0.18), Vector3(0, 3.35, -fp.y * 0.34), Vector3(0.70, 0.42, 0.10))
			_add_box_mesh(_visual_root, "UpgradeSpire", gold_color.darkened(0.10), Vector3(0, 3.78, -fp.y * 0.34), Vector3(0.18, 0.70, 0.10))
			_add_faction_producer_marker(asset_profile, fp)
		_add_box_mesh(_visual_root, "TeamTrim", base_color.lightened(0.18), Vector3(0, 0.82, -fp.y * 0.43), Vector3(fp.x * 0.68, 0.16, 0.12))
		_setup_workyard(visual_id, fp)
		if under_construction or upgrading_producer:
			_apply_construction_look(true)
		return
	match visual_id:
		&"keep":
			_build_keep_visual(fp, stone_color, wall_color, roof_color, gold_color)
		&"farm":
			_build_farm_visual(fp, wall_color, wood_color, roof_color, gold_color)
		&"mine":
			_build_mine_visual(fp, wall_color, wood_color, roof_color, gold_color)
		&"barracks":
			_build_barracks_visual(fp, wall_color, wood_color, roof_color, gold_color)
		&"archery":
			_build_archery_visual(fp, wall_color, wood_color, roof_color, gold_color)
		&"stable":
			_build_stable_visual(fp, wall_color, wood_color, roof_color, gold_color)
		&"siege_workshop":
			_build_siege_workshop_visual(fp, stone_color, wood_color, roof_color)
		&"tower":
			_build_tower_visual(fp, stone_color, wall_color, roof_color, gold_color)
		_:
			_mesh = _add_box_mesh(_visual_root, "MainHall", wall_color, Vector3(0, 1.35, 0), Vector3(fp.x * 0.80, 2.7, fp.y * 0.80))

	_add_faction_sigil_plate(asset_profile, fp, gold_color)
	if bool(data.get("producer_upgrade", false)):
		_add_box_mesh(_visual_root, "UpgradeCrest", gold_color.lightened(0.18), Vector3(0, 3.35, -fp.y * 0.34), Vector3(0.70, 0.42, 0.10))
		_add_box_mesh(_visual_root, "UpgradeSpire", gold_color.darkened(0.10), Vector3(0, 3.78, -fp.y * 0.34), Vector3(0.18, 0.70, 0.10))
		_add_faction_producer_marker(asset_profile, fp)
	_add_box_mesh(_visual_root, "TeamTrim", base_color.lightened(0.18), Vector3(0, 0.82, -fp.y * 0.43), Vector3(fp.x * 0.68, 0.16, 0.12))
	_add_team_overlay(fp)
	_setup_workyard(visual_id, fp)
	if under_construction or upgrading_producer:
		_apply_construction_look(true)


func _setup_workyard(role: StringName, footprint: Vector2) -> void:
	_crown_workyard = CrownWorkyardScript.build(_visual_root, footprint, role)
	if _crown_workyard != null:
		_crown_workyard.visible = not (under_construction or upgrading_producer)


func _add_faction_sigil_plate(profile: Dictionary, fp: Vector2, fallback_color: Color) -> void:
	if profile.is_empty():
		return
	var charge := Color(String(profile.get("charge", "#e8e0cf")))
	var field := Color(String(profile.get("field", "#303030")))
	var plate := Node3D.new()
	plate.name = "FactionSigilPlate"
	_visual_root.add_child(plate)
	_add_box_mesh(plate, "SigilBackplate", field.darkened(0.12), Vector3(0, 1.75, -fp.y * 0.45), Vector3(0.76, 0.54, 0.08))
	_add_box_mesh(plate, "SigilCharge", charge if charge.a > 0.0 else fallback_color, Vector3(0, 1.75, -fp.y * 0.47), Vector3(0.42, 0.26, 0.08))


func _add_faction_producer_marker(profile: Dictionary, fp: Vector2) -> void:
	if profile.is_empty():
		return
	var marker_name: String = String(profile.get("producer_marker", "FactionProducerMark"))
	var marker := Node3D.new()
	marker.name = "FactionProducerMarker"
	_visual_root.add_child(marker)
	var charge := Color(String(profile.get("charge", "#e8e0cf")))
	var accent := Color(String(profile.get("accent", "#d0c0a0")))
	var field := Color(String(profile.get("field", "#303030")))
	var z: float = -fp.y * 0.34
	match marker_name:
		"CouncilSpireMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.22, z), Vector3(0.32, 0.82, 0.12))
			_add_box_mesh(marker, "CouncilSpireCrossbar", accent, Vector3(0, 4.54, z), Vector3(0.78, 0.12, 0.12))
		"BoneForgeMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.18, z), Vector3(0.22, 0.92, 0.12), Vector3(0, 0, 20))
			_add_box_mesh(marker, "BoneForgeFork", charge.darkened(0.2), Vector3(0.24, 4.32, z), Vector3(0.18, 0.54, 0.12), Vector3(0, 0, -20))
		"GreenheartSpireMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.16, z), Vector3(0.16, 0.94, 0.12))
			_add_box_mesh(marker, "GreenheartLeaf", accent, Vector3(0.25, 4.38, z), Vector3(0.42, 0.16, 0.12), Vector3(0, 0, 25))
		"ReliquaryPyreMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.20, z), Vector3(0.62, 0.12, 0.12))
			_add_box_mesh(marker, "ReliquaryPyreStem", accent, Vector3(0, 4.20, z), Vector3(0.14, 0.82, 0.12))
		"WindDiscMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.24, z), Vector3(0.58, 0.58, 0.12))
			_add_box_mesh(marker, "WindDiscCore", field, Vector3(0, 4.24, z - 0.02), Vector3(0.28, 0.28, 0.13))
		"RuneforgeAntlerMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.22, z), Vector3(0.14, 0.86, 0.12))
			_add_box_mesh(marker, "RuneforgeAntlerLeft", accent, Vector3(-0.22, 4.42, z), Vector3(0.44, 0.12, 0.12), Vector3(0, 0, -25))
			_add_box_mesh(marker, "RuneforgeAntlerRight", accent, Vector3(0.22, 4.42, z), Vector3(0.44, 0.12, 0.12), Vector3(0, 0, 25))
		"SteamworksCogMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.24, z), Vector3(0.62, 0.62, 0.12))
			_add_box_mesh(marker, "SteamworksCogCore", field, Vector3(0, 4.24, z - 0.02), Vector3(0.30, 0.30, 0.13))
			_add_box_mesh(marker, "SteamworksCogTooth", charge.darkened(0.18), Vector3(0, 4.64, z), Vector3(0.18, 0.20, 0.12))
		"ElderTotemMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.20, z), Vector3(0.28, 0.62, 0.12))
			_add_box_mesh(marker, "ElderTotemTop", accent, Vector3(0, 4.58, z), Vector3(0.52, 0.14, 0.12))
		_:
			_add_box_mesh(marker, marker_name, charge, Vector3(0, 4.20, z), Vector3(0.42, 0.42, 0.12))


func _add_team_overlay(fp: Vector2) -> void:
	var color: Color = GameState.team_overlay_color(team)
	var front_z: float = -fp.y * 0.48
	_add_box_mesh(_visual_root, "TeamOverlay", color, Vector3(0, 1.10, front_z), Vector3(fp.x * 0.76, 0.14, 0.10))
	_add_box_mesh(_visual_root, "TeamOverlayFlag", color.lightened(0.18), Vector3(fp.x * 0.34, 2.42, front_z), Vector3(0.18, 0.92, 0.10))


func _faction_asset_profile() -> Dictionary:
	return FactionDB.faction_asset_for_team(team)


func _apply_construction_look(active: bool) -> void:
	if is_instance_valid(_crown_workyard):
		_crown_workyard.visible = not active
	for i in range(_visual_materials.size()):
		var mat: StandardMaterial3D = _visual_materials[i]
		if mat == null:
			continue
		var base: Color = _visual_base_colors[i]
		if active:
			mat.albedo_color = base.darkened(0.42)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = 0.72
		else:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			mat.albedo_color = base


func _build_keep_visual(fp: Vector2, stone_color: Color, wall_color: Color, roof_color: Color, gold_color: Color) -> void:
	_mesh = _add_box_mesh(_visual_root, "MainTower", wall_color, Vector3(0, 2.65, 0), Vector3(fp.x * 0.52, 5.3, fp.y * 0.52))
	_add_box_mesh(_visual_root, "Battlement", stone_color.lightened(0.12), Vector3(0, 5.45, 0), Vector3(fp.x * 0.68, 0.36, fp.y * 0.68))
	_add_box_mesh(_visual_root, "Gate", Color(0.12, 0.08, 0.05), Vector3(0, 0.82, -fp.y * 0.29), Vector3(1.20, 1.35, 0.16))
	_add_box_mesh(_visual_root, "Banner", gold_color, Vector3(0, 3.55, -fp.y * 0.36), Vector3(0.42, 1.05, 0.08))
	var corner_offset := Vector2(fp.x * 0.34, fp.y * 0.34)
	for idx in range(4):
		var sx := -1.0 if idx < 2 else 1.0
		var sz := -1.0 if idx % 2 == 0 else 1.0
		_add_box_mesh(_visual_root, "CornerTower%d" % idx, stone_color, Vector3(corner_offset.x * sx, 2.0, corner_offset.y * sz), Vector3(0.82, 4.0, 0.82))
		_add_box_mesh(_visual_root, "TowerCap%d" % idx, roof_color, Vector3(corner_offset.x * sx, 4.18, corner_offset.y * sz), Vector3(1.02, 0.36, 1.02))


func _build_farm_visual(fp: Vector2, wall_color: Color, wood_color: Color, roof_color: Color, gold_color: Color) -> void:
	_mesh = _add_box_mesh(_visual_root, "Farmhouse", wall_color.lightened(0.20), Vector3(-0.42, 1.05, -0.25), Vector3(1.35, 1.75, 1.05))
	_add_box_mesh(_visual_root, "Roof", roof_color, Vector3(-0.42, 2.08, -0.25), Vector3(1.58, 0.38, 1.24))
	_add_box_mesh(_visual_root, "FieldA", Color(0.36, 0.48, 0.18), Vector3(0.62, 0.16, 0.56), Vector3(1.10, 0.08, 0.62))
	_add_box_mesh(_visual_root, "FieldB", Color(0.48, 0.42, 0.18), Vector3(0.62, 0.18, -0.64), Vector3(1.10, 0.08, 0.54))
	_add_box_mesh(_visual_root, "Silo", wood_color.lightened(0.18), Vector3(0.72, 0.88, -0.02), Vector3(0.42, 1.45, 0.42))
	_add_box_mesh(_visual_root, "SiloCap", gold_color.darkened(0.12), Vector3(0.72, 1.68, -0.02), Vector3(0.54, 0.22, 0.54))


func _build_mine_visual(fp: Vector2, wall_color: Color, wood_color: Color, roof_color: Color, gold_color: Color) -> void:
	_mesh = _add_box_mesh(_visual_root, "MineShaft", wall_color.darkened(0.18), Vector3(-0.18, 0.98, -0.15), Vector3(1.35, 1.55, 1.10))
	_add_box_mesh(_visual_root, "ShaftMouth", Color(0.05, 0.04, 0.035), Vector3(-0.18, 0.78, -0.72), Vector3(0.92, 0.88, 0.14))
	_add_box_mesh(_visual_root, "OrePile", gold_color.darkened(0.05), Vector3(0.72, 0.34, 0.55), Vector3(0.72, 0.42, 0.62))
	_add_box_mesh(_visual_root, "Crane", wood_color, Vector3(0.72, 1.35, -0.15), Vector3(0.12, 2.10, 0.12))
	_add_box_mesh(_visual_root, "CraneArm", wood_color.lightened(0.12), Vector3(0.36, 2.18, -0.15), Vector3(0.88, 0.12, 0.12))
	_add_box_mesh(_visual_root, "MineRoof", roof_color.darkened(0.12), Vector3(-0.18, 1.86, -0.15), Vector3(1.54, 0.28, 1.28))


func _build_barracks_visual(fp: Vector2, wall_color: Color, wood_color: Color, roof_color: Color, gold_color: Color) -> void:
	_mesh = _add_box_mesh(_visual_root, "MainHall", wall_color, Vector3(0, 1.45, 0), Vector3(fp.x * 0.70, 2.55, fp.y * 0.56))
	_add_box_mesh(_visual_root, "Roof", roof_color, Vector3(0, 2.88, 0), Vector3(fp.x * 0.82, 0.42, fp.y * 0.66))
	_add_box_mesh(_visual_root, "TrainingYard", Color(0.22, 0.20, 0.16), Vector3(0, 0.18, -fp.y * 0.36), Vector3(fp.x * 0.62, 0.08, fp.y * 0.22))
	_add_box_mesh(_visual_root, "WeaponRack", wood_color, Vector3(fp.x * 0.28, 0.92, -fp.y * 0.36), Vector3(0.18, 1.15, 0.18))
	_add_box_mesh(_visual_root, "RackWeapons", Color(0.72, 0.74, 0.70), Vector3(fp.x * 0.28, 1.20, -fp.y * 0.36), Vector3(0.66, 0.10, 0.10))
	_add_box_mesh(_visual_root, "Banner", gold_color, Vector3(-fp.x * 0.31, 2.05, -fp.y * 0.28), Vector3(0.32, 0.80, 0.08))


func _build_archery_visual(fp: Vector2, wall_color: Color, wood_color: Color, roof_color: Color, gold_color: Color) -> void:
	_mesh = _add_box_mesh(_visual_root, "RangeWall", wall_color.lightened(0.08), Vector3(0, 1.18, 0.22), Vector3(fp.x * 0.78, 2.00, fp.y * 0.34))
	_add_box_mesh(_visual_root, "Awning", roof_color, Vector3(0, 2.32, 0.22), Vector3(fp.x * 0.88, 0.28, fp.y * 0.44))
	_add_box_mesh(_visual_root, "Target", Color(0.86, 0.78, 0.58), Vector3(-fp.x * 0.22, 0.82, -fp.y * 0.34), Vector3(0.62, 0.62, 0.10))
	_add_box_mesh(_visual_root, "TargetMark", gold_color.darkened(0.15), Vector3(-fp.x * 0.22, 0.82, -fp.y * 0.40), Vector3(0.24, 0.24, 0.07))
	_add_box_mesh(_visual_root, "BowRack", wood_color, Vector3(fp.x * 0.25, 0.82, -fp.y * 0.32), Vector3(0.16, 1.20, 0.16))
	_add_box_mesh(_visual_root, "RackBows", wood_color.lightened(0.25), Vector3(fp.x * 0.25, 1.10, -fp.y * 0.32), Vector3(0.70, 0.10, 0.10))


func _build_stable_visual(fp: Vector2, wall_color: Color, wood_color: Color, roof_color: Color, gold_color: Color) -> void:
	_mesh = _add_box_mesh(_visual_root, "StableHall", wall_color.darkened(0.06), Vector3(0, 1.35, 0), Vector3(fp.x * 0.76, 2.25, fp.y * 0.62))
	_add_box_mesh(_visual_root, "Roof", roof_color, Vector3(0, 2.62, 0), Vector3(fp.x * 0.88, 0.38, fp.y * 0.72))
	_add_box_mesh(_visual_root, "Stall", wood_color, Vector3(-fp.x * 0.20, 0.78, -fp.y * 0.38), Vector3(0.16, 1.18, 0.66))
	_add_box_mesh(_visual_root, "StallRail", wood_color.lightened(0.12), Vector3(0, 1.10, -fp.y * 0.38), Vector3(fp.x * 0.58, 0.14, 0.12))
	_add_box_mesh(_visual_root, "HayBale", gold_color.darkened(0.20), Vector3(fp.x * 0.26, 0.36, -fp.y * 0.35), Vector3(0.62, 0.42, 0.42))
	_add_box_mesh(_visual_root, "WaterTrough", Color(0.18, 0.24, 0.28), Vector3(fp.x * 0.28, 0.32, 0.30), Vector3(0.68, 0.28, 0.32))


func _build_siege_workshop_visual(fp: Vector2, stone_color: Color, wood_color: Color, roof_color: Color) -> void:
	# Open-front timber workshop, with a distinct assembly bay.
	_mesh = _add_box_mesh(_visual_root, "WorkshopBack", stone_color, Vector3(0, 1.15, fp.y * 0.30), Vector3(fp.x * 0.76, 2.1, 0.30))
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.08, 0.30]:
			_add_box_mesh(_visual_root, "WorkshopPost", wood_color, Vector3(x * fp.x * 0.35, 1.30, z * fp.y), Vector3(0.24, 2.4, 0.24))
	_add_box_mesh(_visual_root, "WorkshopRoofL", roof_color, Vector3(-fp.x * 0.20, 2.78, fp.y * 0.12), Vector3(fp.x * 0.45, 0.20, fp.y * 0.56), Vector3(0, 0, 16))
	_add_box_mesh(_visual_root, "WorkshopRoofR", roof_color, Vector3(fp.x * 0.20, 2.78, fp.y * 0.12), Vector3(fp.x * 0.45, 0.20, fp.y * 0.56), Vector3(0, 0, -16))
	_add_box_mesh(_visual_root, "AssemblyFloor", wood_color.darkened(0.20), Vector3(0, 0.15, -fp.y * 0.14), Vector3(fp.x * 0.52, 0.08, fp.y * 0.50))
	_add_box_mesh(_visual_root, "AssemblyBeam", wood_color.lightened(0.18), Vector3(0, 0.39, fp.y * 0.15), Vector3(fp.x * 0.56, 0.22, 0.28))


func _build_tower_visual(fp: Vector2, stone_color: Color, wall_color: Color, roof_color: Color, gold_color: Color) -> void:
	# Tall narrow stone tower with crenellations and a tier mark.
	_mesh = _add_box_mesh(_visual_root, "Shaft", stone_color, Vector3(0, 3.0, 0), Vector3(fp.x * 0.46, 6.0, fp.y * 0.46))
	_add_box_mesh(_visual_root, "Base", wall_color.darkened(0.18), Vector3(0, 0.55, 0), Vector3(fp.x * 0.66, 1.10, fp.y * 0.66))
	_add_box_mesh(_visual_root, "Battlement", stone_color.lightened(0.18), Vector3(0, 6.18, 0), Vector3(fp.x * 0.62, 0.42, fp.y * 0.62))
	_add_box_mesh(_visual_root, "Roof", roof_color, Vector3(0, 6.68, 0), Vector3(fp.x * 0.36, 0.50, fp.y * 0.36))
	_tier_mark = _add_box_mesh(_visual_root, "TierMark", gold_color, Vector3(0, 6.95, fp.y * 0.18), Vector3(0.22, 0.66, 0.05))
	_refresh_tier_mark()


const TIER_MARK_COLORS: Array = [
	Color(0.92, 0.74, 0.30),   # T1 — gold
	Color(0.85, 0.85, 0.90),   # T2 — silver
	Color(0.95, 0.30, 0.20),   # T3 — red
]


func _refresh_tier_mark() -> void:
	if _tier_mark == null:
		return
	var mat: StandardMaterial3D = _tier_mark.material_override
	if mat == null:
		return
	var idx: int = clamp(tier - 1, 0, TIER_MARK_COLORS.size() - 1)
	mat.albedo_color = TIER_MARK_COLORS[idx]
	# Scale the mark so it grows with tier (clear at-a-glance read).
	var scale_y: float = 1.0 + 0.35 * float(tier - 1)
	_tier_mark.scale = Vector3(1.0, scale_y, 1.0)


# Share only immutable geometry. Construction tint and tower tier
# materials remain individual to each building.
static func _shared_box_geometry(size: Vector3) -> BoxMesh:
	if _box_geometry.has(size):
		return _box_geometry[size]
	var mesh := BoxMesh.new()
	mesh.size = size
	if _box_geometry.size() < VISUAL_GEOMETRY_CACHE_LIMIT:
		_box_geometry[size] = mesh
	return mesh


static func _shared_ring_geometry(inner: float, outer: float) -> TorusMesh:
	var key := Vector2(inner, outer)
	if _ring_geometry.has(key):
		return _ring_geometry[key]
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	if _ring_geometry.size() < VISUAL_GEOMETRY_CACHE_LIMIT:
		_ring_geometry[key] = mesh
	return mesh


static func _shared_health_background() -> QuadMesh:
	if _health_background == null:
		_health_background = QuadMesh.new()
		_health_background.size = Vector2(2.5, 0.18)
	return _health_background


func _add_box_mesh(parent: Node3D, node_name: String, color: Color, pos: Vector3, size: Vector3, rot_degrees: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh: BoxMesh = _shared_box_geometry(size)
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot_degrees
	var mat := _make_model_material(color)
	node.material_override = mat
	_visual_materials.append(mat)
	_visual_base_colors.append(color)
	parent.add_child(node)
	return node


func _make_model_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat


func _setup_hpbar() -> void:
	_hpbar_last_ratio = -1.0
	_ring = MeshInstance3D.new()
	var fp: Vector2 = data.footprint
	var extent: float = maxf(fp.x, fp.y)
	_ring.mesh = _shared_ring_geometry(extent * 0.55, extent * 0.62)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.2, 1.0, 0.2)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = ring_mat
	_ring.position.y = 0.05
	_ring.visible = false
	add_child(_ring)

	_hpbar_bg = MeshInstance3D.new()
	_hpbar_bg.mesh = _shared_health_background()
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.1, 0.1, 0.1)
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.no_depth_test = true
	_hpbar_bg.material_override = bg_mat
	var top_y := 6.5 if data.kind == FactionDB.KIND_KEEP else (7.5 if data.kind == FactionDB.KIND_DEFENSE else 4.5)
	if is_fortification():
		top_y = 5.1 if is_gate() else 3.15
	_hpbar_bg.position.y = top_y
	add_child(_hpbar_bg)

	_hpbar_fg = MeshInstance3D.new()
	var fg := QuadMesh.new()
	fg.size = Vector2(2.4, 0.14)
	_hpbar_fg.mesh = fg
	var fg_mat := StandardMaterial3D.new()
	fg_mat.albedo_color = Color(0.2, 1.0, 0.2)
	fg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fg_mat.no_depth_test = true
	_hpbar_fg.material_override = fg_mat
	_hpbar_fg.position.y = top_y
	_hpbar_fg.position.z = 0.001
	add_child(_hpbar_fg)


func _setup_build_ring() -> void:
	# Construction progress ring above the building
	_build_ring = MeshInstance3D.new()
	var fp: Vector2 = data.footprint
	var extent: float = maxf(fp.x, fp.y)
	_build_ring.mesh = _shared_ring_geometry(extent * 0.4, extent * 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.85, 0.3)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_build_ring.material_override = mat
	_build_ring.position.y = 0.2
	_build_ring.visible = under_construction
	add_child(_build_ring)


func _physics_process(delta: float) -> void:
	if dead:
		return
	if _simulation_paused_for_lan():
		return
	_tick_train_speed_buffs(delta)
	if under_construction:
		_construction_tick(delta)
		return
	if upgrading_producer:
		_producer_upgrade_tick(delta)
		_update_hpbar()
		return
	if researching_tech:
		_tech_research_tick(delta)
		_update_hpbar()
		return
	if data.kind == FactionDB.KIND_PRODUCER or data.kind == FactionDB.KIND_KEEP:
		_producer_tick(delta)
	elif data.kind == FactionDB.KIND_DEFENSE:
		_tower_tick(delta)
	_update_hpbar()


func _construction_tick(delta: float) -> void:
	build_time_left = max(0.0, build_time_left - delta)
	var ratio := 1.0 - (build_time_left / float(data.build_time))
	hp = int(round(lerp(float(max_hp) / 10.0, float(max_hp), ratio)))
	build_progress.emit(ratio)
	# Animate build ring shrinking as it completes.
	if _build_ring != null:
		_build_ring.scale = Vector3.ONE * lerp(1.2, 0.2, ratio)
	# BFME-style stepped reveal: bucket the progress into discrete
	# 1/CONSTRUCTION_STAGES quanta and lerp toward the bucket's height.
	# Result: building visibly grows in N stages instead of a smooth ramp.
	if _visual_root != null:
		var stage: int = clampi(int(floor(ratio * float(CONSTRUCTION_STAGES))) + 1,
			1, CONSTRUCTION_STAGES)
		var target_y: float = max(0.001, float(stage) / float(CONSTRUCTION_STAGES))
		_visual_root.scale.y = lerpf(_visual_root.scale.y, target_y, delta * RISE_LERP_SPEED)
	if build_time_left <= 0.0:
		under_construction = false
		hp = max_hp
		_apply_construction_look(false)
		if _visual_root != null:
			_visual_root.scale.y = 1.0
		if _build_ring != null:
			_build_ring.visible = false
		if is_visible_in_tree() and not _in_fog:
			BuildCompleteFxScript.spawn(_effect_parent(), global_position, data.footprint, GameState.team_overlay_color(team))
		build_complete.emit()
		if has_node("/root/AudioDirector"):
			AudioDirector.on_building_complete(get_faction_id(), building_id)
		GameState.notify_building_completed(team, building_id)
		_request_navmesh_rebake()


func _request_navmesh_rebake() -> void:
	if _navmesh_rebake_scheduled:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	_navmesh_rebake_scheduled = true
	var scene: Node = tree.current_scene
	tree.create_timer(NAVMESH_REBAKE_DELAY, false, true).timeout.connect(
		func() -> void:
			_navmesh_rebake_scheduled = false
			if scene == null or not is_instance_valid(scene):
				return
			var region: NavigationRegion3D = _find_navigation_region(scene)
			if region == null:
				return
			if region.is_baking():
				# A threaded bake outlives the debounce window when several
				# buildings finish in sequence — re-arm instead of erroring.
				_request_navmesh_rebake()
				return
			region.bake_navigation_mesh(true)
	)


static func _find_navigation_region(root: Node) -> NavigationRegion3D:
	if root == null:
		return null
	for child in root.get_children():
		if child is NavigationRegion3D:
			return child
		var nested: NavigationRegion3D = _find_navigation_region(child)
		if nested != null:
			return nested
	return null


func _effect_parent() -> Node:
	if get_tree().current_scene != null:
		return get_tree().current_scene
	var parent_node: Node = get_parent()
	if parent_node != null:
		return parent_node
	return get_tree().root


func _simulation_paused_for_lan() -> bool:
	return has_node("/root/MultiplayerState") and not MultiplayerState.can_advance_simulation()


var _gold_accum: float = 0.0

# Fog-of-war state (mirrors Unit).
var _in_fog: bool = false
var _fog_layer_cache: int = 0

# Tower combat state (KIND_DEFENSE only).
var _tower_target: Node3D = null
var _tower_cd_left: float = 0.0
var tier: int = 1
const TIER_MAX := 3
# Index by (tier - 1).
const TIER_DMG_MULT: Array = [1.0, 1.8, 3.0]
const TIER_RANGE_MULT: Array = [1.0, 1.15, 1.30]
const TIER_HP_MULT: Array = [1.0, 1.5, 2.0]
const TIER_UPGRADE_COST: Array = [0, 200, 400]  # cost to *reach* this tier
const PIRUST_COUNCIL_SEAL_HP_MULT := 1.5
var _tier_mark: MeshInstance3D = null


func get_effective_damage() -> int:
	return int(round(float(data.damage) * float(TIER_DMG_MULT[tier - 1])))


func get_effective_range() -> float:
	return float(data.attack_range) * float(TIER_RANGE_MULT[tier - 1])


func get_effective_max_hp() -> int:
	var mult: float = float(TIER_HP_MULT[tier - 1])
	if _has_pirust_council_seal_bonus():
		mult *= PIRUST_COUNCIL_SEAL_HP_MULT
	return int(round(float(data.hp) * mult))


func refresh_effective_max_hp() -> void:
	var prev_max: int = max_hp
	max_hp = get_effective_max_hp()
	if prev_max > 0 and prev_max != max_hp:
		hp = int(round(float(hp) * float(max_hp) / float(prev_max)))
	hp = clampi(hp, 1, max_hp)


func _has_pirust_council_seal_bonus() -> bool:
	if get_faction_id() != &"pirust":
		return false
	var p = GameState.get_player(team)
	if p == null:
		return false
	for u in p.units:
		if not is_instance_valid(u):
			continue
		if not ("unit_id" in u) or u.get("unit_id") != &"the_brass_judge":
			continue
		if "state" in u and int(u.get("state")) == Unit.STATE_DEAD:
			continue
		return true
	return false


func can_upgrade_tier() -> bool:
	return is_defense() and not under_construction and not dead and tier < TIER_MAX


func next_tier_cost() -> int:
	if tier >= TIER_MAX:
		return -1
	return int(TIER_UPGRADE_COST[tier])  # cost for tier+1 (index = (tier+1) - 1 = tier)


func upgrade_tier() -> bool:
	if not can_upgrade_tier():
		return false
	var cost: int = next_tier_cost()
	if not GameState.can_afford(team, cost):
		return false
	if not GameState.spend(team, cost):
		return false
	var prev_max: int = max_hp
	tier += 1
	max_hp = get_effective_max_hp()
	# Scale current HP up by the same ratio so we don't punish upgrades.
	if prev_max > 0:
		hp = int(round(float(hp) * float(max_hp) / float(prev_max)))
	hp = min(max_hp, hp)
	_refresh_tier_mark()
	GameState.notify_building_upgrade_completed(team, building_id)
	return true


func can_upgrade_producer() -> bool:
	if not is_producer() or under_construction or dead or upgrading_producer:
		return false
	var faction_id: StringName = get_faction_id()
	if faction_id == &"":
		return false
	return FactionDB.producer_upgrade_for_faction(faction_id, building_id) != &""


func next_producer_upgrade_target() -> StringName:
	if not is_producer():
		return &""
	return FactionDB.producer_upgrade_for_faction(get_faction_id(), building_id)


func next_producer_upgrade_cost() -> int:
	if not can_upgrade_producer():
		return -1
	return FactionDB.producer_upgrade_cost_for_faction(get_faction_id(), building_id)


func next_producer_upgrade_time() -> float:
	if not can_upgrade_producer():
		return -1.0
	return FactionDB.producer_upgrade_time_for_faction(get_faction_id(), building_id)


func current_producer_upgrade_target() -> StringName:
	return _producer_upgrade_target


func producer_upgrade_progress_ratio() -> float:
	if not upgrading_producer:
		return 0.0
	var duration: float = FactionDB.producer_upgrade_time_for_faction(get_faction_id(), FactionDB.base_producer_for(_producer_upgrade_target))
	if duration <= 0.0:
		return 1.0
	return clampf(1.0 - (producer_upgrade_left / duration), 0.0, 1.0)


func upgrade_producer() -> bool:
	if not can_upgrade_producer():
		return false
	var target_id: StringName = next_producer_upgrade_target()
	var cost: int = next_producer_upgrade_cost()
	var duration: float = next_producer_upgrade_time()
	if target_id == &"" or cost < 0 or duration < 0.0:
		return false
	if not GameState.can_afford(team, cost):
		return false
	if not GameState.spend(team, cost):
		return false
	_producer_upgrade_target = target_id
	producer_upgrade_left = duration
	upgrading_producer = true
	if _build_ring != null:
		_build_ring.visible = true
		_build_ring.scale = Vector3.ONE * 1.1
	_apply_construction_look(true)
	queue_changed.emit()
	return true


func tech_research_options() -> Array[StringName]:
	if not is_producer():
		return [] as Array[StringName]
	return FactionDB.tech_ids_for_building(get_faction_id(), building_id)


func can_research_tech(tech_id: StringName) -> bool:
	if not is_producer() or under_construction or dead or upgrading_producer or researching_tech:
		return false
	if not FactionDB.can_research_tech(team, tech_id):
		return false
	var tech_data: Dictionary = FactionDB.tech(tech_id)
	if tech_data.is_empty():
		return false
	var required_building: StringName = tech_data.get("building", &"")
	return FactionDB.building_satisfies_requirement(building_id, required_building)


func start_research_tech(tech_id: StringName) -> bool:
	if not can_research_tech(tech_id):
		return false
	var cost: int = FactionDB.research_cost(tech_id)
	var duration: float = FactionDB.research_time(tech_id)
	if cost < 0 or duration < 0.0:
		return false
	if not GameState.can_afford(team, cost):
		return false
	if not GameState.spend(team, cost):
		return false
	_tech_research_target = tech_id
	tech_research_left = duration
	researching_tech = true
	if _build_ring != null:
		_build_ring.visible = true
		_build_ring.scale = Vector3.ONE * 1.05
	_apply_construction_look(true)
	queue_changed.emit()
	return true


func current_tech_research_target() -> StringName:
	return _tech_research_target


func tech_research_progress_ratio() -> float:
	if not researching_tech:
		return 0.0
	var duration: float = FactionDB.research_time(_tech_research_target)
	if duration <= 0.0:
		return 1.0
	return clampf(1.0 - (tech_research_left / duration), 0.0, 1.0)


func _tech_research_tick(delta: float) -> void:
	if not researching_tech:
		return
	tech_research_left = max(0.0, tech_research_left - delta)
	var duration: float = FactionDB.research_time(_tech_research_target)
	var ratio: float = 1.0
	if duration > 0.0:
		ratio = 1.0 - (tech_research_left / duration)
	build_progress.emit(ratio)
	if _build_ring != null:
		_build_ring.scale = Vector3.ONE * lerp(1.05, 0.35, ratio)
	if tech_research_left <= 0.0:
		_finish_tech_research()


func _finish_tech_research() -> void:
	var completed_id: StringName = _tech_research_target
	researching_tech = false
	tech_research_left = 0.0
	_tech_research_target = &""
	_apply_construction_look(false)
	if _build_ring != null:
		_build_ring.visible = false
	if completed_id == &"":
		queue_changed.emit()
		return
	var p = GameState.get_player(team)
	if p != null and p.has_method("add_researched_tech"):
		p.add_researched_tech(completed_id)
		for u in p.units:
			if is_instance_valid(u) and u.has_method("apply_researched_tech"):
				u.apply_researched_tech(completed_id)
	queue_changed.emit()
	if has_node("/root/AudioDirector"):
		AudioDirector.on_research_complete(get_faction_id())


func _producer_upgrade_tick(delta: float) -> void:
	if not upgrading_producer:
		return
	producer_upgrade_left = max(0.0, producer_upgrade_left - delta)
	var duration: float = FactionDB.producer_upgrade_time_for_faction(get_faction_id(), FactionDB.base_producer_for(_producer_upgrade_target))
	var ratio: float = 1.0
	if duration > 0.0:
		ratio = 1.0 - (producer_upgrade_left / duration)
	build_progress.emit(ratio)
	if _build_ring != null:
		_build_ring.scale = Vector3.ONE * lerp(1.1, 0.35, ratio)
	if producer_upgrade_left <= 0.0:
		_finish_producer_upgrade()


func _finish_producer_upgrade() -> void:
	if _producer_upgrade_target == &"":
		upgrading_producer = false
		producer_upgrade_left = 0.0
		return
	var upgraded_data: Dictionary = FactionDB.building(_producer_upgrade_target)
	if upgraded_data.is_empty():
		upgrading_producer = false
		producer_upgrade_left = 0.0
		_producer_upgrade_target = &""
		_apply_construction_look(false)
		if _build_ring != null:
			_build_ring.visible = false
		return
	var prev_max: int = max_hp
	building_id = _producer_upgrade_target
	data = upgraded_data
	max_hp = get_effective_max_hp()
	if prev_max > 0:
		hp = int(round(float(hp) * float(max_hp) / float(prev_max)))
	hp = clampi(hp, 1, max_hp)
	upgrading_producer = false
	producer_upgrade_left = 0.0
	_producer_upgrade_target = &""
	_refresh_visuals_after_data_change()
	if _build_ring != null:
		_build_ring.visible = false
	queue_changed.emit()
	GameState.notify_building_upgrade_completed(team, building_id)
	if has_node("/root/AudioDirector"):
		AudioDirector.on_producer_upgrade_complete(get_faction_id())


func _refresh_visuals_after_data_change() -> void:
	if _visual_root != null and is_instance_valid(_visual_root):
		_visual_root.queue_free()
	_visual_materials.clear()
	_visual_base_colors.clear()
	_crown_workyard = null
	_crown_ballista = null
	_tier_mark = null
	_mesh = null
	_setup_visuals()
	_apply_construction_look(false)


func _tower_tick(delta: float) -> void:
	_tower_cd_left = max(0.0, _tower_cd_left - delta)
	var eff_range: float = get_effective_range()
	# Drop stale target.
	if _tower_target != null:
		var stale: bool = not is_instance_valid(_tower_target)
		if not stale and "dead" in _tower_target and _tower_target.dead:
			stale = true
		if not stale:
			var d: float = _tower_target.global_position.distance_to(global_position)
			if d > eff_range:
				stale = true
		if stale:
			_tower_target = null
	if _tower_target == null:
		_tower_target = _find_tower_target(eff_range)
	if _tower_target == null:
		return
	if _tower_cd_left > 0.0:
		return
	if _tower_target.has_method("apply_damage"):
		_crown_tower_shot(_tower_target)
		_tower_target.apply_damage(get_effective_damage(), self)
	_tower_cd_left = float(data.attack_cooldown)


func _crown_tower_shot(enemy: Node3D) -> void:
	# Keep damage, cooldown and target selection exactly as before. Do
	# not reveal a hidden tower/target through a projectile in the fog.
	if DisplayServer.get_name().to_lower() == "headless" or _in_fog or not is_visible_in_tree():
		return
	if not is_instance_valid(_crown_ballista) or not is_instance_valid(enemy) or not enemy.is_visible_in_tree():
		return
	var destination: Vector3 = enemy.global_position + Vector3.UP * 0.8
	if not CrownFortScript.aim_ballista(_crown_ballista, destination):
		return
	var muzzle := _crown_ballista.get_node_or_null("Muzzle") as Marker3D
	if muzzle != null:
		CrownArrowFx.spawn(_effect_parent(), muzzle.global_position, destination, GameState.team_overlay_color(team))


func _find_tower_target(radius: float) -> Node3D:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return null
	var nearest: Node3D = null
	var best: float = radius
	for u in CombatIndex.candidates(StringName("team_%d" % enemy_team), global_position, radius, false):
		if not is_instance_valid(u) or not (u is Node3D):
			continue
		if "dead" in u and u.dead:
			continue
		if "state" in u and u.state == Unit.STATE_DEAD:
			continue
		var n3: Node3D = u
		var d: float = n3.global_position.distance_to(global_position)
		if d < best or (d == best and nearest != null and CombatIndex.earlier(n3, nearest)):
			best = d
			nearest = n3
	return nearest


func _producer_tick(delta: float) -> void:
	if queue.is_empty():
		return
	current_train_left = max(0.0, current_train_left - delta * _effective_train_speed_mult())
	if current_train_left <= 0.0:
		var uid: StringName = queue.pop_front()
		var squad_tag: StringName = queue_squad_tags.pop_front() if not queue_squad_tags.is_empty() else &""
		_spawn_unit(uid, squad_tag)
		queue_changed.emit()
		if not queue.is_empty():
			var next_data := FactionDB.unit(queue[0])
			current_train_left = next_data.train_time if not next_data.is_empty() else 1.0


func _spawn_unit(uid: StringName, squad_tag: StringName = &"") -> void:
	var udata := FactionDB.unit(uid)
	if udata.is_empty():
		return
	var u := Unit.new()
	u.setup(uid, team)
	u.squad_id = squad_tag
	# Spawn just outside the building toward rally point
	var spawn_offset := Vector3(0, 0, max(data.footprint.x, data.footprint.y) * 0.7 + 1.0)
	var spawn_parent: Node = get_tree().current_scene
	if spawn_parent == null:
		spawn_parent = get_parent()
	if spawn_parent == null:
		u.free()
		return
	spawn_parent.add_child(u)
	u.global_position = global_position + spawn_offset
	# Send to rally
	if has_rally:
		u.move_to(rally_point)
	else:
		u.move_to(global_position + spawn_offset * 1.5)
	if has_node("/root/AudioDirector"):
		AudioDirector.on_unit_trained(uid, get_faction_id())
	GameState.notify_unit_trained(team, uid)


func enqueue_unit(uid: StringName) -> bool:
	uid = FactionDB.normalize_unit_id(uid)
	if dead or under_construction or upgrading_producer or researching_tech:
		return false
	if data.kind != FactionDB.KIND_PRODUCER and data.kind != FactionDB.KIND_KEEP:
		return false
	var udata := FactionDB.unit(uid)
	if udata.is_empty():
		return false
	var p = GameState.get_player(team)
	if p == null:
		return false
	var options: Array[StringName] = FactionDB.producer_units(p.faction_id, building_id)
	if not options.has(uid):
		return false
	if not FactionDB.unit_unlocked(team, uid):
		return false
	var batch_count: int = FactionDB.unit_train_batch_count(uid)
	var train_cost: int = FactionDB.unit_train_cost(uid)
	# Cap queue size
	if queue.size() + batch_count > 8:
		return false
	if not GameState.spend(team, train_cost):
		return false
	var was_empty: bool = queue.is_empty()
	var squad_tag: StringName = SquadScript.next_training_tag(team) if batch_count > 1 else &""
	for _i in range(batch_count):
		queue.append(uid)
		queue_squad_tags.append(squad_tag)
	if was_empty:
		current_train_left = udata.train_time
	queue_changed.emit()
	return true


func add_train_speed_buff(value: float, duration: float) -> void:
	if value <= 0.0 or duration <= 0.0:
		return
	_train_speed_buffs.append({"value": value, "time_left": duration})


func _tick_train_speed_buffs(delta: float) -> void:
	if _train_speed_buffs.is_empty():
		return
	var still_active: Array = []
	for buff in _train_speed_buffs:
		buff.time_left -= delta
		if buff.time_left > 0.0:
			still_active.append(buff)
	_train_speed_buffs = still_active


func _effective_train_speed_mult() -> float:
	var mult: float = 1.0
	for buff in _train_speed_buffs:
		mult *= max(0.01, float(buff.get("value", 1.0)))
	return mult


func set_rally(world_pos: Vector3) -> void:
	rally_point = world_pos
	has_rally = true


func _update_hpbar() -> void:
	if _hpbar_fg == null:
		return
	var ratio := float(hp) / float(max_hp) if max_hp > 0 else 0.0
	# Keep mutable fill geometry per building, and write it only when
	# the health ratio changes. Selection/construction visibility is
	# independent of this cache.
	if ratio != _hpbar_last_ratio:
		var fg_mesh: QuadMesh = _hpbar_fg.mesh as QuadMesh
		if fg_mesh != null:
			fg_mesh.size = Vector2(2.4 * max(0.001, ratio), fg_mesh.size.y)
		_hpbar_fg.position.x = -((1.0 - ratio) * 1.2)
		_hpbar_last_ratio = ratio
	var visible_now := selected or under_construction or ratio < 1.0
	if _hpbar_bg.visible != visible_now:
		_hpbar_bg.visible = visible_now
	if _hpbar_fg.visible != visible_now:
		_hpbar_fg.visible = visible_now


func apply_damage(amount: int, source: Node = null) -> void:
	if dead:
		return
	if amount > 0:
		GameState.notify_base_under_attack(team, _combat_source_team(source), building_id)
	hp -= amount
	if hp <= 0:
		hp = 0
		_die(source)


func heal(amount: int) -> void:
	if dead or under_construction or amount <= 0:
		return
	hp = min(max_hp, hp + amount)


func is_fortification() -> bool:
	return CrownBarrierScript.is_barrier(building_id)


func is_gate() -> bool:
	return CrownBarrierScript.is_gate(building_id)


func can_set_gate_open(requested_open: bool) -> bool:
	if not is_gate() or dead or under_construction or not is_inside_tree():
		return false
	if requested_open == gate_open or requested_open:
		return true
	return not CrownBarrierScript.occupied(get_tree(), global_position, data.footprint)


func set_gate_open(requested_open: bool) -> bool:
	if not can_set_gate_open(requested_open):
		return false
	if gate_open == requested_open:
		return true
	gate_open = requested_open
	_apply_gate_state()
	_request_navmesh_rebake()
	queue_changed.emit()
	return true


func _update_gate_visual() -> void:
	if is_instance_valid(_gate_leaf):
		_gate_leaf.position.y = CrownBarrierScript.GATE_LIFT if gate_open else 0.0


func _apply_gate_state() -> void:
	if not is_gate():
		return
	_update_gate_visual()
	# Preserve selectable/team bits when visible. While hidden, only
	# the physical world bit survives, so fog cannot expose the gate.
	if _in_fog:
		_fog_layer_cache = (_fog_layer_cache & ~1) if gate_open else (_fog_layer_cache | 1)
		collision_layer = 0 if gate_open else 1
	else:
		set_collision_layer_value(1, not gate_open)
	if is_instance_valid(_nav_obstacle):
		_nav_obstacle.avoidance_enabled = not gate_open
		_nav_obstacle.affect_navigation_mesh = not gate_open
	_register_nav_obstacle()


func _register_nav_obstacle() -> void:
	if NavSystem == null or data.is_empty() or not is_inside_tree() or dead:
		return
	var fp: Vector2 = data.footprint
	if is_gate() and gate_open:
		NavSystem.release_area(get_instance_id())
	else:
		NavSystem.reserve_area(get_instance_id(), global_position, fp.x, fp.y)
	if is_gate():
		var post_fp: Vector2 = CrownBarrierScript.post_footprint(building_id)
		for index: int in range(_gate_post_ids.size()):
			var side: float = -1.0 if index == 0 else 1.0
			var post_pos: Vector3 = to_global(CrownBarrierScript.post_offset(building_id, side))
			NavSystem.reserve_area(_gate_post_ids[index], post_pos, post_fp.x, post_fp.y)


func _release_nav_reservations() -> void:
	var nav_system := get_node_or_null("/root/NavSystem")
	if nav_system == null:
		return
	nav_system.release_area(get_instance_id())
	for post_id: int in _gate_post_ids:
		nav_system.release_area(post_id)


func _enable_combat_index() -> void:
	_combat_index_group = StringName("buildings_team_%d" % team)
	CombatIndex.sync_actor(self, _combat_index_group)
	set_notify_local_transform(true)
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_POST_ENTER_TREE:
		if is_in_group(StringName("buildings_team_%d" % team)):
			_enable_combat_index()
	elif what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED or what == NOTIFICATION_TRANSFORM_CHANGED:
		if _combat_index_group != &"" and is_inside_tree() and is_instance_valid(CombatIndex):
			CombatIndex.sync_actor(self, _combat_index_group)


func _exit_tree() -> void:
	if is_instance_valid(CombatIndex):
		CombatIndex.unregister_actor(self)
	_combat_index_group = &""
	_release_nav_reservations()


func _die(source: Object = null) -> void:
	dead = true
	# Release the nav grid cells we reserved on placement so units can
	# walk through the rubble.
	_release_nav_reservations()
	_prune_harvesters()
	for worker in _assigned_harvesters.duplicate():
		if is_instance_valid(worker) and worker.has_method("_clear_harvest_assignment"):
			worker._clear_harvest_assignment()
	_assigned_harvesters.clear()
	died.emit(self)
	var p = GameState.get_player(team)
	if p != null:
		p.remove_building(self)
	GameState.record_building_destroyed(team, _combat_source_team(source), data.kind == FactionDB.KIND_KEEP)
	if has_node("/root/AudioDirector"):
		AudioDirector.on_building_destroyed(get_faction_id(), building_id)
	# If keep dies, end the match
	if data.kind == FactionDB.KIND_KEEP:
		GameState.end_match(GameState.enemy_team_of(team))
	queue_free()


func _combat_source_team(source: Object) -> int:
	if source != null and is_instance_valid(source) and "team" in source:
		return int(source.get("team"))
	return GameState.TEAM_NEUTRAL


func set_selected(value: bool) -> void:
	selected = value
	if _ring != null:
		var mat: StandardMaterial3D = _ring.material_override
		if mat != null:
			mat.albedo_color = Color(0.2, 1.0, 0.2) if team == GameState.human_team else Color(1.0, 0.25, 0.2)
		_ring.visible = value


func get_archetype() -> StringName:
	return &"building"


func is_keep() -> bool:
	return not data.is_empty() and data.kind == FactionDB.KIND_KEEP


func is_producer() -> bool:
	return not data.is_empty() and data.kind == FactionDB.KIND_PRODUCER


func is_economy() -> bool:
	return not data.is_empty() and data.kind == FactionDB.KIND_ECONOMY


func is_harvest_source() -> bool:
	return is_economy() and not under_construction and not dead and harvest_gold_per_second() > 0.0


func harvest_gold_per_second() -> float:
	return float(data.get("gold_per_sec", 0.0))


func harvest_worker_capacity() -> int:
	return max(0, int(data.get("harvest_capacity", 0)))


func can_accept_harvester(worker: Node) -> bool:
	if worker == null or not is_instance_valid(worker):
		return false
	if not is_harvest_source():
		return false
	if "team" in worker and int(worker.get("team")) != team:
		return false
	_prune_harvesters()
	if _assigned_harvesters.has(worker):
		return true
	return _assigned_harvesters.size() < harvest_worker_capacity()


func assign_harvester(worker: Node) -> bool:
	if not can_accept_harvester(worker):
		return false
	if not _assigned_harvesters.has(worker):
		_assigned_harvesters.append(worker)
	return true


func unassign_harvester(worker: Node) -> void:
	_assigned_harvesters.erase(worker)


func active_harvester_count() -> int:
	_prune_harvesters()
	return _assigned_harvesters.size()


func _prune_harvesters() -> void:
	for i in range(_assigned_harvesters.size() - 1, -1, -1):
		var worker = _assigned_harvesters[i]
		if not is_instance_valid(worker):
			_assigned_harvesters.remove_at(i)
			continue
		if "state" in worker and int(worker.get("state")) == Unit.STATE_DEAD:
			_assigned_harvesters.remove_at(i)


func is_defense() -> bool:
	return not data.is_empty() and data.kind == FactionDB.KIND_DEFENSE


func set_fog_visible(v: bool) -> void:
	if v == not _in_fog:
		return
	_in_fog = not v
	if v:
		if _fog_layer_cache != 0:
			collision_layer = _fog_layer_cache
			_fog_layer_cache = 0
		visible = true
	else:
		if team != GameState.human_team and Selection.building == self:
			Selection.clear()
		if _fog_layer_cache == 0 and collision_layer != 0:
			_fog_layer_cache = collision_layer
		collision_layer = 1 if is_fortification() and not gate_open else 0
		visible = false


func get_building_id() -> StringName:
	return building_id


func to_save_dict() -> Dictionary:
	return {
		"id": String(building_id),
		"team": team,
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot_y": rad_to_deg(rotation.y),
		"hp": hp,
		"max_hp": max_hp,
		"under_construction": under_construction,
		"build_time_left": build_time_left,
		"tier": tier,
		"gate_open": gate_open,
		"queue": _save_string_array(queue),
		"queue_squad_tags": _save_string_array(queue_squad_tags),
		"current_train_left": current_train_left,
		"has_rally": has_rally,
		"rally_point": [rally_point.x, rally_point.y, rally_point.z],
		"upgrading_producer": upgrading_producer,
		"producer_upgrade_left": producer_upgrade_left,
		"producer_upgrade_target": String(_producer_upgrade_target),
		"researching_tech": researching_tech,
		"tech_research_left": tech_research_left,
		"tech_research_target": String(_tech_research_target),
	}


func restore_from_save_dict(saved: Dictionary) -> void:
	global_position = _save_array_to_v3(saved.get("pos", [0, 0, 0]))
	rotation.y = deg_to_rad(float(saved.get("rot_y", 0.0)))
	hp = max(0, int(saved.get("hp", hp)))
	max_hp = max(1, int(saved.get("max_hp", max_hp)))
	under_construction = bool(saved.get("under_construction", under_construction))
	build_time_left = max(0.0, float(saved.get("build_time_left", build_time_left)))
	tier = clampi(int(saved.get("tier", tier)), 1, TIER_MAX)

	queue.clear()
	var saved_queue: Array = saved.get("queue", []) as Array
	for raw in saved_queue:
		queue.append(FactionDB.normalize_unit_id(StringName(String(raw))))
	queue_squad_tags.clear()
	for raw_tag in saved.get("queue_squad_tags", []) as Array:
		queue_squad_tags.append(StringName(String(raw_tag)))
	# Older saves predate squad tags — pad so the queues stay parallel.
	while queue_squad_tags.size() < queue.size():
		queue_squad_tags.append(&"")
	current_train_left = max(0.0, float(saved.get("current_train_left", current_train_left)))

	has_rally = bool(saved.get("has_rally", has_rally))
	rally_point = _save_array_to_v3(saved.get("rally_point", [global_position.x, global_position.y, global_position.z]))

	upgrading_producer = bool(saved.get("upgrading_producer", false))
	producer_upgrade_left = max(0.0, float(saved.get("producer_upgrade_left", 0.0)))
	_producer_upgrade_target = StringName(String(saved.get("producer_upgrade_target", "")))
	researching_tech = bool(saved.get("researching_tech", false))
	tech_research_left = max(0.0, float(saved.get("tech_research_left", 0.0)))
	_tech_research_target = StringName(String(saved.get("tech_research_target", "")))

	_refresh_tier_mark()
	if is_gate():
		gate_open = bool(saved.get("gate_open", false)) and not under_construction
		_apply_gate_state()
	_apply_construction_look(under_construction or upgrading_producer or researching_tech)
	if _build_ring != null:
		_build_ring.visible = under_construction or upgrading_producer or researching_tech
	_update_hpbar()
	queue_changed.emit()


func _save_string_array(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value in values:
		out.append(String(value))
	return out


func _save_array_to_v3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func get_faction_id() -> StringName:
	var p = GameState.get_player(team)
	if p == null:
		return &""
	return FactionDB.normalize_faction_id(p.faction_id)


func get_footprint() -> Vector2:
	return data.footprint if not data.is_empty() else Vector2(2, 2)
