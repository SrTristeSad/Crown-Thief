extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _faction_db: Variant = null


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_faction_db = get_tree().root.get_node("/root/FactionDB")
	_expect_dardanor_heal_and_strike()
	_expect_mirgath_bloodlust_and_hellfire()
	_expect_verdant_entangle_and_birdsong()
	_expect_ashen_life_drain_and_reanimate()
	_expect_sahanar_sandstorm_and_mirage()
	_expect_granmar_hammerfall_and_ice_aura()
	_expect_pirust_repair_burst_and_overdrive()
	_expect_pirust_foundress_level_scaling()
	_expect_houndar_howl_and_feral_leap()
	_finish()


func _expect_dardanor_heal_and_strike() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var hero: Unit = _spawn_unit(world, &"captain_lieutenant", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var ally: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	ally.hp = ally.max_hp - 30
	_expect(hero.use_power(&"heal_aura", hero.global_position), "Captain-Lieutenant can cast Heal Aura")
	_expect(ally.hp == ally.max_hp, "Heal Aura restores nearby allies")
	var enemy: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(4, 0, 0))
	enemy.max_hp = 500
	enemy.hp = 500
	_expect(hero.use_power(&"smite", enemy.global_position), "Captain-Lieutenant can cast Strike of the Line")
	_expect(enemy.hp == 150, "Strike of the Line deals 350 single-target damage")
	_free_world(world)


func _expect_mirgath_bloodlust_and_hellfire() -> void:
	var world := _new_world(&"mirgath", &"dardanor", 1000)
	var hero: Unit = _spawn_unit(world, &"kazran", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var ally: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var enemy: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	_expect(hero.use_power(&"bloodlust", hero.global_position), "Warlord Kazran can cast Bloodlust")
	ally.target = enemy
	var before: int = enemy.hp
	ally._perform_attack()
	_expect(before - enemy.hp > int(ally.data.damage), "Bloodlust raises nearby allied damage")
	hero._power_cooldowns.clear()
	enemy.hp = enemy.max_hp
	_expect(hero.use_power(&"hellfire", enemy.global_position), "Warlord Kazran can cast Hellfire at level 1")
	_expect(enemy.hp < enemy.max_hp, "Hellfire damages enemies in radius")
	_free_world(world)


func _expect_verdant_entangle_and_birdsong() -> void:
	var world := _new_world(&"verdant", &"mirgath", 1000)
	var hero: Unit = _spawn_unit(world, &"sila_heartwarden", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy: Unit = _spawn_unit(world, &"tusker_rider", GameState.TEAM_HORDE, Vector3(4, 0, 0))
	_expect(hero.use_power(&"grove_mend", enemy.global_position), "Heartwarden Sila can cast Entangle")
	_expect(enemy.has_status_effect(&"root"), "Entangle roots enemies in radius")
	hero._power_cooldowns.clear()
	_expect(hero.use_power(&"root_smite", Vector3(20, 0, 0)), "Heartwarden Sila can cast Birdsong")
	_expect(_has_vision_marker(GameState.TEAM_KINGDOM, Vector3(20, 0, 0), 30.0), "Birdsong creates a friendly reveal marker")
	_free_world(world)


func _expect_ashen_life_drain_and_reanimate() -> void:
	var world := _new_world(&"ashen", &"dardanor", 1000)
	var hero: Unit = _spawn_unit(world, &"zeb_caretaker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	hero.hp = hero.max_hp - 50
	hero.target = enemy
	var before_hp: int = hero.hp
	hero._perform_attack()
	_expect(hero.hp > before_hp, "Caretaker Zeb heals from Life-Drain attacks")
	var corpse_source: Unit = _spawn_unit(world, &"husk_bearer", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	corpse_source.apply_damage(999, hero)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before_units: int = player.units.size()
	_expect(hero.use_power(&"ash_burst", hero.global_position), "Caretaker Zeb can cast Reanimate")
	_expect(player.units.size() > before_units, "Reanimate raises a nearby corpse as a Husk")
	_free_world(world)


func _expect_sahanar_sandstorm_and_mirage() -> void:
	var world := _new_world(&"sahanar", &"mirgath", 1000)
	var hero: Unit = _spawn_unit(world, &"aman_vizier", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(4, 0, 0))
	_expect(hero.use_power(&"caravan_rush", enemy.global_position), "Vizier Aman can cast Sandstorm")
	_expect(enemy.has_status_effect(&"move_speed_mult"), "Sandstorm slows enemies")
	_expect(_has_vision_marker(GameState.TEAM_KINGDOM, enemy.global_position, 25.0), "Sandstorm creates a reveal marker")
	hero._power_cooldowns.clear()
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before: int = player.units.size()
	_expect(hero.use_power(&"sunstrike", Vector3(10, 0, 0)), "Vizier Aman can cast Mirage Decoy")
	_expect(player.units.size() == before + 1, "Mirage Decoy spawns a friendly decoy unit")
	var decoy: Unit = _find_meta_unit(player.units, "mirage_decoy")
	_expect(decoy != null and decoy.hp == 100, "Mirage Decoy has 100 HP")
	_free_world(world)


func _expect_granmar_hammerfall_and_ice_aura() -> void:
	var world := _new_world(&"granmar", &"mirgath", 1000)
	var hero: Unit = _spawn_unit(world, &"vrenn_jarl", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var enemy: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	hero._tick_hero_passives(0.2)
	_expect(enemy.has_status_effect(&"move_speed_mult"), "Jarl Vrenn's Ice-Aura slows nearby enemies")
	# The catalog reaver no longer survives an 80-damage Hammerfall; buff it
	# so the exact-damage assertion measures the hit, not the corpse.
	enemy.max_hp = 500
	enemy.hp = 500
	var before_hp: int = enemy.hp
	_expect(hero.use_power(&"rune_guard", hero.global_position), "Jarl Vrenn can cast Hammerfall")
	_expect(before_hp - enemy.hp == 80, "Hammerfall deals level-1 AoE damage")
	_expect(enemy.velocity.length() > 0.0, "Hammerfall knocks enemies back")
	_free_world(world)


func _expect_pirust_repair_burst_and_overdrive() -> void:
	var world := _new_world(&"pirust", &"mirgath", 1000)
	var hero: Unit = _spawn_unit(world, &"ilta_foundress", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var tower: Building = _spawn_building(world, &"tower", GameState.TEAM_KINGDOM, Vector3(3, 0, 0))
	tower.hp = int(tower.max_hp / 2)
	_expect(hero.use_power(&"field_repair", hero.global_position), "Foundress Ilta can cast Repair-Burst")
	_expect(tower.hp == tower.max_hp, "Repair-Burst fully heals nearest damaged building")
	hero._power_cooldowns.clear()
	var walker: Unit = _spawn_unit(world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var normal_cd: float = walker._effective_attack_cooldown()
	_expect(hero.use_power(&"brass_blast", hero.global_position), "Foundress Ilta can cast Overdrive")
	_expect(walker._effective_attack_cooldown() < normal_cd, "Overdrive increases nearby Pirust attack speed")
	_free_world(world)


func _expect_pirust_foundress_level_scaling() -> void:
	var world := _new_world(&"pirust", &"mirgath", 1000)
	var hero: Unit = _spawn_unit(world, &"ilta_foundress", GameState.TEAM_KINGDOM, Vector3.ZERO)
	hero.level = 3
	var tower: Building = _spawn_building(world, &"tower", GameState.TEAM_KINGDOM, Vector3(3, 0, 0))
	tower.hp = int(tower.max_hp / 2)
	_expect(hero.use_power(&"field_repair", hero.global_position), "level-3 Foundress casts Repair-Burst")
	_expect(is_equal_approx(hero.get_power_cooldown(&"field_repair"), 60.0),
		"level-3 Repair-Burst cooldown drops to documented 60s")
	hero._power_cooldowns.clear()

	var distant_walker: Unit = _spawn_unit(world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3(15, 0, 0))
	var normal_cd: float = distant_walker._effective_attack_cooldown()
	_expect(hero.use_power(&"brass_blast", hero.global_position), "level-3 Foundress casts Overdrive")
	_expect(distant_walker._effective_attack_cooldown() < normal_cd,
		"level-3 Overdrive reaches the documented 16m radius")
	# Overdrive applies a BUFF (that is what _effective_attack_cooldown
	# consumes) — the original status-effect assertion checked a container
	# the power never writes and could not pass.
	distant_walker._tick_buffs(6.5)
	_expect(distant_walker._effective_attack_cooldown() < normal_cd,
		"level-3 Overdrive lasts longer than the level-1 6s duration")
	distant_walker._tick_buffs(2.0)
	_expect(distant_walker._effective_attack_cooldown() >= normal_cd,
		"level-3 Overdrive expires after its scaled 8s duration")
	distant_walker._tick_status_effects(1.6)
	_expect(not distant_walker.has_status_effect(&"attack_speed_mult"),
		"level-3 Overdrive expires after its documented 8s duration")
	_free_world(world)


func _expect_houndar_howl_and_feral_leap() -> void:
	var world := _new_world(&"houndar", &"mirgath", 1000)
	var hero: Unit = _spawn_unit(world, &"vona_packmother", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var ally: Unit = _spawn_unit(world, &"tooth_and_claw", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var base_speed: float = ally.get_effective_move_speed()
	_expect(hero.use_power(&"pack_howl", hero.global_position), "Pack-mother Vona can cast Howl")
	_expect(ally.get_effective_move_speed() > base_speed, "Howl grants nearby allies move speed")
	hero._power_cooldowns.clear()
	var enemy: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(8, 0, 0))
	var before_hp: int = enemy.hp
	_expect(hero.use_power(&"clawstorm", enemy.global_position), "Pack-mother Vona can cast Feral Leap")
	_expect(hero.global_position.distance_to(enemy.global_position) <= float(hero.data.attack_range) + 0.5, "Feral Leap moves Vona to the target")
	_expect(enemy.hp < before_hp, "Feral Leap damages the target")
	_free_world(world)


func _has_vision_marker(team: int, pos: Vector3, radius: float) -> bool:
	for n in get_tree().root.get_tree().get_nodes_in_group("vision_markers_team_%d" % team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		var marker: Node3D = n
		if marker.global_position.distance_to(pos) <= 0.1 and is_equal_approx(float(marker.get_meta("vision_range", 0.0)), radius):
			return true
	return false


func _find_meta_unit(units: Array, key: String) -> Unit:
	for u in units:
		if is_instance_valid(u) and u is Unit and u.has_meta(key):
			return u
	return null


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
	print("[PASS] hero power runtime probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
