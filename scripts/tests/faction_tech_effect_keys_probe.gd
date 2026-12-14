extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_all_catalog_effect_keys_have_unit_hooks()
	_expect_special_effect_runtime_helpers()
	_finish()


func _expect_all_catalog_effect_keys_have_unit_hooks() -> void:
	var unit_source: String = _read_source("res://scripts/core/unit.gd")
	for tech in FactionCatalog.tech_upgrade_entries():
		var effects: Dictionary = Dictionary(tech).get("effects", {}) as Dictionary
		for key in effects.keys():
			_expect(unit_source.contains(String(key)),
				"Unit references tech effect key `%s` from `%s`" % [String(key), String(Dictionary(tech).get("id", &""))])


func _expect_special_effect_runtime_helpers() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var footguard: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_KINGDOM, Vector3.ZERO)
	footguard.apply_researched_tech(&"marshals_standard")
	_expect(is_equal_approx(footguard._xp_gain_multiplier(), 1.5),
		"Marshal's Standard applies xp_gain_mult to Footguard XP credit")
	_free_world(world)

	world = _new_world(&"mirgath", &"dardanor", 1000)
	var skullpaint: Unit = _spawn_unit(world, &"skullpaint", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var base_frenzy_duration: float = skullpaint.skullpaint_frenzy_duration()
	skullpaint.apply_researched_tech(&"twin_skull_paint")
	_expect(is_equal_approx(skullpaint.skullpaint_frenzy_duration(), base_frenzy_duration * 1.25),
		"Twin-Skull Paint applies frenzy_duration_mult")
	_free_world(world)

	world = _new_world(&"sahanar", &"dardanor", 1000)
	var falcon: Unit = _spawn_unit(world, &"falcon_rider", GameState.TEAM_KINGDOM, Vector3.ZERO)
	falcon.apply_researched_tech(&"falcons_eye_vow")
	falcon.state = Unit.STATE_ATTACK_MOVE
	_expect(is_equal_approx(falcon._moving_accuracy_damage_multiplier(), 1.25),
		"Falcon's Eye Vow applies moving_accuracy_mult while firing in motion")
	falcon.state = Unit.STATE_IDLE
	_expect(is_equal_approx(falcon._moving_accuracy_damage_multiplier(), 1.0),
		"moving_accuracy_mult is inactive while stationary")
	_free_world(world)

	world = _new_world(&"granmar", &"dardanor", 1000)
	var jarl: Unit = _spawn_unit(world, &"jarl_thane", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var base_immunity_duration: float = jarl.jarl_thane_slow_immunity_duration()
	jarl.apply_researched_tech(&"stone_speak_vow")
	_expect(is_equal_approx(jarl.jarl_thane_slow_immunity_duration(), base_immunity_duration * 1.5),
		"Stone-Speak Vow applies slow_immunity_duration_mult")
	jarl.add_status_effect(&"freeze", 1.0, 1.0, jarl)
	_expect(not jarl.has_status_effect(&"freeze"), "Jarl-thane remains freeze immune after Stone-Speak Vow")
	_free_world(world)

	world = _new_world(&"pirust", &"dardanor", 1000)
	var brassguard: Unit = _spawn_unit(world, &"brassguard", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var templar: Unit = _spawn_unit(world, &"sunward_templar", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	brassguard.apply_researched_tech(&"brass_frame_vow")
	_expect(is_equal_approx(brassguard._counter_bonus_reduction_multiplier(), 0.5),
		"Brass-Frame Vow applies counter_bonus_reduction_mult")
	_expect(is_equal_approx(templar._target_counter_bonus_multiplier(1.5, brassguard), 1.25),
		"Brass-Frame Vow halves incoming bonus damage above the base hit")
	brassguard.add_status_effect(&"counter_immunity", 1.0, 1.0, brassguard)
	_expect(is_equal_approx(templar._target_counter_bonus_multiplier(1.5, brassguard), 1.0),
		"counter_immunity removes all incoming bonus damage above the base hit")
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


func _free_world(world: Node) -> void:
	if world != null and is_instance_valid(world):
		world.free()
	GameState.reset_match()


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] faction tech effect keys probe")
	get_tree().quit(0)
