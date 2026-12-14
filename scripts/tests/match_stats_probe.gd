extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_game_state_records_match_stats()
	_expect_match_save_snapshots_match_stats()
	_expect_results_screen_reads_match_stats()
	_finish()


func _expect_game_state_records_match_stats() -> void:
	_reset_probe_match()
	GameState.start_match()

	GameState.add_gold(GameState.TEAM_KINGDOM, 75)
	GameState.spend(GameState.TEAM_KINGDOM, 25)
	GameState.record_unit_spawned(GameState.TEAM_KINGDOM, true)
	GameState.record_unit_spawned(GameState.TEAM_KINGDOM, true)
	GameState.record_unit_spawned(GameState.TEAM_KINGDOM, false)
	GameState.record_unit_death(GameState.TEAM_HORDE, GameState.TEAM_KINGDOM, false, true, true)
	GameState.record_unit_death(GameState.TEAM_KINGDOM, GameState.TEAM_HORDE, true, false, true)
	GameState.record_building_destroyed(GameState.TEAM_HORDE, GameState.TEAM_KINGDOM, true)

	var human_stats: Dictionary = GameState.match_stats_for_team(GameState.TEAM_KINGDOM)
	var foe_stats: Dictionary = GameState.match_stats_for_team(GameState.TEAM_HORDE)
	_expect(int(human_stats.get("resources_gathered", 0)) == 75, "positive gold adds to resources gathered")
	_expect(int(human_stats.get("peak_units", 0)) == 2, "combat spawns update peak army without counting builders")
	_expect(int(human_stats.get("current_units", 0)) == 1, "combat unit death decrements current army count")
	_expect(int(human_stats.get("units_killed", 0)) == 1, "killer team records unit kill")
	_expect(int(human_stats.get("hero_kills", 0)) == 1, "hero killer records hero kill credit")
	_expect(int(human_stats.get("units_lost", 0)) == 1, "victim team records unit loss")
	_expect(int(human_stats.get("hero_deaths", 0)) == 1, "victim team records hero death")
	_expect(int(human_stats.get("buildings_razed", 0)) == 1, "killer team records building razed")
	_expect(int(human_stats.get("keeps_razed", 0)) == 1, "killer team records keep razed")
	_expect(int(foe_stats.get("units_killed", 0)) == 1, "opponent kill stats are independent")

	human_stats["units_killed"] = 999
	_expect(int(GameState.match_stats_for_team(GameState.TEAM_KINGDOM).get("units_killed", 0)) == 1,
		"match_stats_for_team returns a defensive copy")


func _expect_match_save_snapshots_match_stats() -> void:
	_reset_probe_match()
	GameState.start_match(42.0)
	GameState.add_gold(GameState.TEAM_KINGDOM, 120)
	GameState.record_unit_spawned(GameState.TEAM_KINGDOM, true)
	GameState.record_unit_death(GameState.TEAM_HORDE, GameState.TEAM_KINGDOM, false, false, true)

	var snapshot: Dictionary = MatchSave.capture_snapshot()
	_expect(snapshot.has("match_stats"), "MatchSave snapshot includes match stats")
	_expect(_snapshot_team_stat(snapshot, GameState.TEAM_KINGDOM, "resources_gathered") == 120,
		"snapshot records resources gathered")
	_expect(_snapshot_team_stat(snapshot, GameState.TEAM_KINGDOM, "units_killed") == 1,
		"snapshot records unit kills")
	var world := Node3D.new()
	get_tree().root.add_child(world)
	var restore_result: Dictionary = MatchSave.restore_snapshot_into_scene(world, snapshot)
	_expect(bool(restore_result.get("ok", false)), "MatchSave restores snapshot with match stats")
	_expect(int(GameState.match_stats_for_team(GameState.TEAM_KINGDOM).get("resources_gathered", 0)) == 120,
		"restored match stats preserve resources gathered")
	get_tree().root.remove_child(world)
	world.queue_free()


func _expect_results_screen_reads_match_stats() -> void:
	var source_file: FileAccess = FileAccess.open("res://scripts/scenes/results_screen.gd", FileAccess.READ)
	_expect(source_file != null, "Results screen source can be read")
	if source_file == null:
		return
	var source: String = source_file.get_as_text()
	source_file.close()
	_expect(not source.contains("STUB_STATS"), "Results screen no longer uses deterministic stub stats")
	_expect(source.contains("last_match_stats"), "Results screen reads MapSession.last_match_stats")
	_expect(source.contains("STAT_ROWS: Array[Dictionary]"), "Results screen maps display rows to stat keys")
	_expect(not source.contains("Replay system " + "arrives"), "Results screen does not expose disabled replay placeholder copy")
	_expect(not source.contains("Watch " + "replay"), "Results screen does not render unavailable replay action")
	_expect(not source.contains("REPLAY " + "SAVED"), "Results screen does not claim a replay file exists")
	_expect_results_tally_binds_real_stats(source)


func _expect_results_tally_binds_real_stats(source: String) -> void:
	for token: String in [
		"var human_team: int = MapSession.last_match_human_team",
		"var foe_team: int = GameState.enemy_team_of(human_team)",
		"var p_stats: Dictionary = _stats_for_team(human_team)",
		"var f_stats: Dictionary = _stats_for_team(foe_team)",
		"var you: String = _format_stat(p_stats, key)",
		"var foe: String = _format_stat(f_stats, key)",
		"func _stats_for_team(team: int) -> Dictionary:",
		"_match_stats.get(team, _match_stats.get(str(team), {}))",
		"func _format_stat(stats: Dictionary, key: String) -> String:",
		"var human_stats: Dictionary = _stats_for_team(MapSession.last_match_human_team)",
		"Peak army %s",
		"resources %s",
		"unit trades %s / %s",
	]:
		_expect(source.contains(token), "Results screen binds real match-stats token `%s`" % token)


func _reset_probe_match() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 500)


func _snapshot_team_stat(snapshot: Dictionary, team: int, key: String) -> int:
	var stats: Dictionary = snapshot.get("match_stats", {}) as Dictionary
	var team_stats: Dictionary = stats.get(team, stats.get(str(team), {})) as Dictionary
	return int(team_stats.get(key, 0))


func _finish() -> void:
	GameState.reset_match()
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] match stats probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
