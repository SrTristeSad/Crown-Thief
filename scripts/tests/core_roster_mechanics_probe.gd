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
	_expect_bleed_mechanics()
	_expect_area_attack_mechanics()
	_expect_horse_archer_moving_fire()
	_expect_wolfback_freeze_and_jarl_immunity()
	_expect_wayfarer_extended_build_radius()
	await _expect_husk_bearer_rebirth_once()
	_finish()


func _expect_bleed_mechanics() -> void:
	var world := _new_world(&"verdant", &"mirgath", 1000)
	var thornblade: Unit = _spawn_unit(world, &"thornblade", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	thornblade.target = target
	thornblade._perform_attack()
	var after_hit: int = target.hp
	target._tick_status_effects(1.0)
	_expect(after_hit - target.hp == 4, "Thornblade bleed ticks for 4 damage/sec")
	thornblade._perform_attack()
	var after_refresh: int = target.hp
	target._tick_status_effects(1.0)
	_expect(after_refresh - target.hp == 4, "Thornblade bleed refreshes instead of stacking from same source")
	_free_world(world)

	world = _new_world(&"houndar", &"mirgath", 1000)
	var tooth: Unit = _spawn_unit(world, &"tooth_and_claw", GameState.TEAM_KINGDOM, Vector3.ZERO)
	target = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	tooth.target = target
	tooth._perform_attack()
	after_hit = target.hp
	target._tick_status_effects(1.0)
	_expect(after_hit - target.hp == 5, "Tooth-and-claw bleed ticks for 5 damage/sec")
	_free_world(world)


func _expect_area_attack_mechanics() -> void:
	var world := _new_world(&"mirgath", &"sahanar", 1000)
	var reaver: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var primary: Unit = _spawn_unit(world, &"curved_blade", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	var secondary: Unit = _spawn_unit(world, &"curved_blade", GameState.TEAM_HORDE, Vector3(1.6, 0, 0))
	reaver.target = primary
	var before_secondary: int = secondary.hp
	reaver._perform_attack()
	_expect(before_secondary - secondary.hp == 9, "Pit Reaver cleaves one nearby secondary target")
	_free_world(world)

	world = _new_world(&"granmar", &"mirgath", 1000)
	var axe: Unit = _spawn_unit(world, &"axe_caster", GameState.TEAM_KINGDOM, Vector3.ZERO)
	primary = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(5, 0, 0))
	secondary = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(6.5, 0, 0))
	axe.target = primary
	before_secondary = secondary.hp
	axe._perform_attack()
	_expect(before_secondary - secondary.hp == 15, "Throwing-axe Caster splashes full damage in 2.5m")
	_free_world(world)

	world = _new_world(&"ashen", &"mirgath", 1000)
	var lobber: Unit = _spawn_unit(world, &"pyre_lobber", GameState.TEAM_KINGDOM, Vector3.ZERO)
	primary = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(5, 0, 0))
	secondary = _spawn_unit(world, &"bone_slinger", GameState.TEAM_HORDE, Vector3(8, 0, 0))
	lobber.target = primary
	before_secondary = secondary.hp
	lobber._perform_attack()
	_expect(before_secondary - secondary.hp == 16, "Pyre Lobber splashes full damage in 4m")
	var after_splash: int = secondary.hp
	secondary._tick_status_effects(1.0)
	_expect(after_splash - secondary.hp == 10, "Pyre Lobber burn ticks for 10 damage/sec")
	_free_world(world)

	world = _new_world(&"pirust", &"mirgath", 1000)
	var walker: Unit = _spawn_unit(world, &"steam_walker", GameState.TEAM_KINGDOM, Vector3.ZERO)
	primary = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	secondary = _spawn_unit(world, &"drudge", GameState.TEAM_HORDE, Vector3(1.5, 0, 0))
	secondary.max_hp = 1000
	secondary.hp = 1000
	walker.target = primary
	walker._perform_attack()
	_expect(secondary.hp == secondary.max_hp, "Steam Walker does not splash on non-killing hits")
	walker.data = walker.data.duplicate(true)
	walker.data["damage"] = 999
	walker.target = primary
	before_secondary = secondary.hp
	walker._perform_attack()
	_expect(before_secondary - secondary.hp == int(round(999.0 * Unit.STEAM_WALKER_KILL_SPLASH_FALLOFF)),
		"Steam Walker splashes 50% damage in 1m only on kill")
	_free_world(world)


func _expect_horse_archer_moving_fire() -> void:
	var world := _new_world(&"sahanar", &"mirgath", 1000)
	var archer: Unit = _spawn_unit(world, &"horse_archer", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(6, 0, 0))
	archer.state = Unit.STATE_ATTACK_MOVE
	archer.move_target = Vector3(20, 0, 0)
	var before: int = target.hp
	var acquired: bool = archer._try_auto_acquire_enemy()
	_expect(not acquired, "Horse Archer does not stop when firing during attack-move")
	_expect(archer.state == Unit.STATE_ATTACK_MOVE, "Horse Archer remains attack-moving after firing")
	_expect(target.hp < before, "Horse Archer fires while moving")
	_free_world(world)


func _expect_wolfback_freeze_and_jarl_immunity() -> void:
	var world := _new_world(&"granmar", &"mirgath", 1000)
	var wolfback: Unit = _spawn_unit(world, &"wolfback", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var target: Unit = _spawn_unit(world, &"pit_reaver", GameState.TEAM_HORDE, Vector3(1, 0, 0))
	wolfback.target = target
	wolfback._perform_attack()
	_expect(target.has_status_effect(&"freeze"), "Tundra Wolfback applies freeze on hit")
	_expect(target._is_hard_disabled(), "freeze hard-disables target briefly")
	target._tick_status_effects(Unit.WOLFBACK_FREEZE_DURATION)
	_expect(not target.has_status_effect(&"freeze"), "Wolfback freeze expires after 200ms")
	_free_world(world)

	world = _new_world(&"granmar", &"mirgath", 1000)
	wolfback = _spawn_unit(world, &"wolfback", GameState.TEAM_HORDE, Vector3.ZERO)
	var jarl: Unit = _spawn_unit(world, &"jarl_thane", GameState.TEAM_KINGDOM, Vector3(1, 0, 0))
	wolfback.target = jarl
	wolfback._perform_attack()
	_expect(not jarl.has_status_effect(&"freeze"), "Glacier-bound Jarl-thane ignores freeze effects")
	_free_world(world)


func _expect_wayfarer_extended_build_radius() -> void:
	var world := _new_world(&"sahanar", &"mirgath", 1000)
	_spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var PlacementScript: GDScript = load("res://scripts/input/placement_ghost.gd")
	var placement: Node = PlacementScript.new()
	world.add_child(placement)
	placement._building_id = &"farm"
	placement._data = _faction_db.building(&"farm")
	Selection.clear()
	_expect(not placement._is_valid_placement(Vector3(80, 0, 0)), "normal builders cannot place beyond 60m build radius")
	var wayfarer: Unit = _spawn_unit(world, &"wayfarer", GameState.TEAM_KINGDOM, Vector3(3, 0, 0))
	Selection.select_units([wayfarer])
	_expect(placement._is_valid_placement(Vector3(80, 0, 0)), "Sahanar Wayfarer extends placement radius")
	_free_world(world)


func _expect_husk_bearer_rebirth_once() -> void:
	var world := _new_world(&"ashen", &"dardanor", 1000)
	var husk: Unit = _spawn_unit(world, &"husk_bearer", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before: int = player.units.size()
	husk.apply_damage(999, null)
	await get_tree().create_timer(Unit.HUSK_REBIRTH_DELAY + 0.1).timeout
	_expect(player.units.size() == before, "Husk Bearer re-rises once after its first death")
	var reborn: Unit = _find_unit(player.units, &"husk_bearer")
	_expect(reborn != null, "reborn Husk Bearer exists")
	if reborn != null:
		_expect(reborn.hp == int(round(float(reborn.max_hp) * Unit.HUSK_REBIRTH_HP_RATIO)),
			"reborn Husk Bearer returns at 50% HP")
		reborn.apply_damage(999, null)
		await get_tree().process_frame
		_expect(player.units.size() == before - 1, "reborn Husk Bearer dies permanently")
	_free_world(world)


func _find_unit(units: Array, unit_id: StringName) -> Unit:
	for u in units:
		if is_instance_valid(u) and u is Unit and u.get_unit_id() == unit_id:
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
	Selection.clear()
	if world != null and is_instance_valid(world):
		world.free()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] core roster mechanics probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
