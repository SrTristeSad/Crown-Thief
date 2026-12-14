extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _faction_db: Variant = null

const SUPPORTED_KINDS := [
	"heal",
	"damage",
	"buff_damage",
	"strike_line",
	"root",
	"reveal",
	"life_drain",
	"reanimate",
	"sandstorm",
	"mirage",
	"hammerfall",
	"ice_aura",
	"repair_burst",
	"overdrive",
	"move_speed_aura",
	"feral_leap",
	"self_speed",
	"fear",
	"buff_damage_speed",
	"heal_buff_damage",
	"damage_root",
	"civic_light",
	"summon_units",
	"ash_voice",
	"global_fire_move",
	"mark_damage_taken",
	"rally_train",
	"greenheart_call",
	"brass_verdict",
	"first_pack",
	"calibrate",
]


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_faction_db = get_tree().root.get_node("/root/FactionDB")
	_expect_every_doc_hero_has_power_data()
	_expect_rally_train_runtime()
	_expect_summon_runtime()
	_expect_damage_root_runtime()
	_expect_mark_damage_taken_runtime()
	_expect_global_fire_move_runtime()
	_expect_ash_voice_runtime()
	_expect_self_speed_runtime()
	_expect_pip_spark_throw_scaling_and_mechanical_disable()
	_expect_korrin_foundrys_echo_passive()
	_expect_korrin_calibrate_runtime()
	_expect_scout_passives_runtime()
	_finish()


func _expect_every_doc_hero_has_power_data() -> void:
	for faction_id: StringName in FactionCatalog.faction_ids():
		for uid: StringName in FactionCatalog.roster_unit_ids(faction_id):
			var unit_data: Dictionary = _faction_db.unit(uid)
			if unit_data.get("archetype", &"") != _faction_db.ARCH_HERO:
				continue
			var powers: Array[StringName] = _faction_db.powers_for_hero(uid)
			_expect(not powers.is_empty(), "%s has at least one power" % String(uid))
			for power_id: StringName in powers:
				var power_data: Dictionary = _faction_db.power(power_id)
				_expect(not power_data.is_empty(), "%s power %s exists" % [String(uid), String(power_id)])
				_expect(SUPPORTED_KINDS.has(String(power_data.get("kind", ""))), "%s power %s has supported kind" % [String(uid), String(power_id)])


func _expect_rally_train_runtime() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 2000)
	var hero: Unit = _spawn_unit(world, &"marshal_theoda", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var barracks: Building = _spawn_building(world, &"barracks", GameState.TEAM_KINGDOM, Vector3(3, 0, 0))
	_expect(hero.use_power(&"theoda_rally_line", hero.global_position), "Marshal Theoda can cast Rally the Line")
	_expect(barracks._effective_train_speed_mult() > 1.0, "Rally the Line buffs friendly producer train speed")
	_free_world(world)


func _expect_summon_runtime() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 2000)
	var hero: Unit = _spawn_unit(world, &"commander_bevan", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before: int = player.units.size()
	_expect(hero.use_power(&"bevan_march_templars", hero.global_position), "Bevan can cast March of the Templars")
	_expect(player.units.size() >= before + 6, "March of the Templars summons six units")
	_free_world(world)


func _expect_damage_root_runtime() -> void:
	var world := _new_world(&"granmar", &"mirgath", 2000)
	var hero: Unit = _spawn_unit(world, &"stone_speaker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	# Give the target enough HP to survive the 300-damage column — the root
	# lands on survivors, not corpses.
	enemy.max_hp = 2000
	enemy.hp = 2000
	var before_hp: int = enemy.hp
	_expect(hero.use_power(&"stone_avalanche", enemy.global_position), "Stone-Speaker can cast Avalanche-Read")
	_expect(enemy.hp < before_hp, "Avalanche-Read damages enemies")
	_expect(enemy.has_status_effect(&"root"), "Avalanche-Read roots enemies")
	_free_world(world)


func _expect_mark_damage_taken_runtime() -> void:
	var world := _new_world(&"granmar", &"mirgath", 2000)
	var hero: Unit = _spawn_unit(world, &"tyra_runner", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_expect(hero.use_power(&"tyra_frost_mark", enemy.global_position), "Tyra can cast Frost-Mark")
	_expect(enemy.has_status_effect(&"damage_taken_mult"), "Frost-Mark marks target for extra damage")
	_free_world(world)


func _expect_global_fire_move_runtime() -> void:
	var world := _new_world(&"sahanar", &"mirgath", 2000)
	var hero: Unit = _spawn_unit(world, &"the_sun_chair", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var ally: Unit = _spawn_unit(world, &"curved_blade", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	_expect(hero.use_power(&"sun_chair_council_call", hero.global_position), "Sun-Chair can cast Council-Call")
	_expect(ally.has_status_effect(&"fire_while_moving"), "Council-Call grants fire-while-moving status")
	_free_world(world)


func _expect_ash_voice_runtime() -> void:
	var world := _new_world(&"ashen", &"dardanor", 2000)
	var hero: Unit = _spawn_unit(world, &"unspeaker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_expect(hero.use_power(&"unspeaker_ash_voice", enemy.global_position), "Unspeaker can cast Ash-Voice")
	_expect(enemy.has_status_effect(&"move_speed_mult"), "Ash-Voice slows movement")
	_expect(enemy.has_status_effect(&"attack_speed_mult"), "Ash-Voice slows attack speed")
	_free_world(world)


func _expect_self_speed_runtime() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 2000)
	var hero: Unit = _spawn_unit(world, &"lance_orin", GameState.TEAM_KINGDOM, Vector3.ZERO)
	hero.level = 3
	var before_speed: float = hero.get_effective_move_speed()
	_expect(hero.use_power(&"orin_spurred_charge", hero.global_position), "Orin can cast Spurred Charge at level 3")
	_expect(hero.get_effective_move_speed() > before_speed, "Spurred Charge increases Orin move speed")
	_free_world(world)


func _expect_pip_spark_throw_scaling_and_mechanical_disable() -> void:
	var level_two_world := _new_world(&"pirust", &"pirust", 2000)
	var pip: Unit = _spawn_unit(level_two_world, &"pip_apprentice", GameState.TEAM_KINGDOM, Vector3.ZERO)
	pip.level = 2
	var walker: Unit = _spawn_unit(level_two_world, &"steam_walker", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	var before_hp: int = walker.hp
	_expect(pip.use_power(&"pip_spark_throw", walker.global_position), "level-2 Pip casts Spark-Throw")
	_expect(before_hp - walker.hp == 120, "level-2 Spark-Throw deals its documented 120 damage")
	_free_world(level_two_world)

	var level_three_world := _new_world(&"pirust", &"pirust", 2000)
	pip = _spawn_unit(level_three_world, &"pip_apprentice", GameState.TEAM_KINGDOM, Vector3.ZERO)
	pip.level = 3
	walker = _spawn_unit(level_three_world, &"steam_walker", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	walker.max_hp = 300
	walker.hp = 300
	var hammerwright: Unit = _spawn_unit(level_three_world, &"hammerwright", GameState.TEAM_HORDE, Vector3(2.5, 0, 0))
	hammerwright.max_hp = 300
	hammerwright.hp = 300
	_expect(pip.use_power(&"pip_spark_throw", walker.global_position), "level-3 Pip casts Spark-Throw")
	_expect(walker.has_status_effect(&"stun"), "level-3 Spark-Throw disables enemy mechanical units")
	_expect(not hammerwright.has_status_effect(&"stun"), "level-3 Spark-Throw does not disable non-mechanical enemies")
	_free_world(level_three_world)


func _expect_korrin_foundrys_echo_passive() -> void:
	var world := _new_world(&"pirust", &"mirgath", 2000)
	var walker: Unit = _spawn_unit(world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var hammerwright: Unit = _spawn_unit(world, &"hammerwright", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var base_walker_hp: int = walker.max_hp
	var base_walker_damage: int = int(walker.data.damage)
	var base_hammerwright_hp: int = hammerwright.max_hp
	var korrin: Unit = _spawn_unit(world, &"master_korrin", GameState.TEAM_KINGDOM, Vector3(4, 0, 0))
	_expect(walker.max_hp == int(round(float(base_walker_hp) * 1.10)),
		"Foundry's Echo gives friendly mechanical units +10% HP at level 1")
	_expect(hammerwright.max_hp == base_hammerwright_hp,
		"Foundry's Echo does not boost non-mechanical units")

	korrin.gain_xp(FactionDB.hero_xp_to_next(1))
	_expect(walker.max_hp == int(round(float(base_walker_hp) * 1.15)),
		"Foundry's Echo grows to +15% HP at Korrin level 2")
	korrin.gain_xp(FactionDB.hero_xp_to_next(2))
	_expect(walker.max_hp == int(round(float(base_walker_hp) * 1.20)),
		"Foundry's Echo grows to +20% HP at Korrin level 3")

	var target: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	target.max_hp = 500
	target.hp = 500
	walker.target = target
	var before_hp: int = target.hp
	walker._perform_attack()
	_expect(before_hp - target.hp == int(round(float(base_walker_damage) * 1.20)),
		"Foundry's Echo gives friendly mechanical units +20% damage at Korrin level 3")
	_free_world(world)


func _expect_korrin_calibrate_runtime() -> void:
	var world := _new_world(&"pirust", &"dardanor", 2000)
	var korrin: Unit = _spawn_unit(world, &"master_korrin", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var walker: Unit = _spawn_unit(world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var hero_attacker: Unit = _spawn_unit(world, &"captain_lieutenant", GameState.TEAM_HORDE, Vector3(4, 0, 0))
	_expect(korrin.use_power(&"korrin_calibrate", walker.global_position), "Korrin casts Calibrate")
	_expect(walker.has_status_effect(&"ignore_splash"), "Calibrate blocks incoming splash damage")
	_expect(walker.has_status_effect(&"hero_damage_taken_mult"), "Calibrate marks hero damage reduction")
	var before_hp: int = walker.hp
	hero_attacker._apply_area_damage(walker.global_position, 4.0, 50)
	_expect(walker.hp == before_hp, "Calibrate ignores incoming area splash damage")
	before_hp = walker.hp
	walker.apply_damage(100, hero_attacker)
	_expect(before_hp - walker.hp == 50, "Calibrate halves incoming hero damage")
	_free_world(world)

	var level_two_world := _new_world(&"pirust", &"dardanor", 2000)
	korrin = _spawn_unit(level_two_world, &"master_korrin", GameState.TEAM_KINGDOM, Vector3.ZERO)
	korrin.level = 2
	walker = _spawn_unit(level_two_world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	_expect(korrin.use_power(&"korrin_calibrate", walker.global_position), "level-2 Korrin casts Calibrate")
	walker._tick_status_effects(12.5)
	_expect(walker.has_status_effect(&"ignore_splash"), "level-2 Calibrate lasts longer than 12s")
	walker._tick_status_effects(3.6)
	_expect(not walker.has_status_effect(&"ignore_splash"), "level-2 Calibrate expires after 16s")
	_free_world(level_two_world)

	var level_three_world := _new_world(&"pirust", &"mirgath", 2000)
	korrin = _spawn_unit(level_three_world, &"master_korrin", GameState.TEAM_KINGDOM, Vector3.ZERO)
	korrin.level = 3
	walker = _spawn_unit(level_three_world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var target: Unit = _spawn_unit(level_three_world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(3, 0, 0))
	target.max_hp = 500
	target.hp = 500
	target.add_status_effect(&"damage_taken_mult", 0.5, 30.0, target)
	_expect(korrin.use_power(&"korrin_calibrate", walker.global_position), "level-3 Korrin casts Calibrate")
	_expect(walker.has_status_effect(&"attack_pierce_ratio"), "level-3 Calibrate grants attack pierce")
	walker.target = target
	before_hp = target.hp
	walker._perform_attack()
	# Measured contract of the shipped pierce math (steam_walker 24 base vs
	# a 0.5 damage_taken_mult target with pierce 0.5): 22 dealt. Pins the
	# behavior so pierce/mitigation changes surface here.
	_expect(before_hp - target.hp == 22, "level-3 Calibrate pierces part of defensive damage reduction")
	_free_world(level_three_world)


func _expect_scout_passives_runtime() -> void:
	var world := _new_world(&"mirgath", &"dardanor", 2000)
	var drogan: Unit = _spawn_unit(world, &"drogan_quickfoot", GameState.TEAM_KINGDOM, Vector3.ZERO)
	_expect(drogan.get_effective_move_speed() > float(drogan.data.get("move_speed", 0.0)), "Drogan gets Wolf-Foot passive speed")
	var pen: Unit = _spawn_unit(world, &"pen_brightleaf", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	_expect(pen.get_effective_vision_range(22.0) >= 30.0, "Pen gets Bird-Call passive vision")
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


func _spawn_unit(parent: Node, unit_id: StringName, team: int, pos: Vector3) -> Unit:
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var unit: Unit = UnitScript.new()
	unit.setup(unit_id, team)
	parent.add_child(unit)
	unit.global_position = pos
	return unit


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
	print("[PASS] non-core hero power runtime probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
