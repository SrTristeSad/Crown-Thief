extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_ultimate_power_data_is_once()
	_expect_civic_light_dispels_and_only_burns_ashen()
	_expect_vela_pierce_ignores_mitigation_and_adds_bleed()
	_expect_greenheart_call_animates_tree_props_as_oaks()
	_expect_unspeaker_ash_voice_dispels_at_level_two()
	_expect_patent_strike_disables_hero_abilities()
	_expect_patent_strike_hits_line_targets_and_respects_width()
	_expect_patent_strike_level_two_damage()
	_expect_patent_strike_level_two_line_range()
	_expect_council_seal_boosts_pirust_buildings()
	_expect_sun_chair_once_ultimate_adds_level_three_speed()
	_expect_brass_verdict_adds_counter_immunity_once()
	_expect_first_pack_forces_max_pack_bonus_once()
	_expect_stone_speaker_level_three_blocks_paths_once()
	_finish()


func _expect_ultimate_power_data_is_once() -> void:
	for power_id: StringName in [
		&"bevan_march_templars",
		&"khorga_war_council",
		&"greenheart_call",
		&"unspeaker_mourning_end",
		&"sun_chair_council_call",
		&"brass_verdict",
		&"first_alpha_first_pack",
	]:
		var pdata: Dictionary = FactionDB.power(power_id)
		_expect(not pdata.is_empty(), "ultimate power exists: %s" % power_id)
		_expect(bool(pdata.get("once", false)), "ultimate power is once-per-match: %s" % power_id)
	var stone_data: Dictionary = FactionDB.power(&"stone_avalanche")
	_expect(bool(stone_data.get("level3_once", false)), "Stone-Speaker level-3 Avalanche-Read consumes the once ultimate slot")


func _expect_civic_light_dispels_and_only_burns_ashen() -> void:
	var world := _new_world(&"dardanor", &"ashen")
	var bevan: Unit = _spawn_unit(world, &"commander_bevan", GameState.TEAM_KINGDOM, Vector3.ZERO)
	bevan.level = 3
	var ashen_target: Unit = _spawn_unit(world, &"husk_bearer", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	var non_ashen_target: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(3, 0, 0))
	_set_hp(ashen_target, 700)
	_set_hp(non_ashen_target, 700)
	ashen_target.add_buff("damage_mult", 1.5, 10.0)
	ashen_target.add_status_effect(&"move_speed_mult", 1.3, 10.0, bevan)
	non_ashen_target.add_buff("damage_mult", 1.5, 10.0)
	var ashen_hp: int = ashen_target.hp
	var non_ashen_hp: int = non_ashen_target.hp

	_expect(bevan.use_power(&"bevan_civic_light", Vector3(2, 0, 0)), "Bevan casts Civic Light")
	_expect(ashen_target.hp == ashen_hp - 400, "level-3 Civic Light deals 400 to Ashen only")
	_expect(non_ashen_target.hp == non_ashen_hp, "Civic Light does not damage non-Ashen enemies")
	_expect(ashen_target.active_buff_count() == 0, "Civic Light dispels enemy buffs")
	_expect(not ashen_target.has_status_effect(&"move_speed_mult"), "Civic Light dispels enemy positive statuses")
	_free_world(world)


func _expect_vela_pierce_ignores_mitigation_and_adds_bleed() -> void:
	var world := _new_world(&"mirgath", &"dardanor")
	var vela: Unit = _spawn_unit(world, &"vela_threnn", GameState.TEAM_KINGDOM, Vector3.ZERO)
	vela.level = 3
	var target: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	_set_hp(target, 700)
	target.add_status_effect(&"damage_taken_mult", 0.50, 10.0, target)
	var before_hp: int = target.hp

	_expect(vela.use_power(&"vela_throat_strike", target.global_position), "Vela casts Throat-Strike")
	_expect(target.hp == before_hp - 350, "level-3 Throat-Strike ignores mitigation and deals 350")
	_expect(target.has_status_effect(&"bleed"), "level-3 Throat-Strike applies bleed")
	target._tick_status_effects(1.0)
	_expect(target.hp == before_hp - 390, "level-3 Throat-Strike bleed ticks for 40 damage/sec")
	_free_world(world)


func _expect_greenheart_call_animates_tree_props_as_oaks() -> void:
	var world := _new_world(&"verdant", &"mirgath")
	var marshal: Unit = _spawn_unit(world, &"green_marshal", GameState.TEAM_KINGDOM, Vector3.ZERO)
	marshal.level = 3
	_spawn_tree_prop(world, Vector3(4, 0, 0))
	_spawn_tree_prop(world, Vector3(8, 0, 0))

	_expect(marshal.use_power(&"greenheart_call", Vector3.ZERO), "Green Marshal casts Greenheart's Call")
	var oaks: Array[Unit] = _units_with_id(GameState.TEAM_KINGDOM, &"walking_oak")
	_expect(oaks.size() == 2, "Greenheart's Call turns every tree prop into a Walking Oak")
	for oak: Unit in oaks:
		_expect(oak.has_meta("walking_oak_path_blocker"), "Walking Oak carries path-blocker marker")
		_expect(is_equal_approx(float(oak.get_meta("temporary_lifetime", 0.0)), 45.0), "level-3 Walking Oaks last 45s")
	_expect(not marshal.can_use_power(&"greenheart_call"), "Greenheart's Call is once-per-match")
	_free_world(world)


func _expect_unspeaker_ash_voice_dispels_at_level_two() -> void:
	var world := _new_world(&"ashen", &"dardanor")
	var unspeaker: Unit = _spawn_unit(world, &"unspeaker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	unspeaker.level = 2
	var target: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	target.add_buff("damage_mult", 1.5, 10.0)
	_expect(unspeaker.use_power(&"unspeaker_ash_voice", target.global_position), "Unspeaker casts Ash-Voice")
	_expect(target.active_buff_count() == 0, "level-2 Ash-Voice drops enemy buffs")
	_expect(target.has_status_effect(&"move_speed_mult"), "Ash-Voice still applies its movement slow")
	_free_world(world)


func _expect_patent_strike_disables_hero_abilities() -> void:
	# Targets are deliberately non-Dardanor heroes: Dardanor heroes project
	# Banner Discipline (0.9x incoming damage, self-applying), which would
	# mask the documented raw power damage these assertions pin.
	var world := _new_world(&"pirust", &"dardanor")
	var judge: Unit = _spawn_unit(world, &"the_brass_judge", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"kazran", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_set_hp(target, 700)
	var before_hp: int = target.hp
	_expect(target.can_use_power(&"bloodlust"), "target hero starts with usable abilities")
	_expect(judge.use_power(&"brass_patent_strike", target.global_position), "Brass Judge casts Patent Strike")
	_expect(target.hp == before_hp - 250, "Patent Strike deals its documented 250 damage")
	_expect(target.has_status_effect(&"ability_disable"), "Patent Strike applies ability-disable status")
	_expect(not target.can_use_power(&"bloodlust"), "ability-disable blocks enemy hero powers")
	target._tick_status_effects(6.0)
	_expect(target.can_use_power(&"bloodlust"), "ability-disable expires after 6s")
	_free_world(world)


func _expect_patent_strike_hits_line_targets_and_respects_width() -> void:
	var world := _new_world(&"pirust", &"dardanor")
	var judge: Unit = _spawn_unit(world, &"the_brass_judge", GameState.TEAM_KINGDOM, Vector3.ZERO)
	# Non-Dardanor targets — see _expect_patent_strike_disables_hero_abilities.
	var first_target: Unit = _spawn_unit(world, &"kazran", GameState.TEAM_HORDE, Vector3(8, 0, 0))
	var second_target: Unit = _spawn_unit(world, &"zeb_caretaker", GameState.TEAM_HORDE, Vector3(16, 0, 0))
	var off_line_target: Unit = _spawn_unit(world, &"lance_orin", GameState.TEAM_HORDE, Vector3(10, 0, 3.5))
	var rear_target: Unit = _spawn_unit(world, &"sila_heartwarden", GameState.TEAM_HORDE, Vector3(-2, 0, 0))
	for target: Unit in [first_target, second_target, off_line_target, rear_target]:
		_set_hp(target, 700)

	_expect(judge.use_power(&"brass_patent_strike", Vector3(18, 0, 0)), "Brass Judge casts Patent Strike down an 18m line")
	_expect(first_target.hp == 450, "Patent Strike hits the first enemy in its line")
	_expect(second_target.hp == 450, "Patent Strike hits another enemy in its 18m line")
	_expect(first_target.has_status_effect(&"ability_disable"), "Patent Strike disables abilities on the first line target")
	_expect(second_target.has_status_effect(&"ability_disable"), "Patent Strike disables abilities on every line target")
	_expect(off_line_target.hp == 700, "Patent Strike does not hit enemies outside the line width")
	_expect(rear_target.hp == 700, "Patent Strike does not hit enemies behind the Brass Judge")
	_free_world(world)


func _expect_patent_strike_level_two_damage() -> void:
	var world := _new_world(&"pirust", &"dardanor")
	var judge: Unit = _spawn_unit(world, &"the_brass_judge", GameState.TEAM_KINGDOM, Vector3.ZERO)
	judge.level = 2
	# Non-Dardanor target — see _expect_patent_strike_disables_hero_abilities.
	var target: Unit = _spawn_unit(world, &"kazran", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_set_hp(target, 700)
	_expect(judge.use_power(&"brass_patent_strike", target.global_position), "level-2 Brass Judge casts Patent Strike")
	_expect(target.hp == 350, "level-2 Patent Strike deals its documented 350 damage")
	_free_world(world)


func _expect_patent_strike_level_two_line_range() -> void:
	var world := _new_world(&"pirust", &"dardanor")
	var judge: Unit = _spawn_unit(world, &"the_brass_judge", GameState.TEAM_KINGDOM, Vector3.ZERO)
	judge.level = 2
	# Non-Dardanor targets — see _expect_patent_strike_disables_hero_abilities.
	var in_range_target: Unit = _spawn_unit(world, &"kazran", GameState.TEAM_HORDE, Vector3(23.5, 0, 0))
	var out_of_range_target: Unit = _spawn_unit(world, &"zeb_caretaker", GameState.TEAM_HORDE, Vector3(25.5, 0, 0))
	_set_hp(in_range_target, 700)
	_set_hp(out_of_range_target, 700)

	_expect(judge.use_power(&"brass_patent_strike", Vector3(24, 0, 0)), "level-2 Brass Judge casts Patent Strike down a 24m line")
	_expect(in_range_target.hp == 350, "level-2 Patent Strike reaches 24m and deals 350 damage")
	_expect(out_of_range_target.hp == 700, "level-2 Patent Strike stops after its documented 24m line")
	_free_world(world)


func _expect_council_seal_boosts_pirust_buildings() -> void:
	var world := _new_world(&"pirust", &"mirgath")
	var barracks: Building = _spawn_building(world, &"barracks", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var base_barracks_max: int = barracks.max_hp
	_spawn_unit(world, &"the_brass_judge", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	_expect(barracks.max_hp == int(round(float(base_barracks_max) * 1.5)),
		"Council Seal raises existing Pirust building max HP by 50%")
	_expect(barracks.hp == barracks.max_hp, "Council Seal keeps full-health buildings full after the max HP increase")

	var tower: Building = _spawn_building(world, &"tower", GameState.TEAM_KINGDOM, Vector3(4, 0, 0))
	var tower_base_hp: int = int(FactionDB.building(&"tower").get("hp", 0))
	_expect(tower.max_hp == int(round(float(tower_base_hp) * 1.5)),
		"Council Seal applies to Pirust buildings placed after the Brass Judge is present")
	_free_world(world)


func _expect_sun_chair_once_ultimate_adds_level_three_speed() -> void:
	var world := _new_world(&"sahanar", &"mirgath")
	var sun_chair: Unit = _spawn_unit(world, &"the_sun_chair", GameState.TEAM_KINGDOM, Vector3.ZERO)
	sun_chair.level = 3
	var ally: Unit = _spawn_unit(world, &"horse_archer", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	_expect(sun_chair.use_power(&"sun_chair_council_call", Vector3.ZERO), "Sun-Chair casts Council-Call")
	_expect(ally.has_status_effect(&"fire_while_moving"), "Council-Call grants fire-while-moving")
	_expect(ally.has_status_effect(&"move_speed_mult"), "level-3 Council-Call grants faction-wide speed")
	_expect(not sun_chair.can_use_power(&"sun_chair_council_call"), "Council-Call is once-per-match")
	_free_world(world)


func _expect_brass_verdict_adds_counter_immunity_once() -> void:
	var world := _new_world(&"pirust", &"mirgath")
	var judge: Unit = _spawn_unit(world, &"the_brass_judge", GameState.TEAM_KINGDOM, Vector3.ZERO)
	judge.level = 3
	var ally: Unit = _spawn_unit(world, &"hammerwright", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	_expect(judge.use_power(&"brass_verdict", Vector3.ZERO), "Brass Judge casts Council's Verdict")
	_expect(ally.has_status_effect(&"counter_immunity"), "Council's Verdict grants counter-triangle immunity")
	_expect(not ally.has_status_effect(&"attack_speed_mult"), "Council's Verdict does not add undocumented attack speed")
	_expect(not judge.can_use_power(&"brass_verdict"), "Council's Verdict is once-per-match")
	_free_world(world)


func _expect_first_pack_forces_max_pack_bonus_once() -> void:
	var world := _new_world(&"houndar", &"dardanor")
	var alpha: Unit = _spawn_unit(world, &"the_first_alpha", GameState.TEAM_KINGDOM, Vector3.ZERO)
	alpha.level = 3
	var ally: Unit = _spawn_unit(world, &"tooth_and_claw", GameState.TEAM_KINGDOM, Vector3(18, 0, 0))
	_expect(alpha.use_power(&"first_alpha_first_pack", Vector3.ZERO), "First Alpha casts First Pack")
	_expect(ally.has_status_effect(&"max_pack_bonus"), "First Pack grants max-pack pressure globally")
	_expect(is_equal_approx(ally._pack_damage_multiplier(), 1.0 + float(Unit.PACK_BONUS_MAX_STACKS) * Unit.PACK_BONUS_PER_ALLY), "First Pack forces non-Alpha max pack damage")
	_expect(not alpha.can_use_power(&"first_alpha_first_pack"), "First Pack is once-per-match")
	_free_world(world)


func _expect_stone_speaker_level_three_blocks_paths_once() -> void:
	var world := _new_world(&"granmar", &"mirgath")
	var speaker: Unit = _spawn_unit(world, &"stone_speaker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	speaker.level = 3
	_spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_expect(speaker.use_power(&"stone_avalanche", Vector3(2, 0, 0)), "Stone-Speaker casts level-3 Avalanche-Read")
	var blockers: Array = get_tree().get_nodes_in_group("temporary_path_blockers")
	_expect(blockers.size() == 1, "level-3 Avalanche-Read leaves a temporary path blocker")
	if blockers.size() > 0:
		var blocker: Node = blockers[0] as Node
		_expect(blocker.get_meta("source_power", &"") == &"stone_avalanche", "ice wall blocker records source power")
		_expect(is_equal_approx(float(blocker.get_meta("temporary_lifetime", 0.0)), 8.0), "ice wall lasts 8s")
	_expect(not speaker.can_use_power(&"stone_avalanche"), "level-3 Avalanche-Read consumes its once ultimate slot")
	_free_world(world)


func _new_world(human_faction: StringName, ai_faction: StringName) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, 5000)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, ai_faction, 5000)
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


func _spawn_tree_prop(parent: Node, pos: Vector3) -> Node3D:
	var tree := Node3D.new()
	tree.name = "Tree"
	tree.add_to_group("trees")
	parent.add_child(tree)
	tree.global_position = pos
	return tree


func _set_hp(unit: Unit, value: int) -> void:
	unit.max_hp = value
	unit.hp = value


func _units_with_id(team: int, unit_id: StringName) -> Array[Unit]:
	var out: Array[Unit] = []
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if not (n is Unit):
			continue
		var unit: Unit = n
		if unit.unit_id == unit_id:
			out.append(unit)
	return out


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
	print("[PASS] hero edge cases probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
