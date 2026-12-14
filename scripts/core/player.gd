extends RefCounted
class_name Player
## Per-player state: team, kind (human/AI), faction, gold, owned buildings/units.

var team: int = 0
var kind: int = 0           # GameState.HUMAN or GameState.AI
var faction_id: StringName = &""
var gold: int = 0
var buildings: Array = []   # Array of Building nodes
var units: Array = []       # Array of Unit nodes
var researched_techs: Dictionary = {}  # tech_id:StringName -> true
# Fallen heroes awaiting their return at the Keep. JSON-safe entries:
# {"unit_id": String, "level": int, "xp": int, "time_left": float}
var pending_hero_respawns: Array[Dictionary] = []


func add_building(b: Object) -> void:
	if not buildings.has(b):
		buildings.append(b)


func remove_building(b: Object) -> void:
	buildings.erase(b)


func add_unit(u: Object) -> void:
	if not units.has(u):
		units.append(u)
		var combat_unit: bool = true
		if u != null and is_instance_valid(u):
			if u.has_meta("temporary_summon") or u.has_meta("mirage_decoy"):
				combat_unit = false
			elif u.has_method("can_build") and u.can_build():
				combat_unit = false
			elif "data" in u:
				var data_value: Variant = u.get("data")
				if data_value is Dictionary:
					var unit_data: Dictionary = data_value as Dictionary
					combat_unit = not bool(unit_data.get("can_build", false))
		GameState.record_unit_spawned(team, combat_unit)


func remove_unit(u: Object) -> void:
	units.erase(u)


func has_researched_tech(tech_id: StringName) -> bool:
	return researched_techs.has(tech_id)


func add_researched_tech(tech_id: StringName) -> void:
	researched_techs[tech_id] = true


func researched_tech_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for tech_id in researched_techs.keys():
		out.append(StringName(tech_id))
	return out


func has_keep() -> bool:
	for b in buildings:
		if not is_instance_valid(b):
			continue
		if b.has_method("is_keep") and b.is_keep():
			return true
	return false


func army_strength() -> int:
	var total := 0
	for u in units:
		if is_instance_valid(u) and u.has_method("get_cost"):
			total += u.get_cost()
	return total


func count_buildings_of(building_id: StringName) -> int:
	var n := 0
	for b in buildings:
		if not is_instance_valid(b) or not b.has_method("get_building_id"):
			continue
		if FactionDB.building_satisfies_requirement(b.get_building_id(), building_id):
			n += 1
	return n


func count_finished_buildings_of(building_id: StringName) -> int:
	var n := 0
	for b in buildings:
		if not is_instance_valid(b):
			continue
		if "dead" in b and b.dead:
			continue
		if "under_construction" in b and b.under_construction:
			continue
		if b.has_method("get_building_id") and FactionDB.building_satisfies_requirement(b.get_building_id(), building_id):
			n += 1
	return n


func has_finished_building(building_id: StringName) -> bool:
	for b in buildings:
		if not is_instance_valid(b):
			continue
		if "dead" in b and b.dead:
			continue
		if "under_construction" in b and b.under_construction:
			continue
		if b.has_method("get_building_id") and FactionDB.building_satisfies_requirement(b.get_building_id(), building_id):
			return true
	return false
