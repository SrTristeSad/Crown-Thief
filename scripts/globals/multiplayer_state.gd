extends Node
## MultiplayerState (autoload)
##
## Owns the 1v1 session contract shared by setup screens and match boot.
## Configuration methods do not open sockets; host_lan/join_lan do. This keeps
## probes deterministic while the runtime can still create ENet peers on demand.

const StableSerializeScript: GDScript = preload("res://scripts/globals/stable_serialize.gd")
signal lobby_changed(snapshot: Dictionary)
signal connection_status_changed(status: StringName, last_error: String)
signal ready_state_changed(summary: Dictionary)
signal reconnect_state_changed(report: Dictionary)
signal rejoin_resync_requested(report: Dictionary)

const MODE_OFFLINE := &"offline"
const MODE_LAN_HOST := &"lan_host"
const MODE_LAN_JOIN := &"lan_join"

const STATUS_IDLE := &"idle"
const STATUS_CONFIGURED := &"configured"
const STATUS_LISTENING := &"listening"
const STATUS_CONNECTING := &"connecting"
const STATUS_CONNECTED := &"connected"
const STATUS_RECONNECTING := &"reconnecting"
const STATUS_FAILED := &"failed"

const DEFAULT_ADDRESS := "127.0.0.1"
const DEFAULT_PORT := 24580
const MIN_PORT := 1024
const MAX_PORT := 65535
const MAX_CLIENTS := 1
const RECONNECT_INTERVAL := 2.0
const RECONNECT_MAX_ATTEMPTS := 8

var mode: StringName = MODE_OFFLINE
var status: StringName = STATUS_IDLE
var address: String = DEFAULT_ADDRESS
var port: int = DEFAULT_PORT
var max_clients: int = MAX_CLIENTS
var local_team: int = 1
var remote_team: int = 2
var local_faction: StringName = &"dardanor"
var remote_faction: StringName = &"mirgath"
var selected_map_path: String = ""
var match_seed: int = 0
var last_error: String = ""
var local_ready: bool = false
var remote_ready: bool = false
var remote_config_digest: String = ""
var reconnect_enabled: bool = true

var _peer: ENetMultiplayerPeer = null
var _reconnect_active: bool = false
var _reconnect_attempts: int = 0
var _reconnect_timer: float = 0.0
var _last_reconnect_reason: String = ""
var _rejoin_resync_required: bool = false
var _rejoin_resync_emit_digest: String = ""


func _ready() -> void:
	_connect_multiplayer_signals()


func _process(delta: float) -> void:
	if not _reconnect_active:
		return
	if mode != MODE_LAN_JOIN or status != STATUS_RECONNECTING:
		return
	_reconnect_timer -= delta
	if _reconnect_timer <= 0.0:
		_attempt_reconnect()


func reset_session(close_peer: bool = true) -> Dictionary:
	if close_peer:
		_close_peer()
	mode = MODE_OFFLINE
	status = STATUS_IDLE
	address = DEFAULT_ADDRESS
	port = DEFAULT_PORT
	max_clients = MAX_CLIENTS
	local_team = 1
	remote_team = 2
	local_faction = &"dardanor"
	remote_faction = &"mirgath"
	selected_map_path = ""
	match_seed = 0
	last_error = ""
	_reset_ready_state()
	_reset_reconnect_state()
	_emit_lobby_changed()
	return snapshot()


func configure_offline(human_faction: StringName = &"dardanor", ai_faction: StringName = &"mirgath",
		map_path: String = "", seed: int = 0) -> Dictionary:
	_close_peer()
	mode = MODE_OFFLINE
	status = STATUS_CONFIGURED
	address = DEFAULT_ADDRESS
	port = DEFAULT_PORT
	max_clients = MAX_CLIENTS
	local_team = 1
	remote_team = 2
	local_faction = _normalize_faction(human_faction, &"dardanor")
	remote_faction = _normalize_faction(ai_faction, &"mirgath")
	selected_map_path = map_path
	match_seed = max(0, seed)
	last_error = ""
	_reset_ready_state()
	_reset_reconnect_state()
	_emit_lobby_changed()
	return {"ok": true, "snapshot": snapshot()}


func configure_lan_host(listen_port: int = DEFAULT_PORT, host_faction: StringName = &"dardanor",
		guest_faction: StringName = &"mirgath", map_path: String = "", seed: int = 0) -> Dictionary:
	_close_peer()
	mode = MODE_LAN_HOST
	status = STATUS_CONFIGURED
	address = "0.0.0.0"
	port = clampi(listen_port, 0, MAX_PORT)
	max_clients = MAX_CLIENTS
	local_team = 1
	remote_team = 2
	local_faction = _normalize_faction(host_faction, &"dardanor")
	remote_faction = _normalize_faction(guest_faction, &"mirgath")
	selected_map_path = map_path
	match_seed = max(0, seed)
	last_error = ""
	_reset_ready_state()
	_reset_reconnect_state()
	_emit_lobby_changed()
	return validate_lobby()


func configure_lan_join(server_address: String = DEFAULT_ADDRESS, server_port: int = DEFAULT_PORT,
		guest_faction: StringName = &"dardanor", host_faction: StringName = &"mirgath",
		map_path: String = "", seed: int = 0) -> Dictionary:
	_close_peer()
	mode = MODE_LAN_JOIN
	status = STATUS_CONFIGURED
	address = server_address.strip_edges()
	port = clampi(server_port, 0, MAX_PORT)
	max_clients = MAX_CLIENTS
	local_team = 2
	remote_team = 1
	local_faction = _normalize_faction(guest_faction, &"dardanor")
	remote_faction = _normalize_faction(host_faction, &"mirgath")
	selected_map_path = map_path
	match_seed = max(0, seed)
	last_error = ""
	_reset_ready_state()
	_reset_reconnect_state()
	_emit_lobby_changed()
	return validate_lobby()


func host_lan(listen_port: int = DEFAULT_PORT, host_faction: StringName = &"dardanor",
		guest_faction: StringName = &"mirgath", map_path: String = "", seed: int = 0) -> Dictionary:
	var validation: Dictionary = configure_lan_host(listen_port, host_faction, guest_faction, map_path, seed)
	if not bool(validation.get("ok", false)):
		_mark_failed(String(validation.get("errors", [])))
		return validation
	_peer = ENetMultiplayerPeer.new()
	var err: int = _peer.create_server(port, max_clients)
	if err != OK:
		_mark_failed("create_server failed: %d" % err)
		return {"ok": false, "errors": [last_error], "snapshot": snapshot()}
	multiplayer.multiplayer_peer = _peer
	status = STATUS_LISTENING
	last_error = ""
	_emit_status()
	_emit_lobby_changed()
	return {"ok": true, "snapshot": snapshot()}


func join_lan(server_address: String = DEFAULT_ADDRESS, server_port: int = DEFAULT_PORT,
		guest_faction: StringName = &"dardanor", host_faction: StringName = &"mirgath",
		map_path: String = "", seed: int = 0) -> Dictionary:
	var validation: Dictionary = configure_lan_join(server_address, server_port, guest_faction, host_faction, map_path, seed)
	if not bool(validation.get("ok", false)):
		_mark_failed(String(validation.get("errors", [])))
		return validation
	_peer = ENetMultiplayerPeer.new()
	var err: int = _peer.create_client(address, port)
	if err != OK:
		_mark_failed("create_client failed: %d" % err)
		return {"ok": false, "errors": [last_error], "snapshot": snapshot()}
	multiplayer.multiplayer_peer = _peer
	status = STATUS_CONNECTING
	last_error = ""
	_emit_status()
	_emit_lobby_changed()
	return {"ok": true, "snapshot": snapshot()}


func disconnect_session() -> void:
	_close_peer()
	status = STATUS_CONFIGURED if mode != MODE_OFFLINE else STATUS_IDLE
	_reset_ready_state()
	_reset_reconnect_state()
	_emit_status()
	_emit_lobby_changed()


func has_multiplayer_match() -> bool:
	return mode == MODE_LAN_HOST or mode == MODE_LAN_JOIN


func is_lan_host() -> bool:
	return mode == MODE_LAN_HOST


func is_lan_join() -> bool:
	return mode == MODE_LAN_JOIN


func is_network_server() -> bool:
	return mode == MODE_LAN_HOST


func player_kind_for_team(team: int) -> int:
	if has_multiplayer_match() and (team == local_team or team == remote_team):
		return GameState.HUMAN
	if team == local_team:
		return GameState.HUMAN
	return GameState.AI


func faction_for_team(team: int) -> StringName:
	if team == local_team:
		return local_faction
	if team == remote_team:
		return remote_faction
	return &""


func apply_match_to_game_state() -> void:
	GameState.human_team = local_team
	GameState.ai_team = remote_team


func set_local_ready(ready: bool) -> Dictionary:
	local_ready = ready
	_send_ready_state()
	_emit_ready_changed()
	return ready_summary()


func set_remote_ready(ready: bool, config_digest: String = "") -> Dictionary:
	remote_ready = ready
	remote_config_digest = config_digest
	_emit_ready_changed()
	_maybe_request_rejoin_resync("remote ready")
	return ready_summary()


func both_players_ready() -> bool:
	if not has_multiplayer_match():
		return true
	return local_ready and remote_ready


func start_allowed() -> bool:
	var lobby: Dictionary = _lobby_report()
	if not (lobby.get("errors", []) as Array).is_empty():
		return false
	if not has_multiplayer_match():
		return true
	if not both_players_ready():
		return false
	if remote_config_digest != "" and remote_config_digest != match_config_digest():
		return false
	return true


func can_advance_simulation() -> bool:
	if not has_multiplayer_match():
		return true
	if status != STATUS_CONNECTED:
		return false
	return both_players_ready()


func schedule_reconnect(reason: String = "connection lost") -> Dictionary:
	if mode != MODE_LAN_JOIN or not reconnect_enabled:
		return reconnect_summary()
	_close_peer()
	if not _reconnect_active:
		_reconnect_attempts = 0
	_reconnect_active = true
	_reconnect_timer = 0.0
	_last_reconnect_reason = reason
	_rejoin_resync_required = true
	status = STATUS_RECONNECTING
	last_error = reason
	remote_ready = false
	_emit_reconnect_state("scheduled")
	_emit_ready_changed()
	_emit_status()
	return reconnect_summary()


func cancel_reconnect() -> Dictionary:
	_reconnect_active = false
	_reconnect_timer = 0.0
	_reconnect_attempts = 0
	if status == STATUS_RECONNECTING:
		status = STATUS_CONFIGURED
	_emit_reconnect_state("cancelled")
	_emit_status()
	_emit_lobby_changed()
	return reconnect_summary()


func reconnect_summary() -> Dictionary:
	return {
		"active": _reconnect_active,
		"attempts": _reconnect_attempts,
		"max_attempts": RECONNECT_MAX_ATTEMPTS,
		"interval": RECONNECT_INTERVAL,
		"reason": _last_reconnect_reason,
		"status": status,
		"needs_resync": _rejoin_resync_required,
		"mode": mode,
	}


func needs_rejoin_resync() -> bool:
	return _rejoin_resync_required


func mark_rejoin_resync_complete(snapshot_digest: String = "") -> void:
	_rejoin_resync_required = false
	_rejoin_resync_emit_digest = snapshot_digest
	_emit_reconnect_state("resynced")


func ready_summary() -> Dictionary:
	var digest: String = match_config_digest()
	return {
		"local_ready": local_ready,
		"remote_ready": remote_ready,
		"both_ready": both_players_ready(),
		"start_allowed": start_allowed(),
		"config_digest": digest,
		"remote_config_digest": remote_config_digest,
		"config_match": remote_config_digest == "" or remote_config_digest == digest,
	}


func match_config_digest() -> String:
	var payload: Dictionary = {
		"listen_port": port,
		"team_1_faction": String(_faction_for_match_team(GameState.TEAM_KINGDOM)),
		"team_2_faction": String(_faction_for_match_team(GameState.TEAM_HORDE)),
		"selected_map_path": selected_map_path,
		"match_seed": match_seed,
	}
	return "%08x" % (int(_stable_string(payload).hash()) & 0x7FFFFFFF)


func snapshot() -> Dictionary:
	return {
		"mode": mode,
		"status": status,
		"address": address,
		"port": port,
		"max_clients": max_clients,
		"local_team": local_team,
		"remote_team": remote_team,
		"local_faction": local_faction,
		"remote_faction": remote_faction,
		"selected_map_path": selected_map_path,
		"match_seed": match_seed,
		"last_error": last_error,
		"local_ready": local_ready,
		"remote_ready": remote_ready,
		"both_ready": both_players_ready(),
		"start_allowed": start_allowed(),
		"config_digest": match_config_digest(),
		"remote_config_digest": remote_config_digest,
		"reconnect_active": _reconnect_active,
		"reconnect_attempts": _reconnect_attempts,
		"needs_rejoin_resync": _rejoin_resync_required,
		"local_label": "Host" if mode == MODE_LAN_HOST else ("Guest" if mode == MODE_LAN_JOIN else "Player"),
		"remote_label": "Guest" if mode == MODE_LAN_HOST else ("Host" if mode == MODE_LAN_JOIN else "AI"),
	}


func validate_lobby() -> Dictionary:
	var report: Dictionary = _lobby_report()
	var errors: Array = report.get("errors", []) as Array
	var warnings: Array = report.get("warnings", []) as Array
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
		"snapshot": snapshot(),
	}


func _normalize_faction(faction_id: StringName, fallback: StringName) -> StringName:
	var normalized: StringName = FactionDB.normalize_faction_id(faction_id)
	if FactionDB.faction(normalized).is_empty():
		return fallback
	return normalized


func _faction_for_match_team(team: int) -> StringName:
	if local_team == team:
		return local_faction
	if remote_team == team:
		return remote_faction
	return &""


func _connect_multiplayer_signals() -> void:
	var peer_connected_cb: Callable = Callable(self, "_on_peer_connected")
	if not multiplayer.peer_connected.is_connected(peer_connected_cb):
		multiplayer.peer_connected.connect(peer_connected_cb)
	var peer_disconnected_cb: Callable = Callable(self, "_on_peer_disconnected")
	if not multiplayer.peer_disconnected.is_connected(peer_disconnected_cb):
		multiplayer.peer_disconnected.connect(peer_disconnected_cb)
	var connected_cb: Callable = Callable(self, "_on_connected_to_server")
	if not multiplayer.connected_to_server.is_connected(connected_cb):
		multiplayer.connected_to_server.connect(connected_cb)
	var failed_cb: Callable = Callable(self, "_on_connection_failed")
	if not multiplayer.connection_failed.is_connected(failed_cb):
		multiplayer.connection_failed.connect(failed_cb)
	var server_disconnected_cb: Callable = Callable(self, "_on_server_disconnected")
	if not multiplayer.server_disconnected.is_connected(server_disconnected_cb):
		multiplayer.server_disconnected.connect(server_disconnected_cb)


func _on_peer_connected(_peer_id: int) -> void:
	if mode == MODE_LAN_HOST:
		var was_resync_required: bool = _rejoin_resync_required
		status = STATUS_CONNECTED
		last_error = ""
		_send_ready_state()
		_emit_status()
		_emit_lobby_changed()
		if was_resync_required:
			_emit_reconnect_state("reconnected")
			_maybe_request_rejoin_resync("host reconnected")


func _on_peer_disconnected(_peer_id: int) -> void:
	if has_multiplayer_match():
		remote_ready = false
		_rejoin_resync_required = true
		status = STATUS_LISTENING if mode == MODE_LAN_HOST else STATUS_CONFIGURED
		_emit_reconnect_state("disconnected")
		_emit_ready_changed()
		_emit_status()


func _on_connected_to_server() -> void:
	var was_reconnecting: bool = _reconnect_active or _rejoin_resync_required
	_reconnect_active = false
	_reconnect_timer = 0.0
	status = STATUS_CONNECTED
	last_error = ""
	if was_reconnecting:
		_rejoin_resync_required = true
	_send_ready_state()
	if was_reconnecting:
		_emit_reconnect_state("reconnected")
	_emit_status()
	_emit_lobby_changed()


func _on_connection_failed() -> void:
	if mode == MODE_LAN_JOIN and _reconnect_active:
		_close_peer()
		status = STATUS_RECONNECTING
		_reconnect_timer = RECONNECT_INTERVAL
		_emit_reconnect_state("retry waiting")
		_emit_status()
		_emit_lobby_changed()
		return
	_mark_failed("connection failed")


func _on_server_disconnected() -> void:
	if mode == MODE_LAN_JOIN and reconnect_enabled:
		schedule_reconnect("server disconnected")
		return
	_mark_failed("server disconnected")


func _mark_failed(message: String) -> void:
	status = STATUS_FAILED
	last_error = message
	var emitted_ready: bool = false
	if has_multiplayer_match():
		remote_ready = false
		_rejoin_resync_required = true
		_emit_reconnect_state("disconnected")
		_emit_ready_changed()
		emitted_ready = true
	_emit_status()
	if not emitted_ready:
		_emit_lobby_changed()


func _close_peer() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	if is_inside_tree() and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null


func _attempt_reconnect() -> void:
	if mode != MODE_LAN_JOIN:
		return
	if _reconnect_attempts >= RECONNECT_MAX_ATTEMPTS:
		_reconnect_active = false
		_mark_failed("reconnect attempts exhausted")
		return
	_reconnect_attempts += 1
	_close_peer()
	_peer = ENetMultiplayerPeer.new()
	var err: int = _peer.create_client(address, port)
	if err != OK:
		_peer = null
		_reconnect_timer = RECONNECT_INTERVAL
		_emit_reconnect_state("retry failed")
		return
	if is_inside_tree():
		multiplayer.multiplayer_peer = _peer
	status = STATUS_CONNECTING
	last_error = ""
	_reconnect_timer = RECONNECT_INTERVAL
	_emit_reconnect_state("attempting")
	_emit_status()
	_emit_lobby_changed()


func _reset_reconnect_state() -> void:
	_reconnect_active = false
	_reconnect_attempts = 0
	_reconnect_timer = 0.0
	_last_reconnect_reason = ""
	_rejoin_resync_required = false
	_rejoin_resync_emit_digest = ""


func _maybe_request_rejoin_resync(reason: String) -> void:
	if not _rejoin_resync_required:
		return
	if mode != MODE_LAN_HOST:
		return
	if not can_advance_simulation():
		return
	var report: Dictionary = reconnect_summary()
	report["phase"] = "resync requested"
	report["reason"] = reason
	rejoin_resync_requested.emit(report)


func _emit_reconnect_state(phase: String) -> void:
	var report: Dictionary = reconnect_summary()
	report["phase"] = phase
	report["snapshot_digest"] = _rejoin_resync_emit_digest
	reconnect_state_changed.emit(report)


@rpc("any_peer", "call_remote", "reliable")
func _receive_remote_ready(ready: bool, config_digest: String) -> void:
	set_remote_ready(ready, config_digest)


func _send_ready_state() -> void:
	if has_multiplayer_match() and is_inside_tree():
		rpc("_receive_remote_ready", local_ready, match_config_digest())


func _reset_ready_state() -> void:
	local_ready = false
	remote_ready = false
	remote_config_digest = ""


func _lobby_report() -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	if has_multiplayer_match():
		if port < MIN_PORT or port > MAX_PORT:
			errors.append("port out of range")
		if mode == MODE_LAN_JOIN and address.strip_edges() == "":
			errors.append("address required")
		if local_team == remote_team:
			errors.append("local and remote teams collide")
		if local_faction == remote_faction:
			warnings.append("mirror faction requires team-color overlay")
	return {"errors": errors, "warnings": warnings}


func _emit_ready_changed() -> void:
	ready_state_changed.emit(ready_summary())
	_emit_lobby_changed()


func _emit_lobby_changed() -> void:
	lobby_changed.emit(snapshot())


func _emit_status() -> void:
	connection_status_changed.emit(status, last_error)


func _stable_string(value: Variant) -> String:
	return StableSerializeScript.stable_string(value)
