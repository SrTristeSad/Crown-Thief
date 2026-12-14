extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_game_scope_doc_contract()
	_expect_skirmish_setup_exposes_only_implemented_scope()
	_expect_keep_kill_is_match_objective()
	_expect_no_dedicated_story_campaign_surface()
	_finish()


func _expect_game_scope_doc_contract() -> void:
	var game_doc: String = _read_source("res://docs/Game.md")
	for required: String in [
		"Destroy the enemy keep",
		"There is no points-based victory in V1.",
		"Campaign mode (per-faction story missions).",
		"2v2 / 3v3.",
		"Diplomatic actions during a match",
		"Naval / amphibious play.",
		"Hero permadeath",
		"All eight factions playable.",
		"One built-in map per faction climate zone (8 maps).",
	]:
		_expect(game_doc.contains(required), "Game scope doc pins `%s`" % required)


func _expect_skirmish_setup_exposes_only_implemented_scope() -> void:
	var source: String = _read_source("res://scripts/scenes/skirmish_setup.gd")
	_expect(source.contains("Objective") and source.contains("Raze enemy Keep"),
		"Skirmish setup presents the keep-kill objective")
	_expect(source.contains("All eight playable"), "Skirmish setup presents the implemented eight-faction scope")
	for forbidden: String in [
		"\"Score\"",
		"\"Last banner\"",
		"\"Difficulty\"",
		"\"Starting age\"",
		"\"Resources\"",
		"\"Reveal map\"",
		"\"Speed\"",
		"\"Time limit\"",
	]:
		_expect(not source.contains(forbidden), "Skirmish setup must not expose unimplemented V1 option `%s`" % forbidden)


func _expect_keep_kill_is_match_objective() -> void:
	var building_source: String = _read_source("res://scripts/core/building.gd")
	var game_state_source: String = _read_source("res://scripts/globals/game_state.gd")
	_expect(building_source.contains("if data.kind == FactionDB.KIND_KEEP:"),
		"Building death checks keep kind")
	_expect(building_source.contains("GameState.end_match(GameState.enemy_team_of(team))"),
		"Keep death ends the match for the opposing team")
	_expect(game_state_source.contains("signal match_ended(winner_team: int)"),
		"GameState broadcasts match winner by team")
	# Faction power tracks legitimately spend "points"; the V1 guard is only
	# against points/score *victory* conditions.
	_expect(not game_state_source.contains("victory_points")
			and not game_state_source.contains("points_to_win")
			and not game_state_source.contains("score"),
		"GameState does not expose points-based victory state")


func _expect_no_dedicated_story_campaign_surface() -> void:
	for path: String in [
		"res://scripts/scenes/main_menu.gd",
		"res://scripts/scenes/faction_select.gd",
		"res://scripts/scenes/war_room.gd",
	]:
		var source: String = _read_source(path)
		_expect(not source.contains("story mission"), "%s does not expose story-mission copy" % path)
		_expect(not source.contains("CampaignMission"), "%s does not expose a story campaign implementation" % path)
	_expect(not FileAccess.file_exists("res://scenes/campaign_mission.tscn"),
		"No dedicated campaign mission scene is shipped for V1")


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] V1 scope guard probe")
	quit(0)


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
