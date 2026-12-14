extends SceneTree

var _failures: PackedStringArray = []
var _catalog: GDScript

const EXPECTED_IDS: Array[StringName] = [
	&"dardanor",
	&"mirgath",
	&"verdant",
	&"ashen",
	&"sahanar",
	&"granmar",
	&"pirust",
	&"houndar",
]

const REQUIRED_FACTION_FIELDS: Array[String] = [
	"id",
	"display_name",
	"short_name",
	"capital",
	"motto",
	"field",
	"charge",
	"accent",
	"glyph",
	"silhouette",
	"ethos",
	"signature",
	"trait",
	"stats",
	"leitmotif",
	"unit_ids",
	"starting_gold",
]

const REQUIRED_UNIT_FIELDS: Array[String] = [
	"id",
	"display_name",
	"faction",
	"archetype",
	"role",
	"role_text",
	"tier",
	"slot",
	"cost",
	"train_time",
	"hp",
	"damage",
	"attack_range",
	"attack_cooldown",
	"move_speed",
	"color",
	"can_build",
	"requires",
	"tooltip",
	"ai_weight",
	"implemented",
	"mounted_visual",
]

const CORE_ARCHETYPES: Array[StringName] = [&"builder", &"melee", &"ranged", &"cavalry", &"hero"]
const STAT_KEYS: Array[String] = ["economy", "infantry", "cavalry", "ranged", "magic", "special"]
const DOCUMENTED_STAT_TARGETS: Dictionary = {
	&"dardanor": {
		&"mason": {"cost": 50, "hp": 80, "damage": 0, "move_speed": 5.0, "attack_range": 0.0, "attack_cooldown": 1.0},
		&"footguard": {"cost": 60, "hp": 75, "damage": 10, "move_speed": 4.5, "attack_range": 1.6, "attack_cooldown": 1.1},
		&"longbow_marshal": {"cost": 35, "hp": 55, "damage": 14, "move_speed": 4.0, "attack_range": 11.5, "attack_cooldown": 1.6},
		&"lance_knight": {"cost": 110, "hp": 180, "damage": 16, "move_speed": 7.0, "attack_range": 1.8, "attack_cooldown": 1.4},
		&"lance_orin": {"cost": 200, "hp": 220, "damage": 14, "move_speed": 8.0, "attack_range": 1.5, "attack_cooldown": 1.2},
		&"captain_lieutenant": {"cost": 450, "hp": 400, "damage": 30, "move_speed": 5.0, "attack_range": 2.0, "attack_cooldown": 1.2},
		&"marshal_theoda": {"cost": 700, "hp": 480, "damage": 36, "move_speed": 6.5, "attack_range": 2.0, "attack_cooldown": 1.3},
		&"commander_bevan": {"cost": 1100, "hp": 620, "damage": 44, "move_speed": 4.5, "attack_range": 2.2, "attack_cooldown": 1.4},
		&"sunward_templar": {"cost": 420, "hp": 300, "damage": 30, "move_speed": 4.6, "attack_range": 1.8, "attack_cooldown": 1.4},
	},
	&"verdant": {
		&"grovekeeper": {"cost": 55, "hp": 90, "damage": 0, "move_speed": 5.2, "attack_range": 0.0, "attack_cooldown": 1.0},
		&"thornblade": {"cost": 55, "hp": 60, "damage": 10, "move_speed": 5.0, "attack_range": 1.5, "attack_cooldown": 1.1},
		&"briar_caster": {"cost": 40, "hp": 75, "damage": 12, "move_speed": 4.5, "attack_range": 8.0, "attack_cooldown": 1.2},
		&"stagrider": {"cost": 100, "hp": 150, "damage": 14, "move_speed": 7.5, "attack_range": 1.7, "attack_cooldown": 1.3},
		&"pen_brightleaf": {"cost": 200, "hp": 220, "damage": 16, "move_speed": 7.0, "attack_range": 1.6, "attack_cooldown": 1.0},
		&"sila_heartwarden": {"cost": 480, "hp": 380, "damage": 28, "move_speed": 5.0, "attack_range": 2.0, "attack_cooldown": 1.2},
		&"master_oran": {"cost": 720, "hp": 460, "damage": 30, "move_speed": 5.0, "attack_range": 2.0, "attack_cooldown": 1.3},
		&"green_marshal": {"cost": 1100, "hp": 600, "damage": 44, "move_speed": 4.8, "attack_range": 2.4, "attack_cooldown": 1.5},
		&"thornwoven_hunter": {"cost": 460, "hp": 240, "damage": 32, "move_speed": 4.2, "attack_range": 13.0, "attack_cooldown": 1.7},
	},
	&"pirust": {
		&"cog_tinker": {"cost": 90, "hp": 90, "damage": 4, "move_speed": 4.5, "attack_range": 1.4, "attack_cooldown": 1.4},
		&"hammerwright": {"cost": 100, "hp": 110, "damage": 14, "move_speed": 4.0, "attack_range": 1.6, "attack_cooldown": 1.4},
		&"crank_bowyer": {"cost": 85, "hp": 75, "damage": 28, "move_speed": 4.0, "attack_range": 13.0, "attack_cooldown": 2.4},
		&"steam_walker": {"cost": 200, "hp": 240, "damage": 24, "move_speed": 5.0, "attack_range": 1.6, "attack_cooldown": 1.6},
		&"pip_apprentice": {"cost": 220, "hp": 200, "damage": 12, "move_speed": 6.0, "attack_range": 8.0, "attack_cooldown": 1.2},
		&"ilta_foundress": {"cost": 540, "hp": 380, "damage": 30, "move_speed": 5.0, "attack_range": 1.8, "attack_cooldown": 1.3},
		&"master_korrin": {"cost": 800, "hp": 460, "damage": 32, "move_speed": 4.5, "attack_range": 1.8, "attack_cooldown": 1.4},
		&"the_brass_judge": {"cost": 1200, "hp": 540, "damage": 38, "move_speed": 4.5, "attack_range": 2.0, "attack_cooldown": 1.5},
		&"brassguard": {"cost": 540, "hp": 280, "damage": 30, "move_speed": 3.5, "attack_range": 1.6, "attack_cooldown": 1.8},
	},
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_catalog = load("res://scripts/data/faction_catalog.gd")
	_expect(_catalog != null, "FactionCatalog loads")
	if _catalog == null:
		quit(1)
		return

	_expect_ids_match()
	_expect_aliases()
	_expect_unit_aliases()
	_expect_faction_entries()
	_expect_unit_entries()
	_expect_documented_stat_targets()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return

	print("[PASS] faction catalog integrity probe")
	quit(0)


func _expect_ids_match() -> void:
	var ids: Array[StringName] = _catalog.faction_ids()
	_expect(ids == EXPECTED_IDS, "FactionCatalog order is the canonical Eight order")
	var entries: Array[Dictionary] = _catalog.faction_entries()
	_expect(entries.size() == EXPECTED_IDS.size(), "FactionCatalog returns one entry per faction id")
	var fmap: Dictionary = _catalog.faction_map()
	_expect(fmap.keys().size() == EXPECTED_IDS.size(), "FactionCatalog faction_map has exactly eight canonical keys")


func _expect_aliases() -> void:
	# Canonical ids should pass through normalize unchanged.
	_expect(_catalog.normalize_faction_id(&"verdant") == &"verdant", "canonical faction id stays stable")
	_expect(_catalog.normalize_faction_id(&"kingdom") == &"dardanor", "old kingdom id maps to Dardanor")
	_expect(_catalog.normalize_faction_id(&"argent") == &"dardanor", "legacy argent id maps to Dardanor")
	_expect(_catalog.normalize_faction_id(&"horde") == &"mirgath", "legacy horde id maps to Mirgath")
	_expect(_catalog.normalize_faction_id(&"iron") == &"mirgath", "legacy iron id maps to Mirgath")
	_expect(_catalog.normalize_faction_id(&"sandstrider_caliphate") == &"sahanar", "legacy sandstrider_caliphate id maps to Sahanar")
	_expect(_catalog.normalize_faction_id(&"frostbound_kin") == &"granmar", "legacy frostbound_kin id maps to Granmar")
	_expect(_catalog.normalize_faction_id(&"bronzeworks_guild") == &"pirust", "legacy bronzeworks_guild id maps to Pirust")
	_expect(_catalog.normalize_faction_id(&"hollowkin_clans") == &"houndar", "legacy hollowkin_clans id maps to Houndar")


func _expect_unit_aliases() -> void:
	# Canonical unit ids should pass through normalize unchanged.
	_expect(_catalog.normalize_unit_id(&"mason") == &"mason", "canonical Mason unit id stays stable")
	_expect(_catalog.normalize_unit_id(&"footguard") == &"footguard", "canonical Footguard unit id stays stable")


func _expect_faction_entries() -> void:
	var seen_display: Dictionary = {}
	for id: StringName in EXPECTED_IDS:
		var faction: Dictionary = _catalog.faction(id)
		_expect(not faction.is_empty(), "%s faction exists" % String(id))
		if faction.is_empty():
			continue
		for field: String in REQUIRED_FACTION_FIELDS:
			_expect(faction.has(field), "%s has faction field %s" % [String(id), field])
		_expect(faction.id == id, "%s id is canonical" % String(id))
		_expect(not seen_display.has(faction.display_name), "%s display name is unique" % String(id))
		seen_display[faction.display_name] = true
		_expect(_valid_hex(String(faction.field)), "%s field color is valid hex" % String(id))
		_expect(_valid_hex(String(faction.charge)), "%s charge color is valid hex" % String(id))
		_expect(_valid_hex(String(faction.accent)), "%s accent color is valid hex" % String(id))
		_expect(int(faction.starting_gold) >= 0, "%s starting gold is non-negative" % String(id))
		_expect((faction.unit_ids as Array).size() >= CORE_ARCHETYPES.size(), "%s has enough unit ids for core roster" % String(id))
		_expect_stats(id, faction.stats)


func _expect_stats(faction_id: StringName, stats: Dictionary) -> void:
	for key: String in STAT_KEYS:
		_expect(stats.has(key), "%s has stat %s" % [String(faction_id), key])
		var value: int = int(stats.get(key, -1))
		_expect(value >= 0 and value <= 5, "%s stat %s is in 0..5" % [String(faction_id), key])


func _expect_unit_entries() -> void:
	var units: Dictionary = _catalog.unit_definitions()
	var seen_ids: Dictionary = {}
	for uid: StringName in units.keys():
		_expect(not seen_ids.has(uid), "unit id %s is unique" % String(uid))
		seen_ids[uid] = true
		var unit_data: Dictionary = units[uid]
		for field: String in REQUIRED_UNIT_FIELDS:
			_expect(unit_data.has(field), "%s has unit field %s" % [String(uid), field])
		_expect(unit_data.id == uid, "%s unit id matches dictionary key" % String(uid))
		_expect(EXPECTED_IDS.has(unit_data.faction), "%s belongs to a canonical faction" % String(uid))
		_expect(CORE_ARCHETYPES.has(unit_data.archetype), "%s has a supported archetype" % String(uid))
		_expect(unit_data.role == unit_data.archetype, "%s role mirrors archetype for V1" % String(uid))
		_expect(unit_data.color is Color, "%s model color is parsed for runtime use" % String(uid))
		_expect(int(unit_data.tier) >= 1 and int(unit_data.tier) <= 3, "%s tier is in 1..3" % String(uid))
		_expect(int(unit_data.hp) > 0, "%s hp is positive" % String(uid))
		_expect(float(unit_data.train_time) >= 0.0, "%s train time is non-negative" % String(uid))
		_expect(float(unit_data.ai_weight) >= 0.0, "%s ai weight is non-negative" % String(uid))

	for faction_id: StringName in EXPECTED_IDS:
		_expect_roster(faction_id, _catalog.faction(faction_id), units)


func _expect_roster(faction_id: StringName, faction: Dictionary, units: Dictionary) -> void:
	var counts: Dictionary = {}
	for archetype: StringName in CORE_ARCHETYPES:
		counts[archetype] = 0
	for uid in faction.unit_ids:
		_expect(units.has(uid), "%s roster unit %s exists" % [String(faction_id), String(uid)])
		if not units.has(uid):
			continue
		var unit_data: Dictionary = units[uid]
		_expect(unit_data.faction == faction_id, "%s roster unit %s belongs to the same faction" % [String(faction_id), String(uid)])
		_expect(bool(unit_data.implemented), "%s core roster unit %s is marked implemented" % [String(faction_id), String(uid)])
		counts[unit_data.archetype] = int(counts.get(unit_data.archetype, 0)) + 1
	for archetype: StringName in CORE_ARCHETYPES:
		_expect(int(counts[archetype]) == 1, "%s has exactly one %s core unit" % [String(faction_id), String(archetype)])


func _expect_documented_stat_targets() -> void:
	var units: Dictionary = _catalog.unit_definitions()
	for faction_id: StringName in DOCUMENTED_STAT_TARGETS.keys():
		var targets: Dictionary = DOCUMENTED_STAT_TARGETS[faction_id]
		for uid: StringName in targets.keys():
			_expect(units.has(uid), "%s stat target unit exists: %s" % [String(faction_id), String(uid)])
			if not units.has(uid):
				continue
			var unit_data: Dictionary = units[uid]
			var expected: Dictionary = targets[uid]
			for key: String in expected.keys():
				var expected_value: Variant = expected[key]
				_expect(unit_data.has(key), "%s has documented stat %s" % [String(uid), key])
				if not unit_data.has(key):
					continue
				if expected_value is float:
					_expect(is_equal_approx(float(unit_data[key]), float(expected_value)),
						"%s %s follows %s docs" % [String(uid), key, String(faction_id)])
				else:
					_expect(int(unit_data[key]) == int(expected_value),
						"%s %s follows %s docs" % [String(uid), key, String(faction_id)])


func _valid_hex(value: String) -> bool:
	if value.length() != 7 or not value.begins_with("#"):
		return false
	for i in range(1, value.length()):
		var c: String = value.substr(i, 1).to_lower()
		if not ((c >= "0" and c <= "9") or (c >= "a" and c <= "f")):
			return false
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
