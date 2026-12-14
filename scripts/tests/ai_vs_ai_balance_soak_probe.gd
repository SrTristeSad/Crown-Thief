extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

const MAP_PATH := "res://maps/forest_crossing.json"  # fallback only
const MapCatalogScript := preload("res://scripts/data/map_catalog.gd")
const MATCH_SECONDS := 1500.0  # Game.md standard match: 15-25 min
const TIME_SCALE := 20.0
const STARTING_GOLD := 1000
const MAX_FIELD_WIN_SHARE := 0.60

const EXPECTED_FACTIONS: Array[StringName] = [
	&"dardanor",
	&"mirgath",
	&"verdant",
	&"ashen",
	&"sahanar",
	&"granmar",
	&"pirust",
	&"houndar",
]

var _failures: PackedStringArray = []
var _results: Dictionary = {}
var _matchup_rows: Array[Dictionary] = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	var previous_scale: float = Engine.time_scale
	Engine.time_scale = TIME_SCALE
	_reset_results()
	# Sharding: post-merge matches run long enough that the serial 56-match
	# sweep takes hours. Set BOTE_SOAK_FACTION_A to run only that faction's
	# matchups-as-A; tools/run_balance_soak_sharded.sh launches all eight
	# shards in parallel and aggregates the field-share guardrail.
	var shard: StringName = StringName(OS.get_environment("BOTE_SOAK_FACTION_A"))
	for faction_a: StringName in EXPECTED_FACTIONS:
		if shard != &"" and faction_a != shard:
			continue
		for faction_b: StringName in EXPECTED_FACTIONS:
			if faction_a == faction_b:
				continue
			await _run_matchup(faction_a, faction_b)
	Engine.time_scale = previous_scale
	if shard == &"":
		# The field-outlier guardrail needs the full matrix; sharded runs
		# defer it to the aggregator.
		_expect_no_field_outlier()
	print("[AI_BALANCE_REPORT] %s" % JSON.stringify(_report(), "\t"))
	_finish()


func _run_matchup(faction_a: StringName, faction_b: StringName) -> void:
	var world := Node3D.new()
	get_tree().root.add_child(world)
	var winner: Dictionary = {"team": GameState.TEAM_NEUTRAL}
	var on_match_ended := func(winner_team: int) -> void:
		winner["team"] = winner_team
	GameState.match_ended.connect(on_match_ended)

	var matchup_map_path: String = _neutral_map_path(faction_a, faction_b)
	var map_result: Dictionary = MapRegistry.load_map_path(matchup_map_path)
	_expect(bool(map_result.get("ok", false)), "AI balance map loads: %s" % matchup_map_path)
	if not bool(map_result.get("ok", false)):
		_cleanup_world(world, on_match_ended)
		return

	MapSession.clear()
	MultiplayerState.configure_offline(&"dardanor", &"mirgath", matchup_map_path, 0)
	var map_data: Dictionary = _match_map(map_result.get("map", {}) as Dictionary, faction_a, faction_b)
	var ctx: Dictionary = MapWorldBuilder.build_match_world(world, map_data)
	_expect(bool(ctx.get("ok", false)), "AI balance world builds for %s vs %s" % [String(faction_a), String(faction_b)])
	if not bool(ctx.get("ok", false)):
		_cleanup_world(world, on_match_ended)
		return

	_attach_ai(world, GameState.TEAM_KINGDOM)
	_attach_ai(world, GameState.TEAM_HORDE)
	GameState.start_match()
	while GameState.match_active and GameState.match_time < MATCH_SECONDS:
		await get_tree().physics_frame

	var winner_team: int = int(winner.get("team", GameState.TEAM_NEUTRAL))
	var ended_by: String = "keep"
	if winner_team == GameState.TEAM_NEUTRAL:
		winner_team = _decide_score_winner(GameState.TEAM_KINGDOM, GameState.TEAM_HORDE)
		ended_by = "score"
	_matchup_rows.append({
		"a": String(faction_a),
		"b": String(faction_b),
		"map": matchup_map_path.get_file().get_basename(),
		"winner": String(faction_a) if winner_team == GameState.TEAM_KINGDOM else (String(faction_b) if winner_team == GameState.TEAM_HORDE else "draw"),
		"ended_by": ended_by,
		"duration": snappedf(GameState.match_time, 0.1),
		"keep_hp_a": snappedf(_keep_hp_ratio(GameState.TEAM_KINGDOM), 0.01),
		"keep_hp_b": snappedf(_keep_hp_ratio(GameState.TEAM_HORDE), 0.01),
	})
	_record_result(faction_a, faction_b, winner_team)
	_cleanup_world(world, on_match_ended)


func _match_map(base_map: Dictionary, faction_a: StringName, faction_b: StringName) -> Dictionary:
	var map_data: Dictionary = base_map.duplicate(true)
	var players: Array = []
	for player_value in map_data.get("players", []):
		if not (player_value is Dictionary):
			continue
		var player: Dictionary = (player_value as Dictionary).duplicate(true)
		var team: int = int(player.get("team", 0))
		player["kind"] = "ai"
		player["starting_gold"] = STARTING_GOLD
		if team == GameState.TEAM_KINGDOM:
			player["faction"] = String(faction_a)
		elif team == GameState.TEAM_HORDE:
			player["faction"] = String(faction_b)
		players.append(player)
	map_data["players"] = players
	return map_data


func _attach_ai(world: Node3D, team: int) -> void:
	var keep: Node3D = _team_keep(team)
	_expect(keep != null, "AI balance keep exists for team %d" % team)
	if keep == null:
		return
	var AIScript: GDScript = load("res://scripts/ai/ai_controller.gd")
	var ai: Node = AIScript.new()
	ai.team = team
	ai.difficulty = 1.0
	ai.keep_path = keep.get_path()
	world.add_child(ai)


func _team_keep(team: int) -> Node3D:
	var keeps: Array = get_tree().root.get_tree().get_nodes_in_group("keep_team_%d" % team)
	for keep_value in keeps:
		var keep: Node3D = keep_value as Node3D
		if keep != null and is_instance_valid(keep):
			return keep
	return null


func _decide_score_winner(team_a: int, team_b: int) -> int:
	# Primary tiebreak: progress toward the actual win condition — the team
	# that has battered the ENEMY keep further down is ahead. The previous
	# economy/army-size score measured hoarding and handed 86% of timed-out
	# matches to the two tempo factions (2026-06-12 instrumented run).
	var enemy_keep_a: float = _keep_hp_ratio(team_b)  # lower = A is winning
	var enemy_keep_b: float = _keep_hp_ratio(team_a)
	if not is_equal_approx(enemy_keep_a, enemy_keep_b):
		return team_a if enemy_keep_a < enemy_keep_b else team_b
	var score_a: float = _team_score(team_a)
	var score_b: float = _team_score(team_b)
	if is_equal_approx(score_a, score_b):
		return GameState.TEAM_NEUTRAL
	return team_a if score_a > score_b else team_b


func _keep_hp_ratio(team: int) -> float:
	var total_hp: float = 0.0
	var total_max: float = 0.0
	for n in get_tree().root.get_tree().get_nodes_in_group("keep_team_%d" % team):
		if n is Node3D and is_instance_valid(n):
			total_hp += float(n.get("hp"))
			total_max += float(n.get("max_hp"))
	if total_max <= 0.0:
		return 0.0
	return total_hp / total_max


func _team_score(team: int) -> float:
	var player = GameState.get_player(team)
	var gold: float = float(player.gold) if player != null else 0.0
	var keeps_alive: int = get_tree().root.get_tree().get_nodes_in_group("keep_team_%d" % team).size()
	var buildings_alive: int = get_tree().root.get_tree().get_nodes_in_group("buildings_team_%d" % team).size()
	var combat_units := 0
	for unit_value in get_tree().root.get_tree().get_nodes_in_group("team_%d" % team):
		var unit: Unit = unit_value as Unit
		if unit == null or not is_instance_valid(unit):
			continue
		if unit.has_method("can_attack") and unit.can_attack():
			combat_units += 1
	var stats: Dictionary = GameState.match_stats_for_team(team)
	return float(keeps_alive) * 100000.0 \
		+ float(buildings_alive) * 1000.0 \
		+ float(combat_units) * 100.0 \
		+ float(stats.get("units_killed", 0)) * 50.0 \
		+ float(stats.get("resources_gathered", 0)) \
		+ gold


func _reset_results() -> void:
	_results.clear()
	for faction_id: StringName in EXPECTED_FACTIONS:
		_results[faction_id] = {
			"wins": 0,
			"losses": 0,
			"draws": 0,
			"matches": 0,
		}


func _record_result(faction_a: StringName, faction_b: StringName, winner_team: int) -> void:
	var result_a: Dictionary = _results[faction_a] as Dictionary
	var result_b: Dictionary = _results[faction_b] as Dictionary
	result_a["matches"] = int(result_a.get("matches", 0)) + 1
	result_b["matches"] = int(result_b.get("matches", 0)) + 1
	match winner_team:
		GameState.TEAM_KINGDOM:
			result_a["wins"] = int(result_a.get("wins", 0)) + 1
			result_b["losses"] = int(result_b.get("losses", 0)) + 1
		GameState.TEAM_HORDE:
			result_b["wins"] = int(result_b.get("wins", 0)) + 1
			result_a["losses"] = int(result_a.get("losses", 0)) + 1
		_:
			result_a["draws"] = int(result_a.get("draws", 0)) + 1
			result_b["draws"] = int(result_b.get("draws", 0)) + 1


func _expect_no_field_outlier() -> void:
	for faction_id: StringName in EXPECTED_FACTIONS:
		var result: Dictionary = _results[faction_id] as Dictionary
		var decided: int = int(result.get("wins", 0)) + int(result.get("losses", 0))
		if decided <= 0:
			continue
		var field_win_share: float = float(result.get("wins", 0)) / float(decided)
		_expect(field_win_share <= MAX_FIELD_WIN_SHARE,
			"%s AI-vs-AI field win share %.1f%% stays under %.0f%%" % [
				String(faction_id),
				field_win_share * 100.0,
				MAX_FIELD_WIN_SHARE * 100.0,
			])


func _neutral_map_path(faction_a: StringName, faction_b: StringName) -> String:
	# Home-map advantage is real (forest maps hand Verdant its forest-walk
	# bonuses every fight), so each matchup runs on a deterministic NEUTRAL
	# map — one whose signature faction is neither combatant.
	var candidates: Array[String] = []
	for entry: Dictionary in MapCatalogScript.skirmish_maps():
		var sig: StringName = StringName(String(entry.get("signature_faction", "")))
		if sig == faction_a or sig == faction_b:
			continue
		var path: String = String(entry.get("path", ""))
		if path != "":
			candidates.append(path)
	if candidates.is_empty():
		return MAP_PATH
	var index: int = EXPECTED_FACTIONS.find(faction_a) * EXPECTED_FACTIONS.size() \
		+ EXPECTED_FACTIONS.find(faction_b)
	return candidates[index % candidates.size()]


func _report() -> Dictionary:
	var out: Dictionary = {
		"map_path": "neutral rotation (see _neutral_map_path)",
		"match_seconds": MATCH_SECONDS,
		"time_scale": TIME_SCALE,
		"max_field_win_share": MAX_FIELD_WIN_SHARE,
		"results": {},
		"matchups": _matchup_rows,
	}
	var results: Dictionary = out["results"] as Dictionary
	for faction_id: StringName in EXPECTED_FACTIONS:
		var result: Dictionary = (_results[faction_id] as Dictionary).duplicate(true)
		var decided: int = int(result.get("wins", 0)) + int(result.get("losses", 0))
		result["field_win_share"] = float(result.get("wins", 0)) / float(decided) if decided > 0 else 0.0
		results[String(faction_id)] = result
	return out


func _cleanup_world(world: Node, ended_callable: Callable) -> void:
	if GameState.match_ended.is_connected(ended_callable):
		GameState.match_ended.disconnect(ended_callable)
	if world != null and is_instance_valid(world):
		if world.get_parent() != null:
			world.get_parent().remove_child(world)
		world.free()
	GameState.reset_match()
	MapSession.clear()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] AI-vs-AI balance soak probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
