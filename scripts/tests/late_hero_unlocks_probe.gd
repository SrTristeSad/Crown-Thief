extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _faction_db: Variant = null

const HERO_UNLOCK_CASES: Array = [
	{"faction": &"dardanor", "core": &"captain_lieutenant", "cheap": &"lance_orin", "cheap_req": &"stable", "late": &"marshal_theoda", "ultimate": &"commander_bevan", "sig_req": &"sanctified_barracks", "tier3_tower": true},
	{"faction": &"mirgath", "core": &"kazran", "cheap": &"drogan_quickfoot", "cheap_req": &"barracks", "late": &"vela_threnn", "ultimate": &"khorga_marshal", "sig_req": &"bone_forge", "tower_count": 2},
	{"faction": &"verdant", "core": &"sila_heartwarden", "cheap": &"pen_brightleaf", "cheap_req": &"archery", "late": &"master_oran", "ultimate": &"green_marshal", "sig_req": &"greenheart_chapel", "tower_count": 2},
	{"faction": &"ashen", "core": &"zeb_caretaker", "cheap": &"mira_lampbearer", "cheap_req": &"barracks", "late": &"praetor_lemnos", "ultimate": &"unspeaker", "sig_req": &"crypt_reliquary", "tower_count": 2},
	{"faction": &"sahanar", "core": &"aman_vizier", "cheap": &"sela_courier", "cheap_req": &"stable", "late": &"house_thend", "ultimate": &"the_sun_chair", "sig_req": &"wind_stables", "tower_count": 2},
	{"faction": &"granmar", "core": &"vrenn_jarl", "cheap": &"tyra_runner", "cheap_req": &"barracks", "late": &"aldorr_keeper", "ultimate": &"stone_speaker", "sig_req": &"runeforge_hall", "tower_count": 2},
	{"faction": &"pirust", "core": &"ilta_foundress", "cheap": &"pip_apprentice", "cheap_req": &"barracks", "late": &"master_korrin", "ultimate": &"the_brass_judge", "sig_req": &"steamworks", "tower_count": 2},
	{"faction": &"houndar", "core": &"vona_packmother", "cheap": &"roon_pup", "cheap_req": &"stable", "late": &"elder_yarra", "ultimate": &"the_first_alpha", "sig_req": &"den_of_elders", "tower_count": 2},
]


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_faction_db = get_tree().root.get_node("/root/FactionDB")
	_expect_all_roster_heroes_implemented()
	_expect_keep_lists_every_hero()
	_expect_doc_requirement_data()
	_expect_doc_unlock_requirements()
	_finish()


func _expect_all_roster_heroes_implemented() -> void:
	for faction_id: StringName in FactionCatalog.faction_ids():
		var heroes: Array[StringName] = _hero_ids_for_faction(faction_id)
		_expect(heroes.size() == 4, "%s has four documented heroes" % String(faction_id))
		for uid: StringName in heroes:
			var data: Dictionary = _faction_db.unit(uid)
			_expect(not data.is_empty(), "%s hero has runtime unit data" % String(uid))
			_expect(bool(data.get("implemented", false)), "%s hero is marked implemented" % String(uid))
			_expect(StringName(data.get("archetype", &"")) == _faction_db.ARCH_HERO, "%s is a hero archetype" % String(uid))


func _expect_keep_lists_every_hero() -> void:
	for faction_id: StringName in FactionCatalog.faction_ids():
		var options: Array[StringName] = _faction_db.producer_units(faction_id, &"keep")
		for uid: StringName in _hero_ids_for_faction(faction_id):
			_expect(options.has(uid), "%s Keep exposes %s for training" % [String(faction_id), String(uid)])


func _expect_doc_requirement_data() -> void:
	for raw_case in HERO_UNLOCK_CASES:
		var entry: Dictionary = raw_case
		var core_id: StringName = entry.core
		var cheap_id: StringName = entry.cheap
		var late_id: StringName = entry.late
		var ultimate_id: StringName = entry.ultimate
		var cheap_req: StringName = entry.cheap_req
		var sig_req: StringName = entry.sig_req

		_expect(_faction_db.unit_required_building(core_id) == &"", "%s core hero has no building gate" % String(core_id))
		_expect(_faction_db.unit_required_building(cheap_id) == cheap_req, "%s cheap hero carries documented gate" % String(cheap_id))
		_expect(_faction_db.unit_required_building(late_id) == sig_req, "%s late hero carries upgraded producer gate" % String(late_id))
		_expect(_faction_db.unit_required_building(ultimate_id) == sig_req, "%s ultimate hero carries upgraded producer gate" % String(ultimate_id))

		var ultimate_data: Dictionary = _faction_db.unit(ultimate_id)
		if bool(entry.get("tier3_tower", false)):
			_expect(int(ultimate_data.get("requires_tier3_towers", 0)) == 1, "%s requires a Tier 3 watchtower" % String(ultimate_id))
			_expect(int(ultimate_data.get("requires_towers", 0)) == 0, "%s does not also require generic towers" % String(ultimate_id))
		else:
			var needed: int = int(entry.get("tower_count", 0))
			_expect(int(ultimate_data.get("requires_towers", 0)) == needed, "%s requires documented watchtower count" % String(ultimate_id))
			_expect(int(ultimate_data.get("requires_tier3_towers", 0)) == 0, "%s does not require a Tier 3 watchtower" % String(ultimate_id))
		var requirement_labels: Array[String] = _faction_db.unit_unlock_requirements(ultimate_id)
		_expect(not requirement_labels.is_empty(), "%s exposes tooltip unlock requirements" % String(ultimate_id))
		_expect(", ".join(requirement_labels).find("Watchtower") >= 0, "%s tooltip mentions watchtower gate" % String(ultimate_id))


func _expect_doc_unlock_requirements() -> void:
	for raw_case in HERO_UNLOCK_CASES:
		var entry: Dictionary = raw_case
		var world := _new_world(StringName(entry.faction), 5000)
		var keep: Building = _spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
		var core_id: StringName = entry.core
		var cheap_id: StringName = entry.cheap
		var late_id: StringName = entry.late
		var ultimate_id: StringName = entry.ultimate
		var cheap_req: StringName = entry.cheap_req
		var sig_req: StringName = entry.sig_req

		_expect(_faction_db.unit_unlocked(GameState.TEAM_KINGDOM, core_id), "%s core hero starts unlocked" % String(core_id))
		_expect(not _faction_db.unit_unlocked(GameState.TEAM_KINGDOM, cheap_id), "%s cheap hero starts locked" % String(cheap_id))
		_expect(not _faction_db.unit_unlocked(GameState.TEAM_KINGDOM, late_id), "%s late hero starts locked" % String(late_id))
		_expect(not _faction_db.unit_unlocked(GameState.TEAM_KINGDOM, ultimate_id), "%s ultimate hero starts locked" % String(ultimate_id))

		_expect(not keep.enqueue_unit(cheap_id), "%s cannot train before %s" % [String(cheap_id), String(cheap_req)])
		var cheap_req_building: Building = _spawn_building(world, cheap_req, GameState.TEAM_KINGDOM, Vector3(5, 0, 0))
		_expect(_faction_db.unit_unlocked(GameState.TEAM_KINGDOM, cheap_id), "%s unlocks after %s" % [String(cheap_id), String(cheap_req)])
		_expect(not cheap_req_building.enqueue_unit(cheap_id), "%s cannot train from its unlock building" % String(cheap_id))
		_expect(keep.enqueue_unit(cheap_id), "%s trains from Keep after its documented unlock" % String(cheap_id))

		_expect(not _faction_db.unit_unlocked(GameState.TEAM_KINGDOM, late_id), "%s waits for upgraded producer" % String(late_id))
		var sig_req_building: Building = _spawn_building(world, sig_req, GameState.TEAM_KINGDOM, Vector3(10, 0, 0))
		_expect(_faction_db.unit_unlocked(GameState.TEAM_KINGDOM, late_id), "%s unlocks after %s" % [String(late_id), String(sig_req)])
		_expect(not sig_req_building.enqueue_unit(late_id), "%s cannot train from its upgraded unlock building" % String(late_id))
		_expect(keep.enqueue_unit(late_id), "%s trains after upgraded producer" % String(late_id))

		_expect(not _faction_db.unit_unlocked(GameState.TEAM_KINGDOM, ultimate_id), "%s still waits for tower requirement" % String(ultimate_id))
		if bool(entry.get("tier3_tower", false)):
			var tower: Building = _spawn_building(world, &"tower", GameState.TEAM_KINGDOM, Vector3(15, 0, 0))
			tower.tier = 3
			_expect(_faction_db.unit_unlocked(GameState.TEAM_KINGDOM, ultimate_id), "%s unlocks with a Tier 3 watchtower" % String(ultimate_id))
		else:
			var needed: int = int(entry.get("tower_count", 0))
			for i in range(needed):
				_spawn_building(world, &"tower", GameState.TEAM_KINGDOM, Vector3(15 + i * 4, 0, 0))
			_expect(_faction_db.unit_unlocked(GameState.TEAM_KINGDOM, ultimate_id), "%s unlocks with %d watchtowers" % [String(ultimate_id), needed])
		_expect(keep.enqueue_unit(ultimate_id), "%s trains after all documented requirements" % String(ultimate_id))
		_free_world(world)


func _hero_ids_for_faction(faction_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for uid: StringName in FactionCatalog.roster_unit_ids(faction_id):
		var data: Dictionary = _faction_db.unit(uid)
		if data.get("archetype", &"") == _faction_db.ARCH_HERO:
			out.append(uid)
	return out


func _new_world(human_faction: StringName, gold: int) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, gold)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", gold)
	var world := Node3D.new()
	get_tree().root.add_child(world)
	return world


func _spawn_building(parent: Node, building_id: StringName, team: int, pos: Vector3) -> Building:
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var building: Building = BuildingScript.new()
	building.setup(building_id, team, true)
	parent.add_child(building)
	building.global_position = pos
	return building


func _free_world(world: Node) -> void:
	if world != null and is_instance_valid(world):
		world.free()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] late hero unlocks probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
