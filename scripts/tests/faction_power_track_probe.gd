extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _faction_db: Variant = null

const EXPECTED_TRACKS := {
	&"dardanor": {
		"points": "Dardanor Service Points",
		"abbrev": "ASP",
		"powers": [
			[&"dardanor_heal_banner", "Heal Banner", 3, 45.0, "heal_units"],
			[&"dardanor_reinforcements", "Reinforcements", 5, 90.0, "summon_at_keep"],
			[&"dardanor_skies_clear", "Skies Clear", 6, 60.0, "dispel_enemies"],
			[&"dardanor_strike_line", "Strike of the Line", 8, 60.0, "hero_damage"],
			[&"dardanor_march_templars", "March of the Templars", 18, 0.0, "summon_at_point"],
		],
	},
	&"mirgath": {
		"points": "Mirgath Tally",
		"abbrev": "HT",
		"powers": [
			[&"mirgath_fire_pot", "Fire-Pot", 3, 40.0, "damage_aoe"],
			[&"mirgath_reaver_reinforce", "Reinforce: Reavers", 5, 75.0, "summon_at_keep"],
			[&"mirgath_whoop_up", "Whoop-Up", 6, 60.0, "ally_status"],
			[&"mirgath_bone_hex", "Bone-Hex", 9, 90.0, "enemy_dual_status"],
			[&"mirgath_war_council", "War-Council", 18, 0.0, "summon_at_point"],
		],
	},
	&"verdant": {
		"points": "Wyldwood Tally",
		"abbrev": "WT",
		"powers": [
			[&"verdant_heartroot_sapling", "Heartroot Sapling", 3, 30.0, "spawn_tree"],
			[&"verdant_birdsong", "Birdsong", 5, 60.0, "reveal"],
			[&"verdant_briar_snare", "Briar Snare", 6, 50.0, "enemy_status"],
			[&"verdant_sap_surge", "Sap-Surge", 8, 60.0, "heal_units"],
			[&"verdant_greenheart_call", "Greenheart's Call", 18, 0.0, "walking_oaks"],
		],
	},
	&"ashen": {
		"points": "Cinder Tally",
		"abbrev": "CT",
		"powers": [
			[&"ashen_bound_light", "Bound-Light", 3, 40.0, "heal_units"],
			[&"ashen_funeral_mist", "Funeral Mist", 5, 50.0, "ally_status"],
			[&"ashen_reaping_surge", "Reaping Surge", 6, 60.0, "ally_status"],
			[&"ashen_ash_lash", "Ash-Lash", 8, 70.0, "hero_damage_heal"],
			[&"ashen_mourning_end", "Mourning's End", 18, 0.0, "summon_recent_deaths_at_keep"],
		],
	},
	&"sahanar": {
		"points": "Caravan Tally",
		"abbrev": "CT",
		"powers": [
			[&"sahanar_sun_mirror_signal", "Sun-Mirror Signal", 3, 30.0, "reveal_enemy_status"],
			[&"sahanar_caravan_reinforcement", "Caravan Reinforcement", 5, 60.0, "summon_at_keep"],
			[&"sahanar_sandstorm_front", "Sandstorm Front", 6, 50.0, "enemy_status"],
			[&"sahanar_falcon_strike", "Falcon Strike", 8, 60.0, "damage_aoe"],
			[&"sahanar_council_call", "Council-Call", 18, 0.0, "ally_status"],
		],
	},
	&"granmar": {
		"points": "Hearth Tally",
		"abbrev": "HT",
		"powers": [
			[&"granmar_hearth_stoke", "Hearth-Stoke", 3, 35.0, "heal_units"],
			[&"granmar_frost_wall", "Frost-Wall", 5, 60.0, "path_blocker"],
			[&"granmar_wolf_howl", "Wolf-Howl", 6, 50.0, "ally_status"],
			[&"granmar_avalanche_read", "Avalanche-Read", 8, 70.0, "damage_root"],
			[&"granmar_stonespeak_hold", "Stonespeak Hold", 18, 0.0, "ally_status"],
		],
	},
	&"pirust": {
		"points": "Patent Tally",
		"abbrev": "PT",
		"powers": [
			[&"pirust_forge_glow_lamp", "Forge-Glow Lamp", 3, 30.0, "reveal_mechanical_status"],
			[&"pirust_sentry_drop", "Sentry Drop", 5, 60.0, "sentry_drop"],
			[&"pirust_steam_burst", "Steam-Burst", 6, 50.0, "enemy_status"],
			[&"pirust_patent_strike", "Patent Strike", 8, 70.0, "hero_damage"],
			[&"pirust_council_verdict", "Council's Verdict", 18, 0.0, "ally_status"],
		],
	},
	&"houndar": {
		"points": "Pack Tally",
		"abbrev": "PT",
		"powers": [
			[&"houndar_pack_howl", "Pack-Howl", 3, 30.0, "ally_dual_status"],
			[&"houndar_reinforce_tooth", "Reinforce: Tooth", 5, 60.0, "summon_at_keep"],
			[&"houndar_cull", "Cull", 6, 50.0, "enemy_status"],
			[&"houndar_den_mark", "Den-Mark", 8, 70.0, "ally_status"],
			[&"houndar_first_pack", "First Pack", 18, 0.0, "ally_status"],
		],
	},
}


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_faction_db = get_tree().root.get_node("/root/FactionDB")
	_expect_power_track_catalog()
	_expect_game_state_spend_and_cooldown()
	_expect_granmar_tally_counts_each_durable_survivor()
	_expect_houndar_pack_tally_requires_unit_specific_max()
	_expect_pirust_forge_glow_lamp_buffs_mechanical_accuracy()
	_expect_pirust_patent_strike_disables_hero_abilities()
	_expect_static_wiring()
	_finish()


func _expect_power_track_catalog() -> void:
	for faction_id: StringName in EXPECTED_TRACKS.keys():
		var expected: Dictionary = EXPECTED_TRACKS[faction_id]
		var track: Dictionary = _faction_db.faction_power_track(faction_id)
		_expect(not track.is_empty(), "%s faction power track exists" % String(faction_id))
		_expect(String(track.get("points", "")) == String(expected.points), "%s point name follows docs" % String(faction_id))
		_expect(String(track.get("abbrev", "")) == String(expected.abbrev), "%s point abbreviation follows docs" % String(faction_id))
		var power_ids: Array[StringName] = _faction_db.faction_power_ids(faction_id)
		_expect(power_ids.size() == 5, "%s has five F1-F5 faction powers" % String(faction_id))
		for i in range(expected.powers.size()):
			var row: Array = expected.powers[i]
			var power_id: StringName = row[0]
			_expect(i < power_ids.size() and power_ids[i] == power_id, "%s slot %d power id follows docs" % [String(faction_id), i + 1])
			var power: Dictionary = _faction_db.faction_power(power_id)
			_expect(not power.is_empty(), "%s faction power data exists" % String(power_id))
			_expect(String(power.get("display_name", "")) == String(row[1]), "%s display name follows docs" % String(power_id))
			_expect(int(power.get("cost", -1)) == int(row[2]), "%s point cost follows docs" % String(power_id))
			_expect(is_equal_approx(float(power.get("cooldown", -1.0)), float(row[3])), "%s cooldown follows docs" % String(power_id))
			_expect(String(power.get("kind", "")) == String(row[4]), "%s effect kind is wired" % String(power_id))
			_expect(StringName(String(power.get("faction", ""))) == faction_id, "%s is owned by its faction" % String(power_id))
			if i == 4:
				_expect(bool(power.get("once", false)), "%s ultimate is once per match" % String(power_id))


func _expect_game_state_spend_and_cooldown() -> void:
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.add_faction_power_points(GameState.TEAM_KINGDOM, 3)
	_expect(GameState.faction_power_points_for_team(GameState.TEAM_KINGDOM) == 3, "faction power points are awarded")
	_expect(GameState.can_use_faction_power(GameState.TEAM_KINGDOM, &"dardanor_heal_banner"), "team can afford Heal Banner")
	_expect(GameState.use_faction_power(GameState.TEAM_KINGDOM, &"dardanor_heal_banner", Vector3.ZERO), "team can spend Heal Banner")
	_expect(GameState.faction_power_points_for_team(GameState.TEAM_KINGDOM) == 0, "faction power spend deducts points")
	_expect(GameState.faction_power_cooldown(GameState.TEAM_KINGDOM, &"dardanor_heal_banner") > 0.0, "faction power enters cooldown")
	GameState.reset_match()


func _expect_granmar_tally_counts_each_durable_survivor() -> void:
	var world := _new_world(&"granmar", &"mirgath", 500)
	var hearthward: Unit = _spawn_unit(world, &"hearthward", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var berserk: Unit = _spawn_unit(world, &"berserkskin", GameState.TEAM_KINGDOM, Vector3(2, 0, 0))
	var spent: Unit = _spawn_unit(world, &"axe_caster", GameState.TEAM_KINGDOM, Vector3(4, 0, 0))
	hearthward.hp = int(round(float(hearthward.max_hp) * 0.50))
	berserk.hp = int(round(float(berserk.max_hp) * 0.30))
	spent.hp = int(floor(float(spent.max_hp) * 0.20))
	GameState._award_faction_power_tick_bonus(GameState.TEAM_KINGDOM)
	_expect(GameState.faction_power_points_for_team(GameState.TEAM_KINGDOM) == 2,
		"Hearth Tally awards one point per Granmar unit that stayed above 25% HP")
	_free_world(world)


func _expect_houndar_pack_tally_requires_unit_specific_max() -> void:
	var world := _new_world(&"houndar", &"dardanor", 500)
	var alpha: Unit = _spawn_unit(world, &"alpha_pack_rider", GameState.TEAM_KINGDOM, Vector3.ZERO)
	for i in range(5):
		_spawn_unit(world, &"pup_handler", GameState.TEAM_KINGDOM, _radial_pos(7.0, i, 8))
	_expect(is_equal_approx(alpha._pack_damage_multiplier(), 1.5), "Alpha Pack Rider reaches +50% before max stacks")
	GameState._award_faction_power_tick_bonus(GameState.TEAM_KINGDOM)
	_expect(GameState.faction_power_points_for_team(GameState.TEAM_KINGDOM) == 0,
		"Pack Tally does not count Alpha Pack Rider before its own maximum stack")
	for i in range(5, 8):
		_spawn_unit(world, &"pup_handler", GameState.TEAM_KINGDOM, _radial_pos(7.0, i, 8))
	_expect(is_equal_approx(alpha._pack_damage_multiplier(), 1.0 + Unit.ALPHA_PACK_BONUS_MAX_MULT),
		"Alpha Pack Rider reaches its +75% maximum at eight stacks")
	GameState._award_faction_power_tick_bonus(GameState.TEAM_KINGDOM)
	_expect(GameState.faction_power_points_for_team(GameState.TEAM_KINGDOM) == 1,
		"Pack Tally counts Alpha Pack Rider only at its unit-specific maximum")
	_free_world(world)


func _expect_pirust_patent_strike_disables_hero_abilities() -> void:
	var world := _new_world(&"pirust", &"dardanor", 500)
	# Non-Dardanor target hero: Dardanor heroes self-apply Banner
	# Discipline (0.9x incoming damage), which would mask the raw 250.
	var target: Unit = _spawn_unit(world, &"kazran", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_set_hp(target, 700)
	_expect(target.can_use_power(&"bloodlust"), "target hero starts with usable abilities")
	GameState.add_faction_power_points(GameState.TEAM_KINGDOM, 8)
	_expect(GameState.use_faction_power(GameState.TEAM_KINGDOM, &"pirust_patent_strike", target.global_position),
		"Pirust can cast faction-power Patent Strike")
	_expect(target.hp == 450, "faction-power Patent Strike deals 250 damage")
	_expect(target.has_status_effect(&"ability_disable"), "faction-power Patent Strike applies ability-disable")
	_expect(not target.can_use_power(&"bloodlust"), "faction-power ability-disable blocks enemy hero powers")
	_free_world(world)


func _expect_pirust_forge_glow_lamp_buffs_mechanical_accuracy() -> void:
	var world := _new_world(&"pirust", &"mirgath", 500)
	var walker: Unit = _spawn_unit(world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var brassguard: Unit = _spawn_unit(world, &"brassguard", GameState.TEAM_KINGDOM, Vector3(2, 0, 2))
	var distant_walker: Unit = _spawn_unit(world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3(30, 0, 0))
	var hammerwright: Unit = _spawn_unit(world, &"hammerwright", GameState.TEAM_KINGDOM, Vector3(1, 0, 0))
	GameState.add_faction_power_points(GameState.TEAM_KINGDOM, 3)
	_expect(GameState.use_faction_power(GameState.TEAM_KINGDOM, &"pirust_forge_glow_lamp", walker.global_position),
		"Pirust can cast Forge-Glow Lamp")
	_expect(_has_vision_marker(GameState.TEAM_KINGDOM, walker.global_position, 25.0),
		"Forge-Glow Lamp reveals a 25m fog patch")
	_expect(walker.has_status_effect(&"damage_mult"), "Forge-Glow Lamp gives mechanical units +20% accuracy as damage")
	_expect(brassguard.has_status_effect(&"damage_mult"), "Forge-Glow Lamp also buffs Brassguard mechanical units")
	_expect(not distant_walker.has_status_effect(&"damage_mult"), "Forge-Glow Lamp only buffs mechanical units inside the patch")
	_expect(not hammerwright.has_status_effect(&"damage_mult"), "Forge-Glow Lamp does not buff non-mechanical units")
	var target: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	_set_hp(target, 500)
	walker.target = target
	var before_hp: int = target.hp
	walker._perform_attack()
	_expect(before_hp - target.hp == int(round(float(walker.data.damage) * 1.20)),
		"Forge-Glow Lamp converts +20% mechanical accuracy into deterministic damage")
	_free_world(world)


func _has_vision_marker(team: int, pos: Vector3, radius: float) -> bool:
	for n in get_tree().get_nodes_in_group("vision_markers_team_%d" % team):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		var marker: Node3D = n
		if marker.global_position.distance_to(pos) <= 0.1 and is_equal_approx(float(marker.get_meta("vision_range", 0.0)), radius):
			return true
	return false


func _expect_static_wiring() -> void:
	var project: String = _read_source("res://project.godot")
	for action: String in ["faction_power_1", "faction_power_2", "faction_power_3", "faction_power_4", "faction_power_5"]:
		_expect(project.contains(action), "project input map declares %s" % action)

	for token: String in [
		"KIND_FACTION_POWER",
		"_apply_faction_power",
	]:
		_expect(_read_source("res://scripts/globals/command_bus.gd").contains(token), "CommandBus wires `%s`" % token)

	for token: String in [
		"begin_faction_power",
		"faction_cast",
	]:
		_expect(_read_source("res://scripts/input/power_targeter.gd").contains(token), "PowerTargeter wires `%s`" % token)

	for token: String in [
		"faction_power_death_log",
		"_summon_recent_death_husks",
		"_expire_faction_power_summon",
	]:
		_expect(_read_source("res://scripts/globals/game_state.gd").contains(token),
			"GameState wires `%s`" % token)

	for token: String in [
		"_on_faction_power_pressed",
		"faction_power_%d",
		"begin_faction_power",
	]:
		_expect(_read_source("res://scripts/ui/hud.gd").contains(token), "HUD wires `%s`" % token)

	for token: String in [
		"HudFactionPowerBarScript",
		"faction_power_requested.emit(power_id)",
		"refresh_faction_power",
	]:
		_expect(_read_source("res://scripts/ui/hud_top_bar.gd").contains(token), "HUD top bar wires `%s`" % token)

	for token: String in [
		"power_requested.emit(power_id)",
		"GameState.can_use_faction_power",
		"\"F%d\"",
	]:
		_expect(_read_source("res://scripts/ui/hud_faction_power_bar.gd").contains(token),
			"HUD faction power bar wires `%s`" % token)

	for token: String in [
		"faction_power_state",
		"death_log",
	]:
		_expect(_read_source("res://scripts/globals/match_save.gd").contains(token), "MatchSave preserves `%s`" % token)

	_expect(_read_source("res://scripts/core/unit.gd").contains("reaping_surge"), "Unit Reaping Tithe honors Reaping Surge")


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


func _set_hp(unit: Unit, value: int) -> void:
	unit.max_hp = value
	unit.hp = value


func _radial_pos(radius: float, index: int, total: int) -> Vector3:
	var angle: float = TAU * float(index) / float(max(1, total))
	return Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


func _free_world(world: Node) -> void:
	for team: int in [GameState.TEAM_KINGDOM, GameState.TEAM_HORDE]:
		for n in get_tree().get_nodes_in_group("vision_markers_team_%d" % team):
			if is_instance_valid(n) and (n is Node):
				var marker: Node = n as Node
				marker.free()
	if world != null and is_instance_valid(world):
		world.free()
	GameState.reset_match()


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] faction power track probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
