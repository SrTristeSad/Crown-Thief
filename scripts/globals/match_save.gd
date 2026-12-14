extends Node
## MatchSave (autoload)
##
## Three-slot match persistence. Captures the live GameState into a JSON-safe
## snapshot and can restore that snapshot into a fresh match scene.

const StableSerializeScript: GDScript = preload("res://scripts/globals/stable_serialize.gd")
signal remote_resume_requested(report: Dictionary)
signal remote_resume_received(report: Dictionary)
signal remote_resume_acknowledged(report: Dictionary)
signal remote_resume_started(report: Dictionary)
signal remote_resume_failed(report: Dictionary)

const SCHEMA_VERSION := 1
const SLOT_COUNT := 3
const SAVE_DIR := "user://saves"
const SLOT_PREFIX := "match_slot_"
const LAN_RESUME_REASON := "LAN load synchronizes the selected snapshot with the remote peer before both clients resume."
const LAN_REMOTE_UNAVAILABLE_REASON := "LAN load requires an active connected remote peer."

var _pending_remote_resume_by_digest: Dictionary = {}
var _pending_rejoin_resync: bool = false


func _ready() -> void:
	if not MultiplayerState.rejoin_resync_requested.is_connected(_on_rejoin_resync_requested):
		MultiplayerState.rejoin_resync_requested.connect(_on_rejoin_resync_requested)
	if not MultiplayerState.ready_state_changed.is_connected(_on_rejoin_ready_state_changed):
		MultiplayerState.ready_state_changed.connect(_on_rejoin_ready_state_changed)


func slot_path(slot: int) -> String:
	return "%s/%s%d.json" % [SAVE_DIR, SLOT_PREFIX, slot]


func slot_exists(slot: int) -> bool:
	return _valid_slot(slot) and FileAccess.file_exists(slot_path(slot))


func slot_summary(slot: int) -> Dictionary:
	if not _valid_slot(slot):
		return {"ok": false, "errors": ["invalid slot"], "slot": slot}
	if not slot_exists(slot):
		return {"ok": false, "errors": ["empty slot"], "slot": slot, "empty": true}
	var result: Dictionary = load_snapshot_from_path(slot_path(slot))
	if not bool(result.get("ok", false)):
		result["slot"] = slot
		return result
	var snapshot: Dictionary = result.get("snapshot", {}) as Dictionary
	var map_data: Dictionary = snapshot.get("map", {}) as Dictionary
	return {
		"ok": true,
		"slot": slot,
		"saved_at_unix": int(snapshot.get("saved_at_unix", 0)),
		"map_name": String(map_data.get("display_name", map_data.get("id", "Unknown"))),
		"match_time": float(snapshot.get("match_time", 0.0)),
		"human_faction": _player_faction(snapshot, int(snapshot.get("human_team", GameState.TEAM_KINGDOM))),
	}


func can_manual_save_load() -> bool:
	return true


func can_lan_remote_resume() -> bool:
	if not MultiplayerState.has_multiplayer_match():
		return false
	if not is_inside_tree():
		return false
	if multiplayer.multiplayer_peer == null:
		return false
	return MultiplayerState.status == MultiplayerState.STATUS_CONNECTED and MultiplayerState.both_players_ready()


func multiplayer_policy() -> Dictionary:
	if not MultiplayerState.has_multiplayer_match():
		return {
			"allow_save": true,
			"allow_load": true,
			"reason": "",
			"requires_remote_resume": false,
		}
	var remote_ready: bool = can_lan_remote_resume()
	return {
		"allow_save": true,
		"allow_load": remote_ready,
		"reason": LAN_RESUME_REASON if remote_ready else LAN_REMOTE_UNAVAILABLE_REASON,
		"requires_remote_resume": true,
	}


func capture_snapshot() -> Dictionary:
	var snapshot := {
		"ok": true,
		"schema_version": SCHEMA_VERSION,
		"saved_at_unix": Time.get_unix_time_from_system(),
		"selected_map_path": MapSession.selected_map_path,
		"selected_user_map_id": MapSession.selected_user_map_id,
		"map": _current_map_snapshot(),
		"human_team": GameState.human_team,
		"ai_team": GameState.ai_team,
		"match_time": GameState.match_time,
		"match_stats": GameState.match_stats_snapshot(),
		"faction_power_state": _capture_faction_power_state(),
		"players": _capture_players(),
		"buildings": _capture_buildings(),
		"units": _capture_units(),
		"trees": _capture_tree_props(),
		"objectives": _capture_objectives(),
	}
	var validation: Dictionary = validate_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		snapshot["ok"] = false
		snapshot["errors"] = validation.get("errors", [])
	return snapshot


func save_slot(slot: int) -> Dictionary:
	if not _valid_slot(slot):
		return {"ok": false, "errors": ["invalid slot"], "slot": slot}
	return save_snapshot_to_path(capture_snapshot(), slot_path(slot))


func read_slot(slot: int) -> Dictionary:
	if not _valid_slot(slot):
		return {"ok": false, "errors": ["invalid slot"], "slot": slot}
	return load_snapshot_from_path(slot_path(slot))


func queue_slot_load(slot: int) -> Dictionary:
	if MultiplayerState.has_multiplayer_match():
		return request_remote_resume_slot(slot)
	var result: Dictionary = read_slot(slot)
	if not bool(result.get("ok", false)):
		return result
	var snapshot: Dictionary = result.get("snapshot", {}) as Dictionary
	return _queue_snapshot_for_local_load(snapshot, slot, false, "")


func request_remote_resume_slot(slot: int) -> Dictionary:
	if not _valid_slot(slot):
		return {"ok": false, "errors": ["invalid slot"], "slot": slot}
	if not MultiplayerState.has_multiplayer_match():
		return queue_slot_load(slot)
	if not can_lan_remote_resume():
		return _remote_resume_unavailable(slot)
	var result: Dictionary = read_slot(slot)
	if not bool(result.get("ok", false)):
		return result
	var snapshot: Dictionary = result.get("snapshot", {}) as Dictionary
	return request_remote_resume_snapshot(slot, snapshot)


func request_remote_resume_snapshot(slot: int, snapshot: Dictionary) -> Dictionary:
	if not MultiplayerState.has_multiplayer_match():
		return _queue_snapshot_for_local_load(snapshot, slot, false, "")
	if not can_lan_remote_resume():
		return _remote_resume_unavailable(slot)
	var validation: Dictionary = validate_remote_resume_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		validation["slot"] = slot
		return validation
	var envelope: Dictionary = _make_remote_resume_envelope(slot, snapshot)
	var digest: String = String(envelope.get("snapshot_digest", ""))
	_pending_remote_resume_by_digest[digest] = envelope.duplicate(true)
	remote_resume_requested.emit(_remote_resume_report(envelope, "requested", true, []))
	rpc("_receive_remote_resume_request", envelope)
	return {
		"ok": true,
		"slot": slot,
		"remote_resume": true,
		"remote_resume_pending": true,
		"snapshot_digest": digest,
	}


func _on_rejoin_resync_requested(_report: Dictionary) -> void:
	if not MultiplayerState.is_lan_host():
		return
	if not GameState.match_active:
		return
	_pending_rejoin_resync = true
	_try_send_rejoin_resync()


func _on_rejoin_ready_state_changed(_summary: Dictionary) -> void:
	_try_send_rejoin_resync()


func _try_send_rejoin_resync() -> Dictionary:
	if not _pending_rejoin_resync:
		return {"ok": false, "errors": ["no rejoin resync pending"]}
	if not MultiplayerState.is_lan_host():
		return {"ok": false, "errors": ["only host sends rejoin resync"]}
	if not GameState.match_active:
		return {"ok": false, "errors": ["match inactive"]}
	if not can_lan_remote_resume():
		return {"ok": false, "errors": [LAN_REMOTE_UNAVAILABLE_REASON]}
	var result: Dictionary = request_remote_resume_snapshot(0, capture_snapshot())
	if bool(result.get("ok", false)):
		_pending_rejoin_resync = false
	return result


func pending_remote_resumes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var digests: Array = _pending_remote_resume_by_digest.keys()
	digests.sort()
	for digest in digests:
		var envelope: Dictionary = _pending_remote_resume_by_digest[digest] as Dictionary
		out.append(envelope.duplicate(true))
	return out


func clear_remote_resume_state() -> void:
	_pending_remote_resume_by_digest.clear()


func snapshot_resume_digest(snapshot: Dictionary) -> String:
	var copy: Dictionary = snapshot.duplicate(true)
	copy.erase("ok")
	copy.erase("saved_at_unix")
	return "%08x" % (int(_stable_string(copy).hash()) & 0x7FFFFFFF)


func validate_remote_resume_snapshot(snapshot: Dictionary) -> Dictionary:
	var validation: Dictionary = validate_snapshot(snapshot)
	var errors: Array[String] = []
	for error in validation.get("errors", []):
		errors.append(String(error))
	if MultiplayerState.has_multiplayer_match():
		var expected_path: String = MultiplayerState.selected_map_path
		var snapshot_path: String = String(snapshot.get("selected_map_path", ""))
		if expected_path != "" and snapshot_path != "" and expected_path != snapshot_path:
			errors.append("resume map mismatch")
		for team in [MultiplayerState.local_team, MultiplayerState.remote_team]:
			var expected_faction: StringName = MultiplayerState.faction_for_team(team)
			var saved_faction: StringName = FactionDB.normalize_faction_id(StringName(_player_faction(snapshot, team)))
			if expected_faction != &"" and saved_faction != &"" and expected_faction != saved_faction:
				errors.append("resume faction mismatch for team %d" % team)
	return {"ok": errors.is_empty(), "errors": errors}


func save_snapshot_to_path(snapshot: Dictionary, path: String) -> Dictionary:
	var validation: Dictionary = validate_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		return validation
	_ensure_save_dir_for(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "errors": ["open failed: %s" % FileAccess.get_open_error()], "path": path}
	file.store_string(JSON.stringify(snapshot, "\t"))
	file.close()
	return {"ok": true, "path": path}


func load_snapshot_from_path(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "errors": ["file not found"], "path": path}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "errors": ["open failed: %s" % FileAccess.get_open_error()], "path": path}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"ok": false, "errors": ["invalid JSON snapshot"], "path": path}
	var snapshot: Dictionary = parsed as Dictionary
	var validation: Dictionary = validate_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		validation["path"] = path
		return validation
	return {"ok": true, "path": path, "snapshot": snapshot}


func validate_snapshot(snapshot: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	if int(snapshot.get("schema_version", 0)) != SCHEMA_VERSION:
		errors.append("unsupported schema version")
	var map_value: Variant = snapshot.get("map", {})
	var map_data: Dictionary = {}
	if map_value is Dictionary:
		map_data = map_value as Dictionary
	if map_data.is_empty():
		errors.append("missing source map")
	for field: String in ["players", "buildings", "units"]:
		if not (snapshot.get(field, null) is Array):
			errors.append("missing %s array" % field)
	if snapshot.has("objectives") and not (snapshot.get("objectives", null) is Array):
		errors.append("objectives must be an array")
	if int(snapshot.get("human_team", 0)) <= 0:
		errors.append("missing human team")
	if int(snapshot.get("ai_team", 0)) <= 0:
		errors.append("missing ai team")
	return {"ok": errors.is_empty(), "errors": errors}


func restore_snapshot_into_scene(parent: Node3D, snapshot: Dictionary) -> Dictionary:
	var validation: Dictionary = validate_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		return validation
	GameState.reset_match()
	GameState.human_team = int(snapshot.get("human_team", GameState.TEAM_KINGDOM))
	GameState.ai_team = int(snapshot.get("ai_team", GameState.TEAM_HORDE))

	for player_data in snapshot.get("players", []):
		if not (player_data is Dictionary):
			continue
		var pdata: Dictionary = player_data as Dictionary
		var team: int = int(pdata.get("team", 0))
		var kind: int = int(pdata.get("kind", GameState.AI))
		var faction_id: StringName = FactionDB.normalize_faction_id(StringName(String(pdata.get("faction", ""))))
		var gold: int = int(pdata.get("gold", 0))
		GameState.register_player(team, kind, faction_id, gold)
		var player = GameState.get_player(team)
		if player != null:
			for tech in pdata.get("researched_techs", []):
				player.add_researched_tech(StringName(String(tech)))
			for respawn_entry in pdata.get("pending_hero_respawns", []):
				if respawn_entry is Dictionary:
					player.pending_hero_respawns.append((respawn_entry as Dictionary).duplicate(true))

	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var human_keep: Node = null
	var ai_keep: Node = null

	for building_data in snapshot.get("buildings", []):
		if not (building_data is Dictionary):
			continue
		var bdata: Dictionary = building_data as Dictionary
		var building: Node3D = BuildingScript.new()
		var building_id: StringName = StringName(String(bdata.get("id", "")))
		var team: int = int(bdata.get("team", 0))
		var under_construction: bool = bool(bdata.get("under_construction", false))
		building.setup(building_id, team, not under_construction)
		parent.add_child(building)
		if building.has_method("restore_from_save_dict"):
			building.restore_from_save_dict(bdata)
		else:
			_restore_building_fields(building, bdata)
		if building.has_method("is_keep") and building.is_keep():
			if team == GameState.human_team:
				human_keep = building
			elif team == GameState.ai_team:
				ai_keep = building

	for unit_data in snapshot.get("units", []):
		if not (unit_data is Dictionary):
			continue
		var udata: Dictionary = unit_data as Dictionary
		var unit: Node3D = UnitScript.new()
		var unit_id: StringName = FactionDB.normalize_unit_id(StringName(String(udata.get("id", ""))))
		unit.setup(unit_id, int(udata.get("team", 0)))
		parent.add_child(unit)
		if unit.has_method("restore_from_save_dict"):
			unit.restore_from_save_dict(udata)
		else:
			_restore_unit_fields(unit, udata)

	_restore_tree_props(parent, snapshot.get("trees", []))
	_restore_objectives(parent, snapshot.get("objectives", []))

	var match_stats_value: Variant = snapshot.get("match_stats", {})
	if match_stats_value is Dictionary:
		GameState.restore_match_stats(match_stats_value as Dictionary)
	_restore_faction_power_state(snapshot.get("faction_power_state", {}))
	GameState.match_time = float(snapshot.get("match_time", 0.0))
	return {"ok": true, "human_keep": human_keep, "ai_keep": ai_keep}


@rpc("any_peer", "call_remote", "reliable")
func _receive_remote_resume_request(envelope: Dictionary) -> void:
	var validation: Dictionary = _validate_remote_resume_envelope(envelope, true)
	var digest: String = String(envelope.get("snapshot_digest", ""))
	if not bool(validation.get("ok", false)):
		var errors: Array = validation.get("errors", []) as Array
		rpc("_receive_remote_resume_ack", digest, false, errors)
		remote_resume_failed.emit({
			"ok": false,
			"remote_resume": true,
			"snapshot_digest": digest,
			"errors": errors,
		})
		return
	remote_resume_received.emit(_remote_resume_report(envelope, "received", true, []))
	rpc("_receive_remote_resume_ack", digest, true, [])
	_start_remote_resume(envelope)


@rpc("any_peer", "call_remote", "reliable")
func _receive_remote_resume_ack(snapshot_digest: String, accepted: bool, errors: Array = []) -> void:
	var envelope: Dictionary = _pending_remote_resume_by_digest.get(snapshot_digest, {}) as Dictionary
	var report: Dictionary = {
		"ok": accepted,
		"remote_resume": true,
		"snapshot_digest": snapshot_digest,
		"accepted": accepted,
		"errors": errors,
	}
	if not accepted:
		_pending_remote_resume_by_digest.erase(snapshot_digest)
		remote_resume_failed.emit(report)
		return
	if envelope.is_empty():
		report["ok"] = false
		report["errors"] = ["unknown remote resume digest"]
		remote_resume_failed.emit(report)
		return
	remote_resume_acknowledged.emit(_remote_resume_report(envelope, "acknowledged", true, []))
	_pending_remote_resume_by_digest.erase(snapshot_digest)
	_start_remote_resume(envelope)


func _start_remote_resume(envelope: Dictionary) -> Dictionary:
	var validation: Dictionary = _validate_remote_resume_envelope(envelope, false)
	if not bool(validation.get("ok", false)):
		remote_resume_failed.emit(validation)
		return validation
	var slot: int = int(envelope.get("slot", 0))
	var snapshot: Dictionary = envelope.get("snapshot", {}) as Dictionary
	var digest: String = String(envelope.get("snapshot_digest", ""))
	var localized: Dictionary = _localized_resume_snapshot(snapshot)
	var result: Dictionary = _queue_snapshot_for_local_load(localized, slot, true, digest)
	if bool(result.get("ok", false)):
		if MultiplayerState.needs_rejoin_resync():
			MultiplayerState.mark_rejoin_resync_complete(digest)
		remote_resume_started.emit(_remote_resume_report(envelope, "started", true, []))
	else:
		remote_resume_failed.emit(result)
	return result


func _queue_snapshot_for_local_load(snapshot: Dictionary, slot: int, remote_resume: bool, digest: String) -> Dictionary:
	var validation: Dictionary = validate_snapshot(snapshot)
	if not bool(validation.get("ok", false)):
		validation["slot"] = slot
		validation["remote_resume"] = remote_resume
		return validation
	MapSession.set_pending_match_snapshot(snapshot)
	get_tree().paused = false
	SceneTransition.go("res://scenes/game.tscn")
	return {
		"ok": true,
		"slot": slot,
		"remote_resume": remote_resume,
		"snapshot_digest": digest,
	}


func _make_remote_resume_envelope(slot: int, snapshot: Dictionary) -> Dictionary:
	var snapshot_copy: Dictionary = snapshot.duplicate(true)
	return {
		"schema_version": SCHEMA_VERSION,
		"slot": slot,
		"snapshot": snapshot_copy,
		"snapshot_digest": snapshot_resume_digest(snapshot_copy),
		"config_digest": MultiplayerState.match_config_digest(),
		"sender_team": MultiplayerState.local_team,
		"receiver_team": MultiplayerState.remote_team,
		"issued_msec": Time.get_ticks_msec(),
	}


func _validate_remote_resume_envelope(envelope: Dictionary, require_remote_sender: bool) -> Dictionary:
	var errors: Array[String] = []
	if int(envelope.get("schema_version", 0)) != SCHEMA_VERSION:
		errors.append("unsupported remote resume schema")
	var snapshot: Dictionary = envelope.get("snapshot", {}) as Dictionary
	if snapshot.is_empty():
		errors.append("missing resume snapshot")
	else:
		var snapshot_validation: Dictionary = validate_remote_resume_snapshot(snapshot)
		for error in snapshot_validation.get("errors", []):
			errors.append(String(error))
	var expected_digest: String = snapshot_resume_digest(snapshot) if not snapshot.is_empty() else ""
	var actual_digest: String = String(envelope.get("snapshot_digest", ""))
	if actual_digest == "" or actual_digest != expected_digest:
		errors.append("resume snapshot digest mismatch")
	var config_digest: String = String(envelope.get("config_digest", ""))
	if config_digest != "" and config_digest != MultiplayerState.match_config_digest():
		errors.append("resume config mismatch")
	if require_remote_sender:
		if int(envelope.get("sender_team", 0)) != MultiplayerState.remote_team:
			errors.append("resume sender team mismatch")
		if int(envelope.get("receiver_team", 0)) != MultiplayerState.local_team:
			errors.append("resume receiver team mismatch")
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"remote_resume": true,
		"slot": int(envelope.get("slot", 0)),
		"snapshot_digest": actual_digest,
	}


func _localized_resume_snapshot(snapshot: Dictionary) -> Dictionary:
	var localized: Dictionary = snapshot.duplicate(true)
	if not MultiplayerState.has_multiplayer_match():
		return localized
	localized["human_team"] = MultiplayerState.local_team
	localized["ai_team"] = MultiplayerState.remote_team
	var players: Array = localized.get("players", []) as Array
	for player in players:
		if not (player is Dictionary):
			continue
		var pdata: Dictionary = player as Dictionary
		var team: int = int(pdata.get("team", 0))
		if team == MultiplayerState.local_team or team == MultiplayerState.remote_team:
			pdata["kind"] = GameState.HUMAN
	localized["players"] = players
	return localized


func _remote_resume_report(envelope: Dictionary, status: String, ok: bool, errors: Array) -> Dictionary:
	return {
		"ok": ok,
		"remote_resume": true,
		"status": status,
		"slot": int(envelope.get("slot", 0)),
		"snapshot_digest": String(envelope.get("snapshot_digest", "")),
		"sender_team": int(envelope.get("sender_team", 0)),
		"receiver_team": int(envelope.get("receiver_team", 0)),
		"errors": errors,
	}


func _capture_faction_power_state() -> Dictionary:
	var out: Dictionary = {}
	for team_key in GameState.players.keys():
		var team: int = int(team_key)
		out[str(team)] = {
			"points": GameState.faction_power_points_for_team(team),
			"cooldowns": (GameState.faction_power_cooldowns.get(team, {}) as Dictionary).duplicate(true),
			"passive_accum": float(GameState.faction_power_passive_accum.get(team, 0.0)),
			"resource_accum": int(GameState.faction_power_resource_accum.get(team, 0)),
			"once_used": (GameState.faction_power_once_used.get(team, {}) as Dictionary).duplicate(true),
			"death_log": _capture_faction_power_death_log(team),
		}
	return out


func _restore_faction_power_state(raw_state: Variant) -> void:
	if not (raw_state is Dictionary):
		return
	var state: Dictionary = raw_state as Dictionary
	for team_key in state.keys():
		var team: int = int(team_key)
		var team_state: Variant = state.get(team_key, {})
		if not (team_state is Dictionary):
			continue
		var data: Dictionary = team_state as Dictionary
		GameState.faction_power_points[team] = int(data.get("points", 0))
		GameState.faction_power_cooldowns[team] = (data.get("cooldowns", {}) as Dictionary).duplicate(true)
		GameState.faction_power_passive_accum[team] = float(data.get("passive_accum", 0.0))
		GameState.faction_power_resource_accum[team] = int(data.get("resource_accum", 0))
		GameState.faction_power_once_used[team] = (data.get("once_used", {}) as Dictionary).duplicate(true)
		GameState.faction_power_death_log[team] = _restore_faction_power_death_log(data.get("death_log", []))


func _capture_faction_power_death_log(team: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rows: Array = GameState.faction_power_death_log.get(team, []) as Array
	for row in rows:
		if not (row is Dictionary):
			continue
		var data: Dictionary = row as Dictionary
		var raw_pos: Variant = data.get("position", Vector3.ZERO)
		var pos: Vector3 = raw_pos if raw_pos is Vector3 else _array_to_v3(raw_pos)
		out.append({
			"unit_id": String(data.get("unit_id", "")),
			"position": _v3_to_array(pos),
			"time": float(data.get("time", 0.0)),
		})
	return out


func _restore_faction_power_death_log(raw_log: Variant) -> Array:
	var out: Array = []
	if not (raw_log is Array):
		return out
	for row in raw_log:
		if not (row is Dictionary):
			continue
		var data: Dictionary = row as Dictionary
		out.append({
			"unit_id": StringName(String(data.get("unit_id", ""))),
			"position": _array_to_v3(data.get("position", [0, 0, 0])),
			"time": float(data.get("time", 0.0)),
		})
	return out


func _capture_players() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var teams: Array = GameState.players.keys()
	teams.sort()
	for team_key in teams:
		var player = GameState.get_player(int(team_key))
		if player == null:
			continue
		var techs: Array[String] = []
		if player.has_method("researched_tech_ids"):
			for tech_id: StringName in player.researched_tech_ids():
				techs.append(String(tech_id))
		out.append({
			"team": int(player.team),
			"kind": int(player.kind),
			"faction": String(player.faction_id),
			"gold": int(player.gold),
			"researched_techs": techs,
			"pending_hero_respawns": player.pending_hero_respawns.duplicate(true),
		})
	return out


func _capture_buildings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for team_key in GameState.players.keys():
		var player = GameState.get_player(int(team_key))
		if player == null:
			continue
		for building in player.buildings:
			if not is_instance_valid(building):
				continue
			if "dead" in building and building.dead:
				continue
			if building.has_method("to_save_dict"):
				out.append(building.to_save_dict())
			else:
				var saved_building: Dictionary = _building_to_dict(building)
				if not saved_building.is_empty():
					out.append(saved_building)
	return out


func _capture_units() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for team_key in GameState.players.keys():
		var player = GameState.get_player(int(team_key))
		if player == null:
			continue
		for unit in player.units:
			if not is_instance_valid(unit):
				continue
			if "dead" in unit and unit.dead:
				continue
			if unit.has_method("to_save_dict"):
				out.append(unit.to_save_dict())
			else:
				var saved_unit: Dictionary = _unit_to_dict(unit)
				if not saved_unit.is_empty():
					out.append(saved_unit)
	return out


func _capture_tree_props() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tree_value in get_tree().get_nodes_in_group("regrown_trees"):
		var tree_node := tree_value as Node3D
		if tree_node == null or not is_instance_valid(tree_node):
			continue
		out.append({
			"id": String(tree_node.get_meta("id", "regrown_tree")),
			"team": int(tree_node.get_meta("team", GameState.TEAM_NEUTRAL)),
			"faction": String(tree_node.get_meta("faction", "")),
			"pos": _v3_to_array(tree_node.global_position),
			"rot_y": rad_to_deg(tree_node.rotation.y),
			"scale": float(tree_node.get_meta("scale", tree_node.scale.x)),
		})
	return out


func _capture_objectives() -> Array[Dictionary]:
	var keyed: Dictionary = {}
	var ordinal: int = 0
	for objective_value in get_tree().get_nodes_in_group("map_objectives"):
		var objective := objective_value as Node
		if objective == null or not is_instance_valid(objective):
			continue
		if not objective.has_method("to_save_dict"):
			continue
		var data: Dictionary = objective.call("to_save_dict") as Dictionary
		var objective_id: String = String(data.get("id", ""))
		keyed["%s#%04d" % [objective_id, ordinal]] = data
		ordinal += 1
	var keys: Array = keyed.keys()
	keys.sort()
	var out: Array[Dictionary] = []
	for key in keys:
		out.append(keyed[key] as Dictionary)
	return out


func _building_to_dict(building: Node) -> Dictionary:
	var node_3d: Node3D = building as Node3D
	if node_3d == null:
		return {}
	return {
		"id": String(building.get_building_id()),
		"team": int(building.get("team")),
		"pos": _v3_to_array(node_3d.global_position),
		"rot_y": rad_to_deg(node_3d.rotation.y),
		"hp": int(building.get("hp")),
		"max_hp": int(building.get("max_hp")),
		"under_construction": bool(building.get("under_construction")),
		"build_time_left": float(building.get("build_time_left")),
		"tier": int(building.get("tier")) if "tier" in building else 1,
		"queue": _string_array(building.get("queue") if "queue" in building else []),
		"current_train_left": float(building.get("current_train_left")) if "current_train_left" in building else 0.0,
		"has_rally": bool(building.get("has_rally")) if "has_rally" in building else false,
		"rally_point": _v3_to_array(building.get("rally_point") if "rally_point" in building else node_3d.global_position),
		"upgrading_producer": bool(building.get("upgrading_producer")) if "upgrading_producer" in building else false,
		"producer_upgrade_left": float(building.get("producer_upgrade_left")) if "producer_upgrade_left" in building else 0.0,
		"producer_upgrade_target": String(building.current_producer_upgrade_target()) if building.has_method("current_producer_upgrade_target") else "",
		"researching_tech": bool(building.get("researching_tech")) if "researching_tech" in building else false,
		"tech_research_left": float(building.get("tech_research_left")) if "tech_research_left" in building else 0.0,
		"tech_research_target": String(building.current_tech_research_target()) if building.has_method("current_tech_research_target") else "",
	}


func _unit_to_dict(unit: Node) -> Dictionary:
	var node_3d: Node3D = unit as Node3D
	if node_3d == null:
		return {}
	return {
		"id": String(unit.get_unit_id()),
		"team": int(unit.get("team")),
		"squad_id": String(unit.get("squad_id")) if "squad_id" in unit else "",
		"pos": _v3_to_array(node_3d.global_position),
		"rot_y": rad_to_deg(node_3d.rotation.y),
		"hp": int(unit.get("hp")),
		"max_hp": int(unit.get("max_hp")),
		"level": int(unit.get_level()) if unit.has_method("get_level") else 1,
		"xp": int(unit.get_xp()) if unit.has_method("get_xp") else 0,
		"state": Unit.STATE_IDLE,
	}


func _restore_building_fields(building: Node3D, data: Dictionary) -> void:
	building.global_position = _array_to_v3(data.get("pos", [0, 0, 0]))
	building.rotation.y = deg_to_rad(float(data.get("rot_y", 0.0)))
	building.set("hp", int(data.get("hp", building.get("hp"))))
	building.set("max_hp", int(data.get("max_hp", building.get("max_hp"))))
	if "tier" in building:
		building.set("tier", int(data.get("tier", 1)))
	if building.has_method("set_rally") and bool(data.get("has_rally", false)):
		building.set_rally(_array_to_v3(data.get("rally_point", [0, 0, 0])))


func _restore_unit_fields(unit: Node3D, data: Dictionary) -> void:
	if "squad_id" in unit:
		unit.set("squad_id", StringName(String(data.get("squad_id", ""))))
	unit.global_position = _array_to_v3(data.get("pos", [0, 0, 0]))
	unit.rotation.y = deg_to_rad(float(data.get("rot_y", 0.0)))
	unit.set("max_hp", int(data.get("max_hp", unit.get("max_hp"))))
	unit.set("hp", int(data.get("hp", unit.get("hp"))))


func _restore_tree_props(parent: Node3D, tree_props: Variant) -> void:
	if not (tree_props is Array):
		return
	for tree_value in tree_props:
		if not (tree_value is Dictionary):
			continue
		var tree_data: Dictionary = tree_value as Dictionary
		if StringName(String(tree_data.get("id", ""))) != &"regrown_tree":
			continue
		var tree_node: Node3D = MapWorldBuilder.spawn_tree_prop(
			parent,
			_array_to_v3(tree_data.get("pos", [0, 0, 0])),
			deg_to_rad(float(tree_data.get("rot_y", 0.0))),
			float(tree_data.get("scale", 1.0)),
			true,
			int(tree_data.get("team", GameState.TEAM_NEUTRAL))
		)
		tree_node.set_meta("faction", String(tree_data.get("faction", "")))


func _restore_objectives(_parent: Node3D, objective_states: Variant) -> void:
	if not (objective_states is Array):
		return
	var by_id: Dictionary = {}
	for objective_value in get_tree().get_nodes_in_group("map_objectives"):
		var objective := objective_value as Node
		if objective == null or not is_instance_valid(objective):
			continue
		var objective_id: String = String(objective.get("objective_id")) if "objective_id" in objective else String(objective.get_meta("objective_id", ""))
		if objective_id == "":
			continue
		by_id[objective_id] = objective
	for state_value in objective_states:
		if not (state_value is Dictionary):
			continue
		var state: Dictionary = state_value as Dictionary
		var objective_id: String = String(state.get("id", ""))
		var objective: Node = by_id.get(objective_id, null)
		if objective == null or not objective.has_method("restore_from_save_dict"):
			continue
		objective.call("restore_from_save_dict", state)


func _current_map_snapshot() -> Dictionary:
	var current_scene := get_tree().current_scene
	if current_scene != null and current_scene.has_meta("match_map"):
		var map_meta: Variant = current_scene.get_meta("match_map")
		if map_meta is Dictionary:
			return (map_meta as Dictionary).duplicate(true)
	if not MapSession.playtest_map.is_empty():
		return MapSession.playtest_map.duplicate(true)
	if MapSession.selected_map_path != "":
		var MapRegistryScript: GDScript = load("res://scripts/maps/map_registry.gd")
		var result: Dictionary = MapRegistryScript.load_map_path(MapSession.selected_map_path)
		if bool(result.get("ok", false)):
			return (result.get("map", {}) as Dictionary).duplicate(true)
	return _fallback_map_snapshot()


func _fallback_map_snapshot() -> Dictionary:
	var players: Array[Dictionary] = []
	for team_key in GameState.players.keys():
		var player = GameState.get_player(int(team_key))
		if player == null:
			continue
		players.append({
			"team": int(player.team),
			"kind": "human" if int(player.kind) == GameState.HUMAN else "ai",
			"faction": String(player.faction_id),
			"starting_gold": int(player.gold),
			"start": [0, 0, 0],
		})
	return {
		"schema_version": 1,
		"id": "saved_match",
		"display_name": "Saved Match",
		"size": [140.0, 140.0],
		"seed": 0,
		"ground": {"base_color": "#526b47", "patches": []},
		"players": players,
		"objects": [],
	}


func _player_faction(snapshot: Dictionary, team: int) -> String:
	for player in snapshot.get("players", []):
		if not (player is Dictionary):
			continue
		var pdata: Dictionary = player as Dictionary
		if int(pdata.get("team", 0)) == team:
			return String(pdata.get("faction", ""))
	return ""


func _ensure_save_dir_for(path: String) -> void:
	if not path.begins_with("user://"):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))


func _valid_slot(slot: int) -> bool:
	return slot >= 1 and slot <= SLOT_COUNT


func _remote_resume_unavailable(slot: int) -> Dictionary:
	return {
		"ok": false,
		"errors": [LAN_REMOTE_UNAVAILABLE_REASON],
		"slot": slot,
		"remote_resume": true,
		"remote_resume_unavailable": true,
	}


func _v3_to_array(value: Vector3) -> Array[float]:
	return [value.x, value.y, value.z]


func _array_to_v3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func _string_array(values: Variant) -> Array[String]:
	var out: Array[String] = []
	if not (values is Array):
		return out
	for value in values:
		out.append(String(value))
	return out


func _stable_string(value: Variant) -> String:
	return StableSerializeScript.stable_string(value)
