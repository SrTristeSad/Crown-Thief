extends Node
## AIController
##
## A scripted opponent. Each tick it tries the next step of a build order;
## once core production is up it cycles training and sends periodic waves.
## No fancy planning — just enough to give the human something to fight.

@export var team: int = 2
@export var difficulty: float = 1.0  # multiplies gold-tickrate handicap
@export_enum("Easy", "Normal", "Hard") var difficulty_level: String = "Normal"
@export var keep_path: NodePath

var _keep: Building = null
var _think_timer: float = 0.0
var _wave_timer: float = 0.0
var _income_handicap_timer: float = 0.0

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
		return

	# 1) Make sure we have at least one builder in the pipeline.
	_train_builder_if_low()

	# 2) Try to advance build order (one building per think tick).
	var built := _try_next_build_step()

	# 3) Train units from existing producers.
	_train_from_producers()

	# 4) Train hero from keep if we can afford and haven't yet.
	if not built:
		_train_hero_if_possible()

	# 5) Send any spare idle builder to repair the most damaged friendly building.
	_dispatch_repairs()

	# 6) Put idle builders on finished economy buildings.
	_dispatch_harvesters()

	# 7) Once core production exists, unlock the faction signature producer.
	_upgrade_signature_producer()

	# 8) Spend spare gold on faction research at finished producers.
	_research_faction_techs()

	# 9) Spend spare gold upgrading the lowest-tier finished tower.
	_upgrade_towers()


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
	if not GameState.can_afford(team, headroom):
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
	if not GameState.can_afford(team, headroom):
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
			if not GameState.can_afford(team, headroom):
				continue
			b.start_research_tech(tech_id)
			return


func _dispatch_repairs() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	# Collect damaged, finished buildings (skip keeps under construction).
	var damaged: Array = []
	for b in p.buildings:
		if not is_instance_valid(b) or b.dead or b.under_construction:
			continue
		if b.hp >= b.max_hp:
			continue
		damaged.append(b)
	if damaged.is_empty():
		return
	# Dispatch each idle builder to the closest damaged building. One pass —
	# next tick reassigns if a target finishes or dies.
	for u in p.units:
		if not is_instance_valid(u) or not (u is Unit):
			continue
		var unit_node: Unit = u
		if not (unit_node.has_method("can_build") and unit_node.can_build()):
			continue
		if unit_node.state == Unit.STATE_BUILD or unit_node.state == Unit.STATE_REPAIR or unit_node.state == Unit.STATE_DEAD:
			continue
		var best: Node = null
		var best_d := INF
		for b in damaged:
			if not is_instance_valid(b):
				continue
			var d: float = b.global_position.distance_to(unit_node.global_position)
			if d < best_d:
				best_d = d
				best = b
		if best != null and unit_node.has_method("start_repair"):
			unit_node.start_repair(best)


func _dispatch_harvesters() -> void:
	var p = GameState.get_player(team)
	if p == null:
		return
	var sources: Array = []
	for b in p.buildings:
		if not is_instance_valid(b):
			continue
		if b.has_method("is_harvest_source") and b.is_harvest_source():
			sources.append(b)
	if sources.is_empty():
		return
	for u in p.units:
		if not is_instance_valid(u) or not (u is Unit):
			continue
		var unit_node: Unit = u
		if not (unit_node.has_method("can_build") and unit_node.can_build()):
			continue
		if unit_node.state != Unit.STATE_IDLE:
			continue
		var source: Node = _best_harvest_source_for(unit_node, sources)
		if source != null and unit_node.has_method("start_harvest"):
			unit_node.start_harvest(source)


func _best_harvest_source_for(unit_node: Unit, sources: Array) -> Node:
	var best: Node = null
	var best_load: int = 999
	var best_d: float = INF
	for source in sources:
		if not is_instance_valid(source):
			continue
		var source_node := source as Node3D
		if source_node == null:
			continue
		if not source.has_method("can_accept_harvester") or not source.can_accept_harvester(unit_node):
			continue
		var load: int = int(source.call("active_harvester_count")) if source.has_method("active_harvester_count") else 0
		var d: float = source_node.global_position.distance_to(unit_node.global_position)
		if load < best_load or (load == best_load and d < best_d):
			best_load = load
			best_d = d
			best = source
	return best


func _train_builder_if_low() -> void:
	if _keep == null or _keep.under_construction:
		return
	var p = GameState.get_player(team)
	if p == null:
		return
	var builder_id: StringName = _builder_unit_id(p.faction_id)
	if builder_id == &"":
		return
	var builder_count: int = 0
	for u in p.units:
		if not is_instance_valid(u) or not (u is Unit):
			continue
		if u.has_method("can_build") and u.can_build():
			builder_count += 1
	# Count builders already queued in the keep.
	for queued_id in _keep.queue:
		if FactionDB.normalize_unit_id(queued_id) == builder_id:
			builder_count += 1
	if builder_count >= 2:
		return
	if _keep.queue.size() >= 3:
		return
	var builder_data := FactionDB.unit(builder_id)
	if builder_data.is_empty():
		return
	if not GameState.can_afford(team, FactionDB.unit_train_cost(builder_id)):
		return
	_keep.enqueue_unit(builder_id)


func _builder_unit_id(faction_id: StringName) -> StringName:
	var keep_units: Array[StringName] = FactionDB.producer_units(faction_id, &"keep")
	for uid: StringName in keep_units:
		var udata: Dictionary = FactionDB.unit(uid)
		if not udata.is_empty() and bool(udata.get("can_build", false)):
			return uid
	return &""


func _try_next_build_step() -> bool:
	var p = GameState.get_player(team)
	if p == null:
		return false
	for step in build_order_for_faction(p.faction_id):
		var bid: StringName = step[0]
		var target: int = step[1]
		var have: int = p.count_buildings_of(bid)
		if have >= target:
			continue
		var bdata := FactionDB.building(bid)
		if bdata.is_empty():
			continue
		if not GameState.can_afford(team, int(bdata.cost)):
			return false  # waiting on gold; don't skip ahead
		var builder: Unit = _find_idle_builder()
		if builder == null:
			return false  # no idle builder; wait for one to free up or be trained
		_place_ai_building(bid, builder)
		return true
	return false


func _place_ai_building(bid: StringName, builder: Unit) -> void:
	if _keep == null or builder == null:
		return
	var bdata := FactionDB.building(bid)
	if bdata.is_empty():
		return
	if not GameState.spend(team, int(bdata.cost)):
		return
	var pos := _find_free_spot(bdata.footprint)
	builder.start_build(bid, pos)


func _find_idle_builder() -> Unit:
	var p = GameState.get_player(team)
	if p == null:
		return null
	for u in p.units:
		if not is_instance_valid(u) or not (u is Unit):
			continue
		var unit_node: Unit = u
		if not (unit_node.has_method("can_build") and unit_node.can_build()):
			continue
		if unit_node.state == Unit.STATE_BUILD or unit_node.state == Unit.STATE_DEAD:
			continue
		return unit_node
	return null


func _find_free_spot(footprint: Vector2) -> Vector3:
	var origin := _keep.global_position
	var fp: Vector2 = footprint
	var half := Vector2(fp.x * 0.5, fp.y * 0.5)
	# Spiral outward from the keep.
	for r in range(8, 32, 4):
		for a in range(0, 360, 25):
			var rad := deg_to_rad(float(a))
			var pos := origin + Vector3(cos(rad) * float(r), 0, sin(rad) * float(r))
			if _spot_clear(pos, half):
				return pos
	# Fallback: just offset a bit.
	return origin + Vector3(10, 0, 10)


func _spot_clear(pos: Vector3, half: Vector2) -> bool:
	for b in get_tree().get_nodes_in_group("buildings"):
		if not is_instance_valid(b):
			continue
		var other_fp: Vector2 = b.get_footprint() if b.has_method("get_footprint") else Vector2(2, 2)
		var oh := Vector2(other_fp.x * 0.5, other_fp.y * 0.5)
		var dx: float = abs(pos.x - b.global_position.x)
		var dz: float = abs(pos.z - b.global_position.z)
		if dx < (half.x + oh.x + 1.0) and dz < (half.y + oh.y + 1.0):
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
		if not b.is_producer():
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
		if not GameState.can_afford(team, train_cost):
			continue
		if train_cost > pick_cost:
			pick = hid
			pick_cost = train_cost
	if pick != &"":
		_keep.enqueue_unit(pick)


func _maybe_send_wave() -> void:
	var target := _human_keep_position()
	if target == Vector3.ZERO:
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

	# Check if our army roughly meets the wave target. Count idle units we own.
	var idle_by_arch: Dictionary = {}
	for u in p.units:
		if not is_instance_valid(u) or u.state == Unit.STATE_DEAD:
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

	# Send all attackers at the human keep. Skip non-combat units (builders)
	# so they don't suicide-march into the human base.
	for u in p.units:
		if not (is_instance_valid(u) and u.has_method("attack_move_to")):
			continue
		if u.has_method("can_attack") and not u.can_attack():
			continue
		u.attack_move_to(target)


func _human_keep_position() -> Vector3:
	var keeps := get_tree().get_nodes_in_group("keep_team_%d" % GameState.human_team)
	for k in keeps:
		if is_instance_valid(k) and not k.dead:
			return k.global_position
	return Vector3.ZERO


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
