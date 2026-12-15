extends Node
## FactionDB (autoload)
##
## Runtime API over catalog-backed factions, units, buildings, and powers.
## Faction identity/roster data lives in scripts/data/faction_catalog.gd so
## menus, maps, editor tools, and gameplay share one source of truth.

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")
const FactionAssetCatalogScript := preload("res://scripts/data/faction_asset_catalog.gd")

const ARCH_MELEE := &"melee"
const ARCH_RANGED := &"ranged"
const ARCH_SIEGE := &"siege"
const ARCH_CAVALRY := &"cavalry"
const ARCH_HERO := &"hero"
const ARCH_BUILDER := &"builder"

const KIND_KEEP := &"keep"
const KIND_ECONOMY := &"economy"
const KIND_PRODUCER := &"producer"
const KIND_DEFENSE := &"defense"
const KIND_FORTIFICATION := &"fortification"
const KIND_PROP := &"prop"
const PRODUCER_UPGRADE_COST := 400
const PRODUCER_UPGRADE_TIME := 15.0
const PRODUCER_UPGRADE_HP_MULT := 1.5
const HOUNDAR_PAIR_TRAIN_UNIT := &"pup_handler"
const HOUNDAR_PAIR_TRAIN_COUNT := 2
const HOUNDAR_PAIR_TRAIN_COST_MULT := 1.5

# Bonus: archetype X deals BONUS_MULT extra damage to archetype Y when Y in BONUS_VS[X].
const BONUS_VS := {
	ARCH_MELEE: [ARCH_CAVALRY],   # Spearmen beat Cavalry
	ARCH_CAVALRY: [ARCH_RANGED],  # Cavalry beats Archers
	ARCH_RANGED: [ARCH_MELEE],    # Archers beat Spearmen
	ARCH_HERO: [],
	ARCH_BUILDER: []
}
const BONUS_MULT := 1.75

var units: Dictionary = {}        # id:StringName -> unit dict
var buildings: Dictionary = {}    # id:StringName -> building dict
var factions: Dictionary = {}     # id:StringName -> faction dict
var powers: Dictionary = {}       # id:StringName -> power dict
var faction_powers: Dictionary = {}       # id:StringName -> faction-power dict
var faction_power_tracks: Dictionary = {} # faction_id:StringName -> track dict
var techs: Dictionary = {}        # id:StringName -> research dict
var tech_order: Array[StringName] = []

# Hero leveling: XP needed to reach the next level. xp_thresholds[level] is
# the cumulative XP that triggers level (level+1). Level starts at 1.
# Level 1 → 2 at 100 XP; Level 2 → 3 at 300 XP. Cap at level 3.
const HERO_MAX_LEVEL := 3
const HERO_XP_THRESHOLDS := [0, 100, 300]  # index = current level

# Per-level multipliers applied at level-up. Cumulative.
const HERO_DAMAGE_PER_LEVEL := 0.25  # +25% damage per level above 1
const HERO_HP_PER_LEVEL := 0.20      # +20% max HP per level above 1


func _ready() -> void:
	_seed_units()
	_seed_buildings()
	_seed_factions()
	_seed_techs()
	_seed_powers()
	_seed_faction_power_tracks()


func _seed_units() -> void:
	units = FactionCatalogScript.unit_definitions()


func _seed_buildings() -> void:
	# Shared archetypes; faction differs only by color.
	_building("keep", "Keep", KIND_KEEP, 0, 0.0, 1500, [], 0.0, Vector2(6, 6))
	_building("farm", "Farm", KIND_ECONOMY, 100, 5.0, 250, [], 5.0, Vector2(3, 3))
	_building("mine", "Mine", KIND_ECONOMY, 250, 8.0, 400, [], 10.0, Vector2(3, 3))
	# Producers — each has a faction-specific unit set, looked up via _producer_units.
	_building("barracks", "Barracks", KIND_PRODUCER, 200, 10.0, 500, [], 0.0, Vector2(4, 4))
	_building("archery", "Archery", KIND_PRODUCER, 250, 11.0, 400, [], 0.0, Vector2(4, 4))
	_building("stable", "Stable", KIND_PRODUCER, 350, 13.0, 600, [], 0.0, Vector2(4, 4))
	_building("siege_workshop", "Siege Workshop", KIND_PRODUCER, 400, 15.0, 650, [], 0.0, Vector2(5, 5))
	_seed_upgraded_producers()
	# Defensive — auto-attacks enemies in range. No production, no income.
	_defense("tower", "Watchtower", 250, 8.0, 600, Vector2(3, 3), 14.0, 25, 1.5)
	# Passive barriers, using fixed orientations so placement and paths agree.
	_building("wall", "Wall E-W", KIND_FORTIFICATION, 60, 6.0, 500, [], 0.0, Vector2(4, 2))
	_building("wall_ns", "Wall N-S", KIND_FORTIFICATION, 60, 6.0, 500, [], 0.0, Vector2(2, 4))
	_building("gate", "Gate E-W", KIND_FORTIFICATION, 100, 8.0, 420, [], 0.0, Vector2(4, 2))
	_building("gate_ns", "Gate N-S", KIND_FORTIFICATION, 100, 8.0, 420, [], 0.0, Vector2(2, 4))
	# Verdant-only builder prop. Unit handles the actual tree spawn so this
	# catalog row supplies cost, footprint, and HUD/placement metadata.
	_building("verdant_tree", "Regrown Tree", KIND_PROP, 50, 4.0, 1, [], 0.0, Vector2(2, 2))


func _building(id: String, display: String, kind: StringName, cost: int, build_time: float,
		hp: int, produces: Array, gold_per_sec: float, footprint: Vector2) -> void:
	buildings[StringName(id)] = {
		"id": StringName(id),
		"display_name": display,
		"kind": kind,
		"cost": cost,
		"build_time": build_time,
		"hp": hp,
		"produces": produces,
		"gold_per_sec": gold_per_sec,
		"harvest_capacity": 1 if kind == KIND_ECONOMY else 0,
		"footprint": footprint,
		"attack_range": 0.0,
		"damage": 0,
		"attack_cooldown": 0.0
	}


func _defense(id: String, display: String, cost: int, build_time: float, hp: int,
		footprint: Vector2, attack_range: float, damage: int, attack_cooldown: float) -> void:
	buildings[StringName(id)] = {
		"id": StringName(id),
		"display_name": display,
		"kind": KIND_DEFENSE,
		"cost": cost,
		"build_time": build_time,
		"hp": hp,
		"produces": [],
		"gold_per_sec": 0.0,
		"harvest_capacity": 0,
		"footprint": footprint,
		"attack_range": attack_range,
		"damage": damage,
		"attack_cooldown": attack_cooldown
	}


func _seed_upgraded_producers() -> void:
	for entry: Dictionary in FactionCatalogScript.signature_producer_entries():
		var base_id: StringName = entry.base
		var base_data: Dictionary = buildings.get(base_id, {}) as Dictionary
		if base_data.is_empty():
			continue
		var upgrade_id: StringName = entry.upgrade
		var footprint: Vector2 = base_data.get("footprint", Vector2(4, 4))
		var hp: int = int(round(float(base_data.hp) * PRODUCER_UPGRADE_HP_MULT))
		_building(String(upgrade_id), String(entry.display_name), KIND_PRODUCER,
			PRODUCER_UPGRADE_COST, PRODUCER_UPGRADE_TIME, hp, [], 0.0, footprint)
		buildings[upgrade_id]["producer_upgrade"] = true
		buildings[upgrade_id]["faction"] = entry.faction
		buildings[upgrade_id]["upgraded_from"] = base_id
		buildings[upgrade_id]["signature_unit"] = entry.signature
		buildings[upgrade_id]["upgrade_cost"] = PRODUCER_UPGRADE_COST
		buildings[upgrade_id]["upgrade_time"] = PRODUCER_UPGRADE_TIME
		buildings[upgrade_id]["hp_mult"] = PRODUCER_UPGRADE_HP_MULT


func _seed_factions() -> void:
	factions = FactionCatalogScript.faction_map()


func _seed_techs() -> void:
	techs.clear()
	tech_order.clear()
	for entry: Dictionary in FactionCatalogScript.tech_upgrade_entries():
		var tech_id: StringName = entry.get("id", &"")
		if tech_id == &"":
			continue
		techs[tech_id] = entry
		tech_order.append(tech_id)


# --- Helpers ---


func unit(id: StringName) -> Dictionary:
	return units.get(normalize_unit_id(id), {})


func placeable_building_ids() -> Array[StringName]:
	return FactionCatalogScript.placeable_building_ids()


func building(id: StringName) -> Dictionary:
	return buildings.get(id, {})


func faction(id: StringName) -> Dictionary:
	return factions.get(normalize_faction_id(id), {})


func faction_asset(id: StringName) -> Dictionary:
	return FactionAssetCatalogScript.asset_for_faction(normalize_faction_id(id))


func faction_asset_for_team(team: int) -> Dictionary:
	var faction_data: Dictionary = faction_for_team(team)
	if faction_data.is_empty():
		return faction_asset(&"dardanor")
	return faction_asset(faction_data.id)


func tech(id: StringName) -> Dictionary:
	return techs.get(id, {})


func normalize_faction_id(id: StringName) -> StringName:
	return FactionCatalogScript.normalize_faction_id(id)


func normalize_unit_id(id: StringName) -> StringName:
	return FactionCatalogScript.normalize_unit_id(id)


func faction_for_team(team: int) -> Dictionary:
	var p = GameState.get_player(team)
	if p != null:
		var player_faction: Dictionary = faction(p.faction_id)
		if not player_faction.is_empty():
			return player_faction
	if team == GameState.TEAM_KINGDOM:
		return faction(&"dardanor")
	if team == GameState.TEAM_HORDE:
		return faction(&"mirgath")
	return {}


func producer_units(faction_id: StringName, building_id: StringName) -> Array[StringName]:
	# Map producer building -> archetypes it trains, then pull the faction's unit per archetype.
	var arch_for_building := {
		&"barracks": ARCH_MELEE,
		&"archery": ARCH_RANGED,
		&"stable": ARCH_CAVALRY
	}
	var normalized_faction: StringName = normalize_faction_id(faction_id)
	var fac := faction(normalized_faction)
	if fac.is_empty():
		return [] as Array[StringName]
	var out: Array[StringName] = []
	if building_id == &"keep":
		# Keep trains builders and every documented faction hero.
		for uid in fac.roster_unit_ids:
			var udata: Dictionary = unit(uid)
			if udata.is_empty():
				continue
			var arch_kw: StringName = udata.archetype
			if arch_kw == ARCH_HERO or arch_kw == ARCH_BUILDER:
				out.append(uid)
		return out
	if building_id == &"siege_workshop":
		return [FactionCatalogScript.siege_unit_id(normalized_faction, &"catapult"), FactionCatalogScript.siege_unit_id(normalized_faction, &"ram")] as Array[StringName]
	var producer_id: StringName = base_producer_for(building_id)
	if not arch_for_building.has(producer_id):
		return [] as Array[StringName]
	var upgraded_data: Dictionary = building(building_id)
	var is_signature_producer: bool = bool(upgraded_data.get("producer_upgrade", false))
	if is_signature_producer and upgraded_data.get("faction", &"") != normalized_faction:
		return [] as Array[StringName]
	var arch: StringName = arch_for_building[producer_id]
	for uid in fac.core_unit_ids:
		if units[uid].archetype == arch:
			out.append(uid)
	if is_signature_producer:
		var signature_id: StringName = upgraded_data.get("signature_unit", &"")
		var signature_data: Dictionary = unit(signature_id)
		if not signature_data.is_empty() and signature_data.get("faction", &"") == normalized_faction:
			out.append(signature_id)
	return out


func signature_unit_for_faction(faction_id: StringName) -> StringName:
	var spec: Dictionary = FactionCatalogScript.signature_producer(faction_id)
	return spec.get("signature", &"")


func producer_upgrade_for_faction(faction_id: StringName, building_id: StringName) -> StringName:
	var spec: Dictionary = FactionCatalogScript.signature_producer(faction_id)
	if spec.is_empty():
		return &""
	if spec.get("base", &"") != building_id:
		return &""
	return spec.get("upgrade", &"")


func producer_upgrade_cost_for_faction(faction_id: StringName, building_id: StringName) -> int:
	var upgrade_id: StringName = producer_upgrade_for_faction(faction_id, building_id)
	var upgrade_data: Dictionary = building(upgrade_id)
	return int(upgrade_data.get("upgrade_cost", PRODUCER_UPGRADE_COST)) if not upgrade_data.is_empty() else -1


func producer_upgrade_time_for_faction(faction_id: StringName, building_id: StringName) -> float:
	var upgrade_id: StringName = producer_upgrade_for_faction(faction_id, building_id)
	var upgrade_data: Dictionary = building(upgrade_id)
	return float(upgrade_data.get("upgrade_time", PRODUCER_UPGRADE_TIME)) if not upgrade_data.is_empty() else -1.0


func base_producer_for(building_id: StringName) -> StringName:
	var data: Dictionary = building(building_id)
	if data.is_empty():
		return building_id
	return data.get("upgraded_from", building_id)


func building_satisfies_requirement(actual_id: StringName, required_id: StringName) -> bool:
	if actual_id == required_id:
		return true
	var required_data: Dictionary = building(required_id)
	if not required_data.is_empty() and bool(required_data.get("producer_upgrade", false)):
		return false
	return base_producer_for(actual_id) == required_id


func unit_required_building(uid: StringName) -> StringName:
	var u := unit(uid)
	if u.is_empty():
		return &""
	return u.get("requires", &"")


func unit_unlock_requirements(uid: StringName) -> Array[String]:
	var u := unit(uid)
	var requirements: Array[String] = []
	if u.is_empty():
		return requirements
	var req: StringName = u.get("requires", &"")
	if req != &"":
		var req_data: Dictionary = building(req)
		var req_name: String = String(req)
		if not req_data.is_empty():
			req_name = String(req_data.get("display_name", req_name))
		requirements.append(req_name)
	var tower_count: int = int(u.get("requires_towers", 0))
	if tower_count > 0:
		requirements.append("%d Watchtowers" % tower_count)
	var tier3_tower_count: int = int(u.get("requires_tier3_towers", 0))
	if tier3_tower_count > 0:
		requirements.append("%d Tier 3 Watchtower%s" % [tier3_tower_count, "" if tier3_tower_count == 1 else "s"])
	return requirements


func unit_train_batch_count(uid: StringName) -> int:
	var normalized: StringName = normalize_unit_id(uid)
	if normalized == HOUNDAR_PAIR_TRAIN_UNIT:
		return HOUNDAR_PAIR_TRAIN_COUNT
	return 1


func unit_train_cost(uid: StringName) -> int:
	var normalized: StringName = normalize_unit_id(uid)
	var u := unit(normalized)
	if u.is_empty():
		return 0
	var base_cost: int = int(u.cost)
	if normalized == HOUNDAR_PAIR_TRAIN_UNIT:
		return max(1, int(round(float(base_cost) * HOUNDAR_PAIR_TRAIN_COST_MULT)))
	return base_cost


func unit_unlocked(team: int, uid: StringName) -> bool:
	var u := unit(uid)
	if u.is_empty():
		return false
	var req: StringName = u.get("requires", &"")
	var tower_count: int = int(u.get("requires_towers", 0))
	var tier3_tower_count: int = int(u.get("requires_tier3_towers", 0))
	if req == &"" and tower_count <= 0 and tier3_tower_count <= 0:
		return true
	var p = GameState.get_player(team)
	if p == null:
		return false
	if req != &"" and not p.has_finished_building(req):
		return false
	if tower_count > 0 and _team_finished_building_count(p, &"tower") < tower_count:
		return false
	if tier3_tower_count > 0 and _team_finished_tier3_tower_count(p) < tier3_tower_count:
		return false
	return true


func _team_finished_building_count(p: Player, building_id: StringName) -> int:
	if p == null:
		return 0
	if p.has_method("count_finished_buildings_of"):
		return p.count_finished_buildings_of(building_id)
	var n := 0
	for b in p.buildings:
		if not _is_finished_alive_building(b):
			continue
		if b.has_method("get_building_id") and building_satisfies_requirement(b.get_building_id(), building_id):
			n += 1
	return n


func _team_finished_tier3_tower_count(p: Player) -> int:
	if p == null:
		return 0
	var n := 0
	for b in p.buildings:
		if not _is_finished_alive_building(b):
			continue
		if not b.has_method("get_building_id"):
			continue
		if not building_satisfies_requirement(b.get_building_id(), &"tower"):
			continue
		if "tier" in b and int(b.tier) >= 3:
			n += 1
	return n


func _is_finished_alive_building(b: Object) -> bool:
	if not is_instance_valid(b):
		return false
	if "dead" in b and b.dead:
		return false
	if "under_construction" in b and b.under_construction:
		return false
	return true


func techs_for_faction(faction_id: StringName) -> Array[Dictionary]:
	var normalized: StringName = normalize_faction_id(faction_id)
	var out: Array[Dictionary] = []
	for tech_id: StringName in tech_order:
		var data: Dictionary = tech(tech_id)
		if data.get("faction", &"") == normalized:
			out.append(data)
	return out


func tech_ids_for_building(faction_id: StringName, building_id: StringName) -> Array[StringName]:
	var normalized: StringName = normalize_faction_id(faction_id)
	var out: Array[StringName] = []
	for data: Dictionary in techs_for_faction(normalized):
		var required_building: StringName = data.get("building", &"")
		if building_satisfies_requirement(building_id, required_building):
			out.append(StringName(data.get("id", &"")))
	return out


func team_has_tech(team: int, tech_id: StringName) -> bool:
	var p = GameState.get_player(team)
	if p == null or not p.has_method("has_researched_tech"):
		return false
	return p.has_researched_tech(tech_id)


func can_research_tech(team: int, tech_id: StringName) -> bool:
	var data: Dictionary = tech(tech_id)
	if data.is_empty():
		return false
	var p = GameState.get_player(team)
	if p == null:
		return false
	if normalize_faction_id(p.faction_id) != normalize_faction_id(data.get("faction", &"")):
		return false
	if p.has_method("has_researched_tech") and p.has_researched_tech(tech_id):
		return false
	return true


func research_cost(tech_id: StringName) -> int:
	var data: Dictionary = tech(tech_id)
	return int(data.get("cost", -1)) if not data.is_empty() else -1


func research_time(tech_id: StringName) -> float:
	var data: Dictionary = tech(tech_id)
	return float(data.get("research_time", -1.0)) if not data.is_empty() else -1.0


func damage_after_bonus(attacker_arch: StringName, target_arch: StringName, base_damage: int,
		attacker_faction: StringName = &"", target_faction: StringName = &"") -> int:
	if normalize_faction_id(attacker_faction) == &"pirust" or normalize_faction_id(target_faction) == &"pirust":
		return base_damage
	if BONUS_VS.has(attacker_arch) and target_arch in BONUS_VS[attacker_arch]:
		return int(round(base_damage * BONUS_MULT))
	return base_damage


# --- Powers (hero abilities) ---


func _seed_powers() -> void:
	# Dardanor — Captain
	_power("heal_aura", "Heal Aura", "Heals friendly units within 8m for 80 HP.",
		1, 30.0, 8.0, 80, "heal", Color(0.4, 1.0, 0.5))
	_power("smite", "Strike of the Line", "Deals 350 damage to the nearest enemy at the target point.",
		1, 60.0, 3.0, 350, "strike_line", Color(1.0, 0.95, 0.5))
	# Mirgath — Warlord
	_power("bloodlust", "Bloodlust", "Friendly units within 8m gain +50% damage for 8s.",
		1, 60.0, 8.0, 0, "buff_damage", Color(1.0, 0.3, 0.3))
	_power("hellfire", "Hellfire", "Erupts in flame — 220 damage to enemies within 6m.",
		1, 75.0, 6.0, 220, "damage", Color(1.0, 0.4, 0.1))
	# Verdant — Heartwarden Sila
	_power("grove_mend", "Entangle", "Roots enemy units within 8m for 4s.",
		1, 60.0, 8.0, 4, "root", Color(0.45, 0.9, 0.35))
	_power("root_smite", "Birdsong", "Reveals a 30m fog patch for 12s.",
		1, 90.0, 30.0, 12, "reveal", Color(0.72, 0.62, 0.22))
	# Ashen — Caretaker Zeb
	_power("cinder_mend", "Life-Drain", "Drains the nearest enemy for 90 damage and heals Zeb for half.",
		1, 45.0, 8.0, 90, "life_drain", Color(0.72, 0.55, 0.9))
	_power("ash_burst", "Reanimate", "Raises up to 3 nearby corpses as temporary Husk Bearers.",
		1, 90.0, 8.0, 3, "reanimate", Color(0.9, 0.52, 0.68))
	# Sahanar — Vizier Aman
	_power("caravan_rush", "Sandstorm", "Reveals a 25m fog patch and slows enemies by 30% for 8s.",
		1, 75.0, 25.0, 8, "sandstorm", Color(0.95, 0.72, 0.28))
	_power("sunstrike", "Mirage Decoy", "Spawns a 100 HP decoy for 10s.",
		1, 60.0, 1.0, 100, "mirage", Color(1.0, 0.78, 0.25))
	# Granmar — Jarl Vrenn
	_power("rune_guard", "Hammerfall", "Deals 80 damage and knocks back enemies within 8m.",
		1, 60.0, 8.0, 80, "hammerfall", Color(0.72, 0.84, 0.92))
	_power("icebreaker", "Ice-Aura", "Refreshes Jarl Vrenn's nearby enemy slow aura.",
		1, 30.0, 6.0, 0, "ice_aura", Color(0.66, 0.82, 1.0))
	# Pirust — Foundress Ilta
	_power_extra("field_repair", "Repair-Burst", "Fully repairs the nearest damaged friendly building or mechanical unit.",
		1, 75.0, 12.0, 0, "repair_burst", Color(0.86, 0.62, 0.28),
		{"level3_cooldown": 60.0})
	_power_extra("brass_blast", "Overdrive", "Nearby Pirust units gain +50% attack speed for 6s.",
		1, 90.0, 12.0, 6, "overdrive", Color(0.92, 0.68, 0.36),
		{"level3_radius": 16.0, "level3_magnitude": 8})
	# Houndar — Pack-mother Vona
	_power("pack_howl", "Howl", "Nearby allies gain +25% move speed for 6s.",
		1, 60.0, 12.0, 6, "move_speed_aura", Color(0.82, 0.58, 0.32))
	_power("clawstorm", "Feral Leap", "Leap to a target enemy and strike for +50% damage.",
		1, 45.0, 8.0, 0, "feral_leap", Color(0.72, 0.48, 0.28))
	_seed_non_core_hero_powers()


func _seed_non_core_hero_powers() -> void:
	# Dardanor
	_power("orin_far_sight", "Far-Sight Mirror", "Reveals a 30m fog patch for 12s.",
		1, 60.0, 30.0, 12, "reveal", Color(0.78, 0.84, 1.0))
	_power("orin_spurred_charge", "Spurred Charge", "Grants Orin a 4s burst of speed.",
		3, 60.0, 1.0, 4, "self_speed", Color(0.72, 0.82, 1.0))
	_power_extra("theoda_rally_line", "Rally the Line", "Friendly producers train faster for 20s.",
		1, 90.0, 999.0, 20, "rally_train", Color(0.56, 0.72, 1.0),
		{"train_speed_mult": 1.25, "level3_train_speed_mult": 1.5, "level3_duration": 30.0})
	_power("bevan_civic_light", "Civic Light", "Damages enemies and punishes Ashen units in an 18m pulse.",
		1, 120.0, 18.0, 200, "civic_light", Color(1.0, 0.95, 0.62))
	powers[&"bevan_civic_light"]["level2_magnitude"] = 300
	powers[&"bevan_civic_light"]["level3_magnitude"] = 400
	powers[&"bevan_civic_light"]["level3_radius"] = 24.0
	_power_extra("bevan_march_templars", "March of the Templars", "Summons six temporary Sunward Templars.",
		1, 9999.0, 3.0, 60, "summon_units", Color(0.95, 0.83, 0.38),
		{"summon_units": [[&"sunward_templar", 6]], "once": true})

	# Mirgath
	_power("drogan_kill_cry", "Kill-Cry", "Nearby Mirgath gain speed and damage for 6s.",
		1, 60.0, 12.0, 6, "buff_damage_speed", Color(0.86, 0.26, 0.18))
	_power_extra("vela_throat_strike", "Throat-Strike", "Deals 250 piercing damage to the nearest target.",
		1, 60.0, 3.0, 250, "strike_line", Color(0.8, 0.16, 0.12),
		{"level2_magnitude": 350, "level3_magnitude": 350, "pierce": true, "no_level3_splash": true, "level3_bleed_dps": 40.0, "level3_bleed_duration": 4.0})
	_power("khorga_howl_brand", "Howl of Brand", "Nearby Mirgath gain damage and speed for 12s.",
		1, 120.0, 20.0, 12, "buff_damage_speed", Color(0.72, 0.18, 0.12))
	_power_extra("khorga_war_council", "War-Council", "Summons Pit Reavers and Bone Slingers.",
		1, 9999.0, 4.0, 90, "summon_units", Color(0.74, 0.55, 0.34),
		{"summon_units": [[&"pit_reaver", 8], [&"bone_slinger", 4]], "once": true})

	# Verdant
	_power("pen_whistle", "Whistle", "Panics nearby enemies for 3s.",
		1, 60.0, 8.0, 3, "fear", Color(0.62, 0.78, 0.22))
	_power("oran_sap_surge", "Sap-Surge", "Heals nearby Verdant units.",
		1, 75.0, 12.0, 80, "heal", Color(0.34, 0.82, 0.34))
	_power_extra("green_wyldwood", "Wyldwood's Wrath", "Nearby Verdant units gain Forest Walk for 10s.",
		1, 100.0, 16.0, 10, "move_speed_aura", Color(0.28, 0.68, 0.24),
		{"level2_magnitude": 14, "level3_magnitude": 14, "move_speed_mult": 1.15, "level3_heal": 100})
	_power_extra("greenheart_call", "Greenheart's Call", "Summons temporary Walking Oaks.",
		1, 9999.0, 5.0, 30, "greenheart_call", Color(0.22, 0.56, 0.18),
		{"level3_magnitude": 45, "once": true})

	# Ashen
	_power("mira_bound_light", "Bound-Light", "Heals nearby Ashen units.",
		1, 60.0, 8.0, 60, "heal", Color(0.72, 0.62, 0.9))
	_power("praetor_bound_pact", "Bound-Pact", "Heals and empowers nearby Ashen units.",
		1, 90.0, 16.0, 40, "heal_buff_damage", Color(0.64, 0.42, 0.78))
	_power("unspeaker_ash_voice", "Ash-Voice", "Slows enemy movement and attack speed in a 22m pulse.",
		1, 120.0, 22.0, 12, "ash_voice", Color(0.62, 0.48, 0.78))
	powers[&"unspeaker_ash_voice"]["level2_dispel"] = true
	_power_extra("unspeaker_mourning_end", "Mourning's End", "Raises six temporary Husk Bearers.",
		3, 9999.0, 3.0, 60, "summon_units", Color(0.72, 0.58, 0.86),
		{"summon_units": [[&"husk_bearer", 6]], "once": true})

	# Sahanar
	_power("sela_skybell", "Skybell", "Reveals a 35m fog patch for 15s.",
		1, 60.0, 35.0, 15, "reveal", Color(0.95, 0.72, 0.30))
	_power("thend_falcon_sweep", "Falcon Sweep", "Nearby riders gain +50% move speed for 10s.",
		1, 90.0, 16.0, 10, "move_speed_aura", Color(0.9, 0.58, 0.22))
	powers[&"thend_falcon_sweep"]["move_speed_mult"] = 1.50
	_power_extra("sun_chair_council_call", "Council-Call", "Friendly Sahanar units can fire while moving for 30s.",
		1, 9999.0, 999.0, 30, "global_fire_move", Color(1.0, 0.82, 0.38),
		{"once": true, "level3_move_speed_mult": 1.30})

	# Granmar
	_power("tyra_frost_mark", "Frost-Mark", "Marks a target to take +20% damage for 12s.",
		1, 60.0, 3.0, 12, "mark_damage_taken", Color(0.7, 0.86, 1.0))
	_power("aldorr_stonespeak_toll", "Stonespeak Toll", "Heals and empowers nearby Granmar units.",
		1, 90.0, 18.0, 40, "heal_buff_damage", Color(0.82, 0.9, 0.95))
	_power_extra("stone_avalanche", "Avalanche-Read", "Deals 300 damage and roots enemies in a 6m radius.",
		1, 120.0, 6.0, 300, "damage_root", Color(0.78, 0.9, 1.0),
		{"level2_magnitude": 450, "level3_magnitude": 450, "level2_radius": 8.0, "level3_radius": 8.0, "level3_once": true, "level3_blocker_duration": 8.0})

	# Pirust
	_power_extra("pip_spark_throw", "Spark-Throw", "Deals 80 splash damage in a 4m radius.",
		1, 60.0, 4.0, 80, "damage", Color(0.92, 0.58, 0.26),
		{"level2_magnitude": 120, "level3_magnitude": 120, "level3_mechanical_status": &"stun", "level3_mechanical_status_duration": 4.0})
	_power_extra("korrin_calibrate", "Calibrate", "Marks a nearby mechanical unit with repair shielding.",
		1, 90.0, 8.0, 12, "calibrate", Color(0.78, 0.58, 0.34),
		{"level2_magnitude": 16, "level3_magnitude": 16, "hero_damage_taken_mult": 0.5, "level3_attack_pierce_ratio": 0.5})
	_power_extra("brass_patent_strike", "Patent Strike", "Deals 250 line damage and disables enemy abilities for 6s.",
		1, 90.0, 18.0, 250, "strike_line", Color(0.88, 0.68, 0.34),
		{"status": &"ability_disable", "status_duration": 6.0, "line_width": 2.0, "level2_radius": 24.0, "level2_magnitude": 350, "no_level3_splash": true})
	_power_extra("brass_verdict", "Council's Verdict", "Pirust units gain counter-triangle immunity for 30s.",
		3, 9999.0, 999.0, 30, "brass_verdict", Color(0.92, 0.72, 0.38),
		{"once": true})

	# Houndar
	_power("roon_pack_howl", "Pack-Howl", "Nearby Houndar gain speed and damage.",
		1, 60.0, 16.0, 8, "buff_damage_speed", Color(0.82, 0.55, 0.30))
	_power("yarra_hollows_call", "Hollow's Call", "Heals and empowers nearby Houndar units.",
		1, 75.0, 14.0, 100, "heal_buff_damage", Color(0.76, 0.52, 0.30))
	_power("first_alpha_alpha_howl", "Alpha-Howl", "Nearby Houndar gain maximum pack pressure.",
		1, 100.0, 22.0, 12, "buff_damage_speed", Color(0.72, 0.44, 0.24))
	_power_extra("first_alpha_first_pack", "First Pack", "All Houndar gain pack pressure for 30s.",
		3, 9999.0, 999.0, 30, "first_pack", Color(0.9, 0.62, 0.34),
		{"once": true})


func _power(id: String, display: String, desc: String, level_required: int,
		cooldown: float, radius: float, magnitude: int, kind: String, color: Color) -> void:
	_power_extra(id, display, desc, level_required, cooldown, radius, magnitude, kind, color, {})


func _power_extra(id: String, display: String, desc: String, level_required: int,
		cooldown: float, radius: float, magnitude: int, kind: String, color: Color,
		extra: Dictionary) -> void:
	var data: Dictionary = {
		"id": StringName(id),
		"display_name": display,
		"description": desc,
		"level_required": level_required,
		"cooldown": cooldown,
		"radius": radius,
		"magnitude": magnitude,
		"kind": kind,
		"color": color
	}
	for key in extra.keys():
		data[key] = extra[key]
	powers[StringName(id)] = data


func power(id: StringName) -> Dictionary:
	return powers.get(id, {})


func faction_power(id: StringName) -> Dictionary:
	return faction_powers.get(id, {})


func faction_power_track(faction_id: StringName) -> Dictionary:
	var normalized: StringName = normalize_faction_id(faction_id)
	return (faction_power_tracks.get(normalized, {}) as Dictionary).duplicate(true)


func faction_power_ids(faction_id: StringName) -> Array[StringName]:
	var track: Dictionary = faction_power_track(faction_id)
	var out: Array[StringName] = []
	for raw in track.get("powers", []):
		out.append(StringName(String(raw)))
	return out


func faction_power_for_slot(faction_id: StringName, slot: int) -> StringName:
	var ids: Array[StringName] = faction_power_ids(faction_id)
	if slot < 0 or slot >= ids.size():
		return &""
	return ids[slot]


func _seed_faction_power_tracks() -> void:
	faction_powers.clear()
	faction_power_tracks.clear()
	_track(&"dardanor", "Dardanor Service Points", "ASP", [
		_fp(&"dardanor_heal_banner", "Heal Banner", 3, 45.0, "8m radius pulse heal at target point, +120 HP per friendly unit.", "heal_units", 8.0, 120),
		_fp(&"dardanor_reinforcements", "Reinforcements", 5, 90.0, "Spawns one Footguard squad of 4 at the human Keep instantly.", "summon_at_keep", 0.0, 0, {"unit_id": &"footguard", "count": 4}),
		_fp(&"dardanor_skies_clear", "Skies Clear", 6, 60.0, "Dispels enemy buffs in a 12m radius at target point.", "dispel_enemies", 12.0, 0),
		_fp(&"dardanor_strike_line", "Strike of the Line", 8, 60.0, "A targeted enemy hero takes 350 unmitigable damage.", "hero_damage", 12.0, 350),
		_fp(&"dardanor_march_templars", "March of the Templars", 18, 0.0, "Spawns 6 Sunward Templars at target point for 60s.", "summon_at_point", 0.0, 0, {"unit_id": &"sunward_templar", "count": 6, "lifetime": 60.0, "once": true}),
	])
	_track(&"mirgath", "Mirgath Tally", "HT", [
		_fp(&"mirgath_fire_pot", "Fire-Pot", 3, 40.0, "Throws a fire-pot at target point for 80 burn damage over 4s.", "damage_aoe", 6.0, 0, {"status": &"burn", "value": 20.0, "status_duration": 4.0}),
		_fp(&"mirgath_reaver_reinforce", "Reinforce: Reavers", 5, 75.0, "Spawns one Pit Reaver squad of 5 at the human Keep.", "summon_at_keep", 0.0, 0, {"unit_id": &"pit_reaver", "count": 5}),
		_fp(&"mirgath_whoop_up", "Whoop-Up", 6, 60.0, "Friendly Mirgath units in 16m gain Frenzy for 8s.", "ally_status", 16.0, 8, {"status": &"attack_speed_mult", "value": 1.5}),
		_fp(&"mirgath_bone_hex", "Bone-Hex", 9, 90.0, "Curses a target enemy for armor and speed loss.", "enemy_dual_status", 12.0, 12, {"status": &"damage_taken_mult", "value": 1.30, "status2": &"move_speed_mult", "value2": 0.80}),
		_fp(&"mirgath_war_council", "War-Council", 18, 0.0, "Spawns Khorga's regular war-council for 90s.", "summon_at_point", 0.0, 0, {"unit_id": &"pit_reaver", "count": 3, "extra_unit_id": &"bone_slinger", "extra_count": 3, "lifetime": 90.0, "once": true}),
	])
	_track(&"verdant", "Wyldwood Tally", "WT", [
		_fp(&"verdant_heartroot_sapling", "Heartroot Sapling", 3, 30.0, "Plants a tree prop at target point.", "spawn_tree", 0.0, 0),
		_fp(&"verdant_birdsong", "Birdsong", 5, 60.0, "Reveals a 30m fog patch for 20s.", "reveal", 30.0, 20),
		_fp(&"verdant_briar_snare", "Briar Snare", 6, 50.0, "Roots all enemies in 8m for 4s.", "enemy_status", 8.0, 4, {"status": &"root", "value": 1.0}),
		_fp(&"verdant_sap_surge", "Sap-Surge", 8, 60.0, "Heals all Verdant units within 14m for 200 HP.", "heal_units", 14.0, 200),
		_fp(&"verdant_greenheart_call", "Greenheart's Call", 18, 0.0, "Every nearby tree animates as a Walking Oak for 30s.", "walking_oaks", 9999.0, 30, {"once": true}),
	])
	_track(&"ashen", "Cinder Tally", "CT", [
		_fp(&"ashen_bound_light", "Bound-Light", 3, 40.0, "Heals Ashen units in 12m for 100 HP.", "heal_units", 12.0, 100),
		_fp(&"ashen_funeral_mist", "Funeral Mist", 5, 50.0, "Ashen units in a 14m fog bank gain armor.", "ally_status", 14.0, 12, {"status": &"damage_taken_mult", "value": 0.80}),
		_fp(&"ashen_reaping_surge", "Reaping Surge", 6, 60.0, "Ashen units gain wider Reaping pressure for 8s.", "ally_status", 9999.0, 8, {"status": &"reaping_surge", "value": 1.0}),
		_fp(&"ashen_ash_lash", "Ash-Lash", 8, 70.0, "A target enemy hero takes 250 damage and nearby Ashen heal.", "hero_damage_heal", 16.0, 250),
		_fp(&"ashen_mourning_end", "Mourning's End", 18, 0.0, "Revives recent Ashen dead as Husk Bearers at the Keep.", "summon_recent_deaths_at_keep", 0.0, 0, {"unit_id": &"husk_bearer", "death_window": 90.0, "once": true}),
	])
	_track(&"sahanar", "Caravan Tally", "CT", [
		_fp(&"sahanar_sun_mirror_signal", "Sun-Mirror Signal", 3, 30.0, "Reveals a 30m fog patch and slows enemy fire-rate.", "reveal_enemy_status", 30.0, 20, {"status": &"attack_speed_mult", "value": 0.80}),
		_fp(&"sahanar_caravan_reinforcement", "Caravan Reinforcement", 5, 60.0, "Spawns 4 Horse Archers at the Keep for 60s.", "summon_at_keep", 0.0, 0, {"unit_id": &"horse_archer", "count": 4, "lifetime": 60.0}),
		_fp(&"sahanar_sandstorm_front", "Sandstorm Front", 6, 50.0, "Enemies in a 16m front lose accuracy.", "enemy_status", 16.0, 10, {"status": &"attack_speed_mult", "value": 0.60}),
		_fp(&"sahanar_falcon_strike", "Falcon Strike", 8, 60.0, "Three falcons dive for 200 AoE damage.", "damage_aoe", 8.0, 200),
		_fp(&"sahanar_council_call", "Council-Call", 18, 0.0, "Faction-wide fire-while-moving for 30s.", "ally_status", 9999.0, 30, {"status": &"fire_while_moving", "value": 1.0, "once": true}),
	])
	_track(&"granmar", "Hearth Tally", "HT", [
		_fp(&"granmar_hearth_stoke", "Hearth-Stoke", 3, 35.0, "Heals Granmar units within 16m for 80 HP.", "heal_units", 16.0, 80),
		_fp(&"granmar_frost_wall", "Frost-Wall", 5, 60.0, "Spawns a temporary ice wall at target point.", "path_blocker", 7.0, 12),
		_fp(&"granmar_wolf_howl", "Wolf-Howl", 6, 50.0, "Tundra Wolfbacks gain damage and fear immunity.", "ally_status", 9999.0, 12, {"status": &"damage_mult", "value": 1.3}),
		_fp(&"granmar_avalanche_read", "Avalanche-Read", 8, 70.0, "Single-target ice column: 250 damage and root.", "damage_root", 6.0, 250),
		_fp(&"granmar_stonespeak_hold", "Stonespeak Hold", 18, 0.0, "All Granmar units gain Cold Endurance for 60s.", "ally_status", 9999.0, 60, {"status": &"regen", "value": 5.0, "once": true}),
	])
	_track(&"pirust", "Patent Tally", "PT", [
		_fp(&"pirust_forge_glow_lamp", "Forge-Glow Lamp", 3, 30.0, "Reveals a 25m fog patch for 30s; mechanical units inside gain +20% accuracy.", "reveal_mechanical_status", 25.0, 30, {"status": &"damage_mult", "value": 1.20}),
		_fp(&"pirust_sentry_drop", "Sentry Drop", 5, 60.0, "Deploys a watchtower-style turret instantly.", "sentry_drop", 0.0, 0),
		_fp(&"pirust_steam_burst", "Steam-Burst", 6, 50.0, "Stuns enemies in 8m for 3s.", "enemy_status", 8.0, 3, {"status": &"stun", "value": 1.0}),
		_fp(&"pirust_patent_strike", "Patent Strike", 8, 70.0, "Deals 250 line damage and disables enemy abilities for 6s.", "hero_damage", 12.0, 250,
			{"status": &"ability_disable", "status_duration": 6.0}),
		_fp(&"pirust_council_verdict", "Council's Verdict", 18, 0.0, "Full counter-triangle immunity faction-wide for 30s.", "ally_status", 9999.0, 30, {"status": &"counter_immunity", "value": 1.0, "once": true}),
	])
	_track(&"houndar", "Pack Tally", "PT", [
		_fp(&"houndar_pack_howl", "Pack-Howl", 3, 30.0, "Houndar in 18m gain speed and damage.", "ally_dual_status", 18.0, 8, {"status": &"move_speed_mult", "value": 1.25, "status2": &"damage_mult", "value2": 1.10}),
		_fp(&"houndar_reinforce_tooth", "Reinforce: Tooth", 5, 60.0, "Spawns 6 Tooth-and-claw at the Keep.", "summon_at_keep", 0.0, 0, {"unit_id": &"tooth_and_claw", "count": 6}),
		_fp(&"houndar_cull", "Cull", 6, 50.0, "Target takes +50% damage from Houndar.", "enemy_status", 12.0, 12, {"status": &"damage_taken_mult", "value": 1.50}),
		_fp(&"houndar_den_mark", "Den-Mark", 8, 70.0, "Houndar in 20m gain max Pack Bonus.", "ally_status", 20.0, 12, {"status": &"max_pack_bonus", "value": 1.0}),
		_fp(&"houndar_first_pack", "First Pack", 18, 0.0, "All Houndar gain max Pack Bonus for 30s.", "ally_status", 9999.0, 30, {"status": &"max_pack_bonus", "value": 1.0, "once": true}),
	])


func _fp(id: StringName, display: String, cost: int, cooldown: float, desc: String,
		kind: String, radius: float, magnitude: int, extra: Dictionary = {}) -> Dictionary:
	var data: Dictionary = {
		"id": id,
		"display_name": display,
		"cost": cost,
		"cooldown": cooldown,
		"description": desc,
		"kind": kind,
		"radius": radius,
		"magnitude": magnitude,
		"color": Color(0.92, 0.74, 0.30),
	}
	for key in extra.keys():
		data[key] = extra[key]
	return data


func _track(faction_id: StringName, points_name: String, abbrev: String, rows: Array) -> void:
	var ids: Array[StringName] = []
	for row in rows:
		var data: Dictionary = (row as Dictionary).duplicate(true)
		data["faction"] = faction_id
		var power_id: StringName = StringName(String(data.id))
		faction_powers[power_id] = data
		ids.append(power_id)
	faction_power_tracks[faction_id] = {
		"faction": faction_id,
		"points": points_name,
		"abbrev": abbrev,
		"cap": 20,
		"passive_seconds": 30.0,
		"powers": ids,
	}


# Powers granted by a hero unit_id. Returned in unlock order.
func powers_for_hero(hero_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	match normalize_unit_id(hero_id):
		&"captain_lieutenant":
			out = [&"heal_aura", &"smite"]
		&"kazran":
			out = [&"bloodlust", &"hellfire"]
		&"sila_heartwarden":
			out = [&"grove_mend", &"root_smite"]
		&"zeb_caretaker":
			out = [&"cinder_mend", &"ash_burst"]
		&"aman_vizier":
			out = [&"caravan_rush", &"sunstrike"]
		&"vrenn_jarl":
			out = [&"rune_guard", &"icebreaker"]
		&"ilta_foundress":
			out = [&"field_repair", &"brass_blast"]
		&"vona_packmother":
			out = [&"pack_howl", &"clawstorm"]
		&"lance_orin":
			out = [&"orin_far_sight", &"orin_spurred_charge"]
		&"marshal_theoda":
			out = [&"theoda_rally_line"]
		&"commander_bevan":
			out = [&"bevan_civic_light", &"bevan_march_templars"]
		&"drogan_quickfoot":
			out = [&"drogan_kill_cry"]
		&"vela_threnn":
			out = [&"vela_throat_strike"]
		&"khorga_marshal":
			out = [&"khorga_howl_brand", &"khorga_war_council"]
		&"pen_brightleaf":
			out = [&"pen_whistle"]
		&"master_oran":
			out = [&"oran_sap_surge"]
		&"green_marshal":
			out = [&"green_wyldwood", &"greenheart_call"]
		&"mira_lampbearer":
			out = [&"mira_bound_light"]
		&"praetor_lemnos":
			out = [&"praetor_bound_pact"]
		&"unspeaker":
			out = [&"unspeaker_ash_voice", &"unspeaker_mourning_end"]
		&"sela_courier":
			out = [&"sela_skybell"]
		&"house_thend":
			out = [&"thend_falcon_sweep"]
		&"the_sun_chair":
			out = [&"sun_chair_council_call"]
		&"tyra_runner":
			out = [&"tyra_frost_mark"]
		&"aldorr_keeper":
			out = [&"aldorr_stonespeak_toll"]
		&"stone_speaker":
			out = [&"stone_avalanche"]
		&"pip_apprentice":
			out = [&"pip_spark_throw"]
		&"master_korrin":
			out = [&"korrin_calibrate"]
		&"the_brass_judge":
			out = [&"brass_patent_strike", &"brass_verdict"]
		&"roon_pup":
			out = [&"roon_pack_howl"]
		&"elder_yarra":
			out = [&"yarra_hollows_call"]
		&"the_first_alpha":
			out = [&"first_alpha_alpha_howl", &"first_alpha_first_pack"]
	return out


func hero_xp_to_next(level: int) -> int:
	# Returns XP needed to reach (level+1) from level. -1 if already max.
	if level >= HERO_MAX_LEVEL:
		return -1
	if level < 1 or level >= HERO_XP_THRESHOLDS.size():
		return -1
	# threshold for *next* level
	var next_idx: int = level  # HERO_XP_THRESHOLDS[level] gives cumulative XP for level+1
	if next_idx >= HERO_XP_THRESHOLDS.size():
		return -1
	return int(HERO_XP_THRESHOLDS[next_idx])
