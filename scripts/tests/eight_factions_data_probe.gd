extends SceneTree

var _failures: PackedStringArray = []
var _faction_db: Variant = null

const REQUIRED_FACTIONS: Dictionary = {
	&"dardanor": {
		"display": "Dardanor",
		"capital": "Ulpian",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
	&"mirgath": {
		"display": "Mirgath",
		"capital": "Daorson",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
	&"verdant": {
		"display": "Verdant",
		"capital": "Lothenor",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
	&"ashen": {
		"display": "Ashen",
		"capital": "Velkun",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
	&"sahanar": {
		"display": "Sahanar",
		"capital": "Idrisar",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
	&"granmar": {
		"display": "Granmar",
		"capital": "Edorath",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
	&"pirust": {
		"display": "Pirust",
		"capital": "Skadar",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
	&"houndar": {
		"display": "Houndar",
		"capital": "Maugrad",
		"archetypes": [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
	},
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_faction_db = root.get_node("/root/FactionDB")
	for faction_id: StringName in REQUIRED_FACTIONS.keys():
		_expect_playable_faction(faction_id, REQUIRED_FACTIONS[faction_id])
		_expect_producer_roster(faction_id)
		_expect_core_hero_powers(faction_id)

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return

	print("[PASS] eight factions data probe")
	quit(0)


func _expect_playable_faction(faction_id: StringName, expected: Dictionary) -> void:
	var faction: Dictionary = _faction_db.faction(faction_id)
	_expect(not faction.is_empty(), "%s faction exists" % String(faction_id))
	if faction.is_empty():
		return
	_expect(faction.get("display_name", "") == expected.display, "%s display name matches docs" % String(faction_id))
	_expect(faction.get("capital", "") == expected.capital, "%s capital matches docs" % String(faction_id))
	var unit_ids: Array = faction.get("unit_ids", [])
	_expect(unit_ids.size() >= expected.archetypes.size(), "%s has at least one unit per core archetype" % String(faction_id))
	for archetype: StringName in expected.archetypes:
		var matches: Array[StringName] = []
		for uid in unit_ids:
			var unit_data: Dictionary = _faction_db.unit(uid)
			if unit_data.get("archetype", &"") == archetype:
				matches.append(uid)
				_expect(unit_data.get("faction", &"") == faction_id, "%s unit %s belongs to its faction" % [String(faction_id), String(uid)])
				_expect(not String(unit_data.get("display_name", "")).is_empty(), "%s unit %s has display text" % [String(faction_id), String(uid)])
				_expect(int(unit_data.get("hp", 0)) > 0, "%s unit %s has hp" % [String(faction_id), String(uid)])
		_expect(not matches.is_empty(), "%s has %s unit" % [String(faction_id), String(archetype)])


func _expect_producer_roster(faction_id: StringName) -> void:
	var keep_units: Array[StringName] = _faction_db.producer_units(faction_id, &"keep")
	var barracks_units: Array[StringName] = _faction_db.producer_units(faction_id, &"barracks")
	var archery_units: Array[StringName] = _faction_db.producer_units(faction_id, &"archery")
	var stable_units: Array[StringName] = _faction_db.producer_units(faction_id, &"stable")

	_expect(_has_archetype(keep_units, &"builder"), "%s Keep trains builder" % String(faction_id))
	_expect(_has_archetype(keep_units, &"hero"), "%s Keep trains hero" % String(faction_id))
	_expect(_has_archetype(barracks_units, &"melee"), "%s Barracks trains melee" % String(faction_id))
	_expect(_has_archetype(archery_units, &"ranged"), "%s Archery trains ranged" % String(faction_id))
	_expect(_has_archetype(stable_units, &"cavalry"), "%s Stable trains cavalry" % String(faction_id))


func _has_archetype(unit_ids: Array[StringName], archetype: StringName) -> bool:
	for uid: StringName in unit_ids:
		if _faction_db.unit(uid).get("archetype", &"") == archetype:
			return true
	return false


func _expect_core_hero_powers(faction_id: StringName) -> void:
	var keep_units: Array[StringName] = _faction_db.producer_units(faction_id, &"keep")
	for uid: StringName in keep_units:
		var unit_data: Dictionary = _faction_db.unit(uid)
		if unit_data.get("archetype", &"") != &"hero":
			continue
		var power_ids: Array[StringName] = _faction_db.powers_for_hero(uid)
		_expect(power_ids.size() == 2, "%s core hero %s has two powers" % [String(faction_id), String(uid)])
		for power_id: StringName in power_ids:
			_expect(not _faction_db.power(power_id).is_empty(), "%s hero power %s exists" % [String(uid), String(power_id)])
		return
	_expect(false, "%s has a core hero in Keep roster" % String(faction_id))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
