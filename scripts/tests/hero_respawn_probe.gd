extends Node
## hero_respawn_probe — BFME TODO P0-2: heroes are not permadead.
## Covers: death queues a level-scaled respawn, the timer ticks on the
## fixed-step path, the hero returns at a standing Keep with level and XP
## retained, no-Keep entries hold and retry, decoy/summon heroes stay
## dead, and pending respawns round-trip through MatchSave snapshots.
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time.

const UnitScript: GDScript = preload("res://scripts/core/unit.gd")
const BuildingScript: GDScript = preload("res://scripts/core/building.gd")

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	await _expect_death_queues_and_respawns_with_level()
	await _expect_no_keep_holds_entry()
	await _expect_decoys_do_not_respawn()
	await _expect_snapshot_round_trip()
	_finish()


func _new_world() -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 1000)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 1000)
	var world := Node3D.new()
	get_tree().root.add_child(world)
	GameState.start_match(0.0)
	return world


func _free_world(world: Node3D) -> void:
	GameState.reset_match()
	get_tree().root.remove_child(world)
	world.queue_free()


func _spawn_keep(world: Node3D, team: int) -> Node3D:
	var keep: Node3D = BuildingScript.new()
	keep.setup(&"keep", team, true)
	world.add_child(keep)
	keep.global_position = Vector3.ZERO
	return keep


func _spawn_hero(world: Node3D, unit_id: StringName, team: int) -> Unit:
	var hero: Unit = UnitScript.new()
	hero.setup(unit_id, team)
	world.add_child(hero)
	hero.global_position = Vector3(4, 0, 0)
	return hero


func _find_hero(team: int, unit_id: StringName) -> Unit:
	for n in get_tree().get_nodes_in_group("team_%d" % team):
		if n is Unit and not n.dead and (n as Unit).unit_id == unit_id:
			return n
	return null


func _expect_death_queues_and_respawns_with_level() -> void:
	var world := _new_world()
	_spawn_keep(world, GameState.TEAM_KINGDOM)
	var hero := _spawn_hero(world, &"captain_lieutenant", GameState.TEAM_KINGDOM)
	hero.gain_xp(300)
	_expect(hero.get_level() == 3, "probe hero reaches level 3 before dying")
	var queued: Array = []
	var on_queued := func(team: int, unit_id: StringName, seconds: float) -> void:
		queued.append({"team": team, "unit_id": unit_id, "seconds": seconds})
	GameState.hero_respawn_queued.connect(on_queued)
	hero.apply_damage(999999)
	GameState.hero_respawn_queued.disconnect(on_queued)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	_expect(player.pending_hero_respawns.size() == 1, "hero death queues exactly one respawn")
	_expect(queued.size() == 1, "hero_respawn_queued signal fires")
	if not player.pending_hero_respawns.is_empty():
		var entry: Dictionary = player.pending_hero_respawns[0]
		_expect(int(entry.get("level", 0)) == 3, "respawn entry records hero level")
		_expect(int(entry.get("xp", 0)) == 300, "respawn entry records hero xp")
		var want: float = GameState.HERO_RESPAWN_SECONDS_PER_LEVEL * 3.0
		_expect(absf(float(entry.get("time_left", 0.0)) - want) < 0.01,
			"respawn delay scales with level (%.0fs)" % want)
	await get_tree().process_frame
	# Advance the fixed-step respawn clock directly (the same method
	# _physics_process drives) past the full level-3 delay.
	GameState._tick_hero_respawns(GameState.HERO_RESPAWN_SECONDS_PER_LEVEL * 3.0 + 0.1)
	_expect(player.pending_hero_respawns.is_empty(), "respawn queue drains after the delay")
	var returned := _find_hero(GameState.TEAM_KINGDOM, &"captain_lieutenant")
	_expect(returned != null, "hero respawns at the Keep")
	if returned != null:
		_expect(returned.get_level() == 3, "respawned hero keeps level 3")
		_expect(returned.global_position.distance_to(Vector3.ZERO) < 16.0,
			"respawned hero appears beside the Keep")
	_free_world(world)


func _expect_no_keep_holds_entry() -> void:
	var world := _new_world()
	# No keep at all: the entry must hold at zero and retry, then spawn
	# the moment a keep stands.
	var hero := _spawn_hero(world, &"captain_lieutenant", GameState.TEAM_KINGDOM)
	hero.apply_damage(999999)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	_expect(player.pending_hero_respawns.size() == 1, "keepless death still queues a respawn")
	GameState._tick_hero_respawns(GameState.HERO_RESPAWN_SECONDS_PER_LEVEL * 4.0)
	_expect(player.pending_hero_respawns.size() == 1, "respawn holds while no Keep stands")
	_spawn_keep(world, GameState.TEAM_KINGDOM)
	GameState._tick_hero_respawns(0.1)
	_expect(player.pending_hero_respawns.is_empty(), "held respawn fires once a Keep stands")
	_expect(_find_hero(GameState.TEAM_KINGDOM, &"captain_lieutenant") != null,
		"held hero returns at the new Keep")
	_free_world(world)


func _expect_decoys_do_not_respawn() -> void:
	var world := _new_world()
	_spawn_keep(world, GameState.TEAM_KINGDOM)
	var decoy := _spawn_hero(world, &"captain_lieutenant", GameState.TEAM_KINGDOM)
	decoy.set_meta("mirage_decoy", true)
	decoy.apply_damage(999999)
	var summon := _spawn_hero(world, &"captain_lieutenant", GameState.TEAM_KINGDOM)
	summon.set_meta("temporary_summon", true)
	summon.apply_damage(999999)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	_expect(player.pending_hero_respawns.is_empty(), "decoy and summoned heroes stay dead")
	_free_world(world)


func _expect_snapshot_round_trip() -> void:
	var world := _new_world()
	_spawn_keep(world, GameState.TEAM_KINGDOM)
	_spawn_keep(world, GameState.TEAM_HORDE)
	var hero := _spawn_hero(world, &"captain_lieutenant", GameState.TEAM_KINGDOM)
	hero.gain_xp(100)
	hero.apply_damage(999999)
	var snapshot: Dictionary = MatchSave.capture_snapshot()
	_expect(bool(snapshot.get("ok", false)), "snapshot captures with a pending respawn")
	var found := false
	for pdata in snapshot.get("players", []):
		if pdata is Dictionary and int((pdata as Dictionary).get("team", -1)) == GameState.TEAM_KINGDOM:
			var pending: Array = (pdata as Dictionary).get("pending_hero_respawns", []) as Array
			found = pending.size() == 1 and int((pending[0] as Dictionary).get("level", 0)) == 2
	_expect(found, "snapshot records the pending respawn with its level")

	get_tree().root.remove_child(world)
	world.queue_free()
	var restored_world := Node3D.new()
	get_tree().root.add_child(restored_world)
	var restore_result: Dictionary = MatchSave.restore_snapshot_into_scene(restored_world, snapshot)
	_expect(bool(restore_result.get("ok", false)), "snapshot restores into a fresh scene")
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	_expect(player != null and player.pending_hero_respawns.size() == 1,
		"restored player carries the pending respawn")
	GameState.match_active = true
	GameState._tick_hero_respawns(GameState.HERO_RESPAWN_SECONDS_PER_LEVEL * 2.0 + 0.1)
	_expect(_find_hero(GameState.TEAM_KINGDOM, &"captain_lieutenant") != null,
		"restored respawn completes after loading")
	GameState.reset_match()
	get_tree().root.remove_child(restored_world)
	restored_world.queue_free()


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
	else:
		_failures.append(label)
		printerr("FAIL: %s" % label)


func _finish() -> void:
	if _failures.is_empty():
		print("[PASS] hero respawn probe")
		get_tree().quit(0)
	else:
		printerr("hero respawn probe: %d failure(s)" % _failures.size())
		get_tree().quit(1)
