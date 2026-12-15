extends Node
## CommandBus (autoload)
##
## Deterministic player-command router. Local input creates serializable command
## dictionaries; the bus applies them locally and forwards them by reliable RPC
## when a multiplayer session is active.

const StableSerializeScript: GDScript = preload("res://scripts/globals/stable_serialize.gd")
const CrownPlayerFormation = preload("res://scripts/input/crown_player_formation.gd")
signal command_submitted(command: Dictionary)
signal command_applied(command: Dictionary, result: Dictionary)
signal command_rejected(command: Dictionary, reason: String)
signal lockstep_command_queued(command: Dictionary)
signal lockstep_tick_processed(tick: int, applied: Array)
signal sync_heartbeat_checked(report: Dictionary)
signal desync_detected(report: Dictionary)

const HISTORY_LIMIT := 128
const POSITION_QUANTUM := 0.001
const SYNC_HISTORY_LIMIT := 64
const SYNC_INTERVAL := 1.0
const LOCKSTEP_TICK_RATE := 20
const LOCKSTEP_INPUT_DELAY_TICKS := 2
const LOCKSTEP_MAX_FUTURE_TICKS := 120
const LOCKSTEP_MAX_TICK_DRIFT := 4
const LOCKSTEP_ORDER_HISTORY_LIMIT := 256
const UNIT_STATE_DEAD := 4
const PLAYER_MARCH_REFRESH := 0.25
const REF_META := &"command_ref"
const REF_PREFIX := "cmd://"
const REF_UNIT := &"unit"
const REF_BUILDING := &"building"

const KIND_MOVE := &"move"
const KIND_ATTACK_MOVE := &"attack_move"
const KIND_ATTACK_TARGET := &"attack_target"
const KIND_REPAIR := &"repair"
const KIND_HARVEST := &"harvest"
const KIND_STOP := &"stop"
const KIND_RALLY := &"rally"
const KIND_TRAIN_UNIT := &"train_unit"
const KIND_UPGRADE_TOWER := &"upgrade_tower"
const KIND_SET_GATE := &"set_gate"
const KIND_UPGRADE_PRODUCER := &"upgrade_producer"
const KIND_RESEARCH_TECH := &"research_tech"
const KIND_BUILD_STRUCTURE := &"build_structure"
const KIND_HERO_POWER := &"hero_power"
const KIND_FACTION_POWER := &"faction_power"

const SUPPORTED_KINDS: Array[StringName] = [
	KIND_MOVE,
	KIND_ATTACK_MOVE,
	KIND_ATTACK_TARGET,
	KIND_REPAIR,
	KIND_HARVEST,
	KIND_STOP,
	KIND_RALLY,
	KIND_TRAIN_UNIT,
	KIND_UPGRADE_TOWER,
	KIND_SET_GATE,
	KIND_UPGRADE_PRODUCER,
	KIND_RESEARCH_TECH,
	KIND_BUILD_STRUCTURE,
	KIND_HERO_POWER,
	KIND_FACTION_POWER,
]

var _player_marches: Dictionary = {}
var _next_player_march_id: int = 1
var _player_march_accum: float = 0.0
var _sequence_by_team: Dictionary = {}
var _history: Array[Dictionary] = []
var _last_command: Dictionary = {}
var _applied_command_keys: Dictionary = {}
var _applied_sequence_checksums: Dictionary = {}
var _ref_counter_by_scope: Dictionary = {}
var _registered_by_ref: Dictionary = {}
var _sync_history: Array[Dictionary] = []
var _last_desync_report: Dictionary = {}
var _sync_accum: float = 0.0
var _desync_locked: bool = false
var _lockstep_tick: int = 0
var _lockstep_accum: float = 0.0
var _pending_lockstep_by_tick: Dictionary = {}
var _queued_command_keys: Dictionary = {}
var _queued_sequence_checksums: Dictionary = {}
var _lockstep_order_by_tick: Dictionary = {}
var _lockstep_order_history: Array[Dictionary] = []


func reset_history() -> void:
	_sequence_by_team.clear()
	_history.clear()
	_last_command = {}
	_applied_command_keys.clear()
	_applied_sequence_checksums.clear()


func reset_match_refs() -> void:
	_ref_counter_by_scope.clear()
	_registered_by_ref.clear()


func reset_for_match() -> void:
	_clear_player_marches()
	reset_history()
	reset_match_refs()
	reset_sync_state()
	reset_lockstep_state()


func _process(delta: float) -> void:
	if not _should_send_sync_heartbeat():
		return
	_sync_accum += delta
	if _sync_accum < SYNC_INTERVAL:
		return
	_sync_accum = 0.0
	rpc("_receive_remote_heartbeat", make_sync_heartbeat())


func _physics_process(delta: float) -> void:
	if GameState.match_active and not MultiplayerState.has_multiplayer_match() and MultiplayerState.can_advance_simulation():
		_tick_player_marches(delta)
	if not _should_advance_lockstep():
		return
	_lockstep_accum += delta
	var step: float = 1.0 / float(LOCKSTEP_TICK_RATE)
	while _lockstep_accum + 0.000001 >= step:
		_lockstep_accum -= step
		process_lockstep_tick(_lockstep_tick + 1)


func is_supported_kind(kind: StringName) -> bool:
	return SUPPORTED_KINDS.has(kind)


func submit_local_command(kind: StringName, team: int, actors: Array = [], target: Node = null,
			world_pos: Vector3 = Vector3.ZERO, data: Dictionary = {}) -> Dictionary:
	if MultiplayerState.has_multiplayer_match() and _desync_locked:
		return _reject({"kind": String(kind), "team": team}, "desync lock active")
	var actor_refs: Array[String] = refs_for_nodes(actors)
	var target_ref: String = node_to_ref(target)
	var lockstep_tick: int = schedule_tick_for_local_command() if MultiplayerState.has_multiplayer_match() else -1
	var command: Dictionary = make_command(kind, team, actor_refs, target_ref, world_pos, data, lockstep_tick)
	command_submitted.emit(command.duplicate(true))
	if MultiplayerState.has_multiplayer_match():
		var queued: Dictionary = enqueue_lockstep_command(command)
		if bool(queued.get("ok", false)):
			rpc("_receive_remote_command", command)
		return queued
	var result: Dictionary = apply_command(command)
	return result


func make_command(kind: StringName, team: int, actor_refs: Array = [], target_ref: String = "",
			world_pos: Vector3 = Vector3.ZERO, data: Dictionary = {}, lockstep_tick: int = -1) -> Dictionary:
	var normalized_kind: StringName = kind
	var refs: Array[String] = []
	for raw in actor_refs:
		var ref: String = String(raw)
		if ref != "":
			refs.append(ref)
	var sequence: int = int(_sequence_by_team.get(team, 0)) + 1
	_sequence_by_team[team] = sequence
	var command: Dictionary = {
		"kind": String(normalized_kind),
		"team": team,
		"sequence": sequence,
		"actor_refs": refs,
		"target_ref": target_ref,
		"world_pos": serialize_vector3(world_pos),
		"data": _normalize_command_value(data),
		"lockstep_tick": _resolve_command_lockstep_tick(lockstep_tick),
		"issued_msec": Time.get_ticks_msec(),
		"checksum": 0,
	}
	command["checksum"] = command_checksum(command)
	return command


func apply_command(command: Dictionary) -> Dictionary:
	var kind: StringName = StringName(String(command.get("kind", "")))
	if not is_supported_kind(kind):
		return _reject(command, "unsupported command kind")
	var team: int = int(command.get("team", 0))
	var sequence: int = int(command.get("sequence", 0))
	var command_key: String = _command_key(command)
	if command_key != "" and _applied_command_keys.has(command_key):
		return {"ok": true, "applied": 0, "kind": kind, "duplicate": true}
	var sequence_key: String = _team_sequence_key(command)
	if sequence_key != "":
		var checksum: int = int(command.get("checksum", 0))
		if _applied_sequence_checksums.has(sequence_key) and int(_applied_sequence_checksums[sequence_key]) != checksum:
			return _reject(command, "sequence checksum collision")
	var actors: Array[Node] = _resolve_actor_refs(command.get("actor_refs", []), team)
	var target: Node = resolve_ref(String(command.get("target_ref", "")))
	var world_pos: Vector3 = deserialize_vector3(command.get("world_pos", [0.0, 0.0, 0.0]))
	var data: Dictionary = command.get("data", {}) as Dictionary
	var result: Dictionary = {"ok": true, "applied": 0, "kind": kind}

	match kind:
		KIND_MOVE:
			result["applied"] = _apply_move(actors, world_pos, false, StringName(data.get("formation", "classic")))
		KIND_ATTACK_MOVE:
			result["applied"] = _apply_move(actors, world_pos, true, StringName(data.get("formation", "classic")))
		KIND_ATTACK_TARGET:
			result["applied"] = _apply_attack_target(actors, target)
		KIND_REPAIR:
			result["applied"] = _apply_repair(actors, target)
		KIND_HARVEST:
			result["applied"] = _apply_harvest(actors, target)
		KIND_STOP:
			result["applied"] = _apply_stop(actors)
		KIND_RALLY:
			if target != null and _node_team(target) == team and world_pos.is_finite():
				result["applied"] = _apply_rally(target, world_pos)
		KIND_TRAIN_UNIT:
			result["applied"] = _apply_train_unit(target, StringName(String(data.get("unit_id", ""))))
		KIND_UPGRADE_TOWER:
			result["applied"] = _apply_upgrade_tower(target)
		KIND_SET_GATE:
			if target != null and _node_team(target) == team and target.has_method("set_gate_open") and data.get("open") is bool:
				result["applied"] = 1 if target.set_gate_open(bool(data["open"])) else 0
		KIND_UPGRADE_PRODUCER:
			result["applied"] = _apply_upgrade_producer(target)
		KIND_RESEARCH_TECH:
			result["applied"] = _apply_research(target, StringName(String(data.get("tech_id", ""))))
		KIND_BUILD_STRUCTURE:
			result["applied"] = _apply_build_structure(actors, team, world_pos, StringName(String(data.get("building_id", ""))))
		KIND_HERO_POWER:
			result["applied"] = _apply_hero_power(target, StringName(String(data.get("power_id", ""))), world_pos)
		KIND_FACTION_POWER:
			result["applied"] = _apply_faction_power(team, StringName(String(data.get("power_id", ""))), world_pos)
	if int(result.get("applied", 0)) <= 0:
		return _reject(command, "no command target accepted")
	if sequence > 0:
		_sequence_by_team[team] = maxi(int(_sequence_by_team.get(team, 0)), sequence)
	if command_key != "":
		_applied_command_keys[command_key] = true
	if sequence_key != "":
		_applied_sequence_checksums[sequence_key] = int(command.get("checksum", 0))
	_record_command(command)
	command_applied.emit(command.duplicate(true), result.duplicate(true))
	return result


func register_node(node: Node, category: StringName = &"") -> String:
	if node == null or not is_instance_valid(node):
		return ""
	var existing: String = String(node.get_meta(REF_META, ""))
	if existing.begins_with(REF_PREFIX):
		_registered_by_ref[existing] = weakref(node)
		return existing
	var resolved_category: StringName = _node_ref_category(node, category)
	if resolved_category == &"":
		return ""
	var team: int = _node_team(node)
	if team <= 0:
		return ""
	var entity_id: StringName = _node_entity_id(node, resolved_category)
	if entity_id == &"":
		return ""
	var scope: String = "%s:%d:%s" % [String(resolved_category), team, String(entity_id)]
	var ordinal: int = int(_ref_counter_by_scope.get(scope, 0)) + 1
	_ref_counter_by_scope[scope] = ordinal
	var ref: String = "%s%s/%d/%s/%d" % [REF_PREFIX, String(resolved_category), team, String(entity_id), ordinal]
	node.set_meta(REF_META, ref)
	_registered_by_ref[ref] = weakref(node)
	return ref


func node_to_ref(node: Node) -> String:
	if node == null or not is_instance_valid(node):
		return ""
	var command_ref: String = register_node(node)
	if command_ref != "":
		return command_ref
	if not node.is_inside_tree():
		return ""
	return String(node.get_path())


func refs_for_nodes(nodes: Array) -> Array[String]:
	var out: Array[String] = []
	for node in nodes:
		if not (node is Node):
			continue
		var ref: String = node_to_ref(node)
		if ref != "":
			out.append(ref)
	return out


func resolve_ref(ref: String) -> Node:
	if ref == "":
		return null
	if ref.begins_with(REF_PREFIX):
		return _resolve_command_ref(ref)
	if not is_inside_tree():
		return null
	return get_node_or_null(NodePath(ref))


func serialize_vector3(value: Vector3) -> Array:
	return [_quantize(value.x), _quantize(value.y), _quantize(value.z)]


func deserialize_vector3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func command_checksum(command: Dictionary) -> int:
	var copy: Dictionary = command.duplicate(true)
	copy["checksum"] = 0
	return int(_stable_string(copy).hash()) & 0x7FFFFFFF


func last_command() -> Dictionary:
	return _last_command.duplicate(true)


func command_history() -> Array[Dictionary]:
	return _history.duplicate(true)


func current_lockstep_tick() -> int:
	return _lockstep_tick


func lockstep_step_msec() -> int:
	return int(round(1000.0 / float(LOCKSTEP_TICK_RATE)))


func schedule_tick_for_local_command() -> int:
	return _lockstep_tick + LOCKSTEP_INPUT_DELAY_TICKS


func reset_lockstep_state() -> void:
	_lockstep_tick = 0
	_lockstep_accum = 0.0
	_pending_lockstep_by_tick.clear()
	_queued_command_keys.clear()
	_queued_sequence_checksums.clear()
	_lockstep_order_by_tick.clear()
	_lockstep_order_history.clear()


func pending_lockstep_commands() -> Array:
	var pending: Array = []
	var tick_keys: Array = _pending_lockstep_by_tick.keys()
	tick_keys.sort_custom(func(a, b) -> bool:
		return int(a) < int(b)
	)
	for tick_key in tick_keys:
		var commands: Array = _pending_lockstep_by_tick.get(tick_key, []) as Array
		for command in _sort_commands_for_lockstep(commands):
			var command_dict: Dictionary = command as Dictionary
			pending.append(command_dict.duplicate(true))
	return pending


func applied_order_for_tick(tick: int) -> Array:
	var records: Array = _lockstep_order_by_tick.get(str(tick), []) as Array
	return records.duplicate(true)


func lockstep_order_checksum() -> int:
	return _stable_checksum(_lockstep_order_history)


func enqueue_lockstep_command(command: Dictionary) -> Dictionary:
	var validation: Dictionary = _validate_lockstep_command(command)
	if not bool(validation.get("ok", false)):
		return _reject(command, String(validation.get("reason", "invalid lockstep command")))
	var command_key: String = _command_key(command)
	if command_key != "":
		if _applied_command_keys.has(command_key):
			return {"ok": true, "queued": false, "duplicate": true, "lockstep_tick": int(command.get("lockstep_tick", 0))}
		if _queued_command_keys.has(command_key):
			return {"ok": true, "queued": false, "duplicate": true, "lockstep_tick": int(command.get("lockstep_tick", 0))}
	var sequence_key: String = _team_sequence_key(command)
	if sequence_key != "":
		var checksum: int = int(command.get("checksum", 0))
		if _queued_sequence_checksums.has(sequence_key) and int(_queued_sequence_checksums[sequence_key]) != checksum:
			return _reject(command, "lockstep sequence collision")
		if _applied_sequence_checksums.has(sequence_key) and int(_applied_sequence_checksums[sequence_key]) != checksum:
			return _reject(command, "applied sequence collision")
		_queued_sequence_checksums[sequence_key] = checksum
	var tick: int = int(command.get("lockstep_tick", 0))
	var tick_key: String = str(tick)
	var commands: Array = _pending_lockstep_by_tick.get(tick_key, []) as Array
	commands.append(command.duplicate(true))
	_pending_lockstep_by_tick[tick_key] = commands
	if command_key != "":
		_queued_command_keys[command_key] = true
	lockstep_command_queued.emit(command.duplicate(true))
	return {"ok": true, "queued": true, "lockstep_tick": tick, "pending": pending_lockstep_commands().size()}


func process_lockstep_tick(target_tick: int) -> Dictionary:
	var applied_total: Array = []
	var bounded_target: int = maxi(_lockstep_tick, target_tick)
	while _lockstep_tick < bounded_target:
		_lockstep_tick += 1
		var applied: Array = _apply_lockstep_commands_for_tick(_lockstep_tick)
		for record in applied:
			applied_total.append(record)
		lockstep_tick_processed.emit(_lockstep_tick, applied.duplicate(true))
	return {"ok": true, "lockstep_tick": _lockstep_tick, "applied": applied_total}


func reset_sync_state() -> void:
	_sync_history.clear()
	_last_desync_report = {}
	_sync_accum = 0.0
	_desync_locked = false


func sync_history() -> Array[Dictionary]:
	return _sync_history.duplicate(true)


func last_desync_report() -> Dictionary:
	return _last_desync_report.duplicate(true)


func is_desync_locked() -> bool:
	return _desync_locked


func clear_desync_lock() -> void:
	_desync_locked = false


func make_sync_heartbeat() -> Dictionary:
	var heartbeat: Dictionary = {
		"local_team": MultiplayerState.local_team if MultiplayerState.has_multiplayer_match() else GameState.human_team,
		"remote_team": MultiplayerState.remote_team if MultiplayerState.has_multiplayer_match() else GameState.enemy_team_of(GameState.human_team),
		"lockstep_tick": _lockstep_tick,
		"match_time_msec": int(round(GameState.match_time * 1000.0)),
		"command_count": _history.size(),
		"last_command_checksum": int(_last_command.get("checksum", 0)),
		"sequences": _normalized_sequences(),
		"pending_command_count": pending_lockstep_commands().size(),
		"lockstep_order_checksum": lockstep_order_checksum(),
		"checksum": simulation_checksum(),
		"issued_msec": Time.get_ticks_msec(),
	}
	return heartbeat


func simulation_checksum() -> int:
	return _stable_checksum(_match_state_snapshot())


func validate_remote_heartbeat(heartbeat: Dictionary) -> Dictionary:
	var local_checksum: int = simulation_checksum()
	var remote_checksum: int = int(heartbeat.get("checksum", -1))
	var local_order_checksum: int = lockstep_order_checksum()
	var remote_order_checksum: int = int(heartbeat.get("lockstep_order_checksum", local_order_checksum))
	var local_tick: int = _lockstep_tick
	var remote_tick: int = int(heartbeat.get("lockstep_tick", local_tick))
	var reasons: Array[String] = []
	if remote_checksum != local_checksum:
		reasons.append("checksum mismatch")
	if remote_order_checksum != local_order_checksum:
		reasons.append("lockstep order mismatch")
	if abs(remote_tick - local_tick) > LOCKSTEP_MAX_TICK_DRIFT:
		reasons.append("lockstep tick drift")
	var report: Dictionary = {
		"ok": reasons.is_empty(),
		"reason": "" if reasons.is_empty() else ", ".join(reasons),
		"local_checksum": local_checksum,
		"remote_checksum": remote_checksum,
		"local_lockstep_tick": local_tick,
		"remote_lockstep_tick": remote_tick,
		"local_order_checksum": local_order_checksum,
		"remote_order_checksum": remote_order_checksum,
		"remote_team": int(heartbeat.get("local_team", 0)),
		"match_time_msec": int(round(GameState.match_time * 1000.0)),
		"remote_match_time_msec": int(heartbeat.get("match_time_msec", 0)),
		"command_count": _history.size(),
		"remote_command_count": int(heartbeat.get("command_count", 0)),
		"pending_command_count": pending_lockstep_commands().size(),
		"remote_pending_command_count": int(heartbeat.get("pending_command_count", 0)),
		"checked_msec": Time.get_ticks_msec(),
	}
	_record_sync_report(report)
	if not bool(report.get("ok", false)):
		_last_desync_report = report.duplicate(true)
		_desync_locked = true
		desync_detected.emit(report.duplicate(true))
	sync_heartbeat_checked.emit(report.duplicate(true))
	return report


@rpc("any_peer", "call_remote", "reliable")
func _receive_remote_command(command: Dictionary) -> void:
	if not MultiplayerState.has_multiplayer_match():
		return
	if int(command.get("team", 0)) != MultiplayerState.remote_team:
		_reject(command, "remote command team mismatch")
		return
	var expected_checksum: int = int(command.get("checksum", -1))
	if expected_checksum != command_checksum(command):
		_reject(command, "checksum mismatch")
		return
	enqueue_lockstep_command(command)


@rpc("any_peer", "call_remote", "reliable")
func _receive_remote_heartbeat(heartbeat: Dictionary) -> void:
	if not MultiplayerState.has_multiplayer_match():
		return
	validate_remote_heartbeat(heartbeat)


func _resolve_actor_refs(actor_refs: Variant, team: int) -> Array[Node]:
	var out: Array[Node] = []
	if not (actor_refs is Array):
		return out
	var refs: Array = actor_refs as Array
	for raw in refs:
		var node: Node = resolve_ref(String(raw))
		if node == null or not is_instance_valid(node):
			continue
		if "team" in node and int(node.get("team")) != team:
			continue
		out.append(node)
	return out


func _apply_move(actors: Array[Node], world_pos: Vector3, attack_move: bool, mode: StringName = &"classic") -> int:
	var applied: int = 0
	if not world_pos.is_finite():
		return 0
	if mode != &"classic" and CrownPlayerFormation.valid_mode(mode):
		var layout: Array[Dictionary] = CrownPlayerFormation.plan(actors, world_pos, mode)
		if not layout.is_empty():
			var march_speed: float = CrownPlayerFormation.march_speed(layout)
			for entry: Dictionary in layout:
				var unit: Unit = entry["unit"]
				if attack_move:
					unit.attack_move_to(entry["point"])
				else:
					unit.move_to(entry["point"])
				# The normal order resets previous march limits. Apply the
				# shared pace afterwards, only to successful explicit layouts.
				unit.set_formation_march_limit(march_speed)
			if not MultiplayerState.has_multiplayer_match():
				_register_player_march(layout)
			return layout.size()
	for i in range(actors.size()):
		var actor: Node = actors[i]
		var pos: Vector3 = _offset_for_formation(world_pos, i, actors.size())
		if attack_move and actor.has_method("attack_move_to"):
			actor.attack_move_to(pos)
			applied += 1
		elif not attack_move and actor.has_method("move_to"):
			actor.move_to(pos)
			applied += 1
	return applied


func _register_player_march(layout: Array[Dictionary]) -> void:
	if layout.size() < 2:
		return
	var members: Array[Unit] = []
	for entry: Dictionary in layout:
		var unit: Unit = entry["unit"]
		if is_instance_valid(unit) and not unit.dead and unit.state in [Unit.STATE_MOVE, Unit.STATE_ATTACK_MOVE]:
			unit._leave_player_formation()
			members.append(unit)
	if members.size() < 2:
		return
	var id: int = _next_player_march_id
	_next_player_march_id += 1
	_player_marches[id] = members
	for unit: Unit in members:
		unit._player_formation_id = id
	_refresh_player_march(id)


func release_player_march_member(id: int, unit: Unit) -> void:
	if not _player_marches.has(id):
		return
	var members: Array = _player_marches[id]
	members.erase(unit)
	if members.size() < 2:
		_disband_player_march(id)


func _disband_player_march(id: int) -> void:
	var members: Array = _player_marches.get(id, [])
	_player_marches.erase(id)
	for actor: Variant in members:
		if is_instance_valid(actor) and actor._player_formation_id == id:
			actor._player_formation_id = 0
			actor.set_formation_march_limit(0.0)


func _clear_player_marches() -> void:
	for id: int in _player_marches.keys():
		_disband_player_march(id)
	_player_march_accum = 0.0
	_next_player_march_id = 1


func _tick_player_marches(delta: float) -> void:
	if _player_marches.is_empty():
		_player_march_accum = 0.0
		return
	_player_march_accum += delta
	if _player_march_accum < PLAYER_MARCH_REFRESH:
		return
	_player_march_accum = 0.0
	# One bounded scan of active order members, not an all-army search
	# per soldier. New orders remove memberships immediately.
	for id: int in _player_marches.keys():
		_refresh_player_march(id)


func _refresh_player_march(id: int) -> void:
	if not _player_marches.has(id):
		return
	var members: Array = _player_marches[id]
	var remaining: Array[Unit] = []
	var slowest: float = INF
	var mobile: int = 0
	for actor: Variant in members:
		if not is_instance_valid(actor) or actor._player_formation_id != id:
			continue
		var unit: Unit = actor as Unit
		if unit.dead or unit.state not in [Unit.STATE_MOVE, Unit.STATE_ATTACK_MOVE]:
			unit._player_formation_id = 0
			unit.set_formation_march_limit(0.0)
			continue
		remaining.append(unit)
		# Keep temporarily disabled or route-waiting units enrolled so
		# they can rejoin the pace once they can march again.
		if unit._route_waiting:
			continue
		var speed: float = unit.formation_mobile_speed()
		if not is_finite(speed) or speed <= 0.1:
			continue
		mobile += 1
		slowest = minf(slowest, speed)
	_player_marches[id] = remaining
	if remaining.size() < 2:
		_disband_player_march(id)
		return
	var pace: float = slowest if mobile >= 2 else 0.0
	for unit: Unit in remaining:
		unit.set_formation_march_limit(pace)


func _apply_attack_target(actors: Array[Node], target: Node) -> int:
	if target == null or not (target is Node3D):
		return 0
	var applied: int = 0
	for actor in actors:
		if actor.has_method("attack_target"):
			if actor.has_method("can_attack_target") and not actor.can_attack_target(target):
				continue
			actor.attack_target(target)
			applied += 1
	return applied


func _apply_repair(actors: Array[Node], target: Node) -> int:
	if target == null:
		return 0
	var applied: int = 0
	for actor in actors:
		if not _is_builder(actor):
			continue
		if actor.has_method("start_repair"):
			actor.start_repair(target)
			applied += 1
	return applied


func _apply_harvest(actors: Array[Node], target: Node) -> int:
	if target == null:
		return 0
	var applied: int = 0
	for actor in actors:
		if not _is_builder(actor):
			continue
		if actor.has_method("start_harvest") and actor.start_harvest(target):
			applied += 1
	return applied


func _apply_stop(actors: Array[Node]) -> int:
	var applied: int = 0
	for actor in actors:
		if actor.has_method("stop"):
			actor.stop()
			applied += 1
	return applied


func _apply_rally(target: Node, world_pos: Vector3) -> int:
	if target != null and target.has_method("set_rally"):
		target.set_rally(world_pos)
		return 1
	return 0


func _apply_train_unit(target: Node, unit_id: StringName) -> int:
	if target != null and unit_id != &"" and target.has_method("enqueue_unit") and target.enqueue_unit(unit_id):
		return 1
	return 0


func _apply_upgrade_tower(target: Node) -> int:
	if target != null and target.has_method("upgrade_tier") and target.upgrade_tier():
		return 1
	return 0


func _apply_upgrade_producer(target: Node) -> int:
	if target != null and target.has_method("upgrade_producer") and target.upgrade_producer():
		return 1
	return 0


func _apply_research(target: Node, tech_id: StringName) -> int:
	if target != null and tech_id != &"" and target.has_method("start_research_tech") and target.start_research_tech(tech_id):
		return 1
	return 0


func _apply_build_structure(actors: Array[Node], team: int, world_pos: Vector3, building_id: StringName) -> int:
	if building_id == &"":
		return 0
	var data: Dictionary = FactionDB.building(building_id)
	if data.is_empty():
		return 0
	for actor in actors:
		if not _is_builder(actor):
			continue
		if "team" in actor and int(actor.get("team")) != team:
			continue
		if actor.has_method("can_build_structure") and not actor.can_build_structure(building_id):
			continue
		if not GameState.can_afford(team, int(data.get("cost", 0))):
			return 0
		# Spend deferred to Unit._spawn_pending_building so a redirected
		# worker doesn't burn gold for a building that never starts.
		actor.start_build(building_id, world_pos)
		return 1
	return 0


func _apply_hero_power(target: Node, power_id: StringName, world_pos: Vector3) -> int:
	if target != null and power_id != &"" and target.has_method("use_power") and target.use_power(power_id, world_pos):
		return 1
	return 0


func _apply_faction_power(team: int, power_id: StringName, world_pos: Vector3) -> int:
	if power_id != &"" and GameState.use_faction_power(team, power_id, world_pos):
		return 1
	return 0


func _is_builder(actor: Node) -> bool:
	return actor != null and is_instance_valid(actor) and actor.has_method("can_build") and actor.can_build()


func _offset_for_formation(center: Vector3, idx: int, total: int) -> Vector3:
	if idx <= 0:
		return center
	var ring: int = int(ceil(sqrt(float(maxi(1, total)))))
	var step: float = 1.5
	var col: int = idx % ring
	@warning_ignore("integer_division")
	var row: int = idx / ring
	return center + Vector3(float(col) * step - float(ring - 1) * step * 0.5, 0.0, float(row) * step)


func _record_command(command: Dictionary) -> void:
	_last_command = command.duplicate(true)
	_history.append(_last_command.duplicate(true))
	while _history.size() > HISTORY_LIMIT:
		_history.pop_front()


func _reject(command: Dictionary, reason: String) -> Dictionary:
	command_rejected.emit(command.duplicate(true), reason)
	return {"ok": false, "reason": reason, "kind": StringName(String(command.get("kind", ""))), "applied": 0}


func _quantize(value: float) -> float:
	return snappedf(value, POSITION_QUANTUM)


func _resolve_command_lockstep_tick(requested_tick: int) -> int:
	if requested_tick >= 0:
		return requested_tick
	if MultiplayerState.has_multiplayer_match():
		return schedule_tick_for_local_command()
	return _lockstep_tick


func _normalize_command_value(value: Variant) -> Variant:
	if value is Dictionary:
		var dict: Dictionary = value as Dictionary
		var out: Dictionary = {}
		for key in dict.keys():
			out[String(key)] = _normalize_command_value(dict[key])
		return out
	if value is Array:
		var arr: Array = value as Array
		var out: Array = []
		for item in arr:
			out.append(_normalize_command_value(item))
		return out
	if value is StringName:
		return String(value)
	if value is Vector3:
		return serialize_vector3(value)
	return value


func _command_key(command: Dictionary) -> String:
	var team: int = int(command.get("team", 0))
	var sequence: int = int(command.get("sequence", 0))
	var checksum: int = int(command.get("checksum", 0))
	if team <= 0 or sequence <= 0:
		return ""
	return "%d:%d:%d" % [team, sequence, checksum]


func _team_sequence_key(command: Dictionary) -> String:
	var team: int = int(command.get("team", 0))
	var sequence: int = int(command.get("sequence", 0))
	if team <= 0 or sequence <= 0:
		return ""
	return "%d:%d" % [team, sequence]


func _node_ref_category(node: Node, fallback: StringName = &"") -> StringName:
	if fallback == REF_UNIT or fallback == REF_BUILDING:
		return fallback
	if "unit_id" in node:
		return REF_UNIT
	if "building_id" in node:
		return REF_BUILDING
	return &""


func _node_team(node: Node) -> int:
	if "team" in node:
		return int(node.get("team"))
	return 0


func _node_entity_id(node: Node, category: StringName) -> StringName:
	if category == REF_UNIT and "unit_id" in node:
		return StringName(String(node.get("unit_id")))
	if category == REF_BUILDING and "building_id" in node:
		return StringName(String(node.get("building_id")))
	return &""


func _resolve_command_ref(ref: String) -> Node:
	var cached = _registered_by_ref.get(ref, null)
	if cached != null and cached is WeakRef:
		var cached_node = cached.get_ref()
		if cached_node != null and cached_node is Node and is_instance_valid(cached_node):
			return cached_node
	var spec: Dictionary = _parse_command_ref(ref)
	if spec.is_empty() or not is_inside_tree():
		return null
	var category: StringName = spec.get("category", &"")
	var team: int = int(spec.get("team", 0))
	var group_name: String = ("team_%d" % team) if category == REF_UNIT else ("buildings_team_%d" % team)
	var candidates: Array = get_tree().get_nodes_in_group(group_name)
	for candidate in candidates:
		if not (candidate is Node):
			continue
		var node: Node = candidate
		if String(node.get_meta(REF_META, "")) == ref:
			_registered_by_ref[ref] = weakref(node)
			return node
	var ordinal: int = int(spec.get("ordinal", 0))
	var seen: int = 0
	for candidate in candidates:
		if not (candidate is Node):
			continue
		var node: Node = candidate
		if not _node_matches_command_ref(node, spec):
			continue
		seen += 1
		if seen == ordinal:
			node.set_meta(REF_META, ref)
			_registered_by_ref[ref] = weakref(node)
			return node
	return null


func _parse_command_ref(ref: String) -> Dictionary:
	if not ref.begins_with(REF_PREFIX):
		return {}
	var body: String = ref.substr(REF_PREFIX.length())
	var parts: PackedStringArray = body.split("/")
	if parts.size() != 4:
		return {}
	var category: StringName = StringName(parts[0])
	if category != REF_UNIT and category != REF_BUILDING:
		return {}
	return {
		"category": category,
		"team": int(parts[1]),
		"entity_id": StringName(parts[2]),
		"ordinal": int(parts[3]),
	}


func _node_matches_command_ref(node: Node, spec: Dictionary) -> bool:
	var category: StringName = spec.get("category", &"")
	if _node_ref_category(node) != category:
		return false
	if _node_team(node) != int(spec.get("team", 0)):
		return false
	return _node_entity_id(node, category) == StringName(spec.get("entity_id", &""))


func _should_send_sync_heartbeat() -> bool:
	if not is_inside_tree():
		return false
	# In --script probe mode autoload scripts may fail to attach, leaving
	# MultiplayerState as a bare Node — no LAN session is possible there.
	if not MultiplayerState.has_method("has_multiplayer_match"):
		return false
	if not MultiplayerState.has_multiplayer_match():
		return false
	if not GameState.match_active:
		return false
	if not MultiplayerState.both_players_ready():
		return false
	return true


func _should_advance_lockstep() -> bool:
	if not is_inside_tree():
		return false
	if not MultiplayerState.has_multiplayer_match():
		return false
	if not GameState.match_active:
		return false
	if not MultiplayerState.both_players_ready():
		return false
	return true


func _validate_lockstep_command(command: Dictionary) -> Dictionary:
	var kind: StringName = StringName(String(command.get("kind", "")))
	if not is_supported_kind(kind):
		return {"ok": false, "reason": "unsupported command kind"}
	var expected_checksum: int = int(command.get("checksum", -1))
	if expected_checksum != command_checksum(command):
		return {"ok": false, "reason": "checksum mismatch"}
	var tick: int = int(command.get("lockstep_tick", -1))
	if tick <= _lockstep_tick:
		return {"ok": false, "reason": "stale lockstep tick"}
	if tick > _lockstep_tick + LOCKSTEP_MAX_FUTURE_TICKS:
		return {"ok": false, "reason": "future lockstep tick out of window"}
	return {"ok": true}


func _apply_lockstep_commands_for_tick(tick: int) -> Array:
	var tick_key: String = str(tick)
	var commands: Array = _pending_lockstep_by_tick.get(tick_key, []) as Array
	_pending_lockstep_by_tick.erase(tick_key)
	var applied: Array = []
	for command in _sort_commands_for_lockstep(commands):
		var command_dict: Dictionary = command as Dictionary
		var command_key: String = _command_key(command_dict)
		var sequence_key: String = _team_sequence_key(command_dict)
		if command_key != "":
			_queued_command_keys.erase(command_key)
		if sequence_key != "":
			_queued_sequence_checksums.erase(sequence_key)
		var result: Dictionary = apply_command(command_dict)
		if bool(result.get("ok", false)) and not bool(result.get("duplicate", false)):
			applied.append(_record_lockstep_order(tick, command_dict, result))
	return applied


func _sort_commands_for_lockstep(commands: Array) -> Array:
	var keyed: Dictionary = {}
	for i in range(commands.size()):
		if not (commands[i] is Dictionary):
			continue
		var command: Dictionary = commands[i] as Dictionary
		var key: String = "%08d:%02d:%08d:%010d:%04d" % [
			int(command.get("lockstep_tick", 0)),
			int(command.get("team", 0)),
			int(command.get("sequence", 0)),
			int(command.get("checksum", 0)),
			i,
		]
		keyed[key] = command
	var keys: Array = keyed.keys()
	keys.sort()
	var out: Array = []
	for key in keys:
		out.append(keyed[key])
	return out


func _record_lockstep_order(tick: int, command: Dictionary, result: Dictionary) -> Dictionary:
	var tick_key: String = str(tick)
	var records: Array = _lockstep_order_by_tick.get(tick_key, []) as Array
	var record: Dictionary = {
		"tick": tick,
		"order": records.size(),
		"team": int(command.get("team", 0)),
		"sequence": int(command.get("sequence", 0)),
		"checksum": int(command.get("checksum", 0)),
		"kind": String(command.get("kind", "")),
		"applied": int(result.get("applied", 0)),
	}
	records.append(record)
	_lockstep_order_by_tick[tick_key] = records
	_lockstep_order_history.append(record.duplicate(true))
	while _lockstep_order_history.size() > LOCKSTEP_ORDER_HISTORY_LIMIT:
		_lockstep_order_history.pop_front()
	return record


func _record_sync_report(report: Dictionary) -> void:
	_sync_history.append(report.duplicate(true))
	while _sync_history.size() > SYNC_HISTORY_LIMIT:
		_sync_history.pop_front()


func _match_time_msec_for_checksum() -> int:
	if MultiplayerState.has_multiplayer_match():
		return _lockstep_tick * lockstep_step_msec()
	return int(round(GameState.match_time * 1000.0))


func _stable_checksum(value: Variant) -> int:
	return StableSerializeScript.stable_checksum(value)


func _normalized_sequences() -> Dictionary:
	var out: Dictionary = {}
	for raw_team in _sequence_by_team.keys():
		var team: int = int(raw_team)
		out[str(team)] = int(_sequence_by_team.get(raw_team, 0))
	return out


func _match_state_snapshot() -> Dictionary:
	return {
		"match_active": GameState.match_active,
		"match_time_msec": _match_time_msec_for_checksum(),
		"human_team": GameState.human_team,
		"ai_team": GameState.ai_team,
		"players": _player_snapshot(),
		"units": _node_snapshot("units", REF_UNIT),
		"buildings": _node_snapshot("buildings", REF_BUILDING),
		"objectives": _objective_snapshot(),
		"sequences": _normalized_sequences(),
		"lockstep_tick": _lockstep_tick,
		"pending_command_count": pending_lockstep_commands().size(),
		"lockstep_order_checksum": lockstep_order_checksum(),
		"command_count": _history.size(),
		"last_command_checksum": int(_last_command.get("checksum", 0)),
	}


func _player_snapshot() -> Array:
	var records: Array = []
	var teams: Array = GameState.players.keys()
	teams.sort()
	for raw_team in teams:
		var team: int = int(raw_team)
		var player: Object = GameState.get_player(team)
		if player == null:
			continue
		var techs: Array[String] = []
		if player.has_method("researched_tech_ids"):
			var researched: Array = player.call("researched_tech_ids")
			for tech_id in researched:
				techs.append(String(tech_id))
		techs.sort()
		# Pending hero respawns are sim state — both peers must agree on
		# queue contents and timers. Quantize the float so formatting noise
		# can't desync the hash; queue order is deterministic (death order).
		var respawns: Array[String] = []
		var pending: Variant = player.get("pending_hero_respawns")
		if pending is Array:
			for entry in (pending as Array):
				if entry is Dictionary:
					var e: Dictionary = entry
					respawns.append("%s:%d:%d:%d" % [
						String(e.get("unit_id", "")),
						int(e.get("level", 0)),
						int(e.get("xp", 0)),
						int(round(float(e.get("time_left", 0.0)) * 1000.0)),
					])
		records.append({
			"team": team,
			"kind": int(player.get("kind")),
			"faction_id": String(player.get("faction_id")),
			"gold": int(player.get("gold")),
			"techs": techs,
			"hero_respawns": respawns,
		})
	return records


func _node_snapshot(group_name: String, category: StringName) -> Array:
	var records: Array = []
	if not is_inside_tree():
		return records
	for candidate in get_tree().get_nodes_in_group(group_name):
		if not (candidate is Node):
			continue
		var node: Node = candidate
		if not is_instance_valid(node):
			continue
		if "dead" in node and bool(node.get("dead")):
			continue
		if "state" in node and category == REF_UNIT and int(node.get("state")) == UNIT_STATE_DEAD:
			continue
		records.append(_node_state_record(node, category))
	return _sort_records(records)


func _objective_snapshot() -> Array:
	var records: Array = []
	if not is_inside_tree():
		return records
	for candidate in get_tree().get_nodes_in_group("map_objectives"):
		if not (candidate is Node):
			continue
		var objective: Node = candidate
		if not is_instance_valid(objective):
			continue
		if objective.has_method("deterministic_state_snapshot"):
			records.append(objective.call("deterministic_state_snapshot"))
		elif objective.has_method("to_save_dict"):
			records.append(objective.call("to_save_dict"))
	return _sort_records(records)


func _node_state_record(node: Node, category: StringName) -> Dictionary:
	var record: Dictionary = {
		"ref": node_to_ref(node),
		"team": _node_team(node),
		"id": String(_node_entity_id(node, category)),
	}
	var node3d: Node3D = node as Node3D
	if node3d != null:
		record["pos"] = serialize_vector3(node3d.global_position)
	if "hp" in node:
		record["hp"] = int(node.get("hp"))
	if "max_hp" in node:
		record["max_hp"] = int(node.get("max_hp"))
	if category == REF_UNIT:
		_add_unit_state(record, node)
	elif category == REF_BUILDING:
		_add_building_state(record, node)
	return record


func _add_unit_state(record: Dictionary, node: Node) -> void:
	if "state" in node:
		record["state"] = int(node.get("state"))
	if "level" in node:
		record["level"] = int(node.get("level"))
	if "xp" in node:
		record["xp"] = int(node.get("xp"))
	if "move_target" in node:
		var move_target: Variant = node.get("move_target")
		if move_target is Vector3:
			record["move_target"] = serialize_vector3(move_target)
	if node.has_method("harvest_cargo"):
		record["harvest_cargo"] = int(node.call("harvest_cargo"))
	if node.has_method("deterministic_state_snapshot"):
		record["runtime"] = node.call("deterministic_state_snapshot")


func _add_building_state(record: Dictionary, node: Node) -> void:
	if "under_construction" in node:
		record["under_construction"] = bool(node.get("under_construction"))
	if "build_time_left" in node:
		record["build_time_left_msec"] = int(round(float(node.get("build_time_left")) * 1000.0))
	if "tier" in node:
		record["tier"] = int(node.get("tier"))
	if node.has_method("is_gate") and node.is_gate():
		record["gate_open"] = bool(node.get("gate_open"))
	if "queue" in node:
		record["queue"] = _string_array(node.get("queue"))
	if "current_train_left" in node:
		record["current_train_left_msec"] = int(round(float(node.get("current_train_left")) * 1000.0))
	if "upgrading_producer" in node:
		record["upgrading_producer"] = bool(node.get("upgrading_producer"))
	if "producer_upgrade_left" in node:
		record["producer_upgrade_left_msec"] = int(round(float(node.get("producer_upgrade_left")) * 1000.0))
	if "researching_tech" in node:
		record["researching_tech"] = bool(node.get("researching_tech"))
	if "tech_research_left" in node:
		record["tech_research_left_msec"] = int(round(float(node.get("tech_research_left")) * 1000.0))
	if "has_rally" in node:
		record["has_rally"] = bool(node.get("has_rally"))
	if "rally_point" in node:
		var rally_point: Variant = node.get("rally_point")
		if rally_point is Vector3:
			record["rally_point"] = serialize_vector3(rally_point)


func _string_array(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if not (value is Array):
		return out
	var arr: Array = value as Array
	for item in arr:
		out.append(String(item))
	return out


func _sort_records(records: Array) -> Array:
	var keyed: Dictionary = {}
	for i in range(records.size()):
		var record: Dictionary = records[i] as Dictionary
		var key: String = "%s#%04d" % [String(record.get("ref", "")), i]
		keyed[key] = record
	var keys: Array = keyed.keys()
	keys.sort()
	var out: Array = []
	for key in keys:
		out.append(keyed[key])
	return out


func _stable_string(value: Variant) -> String:
	return StableSerializeScript.stable_string(value)
