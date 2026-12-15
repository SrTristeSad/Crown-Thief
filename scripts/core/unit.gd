extends CharacterBody3D
class_name Unit
## Base unit. Selectable, routes through NavSystem, uses NavigationAgent3D for avoidance, attacks targets.

signal died(unit: Unit)

var _combat_index_group: StringName = &""

const CrownArtScript = preload("res://scripts/data/crown_art.gd")
const CrownBarrierScript = preload("res://scripts/maps/crown_barriers.gd")
const CrownSiegeScript = preload("res://scripts/core/crown_siege.gd")
const HitFxScript: Script = preload("res://scripts/scenes/hit_fx.gd")
const CrownVisualBudget = preload("res://scripts/ui/crown_visual_budget.gd")
const UnitTiming = preload("res://scripts/benchmark/crown_unit_timing.gd")
const MotionTrailFxScript: Script = preload("res://scripts/scenes/motion_trail_fx.gd")
const MuzzleFlashFxScript: Script = preload("res://scripts/scenes/muzzle_flash_fx.gd")
const ArrowProjectileFxScript: Script = preload("res://scripts/scenes/arrow_projectile_fx.gd")

const STATE_IDLE := 0
const STATE_MOVE := 1
const STATE_ATTACK_MOVE := 2
const STATE_ATTACK := 3
const STATE_DEAD := 4
const STATE_BUILD := 5
const STATE_REPAIR := 6
const STATE_HARVEST := 7
const AUTO_ACQUIRE_RANGE_MULT := 1.5
const MELEE_SPREAD_EXTRA_DISTANCE := 0.75
const MELEE_SPREAD_CROWD := 2
const MELEE_SPREAD_MAX_CANDIDATES := 96
const MELEE_SPREAD_ALLY_MARGIN := 2.0
const MELEE_APPROACH_LOCAL_DISTANCE := 6.0
const MELEE_APPROACH_CLEARANCE := 0.12
const MELEE_APPROACH_TOLERANCE := 0.08
const RANGED_APPROACH_EXTRA_DISTANCE := 5.0
const RANGED_APPROACH_MARGIN := 0.6
const RANGED_SCREEN_DEPTH := 5.0
const RANGED_SCREEN_WIDTH := 2.25
const SIEGE_APPROACH_EXTRA_DISTANCE := 6.0
const SIEGE_APPROACH_MARGIN := 0.35
const SIEGE_APPROACH_CLEARANCE := 0.2
const BUILD_ARRIVE_RADIUS := 3.0
const REPAIR_RANGE := 4.0
const REPAIR_RATE := 30.0  # HP per second restored to a damaged building
const CENSURER_BUILD_SPEED_MULT := 1.15
const CENSURER_CHANT_HP_PER_SEC := 1.0
const CENSURER_CHANT_REGEN_DELAY := 2.0
const CENSURER_CHANT_REGEN_HP_PER_SEC := 1.0
const HARVEST_RANGE := 1.5            # m past the source building's edge
const HARVEST_DROPOFF_RANGE := 1.5    # m past the keep's edge
const HARVEST_CARGO_CAPACITY := 20
const BANNER_DISCIPLINE_RADIUS := 8.0
const BANNER_DISCIPLINE_DAMAGE_MULT := 0.9
const FOREST_WALK_TREE_RADIUS := 6.0
const FOREST_WALK_TREE_COUNT := 3
const FOREST_WALK_SPEED_MULT := 1.15
const FOREST_WALK_VISION_BONUS := 1.0
const REAPING_TITHE_RADIUS := 12.0
const REAPING_TITHE_HEAL_RATIO := 0.05
const THRONG_WAGES_KILL_GOLD := 5
const CARAVAN_IDLE_GOLD_PER_SEC := 2.0
const CARAVAN_MOVING_GOLD_PER_SEC := 0.5
const COLD_ENDURANCE_DELAY := 2.0
const COLD_ENDURANCE_HP_PER_SEC := 1.0
const PACK_BONUS_RADIUS := 4.0
const PACK_BONUS_PER_ALLY := 0.10
const PACK_BONUS_MAX_STACKS := 5
const SUNWARD_TEMPLAR_ASHEN_MULT := 1.5
const SKULLPAINT_FRENZY_ATTACK_SPEED_MULT := 1.5
const THORNWOVEN_CAMOUFLAGE_UNIT := &"thornwoven_hunter"
const BONE_REAVER_SPLIT_COUNT := 2
const JARL_THANE_KNOCKBACK_IMPULSE := 5.0
const BRASSGUARD_SPLASH_RADIUS := 3.0
const BRASSGUARD_SPLASH_FALLOFF := 0.5
const FALCON_RIDER_VISION_BONUS := 12.0
const ALPHA_PACK_BONUS_RADIUS := 8.0
const ALPHA_PACK_BONUS_MAX_STACKS := 8
const ALPHA_PACK_BONUS_MAX_MULT := 0.75
const COG_TINKER_INSTANT_TURRET_CAP := 2
const THORNBLADE_BLEED_DPS := 4.0
const HOUNDAR_BLEED_DPS := 5.0
const BLEED_DURATION := 3.0
const SKULLPAINT_FRENZY_BASE_DURATION := 8.0
const PIT_REAVER_CLEAVE_RADIUS := 1.0
const PIT_REAVER_CLEAVE_EXTRA_TARGETS := 1
const AXE_CASTER_SPLASH_RADIUS := 2.5
const PYRE_LOBBER_AOE_RADIUS := 4.0
const PYRE_LOBBER_BURN_DPS := 10.0
const PYRE_LOBBER_BURN_DURATION := 3.0
const STEAM_WALKER_KILL_SPLASH_RADIUS := 1.0
const STEAM_WALKER_KILL_SPLASH_FALLOFF := 0.5
const WOLFBACK_FREEZE_DURATION := 0.2
const SquadScript: GDScript = preload("res://scripts/core/squad.gd")
const HUSK_REBIRTH_DELAY := 4.0
const HUSK_REBIRTH_HP_RATIO := 0.5
const JARL_THANE_SLOW_IMMUNITY_BASE_DURATION := 8.0
const CAPTAIN_HEAL_BASE_RADIUS := 8.0
const CAPTAIN_HEAL_BASE_RATE := 1.0
const VRENN_ICE_AURA_BASE_RADIUS := 6.0
const VRENN_ICE_AURA_BASE_MULT := 0.85
const VRENN_ICE_AURA_REFRESH := 0.35
const ZEB_LIFE_DRAIN_BASE_RATIO := 0.5
const REANIMATED_HUSK_LIFETIME := 30.0
const SANDSTORM_SLOW_MULT := 0.70
const SANDSTORM_SLOW_DURATION := 8.0
const MIRAGE_DECOY_LIFETIME := 10.0
const MIRAGE_DECOY_HP := 100
const OVERDRIVE_ATTACK_SPEED_MULT := 1.5
const HOWL_MOVE_SPEED_MULT := 1.25
const HOWL_DURATION := 6.0
const FERAL_LEAP_DAMAGE_MULT := 1.5
const LONGBOW_OPENING_SHOT_DAMAGE_MULT := 1.20
const THEODA_CHARGE_HIT_DAMAGE_MULT := 1.50
const THEODA_FOOTGUARD_RADIUS := 18.0
const THEODA_FOOTGUARD_L1_DAMAGE_MULT := 1.15
const THEODA_FOOTGUARD_L2_DAMAGE_MULT := 1.20
const THEODA_FOOTGUARD_L3_DAMAGE_MULT := 1.25
const VERDANT_TREE_ID := &"verdant_tree"
const REGROWN_TREE_SCALE := 1.0
const NAV_AGENT_PATH_DESIRED_DISTANCE := 0.9
const NAV_AGENT_TARGET_DESIRED_DISTANCE := 1.35
const NAV_AGENT_RADIUS := 0.45
const NAV_AGENT_HEIGHT := 1.6
const NAV_AGENT_NEIGHBOR_DISTANCE := 3.0
const NAV_AGENT_MAX_NEIGHBORS := 6
const NAV_AGENT_TIME_HORIZON_AGENTS := 0.6
const NAV_AGENT_TIME_HORIZON_OBSTACLES := 0.4
const AVOIDANCE_LAYER_TEAM_KINGDOM := 1 << 0
const AVOIDANCE_LAYER_TEAM_HORDE := 1 << 1
const AVOIDANCE_LAYER_NEUTRAL := 1 << 2
const AVOIDANCE_LAYER_PASSTHROUGH_KINGDOM := 1 << 3
const AVOIDANCE_LAYER_PASSTHROUGH_HORDE := 1 << 4
const AVOIDANCE_LAYER_ALL_TEAMS := AVOIDANCE_LAYER_TEAM_KINGDOM | AVOIDANCE_LAYER_TEAM_HORDE | AVOIDANCE_LAYER_NEUTRAL | AVOIDANCE_LAYER_PASSTHROUGH_KINGDOM | AVOIDANCE_LAYER_PASSTHROUGH_HORDE
const PALE_CHARGER_BASE_PASS_THROUGH_DISTANCE := NAV_AGENT_NEIGHBOR_DISTANCE
const MOTION_TRAIL_INTERVAL := 0.18
const MOTION_TRAIL_MIN_SPEED := 0.35

@export var unit_id: StringName = &""
@export var team: int = 0
# Squad tag for "battalion" behaviour — when set, a left-click on any
# squadmate selects the whole squad (BFME-style horde). Empty = solo.
var squad_id: StringName = &""

var data: Dictionary = {}
var hp: int = 1
var max_hp: int = 1
var state: int = STATE_IDLE
var target: Node3D = null
var move_target: Vector3 = Vector3.ZERO
var attack_cooldown_left: float = 0.0
var selected: bool = false
# Transient AI march cap: never alters base stats or status effects.
var _formation_march_limit: float = 0.0
var _player_formation_id: int = 0
var _melee_approach_point: Vector3 = Vector3.INF
var _melee_approach_target_id: int = 0
var _ranged_approach_point: Vector3 = Vector3.INF
var _ranged_approach_target_id: int = 0
var _ranged_attempt_target_id: int = 0
var _siege_approach_point: Vector3 = Vector3.INF
var _siege_approach_target_id: int = 0
var _siege_attempt_target_id: int = 0

# Builder construction state (only meaningful when can_build()).
var _build_pending_id: StringName = &""
var _build_target_pos: Vector3 = Vector3.ZERO
var _build_spawned: Node = null
var _repair_target: Node = null
var _repair_accum: float = 0.0
var _harvest_target: Node = null
var _harvest_dropoff: Node = null
var _harvest_returning: bool = false
var _harvest_cargo: int = 0
var _harvest_accum: float = 0.0
var _work_anim_t: float = 0.0
var _caravan_gold_accum: float = 0.0
var _cold_endurance_idle_time: float = 0.0
var _cold_endurance_heal_accum: float = 0.0
var _censurer_chant_damage_accum: float = 0.0
var _censurer_chant_regen_idle_time: float = 0.0
var _censurer_chant_regen_accum: float = 0.0
var _skullpaint_frenzy_active: bool = false
var _skullpaint_frenzy_time_left: float = 0.0
var _captain_heal_accum: float = 0.0
# Fog-of-war state. When _in_fog, the unit is hidden + unselectable from
# the human player's perspective. AI logic still sees us via direct refs.
var _in_fog: bool = false
var _fog_layer_cache: int = 0

var _agent: NavigationAgent3D
# Custom AStar3D pathing. NavigationAgent3D's pathfinding never reliably
# picked up our buildings during the navmesh debugging arc, so we use
# the global NavSystem grid for the actual route and only keep the
# agent around for RVO avoidance (its velocity_computed signal).
var _custom_path: Array[Vector3] = []
var _custom_path_index: int = 0
const CUSTOM_WAYPOINT_REACHED := 1.0     # advance to next waypoint when within this
const CUSTOM_TARGET_REACHED := 0.7       # final-target tolerance
# Stuck-detection state — if the unit barely moves for STUCK_TIME_LIMIT
# while in MOVE / ATTACK_MOVE, we re-plan the path. Covers avoidance
# lockups against neighbours.
const STUCK_DIST_THRESHOLD := 0.25
const STUCK_TIME_LIMIT := 0.75
const STUCK_RETRY_MAX := 3.0
const CROWD_DETOUR_CLEARANCE := 1.2
const CROWD_WAYPOINT_REACHED := 0.45
const PASSAGE_LOOKAHEAD := 3.0
const PASSAGE_GAP := 0.35
const PASSAGE_RESPONSE_SECONDS := 0.6
const NO_ROUTE_RETRY := 1.0
var _stuck_check_pos: Vector3 = Vector3.ZERO
var _stuck_check_time: float = 0.0
var _stuck_retries: int = 0
var _crowd_rejoin_pending: bool = false
# Remember the passage axis even when the next waypoint turns sideways.
var _passage_axis: Vector3 = Vector3.ZERO
var _route_waiting: bool = false
var _route_retry_left: float = 0.0
var _route_revision: int = -1
var _route_goal: Vector3 = Vector3.INF
# Path-trace logging — toggle via Unit.PATH_TRACE_ENABLED. Each selected
# unit emits a [path] line every PATH_TRACE_INTERVAL seconds while it is
# in MOVE / ATTACK_MOVE so we can inspect agent + planned-path state in
# the log. Off by default; flip the const for dev work.
const PATH_TRACE_ENABLED := false
const PATH_TRACE_INTERVAL := 0.5
const FACING_TURN_RATE := 12.0  # lerp weight per second toward target yaw
var _path_trace_timer: float = 0.0
var _visual_root: Node3D
# Faction unit model (preferred visual). Falls back to the code-built
# capsule rig when no .blend exists for this faction/unit. Cache mirrors
# Building._faction_model_cache.
static var _unit_model_cache: Dictionary = {}
# Immutable visual resources only; nodes, animations and mutable HP geometry remain per actor.
static var _visual_mesh_cache: Dictionary = {}
static var _visual_material_cache: Dictionary = {}
const VISUAL_CACHE_LIMIT := 512

static func _shared_visual_mesh(key: Vector4, kind: StringName) -> PrimitiveMesh:
	var cache_key := [kind, key]
	if _visual_mesh_cache.has(cache_key):
		return _visual_mesh_cache[cache_key]
	var mesh: PrimitiveMesh
	match kind:
		&"capsule":
			var capsule := CapsuleMesh.new()
			capsule.radius = key.x
			capsule.height = key.y
			mesh = capsule
		&"box":
			var box := BoxMesh.new()
			box.size = Vector3(key.x, key.y, key.z)
			mesh = box
		&"ring":
			var ring := TorusMesh.new()
			ring.inner_radius = key.x
			ring.outer_radius = key.y
			mesh = ring
		_:
			var quad := QuadMesh.new()
			quad.size = Vector2(key.x, key.y)
			mesh = quad
	if _visual_mesh_cache.size() < VISUAL_CACHE_LIMIT:
		_visual_mesh_cache[cache_key] = mesh
	return mesh

static func _shared_visual_material(color: Color, kind: StringName) -> StandardMaterial3D:
	var key := [kind, color]
	if _visual_material_cache.has(key):
		return _visual_material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if kind == &"model":
		mat.roughness = 0.85
	else:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if kind == &"hp":
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.no_depth_test = true
	if _visual_material_cache.size() < VISUAL_CACHE_LIMIT:
		_visual_material_cache[key] = mat
	return mat

var _anim_player: AnimationPlayer = null
var _crown_unit_model: Node3D = null
var _crown_unit_origin: Vector3 = Vector3.ZERO
var _crown_attack_tween: Tween = null
var _anim_names: Dictionary = {}  # logical String -> exposed StringName
var _anim_locked_until: float = 0.0
var _visual_tier: int = CrownVisualBudget.FULL
var _visual_check_left: float = 0.0
var _visual_anim_accum: float = 0.0
var _visual_original_callback: int = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
var _visual_original_active: bool = true
var _visual_shadow_records: Array[Dictionary] = []
var _mesh: MeshInstance3D
var _ring: MeshInstance3D
var _hpbar_bg: MeshInstance3D
var _hpbar_fg: MeshInstance3D
var _hpbar_last_ratio: float = -1.0
var _shape: CollisionShape3D
var _nav_velocity_pending: bool = false
var _nav_resting: bool = false
var _motion_trail_accum: float = 0.0
var _pass_through_distance_mult: float = 1.0

# Hero leveling (only meaningful when archetype == ARCH_HERO).
var level: int = 1
var xp: int = 0
# Active buffs on this unit. Each: {kind: String, value: float, time_left: float}.
var _buffs: Array = []
var _status_effects: Array = []
var _applied_techs: Dictionary = {}
var _charge_first_hit_used: bool = false
var _longbow_opening_shot_used: bool = false
var _dodge_first_attack_used: bool = false
# Per-power cooldown remaining (id:StringName -> float seconds). Only set on heroes.
var _power_cooldowns: Dictionary = {}

signal hero_leveled(unit: Unit, new_level: int)
signal hero_xp_changed(unit: Unit)
signal hero_power_used(unit: Unit, power_id: StringName)


func setup(p_unit_id: StringName, p_team: int) -> void:
	unit_id = FactionDB.normalize_unit_id(p_unit_id)
	team = p_team
	data = FactionDB.unit(unit_id)


func _ready() -> void:
	if data.is_empty():
		unit_id = FactionDB.normalize_unit_id(unit_id)
		data = FactionDB.unit(unit_id)
	if data.is_empty():
		push_error("Unit has no data: %s" % unit_id)
		return

	_apply_researched_techs()
	max_hp = data.hp
	hp = max_hp

	_setup_collision()
	_setup_nav()
	_setup_visuals()
	_visual_shadow_records = CrownVisualBudget.capture_shadows(_visual_root)
	if is_instance_valid(_anim_player):
		_visual_original_callback = _anim_player.callback_mode_process
		_visual_original_active = _anim_player.active
		if _headless():
			_anim_player.active = false
	_setup_hpbar()

	# Register with player
	var p = GameState.get_player(team)
	if p != null:
		p.add_unit(self)
	if _is_mechanical_unit(self):
		refresh_effective_max_hp()
	if unit_id == &"master_korrin":
		_refresh_team_mechanical_unit_max_hp()
	if unit_id == &"the_brass_judge":
		_refresh_team_building_max_hp()
	var command_bus := get_node_or_null("/root/CommandBus")
	if command_bus != null and command_bus.has_method("register_node"):
		command_bus.register_node(self, &"unit")
	if squad_id != &"":
		SquadScript.assign(self)

	add_to_group("units")
	add_to_group("team_%d" % team)
	_enable_combat_index()


func _enable_combat_index() -> void:
	_combat_index_group = StringName("team_%d" % team)
	CombatIndex.sync_actor(self, _combat_index_group)
	# Local notifications also cover immediate spawn/teleport setters.
	# Global notifications cover changes propagated by scene transforms.
	set_notify_local_transform(true)
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_POST_ENTER_TREE:
		if is_in_group(StringName("team_%d" % team)):
			_enable_combat_index()
	elif what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED or what == NOTIFICATION_TRANSFORM_CHANGED:
		if _combat_index_group != &"" and is_inside_tree() and is_instance_valid(CombatIndex):
			CombatIndex.sync_actor(self, _combat_index_group)


func _exit_tree() -> void:
	_leave_player_formation()
	if is_instance_valid(CombatIndex):
		CombatIndex.unregister_actor(self)
	_combat_index_group = &""


func _setup_collision() -> void:
	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55 if is_siege() else 0.4
	capsule.height = 1.6
	_shape.shape = capsule
	_shape.position.y = 0.8
	add_child(_shape)
	# Layers: 2 = Selectable, plus team layer
	collision_layer = 0b10  # selectable
	if team == GameState.TEAM_KINGDOM:
		collision_layer |= 0b100  # UnitsTeam1
	elif team == GameState.TEAM_HORDE:
		collision_layer |= 0b1000  # UnitsTeam2
	collision_mask = 0b1  # terrain/ground
	if not _ignores_tree_blockers():
		collision_mask |= MapWorldBuilder.TREE_BLOCKER_COLLISION_LAYER


func _setup_nav() -> void:
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = NAV_AGENT_PATH_DESIRED_DISTANCE
	_agent.target_desired_distance = NAV_AGENT_TARGET_DESIRED_DISTANCE
	_agent.radius = 0.65 if is_siege() else NAV_AGENT_RADIUS
	_agent.height = NAV_AGENT_HEIGHT
	_agent.max_speed = data.move_speed
	_agent.avoidance_enabled = true
	_agent.neighbor_distance = NAV_AGENT_NEIGHBOR_DISTANCE
	_agent.max_neighbors = NAV_AGENT_MAX_NEIGHBORS
	_agent.time_horizon_agents = NAV_AGENT_TIME_HORIZON_AGENTS
	_agent.time_horizon_obstacles = NAV_AGENT_TIME_HORIZON_OBSTACLES
	_agent.use_3d_avoidance = false
	_agent.keep_y_velocity = false
	_refresh_navigation_avoidance_contract()
	_agent.velocity_computed.connect(_on_nav_velocity_computed)
	# NavigationAgent3D's debug line shows the *baked-navmesh* path, which
	# we no longer use for steering (we replaced it with NavSystem AStar3D).
	# The selected-order overlay reads the actual remaining AStar path.
	_agent.debug_enabled = false
	add_child(_agent)


func _refresh_navigation_avoidance_contract() -> void:
	if _agent == null:
		return
	_agent.avoidance_layers = _avoidance_layers_for_unit()
	_agent.avoidance_mask = _avoidance_mask_for_unit()
	if _uses_pale_charger_pass_through():
		_agent.neighbor_distance = pale_charger_pass_through_distance()
	else:
		_agent.neighbor_distance = NAV_AGENT_NEIGHBOR_DISTANCE


func _avoidance_layers_for_unit() -> int:
	if _uses_pale_charger_pass_through():
		return _avoidance_pass_through_layer_for_team(team)
	return _avoidance_standard_layer_for_team(team)


func _avoidance_mask_for_unit() -> int:
	if team != GameState.TEAM_KINGDOM and team != GameState.TEAM_HORDE:
		return AVOIDANCE_LAYER_ALL_TEAMS
	var mask: int = _enemy_avoidance_layers_for_team(team) | AVOIDANCE_LAYER_NEUTRAL
	if not _uses_pale_charger_pass_through():
		mask |= _avoidance_standard_layer_for_team(team)
	return mask


func _avoidance_standard_layer_for_team(p_team: int) -> int:
	match p_team:
		GameState.TEAM_KINGDOM:
			return AVOIDANCE_LAYER_TEAM_KINGDOM
		GameState.TEAM_HORDE:
			return AVOIDANCE_LAYER_TEAM_HORDE
		_:
			return AVOIDANCE_LAYER_NEUTRAL


func _avoidance_pass_through_layer_for_team(p_team: int) -> int:
	match p_team:
		GameState.TEAM_KINGDOM:
			return AVOIDANCE_LAYER_PASSTHROUGH_KINGDOM
		GameState.TEAM_HORDE:
			return AVOIDANCE_LAYER_PASSTHROUGH_HORDE
		_:
			return AVOIDANCE_LAYER_NEUTRAL


func _enemy_avoidance_layers_for_team(p_team: int) -> int:
	match p_team:
		GameState.TEAM_KINGDOM:
			return AVOIDANCE_LAYER_TEAM_HORDE | AVOIDANCE_LAYER_PASSTHROUGH_HORDE
		GameState.TEAM_HORDE:
			return AVOIDANCE_LAYER_TEAM_KINGDOM | AVOIDANCE_LAYER_PASSTHROUGH_KINGDOM
		_:
			return AVOIDANCE_LAYER_ALL_TEAMS


func _uses_pale_charger_pass_through() -> bool:
	return unit_id == &"pale_charger" and get_faction_id() == &"ashen"


func pale_charger_pass_through_distance() -> float:
	if not _uses_pale_charger_pass_through():
		return 0.0
	return PALE_CHARGER_BASE_PASS_THROUGH_DISTANCE * _pass_through_distance_mult


func _setup_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	if is_siege():
		_visual_root.add_child(CrownSiegeScript.model(StringName(data["siege_kind"]), GameState.team_overlay_color(team)))
		return
	var mounted: bool = data.archetype == FactionDB.ARCH_CAVALRY or bool(data.get("mounted_visual", false))
	if _setup_model_visual(mounted):
		return
	if mounted:
		_build_cavalry_visual(_visual_root)
	else:
		_build_humanoid_visual(_visual_root)


static func _unit_model_packed(faction_id: StringName, p_unit_id: StringName) -> PackedScene:
	if faction_id == &"" or p_unit_id == &"":
		return null
	var key: String = "%s/%s" % [faction_id, p_unit_id]
	if _unit_model_cache.has(key):
		return _unit_model_cache[key]
	var path: String = "res://assets/factions/%s/units/%s.blend" % [faction_id, p_unit_id]
	if not ResourceLoader.exists(path):
		_unit_model_cache[key] = null
		return null
	var packed: PackedScene = load(path)
	_unit_model_cache[key] = packed
	return packed


func _setup_model_visual(mounted: bool) -> bool:
	var model: Node3D = CrownArtScript.unit_model(unit_id, mounted)
	if model == null:
		var packed: PackedScene = _unit_model_packed(get_faction_id(), unit_id)
		if packed == null:
			return false
		model = packed.instantiate() as Node3D
		if model == null:
			return false
	else:
		_crown_unit_model = model
		_crown_unit_origin = model.position
	model.name = "FactionModel"
	_visual_root.add_child(model)
	_anim_player = _find_animation_player(model)
	if _anim_player != null:
		_anim_names = CrownArtScript.resolve_unit_clips(_anim_player, _crown_unit_model != null)
		for logical: String in ["idle", "walk", "attack", "work"]:
			var resolved: StringName = _anim_names.get(logical, &"")
			if resolved == &"":
				continue
			# Locomotion loops; attacks and work keep their original mode.
			var anim: Animation = _anim_player.get_animation(resolved)
			var mode: int = Animation.LOOP_LINEAR if logical in ["idle", "walk"] else Animation.LOOP_NONE
			if anim != null and anim.loop_mode != mode:
				anim.loop_mode = mode
		if _anim_names.has("idle") and not _headless():
			_anim_player.play(_anim_names["idle"])
	# Keep the side-readability overlay the capsule rig provides.
	var height_scale: float = 1.18 if data.archetype == FactionDB.ARCH_HERO else 1.0
	_add_team_overlay(_visual_root, mounted, height_scale)
	return true


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


func _resolve_animation_name(logical: String) -> StringName:
	# Importers may namespace Blender actions (e.g. "Armature|walk").
	for anim_name in _anim_player.get_animation_list():
		var lower: String = String(anim_name).to_lower()
		if lower == logical or lower.ends_with("|" + logical) or lower.ends_with("_" + logical):
			return StringName(anim_name)
	return &""


static var _headless_cache: int = -1

static func _headless() -> bool:
	if _headless_cache < 0:
		_headless_cache = 1 if DisplayServer.get_name().to_lower() == "headless" else 0
	return _headless_cache == 1


func _play_model_anim(logical: String, lock_seconds: float = 0.0) -> void:
	# Animations are pure presentation — never burn track processing in
	# headless runs (probes, soaks at 20x time-scale).
	if _anim_player == null or _headless() or _visual_tier == CrownVisualBudget.OUTSIDE:
		return
	if not _anim_names.has(logical):
		if logical == "attack" and is_instance_valid(_crown_unit_model):
			_crown_attack_feedback()
			_anim_locked_until = GameState.match_time + maxf(lock_seconds, 0.3)
		return
	var target: StringName = _anim_names[logical]
	if _anim_player.current_animation != String(target) or not _anim_player.is_playing():
		_anim_player.play(target, 0.08)
	if lock_seconds > 0.0:
		_anim_locked_until = GameState.match_time + lock_seconds


func _crown_attack_feedback() -> void:
	# Cosmetic anticipation/impact only, not a rigged weapon swing. The
	# FREE asset packs contain no dedicated melee or bow attack actions.
	# Never displace the CharacterBody3D, alter hit timing, or move the ring.
	if not is_instance_valid(_crown_unit_model):
		return
	if _crown_attack_tween != null and _crown_attack_tween.is_valid():
		_crown_attack_tween.kill()
	_crown_unit_model.position = _crown_unit_origin
	if _anim_names.has("idle"):
		_play_model_anim("idle")
	var offset: float = -0.10 if data.archetype == FactionDB.ARCH_RANGED else 0.24
	_crown_attack_tween = create_tween()
	_crown_attack_tween.tween_property(_crown_unit_model, "position", _crown_unit_origin + Vector3(0, 0, offset), 0.10)
	_crown_attack_tween.tween_property(_crown_unit_model, "position", _crown_unit_origin, 0.20)


func _tick_model_anim() -> void:
	# Presentation only — never touches simulation state.
	if _anim_player == null or state == STATE_DEAD or _headless():
		return
	if GameState.match_time < _anim_locked_until:
		return
	if _is_actively_working() and (_anim_names.has("work") or _anim_names.has("attack")):
		var work_clip: String = "work" if _anim_names.has("work") else "attack"
		_play_model_anim(work_clip)
		return
	if velocity.length() > 0.4:
		_play_model_anim("walk")
	else:
		_play_model_anim("idle")


func _build_humanoid_visual(root: Node3D) -> void:
	var height_scale: float = 1.18 if data.archetype == FactionDB.ARCH_HERO else 1.0
	var body_color: Color = data.color
	var accent_color: Color = _faction_accent_color()
	var metal_color := Color(0.72, 0.74, 0.70)
	var leather_color := Color(0.24, 0.18, 0.12)

	_mesh = _add_capsule_mesh(root, "Body", body_color, Vector3(0, 0.86 * height_scale, 0), 0.32, 1.18 * height_scale)
	_add_capsule_mesh(root, "Head", Color(0.78, 0.62, 0.46), Vector3(0, 1.58 * height_scale, 0), 0.20, 0.28)
	_add_box_mesh(root, "TeamBand", accent_color, Vector3(0, 1.12 * height_scale, -0.28), Vector3(0.62, 0.16, 0.08))
	_add_team_overlay(root, false, height_scale)
	_add_box_mesh(root, "Shoulders", body_color.lightened(0.18), Vector3(0, 1.30 * height_scale, 0), Vector3(0.78, 0.16, 0.26))
	_apply_faction_silhouette(root, height_scale, false)

	if can_build():
		_add_box_mesh(root, "Backpack", leather_color, Vector3(0.0, 1.02, 0.28), Vector3(0.42, 0.48, 0.18))
		_add_box_mesh(root, "ToolHammer", metal_color, Vector3(0.45, 0.92, -0.05), Vector3(0.10, 0.82, 0.10), Vector3(0, 0, -18))
		_add_box_mesh(root, "HammerHead", metal_color.darkened(0.15), Vector3(0.45, 1.28, -0.05), Vector3(0.34, 0.12, 0.12), Vector3(0, 0, -18))
		return

	if data.archetype == FactionDB.ARCH_HERO:
		_add_box_mesh(root, "HeroCape", accent_color.darkened(0.15), Vector3(0, 0.92, 0.34), Vector3(0.70, 1.05, 0.08))
		_add_box_mesh(root, "HeroCrest", accent_color.lightened(0.35), Vector3(0, 1.92 * height_scale, 0), Vector3(0.34, 0.18, 0.10))
		if unit_id == &"kazran":
			_add_box_mesh(root, "WeaponAxe", metal_color, Vector3(0.52, 1.02, -0.10), Vector3(0.12, 1.04, 0.12), Vector3(0, 0, -10))
			_add_box_mesh(root, "AxeHead", metal_color.lightened(0.1), Vector3(0.58, 1.48, -0.10), Vector3(0.34, 0.22, 0.10), Vector3(0, 0, -10))
		else:
			_add_box_mesh(root, "WeaponBlade", metal_color, Vector3(0.50, 0.98, -0.10), Vector3(0.10, 0.98, 0.08), Vector3(0, 0, -12))
			_add_box_mesh(root, "Shield", accent_color.darkened(0.25), Vector3(-0.46, 1.02, -0.08), Vector3(0.12, 0.62, 0.44), Vector3(0, 0, 8))
		return

	match unit_id:
		&"footguard", &"thornblade", &"husk_bearer", &"curved_blade":
			_add_box_mesh(root, "WeaponBlade", metal_color, Vector3(0.46, 0.92, -0.08), Vector3(0.08, 0.82, 0.08), Vector3(0, 0, -12))
			_add_box_mesh(root, "Shield", accent_color.darkened(0.25), Vector3(-0.42, 0.96, -0.06), Vector3(0.10, 0.54, 0.38), Vector3(0, 0, 8))
		&"pit_reaver", &"berserkskin", &"hammerwright", &"tooth_and_claw":
			_add_box_mesh(root, "WeaponSpear", metal_color, Vector3(0.46, 1.12, -0.04), Vector3(0.08, 1.70, 0.08), Vector3(0, 0, -8))
			_add_box_mesh(root, "SpearTip", metal_color.lightened(0.2), Vector3(0.58, 1.92, -0.04), Vector3(0.16, 0.22, 0.10), Vector3(0, 0, -8))
		&"longbow_marshal", &"briar_caster", &"pyre_lobber", &"axe_caster", &"stone_thrower":
			_add_box_mesh(root, "WeaponBow", leather_color.lightened(0.3), Vector3(0.45, 1.02, -0.10), Vector3(0.08, 1.02, 0.08), Vector3(0, 0, -20))
			_add_box_mesh(root, "BowString", Color(0.86, 0.82, 0.68), Vector3(0.34, 1.02, -0.10), Vector3(0.035, 0.92, 0.035), Vector3(0, 0, -20))
			_add_box_mesh(root, "Quiver", leather_color, Vector3(-0.34, 1.08, 0.22), Vector3(0.18, 0.58, 0.18), Vector3(18, 0, 0))
		&"bone_slinger", &"crank_bowyer":
			_add_box_mesh(root, "WeaponCrossbow", leather_color.lightened(0.25), Vector3(0.0, 1.06, -0.42), Vector3(0.78, 0.10, 0.16))
			_add_box_mesh(root, "CrossbowStock", leather_color, Vector3(0.0, 0.96, -0.22), Vector3(0.16, 0.10, 0.48))
		_:
			if data.archetype == FactionDB.ARCH_MELEE:
				_add_box_mesh(root, "WeaponBlade", metal_color, Vector3(0.46, 0.92, -0.08), Vector3(0.08, 0.82, 0.08), Vector3(0, 0, -12))
			elif data.archetype == FactionDB.ARCH_RANGED:
				_add_box_mesh(root, "WeaponBow", leather_color.lightened(0.3), Vector3(0.45, 1.02, -0.10), Vector3(0.08, 1.02, 0.08), Vector3(0, 0, -20))


func _build_cavalry_visual(root: Node3D) -> void:
	var accent_color: Color = _faction_accent_color()
	var mount_color: Color = data.color.darkened(0.28) if unit_id in [&"tusker_rider", &"wolfback", &"ridgeback"] else Color(0.38, 0.34, 0.28)
	var rider_color: Color = data.color
	var metal_color := Color(0.72, 0.74, 0.70)

	_add_capsule_mesh(root, "Mount", mount_color, Vector3(0, 0.62, 0), 0.34, 1.16, Vector3(0, 0, 90))
	_add_capsule_mesh(root, "MountHead", mount_color.lightened(0.08), Vector3(0, 0.76, -0.62), 0.22, 0.46, Vector3(90, 0, 0))
	_add_box_mesh(root, "MountLegFL", mount_color.darkened(0.18), Vector3(-0.24, 0.26, -0.36), Vector3(0.12, 0.50, 0.12))
	_add_box_mesh(root, "MountLegFR", mount_color.darkened(0.18), Vector3(0.24, 0.26, -0.36), Vector3(0.12, 0.50, 0.12))
	_add_box_mesh(root, "MountLegBL", mount_color.darkened(0.18), Vector3(-0.24, 0.26, 0.36), Vector3(0.12, 0.50, 0.12))
	_add_box_mesh(root, "MountLegBR", mount_color.darkened(0.18), Vector3(0.24, 0.26, 0.36), Vector3(0.12, 0.50, 0.12))
	_mesh = _add_capsule_mesh(root, "Body", rider_color, Vector3(0, 1.24, 0.02), 0.25, 0.72)
	_add_capsule_mesh(root, "Head", Color(0.78, 0.62, 0.46), Vector3(0, 1.72, 0.02), 0.17, 0.24)
	_add_box_mesh(root, "TeamBand", accent_color, Vector3(0, 1.34, -0.22), Vector3(0.52, 0.12, 0.07))
	_add_team_overlay(root, true, 1.0)
	_apply_faction_silhouette(root, 1.0, true)
	if unit_id == &"horse_archer":
		_add_box_mesh(root, "WeaponBow", Color(0.50, 0.35, 0.18).lightened(0.3), Vector3(0.42, 1.22, -0.18), Vector3(0.08, 0.82, 0.08), Vector3(0, 0, -22))
	else:
		_add_box_mesh(root, "WeaponBlade", metal_color, Vector3(0.42, 1.20, -0.18), Vector3(0.08, 0.82, 0.08), Vector3(0, 0, -18))


func _apply_faction_silhouette(root: Node3D, height_scale: float, mounted: bool) -> void:
	var profile: Dictionary = _faction_asset_profile()
	if profile.is_empty():
		return
	var marker_name: String = String(profile.get("silhouette_marker", "FactionMark"))
	var marker := Node3D.new()
	marker.name = "FactionSilhouette"
	root.add_child(marker)
	var charge := Color(String(profile.get("charge", "#e8e0cf")))
	var accent := Color(String(profile.get("accent", "#d0c0a0")))
	var field := Color(String(profile.get("field", "#303030")))
	var y: float = 1.88 if mounted else 1.80 * height_scale
	var z: float = 0.20 if mounted else 0.30
	match marker_name:
		"CivicShieldMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y, z), Vector3(0.42, 0.34, 0.08))
			_add_box_mesh(marker, "CivicShieldInset", field, Vector3(0, y, z - 0.01), Vector3(0.22, 0.16, 0.09))
		"FloodSpikeMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y + 0.05, z), Vector3(0.16, 0.54, 0.08), Vector3(0, 0, 18))
			_add_box_mesh(marker, "FloodSpikeLeft", charge.darkened(0.18), Vector3(-0.18, y, z), Vector3(0.12, 0.44, 0.08), Vector3(0, 0, -18))
			_add_box_mesh(marker, "FloodSpikeRight", charge.darkened(0.18), Vector3(0.18, y, z), Vector3(0.12, 0.44, 0.08), Vector3(0, 0, 18))
		"HeartwoodBranchMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y, z), Vector3(0.10, 0.60, 0.08), Vector3(0, 0, -14))
			_add_box_mesh(marker, "HeartwoodLeafLeft", accent, Vector3(-0.18, y + 0.12, z), Vector3(0.30, 0.12, 0.08), Vector3(0, 0, -28))
			_add_box_mesh(marker, "HeartwoodLeafRight", accent, Vector3(0.18, y - 0.06, z), Vector3(0.30, 0.12, 0.08), Vector3(0, 0, 28))
		"BoneRingMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y, z), Vector3(0.46, 0.08, 0.08))
			_add_box_mesh(marker, "BoneRingVertical", charge, Vector3(0, y, z), Vector3(0.08, 0.46, 0.08))
			_add_box_mesh(marker, "BoneRingCore", field, Vector3(0, y, z - 0.01), Vector3(0.22, 0.22, 0.09))
		"CaravanArchMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y + 0.16, z), Vector3(0.50, 0.10, 0.08))
			_add_box_mesh(marker, "CaravanArchLeft", charge, Vector3(-0.20, y - 0.03, z), Vector3(0.10, 0.42, 0.08))
			_add_box_mesh(marker, "CaravanArchRight", charge, Vector3(0.20, y - 0.03, z), Vector3(0.10, 0.42, 0.08))
		"StandingStoneMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y, z), Vector3(0.24, 0.58, 0.12))
			_add_box_mesh(marker, "StandingStoneCap", accent, Vector3(0, y + 0.33, z), Vector3(0.34, 0.12, 0.12))
		"GearFrameMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y, z), Vector3(0.42, 0.42, 0.08))
			_add_box_mesh(marker, "GearFrameCore", field, Vector3(0, y, z - 0.01), Vector3(0.20, 0.20, 0.09))
			_add_box_mesh(marker, "GearFrameTooth", charge.darkened(0.16), Vector3(0, y + 0.30, z), Vector3(0.18, 0.16, 0.08))
			_add_box_mesh(marker, "GearFrameFoot", charge.darkened(0.16), Vector3(0, y - 0.30, z), Vector3(0.18, 0.16, 0.08))
		"PackClawMark":
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y - 0.04, z), Vector3(0.28, 0.24, 0.08))
			for i in range(4):
				var x := -0.18 + float(i) * 0.12
				_add_box_mesh(marker, "PackClawToe%d" % i, charge, Vector3(x, y + 0.20, z), Vector3(0.08, 0.14, 0.08))
		_:
			_add_box_mesh(marker, marker_name, charge, Vector3(0, y, z), Vector3(0.34, 0.34, 0.08))


func _faction_asset_profile() -> Dictionary:
	return FactionDB.faction_asset_for_team(team)


func _faction_accent_color() -> Color:
	var fac: Dictionary = FactionDB.faction_for_team(team)
	if fac.is_empty():
		return Color(0.9, 0.78, 0.34)
	return fac.color


func _add_team_overlay(parent: Node3D, mounted: bool, height_scale: float) -> void:
	var color: Color = GameState.team_overlay_color(team)
	if mounted:
		_add_box_mesh(parent, "TeamOverlay", color, Vector3(0, 0.88, -0.18), Vector3(0.84, 0.16, 0.10))
		_add_box_mesh(parent, "TeamOverlayBack", color.darkened(0.20), Vector3(0, 0.88, 0.20), Vector3(0.70, 0.12, 0.10))
		return
	_add_box_mesh(parent, "TeamOverlay", color, Vector3(0, 0.64 * height_scale, -0.35), Vector3(0.70, 0.14, 0.10))
	_add_box_mesh(parent, "TeamOverlayShoulder", color.lightened(0.18), Vector3(0, 1.34 * height_scale, -0.30), Vector3(0.86, 0.10, 0.10))


func _add_capsule_mesh(parent: Node3D, node_name: String, color: Color, pos: Vector3, radius: float, height: float, rot_degrees: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := _shared_visual_mesh(Vector4(radius, height, 0, 0), &"capsule")
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot_degrees
	node.material_override = _make_model_material(color)
	parent.add_child(node)
	return node


func _add_box_mesh(parent: Node3D, node_name: String, color: Color, pos: Vector3, size: Vector3, rot_degrees: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := _shared_visual_mesh(Vector4(size.x, size.y, size.z, 0), &"box")
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot_degrees
	node.material_override = _make_model_material(color)
	parent.add_child(node)
	return node


func _make_model_material(color: Color) -> StandardMaterial3D:
	return _shared_visual_material(color, &"model")


func _setup_hpbar() -> void:
	_hpbar_last_ratio = -1.0
	# Selection ring (flat disk on ground)
	_ring = MeshInstance3D.new()
	var ring_mesh := _shared_visual_mesh(Vector4(0.95 if is_siege() else 0.55, 1.10 if is_siege() else 0.7, 0, 0), &"ring")
	_ring.mesh = ring_mesh
	var ring_mat := _shared_visual_material(Color(0.2, 1.0, 0.2), &"ring")
	_ring.material_override = ring_mat
	_ring.position.y = 0.05
	_ring.visible = false
	add_child(_ring)

	# HP bar background
	_hpbar_bg = MeshInstance3D.new()
	var bg := _shared_visual_mesh(Vector4(1.0, 0.12, 0, 0), &"quad")
	_hpbar_bg.mesh = bg
	var bg_mat := _shared_visual_material(Color(0.1, 0.1, 0.1), &"hp")
	_hpbar_bg.material_override = bg_mat
	_hpbar_bg.position.y = 2.1
	add_child(_hpbar_bg)

	# HP bar foreground
	_hpbar_fg = MeshInstance3D.new()
	var fg := QuadMesh.new()
	fg.size = Vector2(0.96, 0.08)
	_hpbar_fg.mesh = fg
	var fg_mat := _shared_visual_material(Color(0.2, 1.0, 0.2), &"hp")
	_hpbar_fg.material_override = fg_mat
	_hpbar_fg.position.y = 2.1
	_hpbar_fg.position.z = 0.001
	add_child(_hpbar_fg)


func _physics_process(delta: float) -> void:
	if state == STATE_DEAD:
		return
	if _simulation_paused_for_lan():
		velocity = Vector3.ZERO
		move_and_slide()
		_update_hpbar()
		return
	attack_cooldown_left = max(0.0, attack_cooldown_left - delta)
	_tick_status_effects(delta)
	if state == STATE_DEAD:
		return
	_tick_skullpaint_frenzy(delta)
	_tick_buffs(delta)
	_tick_power_cooldowns(delta)
	_tick_faction_hooks(delta)
	_tick_hero_passives(delta)
	if _is_hard_disabled():
		velocity = Vector3.ZERO
		move_and_slide()
		_update_hpbar()
		return

	_route_retry_left = maxf(0.0, _route_retry_left - delta)
	if state != STATE_IDLE:
		_set_nav_resting(false)
	match state:
		STATE_IDLE:
			_idle_tick(delta)
		STATE_MOVE:
			_move_tick(delta)
		STATE_ATTACK_MOVE:
			_attack_move_tick(delta)
		STATE_ATTACK:
			_attack_tick(delta)
		STATE_REPAIR:
			_repair_tick(delta)
		STATE_BUILD:
			_build_tick(delta)
		STATE_HARVEST:
			_harvest_tick(delta)
	_tick_adaptive_presentation(delta)
	_update_hpbar()


func _apply_visual_tier(tier: int) -> void:
	if tier == _visual_tier:
		return
	_visual_tier = tier
	_visual_anim_accum = 0.0
	CrownVisualBudget.apply_animation_tier(_anim_player, tier, _visual_original_callback, _visual_original_active)
	CrownVisualBudget.set_shadows(_visual_shadow_records, tier <= CrownVisualBudget.REDUCED)
	if tier == CrownVisualBudget.OUTSIDE:
		_motion_trail_accum = 0.0
		if _visual_root != null:
			_visual_root.position.y = 0.0


func _tick_adaptive_presentation(delta: float) -> void:
	if not UnitTiming.enabled or _headless():
		_tick_adaptive_presentation_impl(delta)
		return
	var started: int = Time.get_ticks_usec()
	_tick_adaptive_presentation_impl(delta)
	UnitTiming.record(UnitTiming.PRESENTATION, Time.get_ticks_usec() - started)


func _tick_adaptive_presentation_impl(delta: float) -> void:
	if _headless():
		return
	_visual_check_left -= delta
	if _visual_check_left <= 0.0:
		_visual_check_left = 0.25
		var viewport: Viewport = get_viewport()
		var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
		_apply_visual_tier(CrownVisualBudget.tier_for(global_position + Vector3.UP, camera, is_visible_in_tree() and not _in_fog, selected, _visual_tier))
	if _visual_tier == CrownVisualBudget.OUTSIDE:
		return
	if _visual_tier == CrownVisualBudget.FULL:
		_tick_work_anim(delta)
		_tick_model_anim()
		_tick_motion_trail(delta)
		return
	_motion_trail_accum = 0.0
	_visual_anim_accum += delta
	if _visual_anim_accum < CrownVisualBudget.animation_interval(_visual_tier):
		return
	var elapsed: float = _visual_anim_accum
	_visual_anim_accum = 0.0
	_tick_work_anim(elapsed)
	_tick_model_anim()
	if is_instance_valid(_anim_player) and _anim_player.active and _anim_player.is_playing():
		_anim_player.advance(elapsed)


func _is_actively_working() -> bool:
	# On-site construction, in-range repair, or in-range gathering.
	if state == STATE_BUILD and _build_spawned != null and is_instance_valid(_build_spawned):
		return true
	if state == STATE_REPAIR and _repair_target != null and is_instance_valid(_repair_target):
		var to_b: Vector3 = _repair_target.global_position - global_position
		to_b.y = 0.0
		if to_b.length() <= REPAIR_RANGE:
			return true
	if state == STATE_HARVEST and _harvest_target != null and is_instance_valid(_harvest_target) and not _harvest_returning:
		var harvest_source := _harvest_target as Node3D
		if harvest_source != null:
			var to_source: Vector3 = harvest_source.global_position - global_position
			to_source.y = 0.0
			if to_source.length() <= HARVEST_RANGE:
				return true
	return false


func _tick_work_anim(delta: float) -> void:
	# Bob the visual root up/down while a builder is actively working
	# (constructing on-site, or repairing within range). Cheap sin anim —
	# model-backed units swing their tool via the rig instead (see
	# _tick_model_anim), so the bob is skipped for them.
	if _visual_root == null:
		return
	if _anim_player != null and (_anim_names.has("work") or _anim_names.has("attack")):
		_visual_root.position.y = 0.0
		return
	var working: bool = _is_actively_working()
	if working:
		_work_anim_t += delta * 8.0
		_visual_root.position.y = absf(sin(_work_anim_t)) * 0.18
	elif _visual_root.position.y != 0.0:
		_work_anim_t = 0.0
		_visual_root.position.y = lerp(_visual_root.position.y, 0.0, 0.3)
		if absf(_visual_root.position.y) < 0.001:
			_visual_root.position.y = 0.0


func _tick_motion_trail(delta: float) -> void:
	if not [STATE_MOVE, STATE_ATTACK_MOVE, STATE_BUILD, STATE_REPAIR, STATE_HARVEST].has(state):
		_motion_trail_accum = 0.0
		return
	var flat_velocity: Vector3 = velocity
	flat_velocity.y = 0.0
	if flat_velocity.length() < MOTION_TRAIL_MIN_SPEED:
		return
	_motion_trail_accum += delta
	if _motion_trail_accum < MOTION_TRAIL_INTERVAL:
		return
	_motion_trail_accum = 0.0
	MotionTrailFxScript.spawn(_effect_parent(), global_position, GameState.team_overlay_color(team))


func _simulation_paused_for_lan() -> bool:
	return has_node("/root/MultiplayerState") and not MultiplayerState.can_advance_simulation()


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	var still_active: Array = []
	for buff in _buffs:
		buff.time_left -= delta
		if buff.time_left > 0.0:
			still_active.append(buff)
	_buffs = still_active


func _tick_status_effects(delta: float) -> void:
	if _status_effects.is_empty():
		return
	var still_active: Array = []
	for effect in _status_effects:
		var kind: StringName = effect.get("kind", &"")
		var time_left: float = float(effect.get("time_left", 0.0))
		var tick_delta: float = min(delta, max(0.0, time_left))
		if kind == &"bleed" or kind == &"burn":
			var accum: float = float(effect.get("accum", 0.0)) + float(effect.get("value", 0.0)) * tick_delta
			var whole: int = int(floor(accum))
			if whole > 0:
				accum -= float(whole)
				# The attacker may have died since applying the DoT — a freed
				# instance fails ANY typed assignment (even a typed local), so
				# this guard must stay untyped until validity is proven.
				var dot_source: Variant = effect.get("source", null)
				if not is_instance_valid(dot_source):
					dot_source = null
					effect["source"] = null
				_apply_status_damage(whole, dot_source)
			effect["accum"] = accum
			if state == STATE_DEAD:
				# Lethal DoT: commit the survivors processed so far so no
				# stale entries outlive the death frame.
				_status_effects = still_active
				return
		elif kind == &"regen":
			var accum: float = float(effect.get("accum", 0.0)) + float(effect.get("value", 0.0)) * tick_delta
			var whole: int = int(floor(accum))
			if whole > 0:
				accum -= float(whole)
				heal(whole)
			effect["accum"] = accum
		time_left -= delta
		effect["time_left"] = time_left
		if time_left > 0.0001:
			still_active.append(effect)
	_status_effects = still_active


func _apply_status_damage(amount: int, source: Object = null) -> void:
	if state == STATE_DEAD or amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		hp = 0
		_die(source)


func _tick_power_cooldowns(delta: float) -> void:
	if _power_cooldowns.is_empty():
		return
	var keys := _power_cooldowns.keys()
	for k in keys:
		var v: float = float(_power_cooldowns[k])
		v = max(0.0, v - delta)
		if v <= 0.0:
			_power_cooldowns.erase(k)
		else:
			_power_cooldowns[k] = v


func _tick_faction_hooks(delta: float) -> void:
	_tick_caravan_routes(delta)
	_tick_censurer_chant(delta)
	_tick_cold_endurance(delta)


func _tick_hero_passives(delta: float) -> void:
	if state == STATE_DEAD:
		return
	if unit_id == &"captain_lieutenant":
		_tick_captain_heal_aura(delta)
	elif unit_id == &"vrenn_jarl":
		_tick_vrenn_ice_aura()


func _tick_captain_heal_aura(delta: float) -> void:
	var heal_rate: float = CAPTAIN_HEAL_BASE_RATE
	var radius: float = CAPTAIN_HEAL_BASE_RADIUS
	if level >= 3:
		heal_rate = 2.0
		radius = 12.0
	elif level >= 2:
		heal_rate = 1.5
		radius = 10.0
	_captain_heal_accum += heal_rate * delta
	var whole: int = int(floor(_captain_heal_accum))
	if whole <= 0:
		return
	_captain_heal_accum -= float(whole)
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if u.global_position.distance_to(global_position) <= radius:
			u.heal(whole)


func _tick_vrenn_ice_aura() -> void:
	var radius: float = VRENN_ICE_AURA_BASE_RADIUS if level < 3 else 8.0
	var slow_mult: float = VRENN_ICE_AURA_BASE_MULT if level < 3 else 0.75
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if u.global_position.distance_to(global_position) <= radius:
			u.add_status_effect(&"move_speed_mult", slow_mult, VRENN_ICE_AURA_REFRESH, self)


func _tick_caravan_routes(delta: float) -> void:
	if get_faction_id() != &"sahanar" or not can_build():
		_caravan_gold_accum = 0.0
		return
	var rate: float = 0.0
	if state == STATE_IDLE:
		rate = CARAVAN_IDLE_GOLD_PER_SEC
	elif state == STATE_MOVE or state == STATE_ATTACK_MOVE:
		rate = CARAVAN_MOVING_GOLD_PER_SEC
	else:
		_caravan_gold_accum = 0.0
		return
	_caravan_gold_accum += rate * delta
	var whole: int = int(floor(_caravan_gold_accum))
	if whole > 0:
		_caravan_gold_accum -= float(whole)
		GameState.add_gold(team, whole)


func _tick_censurer_chant(delta: float) -> void:
	if unit_id != &"censurer" or get_faction_id() != &"ashen":
		_censurer_chant_damage_accum = 0.0
		_censurer_chant_regen_idle_time = 0.0
		_censurer_chant_regen_accum = 0.0
		return
	if _is_censurer_chanting():
		_censurer_chant_regen_idle_time = 0.0
		_censurer_chant_regen_accum = 0.0
		_censurer_chant_damage_accum += CENSURER_CHANT_HP_PER_SEC * delta
		var whole_damage: int = int(floor(_censurer_chant_damage_accum))
		if whole_damage > 0:
			_censurer_chant_damage_accum -= float(whole_damage)
			hp = max(1, hp - whole_damage)
		return
	_censurer_chant_damage_accum = 0.0
	if not _can_regen_censurer_chant_hp():
		_censurer_chant_regen_idle_time = 0.0
		_censurer_chant_regen_accum = 0.0
		return
	var previous_regen_time: float = max(0.0, _censurer_chant_regen_idle_time - CENSURER_CHANT_REGEN_DELAY)
	_censurer_chant_regen_idle_time += delta
	var current_regen_time: float = max(0.0, _censurer_chant_regen_idle_time - CENSURER_CHANT_REGEN_DELAY)
	_censurer_chant_regen_accum += CENSURER_CHANT_REGEN_HP_PER_SEC * max(0.0, current_regen_time - previous_regen_time)
	var whole_heal: int = int(floor(_censurer_chant_regen_accum))
	if whole_heal > 0:
		_censurer_chant_regen_accum -= float(whole_heal)
		heal(whole_heal)


func _is_censurer_chanting() -> bool:
	if _build_spawned == null or not is_instance_valid(_build_spawned):
		return false
	if not ("under_construction" in _build_spawned):
		return false
	return bool(_build_spawned.under_construction)


func _can_regen_censurer_chant_hp() -> bool:
	if hp >= max_hp or state == STATE_DEAD:
		return false
	if state == STATE_BUILD or state == STATE_ATTACK:
		return false
	if target != null and is_instance_valid(target):
		return false
	return not _is_hard_disabled()


func _tick_cold_endurance(delta: float) -> void:
	if get_faction_id() != &"granmar":
		_cold_endurance_idle_time = 0.0
		_cold_endurance_heal_accum = 0.0
		return
	if state != STATE_IDLE or attack_cooldown_left > 0.0 or hp >= max_hp:
		_cold_endurance_idle_time = 0.0
		_cold_endurance_heal_accum = 0.0
		return
	_cold_endurance_idle_time += delta
	if _cold_endurance_idle_time < COLD_ENDURANCE_DELAY:
		return
	_cold_endurance_heal_accum += COLD_ENDURANCE_HP_PER_SEC * delta
	var whole: int = int(floor(_cold_endurance_heal_accum))
	if whole > 0:
		_cold_endurance_heal_accum -= float(whole)
		heal(whole)


func _idle_tick(_delta: float) -> void:
	# Idle actors remain registered as obstacles for moving neighbours.
	# Their own RVO result is never consumed, so skip their neighbour scan.
	_set_nav_resting(true)
	_try_auto_acquire_enemy()


func _set_nav_resting(resting: bool) -> void:
	if _agent == null or _nav_resting == resting:
		return
	_nav_resting = resting
	_agent.max_neighbors = 0 if resting else NAV_AGENT_MAX_NEIGHBORS
	if resting:
		_halt_navigation_velocity()


func _move_tick(delta: float) -> void:
	if _custom_path_finished():
		_leave_player_formation()
		state = STATE_IDLE
		_halt_navigation_velocity()
		move_and_slide()
		_clear_stuck_tracker()
		return
	_step_along_path()
	_check_stuck(delta)
	_emit_path_trace(delta, "MOVE")


func _attack_move_tick(delta: float) -> void:
	# Look for an enemy as we walk
	if _try_auto_acquire_enemy():
		return
	if _custom_path_finished():
		_leave_player_formation()
		state = STATE_IDLE
		_halt_navigation_velocity()
		move_and_slide()
		_clear_stuck_tracker()
		return
	_step_along_path()
	_check_stuck(delta)
	_emit_path_trace(delta, "AMOVE")


func _attack_tick(_delta: float) -> void:
	if target == null or not is_instance_valid(target) or _is_dead(target) or not can_attack_target(target):
		_clear_attack_approach()
		_ranged_attempt_target_id = 0
		_siege_attempt_target_id = 0
		target = null
		state = STATE_IDLE
		return
	var to_target: Vector3 = target.global_position - global_position
	var dist := to_target.length()
	var effective_range: float = data.attack_range + _building_edge_radius(target)
	if dist > effective_range:
		# Move into range — re-plan path through NavSystem each time
		# the target shifts more than CUSTOM_WAYPOINT_REACHED so we
		# keep curving around obstacles instead of locking into a
		# stale waypoint list. Also re-plan when the prior path got
		# consumed but the target is still out of reach.
		if (_custom_path.is_empty()
				or move_target.distance_to(target.global_position) > CUSTOM_WAYPOINT_REACHED
				or _custom_path_index >= _custom_path.size()
				or _attack_approach_stale(effective_range)
				or (dist <= effective_range + RANGED_APPROACH_EXTRA_DISTANCE and _ranged_attempt_target_id != target.get_instance_id() and _uses_ranged_approach())
				or (dist <= effective_range + SIEGE_APPROACH_EXTRA_DISTANCE and _siege_attempt_target_id != target.get_instance_id() and _uses_siege_approach())):
			_plan_attack_path(effective_range)
		_step_along_path()
		_check_stuck(_delta)
		return
	# In range — face and attack
	_halt_navigation_velocity()
	move_and_slide()
	_face(target.global_position)
	if attack_cooldown_left <= 0.0:
		_perform_attack()
		attack_cooldown_left = _effective_attack_cooldown()


func _clear_attack_approach() -> void:
	_melee_approach_point = Vector3.INF
	_melee_approach_target_id = 0
	_ranged_approach_point = Vector3.INF
	_ranged_approach_target_id = 0
	_siege_approach_point = Vector3.INF
	_siege_approach_target_id = 0


func _has_attack_approach() -> bool:
	return _melee_approach_point.is_finite() or _ranged_approach_point.is_finite() or _siege_approach_point.is_finite()


func _attack_approach_stale(reach: float) -> bool:
	if _melee_approach_point.is_finite():
		return _melee_approach_target_id != target.get_instance_id() or _melee_approach_point.distance_to(target.global_position) > reach
	if _ranged_approach_point.is_finite():
		return _ranged_approach_target_id != target.get_instance_id() or _ranged_approach_point.distance_to(target.global_position) > reach
	if _siege_approach_point.is_finite():
		return _siege_approach_target_id != target.get_instance_id() or _siege_approach_point.distance_to(target.global_position) > reach
	return false


func _uses_melee_approach() -> bool:
	return state == STATE_ATTACK and is_instance_valid(target) and target is Unit and not target.dead and target.team == GameState.enemy_team_of(team) and get_archetype() == FactionDB.ARCH_MELEE and not is_hero() and not can_build() and not is_siege() and not has_meta("temporary_summon") and not has_meta("mirage_decoy") and not MultiplayerState.has_multiplayer_match()


func _choose_melee_approach(foe: Unit, reach: float, avoid: Vector3 = Vector3.INF) -> Vector3:
	# Only local, directly reachable points on the near half of the
	# enemy's perimeter. No path searches for speculative candidates.
	if _agent == null or foe._agent == null or not _agent.avoidance_enabled or not NavSystem.is_ready_for_queries():
		return Vector3.INF
	var origin: Vector3 = global_position
	var center: Vector3 = foe.global_position
	var outward: Vector3 = origin - center
	outward.y = 0.0
	if origin.distance_to(center) > MELEE_APPROACH_LOCAL_DISTANCE or outward.length_squared() <= 0.01:
		return Vector3.INF
	var ring: float = minf(reach * 0.85, reach - 0.15)
	if ring < _agent.radius + foe._agent.radius + MELEE_APPROACH_CLEARANCE:
		return Vector3.INF
	outward = outward.normalized()
	var occupants: Array[Dictionary] = []
	var nearby_radius: float = reach + MELEE_APPROACH_LOCAL_DISTANCE
	var scanned: int = 0
	for side: int in [team, foe.team, GameState.TEAM_NEUTRAL]:
		var candidates: Array[Node] = CombatIndex.candidates(StringName("team_%d" % side), center, nearby_radius, false)
		scanned += candidates.size()
		if scanned > MELEE_SPREAD_MAX_CANDIDATES:
			return Vector3.INF
		for actor: Node in candidates:
			if not is_instance_valid(actor) or actor == self or actor == foe or not actor is Unit:
				continue
			var other := actor as Unit
			if other.dead or other._agent == null or center.distance_to(other.global_position) > nearby_radius:
				continue
			var clearance: float = _agent.radius + other._agent.radius + MELEE_APPROACH_CLEARANCE
			occupants.append({"point": other.global_position, "clearance": clearance})
			# A live ally's pending approach point is a soft local
			# reservation, not a lock or a persistent global slot.
			if other.team == team and other.state == STATE_ATTACK and not other._is_hard_disabled() and other.target == foe and other._melee_approach_target_id == foe.get_instance_id() and other._melee_approach_point.is_finite() and other.global_position.distance_to(center) > float(other.data.get("attack_range", 0.0)) and other._melee_approach_point.distance_to(center) <= float(other.data.get("attack_range", 0.0)):
				occupants.append({"point": other._melee_approach_point, "clearance": clearance})
	for angle: float in [0.0, 45.0, -45.0, 90.0, -90.0]:
		var point: Vector3 = center + outward.rotated(Vector3.UP, deg_to_rad(angle)) * ring
		point.y = 0.0
		if point.distance_to(center) > reach - 0.1 or (avoid.is_finite() and point.distance_to(avoid) < 0.35):
			continue
		if not NavSystem.area_inside_grid(point, Vector2.ONE) or not NavSystem.has_line_of_sight(origin, point):
			continue
		var available: bool = true
		for entry: Dictionary in occupants:
			var occupied_point: Vector3 = entry["point"]
			var offset: Vector3 = point - occupied_point
			offset.y = 0.0
			var clearance: float = entry["clearance"]
			if offset.length_squared() < clearance * clearance:
				available = false
				break
		if available:
			return point
	return Vector3.INF


func _uses_ranged_approach() -> bool:
	return state == STATE_ATTACK and get_archetype() == FactionDB.ARCH_RANGED and is_instance_valid(target) and target is Unit and not target.dead and target.team == GameState.enemy_team_of(team) and not is_hero() and not can_build() and not is_siege() and not bool(data.get("mounted_visual", false)) and not _can_fire_while_attack_moving() and not has_meta("temporary_summon") and not has_meta("mirage_decoy") and not MultiplayerState.has_multiplayer_match()


func _choose_ranged_approach(foe: Unit, reach: float, avoid: Vector3 = Vector3.INF) -> Dictionary:
	# Approach only. Never kite, retreat, change target, or change
	# projectile/damage rules when an archer is already in range.
	if reach <= 3.0 or _agent == null or not _agent.avoidance_enabled or not NavSystem.is_ready_for_queries():
		return {}
	var origin: Vector3 = global_position
	var center: Vector3 = foe.global_position
	var outward: Vector3 = origin - center
	outward.y = 0.0
	if origin.distance_to(center) > reach + RANGED_APPROACH_EXTRA_DISTANCE or outward.length_squared() <= 0.01:
		return {}
	outward = outward.normalized()
	var ring: float = reach - RANGED_APPROACH_MARGIN
	var occupants: Array[Dictionary] = []
	var screens: Array[Vector3] = []
	var nearby_radius: float = reach + RANGED_APPROACH_EXTRA_DISTANCE
	var scanned: int = 0
	for side: int in [team, foe.team, GameState.TEAM_NEUTRAL]:
		var candidates: Array[Node] = CombatIndex.candidates(StringName("team_%d" % side), center, nearby_radius, false)
		scanned += candidates.size()
		if scanned > MELEE_SPREAD_MAX_CANDIDATES:
			return {}
		for actor: Node in candidates:
			if not is_instance_valid(actor) or actor == self or actor == foe or not actor is Unit:
				continue
			var other := actor as Unit
			if other.dead or other._agent == null or center.distance_to(other.global_position) > nearby_radius:
				continue
			var clearance: float = _agent.radius + other._agent.radius + MELEE_APPROACH_CLEARANCE
			occupants.append({"point": other.global_position, "clearance": clearance})
			if other.team != team or other.state != STATE_ATTACK or other._is_hard_disabled() or other.target != foe:
				continue
			if other.get_archetype() == FactionDB.ARCH_MELEE and other.can_attack() and other.global_position.distance_to(center) <= RANGED_SCREEN_DEPTH:
				screens.append(other.global_position)
			if other._ranged_approach_target_id == foe.get_instance_id() and other._ranged_approach_point.is_finite() and other.global_position.distance_to(center) > float(other.data.get("attack_range", 0.0)) and other._ranged_approach_point.distance_to(center) <= float(other.data.get("attack_range", 0.0)):
				occupants.append({"point": other._ranged_approach_point, "clearance": clearance})
	var best: Vector3 = Vector3.INF
	var best_screened: bool = false
	var best_distance: float = INF
	# Small deterministic fan toward the same side of the enemy.
	# Prefer a reachable point screened by actual allied melee troops;
	# otherwise keep the closest clear candidate. No A* per candidate.
	for angle: float in [0.0, 15.0, -15.0, 30.0, -30.0]:
		var direction: Vector3 = outward.rotated(Vector3.UP, deg_to_rad(angle))
		var point: Vector3 = center + direction * ring
		point.y = 0.0
		if point.distance_to(center) > reach - 0.1 or (avoid.is_finite() and point.distance_to(avoid) < 0.35):
			continue
		if not NavSystem.area_inside_grid(point, Vector2.ONE) or not NavSystem.has_line_of_sight(origin, point):
			continue
		var available: bool = true
		for entry: Dictionary in occupants:
			var occupied_point: Vector3 = entry["point"]
			var offset: Vector3 = point - occupied_point
			offset.y = 0.0
			var clearance: float = entry["clearance"]
			if offset.length_squared() < clearance * clearance:
				available = false
				break
		if not available:
			continue
		var screened: bool = false
		for ally_pos: Vector3 in screens:
			var relative: Vector3 = ally_pos - center
			relative.y = 0.0
			var depth: float = relative.dot(direction)
			var lateral: Vector3 = relative - direction * depth
			if depth > 0.25 and depth < ring - 1.0 and lateral.length_squared() <= RANGED_SCREEN_WIDTH * RANGED_SCREEN_WIDTH:
				screened = true
				break
		var distance: float = origin.distance_squared_to(point)
		if not best.is_finite() or (screened and not best_screened) or (screened == best_screened and distance < best_distance):
			best = point
			best_screened = screened
			best_distance = distance
	return {"point": best, "screened": best_screened} if best.is_finite() else {}


func _uses_siege_approach() -> bool:
	# Keep the existing attack range and building-target contracts.
	# Catapults firing at units and all LAN orders are unchanged.
	return state == STATE_ATTACK and is_siege() and is_instance_valid(target) and target is Building and can_attack_target(target) and data.get("siege_kind", &"") in [&"ram", &"catapult"] and not MultiplayerState.has_multiplayer_match()


func _choose_siege_approach(building: Building, reach: float, avoid: Vector3 = Vector3.INF) -> Vector3:
	if _agent == null or not _agent.avoidance_enabled or not NavSystem.is_ready_for_queries():
		return Vector3.INF
	var origin: Vector3 = global_position
	var center: Vector3 = building.global_position
	var outward: Vector3 = origin - center
	outward.y = 0.0
	if not is_finite(reach) or reach <= SIEGE_APPROACH_MARGIN or origin.distance_to(center) > reach + SIEGE_APPROACH_EXTRA_DISTANCE or outward.length_squared() <= 0.01:
		return Vector3.INF
	outward = outward.normalized()
	var ring: float = reach - SIEGE_APPROACH_MARGIN
	var half: Vector2 = building.get_footprint() * 0.5
	var occupants: Array[Dictionary] = []
	var nearby_radius: float = reach + SIEGE_APPROACH_EXTRA_DISTANCE
	var scanned: int = 0
	for side: int in [team, building.team, GameState.TEAM_NEUTRAL]:
		var candidates: Array[Node] = CombatIndex.candidates(StringName("team_%d" % side), center, nearby_radius, false)
		scanned += candidates.size()
		if scanned > MELEE_SPREAD_MAX_CANDIDATES:
			return Vector3.INF
		for actor: Node in candidates:
			if not is_instance_valid(actor) or actor == self or not actor is Unit:
				continue
			var other := actor as Unit
			if other.dead or other._agent == null or center.distance_to(other.global_position) > nearby_radius:
				continue
			var clearance: float = _agent.radius + other._agent.radius + SIEGE_APPROACH_CLEARANCE
			occupants.append({"point": other.global_position, "clearance": clearance})
			if other.team != team or other.state != STATE_ATTACK or other._is_hard_disabled() or other.target != building:
				continue
			var other_reach: float = float(other.data.get("attack_range", 0.0)) + other._building_edge_radius(building)
			if other._siege_approach_target_id == building.get_instance_id() and other._siege_approach_point.is_finite() and other.global_position.distance_to(center) > other_reach and other._siege_approach_point.distance_to(center) <= other_reach:
				occupants.append({"point": other._siege_approach_point, "clearance": clearance})
	# Rams use the close siege radius, catapults the long siege radius.
	# Never navigate to the building centre when a clear stand-off
	# position exists. The grid remains the authority on traversability.
	for angle: float in [0.0, 20.0, -20.0, 40.0, -40.0, 65.0, -65.0, 90.0, -90.0]:
		var point: Vector3 = center + outward.rotated(Vector3.UP, deg_to_rad(angle)) * ring
		point.y = 0.0
		if point.distance_to(center) > reach - 0.1 or (avoid.is_finite() and point.distance_to(avoid) < 0.35):
			continue
		if not NavSystem.area_inside_grid(point, Vector2.ONE) or not NavSystem.has_line_of_sight(origin, point):
			continue
		# Also stay outside the physical building footprint, including
		# rotated walls/gates; the legacy grid can be more conservative.
		var local: Vector3 = building.to_local(point)
		var edge := Vector2(maxf(0.0, absf(local.x) - half.x), maxf(0.0, absf(local.z) - half.y))
		if edge.length() < _agent.radius + SIEGE_APPROACH_CLEARANCE:
			continue
		var available: bool = true
		for entry: Dictionary in occupants:
			var occupied_point: Vector3 = entry["point"]
			var offset: Vector3 = point - occupied_point
			offset.y = 0.0
			var clearance: float = entry["clearance"]
			if offset.length_squared() < clearance * clearance:
				available = false
				break
		if available:
			return point
	return Vector3.INF


func _set_direct_attack_path(point: Vector3) -> void:
	_custom_path = [point]
	_custom_path_index = 0
	_route_goal = move_target
	_route_revision = NavSystem.path_revision()
	_route_waiting = false
	_route_retry_left = 0.0
	_crowd_rejoin_pending = false
	_passage_axis = Vector3.ZERO


func _plan_attack_path(reach: float, avoid_previous: bool = false) -> void:
	# An empty route during a bounded retry must not run the local
	# approach search again on every physics frame.
	if _route_waiting and _route_goal.distance_to(target.global_position) <= 0.25 and _route_retry_left > 0.0 and _route_revision == NavSystem.path_revision():
		return
	# Keep the enemy centre as the strategic target for existing attack,
	# save and order contracts; only the final movement waypoint differs.
	var melee_avoid: Vector3 = _melee_approach_point if avoid_previous else Vector3.INF
	var ranged_avoid: Vector3 = _ranged_approach_point if avoid_previous else Vector3.INF
	var siege_avoid: Vector3 = _siege_approach_point if avoid_previous else Vector3.INF
	move_target = target.global_position
	if _uses_melee_approach():
		var point: Vector3 = _choose_melee_approach(target as Unit, reach, melee_avoid)
		if point.is_finite():
			_clear_attack_approach()
			_melee_approach_point = point
			_melee_approach_target_id = target.get_instance_id()
			_set_direct_attack_path(point)
			CombatIndex.record_melee_approach(true)
			return
		CombatIndex.record_melee_approach(false)
	elif _uses_ranged_approach() and global_position.distance_to(move_target) <= reach + RANGED_APPROACH_EXTRA_DISTANCE:
		# Mark the local attempt even when no direct point is available,
		# avoiding a repeat on every frame of a conventional route.
		_ranged_attempt_target_id = target.get_instance_id()
		var choice: Dictionary = _choose_ranged_approach(target as Unit, reach, ranged_avoid)
		CombatIndex.record_ranged_approach(not choice.is_empty(), bool(choice.get("screened", false)))
		if not choice.is_empty():
			_clear_attack_approach()
			_ranged_approach_point = choice["point"]
			_ranged_approach_target_id = target.get_instance_id()
			_set_direct_attack_path(_ranged_approach_point)
			return
	elif _uses_siege_approach() and global_position.distance_to(move_target) <= reach + SIEGE_APPROACH_EXTRA_DISTANCE:
		_siege_attempt_target_id = target.get_instance_id()
		var point: Vector3 = _choose_siege_approach(target as Building, reach, siege_avoid)
		CombatIndex.record_siege_approach(StringName(data.get("siege_kind", &"")), point.is_finite())
		if point.is_finite():
			_clear_attack_approach()
			_siege_approach_point = point
			_siege_approach_target_id = target.get_instance_id()
			_set_direct_attack_path(point)
			return
	_plan_custom_path(move_target)


func _step_along_path() -> void:
	if not UnitTiming.enabled:
		_step_along_path_impl()
		return
	var started: int = Time.get_ticks_usec()
	_step_along_path_impl()
	UnitTiming.record(UnitTiming.MOVEMENT_PLAN, Time.get_ticks_usec() - started)


func _step_along_path_impl() -> void:
	# Recheck paths only when actual map walkability changes. A failed
	# route waits for a bounded retry instead of pushing into a blocker.
	if _route_waiting:
		if _route_retry_left <= 0.0 or _route_revision != NavSystem.path_revision():
			_plan_custom_path(move_target)
		if _route_waiting:
			_halt_navigation_velocity()
			return
	if NavSystem.is_ready_for_queries() and _route_revision != NavSystem.path_revision():
		_route_revision = NavSystem.path_revision()
		if not _remaining_route_clear():
			_plan_custom_path(move_target)
			if _route_waiting:
				_halt_navigation_velocity()
				return
	_refresh_passage_route()
	var speed: float = get_march_move_speed()
	_agent.max_speed = speed
	var next_pos: Vector3 = _current_custom_waypoint()
	while next_pos != Vector3.INF:
		var dir: Vector3 = next_pos - global_position
		dir.y = 0.0
		var last: bool = _custom_path_index >= _custom_path.size() - 1
		var tolerance: float = MELEE_APPROACH_TOLERANCE if last and _has_attack_approach() else (CROWD_WAYPOINT_REACHED if _crowd_rejoin_pending else (CUSTOM_TARGET_REACHED if last else CUSTOM_WAYPOINT_REACHED))
		if dir.length() > tolerance:
			break
		# Do not skip a corner while the next segment is still blocked.
		if not last and dir.length() > 0.25 and NavSystem.is_ready_for_queries() and not NavSystem.has_line_of_sight(global_position, _custom_path[_custom_path_index + 1]):
			break
		_custom_path_index += 1
		_crowd_rejoin_pending = false
		next_pos = _current_custom_waypoint()
	if next_pos == Vector3.INF:
		_apply_or_request_navigation_velocity(Vector3.ZERO)
		return
	var dir: Vector3 = next_pos - global_position
	dir.y = 0.0
	var distance: float = dir.length()
	var desired_velocity := Vector3.ZERO
	if distance > 0.01:
		var travel_speed: float = speed
		if _crowd_rejoin_pending or _custom_path_index >= _custom_path.size() - 1:
			travel_speed = minf(speed, maxf(0.4, distance * 3.0))
		dir /= distance
		travel_speed = _passage_follow_speed(dir, travel_speed)
		desired_velocity = dir * travel_speed
		_face(global_position + dir)
	_apply_or_request_navigation_velocity(desired_velocity)


func _refresh_passage_route() -> void:
	# This only shortens the navigation path to the actor's existing
	# assigned endpoint. It never swaps formation slots or issues a
	# new command; attack acquisition and RVO remain authoritative.
	if state not in [STATE_MOVE, STATE_ATTACK_MOVE] or _route_waiting or _custom_path_index >= _custom_path.size() or _route_goal != move_target or _route_revision != NavSystem.path_revision() or not NavSystem.is_ready_for_queries():
		_passage_axis = Vector3.ZERO
		return
	if _crowd_rejoin_pending:
		return
	var origin: Vector3 = global_position
	if _passage_axis == Vector3.ZERO:
		var heading: Vector3 = _current_custom_waypoint() - origin
		heading.y = 0.0
		if heading.length_squared() > 0.01:
			heading = heading.normalized()
			if NavSystem.is_narrow_passage(origin, heading):
				_passage_axis = Vector3.RIGHT if absf(heading.x) >= absf(heading.z) else Vector3.FORWARD
		return
	# Do not mistake a turn toward a formation slot for leaving the
	# corridor. Its original travel axis is the reference.
	if NavSystem.is_narrow_passage(origin, _passage_axis):
		return
	_passage_axis = Vector3.ZERO
	if not NavSystem.has_line_of_sight(origin, origin):
		return
	var shortcut: bool = false
	var last: int = _custom_path.size() - 1
	# Use the actual walkable endpoint, which can differ from the
	# requested click when the destination was snapped around a wall.
	if _custom_path_index < last and NavSystem.has_line_of_sight(origin, _custom_path[last]):
		_custom_path_index = last
		shortcut = true
	NavSystem.record_passage_exit(shortcut)


func _passage_follow_speed(forward: Vector3, speed: float) -> float:
	# Only marching units in a narrow passage yield to allied units
	# travelling ahead in the same direction. No target, formation or
	# collision changes; the normal RVO solver still owns movement.
	if state not in [STATE_MOVE, STATE_ATTACK_MOVE] or _crowd_rejoin_pending or _agent == null or not _agent.avoidance_enabled or speed <= 0.0 or team == GameState.TEAM_NEUTRAL or _uses_pale_charger_pass_through():
		return speed
	var origin: Vector3 = global_position
	if not NavSystem.is_narrow_passage(origin, forward):
		return speed
	var limited: float = speed
	for actor: Node in CombatIndex.candidates(StringName("team_%d" % team), origin, PASSAGE_LOOKAHEAD, false):
		if not is_instance_valid(actor) or actor == self or not actor is Unit:
			continue
		var leader := actor as Unit
		if leader.dead or leader.team != team or leader._route_waiting or leader.state not in [STATE_MOVE, STATE_ATTACK_MOVE] or leader._agent == null or not leader._agent.avoidance_enabled or leader._uses_pale_charger_pass_through():
			continue
		var ahead: Vector3 = leader.global_position - origin
		ahead.y = 0.0
		var along: float = ahead.dot(forward)
		if along <= 0.0 or along > PASSAGE_LOOKAHEAD or ahead.length_squared() > PASSAGE_LOOKAHEAD * PASSAGE_LOOKAHEAD:
			continue
		var radius_sum: float = _agent.radius + leader._agent.radius
		var lateral: Vector3 = ahead - forward * along
		if lateral.length_squared() > (radius_sum + 0.2) * (radius_sum + 0.2):
			continue
		var destination: Vector3 = leader._current_custom_waypoint()
		if destination == Vector3.INF:
			continue
		var leader_direction: Vector3 = destination - leader.global_position
		leader_direction.y = 0.0
		if leader_direction.length_squared() < 0.01 or leader_direction.normalized().dot(forward) < 0.75:
			continue
		if not NavSystem.has_line_of_sight(origin, leader.global_position):
			continue
		# Actual movement, not requested velocity. A leader that stops
		# moving permits a follower to slow without pushing past it.
		var leader_speed: float = maxf(0.0, leader.get_real_velocity().dot(forward))
		var gap: float = along - radius_sum - PASSAGE_GAP
		limited = minf(limited, maxf(0.0, leader_speed + gap / PASSAGE_RESPONSE_SECONDS))
	if limited < speed:
		NavSystem.record_passage_yield()
	return limited


func _remaining_route_clear() -> bool:
	var previous: Vector3 = global_position
	var previous_clear: bool = NavSystem.has_line_of_sight(previous, previous)
	for i: int in range(_custom_path_index, _custom_path.size()):
		var point: Vector3 = _custom_path[i]
		var point_clear: bool = NavSystem.has_line_of_sight(point, point)
		# Existing range-based interactions intentionally approach a
		# building centre. Keep that final endpoint contract only.
		var interaction_endpoint: bool = i == _custom_path.size() - 1 and state not in [STATE_MOVE, STATE_ATTACK_MOVE] and not _has_attack_approach()
		if not point_clear and not interaction_endpoint:
			return false
		if previous_clear and point_clear and not NavSystem.has_line_of_sight(previous, point):
			return false
		previous = point
		previous_clear = point_clear
	return true

func _plan_custom_path(world_pos: Vector3) -> void:
	if _route_waiting and _route_goal.distance_to(world_pos) <= 0.25 and _route_retry_left > 0.0 and _route_revision == NavSystem.path_revision():
		return
	_clear_attack_approach()
	_custom_path.clear()
	_custom_path_index = 0
	_crowd_rejoin_pending = false
	_passage_axis = Vector3.ZERO
	_route_goal = world_pos
	_route_revision = NavSystem.path_revision()
	_route_waiting = false
	_route_retry_left = 0.0
	if not world_pos.is_finite():
		return
	if NavSystem == null or not NavSystem.is_ready_for_queries():
		# Preserve the old bootstrap fallback until a grid exists.
		_custom_path.append(world_pos)
		return
	var pts: Array[Vector3]
	if state in [STATE_MOVE, STATE_ATTACK_MOVE]:
		pts = NavSystem.find_walkable_path(global_position, world_pos)
	else:
		pts = NavSystem.find_path(global_position, world_pos)
	if pts.is_empty():
		_route_waiting = true
		_route_retry_left = NO_ROUTE_RETRY
		_halt_navigation_velocity()
		return
	_custom_path = pts
	if _custom_path.size() > 1 and _custom_path[0].distance_to(global_position) < CELL_NEAR_START:
		_custom_path_index = 1

func remaining_order_path(destination: Vector3, limit: int = 16) -> Array[Vector3]:
	# Visual read-only copy. A stale path for a previous target must not
	# be displayed as the current route.
	var result: Array[Vector3] = []
	if not destination.is_finite() or not move_target.is_finite() or move_target.distance_to(destination) > CUSTOM_WAYPOINT_REACHED:
		return result
	var start: int = clampi(_custom_path_index, 0, _custom_path.size())
	for i: int in range(start, mini(_custom_path.size(), start + clampi(limit, 0, 32))):
		if _custom_path[i].is_finite():
			result.append(_custom_path[i])
	return result


func _current_custom_waypoint() -> Vector3:
	if _custom_path_index >= _custom_path.size():
		return Vector3.INF
	return _custom_path[_custom_path_index]


func _custom_path_finished() -> bool:
	if _route_waiting:
		return false
	if _custom_path.is_empty() or _custom_path_index >= _custom_path.size():
		return true
	# Walkable ground commands can snap a blocked click to a safe edge.
	# Finish at that actual endpoint, while preserving the requested
	# move_target for command history and gameplay code.
	var dist: float = global_position.distance_to(_custom_path[-1])
	return dist <= CUSTOM_TARGET_REACHED


const CELL_NEAR_START := 0.6


func _apply_or_request_navigation_velocity(desired_velocity: Vector3) -> void:
	desired_velocity.y = 0.0
	_set_nav_resting(false)
	if _agent.avoidance_enabled:
		_nav_velocity_pending = true
		_agent.velocity = desired_velocity
		return
	_apply_navigation_velocity(desired_velocity)


func _on_nav_velocity_computed(safe_velocity: Vector3) -> void:
	if not _nav_velocity_pending:
		return
	_nav_velocity_pending = false
	if not _state_accepts_navigation_velocity():
		return
	_apply_navigation_velocity(safe_velocity)


func _state_accepts_navigation_velocity() -> bool:
	return state in [
		STATE_MOVE,
		STATE_ATTACK_MOVE,
		STATE_ATTACK,
		STATE_BUILD,
		STATE_REPAIR,
		STATE_HARVEST,
	]


func _apply_navigation_velocity(next_velocity: Vector3) -> void:
	if not UnitTiming.enabled:
		_apply_navigation_velocity_impl(next_velocity)
		return
	var started: int = Time.get_ticks_usec()
	_apply_navigation_velocity_impl(next_velocity)
	UnitTiming.record(UnitTiming.MOVEMENT_APPLY, Time.get_ticks_usec() - started)


func _apply_navigation_velocity_impl(next_velocity: Vector3) -> void:
	next_velocity.y = 0.0
	velocity = next_velocity
	move_and_slide()
	# RVO/CharacterBody movement is authoritative even if a transform
	# notification is still queued for delivery.
	if _combat_index_group != &"":
		CombatIndex.sync_actor(self, _combat_index_group)


func _halt_navigation_velocity() -> void:
	_nav_velocity_pending = false
	velocity = Vector3.ZERO
	if _agent != null:
		_agent.velocity = Vector3.ZERO


func _check_stuck(delta: float) -> void:
	if _route_waiting or _custom_path_index >= _custom_path.size():
		_stuck_check_pos = global_position
		_stuck_check_time = 0.0
		return
	var speed: float = get_march_move_speed()
	if speed <= 0.1:
		_stuck_check_pos = global_position
		_stuck_check_time = 0.0
		return
	var moved: float = global_position.distance_to(_stuck_check_pos)
	var threshold: float = minf(STUCK_DIST_THRESHOLD, speed * STUCK_TIME_LIMIT * 0.4)
	if moved > threshold:
		_stuck_check_pos = global_position
		_stuck_check_time = 0.0
		_stuck_retries = 0
		return
	_stuck_check_time += delta
	var retry_interval: float = minf(STUCK_RETRY_MAX, STUCK_TIME_LIMIT * (1.0 + float(_stuck_retries)))
	if _stuck_check_time < retry_interval:
		return
	_stuck_retries = mini(_stuck_retries + 1, 4)
	# First retry still refreshes the route. For a repeated stall, try
	# rejoining the existing route from a free side step BEFORE asking
	# A* for another route. Keep attack/interaction recovery unchanged.
	var recovered: bool = false
	if _stuck_retries >= 2 and state in [STATE_MOVE, STATE_ATTACK_MOVE] and _route_revision == NavSystem.path_revision():
		recovered = _try_crowd_detour()
	if not recovered:
		NavSystem.record_crowd_replan()
		if _uses_melee_approach() or _uses_ranged_approach() or _uses_siege_approach():
			_plan_attack_path(float(data.get("attack_range", 0.0)) + _building_edge_radius(target), true)
		else:
			_plan_custom_path(move_target)
	_stuck_check_time = 0.0
	_stuck_check_pos = global_position


func _try_crowd_detour() -> bool:
	# An unfinished sidestep must not become the origin of another
	# sidestep. Let the caller refresh the original strategic route.
	if _crowd_rejoin_pending or state not in [STATE_MOVE, STATE_ATTACK_MOVE]:
		return false
	if not NavSystem.is_ready_for_queries() or not NavSystem.has_line_of_sight(global_position, global_position):
		return false
	var next: Vector3 = _current_custom_waypoint()
	if next == Vector3.INF:
		return false
	var forward: Vector3 = next - global_position
	forward.y = 0.0
	if forward.length_squared() < 4.0:
		return false
	forward = forward.normalized()
	var right := Vector3(forward.z, 0, -forward.x)
	# Prefer the right side when both alternatives can reuse the route.
	# Try both sides for a cheap rejoin BEFORE any full route request.
	var options: Array[Vector3] = []
	for side: float in [1.0, -1.0]:
		var raw: Vector3 = global_position + forward * 0.85 + right * side * 1.6
		var point := Vector3(roundf(raw.x), 0, roundf(raw.z))
		if point.distance_squared_to(global_position) <= CUSTOM_WAYPOINT_REACHED * CUSTOM_WAYPOINT_REACHED or not NavSystem.area_inside_grid(point, Vector2.ONE) or not NavSystem.has_line_of_sight(global_position, point):
			continue
		if _crowd_detour_clear(point):
			options.append(point)
	if _route_revision == NavSystem.path_revision() and _route_goal == move_target:
		for point: Vector3 in options:
			if not NavSystem.has_line_of_sight(point, next):
				continue
			var rejoined: Array[Vector3] = [point]
			for i: int in range(_custom_path_index, _custom_path.size()):
				rejoined.append(_custom_path[i])
			_custom_path = rejoined
			_custom_path_index = 0
			_crowd_rejoin_pending = true
			NavSystem.record_crowd_detour(true)
			return true
	# Neither side reconnects to the existing corridor. Use the
	# authoritative walkable-route planner in deterministic side order.
	for point: Vector3 in options:
		var route: Array[Vector3] = NavSystem.find_walkable_path(point, move_target)
		if route.is_empty():
			continue
		if route[0].distance_squared_to(point) > 0.01:
			route.push_front(point)
		_custom_path = route
		_custom_path_index = 0
		_crowd_rejoin_pending = true
		_route_revision = NavSystem.path_revision()
		_route_goal = move_target
		NavSystem.record_crowd_detour(false)
		return true
	return false

func _crowd_detour_clear(point: Vector3) -> bool:
	# Only inspect local indexed soldiers when a stall needs a detour.
	# A candidate is a suggestion to RVO, never a reserved teleport.
	for side: int in [team, GameState.enemy_team_of(team)]:
		if side == GameState.TEAM_NEUTRAL:
			continue
		for actor: Node in CombatIndex.candidates(StringName("team_%d" % side), point, CROWD_DETOUR_CLEARANCE, false):
			if not is_instance_valid(actor) or actor == self or not actor is Unit or actor.dead:
				continue
			var offset: Vector3 = actor.global_position - point
			offset.y = 0.0
			if offset.length_squared() < CROWD_DETOUR_CLEARANCE * CROWD_DETOUR_CLEARANCE:
				return false
	return true


func _reset_route_retry() -> void:
	_clear_attack_approach()
	_ranged_attempt_target_id = 0
	_siege_attempt_target_id = 0
	_leave_player_formation()
	_crowd_rejoin_pending = false
	_route_waiting = false
	_route_retry_left = 0.0
	_route_goal = Vector3.INF
	_clear_stuck_tracker()

func _clear_stuck_tracker() -> void:
	_passage_axis = Vector3.ZERO
	_stuck_check_pos = global_position
	_stuck_check_time = 0.0
	_stuck_retries = 0
	_path_trace_timer = 0.0


func _emit_path_trace(delta: float, tag: String) -> void:
	if not PATH_TRACE_ENABLED:
		return
	# Only log selected friendly units so a 100-unit battle doesn't
	# flood the trace with every walker's path.
	if not selected:
		return
	_path_trace_timer -= delta
	if _path_trace_timer > 0.0:
		return
	_path_trace_timer = PATH_TRACE_INTERVAL
	var next_pos: Vector3 = _current_custom_waypoint()
	if next_pos == Vector3.INF:
		next_pos = move_target
	var dist_to_target: float = global_position.distance_to(move_target)
	var path_summary: String = ""
	if _custom_path.is_empty():
		path_summary = "path=[]"
	else:
		var head_n: int = mini(_custom_path.size(), 4)
		var pts: Array[String] = []
		for i in range(head_n):
			pts.append("(%.1f,%.1f)" % [_custom_path[i].x, _custom_path[i].z])
		if _custom_path.size() > head_n:
			pts.append("…+%d" % (_custom_path.size() - head_n))
		path_summary = "path[%d,@%d]=%s" % [_custom_path.size(), _custom_path_index, ",".join(pts)]
	print("[path] %s id=%s pos=(%.1f,%.1f) tgt=(%.1f,%.1f) dist=%.1f next=(%.1f,%.1f) stuck=%.2fs %s" % [
		tag, str(unit_id),
		global_position.x, global_position.z,
		move_target.x, move_target.z,
		dist_to_target,
		next_pos.x, next_pos.z,
		_stuck_check_time,
		path_summary,
	])


func _face(at: Vector3) -> void:
	var to_at := at - global_position
	to_at.y = 0.0
	if to_at.length() < 0.01:
		return
	var target_yaw := atan2(to_at.x, to_at.z)
	# Rate-based smoothing: 12.0/s == the old 0.2-per-tick at 60 Hz physics,
	# but stays correct if the physics tick rate ever changes.
	var t: float = clampf(FACING_TURN_RATE * get_physics_process_delta_time(), 0.0, 1.0)
	rotation.y = lerp_angle(rotation.y, target_yaw, t)


func _perform_attack() -> void:
	if not is_instance_valid(target) or not can_attack_target(target):
		return
	var t_arch: StringName = &""
	if target.has_method("get_archetype"):
		t_arch = target.get_archetype()
	var target_faction: StringName = &""
	if target.has_method("get_faction_id"):
		target_faction = target.get_faction_id()
	var dmg: int = int(data.damage) if _target_has_counter_immunity(target) else FactionDB.damage_after_bonus(data.archetype, t_arch, data.damage, get_faction_id(), target_faction)
	var signature_mult: float = _target_counter_bonus_multiplier(_signature_damage_multiplier(target, target_faction), target)
	dmg = int(round(float(dmg) * signature_mult))
	dmg = int(round(float(dmg) * _moving_accuracy_damage_multiplier()))
	dmg = int(round(float(dmg) * _pack_damage_multiplier()))
	dmg = int(round(float(dmg) * _tech_attack_damage_multiplier()))
	dmg = int(round(float(dmg) * _dardanor_roster_damage_multiplier(target)))
	dmg = int(round(float(dmg) * _foundrys_echo_damage_multiplier()))
	# Apply active damage buff (e.g. Bloodlust).
	var dmg_mult := 1.0
	for buff in _buffs:
		if buff.kind == "damage_mult":
			dmg_mult *= float(buff.value)
	for effect in _status_effects:
		if effect.get("kind", &"") == &"damage_mult":
			dmg_mult *= max(0.01, float(effect.get("value", 1.0)))
	if dmg_mult != 1.0:
		dmg = int(round(float(dmg) * dmg_mult))
	if is_siege() and target is Building:
		dmg = int(round(float(dmg) * float(data.get("building_damage_mult", 1.0))))
	# Track if target was alive before damage so we can credit a kill.
	var target_was_alive := not _is_dead(target)
	var target_hp_before: int = _target_hp(target)
	var hit_pos: Vector3 = _signature_on_hit_target_pos(target)
	var visible_impact: bool = target is Node3D and target.is_visible_in_tree()
	var visible_attack: bool = visible_impact and is_visible_in_tree() and not _in_fog
	_play_model_anim("attack", 0.6)
	if is_siege() and visible_attack:
		_siege_attack_feedback(hit_pos)
	elif data.archetype == FactionDB.ARCH_RANGED and visible_attack:
		MuzzleFlashFxScript.spawn(_effect_parent(), global_position, hit_pos, GameState.team_overlay_color(team))
		# Cosmetic tracer — damage below stays instant; the impact spark
		# spawns when the arrow lands instead of on the same frame.
		ArrowProjectileFxScript.spawn(_effect_parent(), global_position + Vector3(0, 1.25, 0), hit_pos, GameState.team_overlay_color(team))
	_apply_direct_damage(target, dmg, max(_vela_pierce_ratio(), _attack_pierce_ratio()))
	var target_killed: bool = target_was_alive and _is_dead(target)
	var damage_dealt: int = _damage_dealt_to_target(target, target_hp_before, dmg)
	if is_siege() and data.get("siege_kind") == &"catapult":
		# Splash affects at most five other enemy troops, never allies or buildings.
		var splash: int = maxi(1, int(round(float(dmg) * CrownSiegeScript.SPLASH_FRACTION)))
		_apply_limited_area_damage(hit_pos, CrownSiegeScript.SPLASH_RADIUS, splash, target, CrownSiegeScript.SPLASH_LIMIT)
	elif data.archetype != FactionDB.ARCH_RANGED and visible_impact:
		HitFxScript.spawn(_effect_parent(), hit_pos)
	_apply_life_drain_on_hit(damage_dealt)
	_apply_roster_on_hit(target, dmg, target_killed, hit_pos)
	_apply_signature_on_hit(target, dmg)
	# If we just killed a unit (not building), award XP to the nearest friendly hero.
	if target_killed and target is Unit:
		_award_kill_xp(target as Unit)


func _siege_attack_feedback(hit_pos: Vector3) -> void:
	if _headless() or not is_visible_in_tree() or _visual_tier == CrownVisualBudget.OUTSIDE:
		return
	if data.get("siege_kind") == &"catapult":
		CrownSiegeScript.launch(_effect_parent(), global_position + Vector3.UP * 1.1, hit_pos + Vector3.UP * 0.35)
	var model := _visual_root.get_node_or_null("SiegeVisual") as Node3D
	if model == null:
		return
	if _crown_attack_tween != null and _crown_attack_tween.is_valid():
		_crown_attack_tween.kill()
	model.position = Vector3.ZERO
	var recoil: float = -0.14 if data.get("siege_kind") == &"catapult" else 0.22
	_crown_attack_tween = create_tween()
	_crown_attack_tween.tween_property(model, "position:z", recoil, 0.12)
	_crown_attack_tween.tween_property(model, "position:z", 0.0, 0.24)


func _target_hp(hit_target: Node) -> int:
	if hit_target == null or not is_instance_valid(hit_target):
		return 0
	if "hp" in hit_target:
		return int(hit_target.hp)
	return 0


func _damage_dealt_to_target(hit_target: Node, before_hp: int, fallback_damage: int) -> int:
	if hit_target == null or not is_instance_valid(hit_target):
		return fallback_damage
	if not ("hp" in hit_target):
		return fallback_damage
	return max(0, before_hp - int(hit_target.hp))


func _apply_life_drain_on_hit(damage_dealt: int) -> void:
	if unit_id != &"zeb_caretaker" or damage_dealt <= 0:
		return
	var ratio: float = ZEB_LIFE_DRAIN_BASE_RATIO
	if level >= 3:
		ratio = 1.0
	elif level >= 2:
		ratio = 0.75
	heal(max(1, int(round(float(damage_dealt) * ratio))))


func _award_kill_xp(victim: Unit) -> void:
	# XP rule: killer gets credit. If killer is a hero, gain own XP.
	# If killer is a regular unit, the nearest friendly hero within 30m of the
	# kill site gets a small share (assist). This keeps heroes leveling without
	# requiring micro.
	var xp_value: int = max(10, int(victim.get_cost() * 0.2))
	xp_value = max(1, int(round(float(xp_value) * _xp_gain_multiplier())))
	if get_faction_id() == &"mirgath":
		GameState.add_gold(team, THRONG_WAGES_KILL_GOLD)
	if data.archetype == FactionDB.ARCH_HERO:
		gain_xp(xp_value)
		return
	# Find a friendly hero close to the victim and award assist XP.
	var hero := _find_nearest_friendly_hero(victim.global_position, 30.0)
	if hero != null:
		hero.gain_xp(int(xp_value * 0.5))


func _xp_gain_multiplier() -> float:
	return max(0.0, _tech_effect_mult(&"xp_gain_mult"))


func _find_nearest_friendly_hero(at: Vector3, radius: float) -> Unit:
	var best: Unit = null
	var best_d := radius
	for n in CombatIndex.candidates(StringName("team_%d" % team), at, radius):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if u.get_archetype() != FactionDB.ARCH_HERO:
			continue
		var d: float = u.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = u
	return best


func _find_enemy_in_range(radius: float, spread_melee: bool = false) -> Node3D:
	if not UnitTiming.enabled:
		return _find_enemy_in_range_impl(radius, spread_melee)
	var started: int = Time.get_ticks_usec()
	var found: Node3D = _find_enemy_in_range_impl(radius, spread_melee)
	UnitTiming.record(UnitTiming.ACQUIRE, Time.get_ticks_usec() - started)
	return found


func _find_enemy_in_range_impl(radius: float, spread_melee: bool = false) -> Node3D:
	var enemy_team := GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return null
	var nearest: Node3D = null
	var best := radius
	var origin: Vector3 = global_position
	# Preserve unit-before-building priority for equal distances.
	var enemies: Array[Node] = CombatIndex.candidates(StringName("team_%d" % enemy_team), origin, radius, false)
	for u: Node in enemies:
		if not is_instance_valid(u) or not can_attack_target(u):
			continue
		if _is_dead(u):
			continue
		var d: float = u.global_position.distance_to(origin)
		if d < best or (d == best and nearest != null and CombatIndex.earlier(u, nearest)):
			best = d
			nearest = u
	# Buildings win only when strictly nearer than the chosen unit.
	# Narrow the second broad-phase query without changing the tie rule.
	if nearest != null and best == 0.0:
		return nearest
	var nearest_is_building: bool = false
	for b in CombatIndex.candidates(StringName("buildings_team_%d" % enemy_team), origin, best, false):
		if not is_instance_valid(b):
			continue
		if _is_dead(b):
			continue
		var d: float = b.global_position.distance_to(origin)
		if d < best or (d == best and nearest_is_building and CombatIndex.earlier(b, nearest)):
			best = d
			nearest = b
			nearest_is_building = true
	if spread_melee and nearest is Unit and enemies.size() > 1:
		return _distributed_melee_target(nearest as Unit, enemies, radius, best)
	return nearest


func _uses_melee_distribution() -> bool:
	# Restrict the new preference to ordinary advancing melee soldiers.
	# Explicit attacks, special summons, heroes and LAN targeting retain
	# their existing decisions until a synchronized simulation is tested.
	return state == STATE_ATTACK_MOVE and get_archetype() == FactionDB.ARCH_MELEE and not is_hero() and not can_build() and not is_siege() and not _can_fire_while_attack_moving() and not has_meta("temporary_summon") and not has_meta("mirage_decoy") and not MultiplayerState.has_multiplayer_match()


func _distributed_melee_target(nearest: Unit, enemies: Array[Node], radius: float, nearest_distance: float) -> Unit:
	# A preference, not an increase in acquisition/attack range. Keep
	# productive focus fire and never leave an immediately attackable
	# target for one requiring a chase. No retargeting during an attack.
	if enemies.size() > MELEE_SPREAD_MAX_CANDIDATES or not NavSystem.is_ready_for_queries():
		return nearest
	var origin: Vector3 = global_position
	var reach: float = float(data.get("attack_range", 0.0))
	var limit: float = minf(radius, nearest_distance + MELEE_SPREAD_EXTRA_DISTANCE)
	if nearest_distance <= reach:
		limit = minf(limit, reach)
	var options: Dictionary = {}
	options[nearest.get_instance_id()] = nearest
	for candidate: Node in enemies:
		if not is_instance_valid(candidate) or candidate == nearest or not candidate is Unit:
			continue
		var foe := candidate as Unit
		if foe.dead or foe.team != GameState.enemy_team_of(team) or not can_attack_target(foe):
			continue
		var distance: float = origin.distance_to(foe.global_position)
		if distance >= radius or distance > limit:
			continue
		if not NavSystem.has_line_of_sight(origin, foe.global_position):
			continue
		options[foe.get_instance_id()] = foe
	if options.size() < 2:
		return nearest
	# Count nearby actual attack commitments once. Very dense cells
	# fall back to the exact nearest rule, avoiding quadratic work.
	var ally_radius: float = limit + MELEE_SPREAD_ALLY_MARGIN
	var allies: Array[Node] = CombatIndex.candidates(StringName("team_%d" % team), origin, ally_radius, false)
	if allies.size() > MELEE_SPREAD_MAX_CANDIDATES:
		return nearest
	var load: Dictionary = {}
	for actor: Node in allies:
		if not is_instance_valid(actor) or actor == self or not actor is Unit:
			continue
		var ally := actor as Unit
		if ally.dead or ally.team != team or ally.state != STATE_ATTACK or ally.get_archetype() != FactionDB.ARCH_MELEE or not ally.can_attack() or ally._is_hard_disabled() or not is_instance_valid(ally.target):
			continue
		var id: int = ally.target.get_instance_id()
		if not options.has(id) or origin.distance_to(ally.global_position) > ally_radius:
			continue
		if ally.global_position.distance_to(ally.target.global_position) > float(ally.data.get("attack_range", 0.0)) + MELEE_SPREAD_ALLY_MARGIN:
			continue
		load[id] = int(load.get(id, 0)) + 1
	CombatIndex.record_melee_distribution()
	var best_load: int = int(load.get(nearest.get_instance_id(), 0))
	if best_load < MELEE_SPREAD_CROWD:
		return nearest
	var best: Unit = nearest
	var best_distance: float = nearest_distance
	for id: int in options:
		var count: int = int(load.get(id, 0))
		var foe: Unit = options[id]
		var distance: float = origin.distance_to(foe.global_position)
		if count < best_load or (count == best_load and (distance < best_distance or (distance == best_distance and CombatIndex.earlier(foe, best)))):
			best = foe
			best_load = count
			best_distance = distance
	if best != nearest:
		CombatIndex.record_melee_redirect()
	return best


func _try_auto_acquire_enemy() -> bool:
	if not can_attack():
		return false
	var acquire_radius: float = float(data.attack_range)
	if not (_can_fire_while_attack_moving() and state == STATE_ATTACK_MOVE):
		acquire_radius *= AUTO_ACQUIRE_RANGE_MULT
	var enemy := _find_enemy_in_range(acquire_radius, _uses_melee_distribution())
	if enemy == null:
		return false
	if _can_fire_while_attack_moving() and state == STATE_ATTACK_MOVE:
		target = enemy
		if attack_cooldown_left <= 0.0:
			_perform_attack()
			attack_cooldown_left = _effective_attack_cooldown()
		return false
	_leave_player_formation()
	_clear_attack_approach()
	_ranged_attempt_target_id = 0
	_siege_attempt_target_id = 0
	target = enemy
	state = STATE_ATTACK
	return true


func _can_fire_while_attack_moving() -> bool:
	return unit_id == &"horse_archer" or unit_id == &"falcon_rider" or has_status_effect(&"fire_while_moving")


func _moving_accuracy_damage_multiplier() -> float:
	if state != STATE_ATTACK_MOVE or not _can_fire_while_attack_moving():
		return 1.0
	return _tech_effect_mult(&"moving_accuracy_mult")


func is_siege() -> bool:
	return data.get("archetype", &"") == FactionDB.ARCH_SIEGE


func can_attack_target(candidate: Node) -> bool:
	if candidate == null or not is_instance_valid(candidate):
		return false
	if not is_siege():
		return true
	if _is_dead(candidate) or not ("team" in candidate) or int(candidate.get("team")) != GameState.enemy_team_of(team):
		return false
	if data.get("siege_kind", &"") == &"ram":
		return candidate is Building
	return candidate is Unit or candidate is Building


func can_attack() -> bool:
	return not data.is_empty() and int(data.get("damage", 0)) > 0


func can_build() -> bool:
	return not data.is_empty() and bool(data.get("can_build", false))


func _builder_build_speed_multiplier() -> float:
	if unit_id == &"censurer" and get_faction_id() == &"ashen":
		return CENSURER_BUILD_SPEED_MULT
	return 1.0


func can_build_structure(p_building_id: StringName) -> bool:
	if state == STATE_DEAD or not can_build():
		return false
	if _is_regrown_tree_build(p_building_id):
		return unit_id == &"grovekeeper" and get_faction_id() == &"verdant"
	# Only catalog-placeable structures — keeps and signature-producer
	# upgrades exist in the catalog but cannot be hand-placed, and an
	# unfiltered catalog check let crafted commands order them built.
	return FactionDB.placeable_building_ids().has(p_building_id)


func set_fog_visible(v: bool) -> void:
	if v == not _in_fog:
		return  # no change
	_in_fog = not v
	_visual_check_left = 0.0
	if v:
		# Becoming visible — restore selection-layer bit.
		if _fog_layer_cache != 0:
			collision_layer = _fog_layer_cache
			_fog_layer_cache = 0
		visible = true
	else:
		if team != GameState.human_team and Selection.units.has(self):
			Selection.clear()
		# Becoming hidden — drop physics layer so raycasts can't pick us.
		if _fog_layer_cache == 0 and collision_layer != 0:
			_fog_layer_cache = collision_layer
		collision_layer = 0
		visible = false


func _build_tick(_delta: float) -> void:
	# Already spawned the building: idle adjacent until it finishes or dies.
	if _build_spawned != null:
		velocity = Vector3.ZERO
		move_and_slide()
		var done := not is_instance_valid(_build_spawned)
		if not done and "dead" in _build_spawned and _build_spawned.dead:
			done = true
		if not done and "under_construction" in _build_spawned and not _build_spawned.under_construction:
			done = true
		if done:
			_build_spawned = null
			_build_pending_id = &""
			state = STATE_IDLE
		return
	# Walking to site.
	var to_site: Vector3 = _build_target_pos - global_position
	to_site.y = 0.0
	if to_site.length() <= BUILD_ARRIVE_RADIUS:
		_spawn_pending_building()
		return
	if (_custom_path.is_empty()
			or move_target.distance_to(_build_target_pos) > CUSTOM_WAYPOINT_REACHED
			or _custom_path_index >= _custom_path.size()):
		move_target = _build_target_pos
		_plan_custom_path(_build_target_pos)
	_step_along_path()
	_check_stuck(_delta)


func _repair_tick(delta: float) -> void:
	if _repair_target == null or not is_instance_valid(_repair_target):
		_finish_repair()
		return
	if "dead" in _repair_target and _repair_target.dead:
		_finish_repair()
		return
	if "under_construction" in _repair_target and _repair_target.under_construction:
		_finish_repair()
		return
	if "hp" in _repair_target and "max_hp" in _repair_target and _repair_target.hp >= _repair_target.max_hp:
		_finish_repair()
		return
	var pos: Vector3 = _repair_target.global_position
	var to_b: Vector3 = pos - global_position
	to_b.y = 0.0
	if to_b.length() > REPAIR_RANGE:
		_agent.target_position = pos
		if move_target.distance_to(pos) > CUSTOM_WAYPOINT_REACHED or _custom_path_finished() or _custom_path.is_empty():
			move_target = pos
			_plan_custom_path(pos)
		_step_along_path()
		_check_stuck(delta)
		return
	velocity = Vector3.ZERO
	move_and_slide()
	_face(pos)
	_repair_accum += REPAIR_RATE * delta
	var whole := int(floor(_repair_accum))
	if whole > 0:
		_repair_accum -= float(whole)
		if _repair_target.has_method("heal"):
			_repair_target.heal(whole)


func _harvest_tick(delta: float) -> void:
	if not _harvest_target_valid():
		_finish_harvest()
		return
	if not _harvest_dropoff_valid():
		_harvest_dropoff = _nearest_harvest_dropoff()
		if _harvest_dropoff == null:
			_finish_harvest()
			return
	if _harvest_returning or _harvest_cargo >= HARVEST_CARGO_CAPACITY:
		_harvest_returning = true
		_move_or_deposit_harvest()
		return
	_move_or_gather_harvest(delta)


func _building_edge_radius(node: Node) -> float:
	if node != null and node.has_method("get_footprint"):
		var fp: Vector2 = node.get_footprint()
		return maxf(fp.x, fp.y) * 0.5
	return 0.0


func _move_or_gather_harvest(delta: float) -> void:
	var source_node := _harvest_target as Node3D
	if source_node == null:
		_finish_harvest()
		return
	var source_pos: Vector3 = source_node.global_position
	var to_source: Vector3 = source_pos - global_position
	to_source.y = 0.0
	var gather_range: float = HARVEST_RANGE + _building_edge_radius(source_node)
	if to_source.length() > gather_range:
		_agent.target_position = source_pos
		# Re-plan if target shifted, path is empty, OR path was consumed
		# without us reaching gather range (otherwise the worker stops at
		# the last waypoint and never closes the remaining metres).
		if (move_target.distance_to(source_pos) > CUSTOM_WAYPOINT_REACHED
				or _custom_path.is_empty()
				or _custom_path_index >= _custom_path.size()):
			move_target = source_pos
			_plan_custom_path(source_pos)
		_step_along_path()
		_check_stuck(delta)
		_emit_path_trace(delta, "HRV-G d=%.1f r=%.1f" % [to_source.length(), gather_range])
		return
	velocity = Vector3.ZERO
	move_and_slide()
	_face(source_pos)
	var source_rate: float = float(_harvest_target.call("harvest_gold_per_second")) if _harvest_target.has_method("harvest_gold_per_second") else 0.0
	if source_rate <= 0.0:
		return
	_harvest_accum += source_rate * delta
	var whole: int = int(floor(_harvest_accum))
	if whole <= 0:
		return
	_harvest_accum -= float(whole)
	var room: int = max(0, HARVEST_CARGO_CAPACITY - _harvest_cargo)
	var gathered: int = min(room, whole)
	_harvest_cargo += gathered
	if whole > gathered:
		_harvest_accum += float(whole - gathered)
	if _harvest_cargo >= HARVEST_CARGO_CAPACITY:
		_harvest_returning = true


func _move_or_deposit_harvest() -> void:
	var dropoff_node := _harvest_dropoff as Node3D
	if dropoff_node == null:
		_finish_harvest()
		return
	var dropoff_pos: Vector3 = dropoff_node.global_position
	var to_dropoff: Vector3 = dropoff_pos - global_position
	to_dropoff.y = 0.0
	var deposit_range: float = HARVEST_DROPOFF_RANGE + _building_edge_radius(dropoff_node)
	if to_dropoff.length() > deposit_range:
		_agent.target_position = dropoff_pos
		if (move_target.distance_to(dropoff_pos) > CUSTOM_WAYPOINT_REACHED
				or _custom_path.is_empty()
				or _custom_path_index >= _custom_path.size()):
			move_target = dropoff_pos
			_plan_custom_path(dropoff_pos)
		_step_along_path()
		_check_stuck(get_physics_process_delta_time())
		_emit_path_trace(get_physics_process_delta_time(), "HRV-D d=%.1f r=%.1f" % [to_dropoff.length(), deposit_range])
		return
	velocity = Vector3.ZERO
	move_and_slide()
	_face(dropoff_pos)
	if _harvest_cargo > 0:
		GameState.add_gold(team, _harvest_cargo)
	_harvest_cargo = 0
	_harvest_returning = false
	if _harvest_target_valid():
		var source_node := _harvest_target as Node3D
		if source_node == null:
			_finish_harvest()
			return
		move_target = source_node.global_position
		_agent.target_position = move_target
		# Force a fresh path back to the source — otherwise the old
		# deposit-path waypoints are still queued and the worker would
		# step back toward the keep on the very next tick.
		_plan_custom_path(move_target)


func _harvest_target_valid() -> bool:
	if _harvest_target == null or not is_instance_valid(_harvest_target):
		return false
	if not (_harvest_target is Node3D):
		return false
	if not _harvest_target.has_method("is_harvest_source") or not _harvest_target.is_harvest_source():
		return false
	if "team" in _harvest_target and int(_harvest_target.get("team")) != team:
		return false
	return true


func _harvest_dropoff_valid() -> bool:
	if _harvest_dropoff == null or not is_instance_valid(_harvest_dropoff):
		return false
	if not (_harvest_dropoff is Node3D):
		return false
	if "dead" in _harvest_dropoff and _harvest_dropoff.dead:
		return false
	if "under_construction" in _harvest_dropoff and _harvest_dropoff.under_construction:
		return false
	return _harvest_dropoff.has_method("is_keep") and _harvest_dropoff.is_keep()


func _nearest_harvest_dropoff() -> Node:
	var player = GameState.get_player(team)
	if player == null:
		return null
	var best: Node = null
	var best_d: float = INF
	for building in player.buildings:
		if not is_instance_valid(building):
			continue
		var building_node := building as Node3D
		if building_node == null:
			continue
		if not (building.has_method("is_keep") and building.is_keep()):
			continue
		if "dead" in building and building.dead:
			continue
		if "under_construction" in building and building.under_construction:
			continue
		var d: float = building_node.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = building
	return best


func _finish_harvest() -> void:
	_clear_harvest_assignment()
	velocity = Vector3.ZERO
	state = STATE_IDLE


func _finish_repair() -> void:
	_repair_target = null
	_repair_accum = 0.0
	velocity = Vector3.ZERO
	state = STATE_IDLE


func _spawn_pending_building() -> void:
	if _build_pending_id == &"":
		state = STATE_IDLE
		return
	if _is_regrown_tree_build(_build_pending_id):
		var tree_data: Dictionary = FactionDB.building(_build_pending_id)
		var tree_cost: int = int(tree_data.get("cost", 0))
		if tree_cost > 0 and not GameState.spend(team, tree_cost):
			_build_pending_id = &""
			state = STATE_IDLE
			GameState.notify_placement_denied(team, _build_pending_id, "not enough gold")
			return
		_spawn_regrown_tree(_build_target_pos)
		_build_pending_id = &""
		_build_spawned = null
		velocity = Vector3.ZERO
		move_and_slide()
		state = STATE_IDLE
		return
	var bdata := FactionDB.building(_build_pending_id)
	if bdata.is_empty():
		state = STATE_IDLE
		return
	if CrownBarrierScript.is_barrier(_build_pending_id) and not CrownBarrierScript.can_place(get_tree(), _build_target_pos, bdata.footprint):
		GameState.notify_placement_denied(team, _build_pending_id, "occupied fortification site")
		_build_pending_id = &""
		state = STATE_IDLE
		_halt_navigation_velocity()
		return
	if _build_pending_id == &"siege_workshop" and not CrownBarrierScript.can_place(get_tree(), _build_target_pos, bdata.footprint, false):
		GameState.notify_placement_denied(team, _build_pending_id, "occupied workshop site")
		_build_pending_id = &""
		state = STATE_IDLE
		_halt_navigation_velocity()
		return
	# Spend gold at start-of-construction rather than dispatch. Player
	# may have spent the reserved gold elsewhere between command and
	# arrival — bail gracefully if so.
	var cost: int = int(bdata.get("cost", 0))
	if cost > 0 and not GameState.spend(team, cost):
		_build_pending_id = &""
		state = STATE_IDLE
		GameState.notify_placement_denied(team, _build_pending_id, "not enough gold")
		return
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var b: Node3D = BuildingScript.new()
	b.setup(_build_pending_id, team, false)
	if b.has_method("apply_builder_build_speed"):
		b.apply_builder_build_speed(_builder_build_speed_multiplier())
	_building_parent().add_child(b)
	b.global_position = _build_target_pos
	_build_spawned = b
	velocity = Vector3.ZERO
	move_and_slide()


func _building_parent() -> Node:
	# Prefer a Node3D host — spawn_tree_prop and friends require one, and a
	# plain-Node current_scene (e.g. a scene-bound probe) is not a valid
	# parent for world geometry.
	var scene: Node = get_tree().current_scene
	if scene is Node3D:
		return scene
	var parent_node: Node = get_parent()
	if parent_node != null:
		return parent_node
	return get_tree().root


func _is_dead(n: Node) -> bool:
	if n == null or not is_instance_valid(n):
		return true
	if "dead" in n and n.dead:
		return true
	return false


func _ignores_splash_damage(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.has_method("has_status_effect") and n.has_status_effect(&"ignore_splash")


func _update_hpbar() -> void:
	if _hpbar_fg == null:
		return
	var ratio := float(hp) / float(max_hp) if max_hp > 0 else 0.0
	# A stationary health value does not require a mesh update. Keep the
	# original billboard geometry (individual for each unit), including
	# the left-aligned fill, and handle selection independently of HP.
	if ratio != _hpbar_last_ratio:
		var fg_mesh: QuadMesh = _hpbar_fg.mesh as QuadMesh
		if fg_mesh != null:
			fg_mesh.size = Vector2(0.96 * max(0.001, ratio), fg_mesh.size.y)
		_hpbar_fg.position.x = -((1.0 - ratio) * 0.48)
		_hpbar_last_ratio = ratio
	var visible_now := selected or ratio < 1.0
	if _hpbar_bg.visible != visible_now:
		_hpbar_bg.visible = visible_now
	if _hpbar_fg.visible != visible_now:
		_hpbar_fg.visible = visible_now


# --- Public API ---


func move_to(world_pos: Vector3) -> void:
	if state == STATE_DEAD:
		return
	set_formation_march_limit(0.0)
	_clear_harvest_assignment()
	_reset_charge_window()
	move_target = world_pos
	target = null
	_agent.target_position = world_pos
	state = STATE_MOVE
	_reset_route_retry()
	_plan_custom_path(world_pos)


func attack_move_to(world_pos: Vector3) -> void:
	if state == STATE_DEAD:
		return
	set_formation_march_limit(0.0)
	_clear_harvest_assignment()
	_reset_charge_window()
	move_target = world_pos
	target = null
	_agent.target_position = world_pos
	state = STATE_ATTACK_MOVE
	_reset_route_retry()
	_plan_custom_path(world_pos)


func attack_target(t: Node3D) -> void:
	if state == STATE_DEAD or t == null or not can_attack_target(t):
		return
	set_formation_march_limit(0.0)
	if not can_attack():
		move_to(t.global_position)
		return
	_clear_harvest_assignment()
	target = t
	_agent.target_position = t.global_position
	state = STATE_ATTACK
	_reset_route_retry()
	_custom_path.clear()
	_custom_path_index = 0


func start_repair(b: Node) -> void:
	if state == STATE_DEAD or not can_build():
		return
	if b == null or not is_instance_valid(b):
		return
	if "team" in b and b.team != team:
		return
	_clear_harvest_assignment()
	_repair_target = b
	_repair_accum = 0.0
	target = null
	if "global_position" in b:
		move_target = b.global_position
		_agent.target_position = b.global_position
	state = STATE_REPAIR
	_reset_route_retry()
	_plan_custom_path(move_target)


func start_harvest(source: Node) -> bool:
	if state == STATE_DEAD or not can_build():
		return false
	if source == null or not is_instance_valid(source):
		return false
	var source_node := source as Node3D
	if source_node == null:
		return false
	if not source.has_method("is_harvest_source") or not source.is_harvest_source():
		return false
	if "team" in source and int(source.get("team")) != team:
		return false
	var dropoff: Node = _nearest_harvest_dropoff()
	if dropoff == null:
		return false
	var dropoff_node := dropoff as Node3D
	if dropoff_node == null:
		return false
	if not source.has_method("can_accept_harvester") or not source.can_accept_harvester(self):
		return false
	if _harvest_target != source:
		_clear_harvest_assignment()
	if not source.has_method("assign_harvester") or not source.assign_harvester(self):
		return false
	_harvest_target = source
	_harvest_dropoff = dropoff
	_harvest_returning = _harvest_cargo >= HARVEST_CARGO_CAPACITY
	_harvest_accum = 0.0
	_repair_target = null
	_repair_accum = 0.0
	_build_pending_id = &""
	_build_spawned = null
	target = null
	var destination: Vector3 = dropoff_node.global_position if _harvest_returning else source_node.global_position
	move_target = destination
	_agent.target_position = destination
	state = STATE_HARVEST
	_reset_route_retry()
	_plan_custom_path(destination)
	return true


func pending_structure_id() -> StringName:
	# An existing foundation is already counted and paid for.
	if state == STATE_BUILD and not is_instance_valid(_build_spawned):
		return _build_pending_id
	return &""


func pending_structure_position() -> Vector3:
	return _build_target_pos if pending_structure_id() != &"" else Vector3.INF


func start_build(p_building_id: StringName, world_pos: Vector3) -> void:
	if not can_build_structure(p_building_id):
		return
	_clear_harvest_assignment()
	if _try_instant_deploy_building(p_building_id, world_pos):
		return
	_build_pending_id = p_building_id
	_build_target_pos = world_pos
	_build_spawned = null
	move_target = world_pos
	target = null
	_agent.target_position = world_pos
	state = STATE_BUILD
	_reset_route_retry()
	_plan_custom_path(world_pos)


func _try_instant_deploy_building(p_building_id: StringName, world_pos: Vector3) -> bool:
	if not _can_instant_deploy_building(p_building_id):
		return false
	var bdata := FactionDB.building(p_building_id)
	if bdata.is_empty():
		return false
	# Instant deploy still happens here (e.g. cog_tinker turret), so the
	# cost must be paid right now — there is no walk-to-site phase.
	var cost: int = int(bdata.get("cost", 0))
	if cost > 0 and not GameState.spend(team, cost):
		GameState.notify_placement_denied(team, p_building_id, "not enough gold")
		return false
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var b: Node3D = BuildingScript.new()
	b.setup(p_building_id, team, true)
	_building_parent().add_child(b)
	b.global_position = world_pos
	b.set_meta("instant_deployed_by", unit_id)
	_build_pending_id = &""
	_build_spawned = null
	target = null
	velocity = Vector3.ZERO
	state = STATE_IDLE
	return true


func _can_instant_deploy_building(p_building_id: StringName) -> bool:
	if unit_id != &"cog_tinker" or p_building_id != &"tower":
		return false
	if get_faction_id() != &"pirust":
		return false
	return _instant_deployed_tower_count() < COG_TINKER_INSTANT_TURRET_CAP


func _is_regrown_tree_build(p_building_id: StringName) -> bool:
	return p_building_id == VERDANT_TREE_ID


func _ignores_tree_blockers() -> bool:
	return unit_id == &"tusker_rider" and get_faction_id() == &"mirgath"


func _spawn_regrown_tree(world_pos: Vector3) -> Node3D:
	var tree: Node3D = MapWorldBuilder.spawn_tree_prop(_building_parent(), world_pos, rotation.y, REGROWN_TREE_SCALE, true, team)
	tree.set_meta("source_unit", String(unit_id))
	tree.set_meta("faction", String(get_faction_id()))
	return tree


func _instant_deployed_tower_count() -> int:
	var count: int = 0
	for b in get_tree().get_nodes_in_group("buildings_team_%d" % team):
		if not is_instance_valid(b):
			continue
		if "dead" in b and b.dead:
			continue
		if not (b.has_method("get_building_id") and b.get_building_id() == &"tower"):
			continue
		if b.has_meta("instant_deployed_by") and b.get_meta("instant_deployed_by") == &"cog_tinker":
			count += 1
	return count


func stop() -> void:
	set_formation_march_limit(0.0)
	_clear_harvest_assignment()
	target = null
	velocity = Vector3.ZERO
	state = STATE_IDLE
	_custom_path.clear()
	_custom_path_index = 0
	_reset_route_retry()
	_halt_navigation_velocity()


func apply_damage(amount: int, source: Object = null) -> void:
	if state == STATE_DEAD:
		return
	if _try_tech_dodge_first_attack(source):
		return
	var final_amount: int = _incoming_damage_after_faction_hooks(amount, source)
	_apply_final_damage(final_amount, source)


func apply_piercing_damage(amount: int, pierce_ratio: float, source: Object = null) -> void:
	if state == STATE_DEAD:
		return
	if _try_tech_dodge_first_attack(source):
		return
	var final_amount: int = _incoming_damage_after_faction_hooks(amount, source)
	if final_amount < amount:
		var ignored: int = int(round(float(amount - final_amount) * clampf(pierce_ratio, 0.0, 1.0)))
		final_amount += ignored
	_apply_final_damage(final_amount, source)


func _apply_final_damage(final_amount: int, source: Object = null) -> void:
	if final_amount <= 0:
		return
	hp -= final_amount
	if unit_id == &"skullpaint" and hp > 0 and hp <= int(floor(float(max_hp) * 0.5)):
		_activate_skullpaint_frenzy()
	if hp <= 0:
		hp = 0
		_die(source)


func _die(source: Object = null) -> void:
	_clear_attack_approach()
	_ranged_attempt_target_id = 0
	_siege_attempt_target_id = 0
	_leave_player_formation()
	_clear_harvest_assignment()
	state = STATE_DEAD
	if unit_id == &"master_korrin":
		_refresh_team_mechanical_unit_max_hp()
	if unit_id == &"the_brass_judge":
		_refresh_team_building_max_hp()
	_apply_reaping_tithe(global_position)
	_spawn_husk_rebirth()
	_spawn_signature_death_units()
	if is_siege():
		if is_visible_in_tree():
			CrownSiegeScript.wreck(_effect_parent(), StringName(data["siege_kind"]), GameState.team_overlay_color(team), global_position, rotation.y)
	else:
		_record_corpse()
	died.emit(self)
	GameState.record_unit_death(
		team,
		_combat_source_team(source),
		is_hero(),
		_combat_source_is_hero(source),
		_is_combat_stat_unit(),
		unit_id,
		global_position
	)
	if has_node("/root/AudioDirector"):
		AudioDirector.on_unit_death(get_faction_id(), unit_id)
	# Heroes are not permadead — queue the Keep respawn. Summoned copies
	# and mirage decoys stay dead.
	if is_hero() and not has_meta("temporary_summon") and not has_meta("mirage_decoy"):
		GameState.queue_hero_respawn(team, unit_id, level, xp)
	var p = GameState.get_player(team)
	if p != null:
		p.remove_unit(self)
	# Fade and remove
	queue_free()


func _refresh_team_building_max_hp() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	for b in p.buildings:
		if is_instance_valid(b) and b.has_method("refresh_effective_max_hp"):
			b.refresh_effective_max_hp()


func _refresh_team_mechanical_unit_max_hp() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	for u in p.units:
		if is_instance_valid(u) and u is Unit and _is_mechanical_unit(u):
			u.refresh_effective_max_hp()


func _combat_source_team(source: Object) -> int:
	if source != null and is_instance_valid(source) and "team" in source:
		return int(source.get("team"))
	return GameState.TEAM_NEUTRAL


func _combat_source_is_hero(source: Object) -> bool:
	if source != null and is_instance_valid(source) and source.has_method("is_hero"):
		return bool(source.call("is_hero"))
	return false


func _is_combat_stat_unit() -> bool:
	return not bool(data.get("can_build", false))


func set_selected(value: bool) -> void:
	selected = value
	_visual_check_left = 0.0
	if _ring != null:
		_ring.material_override = _shared_visual_material(Color(0.2, 1.0, 0.2) if team == GameState.human_team else Color(1.0, 0.25, 0.2), &"ring")
		_ring.visible = value


func get_archetype() -> StringName:
	return data.archetype if not data.is_empty() else &""


func get_cost() -> int:
	return int(data.cost) if not data.is_empty() else 0


func get_unit_id() -> StringName:
	return unit_id


func to_save_dict() -> Dictionary:
	return {
		"id": String(unit_id),
		"team": team,
		"squad_id": String(squad_id),
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot_y": rad_to_deg(rotation.y),
		"hp": hp,
		"max_hp": max_hp,
		"level": level,
		"xp": xp,
		"state": STATE_IDLE,
		"harvest_cargo": _harvest_cargo,
		"power_cooldowns": _save_power_cooldowns(),
		"charge_first_hit_used": _charge_first_hit_used,
		"longbow_opening_shot_used": _longbow_opening_shot_used,
		"dodge_first_attack_used": _dodge_first_attack_used,
		"censurer_chant_damage_accum": _censurer_chant_damage_accum,
		"censurer_chant_regen_idle_time": _censurer_chant_regen_idle_time,
		"censurer_chant_regen_accum": _censurer_chant_regen_accum,
		"skullpaint_frenzy_active": _skullpaint_frenzy_active,
		"skullpaint_frenzy_time_left": _skullpaint_frenzy_time_left,
	}


func restore_from_save_dict(saved: Dictionary) -> void:
	stop()
	squad_id = StringName(String(saved.get("squad_id", "")))
	if squad_id != &"" and is_inside_tree():
		SquadScript.assign(self)
	global_position = _save_array_to_v3(saved.get("pos", [0, 0, 0]))
	rotation.y = deg_to_rad(float(saved.get("rot_y", 0.0)))
	max_hp = max(1, int(saved.get("max_hp", max_hp)))
	hp = clampi(int(saved.get("hp", hp)), 0, max_hp)
	level = clampi(int(saved.get("level", level)), 1, FactionDB.HERO_MAX_LEVEL)
	xp = max(0, int(saved.get("xp", xp)))
	_harvest_cargo = clampi(int(saved.get("harvest_cargo", 0)), 0, HARVEST_CARGO_CAPACITY)
	_harvest_accum = 0.0
	_charge_first_hit_used = bool(saved.get("charge_first_hit_used", false))
	_longbow_opening_shot_used = bool(saved.get("longbow_opening_shot_used", false))
	_dodge_first_attack_used = bool(saved.get("dodge_first_attack_used", false))
	_censurer_chant_damage_accum = max(0.0, float(saved.get("censurer_chant_damage_accum", 0.0)))
	_censurer_chant_regen_idle_time = max(0.0, float(saved.get("censurer_chant_regen_idle_time", 0.0)))
	_censurer_chant_regen_accum = max(0.0, float(saved.get("censurer_chant_regen_accum", 0.0)))
	_skullpaint_frenzy_active = bool(saved.get("skullpaint_frenzy_active", false))
	_skullpaint_frenzy_time_left = max(0.0, float(saved.get("skullpaint_frenzy_time_left", 0.0)))
	if _skullpaint_frenzy_active and _skullpaint_frenzy_time_left <= 0.0:
		_skullpaint_frenzy_time_left = skullpaint_frenzy_duration()
	_power_cooldowns.clear()
	var saved_cooldowns: Dictionary = saved.get("power_cooldowns", {}) as Dictionary
	for key in saved_cooldowns.keys():
		var cooldown: float = max(0.0, float(saved_cooldowns[key]))
		if cooldown > 0.0:
			_power_cooldowns[StringName(String(key))] = cooldown
	_status_effects.clear()
	_buffs.clear()
	state = STATE_IDLE
	target = null
	_update_hpbar()
	hero_xp_changed.emit(self)


func _save_power_cooldowns() -> Dictionary:
	var out: Dictionary = {}
	for key in _power_cooldowns.keys():
		var cooldown: float = float(_power_cooldowns[key])
		if cooldown > 0.0:
			out[String(key)] = cooldown
	return out


func deterministic_state_snapshot() -> Dictionary:
	return {
		"attack_cooldown_msec": _seconds_to_msec(attack_cooldown_left),
		"target": _deterministic_node_signature(target),
		"build_pending_id": String(_build_pending_id),
		"build_target": _deterministic_state_value(_build_target_pos),
		"build_spawned": _deterministic_node_signature(_build_spawned),
		"repair_target": _deterministic_node_signature(_repair_target),
		"repair_accum_milli": _float_to_milli(_repair_accum),
		"harvest_target": _deterministic_node_signature(_harvest_target),
		"harvest_dropoff": _deterministic_node_signature(_harvest_dropoff),
		"harvest_returning": _harvest_returning,
		"harvest_cargo": _harvest_cargo,
		"harvest_accum_milli": _float_to_milli(_harvest_accum),
		"caravan_gold_milli": _float_to_milli(_caravan_gold_accum),
		"cold_endurance_idle_msec": _seconds_to_msec(_cold_endurance_idle_time),
		"cold_endurance_heal_milli": _float_to_milli(_cold_endurance_heal_accum),
		"censurer_chant_damage_milli": _float_to_milli(_censurer_chant_damage_accum),
		"censurer_chant_regen_idle_msec": _seconds_to_msec(_censurer_chant_regen_idle_time),
		"censurer_chant_regen_milli": _float_to_milli(_censurer_chant_regen_accum),
		"skullpaint_frenzy_active": _skullpaint_frenzy_active,
		"skullpaint_frenzy_time_msec": _seconds_to_msec(_skullpaint_frenzy_time_left),
		"captain_heal_milli": _float_to_milli(_captain_heal_accum),
		"buffs": _deterministic_effects_snapshot(_buffs),
		"status_effects": _deterministic_effects_snapshot(_status_effects),
		"applied_techs": _deterministic_applied_techs_snapshot(),
		"pass_through_distance_milli": _float_to_milli(pale_charger_pass_through_distance()),
		"charge_first_hit_used": _charge_first_hit_used,
		"longbow_opening_shot_used": _longbow_opening_shot_used,
		"dodge_first_attack_used": _dodge_first_attack_used,
		"power_cooldowns_msec": _deterministic_cooldowns_snapshot(),
	}


func _deterministic_effects_snapshot(effects: Array) -> Array:
	var out: Array = []
	for effect in effects:
		out.append(_deterministic_state_value(effect))
	return out


func _deterministic_applied_techs_snapshot() -> Array[String]:
	var out: Array[String] = []
	for key in _applied_techs.keys():
		if bool(_applied_techs.get(key, false)):
			out.append(String(key))
	out.sort()
	return out


func _deterministic_cooldowns_snapshot() -> Dictionary:
	var out: Dictionary = {}
	for key in _power_cooldowns.keys():
		var cooldown: float = float(_power_cooldowns[key])
		if cooldown > 0.0:
			out[String(key)] = _seconds_to_msec(cooldown)
	return out


func _deterministic_state_value(value: Variant) -> Variant:
	if value is Dictionary:
		var dict: Dictionary = value as Dictionary
		var out: Dictionary = {}
		for key in dict.keys():
			out[String(key)] = _deterministic_state_value(dict[key])
		return out
	if value is Array:
		var arr: Array = value as Array
		var out: Array = []
		for item in arr:
			out.append(_deterministic_state_value(item))
		return out
	if value is Vector3:
		var v: Vector3 = value
		return [
			int(round(v.x * 1000.0)),
			int(round(v.y * 1000.0)),
			int(round(v.z * 1000.0)),
		]
	if value is float:
		return _float_to_milli(float(value))
	if value is StringName:
		return String(value)
	return value


func _seconds_to_msec(value: float) -> int:
	return int(round(value * 1000.0))


func _float_to_milli(value: float) -> int:
	return int(round(value * 1000.0))


func _save_array_to_v3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func is_harvesting() -> bool:
	return state == STATE_HARVEST and _harvest_target_valid()


func harvest_cargo() -> int:
	return _harvest_cargo


func _clear_harvest_assignment() -> void:
	if _harvest_target != null and is_instance_valid(_harvest_target) and _harvest_target.has_method("unassign_harvester"):
		_harvest_target.unassign_harvester(self)
	_harvest_target = null
	_harvest_dropoff = null
	_harvest_returning = false
	_harvest_accum = 0.0


func get_faction_id() -> StringName:
	if data.is_empty():
		return &""
	return FactionDB.normalize_faction_id(data.get("faction", &""))


func _leave_player_formation() -> void:
	if _player_formation_id == 0:
		return
	var previous: int = _player_formation_id
	_player_formation_id = 0
	set_formation_march_limit(0.0)
	var bus := get_node_or_null("/root/CommandBus")
	if is_instance_valid(bus):
		bus.release_player_march_member(previous, self)


func formation_mobile_speed() -> float:
	if dead or _is_hard_disabled():
		return 0.0
	return get_effective_move_speed()


func set_formation_march_limit(limit: float) -> void:
	_formation_march_limit = maxf(0.0, limit) if is_finite(limit) else 0.0


func get_march_move_speed() -> float:
	var speed: float = get_effective_move_speed()
	if _formation_march_limit > 0.0 and state in [STATE_MOVE, STATE_ATTACK_MOVE]:
		return minf(speed, _formation_march_limit)
	return speed


func get_effective_move_speed() -> float:
	var base: float = float(data.get("move_speed", 0.0))
	base *= _hero_passive_move_speed_mult()
	if get_faction_id() == &"verdant" and _has_forest_walk_tree_cluster():
		base *= FOREST_WALK_SPEED_MULT
	for effect in _status_effects:
		var kind: StringName = effect.get("kind", &"")
		if kind == &"root":
			return 0.0
		if kind == &"move_speed_mult":
			base *= float(effect.get("value", 1.0))
	return base


func get_effective_vision_range(base_range: float) -> float:
	var hero_vision: float = _hero_passive_vision_range()
	if hero_vision > 0.0:
		base_range = max(base_range, hero_vision)
	if unit_id == &"falcon_rider":
		base_range += FALCON_RIDER_VISION_BONUS
	if get_faction_id() == &"verdant" and _has_forest_walk_tree_cluster():
		return base_range + FOREST_WALK_VISION_BONUS
	return base_range


func _hero_passive_move_speed_mult() -> float:
	match unit_id:
		&"drogan_quickfoot":
			if level >= 3:
				return 1.25
			if level >= 2:
				return 1.20
			return 1.15
		&"sela_courier":
			return 1.35 if level >= 2 else 1.30
		&"tyra_runner":
			return 1.30 if level >= 2 else 1.25
	return 1.0


func _hero_passive_vision_range() -> float:
	match unit_id:
		&"lance_orin":
			return 30.0
		&"pen_brightleaf":
			return 40.0 if level >= 2 else 30.0
		&"mira_lampbearer":
			return 30.0 if level >= 2 else 25.0
		&"sela_courier":
			return 35.0
		&"pip_apprentice":
			return 30.0 if level >= 2 else 25.0
		&"roon_pup":
			return 25.0
	return 0.0


func _foundrys_echo_hp_multiplier() -> float:
	if not _is_mechanical_unit(self):
		return 1.0
	return _foundrys_echo_multiplier_for_level(_team_master_korrin_level())


func _foundrys_echo_damage_multiplier() -> float:
	if not _is_mechanical_unit(self):
		return 1.0
	return _foundrys_echo_multiplier_for_level(_team_master_korrin_level())


func _foundrys_echo_multiplier_for_level(korrin_level: int) -> float:
	if korrin_level >= 3:
		return 1.20
	if korrin_level >= 2:
		return 1.15
	if korrin_level >= 1:
		return 1.10
	return 1.0


func _team_master_korrin_level() -> int:
	var p = GameState.get_player(team)
	if p == null:
		return 0
	var best_level: int = 0
	for u in p.units:
		if not is_instance_valid(u):
			continue
		if not ("unit_id" in u) or u.get("unit_id") != &"master_korrin":
			continue
		if "state" in u and int(u.get("state")) == STATE_DEAD:
			continue
		best_level = max(best_level, int(u.get("level")) if "level" in u else 1)
	return best_level


func is_camouflaged_from_team(viewer_team: int) -> bool:
	if unit_id != THORNWOVEN_CAMOUFLAGE_UNIT:
		return false
	if viewer_team == team:
		return false
	if state != STATE_IDLE:
		return false
	var radius: float = FOREST_WALK_TREE_RADIUS + _tech_effect_add(&"camouflage_radius_add")
	return _has_tree_cluster(radius)


func heal(amount: int) -> void:
	if state == STATE_DEAD or amount <= 0:
		return
	hp = min(max_hp, hp + amount)


func refresh_effective_max_hp() -> void:
	if state == STATE_DEAD:
		return
	var prev_max: int = max_hp
	max_hp = max(1, int(round(float(data.get("hp", max_hp)) * _foundrys_echo_hp_multiplier())))
	if prev_max > 0 and prev_max != max_hp:
		hp = int(round(float(hp) * float(max_hp) / float(prev_max)))
	hp = clampi(hp, 1, max_hp)


func apply_researched_tech(tech_id: StringName) -> void:
	if _applied_techs.has(tech_id):
		return
	var tech_data: Dictionary = FactionDB.tech(tech_id)
	if tech_data.is_empty() or not _tech_applies_to_unit(tech_data):
		return
	_applied_techs[tech_id] = true
	_apply_tech_effects(tech_data)


func _apply_researched_techs() -> void:
	var p = GameState.get_player(team)
	if p == null or not p.has_method("researched_tech_ids"):
		return
	for tech_id: StringName in p.researched_tech_ids():
		apply_researched_tech(tech_id)


func _tech_applies_to_unit(tech_data: Dictionary) -> bool:
	if FactionDB.normalize_faction_id(tech_data.get("faction", &"")) != get_faction_id():
		return false
	var targets: Array = tech_data.get("targets", []) as Array
	return targets.has(unit_id)


func _apply_tech_effects(tech_data: Dictionary) -> void:
	var effects: Dictionary = tech_data.get("effects", {}) as Dictionary
	if effects.is_empty():
		return
	_ensure_local_data()
	if effects.has("hp_mult"):
		var mult: float = float(effects.get("hp_mult", 1.0))
		_apply_hp_multiplier(mult)
	if effects.has("damage_mult"):
		_multiply_unit_data_number("damage", float(effects.get("damage_mult", 1.0)), true)
	if effects.has("attack_range_mult"):
		_multiply_unit_data_number("attack_range", float(effects.get("attack_range_mult", 1.0)), false)
	if effects.has("attack_cooldown_mult"):
		_multiply_unit_data_number("attack_cooldown", float(effects.get("attack_cooldown_mult", 1.0)), false)
	if effects.has("move_speed_mult"):
		_multiply_unit_data_number("move_speed", float(effects.get("move_speed_mult", 1.0)), false)
	if effects.has("pass_through_distance_mult"):
		var pass_mult: float = float(effects.get("pass_through_distance_mult", 1.0))
		if pass_mult > 0.0:
			_pass_through_distance_mult *= pass_mult
			_refresh_navigation_avoidance_contract()


func _ensure_local_data() -> void:
	if data.has("__local_copy"):
		return
	data = data.duplicate(true)
	data["__local_copy"] = true


func _apply_hp_multiplier(mult: float) -> void:
	if mult <= 0.0:
		return
	var old_runtime_max: int = max_hp
	var old_runtime_hp: int = hp
	data["hp"] = max(1, int(round(float(data.get("hp", 1)) * mult)))
	if old_runtime_max <= 1:
		return
	max_hp = max(1, int(round(float(old_runtime_max) * mult)))
	var ratio: float = float(old_runtime_hp) / float(old_runtime_max)
	hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)


func _multiply_unit_data_number(key: String, mult: float, integer_value: bool) -> void:
	if mult <= 0.0:
		return
	var current: float = float(data.get(key, 0.0))
	var updated: float = current * mult
	if integer_value:
		data[key] = int(round(updated))
	else:
		data[key] = updated


func add_status_effect(kind: StringName, value: float, duration: float, source: Object = null) -> void:
	if state == STATE_DEAD or duration <= 0.0:
		return
	if _is_status_immune(kind):
		return
	for effect in _status_effects:
		if effect.get("kind", &"") != kind:
			continue
		if effect.get("source", null) != source:
			continue
		if kind == &"move_speed_mult":
			var current_mult: float = float(effect.get("value", 1.0))
			if current_mult < 1.0 or value < 1.0:
				effect["value"] = min(current_mult, value)
			else:
				effect["value"] = max(current_mult, value)
		else:
			effect["value"] = max(float(effect.get("value", 0.0)), value)
		effect["time_left"] = max(float(effect.get("time_left", 0.0)), duration)
		return
	_status_effects.append({
		"kind": kind,
		"value": value,
		"time_left": duration,
		"source": source,
		"accum": 0.0,
	})


func active_buff_count() -> int:
	return _buffs.size()


func active_status_count() -> int:
	var count: int = 0
	for effect in _status_effects:
		if float(effect.get("time_left", 0.0)) > 0.0:
			count += 1
	return count


func dispel_positive_effects() -> void:
	_buffs.clear()
	for i in range(_status_effects.size() - 1, -1, -1):
		var effect: Dictionary = _status_effects[i] as Dictionary
		var kind: StringName = effect.get("kind", &"")
		var value: float = float(effect.get("value", 0.0))
		if _is_positive_status(kind, value):
			_status_effects.remove_at(i)


func _is_positive_status(kind: StringName, value: float) -> bool:
	if kind == &"fire_while_moving" or kind == &"max_pack_bonus" or kind == &"counter_immunity" or kind == &"reaping_surge":
		return true
	if kind == &"ignore_splash" or kind == &"attack_pierce_ratio":
		return true
	if kind == &"regen":
		return true
	if kind == &"damage_mult":
		return value > 1.0
	if kind == &"move_speed_mult" or kind == &"attack_speed_mult":
		return value > 1.0
	if kind == &"damage_taken_mult":
		return value < 1.0
	if kind == &"hero_damage_taken_mult":
		return value < 1.0
	return false


func has_status_effect(kind: StringName) -> bool:
	for effect in _status_effects:
		if effect.get("kind", &"") == kind and float(effect.get("time_left", 0.0)) > 0.0:
			return true
	return false


func _is_hard_disabled() -> bool:
	return has_status_effect(&"freeze") or has_status_effect(&"stun")


func _is_status_immune(kind: StringName) -> bool:
	if unit_id != &"jarl_thane":
		return false
	if not (kind == &"freeze" or kind == &"stun" or kind == &"root" or kind == &"move_speed_mult"):
		return false
	return jarl_thane_slow_immunity_duration() > 0.0


func jarl_thane_slow_immunity_duration() -> float:
	if unit_id != &"jarl_thane":
		return 0.0
	return JARL_THANE_SLOW_IMMUNITY_BASE_DURATION * _tech_effect_mult(&"slow_immunity_duration_mult")


func get_status_text() -> String:
	match state:
		STATE_IDLE:
			return "IDLE"
		STATE_MOVE:
			return "MOVING"
		STATE_ATTACK_MOVE:
			return "ATTACK-MOVING"
		STATE_ATTACK:
			return "ATTACKING"
		STATE_DEAD:
			return "DEAD"
		STATE_BUILD:
			return "BUILDING"
		STATE_REPAIR:
			return "REPAIRING"
		STATE_HARVEST:
			return "HARVESTING"
	return "UNKNOWN"


# --- Hero leveling & powers ---


func is_hero() -> bool:
	return not data.is_empty() and data.archetype == FactionDB.ARCH_HERO


func gain_xp(amount: int) -> void:
	if not is_hero() or amount <= 0:
		return
	if level >= FactionDB.HERO_MAX_LEVEL:
		return
	xp += amount
	hero_xp_changed.emit(self)
	# Level up while threshold is met (handles double-thresholds).
	while level < FactionDB.HERO_MAX_LEVEL:
		var needed: int = FactionDB.hero_xp_to_next(level)
		if needed < 0 or xp < needed:
			break
		_level_up()


func _level_up() -> void:
	level += 1
	# +damage is applied at attack time via data.damage*level scalar; persist by
	# updating data.damage directly so existing dmg pipeline picks it up.
	# data is a per-instance snapshot via FactionDB.unit() returning a dict ref.
	# To avoid mutating the shared dict, rebuild a local copy on first level-up.
	if not data.has("__local_copy"):
		data = data.duplicate(true)
		data["__local_copy"] = true
	data.damage = int(round(float(data.damage) * (1.0 + FactionDB.HERO_DAMAGE_PER_LEVEL)))
	# +HP: bump max_hp and heal the delta.
	var new_max := int(round(float(max_hp) * (1.0 + FactionDB.HERO_HP_PER_LEVEL)))
	var delta := new_max - max_hp
	max_hp = new_max
	hp = min(max_hp, hp + delta)
	if unit_id == &"master_korrin":
		_refresh_team_mechanical_unit_max_hp()
	hero_leveled.emit(self, level)
	GameState.notify_hero_leveled(team, unit_id, level)
	hero_xp_changed.emit(self)


func get_level() -> int:
	return level


func get_xp() -> int:
	return xp


func get_xp_to_next() -> int:
	return FactionDB.hero_xp_to_next(level)


func get_power_cooldown(power_id: StringName) -> float:
	return float(_power_cooldowns.get(power_id, 0.0))


func can_use_power(power_id: StringName) -> bool:
	if not is_hero() or state == STATE_DEAD:
		return false
	if has_status_effect(&"ability_disable"):
		return false
	var pdata: Dictionary = FactionDB.power(power_id)
	if pdata.is_empty():
		return false
	if level < int(pdata.level_required):
		return false
	if bool(pdata.get("once", false)) and _power_cooldowns.has(power_id):
		return false
	if level >= 3 and bool(pdata.get("level3_once", false)) and _power_cooldowns.has(power_id):
		return false
	if get_power_cooldown(power_id) > 0.0:
		return false
	# Confirm this hero owns this power.
	var owned: Array[StringName] = FactionDB.powers_for_hero(unit_id)
	return power_id in owned


func use_power(power_id: StringName, world_pos: Vector3) -> bool:
	if not can_use_power(power_id):
		return false
	var pdata: Dictionary = FactionDB.power(power_id)
	var radius: float = _power_radius(pdata)
	var magnitude: int = _power_magnitude(pdata)
	var kind: String = String(pdata.kind)
	var color: Color = pdata.color

	match kind:
		"heal":
			_apply_heal_aura(world_pos, radius, magnitude)
		"damage":
			_apply_damage_aoe(world_pos, radius, magnitude, pdata)
		"buff_damage":
			_apply_buff_aura(world_pos, radius, "damage_mult", 1.5, 8.0)
		"strike_line":
			_apply_strike_line(world_pos, radius, magnitude, pdata)
		"root":
			_apply_enemy_status_at(world_pos, radius, &"root", 1.0, float(magnitude))
		"reveal":
			_spawn_vision_marker(world_pos, radius, float(magnitude))
		"life_drain":
			_apply_life_drain_power(world_pos, radius, magnitude)
		"reanimate":
			_reanimate_corpses(world_pos, radius, magnitude, REANIMATED_HUSK_LIFETIME)
		"sandstorm":
			_apply_sandstorm(world_pos, radius, float(magnitude))
		"mirage":
			_spawn_mirage_decoy(world_pos, int(max(MIRAGE_DECOY_HP, magnitude)), MIRAGE_DECOY_LIFETIME)
		"hammerfall":
			_apply_hammerfall(world_pos, radius, magnitude)
		"ice_aura":
			_tick_vrenn_ice_aura()
		"repair_burst":
			_apply_repair_burst(world_pos, radius)
		"calibrate":
			_apply_calibrate(world_pos, radius, float(magnitude), pdata)
		"overdrive":
			_apply_buff_aura(world_pos, radius, "attack_speed_mult", OVERDRIVE_ATTACK_SPEED_MULT, float(magnitude))
		"move_speed_aura":
			_apply_ally_status_at(world_pos, radius, &"move_speed_mult", float(pdata.get("move_speed_mult", HOWL_MOVE_SPEED_MULT)), float(magnitude))
			if power_id == &"green_wyldwood" and level >= 3:
				_apply_heal_aura(world_pos, radius, int(pdata.get("level3_heal", 100)))
		"feral_leap":
			_apply_feral_leap(world_pos, radius)
		"self_speed":
			add_status_effect(&"move_speed_mult", 2.0, float(magnitude), self)
		"fear":
			_apply_enemy_status_at(world_pos, radius, &"root", 1.0, float(magnitude))
		"buff_damage_speed":
			_apply_buff_damage_speed(world_pos, radius, pdata, float(magnitude))
		"heal_buff_damage":
			_apply_heal_buff_damage(world_pos, radius, magnitude, pdata)
		"damage_root":
			_apply_damage_aoe(world_pos, radius, magnitude)
			_apply_enemy_status_at(world_pos, radius, &"root", 1.0, 4.0)
			if power_id == &"stone_avalanche" and level >= 3:
				_spawn_temporary_path_blocker(world_pos, radius, float(pdata.get("level3_blocker_duration", 8.0)), power_id)
		"civic_light":
			_apply_civic_light(world_pos, radius, magnitude)
		"summon_units":
			_summon_power_units(world_pos, radius, pdata)
		"greenheart_call":
			_summon_walking_oaks(magnitude)
		"ash_voice":
			_apply_ash_voice(world_pos, radius, float(magnitude), bool(pdata.get("level2_dispel", false)) and level >= 2)
		"global_fire_move":
			_apply_ally_status_at(world_pos, radius, &"fire_while_moving", 1.0, float(magnitude))
			if power_id == &"sun_chair_council_call" and level >= 3:
				_apply_ally_status_at(world_pos, radius, &"move_speed_mult", float(pdata.get("level3_move_speed_mult", 1.30)), float(magnitude))
		"mark_damage_taken":
			_apply_mark_damage_taken(world_pos, radius, 1.2, float(magnitude))
		"rally_train":
			_apply_rally_train(pdata)
		"brass_verdict":
			_apply_brass_verdict(world_pos, radius, float(magnitude))
		"first_pack":
			_apply_first_pack(world_pos, radius, float(magnitude))
	_spawn_power_fx(world_pos, radius, color)
	_power_cooldowns[power_id] = _power_cooldown(pdata)
	hero_power_used.emit(self, power_id)
	if has_node("/root/AudioDirector"):
		AudioDirector.on_hero_power_used(get_faction_id(), power_id)
	return true


func _power_cooldown(pdata: Dictionary) -> float:
	if level >= 3 and pdata.has("level3_cooldown"):
		return float(pdata.get("level3_cooldown", pdata.get("cooldown", 0.0)))
	if level >= 2 and pdata.has("level2_cooldown"):
		return float(pdata.get("level2_cooldown", pdata.get("cooldown", 0.0)))
	return float(pdata.get("cooldown", 0.0))


func _power_magnitude(pdata: Dictionary) -> int:
	if level >= 3 and pdata.has("level3_magnitude"):
		return int(pdata.get("level3_magnitude", pdata.get("magnitude", 0)))
	if level >= 2 and pdata.has("level2_magnitude"):
		return int(pdata.get("level2_magnitude", pdata.get("magnitude", 0)))
	return int(pdata.get("magnitude", 0))


func _power_radius(pdata: Dictionary) -> float:
	if level >= 3 and pdata.has("level3_radius"):
		return float(pdata.get("level3_radius", pdata.get("radius", 0.0)))
	if level >= 2 and pdata.has("level2_radius"):
		return float(pdata.get("level2_radius", pdata.get("radius", 0.0)))
	return float(pdata.get("radius", 0.0))


func add_buff(kind: String, value: float, duration: float) -> void:
	_buffs.append({"kind": kind, "value": value, "time_left": duration})


func _apply_heal_aura(at: Vector3, radius: float, amount: int) -> void:
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if u.global_position.distance_to(at) > radius:
			continue
		u.heal(amount)


func _apply_damage_aoe(at: Vector3, radius: float, amount: int, pdata: Dictionary = {}) -> void:
	var enemy_team := GameState.enemy_team_of(team)
	var level3_mechanical_status: StringName = StringName(String(pdata.get("level3_mechanical_status", "")))
	var level3_mechanical_status_duration: float = float(pdata.get("level3_mechanical_status_duration", 0.0))
	# Damage enemy units within radius.
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if not is_instance_valid(n):
			continue
		var u = n
		if "dead" in u and u.dead:
			continue
		if not (u is Node3D):
			continue
		var n3: Node3D = u
		if n3.global_position.distance_to(at) > radius:
			continue
		if _ignores_splash_damage(u):
			continue
		if u.has_method("apply_damage"):
			u.apply_damage(amount, self)
		if level >= 3 and level3_mechanical_status != &"" and level3_mechanical_status_duration > 0.0 and u is Unit:
			var target_unit: Unit = u
			if _is_mechanical_unit(target_unit):
				target_unit.add_status_effect(level3_mechanical_status,
					float(pdata.get("level3_mechanical_status_value", 1.0)),
					level3_mechanical_status_duration,
					self)
	# Damage enemy buildings within radius.
	for b in get_tree().get_nodes_in_group("buildings_team_%d" % enemy_team):
		if not is_instance_valid(b) or not (b is Node3D):
			continue
		if "dead" in b and b.dead:
			continue
		var b3: Node3D = b
		if b3.global_position.distance_to(at) > radius:
			continue
		if b.has_method("apply_damage"):
			b.apply_damage(amount, self)


func _apply_buff_aura(at: Vector3, radius: float, kind: String, value: float, duration: float) -> void:
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if u.global_position.distance_to(at) > radius:
			continue
		u.add_buff(kind, value, duration)


func _apply_buff_damage_speed(at: Vector3, radius: float, pdata: Dictionary, duration: float) -> void:
	var damage_mult: float = float(pdata.get("damage_mult", 1.20))
	var speed_mult: float = float(pdata.get("speed_mult", 1.20))
	if level >= 3:
		damage_mult = float(pdata.get("level3_damage_mult", damage_mult))
		speed_mult = float(pdata.get("level3_speed_mult", speed_mult))
	elif level >= 2:
		damage_mult = float(pdata.get("level2_damage_mult", damage_mult))
		speed_mult = float(pdata.get("level2_speed_mult", speed_mult))
	_apply_buff_aura(at, radius, "damage_mult", damage_mult, duration)
	_apply_ally_status_at(at, radius, &"move_speed_mult", speed_mult, duration)


func _apply_heal_buff_damage(at: Vector3, radius: float, amount: int, pdata: Dictionary) -> void:
	var heal_amount: int = amount
	var damage_mult: float = float(pdata.get("damage_mult", 1.10))
	if level >= 3:
		heal_amount = int(pdata.get("level3_heal", max(amount, 100)))
		damage_mult = float(pdata.get("level3_damage_mult", max(damage_mult, 1.20)))
	elif level >= 2:
		heal_amount = int(pdata.get("level2_heal", max(amount, 80)))
		damage_mult = float(pdata.get("level2_damage_mult", max(damage_mult, 1.15)))
	_apply_heal_aura(at, radius, heal_amount)
	_apply_buff_aura(at, radius, "damage_mult", damage_mult, 8.0)


func _apply_civic_light(at: Vector3, radius: float, amount: int) -> void:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team != GameState.TEAM_NEUTRAL:
		for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
			if not is_instance_valid(n) or not (n is Unit):
				continue
			if _is_dead(n):
				continue
			var unit_node: Unit = n
			if unit_node.global_position.distance_to(at) > radius:
				continue
			unit_node.dispel_positive_effects()
			var target_faction: StringName = &""
			if unit_node.has_method("get_faction_id"):
				target_faction = unit_node.get_faction_id()
			if target_faction == &"ashen":
				_apply_direct_damage(unit_node, max(1, amount))
	if level >= 3:
		_apply_heal_aura(at, radius, 80)


func _summon_power_units(at: Vector3, radius: float, pdata: Dictionary) -> void:
	var lifetime: float = float(pdata.get("magnitude", 60))
	var groups: Array = pdata.get("summon_units", []) as Array
	var spawned: int = 0
	for entry in groups:
		if not (entry is Array) or entry.size() < 2:
			continue
		var summon_id: StringName = StringName(String(entry[0]))
		var count: int = int(entry[1])
		for _i in range(count):
			var angle: float = float(spawned) * TAU / float(max(1, count + spawned))
			var offset: Vector3 = Vector3(cos(angle), 0, sin(angle)) * maxf(1.0, radius)
			_spawn_temporary_unit(summon_id, team, at + offset, lifetime)
			spawned += 1


func _summon_walking_oaks(lifetime: int) -> void:
	var spawned: int = 0
	for n in get_tree().get_nodes_in_group("trees"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		var tree_node: Node3D = n
		var oak: Unit = _spawn_temporary_unit(&"walking_oak", team, tree_node.global_position, float(lifetime))
		if oak == null:
			continue
		oak.set_meta("walking_oak_path_blocker", true)
		_add_walking_oak_obstacle(oak)
		spawned += 1
	if spawned == 0:
		var oak: Unit = _spawn_temporary_unit(&"walking_oak", team, global_position + Vector3(2, 0, 0), float(lifetime))
		if oak != null:
			oak.set_meta("walking_oak_path_blocker", true)
			_add_walking_oak_obstacle(oak)


func _add_walking_oak_obstacle(oak: Unit) -> void:
	var nav := NavigationObstacle3D.new()
	nav.radius = 1.35
	nav.height = 4.5
	nav.position.y = 2.25
	nav.affect_navigation_mesh = false
	nav.avoidance_enabled = true
	oak.add_child(nav)


func _apply_ash_voice(at: Vector3, radius: float, duration: float, dispel: bool) -> void:
	_apply_enemy_status_at(at, radius, &"move_speed_mult", 0.80, duration)
	_apply_enemy_status_at(at, radius, &"attack_speed_mult", 0.70, duration)
	if dispel:
		_dispel_enemy_buffs_at(at, radius)


func _dispel_enemy_buffs_at(at: Vector3, radius: float) -> void:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or u.global_position.distance_to(at) > radius:
			continue
		u.dispel_positive_effects()


func _apply_mark_damage_taken(at: Vector3, radius: float, value: float, duration: float) -> void:
	var victim: Node = _nearest_enemy_at(at, radius)
	if victim == null or not victim.has_method("add_status_effect"):
		return
	victim.add_status_effect(&"damage_taken_mult", value, duration, self)
	if level >= 3:
		victim.add_status_effect(&"move_speed_mult", 0.70, duration, self)


func _apply_rally_train(pdata: Dictionary) -> void:
	var duration: float = float(pdata.get("magnitude", 20))
	var mult: float = float(pdata.get("train_speed_mult", 1.25))
	if level >= 3:
		duration = float(pdata.get("level3_duration", duration))
		mult = float(pdata.get("level3_train_speed_mult", mult))
	for b in get_tree().get_nodes_in_group("buildings_team_%d" % team):
		if not is_instance_valid(b):
			continue
		if "dead" in b and b.dead:
			continue
		if b.has_method("add_train_speed_buff"):
			b.add_train_speed_buff(mult, duration)


func _apply_brass_verdict(at: Vector3, radius: float, duration: float) -> void:
	_apply_ally_status_at(at, radius, &"counter_immunity", 1.0, duration)


func _apply_first_pack(at: Vector3, radius: float, duration: float) -> void:
	_apply_ally_status_at(at, radius, &"max_pack_bonus", 1.0, duration)


func _spawn_temporary_path_blocker(at: Vector3, radius: float, lifetime: float, source_power: StringName) -> void:
	var blocker := StaticBody3D.new()
	blocker.name = "TemporaryPathBlocker_%s" % String(source_power)
	blocker.add_to_group("temporary_path_blockers")
	blocker.set_meta("source_power", source_power)
	blocker.set_meta("temporary_lifetime", lifetime)
	_effect_parent().add_child(blocker)
	blocker.global_position = at

	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = max(1.0, radius * 0.45)
	cylinder.height = 5.0
	shape.shape = cylinder
	shape.position.y = 2.5
	blocker.add_child(shape)

	var nav := NavigationObstacle3D.new()
	nav.radius = max(1.0, radius * 0.45)
	nav.height = 5.0
	nav.position.y = 2.5
	nav.affect_navigation_mesh = true
	nav.avoidance_enabled = true
	blocker.add_child(nav)

	var tree := get_tree()
	if tree == null or lifetime <= 0.0:
		return
	tree.create_timer(lifetime).timeout.connect(func() -> void:
		if is_instance_valid(blocker):
			blocker.queue_free()
	)


func _apply_strike_line(at: Vector3, radius: float, amount: int, pdata: Dictionary) -> void:
	if float(pdata.get("line_width", 0.0)) > 0.0:
		_apply_strike_line_area(at, radius, amount, pdata)
		return
	var victim: Node = _nearest_enemy_at(at, max(0.5, radius))
	if victim == null:
		return
	var pierce_ratio: float = _vela_pierce_ratio() if bool(pdata.get("pierce", false)) else 0.0
	_apply_strike_line_hit(victim, amount, pdata, pierce_ratio)


func _apply_strike_line_area(at: Vector3, length: float, amount: int, pdata: Dictionary) -> void:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return
	var direction: Vector3 = _strike_line_direction(at)
	var line_width: float = maxf(0.1, float(pdata.get("line_width", 1.0)))
	var pierce_ratio: float = _vela_pierce_ratio() if bool(pdata.get("pierce", false)) else 0.0
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if _is_dead(n):
			continue
		var target_node: Node3D = n as Node3D
		if not _node_inside_strike_line(target_node, direction, length, line_width):
			continue
		_apply_strike_line_hit(target_node, amount, pdata, pierce_ratio)


func _strike_line_direction(at: Vector3) -> Vector3:
	var direction: Vector3 = at - global_position
	direction.y = 0.0
	if direction.length() <= 0.01:
		direction = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	if direction.length() <= 0.01:
		return Vector3(0.0, 0.0, 1.0)
	return direction.normalized()


func _node_inside_strike_line(node: Node3D, direction: Vector3, length: float, line_width: float) -> bool:
	var offset: Vector3 = node.global_position - global_position
	offset.y = 0.0
	var along: float = offset.dot(direction)
	if along < 0.0 or along > length:
		return false
	var lateral: Vector3 = offset - direction * along
	return lateral.length() <= line_width


func _apply_strike_line_hit(victim: Node, amount: int, pdata: Dictionary, pierce_ratio: float) -> void:
	var victim_pos: Vector3 = _node_position(victim)
	_apply_direct_damage(victim, amount, pierce_ratio)
	var status: StringName = StringName(String(pdata.get("status", "")))
	var status_duration: float = float(pdata.get("status_duration", 0.0))
	if status != &"" and status_duration > 0.0 and victim.has_method("add_status_effect"):
		victim.add_status_effect(status, float(pdata.get("status_value", 1.0)), status_duration, self)
	if level >= 3 and bool(pdata.get("pierce", false)) and victim.has_method("add_status_effect"):
		victim.add_status_effect(&"bleed", float(pdata.get("level3_bleed_dps", 40.0)), float(pdata.get("level3_bleed_duration", 4.0)), self)
	if level >= 3 and not bool(pdata.get("no_level3_splash", false)):
		_apply_area_damage(victim_pos, 3.0, 100, victim)


func _apply_enemy_status_at(at: Vector3, radius: float, kind: StringName, value: float, duration: float) -> void:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if u.global_position.distance_to(at) <= radius:
			u.add_status_effect(kind, value, duration, self)


func _apply_ally_status_at(at: Vector3, radius: float, kind: StringName, value: float, duration: float) -> void:
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if u.global_position.distance_to(at) <= radius:
			u.add_status_effect(kind, value, duration, self)


func _apply_life_drain_power(at: Vector3, radius: float, amount: int) -> void:
	var victim: Node = _nearest_enemy_at(at, radius)
	if victim == null:
		return
	var dealt: int = _apply_direct_damage(victim, amount)
	if dealt <= 0:
		return
	var ratio: float = ZEB_LIFE_DRAIN_BASE_RATIO
	if level >= 3:
		ratio = 1.0
	elif level >= 2:
		ratio = 0.75
	heal(max(1, int(round(float(dealt) * ratio))))


func _reanimate_corpses(at: Vector3, radius: float, max_count: int, lifetime: float) -> void:
	if max_count <= 0:
		return
	var candidates: Array = []
	for n in get_tree().get_nodes_in_group("corpses"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		var corpse: Node3D = n
		var dist: float = corpse.global_position.distance_to(at)
		if dist > radius:
			continue
		candidates.append({"node": corpse, "dist": dist})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("dist", 0.0)) < float(b.get("dist", 0.0))
	)
	var raised: int = 0
	for entry in candidates:
		if raised >= max_count:
			break
		var corpse_node: Node = entry.get("node", null) as Node
		if corpse_node == null or not is_instance_valid(corpse_node) or not (corpse_node is Node3D):
			continue
		var corpse_body: Node3D = corpse_node
		var corpse_pos: Vector3 = corpse_body.global_position
		corpse_node.queue_free()
		var husk: Unit = _spawn_temporary_unit(&"husk_bearer", team, corpse_pos, lifetime)
		if husk != null:
			husk.set_meta("husk_rebirthed", true)
			husk.set_meta("reanimated_husk", true)
			raised += 1


func _apply_sandstorm(at: Vector3, radius: float, reveal_duration: float) -> void:
	var slow_mult: float = SANDSTORM_SLOW_MULT
	var slow_duration: float = max(SANDSTORM_SLOW_DURATION, reveal_duration)
	if level >= 3:
		slow_mult = 0.60
	elif level >= 2:
		slow_mult = 0.65
	_spawn_vision_marker(at, radius, reveal_duration)
	_apply_enemy_status_at(at, radius, &"move_speed_mult", slow_mult, slow_duration)


func _spawn_mirage_decoy(at: Vector3, hp_value: int, lifetime: float) -> Unit:
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var decoy: Unit = UnitScript.new()
	decoy.setup(&"curved_blade", team)
	if not decoy.data.is_empty():
		decoy.data = decoy.data.duplicate(true)
		decoy.data["hp"] = max(1, hp_value)
		decoy.data["damage"] = 0
		decoy.data["attack_range"] = 0.0
		decoy.data["display_name"] = "Mirage Decoy"
	decoy.set_meta("temporary_summon", true)
	decoy.set_meta("mirage_decoy", true)
	_effect_parent().add_child(decoy)
	decoy.global_position = at
	decoy.max_hp = max(1, hp_value)
	decoy.hp = decoy.max_hp
	_schedule_summon_expiry(decoy, lifetime)
	return decoy


func _apply_hammerfall(at: Vector3, radius: float, amount: int) -> void:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if _is_dead(n):
			continue
		var unit_node: Node3D = n
		if unit_node.global_position.distance_to(at) > radius:
			continue
		_apply_direct_damage(n, amount)
		if is_instance_valid(n) and not _is_dead(n) and n is CharacterBody3D:
			var body: CharacterBody3D = n
			var dir: Vector3 = body.global_position - at
			dir.y = 0.0
			if dir.length() < 0.01:
				dir = body.global_position - global_position
				dir.y = 0.0
			if dir.length() < 0.01:
				dir = Vector3.FORWARD
			body.velocity += dir.normalized() * JARL_THANE_KNOCKBACK_IMPULSE
			if level >= 3 and body.has_method("add_status_effect"):
				body.add_status_effect(&"stun", 1.0, 1.0, self)
	for b in get_tree().get_nodes_in_group("buildings_team_%d" % enemy_team):
		if not is_instance_valid(b) or not (b is Node3D):
			continue
		if _is_dead(b):
			continue
		var building_node: Node3D = b
		if building_node.global_position.distance_to(at) <= radius:
			_apply_direct_damage(b, amount)


func _apply_repair_burst(at: Vector3, radius: float) -> void:
	var target_node: Node = _nearest_repair_burst_target(at, radius)
	if target_node == null:
		return
	_full_heal_node(target_node)
	if level >= 2:
		_repair_nearby_mechanical(_node_position(target_node), 8.0, 0.25)


func _apply_calibrate(at: Vector3, radius: float, duration: float, pdata: Dictionary) -> void:
	var target_unit: Unit = _nearest_friendly_mechanical_at(at, radius)
	if target_unit == null:
		return
	target_unit.add_status_effect(&"ignore_splash", 1.0, duration, self)
	target_unit.add_status_effect(&"hero_damage_taken_mult", float(pdata.get("hero_damage_taken_mult", 0.5)), duration, self)
	if level >= 3:
		target_unit.add_status_effect(&"attack_pierce_ratio", float(pdata.get("level3_attack_pierce_ratio", 0.5)), duration, self)


func _apply_feral_leap(at: Vector3, radius: float) -> void:
	var victim: Node = _nearest_enemy_at(at, radius)
	if victim == null or not (victim is Node3D):
		return
	var victim_node: Node3D = victim
	var victim_pos: Vector3 = victim_node.global_position
	var dir: Vector3 = global_position - victim_pos
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.BACK
	var stop_distance: float = max(0.5, float(data.get("attack_range", 1.5)))
	global_position = victim_pos + dir.normalized() * stop_distance
	_face(victim_pos)
	var target_arch: StringName = &""
	if victim.has_method("get_archetype"):
		target_arch = victim.get_archetype()
	var target_faction: StringName = &""
	if victim.has_method("get_faction_id"):
		target_faction = victim.get_faction_id()
	var damage: int = int(data.damage) if _target_has_counter_immunity(victim) else FactionDB.damage_after_bonus(data.archetype, target_arch, data.damage, get_faction_id(), target_faction)
	damage = max(1, int(round(float(damage) * FERAL_LEAP_DAMAGE_MULT)))
	_apply_direct_damage(victim, damage)
	if is_instance_valid(victim) and victim is Node3D:
		target = victim
		state = STATE_ATTACK


func _nearest_enemy_at(at: Vector3, radius: float) -> Node:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return null
	var nearest: Node = null
	var best_dist: float = radius + 0.0001
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if _is_dead(n):
			continue
		var unit_node: Node3D = n
		var dist: float = unit_node.global_position.distance_to(at)
		if dist < best_dist:
			best_dist = dist
			nearest = n
	for b in get_tree().get_nodes_in_group("buildings_team_%d" % enemy_team):
		if not is_instance_valid(b) or not (b is Node3D):
			continue
		if _is_dead(b):
			continue
		var building_node: Node3D = b
		var dist: float = building_node.global_position.distance_to(at)
		if dist < best_dist:
			best_dist = dist
			nearest = b
	return nearest


func _nearest_repair_burst_target(at: Vector3, radius: float) -> Node:
	var nearest: Node = null
	var best_dist: float = radius + 0.0001
	for b in get_tree().get_nodes_in_group("buildings_team_%d" % team):
		if not is_instance_valid(b) or not (b is Node3D):
			continue
		if _is_dead(b) or _node_hp_deficit(b) <= 0:
			continue
		var building_node: Node3D = b
		var dist: float = building_node.global_position.distance_to(at)
		if dist < best_dist:
			best_dist = dist
			nearest = b
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or not _is_mechanical_unit(u) or _node_hp_deficit(u) <= 0:
			continue
		var dist: float = u.global_position.distance_to(at)
		if dist < best_dist:
			best_dist = dist
			nearest = u
	return nearest


func _nearest_friendly_mechanical_at(at: Vector3, radius: float) -> Unit:
	var nearest: Unit = null
	var best_dist: float = radius + 0.0001
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or not _is_mechanical_unit(u):
			continue
		var dist: float = u.global_position.distance_to(at)
		if dist < best_dist:
			best_dist = dist
			nearest = u
	return nearest


func _repair_nearby_mechanical(center: Vector3, radius: float, max_hp_ratio: float) -> void:
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or not _is_mechanical_unit(u):
			continue
		if u.global_position.distance_to(center) > radius:
			continue
		var amount: int = max(1, int(round(float(u.max_hp) * max_hp_ratio)))
		u.heal(amount)


func _is_mechanical_unit(u: Unit) -> bool:
	return u.unit_id == &"steam_walker" or u.unit_id == &"brassguard"


func _apply_direct_damage(hit_target: Node, amount: int, pierce_ratio: float = 0.0) -> int:
	if hit_target == null or not is_instance_valid(hit_target) or amount <= 0:
		return 0
	var before_hp: int = _target_hp(hit_target)
	if pierce_ratio > 0.0 and hit_target.has_method("apply_piercing_damage"):
		hit_target.apply_piercing_damage(amount, pierce_ratio, self)
	elif hit_target.has_method("apply_damage"):
		hit_target.apply_damage(amount, self)
	return _damage_dealt_to_target(hit_target, before_hp, amount)


func _node_position(node: Node) -> Vector3:
	if node != null and is_instance_valid(node) and node is Node3D:
		var node_3d: Node3D = node
		return node_3d.global_position
	return global_position


func _node_hp_deficit(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return 0
	if not ("hp" in node) or not ("max_hp" in node):
		return 0
	return max(0, int(node.max_hp) - int(node.hp))


func _full_heal_node(node: Node) -> void:
	var deficit: int = _node_hp_deficit(node)
	if deficit <= 0:
		return
	if node.has_method("heal"):
		node.heal(deficit)


func _spawn_temporary_unit(p_unit_id: StringName, p_team: int, at: Vector3, lifetime: float) -> Unit:
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var summon: Unit = UnitScript.new()
	summon.setup(p_unit_id, p_team)
	summon.set_meta("temporary_summon", true)
	summon.set_meta("temporary_lifetime", lifetime)
	_effect_parent().add_child(summon)
	summon.global_position = at
	_schedule_summon_expiry(summon, lifetime)
	return summon


func _schedule_summon_expiry(summon: Unit, lifetime: float) -> void:
	if lifetime <= 0.0:
		return
	var tree := get_tree()
	if tree == null:
		return
	tree.create_timer(lifetime).timeout.connect(func() -> void:
		_expire_summoned_unit(summon)
	)


func _expire_summoned_unit(summon: Unit) -> void:
	if summon == null or not is_instance_valid(summon):
		return
	var p = GameState.get_player(summon.team)
	if p != null:
		p.remove_unit(summon)
	summon.queue_free()


func _spawn_vision_marker(at: Vector3, radius: float, duration: float) -> void:
	var marker := Node3D.new()
	marker.name = "VisionMarker"
	marker.set_meta("team", team)
	marker.set_meta("vision_range", radius)
	marker.add_to_group("vision_markers")
	marker.add_to_group("vision_markers_team_%d" % team)
	_effect_parent().add_child(marker)
	marker.global_position = at
	var tree := get_tree()
	if tree == null or duration <= 0.0:
		return
	tree.create_timer(duration).timeout.connect(func() -> void:
		if is_instance_valid(marker):
			marker.queue_free()
	)


func _record_corpse() -> void:
	if has_meta("temporary_summon") or has_meta("mirage_decoy"):
		return
	var corpse := Node3D.new()
	corpse.name = "Corpse_%s" % String(unit_id)
	corpse.set_meta("unit_id", unit_id)
	corpse.set_meta("team", team)
	corpse.set_meta("faction", get_faction_id())
	corpse.add_to_group("corpses")
	_effect_parent().add_child(corpse)
	corpse.global_position = global_position
	var tree := get_tree()
	if tree == null:
		return
	tree.create_timer(45.0).timeout.connect(func() -> void:
		if is_instance_valid(corpse):
			corpse.queue_free()
	)


# Standalone benchmark arenas own their transient effects so each
# run can dispose of them without touching the UI or the next run.
var presentation_parent_override: Node = null


func _effect_parent() -> Node:
	if is_instance_valid(presentation_parent_override) and presentation_parent_override.is_inside_tree():
		return presentation_parent_override
	if get_tree().current_scene != null:
		return get_tree().current_scene
	var parent_node: Node = get_parent()
	if parent_node != null:
		return parent_node
	return get_tree().root


func _spawn_power_fx(at: Vector3, radius: float, color: Color) -> void:
	var parent: Node = _effect_parent()
	if not is_visible_in_tree() or not CrownVisualBudget.can_spawn(parent, at, &"power"):
		return
	# Lightweight ground ring that fades over ~1s. No particle systems.
	var fx := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = max(0.1, radius - 0.2)
	torus.outer_radius = radius
	fx.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx.material_override = mat
	fx.position = Vector3(at.x, 0.1, at.z)
	parent.add_child(fx)
	CrownVisualBudget.track_effect(fx, &"power")
	var tween := fx.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mat, "albedo_color:a", 0.0, 1.0)
	tween.tween_property(fx, "scale", Vector3(1.4, 1.4, 1.4), 1.0)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	)


func _incoming_damage_after_faction_hooks(amount: int, source: Object = null) -> int:
	if amount <= 0:
		return 0
	var mult: float = 1.0
	if _has_banner_discipline():
		mult *= BANNER_DISCIPLINE_DAMAGE_MULT
	for effect in _status_effects:
		if effect.get("kind", &"") == &"damage_taken_mult":
			mult *= max(0.01, float(effect.get("value", 1.0)))
		if effect.get("kind", &"") == &"hero_damage_taken_mult" and _combat_source_is_hero(source):
			mult *= max(0.01, float(effect.get("value", 1.0)))
	return max(1, int(round(float(amount) * mult)))


func _dardanor_roster_damage_multiplier(_hit_target: Node) -> float:
	if get_faction_id() != &"dardanor":
		return 1.0
	var mult: float = 1.0
	if unit_id == &"longbow_marshal" and not _longbow_opening_shot_used:
		_longbow_opening_shot_used = true
		mult *= LONGBOW_OPENING_SHOT_DAMAGE_MULT
	if unit_id == &"marshal_theoda" and not _charge_first_hit_used:
		_charge_first_hit_used = true
		mult *= THEODA_CHARGE_HIT_DAMAGE_MULT
	if unit_id == &"footguard":
		mult *= _theoda_footguard_damage_multiplier()
	return mult


func _theoda_footguard_damage_multiplier() -> float:
	var best_mult: float = 1.0
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or u.unit_id != &"marshal_theoda":
			continue
		if u.get_faction_id() != &"dardanor":
			continue
		if u.global_position.distance_to(global_position) > THEODA_FOOTGUARD_RADIUS:
			continue
		best_mult = maxf(best_mult, _theoda_footguard_damage_mult_for_level(u.level))
	return best_mult


func _theoda_footguard_damage_mult_for_level(hero_level: int) -> float:
	if hero_level >= 3:
		return THEODA_FOOTGUARD_L3_DAMAGE_MULT
	if hero_level >= 2:
		return THEODA_FOOTGUARD_L2_DAMAGE_MULT
	return THEODA_FOOTGUARD_L1_DAMAGE_MULT


func _reset_charge_window() -> void:
	_charge_first_hit_used = false


func _tech_attack_damage_multiplier() -> float:
	var mult: float = 1.0
	if not _charge_first_hit_used:
		var charge_mult: float = _tech_effect_mult(&"charge_first_hit_mult")
		if charge_mult != 1.0:
			mult *= charge_mult
			_charge_first_hit_used = true
	for tech_id in _applied_techs.keys():
		var tech_data: Dictionary = FactionDB.tech(StringName(tech_id))
		var effects: Dictionary = tech_data.get("effects", {}) as Dictionary
		if not effects.has("nearby_same_unit_damage_mult"):
			continue
		var radius: float = float(effects.get("nearby_same_unit_radius", 0.0))
		var min_count: int = int(effects.get("nearby_same_unit_min", 0))
		if min_count > 0 and _nearby_same_unit_count(radius) >= min_count:
			mult *= float(effects.get("nearby_same_unit_damage_mult", 1.0))
	return mult


func _nearby_same_unit_count(radius: float) -> int:
	if radius <= 0.0:
		return 0
	var count: int = 0
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or u.unit_id != unit_id:
			continue
		if u.global_position.distance_to(global_position) <= radius:
			count += 1
	return count


func _try_tech_dodge_first_attack(source: Object = null) -> bool:
	# Object, not Node: faction powers pass a RefCounted
	# FactionPowerDamageSource — a Node-typed param hard-errors the call
	# and aborts apply_damage entirely.
	if _dodge_first_attack_used:
		return false
	var chance: float = _tech_effect_add(&"dodge_first_attack_chance")
	if chance <= 0.0:
		return false
	_dodge_first_attack_used = true
	return _deterministic_chance_roll(&"dodge_first_attack", chance, source)


func _deterministic_chance_roll(salt: StringName, chance: float, source: Object = null) -> bool:
	var clamped_chance: float = clampf(chance, 0.0, 1.0)
	if clamped_chance <= 0.0:
		return false
	if clamped_chance >= 1.0:
		return true
	var seed: int = 0
	if is_inside_tree():
		var mp_state: Node = get_tree().root.get_node_or_null("MultiplayerState")
		if mp_state != null and "match_seed" in mp_state:
			seed = int(mp_state.get("match_seed"))
	var basis: String = "%s|%d|%s|%s" % [
		String(salt),
		seed,
		_deterministic_node_signature(self),
		_deterministic_node_signature(source),
	]
	var roll_bucket: int = int(basis.hash()) & 0xFFFFFF
	var roll: float = float(roll_bucket) / float(0x1000000)
	return roll <= clamped_chance


func _deterministic_node_signature(node: Object) -> String:
	if node == null or not is_instance_valid(node):
		return "none"
	var id: String = ""
	if "unit_id" in node:
		id = String(node.get("unit_id"))
	elif "building_id" in node:
		id = String(node.get("building_id"))
	var node_team: int = 0
	if "team" in node:
		node_team = int(node.get("team"))
	var pos_key: String = "na"
	var node3d := node as Node3D
	if node3d != null:
		pos_key = "%d,%d,%d" % [
			int(round(node3d.global_position.x * 1000.0)),
			int(round(node3d.global_position.y * 1000.0)),
			int(round(node3d.global_position.z * 1000.0)),
		]
	return "%d:%s:%s" % [node_team, id, pos_key]


func _vela_pierce_ratio() -> float:
	if unit_id != &"vela_threnn":
		return 0.0
	if level >= 3:
		return 1.0
	if level >= 2:
		return 0.75
	return 0.50


func _attack_pierce_ratio() -> float:
	var ratio: float = 0.0
	for effect in _status_effects:
		if effect.get("kind", &"") == &"attack_pierce_ratio":
			ratio = max(ratio, float(effect.get("value", 0.0)))
	return clampf(ratio, 0.0, 1.0)


func _target_has_counter_immunity(hit_target: Node) -> bool:
	if hit_target == null or not is_instance_valid(hit_target):
		return false
	if hit_target.has_method("has_status_effect"):
		return hit_target.has_status_effect(&"counter_immunity")
	return false


func _target_counter_bonus_multiplier(multiplier: float, hit_target: Node) -> float:
	if multiplier <= 1.0:
		return multiplier
	var reduction_mult: float = 1.0
	if hit_target != null and is_instance_valid(hit_target):
		if hit_target.has_method("has_status_effect") and hit_target.has_status_effect(&"counter_immunity"):
			reduction_mult = 0.0
		elif hit_target is Unit:
			var target_unit: Unit = hit_target
			reduction_mult = target_unit._counter_bonus_reduction_multiplier()
	reduction_mult = clampf(reduction_mult, 0.0, 1.0)
	return 1.0 + ((multiplier - 1.0) * reduction_mult)


func _counter_bonus_reduction_multiplier() -> float:
	return clampf(_tech_effect_mult(&"counter_bonus_reduction_mult"), 0.0, 1.0)


func _tech_effect_mult(key: StringName) -> float:
	var mult: float = 1.0
	for tech_id in _applied_techs.keys():
		var tech_data: Dictionary = FactionDB.tech(StringName(tech_id))
		var effects: Dictionary = tech_data.get("effects", {}) as Dictionary
		if effects.has(String(key)):
			mult *= float(effects.get(String(key), 1.0))
	return mult


func _tech_effect_add(key: StringName) -> float:
	var total: float = 0.0
	for tech_id in _applied_techs.keys():
		var tech_data: Dictionary = FactionDB.tech(StringName(tech_id))
		var effects: Dictionary = tech_data.get("effects", {}) as Dictionary
		if effects.has(String(key)):
			total += float(effects.get(String(key), 0.0))
	return total


func _has_banner_discipline() -> bool:
	if get_faction_id() != &"dardanor":
		return false
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead:
			continue
		if not _projects_banner_discipline(u):
			continue
		if u.global_position.distance_to(global_position) <= BANNER_DISCIPLINE_RADIUS:
			return true
	return false


func _projects_banner_discipline(unit: Unit) -> bool:
	if unit.unit_id == &"footguard":
		return true
	return unit.get_faction_id() == &"dardanor" and unit.get_archetype() == FactionDB.ARCH_HERO


func _has_forest_walk_tree_cluster() -> bool:
	return _has_tree_cluster(FOREST_WALK_TREE_RADIUS)


func _has_tree_cluster(radius: float) -> bool:
	var count: int = 0
	for n in get_tree().get_nodes_in_group("trees"):
		if not (n is Node3D):
			continue
		var tree_node: Node3D = n
		if tree_node.global_position.distance_to(global_position) <= radius:
			count += 1
			if count >= FOREST_WALK_TREE_COUNT:
				return true
	return false


func _pack_damage_multiplier() -> float:
	if get_faction_id() != &"houndar":
		return 1.0
	var radius: float = ALPHA_PACK_BONUS_RADIUS if unit_id == &"alpha_pack_rider" else PACK_BONUS_RADIUS
	radius += _tech_effect_add(&"pack_bonus_radius_add")
	var max_stacks: int = ALPHA_PACK_BONUS_MAX_STACKS if unit_id == &"alpha_pack_rider" else PACK_BONUS_MAX_STACKS
	var per_ally: float = PACK_BONUS_PER_ALLY * _tech_effect_mult(&"pack_bonus_per_ally_mult")
	var max_bonus: float = ALPHA_PACK_BONUS_MAX_MULT if unit_id == &"alpha_pack_rider" else float(max_stacks) * per_ally
	max_bonus += _tech_effect_add(&"pack_bonus_max_bonus_add")
	if has_status_effect(&"max_pack_bonus"):
		return 1.0 + max_bonus
	var stacks: int = 0
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if n == self or not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or u.get_faction_id() != &"houndar":
			continue
		if u.global_position.distance_to(global_position) <= radius:
			stacks += 1
			if stacks >= max_stacks:
				break
	return 1.0 + min(float(stacks) * per_ally, max_bonus)


func is_at_max_pack_bonus() -> bool:
	if get_faction_id() != &"houndar":
		return false
	var current_mult: float = _pack_damage_multiplier()
	var max_mult: float = _pack_max_damage_multiplier()
	return current_mult >= max_mult or is_equal_approx(current_mult, max_mult)


func _pack_max_damage_multiplier() -> float:
	if get_faction_id() != &"houndar":
		return 1.0
	var max_stacks: int = ALPHA_PACK_BONUS_MAX_STACKS if unit_id == &"alpha_pack_rider" else PACK_BONUS_MAX_STACKS
	var per_ally: float = PACK_BONUS_PER_ALLY * _tech_effect_mult(&"pack_bonus_per_ally_mult")
	var max_bonus: float = ALPHA_PACK_BONUS_MAX_MULT if unit_id == &"alpha_pack_rider" else float(max_stacks) * per_ally
	max_bonus += _tech_effect_add(&"pack_bonus_max_bonus_add")
	return 1.0 + max_bonus


func _apply_reaping_tithe(at: Vector3) -> void:
	for n in get_tree().get_nodes_in_group("units"):
		if not (n is Unit):
			continue
		var u: Unit = n
		if u.dead or u.get_faction_id() != &"ashen":
			continue
		var radius: float = 18.0 if u.has_status_effect(&"reaping_surge") else REAPING_TITHE_RADIUS
		if u.global_position.distance_to(at) > radius:
			continue
		u.heal(max(1, int(round(float(u.max_hp) * REAPING_TITHE_HEAL_RATIO))))


func _effective_attack_cooldown() -> float:
	var cooldown: float = float(data.get("attack_cooldown", 1.0))
	var attack_speed_mult: float = 1.0
	if _has_skullpaint_frenzy():
		attack_speed_mult *= SKULLPAINT_FRENZY_ATTACK_SPEED_MULT
	for buff in _buffs:
		if buff.kind == "attack_speed_mult":
			attack_speed_mult *= float(buff.value)
	for effect in _status_effects:
		if effect.get("kind", &"") == &"attack_speed_mult":
			attack_speed_mult *= max(0.01, float(effect.get("value", 1.0)))
	return cooldown / max(0.01, attack_speed_mult)


func _has_skullpaint_frenzy() -> bool:
	if unit_id != &"skullpaint":
		return false
	if hp > 0 and hp <= int(floor(float(max_hp) * 0.5)):
		_activate_skullpaint_frenzy()
	return _skullpaint_frenzy_active


func _activate_skullpaint_frenzy() -> void:
	if unit_id != &"skullpaint":
		return
	_skullpaint_frenzy_active = true
	_skullpaint_frenzy_time_left = max(_skullpaint_frenzy_time_left, skullpaint_frenzy_duration())


func _tick_skullpaint_frenzy(delta: float) -> void:
	if unit_id != &"skullpaint" or not _skullpaint_frenzy_active:
		return
	if hp > 0 and hp <= int(floor(float(max_hp) * 0.5)):
		_skullpaint_frenzy_time_left = max(_skullpaint_frenzy_time_left, skullpaint_frenzy_duration())
		return
	_skullpaint_frenzy_time_left = max(0.0, _skullpaint_frenzy_time_left - delta)
	if _skullpaint_frenzy_time_left <= 0.0:
		_skullpaint_frenzy_active = false


func skullpaint_frenzy_duration() -> float:
	if unit_id != &"skullpaint":
		return 0.0
	return SKULLPAINT_FRENZY_BASE_DURATION * _tech_effect_mult(&"frenzy_duration_mult")


func _signature_damage_multiplier(hit_target: Node, target_faction: StringName) -> float:
	if unit_id != &"sunward_templar":
		return 1.0
	if FactionDB.normalize_faction_id(target_faction) == &"ashen":
		return SUNWARD_TEMPLAR_ASHEN_MULT
	if hit_target is Unit:
		var target_unit: Unit = hit_target
		var tags: Array = target_unit.data.get("tags", []) as Array
		if tags.has(&"undead"):
			return SUNWARD_TEMPLAR_ASHEN_MULT
	return 1.0


func _signature_on_hit_target_pos(hit_target: Node) -> Vector3:
	if hit_target is Node3D:
		var n3: Node3D = hit_target
		return n3.global_position
	return global_position


func _apply_roster_on_hit(hit_target: Node, dealt_damage: int, target_killed: bool, hit_pos: Vector3) -> void:
	match unit_id:
		&"thornblade":
			_apply_status_to_target(hit_target, &"bleed", THORNBLADE_BLEED_DPS * _tech_effect_mult(&"bleed_dps_mult"), BLEED_DURATION)
		&"tooth_and_claw":
			_apply_status_to_target(hit_target, &"bleed", HOUNDAR_BLEED_DPS * _tech_effect_mult(&"bleed_dps_mult"), BLEED_DURATION)
		&"pit_reaver":
			_apply_limited_area_damage(hit_pos, PIT_REAVER_CLEAVE_RADIUS, dealt_damage, hit_target, PIT_REAVER_CLEAVE_EXTRA_TARGETS)
		&"axe_caster":
			_apply_area_damage(hit_pos, AXE_CASTER_SPLASH_RADIUS * _tech_effect_mult(&"splash_radius_mult"), dealt_damage, hit_target)
		&"pyre_lobber":
			var hit_nodes: Array = _apply_area_damage(hit_pos, PYRE_LOBBER_AOE_RADIUS * _tech_effect_mult(&"splash_radius_mult"), dealt_damage, hit_target)
			_apply_status_to_target(hit_target, &"burn", PYRE_LOBBER_BURN_DPS, PYRE_LOBBER_BURN_DURATION)
			for n in hit_nodes:
				_apply_status_to_target(n, &"burn", PYRE_LOBBER_BURN_DPS, PYRE_LOBBER_BURN_DURATION)
		&"steam_walker":
			if target_killed:
				var splash_damage: int = max(1, int(round(float(dealt_damage) * STEAM_WALKER_KILL_SPLASH_FALLOFF)))
				_apply_area_damage(hit_pos, STEAM_WALKER_KILL_SPLASH_RADIUS * _tech_effect_mult(&"splash_radius_mult"), splash_damage, hit_target)
		&"wolfback":
			_apply_status_to_target(hit_target, &"freeze", 1.0, WOLFBACK_FREEZE_DURATION * _tech_effect_mult(&"freeze_duration_mult"))


func _apply_status_to_target(hit_target: Node, kind: StringName, value: float, duration: float) -> void:
	if hit_target == null or not is_instance_valid(hit_target):
		return
	if _is_dead(hit_target):
		return
	if hit_target.has_method("add_status_effect"):
		hit_target.add_status_effect(kind, value, duration, self)


func _apply_limited_area_damage(center: Vector3, radius: float, amount: int, primary_target: Node, limit: int) -> Array:
	var hit_nodes: Array = []
	if limit <= 0:
		return hit_nodes
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return hit_nodes
	var candidates: Array = []
	for n in CombatIndex.candidates(StringName("team_%d" % enemy_team), center, radius):
		if n == primary_target or not is_instance_valid(n) or not (n is Node3D):
			continue
		if _is_dead(n):
			continue
		var unit_node: Node3D = n
		var dist: float = unit_node.global_position.distance_to(center)
		if dist <= radius and n.has_method("apply_damage") and not _ignores_splash_damage(n):
			candidates.append({"node": n, "dist": dist})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("dist", 0.0)) < float(b.get("dist", 0.0))
	)
	for entry in candidates:
		if hit_nodes.size() >= limit:
			break
		var node: Node = entry.get("node", null) as Node
		if is_instance_valid(node) and node.has_method("apply_damage"):
			node.apply_damage(amount, self)
			hit_nodes.append(node)
	return hit_nodes


func _apply_area_damage(center: Vector3, radius: float, amount: int, primary_target: Node = null) -> Array:
	var hit_nodes: Array = []
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return hit_nodes
	for n in CombatIndex.candidates(StringName("team_%d" % enemy_team), center, radius):
		if n == primary_target or not is_instance_valid(n) or not (n is Node3D):
			continue
		if _is_dead(n):
			continue
		var unit_node: Node3D = n
		if unit_node.global_position.distance_to(center) <= radius and n.has_method("apply_damage") and not _ignores_splash_damage(n):
			n.apply_damage(amount, self)
			hit_nodes.append(n)
	for b in CombatIndex.candidates(StringName("buildings_team_%d" % enemy_team), center, radius):
		if b == primary_target or not is_instance_valid(b) or not (b is Node3D):
			continue
		if _is_dead(b):
			continue
		var building_node: Node3D = b
		if building_node.global_position.distance_to(center) <= radius and b.has_method("apply_damage"):
			b.apply_damage(amount, self)
			hit_nodes.append(b)
	return hit_nodes


func _apply_signature_on_hit(hit_target: Node, dealt_damage: int) -> void:
	if unit_id == &"jarl_thane":
		_apply_jarl_knockback(hit_target)
	elif unit_id == &"brassguard":
		_apply_brassguard_splash(hit_target, dealt_damage)


func _apply_jarl_knockback(hit_target: Node) -> void:
	if not (hit_target is CharacterBody3D):
		return
	var body: CharacterBody3D = hit_target
	var dir: Vector3 = body.global_position - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	body.velocity += dir.normalized() * JARL_THANE_KNOCKBACK_IMPULSE


func _apply_brassguard_splash(primary_target: Node, dealt_damage: int) -> void:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return
	var center: Vector3 = _signature_on_hit_target_pos(primary_target)
	var splash_damage: int = max(1, int(round(float(dealt_damage) * BRASSGUARD_SPLASH_FALLOFF)))
	var radius: float = BRASSGUARD_SPLASH_RADIUS * _tech_effect_mult(&"splash_radius_mult")
	for n in get_tree().get_nodes_in_group("team_%d" % enemy_team):
		if n == primary_target or not is_instance_valid(n) or not (n is Node3D):
			continue
		if _is_dead(n):
			continue
		if _ignores_splash_damage(n):
			continue
		var unit_node: Node3D = n
		if unit_node.global_position.distance_to(center) <= radius and n.has_method("apply_damage"):
			n.apply_damage(splash_damage, self)
	for b in get_tree().get_nodes_in_group("buildings_team_%d" % enemy_team):
		if b == primary_target or not is_instance_valid(b) or not (b is Node3D):
			continue
		if _is_dead(b):
			continue
		var building_node: Node3D = b
		if building_node.global_position.distance_to(center) <= radius and b.has_method("apply_damage"):
			b.apply_damage(splash_damage, self)


func _spawn_husk_rebirth() -> void:
	if unit_id != &"husk_bearer":
		return
	if has_meta("husk_rebirthed"):
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		parent_node = get_tree().current_scene
	if parent_node == null:
		parent_node = get_tree().root
	var rebirth_pos: Vector3 = global_position
	var rebirth_team: int = team
	var tree := get_tree()
	if tree == null:
		return
	tree.create_timer(HUSK_REBIRTH_DELAY).timeout.connect(func() -> void:
		if not is_instance_valid(parent_node):
			return
		var UnitScript: GDScript = load("res://scripts/core/unit.gd")
		var husk: Unit = UnitScript.new()
		husk.setup(&"husk_bearer", rebirth_team)
		husk.set_meta("husk_rebirthed", true)
		parent_node.add_child(husk)
		husk.global_position = rebirth_pos
		husk.hp = max(1, int(round(float(husk.max_hp) * HUSK_REBIRTH_HP_RATIO)))
	)


func _spawn_signature_death_units() -> void:
	if unit_id != &"bone_reaver":
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		parent_node = get_tree().current_scene
	if parent_node == null:
		parent_node = get_tree().root
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var split_count: int = BONE_REAVER_SPLIT_COUNT + int(round(_tech_effect_add(&"extra_death_spawn_count")))
	for i in range(split_count):
		var husk: Unit = UnitScript.new()
		husk.setup(&"husk_bearer", team)
		husk.set_meta("husk_rebirthed", true)
		parent_node.add_child(husk)
		var angle: float = TAU * float(i) / float(max(1, split_count))
		husk.global_position = global_position + Vector3(cos(angle), 0.0, sin(angle)) * 1.2


# Property accessor used by helpers
var dead: bool:
	get:
		return state == STATE_DEAD
