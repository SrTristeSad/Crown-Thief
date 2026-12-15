extends Node
## GameState (autoload)
##
## Holds the active match state: players, win condition, victory broadcast.
## Exists for the lifetime of the app; reset when entering or leaving a match.

signal match_started
signal match_ended(winner_team: int)
signal player_resource_changed(team: int, gold: int)
signal building_completed(team: int, building_id: StringName)
signal unit_trained(team: int, unit_id: StringName)
signal hero_leveled(team: int, unit_id: StringName, new_level: int)
signal placement_denied(team: int, building_id: StringName, reason: String)
signal base_under_attack(team: int, attacker_team: int, target_id: StringName)
signal faction_power_changed(team: int, points: int)
signal faction_power_used(team: int, power_id: StringName)
signal hero_respawn_queued(team: int, unit_id: StringName, seconds: float)
signal hero_respawned(team: int, unit_id: StringName)

const TEAM_NEUTRAL := 0
const TEAM_KINGDOM := 1
const TEAM_HORDE := 2

const BASE_UNDER_ATTACK_ALERT_COOLDOWN := 12.0

class FactionPowerDamageSource:
	extends RefCounted
	var team: int = 0

	func _init(p_team: int) -> void:
		team = p_team

const HUMAN := 0
const AI := 1

var players: Dictionary = {}  # team:int -> Player
var human_team: int = TEAM_KINGDOM
var ai_team: int = TEAM_HORDE
var match_active: bool = false
var match_time: float = 0.0
var match_stats: Dictionary = {}  # team:int -> stat dictionary
var faction_power_points: Dictionary = {}  # team:int -> int
var faction_power_cooldowns: Dictionary = {}  # team:int -> {power_id:String -> seconds}
var faction_power_passive_accum: Dictionary = {}  # team:int -> seconds
var faction_power_resource_accum: Dictionary = {}  # team:int -> gathered-gold carry
var faction_power_once_used: Dictionary = {}  # team:int -> {power_id:String -> true}
var faction_power_death_log: Dictionary = {}  # team:int -> recent death rows for faction powers
var _base_under_attack_last_time: Dictionary = {}  # team:int -> float match_time

const MATCH_STAT_KEYS: Array[String] = [
	"resources_gathered",
	"units_killed",
	"units_lost",
	"buildings_razed",
	"keeps_razed",
	"hero_kills",
	"hero_deaths",
	"current_units",
	"peak_units",
]


func reset_match() -> void:
	CombatIndex.reset_metrics()
	var command_bus := get_node_or_null("/root/CommandBus")
	if command_bus != null and command_bus.has_method("reset_for_match"):
		command_bus.reset_for_match()
	players.clear()
	match_stats.clear()
	faction_power_points.clear()
	faction_power_cooldowns.clear()
	faction_power_passive_accum.clear()
	faction_power_resource_accum.clear()
	faction_power_once_used.clear()
	faction_power_death_log.clear()
	_base_under_attack_last_time.clear()
	match_active = false
	match_time = 0.0


func register_player(team: int, kind: int, faction_id: StringName, starting_gold: int) -> void:
	var p := Player.new()
	p.team = team
	p.kind = kind
	p.faction_id = FactionDB.normalize_faction_id(faction_id)
	p.gold = starting_gold
	players[team] = p
	_ensure_match_stats(team)
	_ensure_faction_power_state(team)


func get_player(team: int) -> Object:
	return players.get(team, null)


func add_gold(team: int, amount: int) -> void:
	var p = get_player(team)
	if p == null:
		return
	p.gold = max(0, p.gold + amount)
	if amount > 0:
		record_resources_gathered(team, amount)
	player_resource_changed.emit(team, p.gold)


func can_afford(team: int, cost: int) -> bool:
	var p = get_player(team)
	return p != null and p.gold >= cost


func spend(team: int, cost: int) -> bool:
	if not can_afford(team, cost):
		return false
	add_gold(team, -cost)
	return true


func record_resources_gathered(team: int, amount: int) -> void:
	if amount <= 0:
		return
	var stats: Dictionary = _ensure_match_stats(team)
	stats["resources_gathered"] = int(stats.get("resources_gathered", 0)) + amount
	if faction_for_team_id(team) == &"sahanar":
		var carry: int = int(faction_power_resource_accum.get(team, 0)) + amount
		var points: int = int(carry / 200)
		faction_power_resource_accum[team] = carry % 200
		if points > 0:
			add_faction_power_points(team, points)


func record_unit_spawned(team: int, combat_unit: bool = true) -> void:
	if not combat_unit:
		return
	var stats: Dictionary = _ensure_match_stats(team)
	var current_units: int = int(stats.get("current_units", 0)) + 1
	stats["current_units"] = max(0, current_units)
	stats["peak_units"] = max(int(stats.get("peak_units", 0)), int(stats.get("current_units", 0)))


func record_unit_death(victim_team: int, killer_team: int = TEAM_NEUTRAL,
		victim_is_hero: bool = false, killer_is_hero: bool = false,
		victim_is_combat: bool = true, victim_unit_id: StringName = &"",
		victim_position: Vector3 = Vector3.ZERO) -> void:
	var victim_stats: Dictionary = _ensure_match_stats(victim_team)
	victim_stats["units_lost"] = int(victim_stats.get("units_lost", 0)) + 1
	if victim_is_combat:
		victim_stats["current_units"] = max(0, int(victim_stats.get("current_units", 0)) - 1)
	if victim_is_hero:
		victim_stats["hero_deaths"] = int(victim_stats.get("hero_deaths", 0)) + 1
	_record_faction_power_death(victim_team, victim_unit_id, victim_position, victim_is_combat)
	if killer_team <= TEAM_NEUTRAL or killer_team == victim_team:
		return
	var killer_stats: Dictionary = _ensure_match_stats(killer_team)
	killer_stats["units_killed"] = int(killer_stats.get("units_killed", 0)) + 1
	if killer_is_hero:
		killer_stats["hero_kills"] = int(killer_stats.get("hero_kills", 0)) + 1
	var killer_faction: StringName = faction_for_team_id(killer_team)
	if killer_faction == &"dardanor" or killer_faction == &"mirgath":
		add_faction_power_points(killer_team, 1)
	if faction_for_team_id(victim_team) == &"ashen":
		add_faction_power_points(victim_team, 2)


func record_building_destroyed(victim_team: int, killer_team: int = TEAM_NEUTRAL,
		was_keep: bool = false) -> void:
	_ensure_match_stats(victim_team)
	if killer_team <= TEAM_NEUTRAL or killer_team == victim_team:
		return
	var killer_stats: Dictionary = _ensure_match_stats(killer_team)
	killer_stats["buildings_razed"] = int(killer_stats.get("buildings_razed", 0)) + 1
	if was_keep:
		killer_stats["keeps_razed"] = int(killer_stats.get("keeps_razed", 0)) + 1


func match_stats_for_team(team: int) -> Dictionary:
	return _ensure_match_stats(team).duplicate(true)


func match_stats_snapshot() -> Dictionary:
	var out: Dictionary = {}
	var teams: Array = match_stats.keys()
	teams.sort()
	for team_key in teams:
		var team: int = int(team_key)
		out[team] = _ensure_match_stats(team).duplicate(true)
	return out


func restore_match_stats(snapshot: Dictionary) -> void:
	match_stats.clear()
	for team_key in snapshot.keys():
		var team: int = int(team_key)
		var stats_value: Variant = snapshot.get(team_key, {})
		if not (stats_value is Dictionary):
			continue
		var restored: Dictionary = _default_match_stats(team)
		var stats: Dictionary = stats_value as Dictionary
		for key: String in MATCH_STAT_KEYS:
			restored[key] = int(stats.get(key, restored.get(key, 0)))
		match_stats[team] = restored
	for team_key in players.keys():
		_ensure_match_stats(int(team_key))


func faction_for_human() -> StringName:
	var p = get_player(human_team)
	if p == null:
		return &""
	return p.faction_id


func faction_for_team_id(team: int) -> StringName:
	var p = get_player(team)
	if p == null:
		return &""
	return p.faction_id


func enemy_team_of(team: int) -> int:
	if team == TEAM_KINGDOM:
		return TEAM_HORDE
	if team == TEAM_HORDE:
		return TEAM_KINGDOM
	return TEAM_NEUTRAL


func team_overlay_color(team: int) -> Color:
	match team:
		TEAM_KINGDOM:
			return Color(0.20, 0.52, 1.0)
		TEAM_HORDE:
			return Color(1.0, 0.22, 0.16)
		_:
			return Color(0.72, 0.72, 0.72)


func start_match(start_time: float = 0.0) -> void:
	match_active = true
	match_time = max(0.0, start_time)
	match_started.emit()


func end_match(winner_team: int) -> void:
	if not match_active:
		return
	match_active = false
	match_ended.emit(winner_team)


func notify_building_completed(team: int, building_id: StringName) -> void:
	building_completed.emit(team, building_id)


func notify_building_upgrade_completed(team: int, building_id: StringName) -> void:
	if faction_for_team_id(team) == &"pirust":
		add_faction_power_points(team, 1)
	building_completed.emit(team, building_id)


func notify_unit_trained(team: int, unit_id: StringName) -> void:
	unit_trained.emit(team, unit_id)


func notify_hero_leveled(team: int, unit_id: StringName, new_level: int) -> void:
	hero_leveled.emit(team, unit_id, new_level)


func notify_placement_denied(team: int, building_id: StringName, reason: String) -> void:
	placement_denied.emit(team, building_id, reason)


func notify_base_under_attack(team: int, attacker_team: int, target_id: StringName) -> void:
	if team <= TEAM_NEUTRAL or attacker_team <= TEAM_NEUTRAL or attacker_team == team:
		return
	var last_time: float = float(_base_under_attack_last_time.get(team, -BASE_UNDER_ATTACK_ALERT_COOLDOWN))
	if match_time - last_time < BASE_UNDER_ATTACK_ALERT_COOLDOWN:
		return
	_base_under_attack_last_time[team] = match_time
	base_under_attack.emit(team, attacker_team, target_id)


func _physics_process(delta: float) -> void:
	if match_active and _can_advance_simulation():
		match_time += delta
		_tick_faction_power_tracks(delta)
		_tick_hero_respawns(delta)


# --- Hero respawn (BFME rule: heroes are not permadead; they return at
# the Keep after a level-scaled delay, keeping their level and XP). ---

const HERO_RESPAWN_SECONDS_PER_LEVEL := 60.0


func queue_hero_respawn(team: int, unit_id: StringName, level: int, xp: int) -> void:
	if not match_active:
		return
	var player = get_player(team)
	if player == null:
		return
	var seconds: float = HERO_RESPAWN_SECONDS_PER_LEVEL * float(maxi(1, level))
	player.pending_hero_respawns.append({
		"unit_id": String(unit_id),
		"level": int(level),
		"xp": int(xp),
		"time_left": seconds,
	})
	hero_respawn_queued.emit(team, unit_id, seconds)


func _tick_hero_respawns(delta: float) -> void:
	for team_key in players.keys():
		var player = get_player(int(team_key))
		if player == null or player.pending_hero_respawns.is_empty():
			continue
		var remaining: Array[Dictionary] = []
		for entry: Dictionary in player.pending_hero_respawns:
			entry["time_left"] = maxf(0.0, float(entry.get("time_left", 0.0)) - delta)
			if float(entry["time_left"]) > 0.0:
				remaining.append(entry)
			elif not _spawn_respawned_hero(int(team_key), entry):
				# No standing Keep right now — hold the entry and retry.
				remaining.append(entry)
		player.pending_hero_respawns = remaining


func _spawn_respawned_hero(team: int, entry: Dictionary) -> bool:
	var keep: Node3D = _first_standing_keep(team)
	if keep == null:
		return false
	var unit_id := StringName(String(entry.get("unit_id", "")))
	if unit_id == &"":
		return true  # malformed entry — drop it rather than retry forever
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var hero: Node3D = UnitScript.new()
	hero.setup(unit_id, team)
	keep.get_parent().add_child(hero)
	hero.global_position = keep.global_position + Vector3(6, 0, 6)
	var xp: int = int(entry.get("xp", 0))
	if xp > 0 and hero.has_method("gain_xp"):
		hero.gain_xp(xp)
	hero_respawned.emit(team, unit_id)
	return true


func _first_standing_keep(team: int) -> Node3D:
	for n in get_tree().get_nodes_in_group("keep_team_%d" % team):
		if not (is_instance_valid(n) and n is Node3D):
			continue
		if "under_construction" in n and bool(n.get("under_construction")):
			continue
		if "hp" in n and int(n.get("hp")) <= 0:
			continue
		return n
	return null


func _can_advance_simulation() -> bool:
	if has_node("/root/MultiplayerState") and not MultiplayerState.can_advance_simulation():
		return false
	return true


func faction_power_points_for_team(team: int) -> int:
	return int(faction_power_points.get(team, 0))


func faction_power_cooldown(team: int, power_id: StringName) -> float:
	var cooldowns: Dictionary = _ensure_faction_power_cooldowns(team)
	return float(cooldowns.get(String(power_id), 0.0))


func add_faction_power_points(team: int, amount: int) -> void:
	if team <= TEAM_NEUTRAL or amount == 0:
		return
	_ensure_faction_power_state(team)
	var p = get_player(team)
	if p == null:
		return
	var track: Dictionary = FactionDB.faction_power_track(p.faction_id)
	var cap: int = int(track.get("cap", 20))
	var next_points: int = clampi(int(faction_power_points.get(team, 0)) + amount, 0, cap)
	if next_points == int(faction_power_points.get(team, 0)):
		return
	faction_power_points[team] = next_points
	faction_power_changed.emit(team, next_points)


func can_use_faction_power(team: int, power_id: StringName) -> bool:
	var p = get_player(team)
	if p == null or team <= TEAM_NEUTRAL:
		return false
	var power: Dictionary = FactionDB.faction_power(power_id)
	if power.is_empty():
		return false
	if StringName(String(power.get("faction", ""))) != p.faction_id:
		return false
	if faction_power_points_for_team(team) < int(power.get("cost", 0)):
		return false
	if faction_power_cooldown(team, power_id) > 0.0:
		return false
	if bool(power.get("once", false)):
		var once: Dictionary = _ensure_faction_power_once_used(team)
		if bool(once.get(String(power_id), false)):
			return false
	return true


func use_faction_power(team: int, power_id: StringName, world_pos: Vector3) -> bool:
	if not can_use_faction_power(team, power_id):
		return false
	var power: Dictionary = FactionDB.faction_power(power_id)
	add_faction_power_points(team, -int(power.get("cost", 0)))
	_apply_faction_power_effect(team, power, world_pos)
	var cooldown: float = float(power.get("cooldown", 0.0))
	if cooldown > 0.0:
		var cooldowns: Dictionary = _ensure_faction_power_cooldowns(team)
		cooldowns[String(power_id)] = cooldown
	if bool(power.get("once", false)):
		var once: Dictionary = _ensure_faction_power_once_used(team)
		once[String(power_id)] = true
	faction_power_used.emit(team, power_id)
	return true


func _ensure_faction_power_state(team: int) -> void:
	if not faction_power_points.has(team):
		faction_power_points[team] = 0
	if not faction_power_passive_accum.has(team):
		faction_power_passive_accum[team] = 0.0
	if not faction_power_resource_accum.has(team):
		faction_power_resource_accum[team] = 0
	_ensure_faction_power_cooldowns(team)
	_ensure_faction_power_once_used(team)


func _ensure_faction_power_cooldowns(team: int) -> Dictionary:
	if not faction_power_cooldowns.has(team):
		faction_power_cooldowns[team] = {}
	return faction_power_cooldowns[team] as Dictionary


func _ensure_faction_power_once_used(team: int) -> Dictionary:
	if not faction_power_once_used.has(team):
		faction_power_once_used[team] = {}
	return faction_power_once_used[team] as Dictionary


func _ensure_faction_power_death_log(team: int) -> Array:
	if not faction_power_death_log.has(team):
		faction_power_death_log[team] = []
	return faction_power_death_log[team] as Array


func _record_faction_power_death(team: int, unit_id: StringName, at: Vector3, combat_unit: bool) -> void:
	if not combat_unit or team <= TEAM_NEUTRAL:
		return
	if faction_for_team_id(team) != &"ashen":
		return
	var log: Array = _ensure_faction_power_death_log(team)
	log.append({
		"unit_id": unit_id,
		"position": at,
		"time": match_time,
	})
	_prune_faction_power_death_log(team, 90.0)


func _recent_faction_power_deaths(team: int, window_seconds: float) -> Array:
	_prune_faction_power_death_log(team, window_seconds)
	return _ensure_faction_power_death_log(team).duplicate(true)


func _prune_faction_power_death_log(team: int, window_seconds: float) -> void:
	var log: Array = _ensure_faction_power_death_log(team)
	for i in range(log.size() - 1, -1, -1):
		var row: Variant = log[i]
		if not (row is Dictionary):
			log.remove_at(i)
			continue
		var data: Dictionary = row as Dictionary
		if match_time - float(data.get("time", match_time)) > window_seconds:
			log.remove_at(i)


func _tick_faction_power_tracks(delta: float) -> void:
	for team_key in players.keys():
		var team: int = int(team_key)
		_ensure_faction_power_state(team)
		_tick_faction_power_cooldowns(team, delta)
		_prune_faction_power_death_log(team, 90.0)
		var accum: float = float(faction_power_passive_accum.get(team, 0.0)) + delta
		while accum >= 30.0:
			accum -= 30.0
			add_faction_power_points(team, 1)
			_award_faction_power_tick_bonus(team)
		faction_power_passive_accum[team] = accum


func _tick_faction_power_cooldowns(team: int, delta: float) -> void:
	var cooldowns: Dictionary = _ensure_faction_power_cooldowns(team)
	for key in cooldowns.keys():
		var remaining: float = max(0.0, float(cooldowns[key]) - delta)
		if remaining <= 0.0:
			cooldowns.erase(key)
		else:
			cooldowns[key] = remaining


func _award_faction_power_tick_bonus(team: int) -> void:
	match faction_for_team_id(team):
		&"verdant":
			add_faction_power_points(team, _team_regrown_tree_count(team))
		&"granmar":
			add_faction_power_points(team, _team_durable_survivor_count(team))
		&"houndar":
			add_faction_power_points(team, _team_max_pack_count(team))


func _apply_faction_power_effect(team: int, power: Dictionary, world_pos: Vector3) -> void:
	var kind: String = String(power.get("kind", ""))
	var radius: float = float(power.get("radius", 0.0))
	var magnitude: int = int(power.get("magnitude", 0))
	match kind:
		"heal_units":
			_heal_team_units(team, world_pos, radius, magnitude)
		"damage_aoe":
			_damage_enemy_units(team, world_pos, radius, magnitude,
				StringName(String(power.get("status", ""))),
				float(power.get("value", 0.0)),
				float(power.get("status_duration", 0.0)))
		"damage_root":
			_damage_enemy_units(team, world_pos, radius, magnitude)
			_apply_enemy_status(team, world_pos, radius, &"root", 1.0, 4.0)
		"hero_damage":
			_damage_nearest_enemy(team, world_pos, radius, magnitude, true,
				StringName(String(power.get("status", ""))),
				float(power.get("value", 1.0)),
				float(power.get("status_duration", 0.0)))
		"hero_damage_heal":
			_damage_nearest_enemy(team, world_pos, radius, magnitude, true)
			_heal_team_units(team, world_pos, radius, magnitude)
		"ally_status":
			_apply_ally_status(team, world_pos, radius, StringName(String(power.get("status", ""))), float(power.get("value", 1.0)), float(magnitude))
		"ally_dual_status":
			_apply_ally_status(team, world_pos, radius, StringName(String(power.get("status", ""))), float(power.get("value", 1.0)), float(magnitude))
			_apply_ally_status(team, world_pos, radius, StringName(String(power.get("status2", ""))), float(power.get("value2", 1.0)), float(magnitude))
		"enemy_status":
			_apply_enemy_status(team, world_pos, radius, StringName(String(power.get("status", ""))), float(power.get("value", 1.0)), float(magnitude))
		"enemy_dual_status":
			_apply_enemy_status(team, world_pos, radius, StringName(String(power.get("status", ""))), float(power.get("value", 1.0)), float(magnitude))
			_apply_enemy_status(team, world_pos, radius, StringName(String(power.get("status2", ""))), float(power.get("value2", 1.0)), float(magnitude))
		"reveal":
			_spawn_vision_marker(team, world_pos, radius, float(magnitude))
		"reveal_enemy_status":
			_spawn_vision_marker(team, world_pos, radius, float(magnitude))
			_apply_enemy_status(team, world_pos, radius, StringName(String(power.get("status", ""))), float(power.get("value", 1.0)), float(magnitude))
		"reveal_mechanical_status":
			_spawn_vision_marker(team, world_pos, radius, float(magnitude))
			_apply_ally_status(team, world_pos, radius, StringName(String(power.get("status", ""))), float(power.get("value", 1.0)), float(magnitude), true)
		"summon_at_keep":
			_summon_faction_power_units(team, power, _team_keep_position(team))
		"summon_at_point":
			_summon_faction_power_units(team, power, world_pos)
		"summon_recent_deaths_at_keep":
			_summon_recent_death_husks(team, power)
		"spawn_tree":
			_spawn_faction_tree(team, world_pos)
		"walking_oaks":
			_summon_walking_oaks_from_trees(team, float(magnitude))
		"path_blocker":
			_spawn_faction_path_blocker(team, world_pos, radius, float(magnitude), StringName(String(power.get("id", ""))))
		"sentry_drop":
			_spawn_faction_sentry(team, world_pos)
		"dispel_enemies":
			_dispel_enemy_buffs(team, world_pos, radius)


func _heal_team_units(team: int, at: Vector3, radius: float, amount: int) -> void:
	for u in _team_units_in_radius(team, at, radius):
		if u.has_method("heal"):
			u.heal(amount)


func _damage_enemy_units(team: int, at: Vector3, radius: float, amount: int, status: StringName = &"",
		status_value: float = 0.0, status_duration: float = 0.0) -> void:
	var source := FactionPowerDamageSource.new(team)
	for u in _enemy_units_in_radius(team, at, radius):
		if amount > 0 and u.has_method("apply_damage"):
			u.apply_damage(amount, source)
		if status != &"" and status_duration > 0.0 and u.has_method("add_status_effect"):
			u.add_status_effect(status, status_value, status_duration, source)


func _damage_nearest_enemy(team: int, at: Vector3, radius: float, amount: int, prefer_hero: bool = false,
		status: StringName = &"", status_value: float = 1.0, status_duration: float = 0.0) -> void:
	var best: Node = null
	var best_dist: float = INF
	for u in _enemy_units_in_radius(team, at, radius):
		if prefer_hero and "data" in u:
			var unit_data: Dictionary = u.get("data") as Dictionary
			if unit_data.get("archetype", &"") != FactionDB.ARCH_HERO:
				continue
		var dist: float = (u as Node3D).global_position.distance_to(at)
		if dist < best_dist:
			best_dist = dist
			best = u
	if best == null and prefer_hero:
		_damage_nearest_enemy(team, at, radius, amount, false, status, status_value, status_duration)
		return
	if best != null and best.has_method("apply_damage"):
		var source := FactionPowerDamageSource.new(team)
		best.apply_damage(amount, source)
		if status != &"" and status_duration > 0.0 and best.has_method("add_status_effect"):
			best.add_status_effect(status, status_value, status_duration, source)


func _apply_ally_status(team: int, at: Vector3, radius: float, status: StringName, value: float, duration: float, mechanical_only: bool = false) -> void:
	if status == &"":
		return
	for u in _team_units_in_radius(team, at, radius):
		if mechanical_only and not _is_mechanical_unit_node(u):
			continue
		if u.has_method("add_status_effect"):
			u.add_status_effect(status, value, duration, self)


func _is_mechanical_unit_node(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if not ("unit_id" in node):
		return false
	var unit_id: StringName = FactionDB.normalize_unit_id(StringName(String(node.get("unit_id"))))
	return unit_id == &"steam_walker" or unit_id == &"brassguard"


func _apply_enemy_status(team: int, at: Vector3, radius: float, status: StringName, value: float, duration: float) -> void:
	if status == &"":
		return
	for u in _enemy_units_in_radius(team, at, radius):
		if u.has_method("add_status_effect"):
			u.add_status_effect(status, value, duration, self)


func _team_units_in_radius(team: int, at: Vector3, radius: float) -> Array[Node]:
	var out: Array[Node] = []
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Node3D):
			continue
		if "dead" in n and bool(n.get("dead")):
			continue
		if radius < 9999.0 and (n as Node3D).global_position.distance_to(at) > radius:
			continue
		out.append(n)
	return out


func _enemy_units_in_radius(team: int, at: Vector3, radius: float) -> Array[Node]:
	var out: Array[Node] = []
	var foe: int = enemy_team_of(team)
	for n in get_tree().get_nodes_in_group("team_%d" % foe):
		if not (n is Node3D):
			continue
		if "dead" in n and bool(n.get("dead")):
			continue
		if radius < 9999.0 and (n as Node3D).global_position.distance_to(at) > radius:
			continue
		out.append(n)
	return out


func _summon_faction_power_units(team: int, power: Dictionary, at: Vector3) -> void:
	_spawn_faction_power_unit_batch(team, StringName(String(power.get("unit_id", ""))), int(power.get("count", 0)), at, float(power.get("lifetime", 0.0)))
	_spawn_faction_power_unit_batch(team, StringName(String(power.get("extra_unit_id", ""))), int(power.get("extra_count", 0)), at + Vector3(2, 0, 0), float(power.get("lifetime", 0.0)))


func _spawn_faction_power_unit_batch(team: int, unit_id: StringName, count: int, at: Vector3, lifetime: float) -> void:
	if unit_id == &"" or count <= 0:
		return
	var parent: Node = _effect_parent_for_team(team)
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	for i in range(count):
		var unit = UnitScript.new()
		unit.setup(unit_id, team)
		parent.add_child(unit)
		unit.global_position = at + Vector3(float(i % 3) * 1.5, 0.0, (float(i) / 3.0) * 1.5)
		if lifetime > 0.0:
			unit.set_meta("temporary_summon", true)
			unit.set_meta("temporary_lifetime", lifetime)
			var spawned_unit: Node = unit
			get_tree().create_timer(lifetime).timeout.connect(func() -> void:
				_expire_faction_power_summon(spawned_unit)
			)


func _expire_faction_power_summon(unit: Node) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var unit_team: int = int(unit.get("team")) if "team" in unit else TEAM_NEUTRAL
	var p = get_player(unit_team)
	if p != null:
		p.remove_unit(unit)
	unit.queue_free()


func _summon_recent_death_husks(team: int, power: Dictionary) -> void:
	var unit_id: StringName = StringName(String(power.get("unit_id", "husk_bearer")))
	var window: float = float(power.get("death_window", 90.0))
	var recent: Array = _recent_faction_power_deaths(team, window)
	if recent.is_empty():
		return
	_spawn_faction_power_unit_batch(team, unit_id, recent.size(), _team_keep_position(team), 0.0)


func _spawn_faction_tree(team: int, at: Vector3) -> void:
	var parent: Node = _effect_parent_for_team(team)
	var MapWorldBuilderScript: GDScript = load("res://scripts/maps/map_world_builder.gd")
	MapWorldBuilderScript.spawn_tree_prop(parent, at, 0.0, 1.0, true, team)


func _summon_walking_oaks_from_trees(team: int, lifetime: float) -> void:
	var spawned := 0
	for tree in get_tree().get_nodes_in_group("trees"):
		if not (tree is Node3D):
			continue
		if tree.has_meta("team") and int(tree.get_meta("team")) != team:
			continue
		_spawn_faction_power_unit_batch(team, &"walking_oak", 1, (tree as Node3D).global_position, lifetime)
		spawned += 1
		if spawned >= 12:
			return
	if spawned == 0:
		_spawn_faction_power_unit_batch(team, &"walking_oak", 1, _team_keep_position(team), lifetime)


func _spawn_faction_path_blocker(team: int, at: Vector3, radius: float, lifetime: float, source_power: StringName) -> void:
	var blocker := StaticBody3D.new()
	blocker.name = "FactionPowerBlocker_%s" % String(source_power)
	blocker.add_to_group("temporary_path_blockers")
	blocker.set_meta("source_power", source_power)
	blocker.set_meta("temporary_lifetime", lifetime)
	_effect_parent_for_team(team).add_child(blocker)
	blocker.global_position = at
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = max(0.5, radius)
	capsule.height = 2.0
	shape.shape = capsule
	blocker.add_child(shape)
	get_tree().create_timer(lifetime).timeout.connect(func() -> void:
		if is_instance_valid(blocker):
			blocker.queue_free()
	)


func _spawn_faction_sentry(team: int, at: Vector3) -> void:
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var tower = BuildingScript.new()
	tower.setup(&"tower", team, true)
	_effect_parent_for_team(team).add_child(tower)
	tower.global_position = at


func _spawn_vision_marker(team: int, at: Vector3, radius: float, duration: float) -> void:
	var marker := Node3D.new()
	marker.name = "FactionPowerVision_%d" % team
	marker.add_to_group("vision_markers_team_%d" % team)
	marker.set_meta("vision_range", radius)
	_effect_parent_for_team(team).add_child(marker)
	marker.global_position = at
	get_tree().create_timer(duration).timeout.connect(func() -> void:
		if is_instance_valid(marker):
			marker.queue_free()
	)


func _dispel_enemy_buffs(team: int, at: Vector3, radius: float) -> void:
	for u in _enemy_units_in_radius(team, at, radius):
		if u.has_method("dispel_positive_effects"):
			u.dispel_positive_effects()


func _team_keep_position(team: int) -> Vector3:
	var p = get_player(team)
	if p != null:
		for b in p.buildings:
			if is_instance_valid(b) and b is Node3D and b.has_method("is_keep") and b.is_keep():
				return b.global_position
	return Vector3.ZERO


func _effect_parent_for_team(team: int) -> Node:
	var p = get_player(team)
	if p != null:
		for b in p.buildings:
			if is_instance_valid(b) and b is Node:
				var parent: Node = (b as Node).get_parent()
				if parent != null:
					return parent
	var scene := get_tree().current_scene
	return scene if scene != null else self


func _team_regrown_tree_count(team: int) -> int:
	var count := 0
	for tree in get_tree().get_nodes_in_group("regrown_trees"):
		if tree.has_meta("team") and int(tree.get_meta("team")) == team:
			count += 1
	return count


func _team_durable_survivor_count(team: int) -> int:
	var count := 0
	for u in _team_units_in_radius(team, Vector3.ZERO, 9999.0):
		if not ("hp" in u and "max_hp" in u):
			continue
		var max_hp: int = int(u.get("max_hp"))
		if max_hp <= 0:
			continue
		if float(u.get("hp")) >= float(max_hp) * 0.25:
			count += 1
	return count


func _team_max_pack_count(team: int) -> int:
	var count := 0
	for u in _team_units_in_radius(team, Vector3.ZERO, 9999.0):
		if u.has_method("is_at_max_pack_bonus") and bool(u.is_at_max_pack_bonus()):
			count += 1
	return count


func _ensure_match_stats(team: int) -> Dictionary:
	if not match_stats.has(team):
		match_stats[team] = _default_match_stats(team)
	return match_stats[team]


func _default_match_stats(team: int) -> Dictionary:
	var stats: Dictionary = {"team": team}
	for key: String in MATCH_STAT_KEYS:
		stats[key] = 0
	return stats
