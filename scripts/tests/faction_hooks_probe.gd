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
	_expect_mechanical_frame()
	_expect_throng_wages()
	_expect_granmar_cost_penalty()
	_expect_banner_discipline()
	_expect_pack_bonus()
	_expect_reaping_tithe()
	_expect_censurer_chant_build_speed()
	_expect_caravan_routes()
	_expect_cold_endurance()
	_expect_forest_walk()
	_finish()


func _expect_mechanical_frame() -> void:
	_expect(_faction_db.damage_after_bonus(&"melee", &"cavalry", 100, &"dardanor", &"mirgath") == 175,
		"normal counter triangle still applies")
	_expect(_faction_db.damage_after_bonus(&"melee", &"cavalry", 100, &"pirust", &"mirgath") == 100,
		"Pirust attacker ignores counter-triangle bonus")
	_expect(_faction_db.damage_after_bonus(&"melee", &"cavalry", 100, &"dardanor", &"pirust") == 100,
		"Pirust defender ignores counter-triangle bonus")


func _expect_throng_wages() -> void:
	var pit_reaver: Dictionary = _faction_db.unit(&"pit_reaver")
	_expect(int(pit_reaver.get("cost", 0)) == 44, "Mirgath melee cost receives 20% Throng Wages discount")
	_expect(float(pit_reaver.get("train_time", 0.0)) > 3.5, "Mirgath melee train time receives Throng Wages slowdown")
	var world := _new_world(&"mirgath", &"dardanor")
	var attacker: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	attacker.data = attacker.data.duplicate(true)
	attacker.data["damage"] = 999
	attacker.target = target
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before: int = player.gold
	attacker._perform_attack()
	_expect(player.gold == before + Unit.THRONG_WAGES_KILL_GOLD, "Mirgath Throng Wages grants fixed kill gold")
	_free_world(world)


func _expect_granmar_cost_penalty() -> void:
	var hearthward: Dictionary = _faction_db.unit(&"hearthward")
	_expect(int(hearthward.get("cost", 0)) == 63, "Granmar unit cost receives 25% Cold Endurance penalty")
	_expect(is_equal_approx(float(hearthward.get("train_time", 0.0)), 10.4), "Granmar unit train time receives 30% Cold Endurance penalty")


func _expect_banner_discipline() -> void:
	var world := _new_world(&"dardanor", &"mirgath")
	var defender: Unit = _spawn_unit(world, &"footguard", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var attacker: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	var before: int = defender.hp
	defender.apply_damage(10, attacker)
	_expect(before - defender.hp == 9, "Dardanor Banner Discipline reduces incoming damage by 10%")
	_free_world(world)


func _expect_pack_bonus() -> void:
	var world := _new_world(&"houndar", &"mirgath")
	var attacker: Unit = _spawn_unit(world, &"tooth_and_claw", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	for i in range(3):
		_spawn_unit(world, &"pup_handler", GameState.TEAM_KINGDOM, Vector3(float(i + 1), 0, 1))
	attacker.target = target
	var before: int = target.hp
	attacker._perform_attack()
	_expect(before - target.hp == 13, "Houndar Pack Bonus adds +10% damage per nearby ally")
	_free_world(world)


func _expect_reaping_tithe() -> void:
	var world := _new_world(&"ashen", &"mirgath")
	var ashen: Unit = _spawn_unit(world, &"censurer", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var victim: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(2, 0, 0))
	ashen.hp = ashen.max_hp - 10
	var before: int = ashen.hp
	var expected_heal: int = max(1, int(round(float(ashen.max_hp) * Unit.REAPING_TITHE_HEAL_RATIO)))
	victim.apply_damage(999, ashen)
	_expect(ashen.hp == min(ashen.max_hp, before + expected_heal), "Ashen Reaping Tithe heals nearby Ashen unit on death")
	_free_world(world)


func _expect_censurer_chant_build_speed() -> void:
	var world := _new_world(&"ashen", &"dardanor")
	var censurer: Unit = _spawn_unit(world, &"censurer", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var mason: Unit = _spawn_unit(world, &"mason", GameState.TEAM_HORDE, Vector3(8, 0, 0))
	censurer._build_pending_id = &"farm"
	censurer._build_target_pos = Vector3(2, 0, 0)
	censurer._spawn_pending_building()
	mason._build_pending_id = &"farm"
	mason._build_target_pos = Vector3(10, 0, 0)
	mason._spawn_pending_building()
	var censurer_building: Building = censurer._build_spawned as Building
	var mason_building: Building = mason._build_spawned as Building
	_expect(censurer._builder_build_speed_multiplier() > mason._builder_build_speed_multiplier(),
		"Censurer exposes a faster builder chant multiplier")
	_expect(censurer_building != null and mason_building != null,
		"test builders spawn comparable construction sites")
	_expect(censurer_building.build_time_left < mason_building.build_time_left,
		"Censurer chant reduces construction time")
	_expect(is_equal_approx(censurer_building.build_time_left * Unit.CENSURER_BUILD_SPEED_MULT, mason_building.build_time_left),
		"Censurer chant is the documented +15% build speed")
	censurer.hp = 10
	censurer._tick_censurer_chant(1.0)
	_expect(censurer.hp == 9, "Censurer chant drains 1 HP/sec while building")
	censurer._build_spawned = null
	censurer._tick_censurer_chant(3.0)
	_expect(censurer.hp == 10, "Censurer chant regenerates out of combat")
	_free_world(world)


func _expect_caravan_routes() -> void:
	var world := _new_world(&"sahanar", &"mirgath")
	var builder: Unit = _spawn_unit(world, &"wayfarer", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before: int = player.gold
	builder._tick_caravan_routes(0.5)
	_expect(player.gold == before + 1, "Sahanar Caravan Routes grants +2 gold/sec while idle")
	var before_move: int = player.gold
	builder.state = Unit.STATE_MOVE
	builder._tick_caravan_routes(2.0)
	_expect(player.gold == before_move + 1, "Sahanar Caravan Routes grants +0.5 gold/sec while moving")
	_free_world(world)


func _expect_cold_endurance() -> void:
	var world := _new_world(&"granmar", &"mirgath")
	var unit: Unit = _spawn_unit(world, &"hearthward", GameState.TEAM_KINGDOM, Vector3.ZERO)
	unit.hp = unit.max_hp - 5
	unit._tick_cold_endurance(1.0)
	var after_one_second: int = unit.hp
	unit._tick_cold_endurance(1.0)
	_expect(after_one_second == unit.max_hp - 5, "Granmar Cold Endurance waits before healing")
	_expect(unit.hp == unit.max_hp - 4, "Granmar Cold Endurance heals after idle delay")
	_free_world(world)


func _expect_forest_walk() -> void:
	var world := _new_world(&"verdant", &"mirgath")
	var unit: Unit = _spawn_unit(world, &"thornblade", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var base_speed: float = float(unit.data.move_speed)
	_spawn_tree(world, Vector3(1, 0, 0))
	_spawn_tree(world, Vector3(2, 0, 0))
	_expect(is_equal_approx(unit.get_effective_move_speed(), base_speed), "Verdant Forest Walk stays off below tree-cluster threshold")
	_spawn_tree(world, Vector3(3, 0, 0))
	_expect(unit.get_effective_move_speed() > base_speed, "Verdant Forest Walk increases speed inside tree cluster")
	_expect(is_equal_approx(unit.get_effective_vision_range(18.0), 19.0), "Verdant Forest Walk adds vision inside tree cluster")
	_free_world(world)


func _new_world(human_faction: StringName, ai_faction: StringName) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, 100)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, ai_faction, 100)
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
	print("[PASS] faction hooks probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
