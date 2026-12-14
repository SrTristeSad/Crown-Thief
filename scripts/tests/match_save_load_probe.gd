extends Node
## Runs scene-bound (extends Node, launched via
## scenes/tests/match_save_load_probe.tscn) so autoloads resolve at parse
## time — the bare `--script` path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_project_autoload()
	_expect_map_session_pending_snapshot_api()
	_expect_hud_pause_save_controls()
	_expect_manual_slot_load_routes_to_game_scene()
	_expect_game_setup_restores_pending_snapshot()
	_expect_multiplayer_save_policy()
	await _expect_snapshot_capture_and_round_trip()
	_finish()


func _expect_project_autoload() -> void:
	var autoload_path: Variant = ProjectSettings.get_setting("autoload/MatchSave", "")
	_expect(String(autoload_path) == "*res://scripts/globals/match_save.gd", "MatchSave is registered as a project autoload")
	_expect(int(MatchSave.SLOT_COUNT) == 3, "MatchSave exposes three manual slots")


func _expect_map_session_pending_snapshot_api() -> void:
	_expect(MapSession.has_method("set_pending_match_snapshot"), "MapSession can queue a saved match snapshot")
	_expect(MapSession.has_method("has_pending_match_snapshot"), "MapSession reports pending saved match snapshots")
	_expect(MapSession.has_method("consume_pending_match_snapshot"), "MapSession consumes pending saved match snapshots")

	var snapshot := {"schema_version": 1, "map": {"id": "probe_map"}, "players": [], "buildings": [], "units": []}
	MapSession.set_pending_match_snapshot(snapshot)
	_expect(MapSession.has_pending_match_snapshot(), "MapSession marks queued saved match snapshot")
	var consumed: Dictionary = MapSession.consume_pending_match_snapshot()
	var consumed_map: Dictionary = consumed.get("map", {}) as Dictionary
	_expect(String(consumed_map.get("id", "")) == "probe_map", "MapSession returns the queued saved match snapshot")
	_expect(not MapSession.has_pending_match_snapshot(), "MapSession clears pending saved match snapshot after consume")


func _expect_hud_pause_save_controls() -> void:
	var hud_source := _read_source("res://scripts/ui/hud.gd")
	var pause_source := _read_source("res://scripts/ui/hud_pause_panel.gd")
	_expect(not hud_source.is_empty(), "HUD source opens for save/load control probe")
	_expect(not pause_source.is_empty(), "HUD pause panel source opens for save/load control probe")
	_expect(pause_source.contains("for slot: int in range(1, MatchSave.SLOT_COUNT + 1)"), "pause panel exposes every MatchSave slot")
	_expect(pause_source.contains("save_requested.emit(slot)"), "pause panel save buttons emit their own slot")
	_expect(pause_source.contains("load_requested.emit(slot)"), "pause panel load buttons emit their own slot")
	_expect(hud_source.contains("_pause_panel.connect(\"save_requested\", _on_save_slot)"), "HUD receives pause-panel save requests")
	_expect(hud_source.contains("_pause_panel.connect(\"load_requested\", _on_load_slot)"), "HUD receives pause-panel load requests")
	_expect(hud_source.contains("KEY_S") and hud_source.contains("_on_save_slot(1)"), "HUD paused save hotkey routes to slot 1")
	_expect(hud_source.contains("KEY_L") and hud_source.contains("_on_load_slot(1)"), "HUD paused load hotkey routes to slot 1")
	_expect(pause_source.contains("MatchSave.multiplayer_policy()"), "pause panel reads MatchSave multiplayer policy")
	_expect(pause_source.contains("save_btn.disabled") and pause_source.contains("load_btn.disabled"), "pause panel disables save/load buttons when policy blocks them")


func _expect_manual_slot_load_routes_to_game_scene() -> void:
	var match_save_source := _read_source("res://scripts/globals/match_save.gd")
	_expect(not match_save_source.is_empty(), "MatchSave source opens for manual slot load route probe")
	_expect(match_save_source.contains("func queue_slot_load(slot: int) -> Dictionary:"), "MatchSave exposes queue_slot_load")
	_expect(match_save_source.contains("var result: Dictionary = read_slot(slot)"), "queue_slot_load reads the selected slot")
	_expect(match_save_source.contains("var snapshot: Dictionary = result.get(\"snapshot\", {}) as Dictionary"), "queue_slot_load extracts the loaded snapshot")
	_expect(match_save_source.contains("return _queue_snapshot_for_local_load(snapshot, slot, false, \"\")"), "offline queue_slot_load enters local load queue")
	_expect(match_save_source.contains("MapSession.set_pending_match_snapshot(snapshot)"), "local load queues snapshot through MapSession")
	_expect(match_save_source.contains("get_tree().paused = false"), "local load unpauses before scene reload")
	_expect(match_save_source.contains("SceneTransition.go(\"res://scenes/game.tscn\")"), "local load reloads the match scene through the transition overlay")


func _expect_game_setup_restores_pending_snapshot() -> void:
	var setup_source := _read_source("res://scripts/scenes/game_setup.gd")
	_expect(not setup_source.is_empty(), "GameSetup source opens for saved match restore route probe")
	_expect(setup_source.contains("if MapSession.has_pending_match_snapshot():"), "GameSetup detects pending saved match snapshots")
	_expect(setup_source.contains("_pending_match_snapshot = MapSession.consume_pending_match_snapshot()"), "GameSetup consumes the pending snapshot once")
	_expect(setup_source.contains("return saved_map.duplicate(true)"), "GameSetup resolves the saved source map before default maps")
	_expect(setup_source.contains("MapWorldBuilderScript.build_match_environment(self, map)"), "GameSetup rebuilds saved terrain before restoring actors")
	_expect(setup_source.contains("MatchSave.restore_snapshot_into_scene(self, _pending_match_snapshot)"), "GameSetup restores the saved actors into the scene")
	_expect(setup_source.contains("var start_time: float = float(_pending_match_snapshot.get(\"match_time\", 0.0))"), "GameSetup reads saved match time")
	_expect(setup_source.contains("GameState.start_match(start_time)"), "GameSetup starts restored matches at saved time")


func _expect_multiplayer_save_policy() -> void:
	_expect(MatchSave.has_method("can_manual_save_load"), "MatchSave exposes can_manual_save_load")
	_expect(MatchSave.has_method("can_lan_remote_resume"), "MatchSave exposes LAN remote resume readiness")
	_expect(MatchSave.has_method("multiplayer_policy"), "MatchSave exposes multiplayer_policy")
	_expect(MatchSave.has_method("request_remote_resume_slot"), "MatchSave exposes synchronized LAN resume request")
	_expect(MatchSave.has_method("snapshot_resume_digest"), "MatchSave exposes stable resume snapshot digest")
	_expect(MatchSave.has_method("validate_remote_resume_snapshot"), "MatchSave validates remote resume snapshots")
	MultiplayerState.configure_lan_host(24580, &"dardanor", &"mirgath", "res://maps/forest_crossing.json", 77)
	var policy: Dictionary = MatchSave.multiplayer_policy()
	_expect(bool(policy.get("allow_save", false)), "LAN policy allows local snapshot save")
	_expect(bool(policy.get("requires_remote_resume", false)), "LAN policy marks loads as remote-resume synchronized")
	_expect(not bool(policy.get("allow_load", true)), "Disconnected LAN policy blocks load until remote peer is connected")
	_expect(String(policy.get("reason", "")).contains("remote peer"), "Disconnected LAN policy explains remote peer requirement")

	var snapshot: Dictionary = _minimal_valid_snapshot()
	var digest_a: String = String(MatchSave.snapshot_resume_digest(snapshot))
	var digest_b: String = String(MatchSave.snapshot_resume_digest(snapshot.duplicate(true)))
	_expect(digest_a != "" and digest_a == digest_b, "resume snapshot digest is stable")
	var remote_validation: Dictionary = MatchSave.validate_remote_resume_snapshot(snapshot)
	_expect(bool(remote_validation.get("ok", false)), "matching LAN resume snapshot validates")
	var bad_snapshot: Dictionary = snapshot.duplicate(true)
	var bad_players: Array = bad_snapshot.get("players", []) as Array
	bad_players[0]["faction"] = "ashen"
	bad_snapshot["players"] = bad_players
	_expect(not bool(MatchSave.validate_remote_resume_snapshot(bad_snapshot).get("ok", true)), "LAN resume validation rejects faction mismatch")

	var match_save_source := _read_source("res://scripts/globals/match_save.gd")
	_expect(match_save_source.contains("@rpc(\"any_peer\", \"call_remote\", \"reliable\")"), "LAN resume uses reliable RPC")
	_expect(match_save_source.contains("_receive_remote_resume_request"), "LAN resume receives remote snapshot requests")
	_expect(match_save_source.contains("_receive_remote_resume_ack"), "LAN resume waits for remote acknowledgement")
	_expect(match_save_source.contains("_localized_resume_snapshot"), "LAN resume localizes human/remote teams per peer")
	MultiplayerState.reset_session(false)


func _expect_snapshot_capture_and_round_trip() -> void:
	_reset_probe_match()
	var world := Node3D.new()
	get_tree().root.add_child(world)

	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	_expect(BuildingScript != null, "Building script loads for save probe")
	_expect(UnitScript != null, "Unit script loads for save probe")
	if BuildingScript == null or UnitScript == null:
		get_tree().root.remove_child(world)
		world.queue_free()
		return

	var keep: Node3D = BuildingScript.new()
	keep.setup(&"keep", GameState.TEAM_KINGDOM, true)
	world.add_child(keep)
	keep.global_position = Vector3(-12, 0, 8)
	keep.rotation.y = deg_to_rad(35.0)
	keep.hp = 777
	keep.set_rally(Vector3(-4, 0, 4))

	var tower: Node3D = BuildingScript.new()
	tower.setup(&"tower", GameState.TEAM_KINGDOM, true)
	world.add_child(tower)
	tower.global_position = Vector3(-16, 0, 12)
	tower.tier = 3
	tower.max_hp = tower.get_effective_max_hp()
	tower.hp = 900

	var hero: Node3D = UnitScript.new()
	hero.setup(&"captain_lieutenant", GameState.TEAM_KINGDOM)
	world.add_child(hero)
	hero.global_position = Vector3(-8, 0, 6)
	hero.hp = 120
	hero.squad_id = &"probe_squad_alpha"
	if hero.has_method("gain_xp"):
		hero.gain_xp(300)

	var enemy: Node3D = UnitScript.new()
	enemy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	world.add_child(enemy)
	enemy.global_position = Vector3(8, 0, -6)
	enemy.hp = 80

	GameState.match_time = 123.5
	var human = GameState.get_player(GameState.TEAM_KINGDOM)
	human.gold = 4321
	human.add_researched_tech(&"dardanor_tempered_mail")

	var snapshot: Dictionary = MatchSave.capture_snapshot()
	_expect(bool(snapshot.get("ok", false)), "MatchSave capture returns ok")
	_expect(float(snapshot.get("match_time", 0.0)) >= 123.5, "snapshot records match time")
	var saved_players: Array = snapshot.get("players", []) as Array
	var saved_buildings: Array = snapshot.get("buildings", []) as Array
	var saved_units: Array = snapshot.get("units", []) as Array
	_expect(saved_players.size() == 2, "snapshot records both players")
	_expect(saved_buildings.size() >= 2, "snapshot records live buildings")
	_expect(saved_units.size() >= 2, "snapshot records live units")
	_expect(_snapshot_has_player_gold(snapshot, GameState.TEAM_KINGDOM, 4321), "snapshot records player gold")
	_expect(_snapshot_has_research(snapshot, GameState.TEAM_KINGDOM, &"dardanor_tempered_mail"), "snapshot records researched tech")
	_expect(_snapshot_has_building(snapshot, &"tower", GameState.TEAM_KINGDOM, 3, 900), "snapshot records tower tier and hp")
	_expect(_snapshot_has_unit(snapshot, &"captain_lieutenant", GameState.TEAM_KINGDOM), "snapshot records hero unit")
	_expect(_snapshot_has_unit_squad_id(snapshot, &"captain_lieutenant", GameState.TEAM_KINGDOM, &"probe_squad_alpha"), "snapshot records unit squad_id")

	var save_path := "user://match_save_probe.json"
	var save_result: Dictionary = MatchSave.save_snapshot_to_path(snapshot, save_path)
	_expect(bool(save_result.get("ok", false)), "MatchSave writes snapshot JSON")
	var load_result: Dictionary = MatchSave.load_snapshot_from_path(save_path)
	_expect(bool(load_result.get("ok", false)), "MatchSave reads snapshot JSON")
	var loaded: Dictionary = load_result.get("snapshot", {}) as Dictionary
	var loaded_validation: Dictionary = MatchSave.validate_snapshot(loaded)
	_expect(bool(loaded_validation.get("ok", false)), "loaded snapshot validates")
	_expect(_snapshot_has_building(loaded, &"tower", GameState.TEAM_KINGDOM, 3, 900), "loaded snapshot preserves tower tier and hp")
	_expect(_snapshot_has_unit_squad_id(loaded, &"captain_lieutenant", GameState.TEAM_KINGDOM, &"probe_squad_alpha"), "loaded snapshot preserves unit squad_id")

	# Restore into a fresh world and verify registration was rebuilt.
	get_tree().root.remove_child(world)
	world.queue_free()
	var restored_world := Node3D.new()
	get_tree().root.add_child(restored_world)
	var restore_result: Dictionary = MatchSave.restore_snapshot_into_scene(restored_world, loaded)
	_expect(bool(restore_result.get("ok", false)), "MatchSave restores snapshot into a scene")
	var restored_human = GameState.get_player(GameState.TEAM_KINGDOM)
	_expect(restored_human != null, "restored human player exists")
	if restored_human != null:
		_expect(restored_human.gold == 4321, "restored player gold matches snapshot")
		_expect(restored_human.has_researched_tech(&"dardanor_tempered_mail"), "restored researched tech matches snapshot")
	_expect(_find_building(restored_world, &"tower", GameState.TEAM_KINGDOM) != null, "restored tower exists")
	var restored_hero: Node = _find_unit(restored_world, &"captain_lieutenant", GameState.TEAM_KINGDOM)
	_expect(restored_hero != null, "restored hero exists")
	_expect(restored_hero != null and StringName(String(restored_hero.get("squad_id"))) == &"probe_squad_alpha", "restored hero squad_id matches snapshot")

	get_tree().root.remove_child(restored_world)
	restored_world.queue_free()
	GameState.reset_match()


func _reset_probe_match() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 500)


func _snapshot_has_player_gold(snapshot: Dictionary, team: int, gold: int) -> bool:
	for player in snapshot.get("players", []):
		if not (player is Dictionary):
			continue
		var pdata: Dictionary = player as Dictionary
		if int(pdata.get("team", 0)) == team and int(pdata.get("gold", -1)) == gold:
			return true
	return false


func _snapshot_has_research(snapshot: Dictionary, team: int, tech_id: StringName) -> bool:
	for player in snapshot.get("players", []):
		if not (player is Dictionary):
			continue
		var pdata: Dictionary = player as Dictionary
		if int(pdata.get("team", 0)) != team:
			continue
		for saved_tech in pdata.get("researched_techs", []):
			if StringName(String(saved_tech)) == tech_id:
				return true
	return false


func _snapshot_has_building(snapshot: Dictionary, building_id: StringName, team: int, tier: int, hp: int) -> bool:
	for building in snapshot.get("buildings", []):
		if not (building is Dictionary):
			continue
		var bdata: Dictionary = building as Dictionary
		if StringName(String(bdata.get("id", ""))) == building_id and int(bdata.get("team", 0)) == team:
			return int(bdata.get("tier", 0)) == tier and int(bdata.get("hp", -1)) == hp
	return false


func _snapshot_has_unit(snapshot: Dictionary, unit_id: StringName, team: int) -> bool:
	for unit in snapshot.get("units", []):
		if not (unit is Dictionary):
			continue
		var udata: Dictionary = unit as Dictionary
		if StringName(String(udata.get("id", ""))) == unit_id and int(udata.get("team", 0)) == team:
			return true
	return false


func _snapshot_has_unit_squad_id(snapshot: Dictionary, unit_id: StringName, team: int, squad: StringName) -> bool:
	for unit in snapshot.get("units", []):
		if not (unit is Dictionary):
			continue
		var udata: Dictionary = unit as Dictionary
		if StringName(String(udata.get("id", ""))) == unit_id and int(udata.get("team", 0)) == team:
			return StringName(String(udata.get("squad_id", ""))) == squad
	return false


func _find_building(root_node: Node, building_id: StringName, team: int) -> Node:
	for child: Node in root_node.get_children():
		if child.has_method("get_building_id") and child.get_building_id() == building_id and int(child.get("team")) == team:
			return child
	return null


func _find_unit(root_node: Node, unit_id: StringName, team: int) -> Node:
	for child: Node in root_node.get_children():
		if child.has_method("get_unit_id") and child.get_unit_id() == unit_id and int(child.get("team")) == team:
			return child
	return null


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] match save/load probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _minimal_valid_snapshot() -> Dictionary:
	return {
		"ok": true,
		"schema_version": MatchSave.SCHEMA_VERSION,
		"saved_at_unix": 1,
		"selected_map_path": "res://maps/forest_crossing.json",
		"selected_user_map_id": "",
		"map": {
			"schema_version": 1,
			"id": "forest_crossing",
			"display_name": "Forest Crossing",
			"size": [140.0, 140.0],
			"seed": 77,
			"ground": {"base_color": "#526b47", "patches": []},
			"players": [],
			"objects": [],
		},
		"human_team": GameState.TEAM_KINGDOM,
		"ai_team": GameState.TEAM_HORDE,
		"match_time": 10.0,
		"players": [
			{"team": GameState.TEAM_KINGDOM, "kind": GameState.HUMAN, "faction": "dardanor", "gold": 500, "researched_techs": []},
			{"team": GameState.TEAM_HORDE, "kind": GameState.HUMAN, "faction": "mirgath", "gold": 500, "researched_techs": []},
		],
		"buildings": [],
		"units": [],
	}


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source
