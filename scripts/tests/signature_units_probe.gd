extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _faction_db: Variant = null

const EXPECTED: Dictionary = {
	&"dardanor": {
		"base": &"barracks",
		"upgrade": &"sanctified_barracks",
		"display": "Sanctified Barracks",
		"signature": &"sunward_templar",
	},
	&"mirgath": {
		"base": &"barracks",
		"upgrade": &"bone_forge",
		"display": "Bone Forge",
		"signature": &"skullpaint",
	},
	&"verdant": {
		"base": &"archery",
		"upgrade": &"greenheart_chapel",
		"display": "Greenheart Chapel",
		"signature": &"thornwoven_hunter",
	},
	&"ashen": {
		"base": &"barracks",
		"upgrade": &"crypt_reliquary",
		"display": "Crypt Reliquary",
		"signature": &"bone_reaver",
	},
	&"sahanar": {
		"base": &"stable",
		"upgrade": &"wind_stables",
		"display": "Wind Stables",
		"signature": &"falcon_rider",
	},
	&"granmar": {
		"base": &"barracks",
		"upgrade": &"runeforge_hall",
		"display": "Runeforge Hall",
		"signature": &"jarl_thane",
	},
	&"pirust": {
		"base": &"stable",
		"upgrade": &"steamworks",
		"display": "Steamworks",
		"signature": &"brassguard",
	},
	&"houndar": {
		"base": &"stable",
		"upgrade": &"den_of_elders",
		"display": "Den of Elders",
		"signature": &"alpha_pack_rider",
	},
}


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_faction_db = get_tree().root.get_node("/root/FactionDB")
	_expect_signature_data()
	_expect_building_upgrade_contract()
	_expect_signature_hooks()
	_finish()


func _expect_signature_data() -> void:
	for faction_id: StringName in EXPECTED.keys():
		var spec: Dictionary = EXPECTED[faction_id]
		var upgraded_id: StringName = spec.upgrade
		var signature_id: StringName = spec.signature
		var upgraded: Dictionary = _faction_db.building(upgraded_id)
		_expect(not upgraded.is_empty(), "%s upgraded producer exists" % String(faction_id))
		_expect(upgraded.get("display_name", "") == spec.display, "%s upgraded producer has docs display name" % String(faction_id))
		_expect(upgraded.get("kind", &"") == &"producer", "%s upgraded producer remains producer kind" % String(faction_id))
		_expect(upgraded.get("upgraded_from", &"") == spec.base, "%s upgraded producer records base producer" % String(faction_id))
		_expect(upgraded.get("signature_unit", &"") == signature_id, "%s upgraded producer records signature unit" % String(faction_id))
		_expect(_faction_db.producer_upgrade_for_faction(faction_id, spec.base) == upgraded_id, "%s base producer resolves upgrade id" % String(faction_id))

		var signature: Dictionary = _faction_db.unit(signature_id)
		_expect(not signature.is_empty(), "%s signature unit exists" % String(faction_id))
		_expect(signature.get("faction", &"") == faction_id, "%s signature belongs to faction" % String(faction_id))
		_expect(signature.get("slot", &"") == &"signature", "%s signature slot is explicit" % String(faction_id))
		_expect(signature.get("requires", &"") == upgraded_id, "%s signature requires upgraded producer" % String(faction_id))
		_expect(bool(signature.get("implemented", false)), "%s signature marked implemented" % String(faction_id))
		_expect(int(signature.get("hp", 0)) >= 220 and int(signature.get("hp", 0)) <= 360, "%s signature HP target" % String(faction_id))
		_expect(int(signature.get("damage", 0)) >= 24 and int(signature.get("damage", 0)) <= 40, "%s signature damage target" % String(faction_id))
		_expect(int(signature.get("cost", 0)) >= 350 and int(signature.get("cost", 0)) <= 625, "%s signature cost target after faction modifiers" % String(faction_id))

		var base_units: Array[StringName] = _faction_db.producer_units(faction_id, spec.base)
		var upgraded_units: Array[StringName] = _faction_db.producer_units(faction_id, upgraded_id)
		_expect(not base_units.has(signature_id), "%s base producer does not train signature" % String(faction_id))
		_expect(upgraded_units.has(signature_id), "%s upgraded producer trains signature" % String(faction_id))
		_expect(upgraded_units.size() == base_units.size() + 1, "%s upgraded producer keeps base roster plus signature" % String(faction_id))


func _expect_building_upgrade_contract() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var barracks: Building = _spawn_building(world, &"barracks", GameState.TEAM_KINGDOM, Vector3.ZERO)
	barracks.hp = 250
	var before_gold: int = GameState.get_player(GameState.TEAM_KINGDOM).gold
	_expect(barracks.can_upgrade_producer(), "finished Dardanor barracks can start signature producer upgrade")
	_expect(barracks.next_producer_upgrade_cost() == 400, "producer upgrade costs 400 gold")
	_expect(is_equal_approx(barracks.next_producer_upgrade_time(), 15.0), "producer upgrade takes 15 seconds")
	_expect(barracks.upgrade_producer(), "producer upgrade starts")
	_expect(GameState.get_player(GameState.TEAM_KINGDOM).gold == before_gold - 400, "producer upgrade spends gold up front")
	_expect(barracks.upgrading_producer, "producer upgrade enters timed state")
	_expect(not barracks.enqueue_unit(&"sunward_templar"), "signature cannot train before producer upgrade completes")
	barracks._producer_upgrade_tick(15.0)
	_expect(not barracks.upgrading_producer, "producer upgrade timed state ends")
	_expect(barracks.get_building_id() == &"sanctified_barracks", "producer swaps to upgraded id")
	_expect(barracks.max_hp == 750, "producer upgrade raises max HP to 1.5x")
	_expect(barracks.hp == 375, "producer upgrade scales current HP by same ratio")
	_expect(not barracks.can_upgrade_producer(), "upgraded producer cannot upgrade twice")
	_expect(barracks.enqueue_unit(&"sunward_templar"), "upgraded producer can queue signature unit")
	_free_world(world)


func _expect_signature_hooks() -> void:
	_expect_sunward_templar_bonus()
	_expect_skullpaint_frenzy()
	_expect_thornwoven_camouflage()
	_expect_bone_reaver_split()
	_expect_falcon_rider_moving_fire()
	_expect_falcon_rider_passive_reveal()
	_expect_jarl_thane_knockback()
	_expect_brassguard_splash()
	_expect_alpha_pack_radius_cap()


func _expect_sunward_templar_bonus() -> void:
	var world := _new_world(&"dardanor", &"ashen", 100)
	var templar: Unit = _spawn_unit(world, &"sunward_templar", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var husk: Unit = _spawn_unit(world, &"husk_bearer", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	templar.target = husk
	var before: int = husk.hp
	templar._perform_attack()
	_expect(before - husk.hp == 45, "Sunward Templar deals +50% damage to Ashen targets")
	_free_world(world)


func _expect_skullpaint_frenzy() -> void:
	var world := _new_world(&"mirgath", &"dardanor", 100)
	var berserker: Unit = _spawn_unit(world, &"skullpaint", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var normal_cd: float = berserker._effective_attack_cooldown()
	berserker.hp = int(floor(float(berserker.max_hp) * 0.5))
	berserker.apply_damage(1, null)
	_expect(berserker._effective_attack_cooldown() < normal_cd, "Skull-paint Berserker frenzy speeds attacks under 50% HP")
	berserker.heal(999)
	_expect(berserker._effective_attack_cooldown() < normal_cd, "Skull-paint Berserker frenzy persists after healing")
	_free_world(world)


func _expect_thornwoven_camouflage() -> void:
	var world := _new_world(&"verdant", &"mirgath", 100)
	var hunter: Unit = _spawn_unit(world, &"thornwoven_hunter", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_spawn_tree(world, Vector3(1, 0, 0))
	_spawn_tree(world, Vector3(2, 0, 0))
	_spawn_tree(world, Vector3(3, 0, 0))
	_expect(hunter.is_camouflaged_from_team(GameState.TEAM_HORDE), "Thornwoven Hunter camouflages while idle in forest")
	hunter.state = Unit.STATE_MOVE
	_expect(not hunter.is_camouflaged_from_team(GameState.TEAM_HORDE), "Thornwoven Hunter reveals while moving")
	_free_world(world)


func _expect_bone_reaver_split() -> void:
	var world := _new_world(&"ashen", &"dardanor", 100)
	var reaver: Unit = _spawn_unit(world, &"bone_reaver", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var before: int = GameState.get_player(GameState.TEAM_KINGDOM).units.size()
	reaver.apply_damage(999, null)
	var after: int = GameState.get_player(GameState.TEAM_KINGDOM).units.size()
	_expect(after == before + 1, "Bone Reaver death adds two Husk Bearers while removing the Reaver")
	_free_world(world)


func _expect_falcon_rider_moving_fire() -> void:
	var world := _new_world(&"sahanar", &"mirgath", 100)
	var rider: Unit = _spawn_unit(world, &"falcon_rider", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(6, 0, 0))
	rider.state = Unit.STATE_ATTACK_MOVE
	rider.move_target = Vector3(20, 0, 0)
	var before: int = target.hp
	var acquired: bool = rider._try_auto_acquire_enemy()
	_expect(not acquired, "Falcon Rider does not stop when firing during attack-move")
	_expect(rider.state == Unit.STATE_ATTACK_MOVE, "Falcon Rider remains attack-moving after firing")
	_expect(target.hp < before, "Falcon Rider fires while moving")
	_free_world(world)


func _expect_falcon_rider_passive_reveal() -> void:
	var world := _new_world(&"sahanar", &"mirgath", 100)
	var rider: Unit = _spawn_unit(world, &"falcon_rider", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var horse_archer: Unit = _spawn_unit(world, &"horse_archer", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var base_vision: float = 18.0
	_expect(is_equal_approx(horse_archer.get_effective_vision_range(base_vision), base_vision),
		"Horse Archer uses baseline unit fog reveal")
	_expect(is_equal_approx(rider.get_effective_vision_range(base_vision), base_vision + Unit.FALCON_RIDER_VISION_BONUS),
		"Falcon Rider adds the documented passive falcon reveal radius")
	_free_world(world)


func _expect_jarl_thane_knockback() -> void:
	var world := _new_world(&"granmar", &"mirgath", 100)
	var jarl: Unit = _spawn_unit(world, &"jarl_thane", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	jarl.target = target
	jarl._perform_attack()
	_expect(target.velocity.length() > 0.0, "Glacier-bound Jarl-thane applies knockback velocity on hit")
	_free_world(world)


func _expect_brassguard_splash() -> void:
	var world := _new_world(&"pirust", &"mirgath", 100)
	var sentinel: Unit = _spawn_unit(world, &"brassguard", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var primary: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	var nearby: Unit = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	sentinel.target = primary
	var before: int = nearby.hp
	sentinel._perform_attack()
	_expect(before - nearby.hp == 15, "Brassguard Sentinel splashes 50% damage in 3m")
	_free_world(world)


func _expect_alpha_pack_radius_cap() -> void:
	var world := _new_world(&"houndar", &"mirgath", 100)
	var alpha: Unit = _spawn_unit(world, &"alpha_pack_rider", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	for i in range(8):
		_spawn_unit(world, &"pup_handler", GameState.TEAM_KINGDOM, Vector3(7.0, 0, float(i) * 0.1))
	alpha.target = target
	var before: int = target.hp
	alpha._perform_attack()
	_expect(before - target.hp == 46, "Alpha Pack Rider pack bonus reaches +75% at 8m radius")
	_free_world(world)


func _new_world(human_faction: StringName, ai_faction: StringName, gold: int) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, gold)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, ai_faction, gold)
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


func _spawn_unit(parent: Node, unit_id: StringName, team: int, pos: Vector3) -> Unit:
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var unit: Unit = UnitScript.new()
	unit.setup(unit_id, team)
	parent.add_child(unit)
	unit.global_position = pos
	return unit


func _spawn_tree(parent: Node, pos: Vector3) -> Node3D:
	var tree := Node3D.new()
	tree.name = "Tree"
	tree.global_position = pos
	tree.add_to_group("trees")
	parent.add_child(tree)
	return tree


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
	print("[PASS] signature units probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
