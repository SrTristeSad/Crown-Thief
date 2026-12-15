extends Node
## AIController
##
## A scripted opponent. Each tick it tries the next step of a build order;
## once core production is up it cycles training and sends periodic waves.
## No fancy planning — just enough to give the human something to fight.

const CrownSiegePlanner = preload("res://scripts/ai/crown_siege_planner.gd")
const CrownDefensePlanner = preload("res://scripts/ai/crown_defense_planner.gd")
const CrownGuardPlanner = preload("res://scripts/ai/crown_guard_planner.gd")
const CrownFormationPlanner = preload("res://scripts/ai/crown_formation_planner.gd")
const CrownBattlePlanner = preload("res://scripts/ai/crown_battle_planner.gd")
const CrownRecoveryPlanner = preload("res://scripts/ai/crown_recovery_planner.gd")
const CrownEconomyPlanner = preload("res://scripts/ai/crown_economy_planner.gd")
const CrownBarrierScript = preload("res://scripts/maps/crown_barriers.gd")

@export var team: int = 2
@export var difficulty: float = 1.0  # multiplies gold-tickrate handicap
@export_enum("Easy", "Normal", "Hard") var difficulty_level: String = "Normal"
@export var keep_path: NodePath

var _keep: Building = null
var _think_timer: float = 0.0
var _wave_timer: float = 0.0
var _income_handicap_timer: float = 0.0
var _spending_floor: int = 0
var _economy_peak: int = 0
var _defense_plan: Array[Dictionary] = []
var _guard_orders: Dictionary = {}  # instance id -> patrol cursor and retry state
var _formation_orders: Array[Dictionary] = []
var _formation_phase: int = 0
var _formation_deadline: float = 0.0
var _formation_objective: Building = null
var _wave_members: Dictionary = {}  # local IDs of ordinary offensive troops
var _wave_attackers: Array[Unit] = []
var _regroup_active: bool = false
var _regroup_started_at: float = 0.0
var _regroup_deadline: float = 0.0
var _regroup_next_plan_at: float = 0.0
var _regroup_cursor: int = 0
var _regroup_orders: Dictionary = {}
var _battle_cursor: int = 0
var _retreat_orders: Dictionary = {} # instance id -> destination and deadlines
var _retreat_locks: Dictionary = {} # no repeat retreat until naturally recovered
var _retreat_cursor: int = 0
var _wave_peak: int = 0
var _reinforce_next_at: float = 0.0
var _breach_active: bool = false
var _active_breach: Building = null
var _breach_units: Array[Unit] = []
var _breach_site: Dictionary = {}
var _failed_approaches: Array[Dictionary] = []
var _assault_entry: Dictionary = {}
var _adaptive_assault: bool = false
var _interior_enabled: bool = false
var _interior_breach: Vector3 = Vector3.ZERO
var _interior_target: Building = null
var _siege_wave_units: Array[Unit] = []
var _siege_escorts: Dictionary = {} # soldier ID -> escort, machine and flank
var _siege_recovery_orders: Dictionary = {}
var _siege_recovery_retry: Dictionary = {}
const SIEGE_RETREAT_HP := 0.35
const SIEGE_CRITICAL_HP := 0.20
const SIEGE_RETURN_HP := 0.80
const SIEGE_RECOVERY_MAX := 2
const SIEGE_RECOVERY_WAIT := 45.0
const SIEGE_RECOVERY_COOLDOWN := 30.0
var _crossing_pending: Array[Dictionary] = []
var _crossing_assembled: Array[Dictionary] = []
var _crossing_reform: bool = false
var _crossing_deploying: bool = false
var _crossing_deadline: float = 0.0
var _crossing_objective: Building = null
var _crossing_in_progress: bool = false
var _crossing_entrance: Vector3 = Vector3.ZERO
var _crossing_exit: Vector3 = Vector3.ZERO
var _crossing_next_at: float = 0.0

const CROSSING_BATCH_SIZE := 3
const CROSSING_INTERVAL := 1.0
const CROSSING_TOTAL_LIMIT := 90.0
const INTERIOR_WING_OFFSET := 4.5
const INTERIOR_SPACING := 4.0

const BASE_GOLD_HANDICAP_PER_SEC := 5.0
const DIFFICULTY_EASY := &"easy"
const DIFFICULTY_NORMAL := &"normal"
const DIFFICULTY_HARD := &"hard"

const DIFFICULTY_PROFILES: Dictionary = {
	DIFFICULTY_EASY: {
		"gold_mult": 0.65,
		"wave_size_mult": 0.80,
		"tower_headroom_mult": 1.90,
		"producer_headroom_mult": 1.55,
		"research_headroom_mult": 1.65,
	},
	DIFFICULTY_NORMAL: {
		"gold_mult": 1.00,
		"wave_size_mult": 1.00,
		"tower_headroom_mult": 1.50,
		"producer_headroom_mult": 1.25,
		"research_headroom_mult": 1.25,
	},
	DIFFICULTY_HARD: {
		"gold_mult": 1.35,
		"wave_size_mult": 1.18,
		"tower_headroom_mult": 1.20,
		"producer_headroom_mult": 1.05,
		"research_headroom_mult": 1.05,
	},
}

# Build order: pairs of (building_id, count_target). Profiles stay
# building-based so faction rosters can evolve independently in FactionCatalog.
const DEFAULT_BUILD_ORDER: Array = [
	[&"farm", 2],
	[&"barracks", 1],
	[&"tower", 1],
	[&"farm", 3],
	[&"archery", 1],
	[&"mine", 1],
	[&"tower", 2],
	[&"stable", 1],
	[&"farm", 5],
	[&"mine", 2],
	[&"barracks", 2],
	[&"tower", 3],
	[&"archery", 2],
]

const BUILD_ORDERS: Dictionary = {
	&"dardanor": DEFAULT_BUILD_ORDER,
	&"mirgath": [
		[&"farm", 1],
		[&"barracks", 1],
		[&"farm", 2],
		[&"barracks", 2],
		[&"archery", 1],
		[&"farm", 3],
		[&"stable", 1],
		[&"mine", 1],
		[&"barracks", 3],
		[&"farm", 5],
		[&"tower", 1],
		[&"archery", 2],
	],
	&"verdant": [
		[&"farm", 2],
		[&"archery", 1],
		[&"barracks", 1],
		[&"farm", 3],
		[&"stable", 1],
		[&"mine", 1],
		[&"archery", 2],
		[&"tower", 1],
		[&"farm", 5],
		[&"stable", 2],
	],
	&"ashen": [
		[&"farm", 2],
		[&"barracks", 1],
		[&"tower", 1],
		[&"archery", 1],
		[&"mine", 1],
		[&"farm", 4],
		[&"barracks", 2],
		[&"tower", 2],
		[&"stable", 1],
		[&"mine", 2],
		[&"farm", 5],
	],
	&"sahanar": [
		[&"farm", 2],
		[&"stable", 1],
		[&"farm", 3],
		[&"archery", 1],
		[&"barracks", 1],
		[&"farm", 5],
		[&"stable", 2],
		[&"mine", 1],
		[&"archery", 2],
		[&"tower", 1],
		[&"mine", 2],
	],
	&"granmar": [
		[&"farm", 2],
		[&"barracks", 1],
		[&"tower", 1],
		[&"mine", 1],
		[&"farm", 3],
		[&"barracks", 2],
		[&"archery", 1],
		[&"tower", 2],
		[&"stable", 1],
		[&"mine", 2],
		[&"farm", 4],
	],
	&"pirust": [
		[&"farm", 2],
		[&"mine", 1],
		[&"tower", 1],
		[&"archery", 1],
		[&"farm", 3],
		[&"tower", 2],
		[&"barracks", 1],
		[&"mine", 2],
		[&"stable", 1],
		[&"tower", 3],
		[&"archery", 2],
	],
	&"houndar": [
		[&"farm", 2],
		[&"barracks", 1],
		[&"stable", 1],
		[&"farm", 3],
		[&"barracks", 2],
		[&"archery", 1],
		[&"farm", 5],
		[&"stable", 2],
		[&"mine", 1],
		[&"tower", 1],
		[&"barracks", 3],
	],
}

# Wave composition over time. Picks first whose game_time threshold is <= match_time.
const DEFAULT_WAVE_TABLE: Array = [
	{"at": 120.0, "comp": [[&"melee", 4]]},
	{"at": 180.0, "comp": [[&"melee", 4], [&"ranged", 2]]},
	{"at": 240.0, "comp": [[&"melee", 5], [&"ranged", 3], [&"cavalry", 1]]},
	{"at": 300.0, "comp": [[&"melee", 6], [&"ranged", 4], [&"cavalry", 2], [&"hero", 1]]},
]

const WAVE_TABLES: Dictionary = {
	&"dardanor": DEFAULT_WAVE_TABLE,
	&"mirgath": [
		{"at": 120.0, "comp": [[&"melee", 5]]},
		{"at": 180.0, "comp": [[&"melee", 7], [&"ranged", 1]]},
		{"at": 240.0, "comp": [[&"melee", 8], [&"ranged", 2], [&"cavalry", 1]]},
		{"at": 300.0, "comp": [[&"melee", 11], [&"ranged", 2], [&"cavalry", 2], [&"hero", 1]]},
	],
	&"verdant": [
		{"at": 120.0, "comp": [[&"melee", 3], [&"ranged", 2]]},
		{"at": 180.0, "comp": [[&"melee", 3], [&"ranged", 4]]},
		{"at": 240.0, "comp": [[&"melee", 4], [&"ranged", 5], [&"cavalry", 1]]},
		{"at": 300.0, "comp": [[&"melee", 4], [&"ranged", 6], [&"cavalry", 2], [&"hero", 1]]},
	],
	&"ashen": [
		{"at": 120.0, "comp": [[&"melee", 4]]},
		{"at": 180.0, "comp": [[&"melee", 5], [&"ranged", 2]]},
		{"at": 240.0, "comp": [[&"melee", 6], [&"ranged", 3], [&"cavalry", 1]]},
		{"at": 300.0, "comp": [[&"melee", 8], [&"ranged", 4], [&"cavalry", 1], [&"hero", 1]]},
	],
	&"sahanar": [
		{"at": 120.0, "comp": [[&"ranged", 3]]},
		{"at": 180.0, "comp": [[&"ranged", 4], [&"cavalry", 1]]},
		{"at": 240.0, "comp": [[&"melee", 1], [&"ranged", 5], [&"cavalry", 3]]},
		{"at": 300.0, "comp": [[&"melee", 2], [&"ranged", 6], [&"cavalry", 4], [&"hero", 1]]},
	],
	&"granmar": [
		{"at": 120.0, "comp": [[&"melee", 3]]},
		{"at": 180.0, "comp": [[&"melee", 4], [&"ranged", 1]]},
		{"at": 240.0, "comp": [[&"melee", 5], [&"ranged", 2], [&"cavalry", 1]]},
		{"at": 300.0, "comp": [[&"melee", 6], [&"ranged", 2], [&"cavalry", 1], [&"hero", 1]]},
	],
	&"pirust": [
		{"at": 120.0, "comp": [[&"melee", 2], [&"ranged", 2]]},
		{"at": 180.0, "comp": [[&"melee", 2], [&"ranged", 3]]},
		{"at": 240.0, "comp": [[&"melee", 2], [&"ranged", 4], [&"cavalry", 1]]},
		{"at": 300.0, "comp": [[&"melee", 3], [&"ranged", 5], [&"cavalry", 2], [&"hero", 1]]},
	],
	&"houndar": [
		{"at": 120.0, "comp": [[&"melee", 5]]},
		{"at": 180.0, "comp": [[&"melee", 6], [&"ranged", 2]]},
		{"at": 240.0, "comp": [[&"melee", 7], [&"ranged", 3], [&"cavalry", 2]]},
		{"at": 300.0, "comp": [[&"melee", 8], [&"ranged", 3], [&"cavalry", 4], [&"hero", 1]]},
	],
}


static func build_order_for_faction(faction_id: StringName) -> Array:
	var normalized: StringName = FactionDB.normalize_faction_id(faction_id)
	return BUILD_ORDERS.get(normalized, DEFAULT_BUILD_ORDER)


static func wave_table_for_faction(faction_id: StringName) -> Array:
	var normalized: StringName = FactionDB.normalize_faction_id(faction_id)
	return WAVE_TABLES.get(normalized, DEFAULT_WAVE_TABLE)


static func difficulty_id_from_label(label: String) -> StringName:
	match label.strip_edges().to_lower():
		"easy":
			return DIFFICULTY_EASY
		"hard":
			return DIFFICULTY_HARD
		_:
			return DIFFICULTY_NORMAL


static func difficulty_label_from_id(difficulty_id: StringName) -> String:
	match difficulty_id:
		DIFFICULTY_EASY:
			return "Easy"
		DIFFICULTY_HARD:
			return "Hard"
		_:
			return "Normal"


static func difficulty_profile(difficulty_id: StringName) -> Dictionary:
	var profile: Dictionary = DIFFICULTY_PROFILES.get(difficulty_id, DIFFICULTY_PROFILES[DIFFICULTY_NORMAL]) as Dictionary
	return profile.duplicate(true)


static func gold_handicap_per_second_for_difficulty(difficulty_id: StringName) -> int:
	var profile: Dictionary = difficulty_profile(difficulty_id)
	return max(0, int(round(BASE_GOLD_HANDICAP_PER_SEC * float(profile.get("gold_mult", 1.0)))))


static func difficulty_adjusted_wave_composition(comp: Array, difficulty_id: StringName) -> Array:
	var profile: Dictionary = difficulty_profile(difficulty_id)
	var wave_mult: float = float(profile.get("wave_size_mult", 1.0))
	var out: Array = []
	for need in comp:
		if not (need is Array) or need.size() < 2:
			continue
		var count: int = int(need[1])
		out.append([need[0], max(1, int(round(float(count) * wave_mult)))])
	return out


# Deterministic AI randomness: seeded from the match seed + team so
# AI-vs-AI soaks and future replays reproduce. Never use global randi/randf
# in simulation paths.
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var match_seed: int = 0
	if has_node("/root/MultiplayerState"):
		match_seed = int(MultiplayerState.match_seed)
	_rng.seed = hash("%d:%d" % [match_seed, team])
	if keep_path != NodePath(""):
		var k := get_node_or_null(keep_path)
		if k is Building:
			_keep = k


func _process(delta: float) -> void:
	if not GameState.match_active:
		return
	_think_timer -= delta
	_wave_timer -= delta
	_income_handicap_timer -= delta

	# Steady gold trickle handicap: AI gets +5 gold/sec * difficulty so it
	# can stay competitive without perfect resource management.
	if _income_handicap_timer <= 0.0:
		GameState.add_gold(team, _gold_handicap_amount())
		_income_handicap_timer = 1.0

	if _think_timer <= 0.0:
		_think()
		_think_timer = 1.5

	if _wave_timer <= 0.0:
		_maybe_send_wave()
		_wave_timer = 30.0  # check every 30s; sends only when it has units


func _think() -> void:
	if _keep == null or not is_instance_valid(_keep) or _keep.dead:
		# Find any alive keep on our team if we lost the configured one
		var alive := get_tree().get_nodes_in_group("keep_team_%d" % team)
		_keep = null
		for k in alive:
			if is_instance_valid(k) and not k.dead:
				_keep = k
				break
	if _keep == null:
		_clear_formation()
		_clear_crossing(null)
		_breach_site.clear()
		_failed_approaches.clear()
		_assault_entry.clear()
		_adaptive_assault = false
		_reset_interior_assault()
		_clear_siege_recovery(null)
		_siege_wave_units.clear()
		_siege_escorts.clear()
		_clear_army_regroup()
		_wave_attackers.clear()
		_wave_members.clear()
		_wave_peak = 0
		_retreat_orders.clear()
		_retreat_locks.clear()
		return

	# Recompute reserves every think tick; builders spend only on arrival.
	_spending_floor = 0
	_economy_peak = maxi(_economy_peak, CrownEconomyPlanner.capacity(GameState.get_player(team), false))
	_train_builder_if_low()

	var enemy_keep: Building = _enemy_keep()
	_manage_defense_gates()
	_manage_base_guards(enemy_keep)
	var defenses: Array[Building] = _enemy_barriers(enemy_keep)
	var score: int = CrownSiegePlanner.threat_score(defenses)
	var built: bool = false
	if _needs_economy_recovery():
		built = _try_economy_recovery()
	elif _needs_siege_workshop(score):
		built = _try_siege_workshop()
		if not built:
			_spending_floor = int(FactionDB.building(&"siege_workshop").cost)
	else:
		built = _try_defensive_line(enemy_keep)
		if not built:
			built = _try_next_build_step()

	_train_siege_units(score)
	_train_from_producers()
	if not _manage_army_regroup(enemy_keep):
		_refresh_breach_orders(enemy_keep, defenses)
		_refresh_interior_orders(enemy_keep)
		_tick_formation(enemy_keep)
		_tick_crossing(enemy_keep)
		_manage_siege_recovery(enemy_keep)
		_manage_wave_recovery(enemy_keep)
		_manage_siege_escorts(enemy_keep)
		_manage_wave_combat(enemy_keep)

	# 4) Train hero from keep if we can afford and haven't yet.
	if not built:
		_train_hero_if_possible()

	# Fill productive vacancies before routine maintenance.
	_dispatch_harvesters()
	_dispatch_repairs()

	# 7) Once core production exists, unlock the faction signature producer.
	_upgrade_signature_producer()

	# 8) Spend spare gold on faction research at finished producers.
	_research_faction_techs()

	# 9) Spend spare gold upgrading the lowest-tier finished tower.
	_upgrade_towers()
	_spending_floor = 0


func _upgrade_towers() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	var best: Building = null
	var best_tier: int = 99
	for b in p.buildings:
		if not is_instance_valid(b) or b.dead or b.under_construction:
			continue
		if not (b.has_method("can_upgrade_tier") and b.can_upgrade_tier()):
			continue
		if int(b.tier) < best_tier:
			best_tier = int(b.tier)
			best = b
	if best == null:
		return
	var cost: int = int(best.next_tier_cost())
	# Only spend on tower upgrades when we have a comfortable buffer so we
	# don't starve the build order; difficulty controls that buffer.
	var headroom: int = _difficulty_headroom(cost, &"tower")
	if not _can_spend(headroom):
		return
	best.upgrade_tier()


func _upgrade_signature_producer() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	if not (p.has_finished_building(&"barracks") and p.has_finished_building(&"archery") and p.has_finished_building(&"stable")):
		return
	for b in p.buildings:
		if not is_instance_valid(b) or b.dead:
			continue
		if bool(FactionDB.building(b.get_building_id()).get("producer_upgrade", false)):
			return
		if "upgrading_producer" in b and b.upgrading_producer:
			return
	var best: Building = null
	for b in p.buildings:
		if not is_instance_valid(b) or b.dead or b.under_construction:
			continue
		if b.has_method("can_upgrade_producer") and b.can_upgrade_producer():
			best = b
			break
	if best == null:
		return
	var cost: int = int(best.next_producer_upgrade_cost())
	var headroom: int = _difficulty_headroom(cost, &"producer")
	if not _can_spend(headroom):
		return
	best.upgrade_producer()


func _research_faction_techs() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	for b in p.buildings:
		if not is_instance_valid(b) or b.dead or b.under_construction:
			continue
		if not b.has_method("tech_research_options"):
			continue
		if "researching_tech" in b and b.researching_tech:
			return
		var options: Array[StringName] = b.tech_research_options()
		for tech_id: StringName in options:
			if not b.can_research_tech(tech_id):
				continue
			var cost: int = FactionDB.research_cost(tech_id)
			var headroom: int = _difficulty_headroom(cost, &"research")
			if not _can_spend(headroom):
				continue
			b.start_research_tech(tech_id)
			return


func _dispatch_repairs() -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI:
		return
	var workforce: Array[Unit] = CrownEconomyPlanner.workers(p)
	var producing: int = 0
	for worker: Unit in workforce:
		if worker.state == Unit.STATE_REPAIR:
			return
		if worker.is_harvesting():
			producing += 1
	var best_worker: Unit = null
	var best_target: Building = null
	var best_score: float = -INF
	for node in p.buildings:
		if not is_instance_valid(node) or not node is Building or node.team != team:
			continue
		var building: Building = node
		var priority: int = CrownEconomyPlanner.repair_priority(building)
		if priority == 0:
			continue
		for worker: Unit in workforce:
			var idle: bool = worker.state == Unit.STATE_IDLE
			var urgent: bool = priority >= 2 and producing >= 2 and worker.is_harvesting() and worker.harvest_cargo() == 0
			if not idle and not urgent:
				continue
			if worker.get_effective_move_speed() <= 0.1:
				continue
			var score: float = CrownEconomyPlanner.repair_score(worker, building)
			if not idle:
				score -= 40.0
			score -= float(worker.harvest_cargo())
			if score > best_score:
				best_score = score
				best_worker = worker
				best_target = building
	if is_instance_valid(best_worker) and is_instance_valid(best_target):
		best_worker.start_repair(best_target)
		best_worker._plan_custom_path(best_target.global_position)

func _dispatch_harvesters() -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or not is_instance_valid(_keep):
		return
	var sources: Array[Building] = CrownEconomyPlanner.sources(p)
	for worker: Unit in CrownEconomyPlanner.workers(p):
		if worker.state != Unit.STATE_IDLE:
			continue
		var source: Building = CrownEconomyPlanner.best_source(worker, sources, _keep)
		if source != null and worker.start_harvest(source):
			worker._plan_custom_path(worker.move_target)

func _best_harvest_source_for(unit_node: Unit, sources: Array) -> Node:
	var options: Array[Building] = []
	for node in sources:
		if is_instance_valid(node) and node is Building:
			options.append(node)
	return CrownEconomyPlanner.best_source(unit_node, options, _keep)

func _train_builder_if_low() -> void:
	if _keep == null or _keep.under_construction:
		return
	var p = GameState.get_player(team)
	if p == null:
		return
	var builder_id: StringName = _builder_unit_id(p.faction_id)
	if builder_id == &"":
		return
	var builder_count: int = CrownEconomyPlanner.workers(p).size()
	# Count builders already queued in the keep.
	for queued_id in _keep.queue:
		if FactionDB.normalize_unit_id(queued_id) == builder_id:
			builder_count += 1
	var desired: int = CrownEconomyPlanner.worker_target(CrownEconomyPlanner.capacity(p), _difficulty_id())
	if builder_count >= desired:
		return
	if _keep.queue.size() >= 3:
		return
	var builder_data := FactionDB.unit(builder_id)
	if builder_data.is_empty():
		return
	if not _can_spend(FactionDB.unit_train_cost(builder_id)):
		return
	_keep.enqueue_unit(builder_id)


func _builder_unit_id(faction_id: StringName) -> StringName:
	var keep_units: Array[StringName] = FactionDB.producer_units(faction_id, &"keep")
	for uid: StringName in keep_units:
		var udata: Dictionary = FactionDB.unit(uid)
		if not udata.is_empty() and bool(udata.get("can_build", false)):
			return uid
	return &""


func _needs_economy_recovery() -> bool:
	var p := GameState.get_player(team) as Player
	return p != null and p.kind == GameState.AI and CrownEconomyPlanner.recovery_needed(CrownEconomyPlanner.capacity(p), _economy_peak)


func _try_economy_recovery() -> bool:
	if not _needs_economy_recovery():
		return false
	var cost: int = int(FactionDB.building(&"farm").cost)
	if not _can_spend(cost):
		_spending_floor = maxi(_spending_floor, cost)
		return false
	var worker: Unit = _find_idle_builder()
	if worker == null:
		return false
	return _place_ai_building(&"farm", worker)


func _try_next_build_step() -> bool:
	var p = GameState.get_player(team)
	if p == null:
		return false
	# No yields or orders occur before selecting a step, so one pending
	# count snapshot is sufficient for the entire build-order search.
	var pending: Dictionary = _pending_build_counts()
	for step in build_order_for_faction(p.faction_id):
		var bid: StringName = step[0]
		var target: int = step[1]
		var have: int = p.count_buildings_of(bid) + int(pending.get(bid, 0))
		if have >= target:
			continue
		var bdata := FactionDB.building(bid)
		if bdata.is_empty():
			continue
		if not _can_spend(int(bdata.cost)):
			return false  # waiting on gold; don't skip ahead
		var builder: Unit = _find_idle_builder()
		if builder == null:
			return false  # no idle builder; wait for one to free up or be trained
		return _place_ai_building(bid, builder)
	return false


func _pending_build_counts() -> Dictionary:
	var counts: Dictionary = {}
	var p = GameState.get_player(team)
	if p == null:
		return counts
	for node in p.units:
		if is_instance_valid(node) and node is Unit:
			var bid: StringName = node.pending_structure_id()
			if bid != &"":
				counts[bid] = int(counts.get(bid, 0)) + 1
	return counts


func _pending_build_count(bid: StringName) -> int:
	return int(_pending_build_counts().get(bid, 0))


func _pending_build_cost() -> int:
	var p = GameState.get_player(team)
	if p == null:
		return 0
	var total: int = 0
	for node in p.units:
		if is_instance_valid(node) and node is Unit:
			var id: StringName = node.pending_structure_id()
			if id != &"":
				total += int(FactionDB.building(id).get("cost", 0))
	return total


func _can_spend(cost: int) -> bool:
	var p = GameState.get_player(team)
	return p != null and int(p.gold) - _pending_build_cost() - _spending_floor >= cost


func _place_ai_building(bid: StringName, builder: Unit) -> bool:
	if not is_instance_valid(_keep) or not is_instance_valid(builder) or not builder.can_build_structure(bid):
		return false
	var bdata: Dictionary = FactionDB.building(bid)
	if bdata.is_empty() or not _can_spend(int(bdata.cost)):
		return false
	var pos: Vector3 = _find_free_spot(bdata.footprint)
	if not pos.is_finite():
		return false
	# Unit.start_build / Unit._spawn_pending_building own payment. The
	# previous AI paid here AND at arrival, charging twice.
	builder.start_build(bid, pos)
	return builder.pending_structure_id() == bid or builder.state == Unit.STATE_IDLE


func _find_idle_builder() -> Unit:
	var p := GameState.get_player(team) as Player
	if p == null:
		return null
	var fallback: Unit = null
	for worker: Unit in CrownEconomyPlanner.workers(p):
		if worker.get_effective_move_speed() <= 0.1:
			continue
		if worker.state == Unit.STATE_IDLE:
			return worker
		if worker.is_harvesting() and (fallback == null or worker.harvest_cargo() < fallback.harvest_cargo()):
			fallback = worker
	return fallback

func _find_free_spot(footprint: Vector2) -> Vector3:
	var origin := _keep.global_position
	var fp: Vector2 = footprint
	var half := Vector2(fp.x * 0.5, fp.y * 0.5)
	# Build an immutable local footprint snapshot once per search. There
	# are no yields or gameplay changes until the chosen site is returned.
	var blocked: Array[Vector4] = _placement_footprints()
	# Spiral outward from the keep.
	for r in range(8, 32, 4):
		for a in range(0, 360, 25):
			var rad := deg_to_rad(float(a))
			var pos := origin + Vector3(cos(rad) * float(r), 0, sin(rad) * float(r))
			if _spot_clear_with_footprints(pos, half, blocked):
				return pos
	# No legal site: try again later instead of overlapping a building.
	return Vector3.INF


func _placement_footprints() -> Array[Vector4]:
	# x/z centre and x/z half extents. Preserve existing inclusion rules
	# for every live building and pending construction from our workers.
	var blocked: Array[Vector4] = []
	for b in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(b):
			continue
		var fp: Vector2 = b.get_footprint() if b.has_method("get_footprint") else Vector2(2, 2)
		var point: Vector3 = b.global_position
		blocked.append(Vector4(point.x, point.z, fp.x * 0.5, fp.y * 0.5))
	var p = GameState.get_player(team)
	if p != null:
		for node in p.units:
			if not is_instance_valid(node) or not node is Unit:
				continue
			var id: StringName = node.pending_structure_id()
			if id == &"":
				continue
			var fp: Vector2 = FactionDB.building(id).footprint
			var point: Vector3 = node.pending_structure_position()
			blocked.append(Vector4(point.x, point.z, fp.x * 0.5, fp.y * 0.5))
	return blocked


func _spot_clear(pos: Vector3, half: Vector2) -> bool:
	return _spot_clear_with_footprints(pos, half, _placement_footprints())


func _spot_clear_with_footprints(pos: Vector3, half: Vector2, blocked: Array[Vector4]) -> bool:
	if not NavSystem.area_inside_grid(pos, half * 2.0):
		return false
	var candidate: Rect2 = CrownBarrierScript.rect_at(pos, half * 2.0).grow(0.5)
	for slot: Dictionary in _defense_plan:
		var planned: Vector2 = FactionDB.building(slot["id"]).footprint
		if candidate.intersects(CrownBarrierScript.rect_at(slot["position"], planned)):
			return false
	for footprint: Vector4 in blocked:
		if absf(pos.x - footprint.x) < half.x + footprint.z + 1.0 and absf(pos.z - footprint.y) < half.y + footprint.w + 1.0:
			return false
	return true


func _train_from_producers() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	var faction_id: StringName = p.faction_id
	for b in p.buildings:
		if not is_instance_valid(b) or b.dead or b.under_construction:
			continue
		if not b.is_producer() or b.get_building_id() == &"siege_workshop":
			continue
		if b.queue.size() >= 3:
			continue
		var options: Array[StringName] = FactionDB.producer_units(faction_id, b.get_building_id())
		var unlocked: Array[StringName] = []
		for opt in options:
			if FactionDB.unit_unlocked(team, opt):
				unlocked.append(opt)
		if unlocked.is_empty():
			continue
		var pick: StringName = _pick_weighted_unit(unlocked)
		if pick != &"" and _can_spend(FactionDB.unit_train_cost(pick)):
			b.enqueue_unit(pick)


func _pick_weighted_unit(unit_ids: Array[StringName]) -> StringName:
	if unit_ids.is_empty():
		return &""
	var total_weight: float = 0.0
	for uid: StringName in unit_ids:
		var udata: Dictionary = FactionDB.unit(uid)
		total_weight += max(0.0, float(udata.get("ai_weight", 1.0)))
	if total_weight <= 0.0:
		return unit_ids[_rng.randi() % unit_ids.size()]
	var roll: float = _rng.randf() * total_weight
	var acc: float = 0.0
	for uid: StringName in unit_ids:
		var udata: Dictionary = FactionDB.unit(uid)
		acc += max(0.0, float(udata.get("ai_weight", 1.0)))
		if roll <= acc:
			return uid
	return unit_ids[unit_ids.size() - 1]


func _train_hero_if_possible() -> void:
	if _keep == null or _keep.under_construction:
		return
	var p = GameState.get_player(team)
	if p == null:
		return
	if _keep.queue.size() > 0:
		return
	var owned_or_queued: Dictionary = {}
	for u in p.units:
		if not is_instance_valid(u) or not u.has_method("get_archetype"):
			continue
		if u.get_archetype() != FactionDB.ARCH_HERO:
			continue
		if "dead" in u and u.dead:
			continue
		if "unit_id" in u:
			owned_or_queued[FactionDB.normalize_unit_id(u.unit_id)] = true
	for queued_id in _keep.queue:
		var qdata: Dictionary = FactionDB.unit(queued_id)
		if not qdata.is_empty() and qdata.get("archetype", &"") == FactionDB.ARCH_HERO:
			owned_or_queued[FactionDB.normalize_unit_id(queued_id)] = true
	var heroes: Array[StringName] = FactionDB.producer_units(p.faction_id, &"keep")
	var pick: StringName = &""
	var pick_cost: int = -1
	for hid in heroes:
		var udata := FactionDB.unit(hid)
		if udata.is_empty():
			continue
		if udata.archetype != FactionDB.ARCH_HERO:
			continue
		if owned_or_queued.has(hid):
			continue
		if not FactionDB.unit_unlocked(team, hid):
			continue
		var train_cost: int = FactionDB.unit_train_cost(hid)
		if not _can_spend(train_cost):
			continue
		if train_cost > pick_cost:
			pick = hid
			pick_cost = train_cost
	if pick != &"":
		_keep.enqueue_unit(pick)


func _maybe_send_wave() -> void:
	if _regroup_active or not _formation_orders.is_empty() or _crossing_in_progress:
		return
	var enemy_keep: Building = _enemy_keep()
	if enemy_keep == null:
		return
	var p = GameState.get_player(team)
	if p == null or p.units.is_empty():
		return
	# Compute current wave composition from match time.
	var comp: Array = []
	var waves: Array = wave_table_for_faction(p.faction_id)
	for entry in waves:
		if GameState.match_time >= entry.at:
			comp = entry.comp
	if comp.is_empty():
		return
	comp = difficulty_adjusted_wave_composition(comp, _difficulty_id())

	# Count offensive troops only; defenders must not satisfy attack quotas.
	var idle_by_arch: Dictionary = {}
	for u in p.units:
		if not is_instance_valid(u) or u.state == Unit.STATE_DEAD or _is_guard(u) or _is_retreating(u):
			continue
		var udata: Dictionary = FactionDB.unit(u.unit_id)
		if udata.is_empty():
			continue
		if bool(udata.get("can_build", false)):
			continue
		var arch: StringName = udata.archetype
		idle_by_arch[arch] = int(idle_by_arch.get(arch, 0)) + 1

	var wave_ready := true
	for need in comp:
		var arch_id: StringName = need[0]
		var count: int = need[1]
		if int(idle_by_arch.get(arch_id, 0)) < count:
			wave_ready = false
			break
	if not wave_ready:
		return

	_send_attack_wave(enemy_keep, _enemy_barriers(enemy_keep))


func _enemy_keep() -> Building:
	var enemy_team: int = GameState.enemy_team_of(team)
	if enemy_team == GameState.TEAM_NEUTRAL:
		return null
	for node in get_tree().get_nodes_in_group("keep_team_%d" % enemy_team):
		if is_instance_valid(node) and node is Building and not node.dead:
			return node
	return null


func _enemy_barriers(enemy_keep: Building) -> Array[Building]:
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	return CrownSiegePlanner.barriers(enemy, enemy_keep)


func _defense_count() -> int:
	var p := GameState.get_player(team) as Player
	if p == null:
		return 0
	var count: int = 0
	for node in p.buildings:
		if is_instance_valid(node) and node is Building and not node.dead and node.is_fortification():
			count += 1
	for node in p.units:
		if is_instance_valid(node) and node is Unit and CrownBarrierScript.is_barrier(node.pending_structure_id()):
			count += 1
	return count


func _try_defensive_line(enemy_keep: Building) -> bool:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or not is_instance_valid(_keep) or not is_instance_valid(enemy_keep):
		return false
	var profile: Dictionary = CrownDefensePlanner.profile(_difficulty_id())
	if GameState.match_time < float(profile["at"]):
		return false
	# Defenses are a midgame investment, never a substitute for food,
	# income, training or the original first defensive tower.
	if p.count_finished_buildings_of(&"farm") + p.count_finished_buildings_of(&"mine") < 3:
		return false
	if not p.has_finished_building(&"tower") or not (p.has_finished_building(&"barracks") or p.has_finished_building(&"archery")):
		return false
	var half: int = int(profile["half"])
	if _defense_count() >= half * 2 + 1:
		return false
	for node in p.buildings:
		if is_instance_valid(node) and node is Building and not node.dead and node.is_fortification() and node.under_construction:
			return false
	for node in p.units:
		if is_instance_valid(node) and node is Unit and CrownBarrierScript.is_barrier(node.pending_structure_id()):
			return false
	var builder: Unit = _find_idle_builder()
	if builder == null:
		return false
	var plan: Array[Dictionary] = _defense_plan
	if plan.is_empty():
		plan = CrownDefensePlanner.choose_layout(get_tree(), team, _keep.global_position, enemy_keep.global_position, half)
	for slot: Dictionary in plan:
		var id: StringName = slot["id"]
		var status: int = CrownDefensePlanner.slot_status(get_tree(), team, slot)
		if status != CrownDefensePlanner.EMPTY:
			# Build (or rebuild) the entrance first. Do not erect flanking
			# walls if the planned entrance is currently unavailable.
			if CrownBarrierScript.is_gate(id) and status != CrownDefensePlanner.OWN:
				return false
			continue
		var pos: Vector3 = slot["position"]
		var data: Dictionary = FactionDB.building(id)
		if not builder.can_build_structure(id) or not _can_spend(int(data.cost) + int(profile["buffer"])):
			return false
		if not CrownBarrierScript.can_place(get_tree(), pos, data.footprint):
			if CrownBarrierScript.is_gate(id):
				return false
			continue
		# Only commit the layout once an actual builder order is accepted.
		builder.start_build(id, pos)
		if builder.pending_structure_id() == id:
			_defense_plan = plan
			return true
	return false


func _manage_defense_gates() -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI:
		return
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	for node in p.buildings:
		if not is_instance_valid(node) or not node is Building:
			continue
		var gate: Building = node
		if gate.team != team:
			continue
		var order: int = CrownDefensePlanner.gate_order(gate, enemy)
		if order != -1:
			# Existing gate contract refuses closure on an occupied passage.
			gate.set_gate_open(order == 1)


func _is_guard(unit: Node) -> bool:
	return is_instance_valid(unit) and _guard_orders.has(unit.get_instance_id())


func _guard_wave_requirements(faction_id: StringName) -> Dictionary:
	var waves: Array = wave_table_for_faction(faction_id)
	var comp: Array = []
	if not waves.is_empty():
		comp = waves[0].comp
	for entry in waves:
		if GameState.match_time >= float(entry.at):
			comp = entry.comp
	var required: Dictionary = {}
	for need in difficulty_adjusted_wave_composition(comp, _difficulty_id()):
		required[StringName(need[0])] = int(need[1])
	return required


func _manage_base_guards(enemy_keep: Building) -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or not is_instance_valid(_keep) or _keep.dead:
		_guard_orders.clear()
		return
	var home: Vector3 = _keep.global_position
	var enemy_position: Vector3 = enemy_keep.global_position if is_instance_valid(enemy_keep) else home + Vector3.FORWARD
	var assets: Array[Building] = CrownGuardPlanner.protected_assets(p, _keep, enemy_position)
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	var threats: Array[Unit] = CrownGuardPlanner.nearby_threats(enemy, home, assets)
	var threatened: bool = not threats.is_empty()
	var counts: Dictionary = {}
	var regular: Array[Unit] = []
	for node in p.units:
		if not is_instance_valid(node) or not node is Unit or node.team != team:
			continue
		var unit: Unit = node
		if not CrownGuardPlanner.eligible(unit):
			continue
		regular.append(unit)
		var arch: StringName = unit.get_archetype()
		counts[arch] = int(counts.get(arch, 0)) + 1
	var limit: int = CrownGuardPlanner.quota(_difficulty_id(), regular.size(), threatened)
	var required: Dictionary = _guard_wave_requirements(p.faction_id)
	var next: Dictionary = {}
	# Keep existing assignments before taking an idle local soldier.
	# During calm periods never reserve an archetype needed by the wave.
	for retain: bool in [true, false]:
		for unit: Unit in regular:
			if next.size() >= limit:
				break
			var id: int = unit.get_instance_id()
			if _guard_orders.has(id) != retain:
				continue
			if not retain:
				if unit.state != Unit.STATE_IDLE or unit.global_position.distance_to(home) > CrownGuardPlanner.POST_RADIUS:
					continue
				if _breach_units.has(unit) or _in_formation(unit) or _wave_members.has(unit.get_instance_id()) or _is_retreating(unit):
					continue
			var arch: StringName = unit.get_archetype()
			if not threatened and int(counts.get(arch, 0)) <= int(required.get(arch, 0)):
				continue
			counts[arch] = int(counts[arch]) - 1
			next[id] = _guard_orders.get(id, {"cursor": 0, "post": -1, "retry": -1.0})
	_guard_orders = next
	var index: int = 0
	for unit: Unit in regular:
		var id: int = unit.get_instance_id()
		if not _guard_orders.has(id):
			continue
		var order: Dictionary = _guard_orders[id]
		var threat: Unit = CrownGuardPlanner.nearest_threat(unit, threats)
		if threat != null and unit.global_position.distance_to(home) <= CrownGuardPlanner.LEASH_RADIUS:
			# Do not restart the path or attack every think tick.
			if unit.state != Unit.STATE_ATTACK or unit.target != threat:
				unit.attack_target(threat)
		else:
			_patrol_guard(unit, order, assets, index, home, enemy_position)
		_guard_orders[id] = order
		index += 1


func _patrol_guard(unit: Unit, order: Dictionary, assets: Array[Building], index: int, home: Vector3, enemy: Vector3) -> void:
	if assets.is_empty():
		return
	var first: Building = assets[index % assets.size()]
	var current_post: int = first.get_instance_id()
	var current_point: Vector3 = unit.move_target
	if int(order.get("post", -1)) == current_post and unit.state == Unit.STATE_MOVE and GameState.match_time < float(order.get("retry", -1.0)) and NavSystem.is_ready_for_queries() and NavSystem.has_line_of_sight(current_point, current_point):
		return
	# Select a valid, reachable post. Never issue a move into a blocked
	# destination merely because the original unit API has a direct fallback.
	for offset: int in range(assets.size()):
		var asset: Building = assets[(index + offset) % assets.size()]
		var points: Array[Vector3] = CrownGuardPlanner.patrol_points(asset, home, enemy)
		if points.is_empty():
			continue
		if int(order.get("post", -1)) != asset.get_instance_id():
			order["cursor"] = 0
		var cursor: int = int(order.get("cursor", 0))
		for i: int in range(points.size()):
			var point: Vector3 = points[(cursor + i) % points.size()]
			if unit.global_position.distance_to(point) < 0.75 and points.size() > 1:
				continue
			if NavSystem.find_path(unit.global_position, point).is_empty():
				continue
			unit.move_to(point)
			order["cursor"] = (cursor + i + 1) % points.size()
			order["post"] = asset.get_instance_id()
			order["retry"] = GameState.match_time + CrownGuardPlanner.RETRY_SECONDS
			return
	# No reachable post. Drop an obsolete chase instead of following an
	# enemy beyond the protected area.
	if unit.state == Unit.STATE_ATTACK:
		unit.stop()


func _needs_siege_workshop(score: int) -> bool:
	var p := GameState.get_player(team) as Player
	if p == null or score < 2 or GameState.match_time < CrownSiegePlanner.earliest_workshop_time(_difficulty_id()):
		return false
	if p.count_buildings_of(&"siege_workshop") + _pending_build_count(&"siege_workshop") > 0:
		return false
	return p.count_finished_buildings_of(&"farm") + p.count_finished_buildings_of(&"mine") >= 2 and (p.has_finished_building(&"barracks") or p.has_finished_building(&"archery"))


func _try_siege_workshop() -> bool:
	return _place_ai_building(&"siege_workshop", _find_idle_builder())


func _siege_count(kind: StringName) -> int:
	var p := GameState.get_player(team) as Player
	if p == null:
		return 0
	var count: int = 0
	for node in p.units:
		if is_instance_valid(node) and node is Unit and not node.dead and node.data.get("siege_kind", &"") == kind:
			count += 1
	for node in p.buildings:
		if not is_instance_valid(node) or not node is Building or node.dead:
			continue
		for id: StringName in node.queue:
			if FactionDB.unit(id).get("siege_kind", &"") == kind:
				count += 1
	return count


func _train_siege_units(score: int) -> void:
	var p := GameState.get_player(team) as Player
	if p == null:
		return
	var quotas: Dictionary = CrownSiegePlanner.quotas(_difficulty_id(), score)
	if quotas.is_empty():
		return
	for node in p.buildings:
		if not is_instance_valid(node) or not node is Building or node.dead or node.under_construction:
			continue
		var workshop: Building = node
		if workshop.get_building_id() != &"siege_workshop" or not workshop.queue.is_empty():
			continue
		for kind: StringName in [&"catapult", &"ram"]:
			if _siege_count(kind) >= int(quotas.get(kind, 0)):
				continue
			for id: StringName in FactionDB.producer_units(p.faction_id, &"siege_workshop"):
				if FactionDB.unit(id).get("siege_kind", &"") != kind:
					continue
				var cost: int = FactionDB.unit_train_cost(id)
				if _can_spend(cost):
					workshop.enqueue_unit(id)
				else:
					_spending_floor = maxi(_spending_floor, cost)
				return


func _send_attack_wave(enemy_keep: Building, defenses: Array[Building], prepared: Dictionary = {}) -> void:
	if _regroup_active:
		return
	var p := GameState.get_player(team) as Player
	if p == null or not is_instance_valid(enemy_keep):
		return
	_clear_formation()
	_clear_crossing(enemy_keep)
	var breach: Building = null
	var local_ai: bool = p.kind == GameState.AI and not MultiplayerState.has_multiplayer_match()
	_failed_approaches = CrownSiegePlanner.recent_failures(_failed_approaches, GameState.match_time)
	var existing_breach: bool = is_instance_valid(_active_breach) and CrownSiegePlanner.is_blocking_barrier(_active_breach)
	var continuing: bool = local_ai and _adaptive_assault and (existing_breach or _interior_enabled)
	if is_instance_valid(_keep):
		if continuing:
			# Reinforcements keep the selected direction, even after the
			# original failure memory expires or the assault moves inside.
			if existing_breach:
				breach = _active_breach
		elif local_ai and not _failed_approaches.is_empty():
			var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
			breach = CrownSiegePlanner.choose_adaptive_breach(_keep.global_position, enemy_keep.global_position, defenses, enemy, _failed_approaches, GameState.match_time)
		else:
			breach = CrownSiegePlanner.choose_breach(_keep.global_position, enemy_keep.global_position, defenses)
	_adaptive_assault = continuing or (local_ai and not _failed_approaches.is_empty() and is_instance_valid(breach))
	_active_breach = breach
	_breach_site = _capture_breach_site(breach)
	if not _breach_site.is_empty() and (not continuing or _assault_entry.is_empty()):
		_assault_entry = _breach_site.duplicate()
	elif not continuing and not _interior_enabled:
		_assault_entry.clear()
	_breach_active = breach != null
	_breach_units.clear()
	_siege_escorts.clear()
	_siege_wave_units.clear()
	_wave_attackers.clear()
	if breach != null or p.kind != GameState.AI or MultiplayerState.has_multiplayer_match():
		_reset_interior_assault()
	var objective: Building = _current_wave_objective(enemy_keep)
	var local: Array[Unit] = []
	var attackers: Array[Unit] = []
	for node in p.units:
		if not is_instance_valid(node) or not node is Unit:
			continue
		var unit: Unit = node
		if unit.dead or unit.can_build() or not unit.can_attack() or _is_guard(unit):
			continue
		var recovering_siege: bool = unit.is_siege() and _siege_recovery_orders.has(unit.get_instance_id())
		if not prepared.is_empty() and not prepared.has(unit.get_instance_id()) and not recovering_siege:
			continue
		if unit.is_siege() and (recovering_siege or not _is_retreating(unit)):
			_siege_wave_units.append(unit)
		if _is_retreating(unit):
			continue
		attackers.append(unit)
		_wave_attackers.append(unit)
		if p.kind == GameState.AI and CrownBattlePlanner.eligible(unit):
			_wave_members[unit.get_instance_id()] = true
		if _breach_active:
			_breach_units.append(unit)
		if local.size() < CrownFormationPlanner.MAX_MEMBERS and is_instance_valid(_keep) and CrownFormationPlanner.eligible(unit, _keep.global_position):
			local.append(unit)
	_wave_peak = _wave_members.size()
	_reinforce_next_at = maxf(_reinforce_next_at, GameState.match_time + CrownRecoveryPlanner.REINFORCE_INTERVAL)
	# Only mixed local reserves form up. Distant reinforcements and
	# already engaged units keep ordinary combat behavior.
	if p.kind == GameState.AI and is_instance_valid(_keep):
		var fp: Vector2 = objective.get_footprint()
		var objective_radius: float = maxf(fp.x, fp.y) * 0.5
		# A wider siege formation is worthwhile only against a closed
		# fortification and with a local ram. Keep the old planning
		# path if the specialized layout cannot fit the terrain.
		var needs_lane: bool = false
		if breach != null and not MultiplayerState.has_multiplayer_match():
			for unit: Unit in local:
				if CrownFormationPlanner.role(unit) == &"ram":
					needs_lane = true
					break
		_formation_orders = CrownFormationPlanner.plan(local, _keep.global_position, objective.global_position, objective_radius, needs_lane)
		if needs_lane and _formation_orders.is_empty():
			_formation_orders = CrownFormationPlanner.plan(local, _keep.global_position, objective.global_position, objective_radius)
	if not _formation_orders.is_empty():
		_formation_objective = objective
		_start_formation_phase(CrownFormationPlanner.PHASE_RALLY)
	for unit: Unit in attackers:
		if _in_formation(unit):
			continue
		if unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target):
			continue
		_order_wave_unit(unit, objective)


func _is_retreating(unit: Node) -> bool:
	return is_instance_valid(unit) and (_retreat_orders.has(unit.get_instance_id()) or _siege_recovery_orders.has(unit.get_instance_id()) or _regroup_orders.has(unit.get_instance_id()))


func _current_wave_objective(enemy_keep: Building) -> Building:
	if _breach_active and is_instance_valid(_active_breach) and CrownSiegePlanner.is_blocking_barrier(_active_breach):
		return _active_breach
	if _interior_enabled and is_instance_valid(_interior_target) and CrownSiegePlanner.valid_interior_tower(_interior_target, enemy_keep, _interior_breach):
		return _interior_target
	return enemy_keep


func _finish_retreat(unit: Unit, objective: Building) -> void:
	_retreat_orders.erase(unit.get_instance_id())
	if not is_instance_valid(objective) or objective.dead or unit.dead:
		return
	if unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target):
		return
	_order_wave_unit(unit, objective)


func _update_retreat(unit: Unit, order: Dictionary, objective: Building, home: Vector3, enemy_index: Dictionary, occupied: Array[Vector3]) -> void:
	var now: float = GameState.match_time
	var point: Vector3 = order["point"]
	# An expired retreat must finish regardless of post safety.
	if now >= float(order["deadline"]):
		_finish_retreat(unit, objective)
		return
	var at_post: bool = unit.global_position.distance_to(point) <= CrownRecoveryPlanner.ARRIVAL_RADIUS
	var safe: bool = CrownRecoveryPlanner.is_safe(point, enemy_index) and NavSystem.has_line_of_sight(point, point)
	if at_post and safe:
		if float(order["arrived_at"]) < 0.0:
			order["arrived_at"] = now
			# A second arrival must not extend the initial regroup deadline.
			if not bool(order.get("has_arrived", false)):
				order["deadline"] = now + CrownRecoveryPlanner.MAX_REST
				order["has_arrived"] = true
		if unit.state == Unit.STATE_MOVE:
			unit.stop()
		var waited: float = now - float(order["arrived_at"])
		if waited >= CrownRecoveryPlanner.REST_SECONDS:
			_finish_retreat(unit, objective)
			return
		_retreat_orders[unit.get_instance_id()] = order
		return
	# An enemy approaching the rally point interrupts regrouping.
	# Revalidate a blocked/consumed route at a bounded interval.
	order["arrived_at"] = -1.0
	if now < float(order["retry_at"]):
		return
	order["retry_at"] = now + CrownRecoveryPlanner.RETRY_SECONDS
	var reachable: bool = safe and NavSystem.is_ready_for_queries() and not NavSystem.find_path(unit.global_position, point).is_empty()
	if not reachable or unit.state != Unit.STATE_MOVE:
		var others: Array[Vector3] = occupied.duplicate()
		others.erase(point)
		var replacement: Vector3 = CrownRecoveryPlanner.safe_post(unit, home, enemy_index, others)
		if not replacement.is_finite():
			_finish_retreat(unit, objective)
			return
		occupied.erase(point)
		occupied.append(replacement)
		order["point"] = replacement
		unit.move_to(replacement)
	_retreat_orders[unit.get_instance_id()] = order


func _clear_army_regroup() -> void:
	_regroup_active = false
	_regroup_started_at = 0.0
	_regroup_deadline = 0.0
	_regroup_next_plan_at = 0.0
	_regroup_cursor = 0
	_regroup_orders.clear()


func _begin_army_regroup() -> void:
	if not _assault_entry.is_empty():
		var failed_point: Vector3 = _assault_entry["centre"]
		_failed_approaches = CrownSiegePlanner.remember_failure(_failed_approaches, failed_point, GameState.match_time)
	_assault_entry.clear()
	_adaptive_assault = false
	_reset_interior_assault()
	_regroup_active = true
	_regroup_started_at = GameState.match_time
	_regroup_deadline = GameState.match_time + CrownRecoveryPlanner.REGROUP_MAX_SECONDS
	_regroup_next_plan_at = GameState.match_time
	_regroup_cursor = 0
	_clear_formation()
	_clear_crossing(null)
	_breach_active = false
	_active_breach = null
	_breach_site.clear()
	_breach_units.clear()
	_siege_escorts.clear()
	_retreat_orders.clear()
	# Do not clear siege recovery orders: already-withdrawn machines may
	# continue their normal worker repairs during the strategic pause.


func _regroup_participant(unit: Unit) -> bool:
	return is_instance_valid(unit) and not unit.dead and unit.team == team and unit.can_attack() and not unit.can_build() and not unit.has_meta("temporary_summon") and not unit.has_meta("mirage_decoy") and not _is_guard(unit) and not _siege_recovery_orders.has(unit.get_instance_id()) and (_wave_members.has(unit.get_instance_id()) or _wave_attackers.has(unit) or _siege_wave_units.has(unit))


func _regroup_ready_wave(p: Player, home: Vector3, enemy_index: Dictionary) -> Dictionary:
	var prepared: Dictionary = {}
	if not CrownRecoveryPlanner.is_safe(home, enemy_index):
		return prepared
	var required: Dictionary = _guard_wave_requirements(p.faction_id)
	if required.is_empty():
		return prepared
	var counts: Dictionary = {}
	for node in p.units:
		if not is_instance_valid(node) or not node is Unit or node.team != team or _is_guard(node) or _siege_recovery_orders.has(node.get_instance_id()):
			continue
		var unit: Unit = node
		if unit.is_siege():
			if not unit.dead and unit.state == Unit.STATE_IDLE and CrownRecoveryPlanner.health_ratio(unit) >= SIEGE_RETURN_HP and unit.global_position.distance_to(home) <= CrownRecoveryPlanner.REGROUP_HOME_RADIUS and CrownRecoveryPlanner.is_safe(unit.global_position, enemy_index):
				prepared[unit.get_instance_id()] = true
			continue
		if not CrownRecoveryPlanner.regroup_ready(unit, home, enemy_index):
			continue
		prepared[unit.get_instance_id()] = true
		var archetype: StringName = unit.get_archetype()
		counts[archetype] = int(counts.get(archetype, 0)) + 1
	for archetype in required:
		if int(counts.get(archetype, 0)) < int(required[archetype]):
			return {}
	return prepared


func _manage_army_regroup(enemy_keep: Building) -> bool:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or MultiplayerState.has_multiplayer_match() or not is_instance_valid(_keep) or _keep.dead or not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_clear_army_regroup()
		return false
	if not _regroup_active:
		if _wave_peak < CrownRecoveryPlanner.REGROUP_MIN_PEAK:
			return false
		var survivors: int = 0
		for node in p.units:
			if is_instance_valid(node) and node is Unit and not node.dead and _wave_members.has(node.get_instance_id()):
				survivors += 1
		if not CrownRecoveryPlanner.should_regroup(_wave_peak, survivors):
			return false
		_begin_army_regroup()
	# Recovery remains active, but its completed machines do not rejoin
	# the previous attack while a strategic regroup is in progress.
	_manage_siege_recovery(enemy_keep)
	var home: Vector3 = _keep.global_position
	var now: float = GameState.match_time
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	var foes: Array[Unit] = []
	if enemy != null:
		for node in enemy.units:
			if is_instance_valid(node) and node is Unit and not node.dead and node.team == enemy.team:
				foes.append(node)
	var enemy_index: Dictionary = CrownBattlePlanner.index_units(foes)
	var participants: Array[Unit] = []
	var live: Dictionary = {}
	for node in p.units:
		if is_instance_valid(node) and node is Unit and _regroup_participant(node):
			participants.append(node)
			live[node.get_instance_id()] = node
	var occupied: Array[Vector3] = []
	for recovery: Dictionary in _siege_recovery_orders.values():
		occupied.append(recovery["point"])
	for id: int in _regroup_orders.keys():
		if not live.has(id):
			_regroup_orders.erase(id)
			continue
		var point: Vector3 = _regroup_orders[id]["point"]
		occupied.append(point)
	var can_plan: bool = now >= _regroup_next_plan_at
	var budget: int = CrownRecoveryPlanner.REGROUP_PLAN_BUDGET if can_plan else 0
	var waiting: bool = false
	for i: int in range(participants.size()):
		var unit: Unit = participants[(_regroup_cursor + i) % participants.size()]
		var id: int = unit.get_instance_id()
		var order: Dictionary = _regroup_orders.get(id, {})
		var at_home: bool = unit.global_position.distance_to(home) <= CrownRecoveryPlanner.REGROUP_HOME_RADIUS and CrownRecoveryPlanner.is_safe(unit.global_position, enemy_index)
		if not order.is_empty():
			var point: Vector3 = order["point"]
			var safe: bool = NavSystem.is_ready_for_queries() and NavSystem.has_line_of_sight(point, point) and CrownRecoveryPlanner.is_safe(point, enemy_index)
			if safe and unit.global_position.distance_to(point) <= CrownRecoveryPlanner.ARRIVAL_RADIUS:
				if unit.state != Unit.STATE_IDLE:
					unit.stop()
				continue
			waiting = true
			if safe and unit.state == Unit.STATE_MOVE and unit.move_target.distance_to(point) <= 0.5:
				continue
			if budget <= 0:
				continue
			occupied.erase(point)
			_regroup_orders.erase(id)
		elif at_home:
			# Units already in a safe base need not move to a new post.
			if unit.state != Unit.STATE_IDLE:
				unit.stop()
			continue
		else:
			waiting = true
			if budget <= 0:
				if unit.state != Unit.STATE_ATTACK or not is_instance_valid(unit.target) or not unit.target is Unit or unit.target.dead:
					unit.stop()
				continue
		budget -= 1
		var post: Vector3 = CrownRecoveryPlanner.safe_post(unit, home, enemy_index, occupied)
		if post.is_finite() and unit.get_effective_move_speed() > 0.1:
			occupied.append(post)
			_regroup_orders[id] = {"unit": unit, "point": post}
			unit.move_to(post)
		else:
			# No reachable safe post: retain a live defensive engagement,
			# otherwise halt the old offensive move instead of feeding troops.
			if unit.state != Unit.STATE_ATTACK or not is_instance_valid(unit.target) or not unit.target is Unit or unit.target.dead:
				unit.stop()
	if can_plan:
		_regroup_next_plan_at = now + CrownRecoveryPlanner.RETRY_SECONDS
		_regroup_cursor = (_regroup_cursor + CrownRecoveryPlanner.REGROUP_PLAN_BUDGET) % participants.size() if not participants.is_empty() else 0
	if now - _regroup_started_at >= CrownRecoveryPlanner.REGROUP_MIN_SECONDS and not waiting:
		var prepared: Dictionary = _regroup_ready_wave(p, home, enemy_index)
		if not prepared.is_empty():
			_clear_army_regroup()
			_wave_members.clear()
			_wave_peak = 0
			_send_attack_wave(enemy_keep, _enemy_barriers(enemy_keep), prepared)
			_wave_timer = 30.0
			return true
	if now >= _regroup_deadline:
		# Release the old offensive membership. A later normal wave still
		# has to satisfy the faction's usual composition and base defense.
		_clear_army_regroup()
		_wave_members.clear()
		_wave_attackers.clear()
		_wave_peak = 0
		_siege_wave_units.clear()
		_reset_interior_assault()
		_wave_timer = maxf(_wave_timer, 15.0)
	return true


func _manage_wave_recovery(enemy_keep: Building) -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or not is_instance_valid(_keep) or not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_retreat_orders.clear()
		_retreat_locks.clear()
		_wave_peak = 0
		return
	# No wave, recovery orders or locks means no possible retreat or
	# surviving frontline anchor for reinforcements.
	if _wave_members.is_empty() and _retreat_orders.is_empty() and _retreat_locks.is_empty():
		_retreat_cursor = 0
		return
	var home: Vector3 = _keep.global_position
	var objective: Building = _current_wave_objective(enemy_keep)
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	var foes: Array[Unit] = []
	if enemy != null:
		for node in enemy.units:
			if is_instance_valid(node) and node is Unit and not node.dead and node.team == enemy.team:
				foes.append(node)
	var enemy_index: Dictionary = CrownBattlePlanner.index_units(foes)
	var allies: Array[Unit] = []
	var live: Dictionary = {}
	var members: Array[Unit] = []
	for node in p.units:
		if not is_instance_valid(node) or not node is Unit or node.dead or node.team != team:
			continue
		var unit: Unit = node
		var id: int = unit.get_instance_id()
		live[id] = unit
		if not _is_retreating(unit):
			allies.append(unit)
		if _wave_members.has(id) and CrownBattlePlanner.eligible(unit) and not _is_guard(unit):
			members.append(unit)
	for id: int in _retreat_locks.keys():
		if not live.has(id) or CrownRecoveryPlanner.health_ratio(live[id]) >= CrownRecoveryPlanner.RECOVERED_HP:
			_retreat_locks.erase(id)
	for id: int in _retreat_orders.keys():
		if not live.has(id) or not _wave_members.has(id) or _is_guard(live[id]):
			_retreat_orders.erase(id)
	var occupied: Array[Vector3] = []
	for order: Dictionary in _retreat_orders.values():
		occupied.append(order["point"])
	for id: int in _retreat_orders.keys():
		var unit: Unit = live[id]
		_update_retreat(unit, _retreat_orders[id], objective, home, enemy_index, occupied)
	var limit: int = int(CrownRecoveryPlanner.profile(_difficulty_id())["retreat"])
	var ally_index: Dictionary = {}
	var ally_index_ready: bool = false
	var count: int = mini(members.size(), CrownRecoveryPlanner.MAX_SCAN)
	for i: int in range(count):
		if _retreat_orders.size() >= limit:
			break
		var unit: Unit = members[(_retreat_cursor + i) % members.size()]
		var id: int = unit.get_instance_id()
		if _is_retreating(unit) or _retreat_locks.has(id) or _in_formation(unit):
			continue
		if not CrownRecoveryPlanner.can_consider_retreat(unit, home):
			continue
		if not ally_index_ready:
			ally_index = CrownBattlePlanner.index_units(allies)
			ally_index_ready = true
		var local_allies: Array[Unit] = CrownBattlePlanner.nearby(ally_index, unit.global_position, CrownBattlePlanner.PRESSURE_RADIUS)
		var local_foes: Array[Unit] = CrownBattlePlanner.nearby(enemy_index, unit.global_position, CrownBattlePlanner.PRESSURE_RADIUS)
		if not CrownRecoveryPlanner.should_retreat(unit, home, local_allies, local_foes):
			continue
		var point: Vector3 = CrownRecoveryPlanner.safe_post(unit, home, enemy_index, occupied)
		if not point.is_finite():
			continue
		var now: float = GameState.match_time
		_retreat_orders[id] = {"point": point, "arrived_at": -1.0, "deadline": now + CrownRecoveryPlanner.TRAVEL_LIMIT, "retry_at": now + CrownRecoveryPlanner.RETRY_SECONDS}
		_retreat_locks[id] = true
		occupied.append(point)
		unit.move_to(point)
	_retreat_cursor = (_retreat_cursor + count) % members.size() if not members.is_empty() else 0
	_manage_reinforcements(p, members, home, enemy_index)


func _manage_reinforcements(p: Player, members: Array[Unit], home: Vector3, enemy_index: Dictionary) -> void:
	if not _formation_orders.is_empty() or _crossing_in_progress or GameState.match_time < _reinforce_next_at:
		return
	var missing: int = maxi(0, _wave_peak - members.size())
	if missing < 2 and _retreat_orders.is_empty():
		return
	# Do not feed a defeated army one unit at a time, or strip troops
	# from a base currently being attacked. A new wave handles total loss.
	if not CrownRecoveryPlanner.is_safe(home, enemy_index):
		return
	var anchor: Unit = null
	var active: int = 0
	var nearest: float = INF
	for unit: Unit in members:
		if not is_instance_valid(unit) or unit.dead or _is_retreating(unit) or _in_formation(unit):
			continue
		if unit.state not in [Unit.STATE_ATTACK, Unit.STATE_ATTACK_MOVE] or unit.global_position.distance_to(home) < 20.0:
			continue
		active += 1
		var distance: float = unit.global_position.distance_squared_to(home)
		if distance < nearest and NavSystem.has_line_of_sight(unit.global_position, unit.global_position):
			nearest = distance
			anchor = unit
	if active < 2 or not is_instance_valid(anchor):
		return
	var profile: Dictionary = CrownRecoveryPlanner.profile(_difficulty_id())
	var reserve: Array[Unit] = []
	for node in p.units:
		if not is_instance_valid(node) or not node is Unit or node.team != team:
			continue
		var unit: Unit = node
		if _wave_members.has(unit.get_instance_id()) or _is_guard(unit) or _is_retreating(unit) or not CrownRecoveryPlanner.eligible_reserve(unit, home):
			continue
		if NavSystem.find_path(unit.global_position, anchor.global_position).is_empty():
			continue
		reserve.append(unit)
		if reserve.size() >= int(profile["reinforce"]):
			break
	if reserve.size() < int(profile["minimum"]):
		_reinforce_next_at = GameState.match_time + 3.0
		return
	for unit: Unit in reserve:
		_wave_members[unit.get_instance_id()] = true
		if not _wave_attackers.has(unit):
			_wave_attackers.append(unit)
		if _breach_active and not _breach_units.has(unit):
			_breach_units.append(unit)
		unit.attack_move_to(anchor.global_position)
	_wave_peak = maxi(_wave_peak, members.size() + reserve.size())
	_reinforce_next_at = GameState.match_time + CrownRecoveryPlanner.REINFORCE_INTERVAL


func _siege_repair_worker(order: Dictionary, machine: Unit) -> Unit:
	var worker: Variant = order.get("worker")
	if is_instance_valid(worker) and worker is Unit and not worker.dead and worker.state == Unit.STATE_REPAIR and worker._repair_target == machine:
		return worker
	return null


func _release_siege_repair_worker(order: Dictionary, machine: Variant) -> void:
	var worker: Variant = order.get("worker")
	if is_instance_valid(worker) and worker is Unit and not worker.dead and worker.state == Unit.STATE_REPAIR and is_instance_valid(machine) and worker._repair_target == machine:
		worker._finish_repair()
	order["worker"] = null


func _finish_siege_recovery(id: int, objective: Building, cooldown: bool = true) -> void:
	var order: Dictionary = _siege_recovery_orders.get(id, {})
	if order.is_empty():
		return
	var machine: Variant = order.get("unit")
	_release_siege_repair_worker(order, machine)
	_siege_recovery_orders.erase(id)
	if not is_instance_valid(machine) or not machine is Unit or machine.dead:
		_siege_recovery_retry.erase(id)
		return
	if cooldown:
		_siege_recovery_retry[id] = GameState.match_time + SIEGE_RECOVERY_COOLDOWN
	else:
		_siege_recovery_retry.erase(id)
	if _regroup_active:
		machine.stop()
		return
	if _siege_wave_units.has(machine) and is_instance_valid(objective) and not objective.dead and not _is_guard(machine) and not _in_formation(machine):
		_order_wave_unit(machine, objective)


func _clear_siege_recovery(objective: Building) -> void:
	for id: int in _siege_recovery_orders.keys():
		_finish_siege_recovery(id, objective, false)
	_siege_recovery_retry.clear()


func _urgent_building_repair(p: Player) -> bool:
	for node in p.buildings:
		if is_instance_valid(node) and node is Building and node.team == team and CrownEconomyPlanner.repair_priority(node) >= 2:
			return true
	return false


func _find_siege_repair_worker(p: Player, machine: Unit, enemy_index: Dictionary) -> Unit:
	# Use the same single-worker repair budget as ordinary building repair.
	# Never divert harvesters, builders or workers repairing the base.
	if _urgent_building_repair(p):
		return null
	var best: Unit = null
	var best_distance: float = INF
	var workers: Array[Unit] = CrownEconomyPlanner.workers(p)
	for worker: Unit in workers:
		if worker.state == Unit.STATE_REPAIR:
			return null
		if worker.state != Unit.STATE_IDLE or worker.get_effective_move_speed() <= 0.1 or worker.global_position.distance_to(machine.global_position) > 25.0:
			continue
		if not CrownRecoveryPlanner.is_safe(worker.global_position, enemy_index):
			continue
		var distance: float = CrownEconomyPlanner.route_length(worker.global_position, machine.global_position)
		if distance < best_distance and distance <= 35.0:
			best_distance = distance
			best = worker
	return best


func _manage_siege_recovery(enemy_keep: Building) -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or MultiplayerState.has_multiplayer_match() or not is_instance_valid(_keep) or not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_clear_siege_recovery(null)
		return
	if _siege_wave_units.is_empty() and _siege_recovery_orders.is_empty():
		_siege_recovery_retry.clear()
		return
	var objective: Building = _current_wave_objective(enemy_keep)
	var now: float = GameState.match_time
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	var foes: Array[Unit] = []
	if enemy != null:
		for node in enemy.units:
			if is_instance_valid(node) and node is Unit and not node.dead:
				foes.append(node)
	var enemy_index: Dictionary = CrownBattlePlanner.index_units(foes)
	var occupied: Array[Vector3] = []
	for order: Dictionary in _siege_recovery_orders.values():
		occupied.append(order["point"])
	for id: int in _siege_recovery_orders.keys():
		var order: Dictionary = _siege_recovery_orders[id]
		var node: Variant = order.get("unit")
		if not is_instance_valid(node) or not node is Unit or node.dead or _is_guard(node):
			_finish_siege_recovery(id, null, false)
			continue
		var machine: Unit = node
		if CrownRecoveryPlanner.health_ratio(machine) >= SIEGE_RETURN_HP:
			_finish_siege_recovery(id, objective, false)
			continue
		if now >= float(order["deadline"]):
			_finish_siege_recovery(id, objective)
			continue
		var point: Vector3 = order["point"]
		var safe: bool = NavSystem.is_ready_for_queries() and NavSystem.has_line_of_sight(point, point) and CrownRecoveryPlanner.is_safe(point, enemy_index)
		var at_post: bool = machine.global_position.distance_to(point) <= CrownRecoveryPlanner.ARRIVAL_RADIUS
		if at_post and safe:
			if machine.state != Unit.STATE_IDLE:
				machine.stop()
			if not bool(order.get("arrived", false)):
				order["arrived"] = true
				order["deadline"] = now + SIEGE_RECOVERY_WAIT
			var current_worker: Unit = _siege_repair_worker(order, machine)
			if is_instance_valid(current_worker) and (_urgent_building_repair(p) or not CrownRecoveryPlanner.is_safe(current_worker.global_position, enemy_index)):
				_release_siege_repair_worker(order, machine)
				current_worker = null
			if current_worker == null:
				order["worker"] = null
				var worker: Unit = _find_siege_repair_worker(p, machine, enemy_index)
				if is_instance_valid(worker):
					worker.start_repair(machine)
					if worker.state == Unit.STATE_REPAIR:
						order["worker"] = worker
			_siege_recovery_orders[id] = order
			continue
		_release_siege_repair_worker(order, machine)
		if now < float(order["retry_at"]):
			continue
		order["retry_at"] = now + CrownRecoveryPlanner.RETRY_SECONDS
		if not safe or machine.state != Unit.STATE_MOVE:
			var others: Array[Vector3] = occupied.duplicate()
			others.erase(point)
			var replacement: Vector3 = CrownRecoveryPlanner.safe_post(machine, _keep.global_position, enemy_index, others)
			if not replacement.is_finite():
				_finish_siege_recovery(id, objective)
				continue
			occupied.erase(point)
			occupied.append(replacement)
			order["point"] = replacement
			machine.move_to(replacement)
		_siege_recovery_orders[id] = order
	var live_ids: Dictionary = {}
	for machine: Unit in _siege_wave_units:
		if not is_instance_valid(machine) or machine.dead or machine.team != team or not machine.is_siege():
			continue
		var id: int = machine.get_instance_id()
		live_ids[id] = true
		if _siege_recovery_orders.size() >= SIEGE_RECOVERY_MAX or _is_retreating(machine) or _is_guard(machine) or _in_formation(machine) or machine.get_effective_move_speed() <= 0.1:
			continue
		if now < float(_siege_recovery_retry.get(id, 0.0)):
			continue
		var health: float = CrownRecoveryPlanner.health_ratio(machine)
		if health > SIEGE_RETREAT_HP:
			continue
		if health > SIEGE_CRITICAL_HP and CrownRecoveryPlanner.is_safe(machine.global_position, enemy_index):
			continue
		var point: Vector3 = CrownRecoveryPlanner.safe_post(machine, _keep.global_position, enemy_index, occupied)
		if not point.is_finite():
			_siege_recovery_retry[id] = now + SIEGE_RECOVERY_COOLDOWN
			continue
		occupied.append(point)
		_siege_recovery_orders[id] = {"unit": machine, "point": point, "deadline": now + CrownRecoveryPlanner.TRAVEL_LIMIT, "retry_at": now + CrownRecoveryPlanner.RETRY_SECONDS, "arrived": false, "worker": null}
		machine.move_to(point)
	for id: int in _siege_recovery_retry.keys():
		if not live_ids.has(id) or now >= float(_siege_recovery_retry[id]):
			_siege_recovery_retry.erase(id)


func _escort_eligible(unit: Unit) -> bool:
	return is_instance_valid(unit) and unit.team == team and CrownBattlePlanner.eligible(unit) and unit.get_archetype() == FactionDB.ARCH_MELEE and _wave_members.has(unit.get_instance_id()) and not _is_guard(unit) and not _is_retreating(unit) and not _in_formation(unit)


func _escort_machine_available(machine: Unit) -> bool:
	return is_instance_valid(machine) and not machine.dead and machine.team == team and machine.is_siege() and not _is_guard(machine) and not _is_retreating(machine) and not _in_formation(machine)


func _release_siege_escort(entry: Dictionary, objective: Building) -> void:
	var node: Variant = entry.get("escort")
	if not is_instance_valid(node) or not node is Unit or not _escort_eligible(node):
		return
	if node.state == Unit.STATE_ATTACK and is_instance_valid(node.target) and node.target is Unit and not node.target.dead:
		return
	if is_instance_valid(objective) and not objective.dead:
		_order_wave_unit(node, objective)


func _manage_siege_escorts(enemy_keep: Building) -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or MultiplayerState.has_multiplayer_match() or not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_siege_escorts.clear()
		return
	var objective: Building = _current_wave_objective(enemy_keep)
	var available: Array[Unit] = []
	for node in p.units:
		if is_instance_valid(node) and node is Unit and _escort_eligible(node):
			available.append(node)
	# Reserve at least half of the available infantry for the main assault.
	var budget: int = mini(CrownSiegePlanner.MAX_ESCORTS, floori(float(available.size()) / 2.0))
	var machines: Array[Unit] = []
	for node in _siege_wave_units:
		if is_instance_valid(node) and _escort_machine_available(node):
			machines.append(node)
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	var foes: Array[Unit] = []
	if budget > 0 and not machines.is_empty() and enemy != null:
		for node in enemy.units:
			if is_instance_valid(node) and node is Unit and not node.dead:
				foes.append(node)
	var enemy_index: Dictionary = CrownBattlePlanner.index_units(foes)
	var next_orders: Dictionary = {}
	var occupied: Array[Vector3] = []
	# One escort per machine before considering a second. Keep assignments
	# stable where possible and never recruit troops already fighting units.
	for slot: int in range(2):
		for machine: Unit in machines:
			if next_orders.size() >= budget:
				break
			var threats: Array[Unit] = CrownBattlePlanner.nearby(enemy_index, machine.global_position, CrownSiegePlanner.ESCORT_THREAT_RADIUS)
			if slot == 1 and threats.is_empty():
				continue
			var best: Unit = null
			var best_score: float = INF
			for unit: Unit in available:
				var id: int = unit.get_instance_id()
				if next_orders.has(id):
					continue
				var distance: float = unit.global_position.distance_to(machine.global_position)
				if distance > CrownSiegePlanner.ESCORT_RADIUS:
					continue
				var previous: Dictionary = _siege_escorts.get(id, {})
				var retained: bool = previous.get("machine") == machine
				if unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target) and unit.target is Unit and not unit.target.dead:
					if not retained or not threats.has(unit.target):
						continue
				var score: float = distance - (100.0 if retained else 0.0)
				if score < best_score:
					best_score = score
					best = unit
			if not is_instance_valid(best):
				continue
			var side: float = -1.0 if slot == 0 else 1.0
			var target: Unit = CrownSiegePlanner.escort_threat(best, machine, threats)
			if is_instance_valid(target):
				if best.state != Unit.STATE_ATTACK or best.target != target:
					best.attack_target(target)
			else:
				var post: Vector3 = CrownSiegePlanner.escort_post(best, machine, objective.global_position, side, occupied)
				if not post.is_finite():
					post = CrownSiegePlanner.escort_post(best, machine, objective.global_position, -side, occupied)
				if not post.is_finite():
					continue
				occupied.append(post)
				if best.global_position.distance_to(post) <= 1.8:
					if best.state != Unit.STATE_IDLE:
						best.stop()
				elif best.state != Unit.STATE_ATTACK_MOVE or best.move_target.distance_to(post) > 2.0:
					best.attack_move_to(post)
			next_orders[best.get_instance_id()] = {"escort": best, "machine": machine, "side": side}
	# Machine destroyed, unavailable, out of range or no reachable flank:
	# return released troops to normal combat without canceling live fights.
	for id: int in _siege_escorts.keys():
		if not next_orders.has(id):
			_release_siege_escort(_siege_escorts[id], objective)
	_siege_escorts = next_orders


func _manage_wave_combat(enemy_keep: Building) -> void:
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI or not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_wave_members.clear()
		_battle_cursor = 0
		return
	if _wave_members.is_empty():
		return
	var objective: Building = _current_wave_objective(enemy_keep)
	var interior: bool = _interior_enabled and objective != enemy_keep
	var allies: Array[Unit] = []
	var candidates: Array[Unit] = []
	var live_members: Dictionary = {}
	for node in p.units:
		if not is_instance_valid(node) or not node is Unit or node.dead or node.team != team:
			continue
		var unit: Unit = node
		allies.append(unit)
		var id: int = unit.get_instance_id()
		if not _wave_members.has(id) or not CrownBattlePlanner.eligible(unit) or _is_guard(unit):
			continue
		live_members[id] = true
		if _siege_escorts.has(id) or _in_formation(unit) or _is_retreating(unit) or unit.state not in [Unit.STATE_IDLE, Unit.STATE_ATTACK, Unit.STATE_ATTACK_MOVE]:
			continue
		candidates.append(unit)
	_wave_members = live_members
	if candidates.is_empty():
		_battle_cursor = 0
		return
	var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
	var enemies: Array[Unit] = []
	if enemy != null:
		for node in enemy.units:
			if is_instance_valid(node) and node is Unit and not node.dead and node.team == enemy.team:
				enemies.append(node)
	# Round-robin budget ensures that larger waves are not all replanned
	# on one frame, and the same early units cannot monopolize decisions.
	var batch: Array[Unit] = []
	var count: int = mini(candidates.size(), CrownBattlePlanner.MAX_PER_TICK)
	for i: int in range(count):
		batch.append(candidates[(_battle_cursor + i) % candidates.size()])
	_battle_cursor = (_battle_cursor + count) % candidates.size()
	for order: Dictionary in CrownBattlePlanner.allocate(batch, allies, enemies):
		var unit: Unit = order["unit"]
		var target: Variant = order["target"]
		if is_instance_valid(target):
			if unit.state != Unit.STATE_ATTACK or unit.target != target:
				unit.attack_target(target)
			continue
		# Preserve a valid nearby pursuit and existing structural attacks.
		# If combat ended (or an opponent fled too far), resume the wave
		# instead of leaving the soldier idle indefinitely.
		if unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target):
			if unit.target is Building and not unit.target.dead and (not interior or unit.target == objective):
				continue
			if CrownBattlePlanner.valid_enemy(unit, unit.target) and unit.global_position.distance_to(unit.target.global_position) <= CrownBattlePlanner.MAX_CHASE:
				continue
		if interior and unit.can_attack_target(objective):
			if unit.state != Unit.STATE_ATTACK or unit.target != objective:
				unit.attack_target(objective)
			continue
		if unit.state == Unit.STATE_IDLE or unit.state == Unit.STATE_ATTACK:
			var fp: Vector2 = objective.get_footprint()
			var reach: float = float(unit.data.get("attack_range", 1.0)) + maxf(fp.x, fp.y) * 0.5
			if unit.global_position.distance_to(objective.global_position) <= reach:
				unit.attack_target(objective)
			else:
				_order_wave_unit(unit, objective)


func _in_formation(unit: Unit) -> bool:
	for entry: Dictionary in _crossing_assembled:
		if is_instance_valid(entry.get("unit")) and entry["unit"] == unit:
			return true
	for entry: Dictionary in _crossing_pending:
		if is_instance_valid(entry.get("unit")) and entry["unit"] == unit:
			return true
	for entry: Dictionary in _formation_orders:
		var node: Variant = entry.get("unit")
		if is_instance_valid(node) and node == unit:
			return true
	return false


func _clear_formation() -> void:
	for entry: Dictionary in _formation_orders:
		var node: Variant = entry.get("unit")
		if is_instance_valid(node) and node is Unit:
			node.set_formation_march_limit(0.0)
	_formation_orders.clear()
	_formation_phase = 0
	_formation_objective = null
	_formation_deadline = 0.0


func _start_formation_phase(phase: int) -> void:
	_formation_phase = phase
	var key: String = "rally" if phase == CrownFormationPlanner.PHASE_RALLY else "approach"
	var speed: float = CrownFormationPlanner.march_speed(_formation_orders)
	_formation_deadline = GameState.match_time + CrownFormationPlanner.phase_timeout(_formation_orders, key, speed)
	for entry: Dictionary in _formation_orders:
		var node: Variant = entry.get("unit")
		if not is_instance_valid(node) or not node is Unit or node.dead:
			continue
		var unit: Unit = node
		var destination: Vector3 = entry[key]
		if unit.is_siege():
			unit.move_to(destination)
		else:
			unit.attack_move_to(destination)
		# Rally at each unit's own pace, then advance together at the
		# slowest mobile member's speed, preserving all native stat buffs.
		unit.set_formation_march_limit(speed if phase == CrownFormationPlanner.PHASE_APPROACH else 0.0)


func _release_formation(objective: Building) -> void:
	var former: Array[Dictionary] = _formation_orders.duplicate()
	if _crossing_in_progress:
		var completed: bool = not former.is_empty() and _crossing_passable() and GameState.match_time < _crossing_deadline and is_instance_valid(_crossing_objective) and not _crossing_objective.dead and not _assembled_under_attack()
		for entry: Dictionary in former:
			var node: Variant = entry.get("unit")
			if is_instance_valid(node) and node is Unit and not node.dead:
				if node.global_position.distance_to(entry["approach"]) > CrownFormationPlanner.ARRIVAL_RADIUS or (node.state == Unit.STATE_ATTACK and is_instance_valid(node.target)):
					completed = false
		if completed and _crossing_reform:
			if not _crossing_deploying:
				if _begin_interior_deployment():
					return
				# Interior has become obstructed. Do not hold units indefinitely.
				_clear_crossing(objective)
			else:
				for entry: Dictionary in former:
					var node: Variant = entry.get("unit")
					if is_instance_valid(node) and node is Unit and not node.dead and not _is_guard(node) and not _is_retreating(node):
						node.stop()
						_crossing_assembled.append(entry)
				_clear_formation()
				_crossing_deploying = false
				if _crossing_pending.is_empty():
					_clear_crossing(objective)
				else:
					_crossing_next_at = GameState.match_time + CROSSING_INTERVAL
				return
		elif completed and not _crossing_pending.is_empty():
			_crossing_next_at = GameState.match_time + CROSSING_INTERVAL
		else:
			_clear_crossing(objective)
	_clear_formation()
	if not is_instance_valid(objective) or objective.dead:
		return
	for entry: Dictionary in former:
		var node: Variant = entry.get("unit")
		if not is_instance_valid(node) or not node is Unit or node.dead:
			continue
		var unit: Unit = node
		if _is_guard(unit):
			continue
		# Don't cancel a soldier's current fight just to reissue the
		# strategic order. Siege retains its dedicated structural target.
		if not unit.is_siege() and unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target):
			continue
		_order_wave_unit(unit, objective)


func _tick_formation(enemy_keep: Building) -> void:
	if _formation_orders.is_empty():
		return
	var p := GameState.get_player(team) as Player
	if p == null or p.kind != GameState.AI:
		_clear_formation()
		_clear_crossing(null)
		return
	if not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_clear_formation()
		_clear_crossing(null)
		return
	if not is_instance_valid(_formation_objective) or _formation_objective.dead:
		_release_formation(enemy_keep)
		return
	var active: Array[Dictionary] = []
	for entry: Dictionary in _formation_orders:
		var node: Variant = entry.get("unit")
		if is_instance_valid(node) and node is Unit and not node.dead and not _is_guard(node):
			active.append(entry)
		elif is_instance_valid(node) and node is Unit:
			node.set_formation_march_limit(0.0)
	_formation_orders = active
	if active.is_empty() or (active.size() < 2 and not _crossing_in_progress) or (_crossing_in_progress and (not _crossing_passable() or GameState.match_time >= _crossing_deadline or _assembled_under_attack())):
		_release_formation(_formation_objective)
		return
	var key: String = "rally" if _formation_phase == CrownFormationPlanner.PHASE_RALLY else "approach"
	var arrived: int = 0
	var speed: float = CrownFormationPlanner.march_speed(active)
	for entry: Dictionary in active:
		var unit: Unit = entry["unit"]
		var destination: Vector3 = entry[key]
		if unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target):
			_release_formation(_formation_objective)
			return
		if not NavSystem.is_ready_for_queries() or not NavSystem.has_line_of_sight(destination, destination):
			_release_formation(_formation_objective)
			return
		if unit.global_position.distance_to(destination) <= CrownFormationPlanner.ARRIVAL_RADIUS:
			arrived += 1
		elif unit.state == Unit.STATE_IDLE:
			# A failed/consumed path is never a reason to walk through a wall.
			if NavSystem.find_path(unit.global_position, destination).is_empty():
				_release_formation(_formation_objective)
				return
			if unit.is_siege():
				unit.move_to(destination)
			else:
				unit.attack_move_to(destination)
		unit.set_formation_march_limit(speed if _formation_phase == CrownFormationPlanner.PHASE_APPROACH else 0.0)
	if GameState.match_time >= _formation_deadline:
		_release_formation(_formation_objective)
	elif arrived == active.size():
		if _formation_phase == CrownFormationPlanner.PHASE_RALLY:
			# A portcullis may have closed since the plan was built.
			for entry: Dictionary in active:
				var unit: Unit = entry["unit"]
				var point: Vector3 = entry["approach"]
				if not NavSystem.has_line_of_sight(point, point) or NavSystem.find_path(unit.global_position, point).is_empty():
					_release_formation(_formation_objective)
					return
			_start_formation_phase(CrownFormationPlanner.PHASE_APPROACH)
		else:
			_release_formation(_formation_objective)


func _order_wave_unit(unit: Unit, objective: Building) -> void:
	if _regroup_active or _is_retreating(unit):
		return
	if unit.is_siege():
		unit.attack_target(objective)
	elif _interior_enabled and is_instance_valid(_interior_target) and objective == _interior_target and unit.can_attack_target(objective):
		unit.attack_target(objective)
	else:
		# Escorts retain attack-move, so they can fight troops near the
		# breach rather than ignoring them to hit a stone wall.
		unit.attack_move_to(objective.global_position)


func _refresh_breach_orders(enemy_keep: Building, defenses: Array[Building]) -> void:
	if not _breach_active:
		return
	if not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_clear_formation()
		_clear_crossing(null)
		_breach_site.clear()
		_assault_entry.clear()
		_adaptive_assault = false
		_reset_interior_assault()
		_breach_active = false
		_breach_units.clear()
		return
	if is_instance_valid(_active_breach) and CrownSiegePlanner.is_blocking_barrier(_active_breach):
		_breach_site = _capture_breach_site(_active_breach)
		return
	_clear_formation()
	var previous: Building = _active_breach if is_instance_valid(_active_breach) else null
	var next: Building = null
	if is_instance_valid(_keep):
		var origin: Vector3 = _keep.global_position
		# Continue toward the keep from the actual opening instead of
		# reselecting the original frontal barrier behind the troops.
		if _adaptive_assault and not _breach_site.is_empty():
			origin = _breach_site["centre"]
		next = CrownSiegePlanner.choose_breach(origin, enemy_keep.global_position, defenses)
	var objective: Building = next if next != null else enemy_keep
	var player := GameState.get_player(team) as Player
	var site: Dictionary = _capture_breach_site(previous) if is_instance_valid(previous) else _breach_site
	var local_ai: bool = player != null and player.kind == GameState.AI and not MultiplayerState.has_multiplayer_match()
	if next == null and local_ai and not site.is_empty():
		_interior_enabled = true
		_interior_breach = site["centre"]
		var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
		_interior_target = CrownSiegePlanner.choose_interior_tower(enemy, enemy_keep, _interior_breach)
		if is_instance_valid(_interior_target):
			objective = _interior_target
	else:
		_reset_interior_assault()
	_clear_crossing(objective)
	if local_ai:
		_queue_breach_crossing(site, previous, enemy_keep, objective)
	for node in _breach_units:
		if not is_instance_valid(node) or not node is Unit:
			continue
		var unit: Unit = node
		if unit.dead or _is_guard(unit) or _is_retreating(unit) or _in_formation(unit):
			continue
		# Let escorts finish an ongoing fight with another troop.
		if not unit.is_siege() and unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target) and unit.target != previous:
			continue
		_order_wave_unit(unit, objective)
	_active_breach = next
	_breach_site = _capture_breach_site(next)
	_breach_active = next != null
	if not _breach_active:
		_breach_units.clear()


func _reset_interior_assault() -> void:
	_interior_enabled = false
	_interior_target = null
	_interior_breach = Vector3.ZERO


func _refresh_interior_orders(enemy_keep: Building) -> void:
	if not _interior_enabled:
		return
	var player := GameState.get_player(team) as Player
	if player == null or player.kind != GameState.AI or MultiplayerState.has_multiplayer_match() or not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_reset_interior_assault()
		return
	if _breach_active and is_instance_valid(_active_breach) and CrownSiegePlanner.is_blocking_barrier(_active_breach):
		_reset_interior_assault()
		return
	if not is_instance_valid(_interior_target) or not CrownSiegePlanner.valid_interior_tower(_interior_target, enemy_keep, _interior_breach):
		var enemy := GameState.get_player(GameState.enemy_team_of(team)) as Player
		_interior_target = CrownSiegePlanner.choose_interior_tower(enemy, enemy_keep, _interior_breach)
	var objective: Building = _current_wave_objective(enemy_keep)
	# A tower can fall while troops are still crossing. Keep their reserved
	# waypoints and only change the strategic destination on completion.
	if _crossing_in_progress:
		_crossing_objective = objective
		if not _formation_orders.is_empty():
			_formation_objective = objective
	# Siege machines are deliberately absent from the infantry combat planner.
	# Retarget them separately without commandeering guards or withdrawing units.
	var live: Array[Unit] = []
	for unit: Unit in _siege_wave_units:
		if not is_instance_valid(unit) or unit.dead:
			continue
		live.append(unit)
		if _is_guard(unit) or _is_retreating(unit) or _in_formation(unit) or not unit.can_attack_target(objective):
			continue
		if unit.state != Unit.STATE_ATTACK or unit.target != objective:
			unit.attack_target(objective)
	_siege_wave_units = live


func _capture_breach_site(barrier: Building) -> Dictionary:
	if not is_instance_valid(barrier):
		return {}
	var footprint: Vector2 = barrier.get_footprint()
	return {"centre": barrier.global_position, "radius": maxf(footprint.x, footprint.y) * 0.5}


func _plan_breach_crossing(previous: Building, enemy_keep: Building) -> Array[Dictionary]:
	return _plan_crossing_site(_capture_breach_site(previous), previous, enemy_keep)


func _plan_crossing_site(site: Dictionary, previous: Building, enemy_keep: Building) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if site.is_empty() or not NavSystem.is_ready_for_queries() or not is_instance_valid(_keep):
		return result
	var centre: Vector3 = site["centre"]
	var forward: Vector3 = enemy_keep.global_position - centre
	forward.y = 0.0
	if forward.length_squared() < 1.0:
		return result
	forward = forward.normalized()
	var radius: float = site["radius"]
	var entrance: Vector3 = CrownFormationPlanner.point_at(centre, forward, Vector2(0, -radius - 2.0))
	var exit_point: Vector3 = CrownFormationPlanner.point_at(centre, forward, Vector2(0, radius + 2.0))
	if not NavSystem.has_line_of_sight(entrance, exit_point):
		return result
	var groups: Dictionary = {&"front": [], &"ranged": [], &"flank": []}
	for node in _breach_units:
		if not is_instance_valid(node) or not node is Unit:
			continue
		var unit: Unit = node
		if unit.dead or unit.is_siege() or unit.can_build() or not unit.can_attack() or _is_guard(unit) or _is_retreating(unit):
			continue
		if unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target) and unit.target != previous:
			continue
		if unit.global_position.distance_to(centre) > 32.0 or (unit.global_position - centre).dot(forward) > radius:
			continue
		groups[CrownFormationPlanner.role(unit)].append(unit)
	if groups[&"front"].is_empty():
		return result
	# Infantry gets the deepest slots, ranged and cavalry follow.
	# Plan successive bounded groups; only one group moves at a time.
	var candidates: Array[Unit] = []
	for kind: StringName in [&"front", &"ranged", &"flank"]:
		for unit: Unit in groups[kind]:
			if candidates.size() < CrownFormationPlanner.MAX_MEMBERS:
				candidates.append(unit)
	for i: int in range(candidates.size()):
		var unit: Unit = candidates[i]
		var batch_start: int = i - i % CROSSING_BATCH_SIZE
		var batch_size: int = mini(CROSSING_BATCH_SIZE, candidates.size() - batch_start)
		var depth: float = radius + 3.0 + float(batch_size - 1 - i % CROSSING_BATCH_SIZE) * 2.4
		var point: Vector3 = CrownFormationPlanner.point_at(centre, forward, Vector2(0, depth))
		if not NavSystem.area_inside_grid(point, Vector2(2, 2)) or not NavSystem.has_line_of_sight(exit_point, point) or NavSystem.find_path(unit.global_position, point).is_empty():
			result.clear()
			return result
		for j: int in range(batch_start, result.size()):
			var other: Vector3 = result[j]["approach"]
			if point.distance_squared_to(other) < 2.25:
				result.clear()
				return result
		result.append({"unit": unit, "role": CrownFormationPlanner.role(unit), "approach": point})
	if result.size() < 2:
		result.clear()
	return result


func _crossing_passable() -> bool:
	return NavSystem.is_ready_for_queries() and NavSystem.has_line_of_sight(_crossing_entrance, _crossing_exit)


func _clear_crossing(objective: Building) -> void:
	var waiting: Array[Dictionary] = _crossing_pending.duplicate()
	waiting.append_array(_crossing_assembled)
	_crossing_pending.clear()
	_crossing_assembled.clear()
	_crossing_reform = false
	_crossing_deploying = false
	_crossing_deadline = 0.0
	_crossing_in_progress = false
	_crossing_objective = null
	_crossing_next_at = 0.0
	if not is_instance_valid(objective) or objective.dead:
		return
	for entry: Dictionary in waiting:
		var node: Variant = entry.get("unit")
		if not is_instance_valid(node) or not node is Unit or node.dead or _is_guard(node) or _is_retreating(node):
			continue
		if node.state == Unit.STATE_ATTACK and is_instance_valid(node.target):
			continue
		_order_wave_unit(node, objective)


func _queue_breach_crossing(site: Dictionary, previous: Building, enemy_keep: Building, objective: Building) -> void:
	var planned: Array[Dictionary] = _plan_crossing_site(site, previous, enemy_keep)
	if planned.is_empty():
		return
	var centre: Vector3 = site["centre"]
	var forward: Vector3 = enemy_keep.global_position - centre
	forward.y = 0.0
	forward = forward.normalized()
	var radius: float = site["radius"]
	_crossing_entrance = CrownFormationPlanner.point_at(centre, forward, Vector2(0, -radius - 2.0))
	_crossing_exit = CrownFormationPlanner.point_at(centre, forward, Vector2(0, radius + 2.0))
	_crossing_reform = _assign_interior_positions(planned, forward)
	_crossing_pending = planned
	_crossing_in_progress = true
	_crossing_deadline = GameState.match_time + CROSSING_TOTAL_LIMIT
	_crossing_objective = objective
	_crossing_next_at = GameState.match_time
	# Hold waiting soldiers so the ordinary attack wave cannot rush the gap.
	for entry: Dictionary in _crossing_pending:
		var unit: Unit = entry["unit"]
		unit.stop()
	_tick_crossing(enemy_keep)


func _tick_crossing(enemy_keep: Building) -> void:
	if not _crossing_in_progress or not _formation_orders.is_empty():
		return
	var player := GameState.get_player(team) as Player
	if player == null or player.kind != GameState.AI or not is_instance_valid(enemy_keep) or enemy_keep.dead:
		_clear_crossing(null)
		return
	if not is_instance_valid(_crossing_objective) or _crossing_objective.dead:
		_clear_crossing(enemy_keep)
		return
	if not _crossing_passable() or GameState.match_time >= _crossing_deadline:
		_clear_crossing(_crossing_objective)
		return
	# If the assembled line comes under attack, abandon staging and fight.
	if _assembled_under_attack():
		_clear_crossing(_crossing_objective)
		return
	if GameState.match_time < _crossing_next_at:
		return
	if _crossing_pending.is_empty():
		_clear_crossing(_crossing_objective)
		return
	var batch: Array[Dictionary] = []
	var count: int = mini(CROSSING_BATCH_SIZE, _crossing_pending.size())
	# Keep original batch boundaries even when a casualty removes a member.
	for i: int in range(count):
		var entry: Dictionary = _crossing_pending[i]
		var node: Variant = entry.get("unit")
		if not is_instance_valid(node) or not node is Unit or node.dead or _is_guard(node) or _is_retreating(node):
			continue
		var unit: Unit = node
		if unit.state == Unit.STATE_ATTACK and is_instance_valid(unit.target):
			continue
		var point: Vector3 = entry["approach"]
		if not NavSystem.has_line_of_sight(_crossing_exit, point) or NavSystem.find_path(unit.global_position, point).is_empty():
			_clear_crossing(_crossing_objective)
			return
		batch.append(entry)
	for i: int in range(count):
		_crossing_pending.pop_front()
	if batch.is_empty():
		_crossing_next_at = GameState.match_time + CROSSING_INTERVAL
		return
	_crossing_deploying = false
	_formation_orders = batch
	_formation_objective = _crossing_objective
	_start_formation_phase(CrownFormationPlanner.PHASE_APPROACH)


func _assembled_under_attack() -> bool:
	for entry: Dictionary in _crossing_assembled:
		var node: Variant = entry.get("unit")
		if is_instance_valid(node) and node is Unit and not node.dead and node.state == Unit.STATE_ATTACK and is_instance_valid(node.target):
			return true
	return false


func _assign_interior_positions(planned: Array[Dictionary], forward: Vector3) -> bool:
	# Keep the gate centre empty. Each role occupies its own line and every
	# participant receives a unique destination across all crossing batches.
	var counts: Dictionary = {&"front": 0, &"ranged": 0, &"flank": 0}
	for entry: Dictionary in planned:
		var kind: StringName = entry["role"]
		if not counts.has(kind):
			return false
		counts[kind] += 1
	var indices: Dictionary = {&"front": 0, &"ranged": 0, &"flank": 0}
	var occupied: Array[Vector3] = []
	var wing_edge: float = INTERIOR_WING_OFFSET + INTERIOR_SPACING * float(maxi(0, ceili(float(maxi(counts[&"front"], counts[&"ranged"])) / 2.0) - 1))
	for entry: Dictionary in planned:
		var kind: StringName = entry["role"]
		var index: int = indices[kind]
		indices[kind] = index + 1
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var width: float = INTERIOR_WING_OFFSET + float(floori(float(index) / 2.0)) * INTERIOR_SPACING
		var depth: float = 9.0 if kind == &"front" else 4.0
		if kind == &"flank":
			width = wing_edge + INTERIOR_SPACING + float(floori(float(index) / 2.0)) * INTERIOR_SPACING
			depth = 7.0
		var point: Vector3 = CrownFormationPlanner.point_at(_crossing_exit, forward, Vector2(side * width, depth))
		var approach: Vector3 = entry["approach"]
		if not NavSystem.area_inside_grid(point, Vector2(2, 2)) or not NavSystem.has_line_of_sight(approach, point) or NavSystem.find_path(approach, point).is_empty():
			return false
		for other: Vector3 in occupied:
			if point.distance_squared_to(other) < 9.0:
				return false
		occupied.append(point)
	for i: int in range(planned.size()):
		planned[i]["interior"] = occupied[i]
	return true


func _begin_interior_deployment() -> bool:
	# Validate every destination again before moving any unit.
	for entry: Dictionary in _formation_orders:
		var unit: Unit = entry["unit"]
		if not entry.has("interior"):
			return false
		var point: Vector3 = entry["interior"]
		if not NavSystem.has_line_of_sight(unit.global_position, point) or NavSystem.find_path(unit.global_position, point).is_empty():
			return false
	for entry: Dictionary in _formation_orders:
		entry["approach"] = entry["interior"]
	_crossing_deploying = true
	_start_formation_phase(CrownFormationPlanner.PHASE_APPROACH)
	return true


func _difficulty_id() -> StringName:
	return difficulty_id_from_label(difficulty_level)


func _gold_handicap_amount() -> int:
	var profile_amount: int = gold_handicap_per_second_for_difficulty(_difficulty_id())
	return max(0, int(round(float(profile_amount) * max(0.0, difficulty))))


func _difficulty_headroom(cost: int, kind: StringName) -> int:
	return int(round(float(cost) * _difficulty_headroom_multiplier(kind)))


func _difficulty_headroom_multiplier(kind: StringName) -> float:
	var profile: Dictionary = difficulty_profile(_difficulty_id())
	var normal_profile: Dictionary = DIFFICULTY_PROFILES[DIFFICULTY_NORMAL]
	var key: String = "%s_headroom_mult" % String(kind)
	return float(profile.get(key, normal_profile.get(key, 1.25)))
