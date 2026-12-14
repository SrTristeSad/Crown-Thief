extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_lockstep_contract()
	_expect_tick_scheduling_and_ordering()
	_finish()


func _expect_lockstep_contract() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	_expect(BusScript != null, "CommandBus script loads")
	if BusScript == null:
		return
	var bus: Node = BusScript.new()
	_expect(bus.has_method("current_lockstep_tick"), "CommandBus exposes current_lockstep_tick")
	_expect(bus.has_method("lockstep_step_msec"), "CommandBus exposes lockstep_step_msec")
	_expect(bus.has_method("schedule_tick_for_local_command"), "CommandBus exposes schedule_tick_for_local_command")
	_expect(bus.has_method("enqueue_lockstep_command"), "CommandBus exposes enqueue_lockstep_command")
	_expect(bus.has_method("process_lockstep_tick"), "CommandBus exposes process_lockstep_tick")
	_expect(bus.has_method("pending_lockstep_commands"), "CommandBus exposes pending_lockstep_commands")
	_expect(bus.has_method("applied_order_for_tick"), "CommandBus exposes applied_order_for_tick")
	_expect(bus.has_method("lockstep_order_checksum"), "CommandBus exposes lockstep_order_checksum")
	_expect(bus.has_method("reset_lockstep_state"), "CommandBus exposes reset_lockstep_state")
	_expect(int(bus.call("lockstep_step_msec")) > 0, "lockstep tick step is explicit")
	_expect(int(bus.call("schedule_tick_for_local_command")) > int(bus.call("current_lockstep_tick")), "local commands schedule ahead of the current tick")


func _expect_tick_scheduling_and_ordering() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	if BusScript == null or UnitScript == null:
		_expect(false, "CommandBus and Unit scripts load for lockstep ordering")
		return
	var bus: Node = BusScript.new()
	bus.name = "LockstepProbeBus"
	get_tree().root.add_child(bus)

	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.HUMAN, &"mirgath", 500)
	GameState.start_match()

	var unit_a: Unit = UnitScript.new()
	unit_a.setup(&"mason", GameState.TEAM_KINGDOM)
	get_tree().root.add_child(unit_a)
	var unit_b: Unit = UnitScript.new()
	unit_b.setup(&"pit_reaver", GameState.TEAM_HORDE)
	get_tree().root.add_child(unit_b)

	var ref_a: String = String(bus.call("register_node", unit_a, &"unit"))
	var ref_b: String = String(bus.call("register_node", unit_b, &"unit"))
	var tick: int = int(bus.call("schedule_tick_for_local_command")) + 1
	var command_b: Dictionary = bus.call("make_command", &"stop", GameState.TEAM_HORDE, [ref_b], "", Vector3.ZERO, {}, tick)
	var command_a: Dictionary = bus.call("make_command", &"stop", GameState.TEAM_KINGDOM, [ref_a], "", Vector3.ZERO, {}, tick)
	_expect(int(command_a.get("lockstep_tick", -1)) == tick, "make_command records explicit lockstep tick")
	_expect(int(command_a.get("checksum", 0)) == int(bus.call("command_checksum", command_a)), "lockstep tick participates in command checksum")

	var stale: Dictionary = command_a.duplicate(true)
	stale["lockstep_tick"] = -1
	stale["checksum"] = bus.call("command_checksum", stale)
	_expect(not bool(bus.call("enqueue_lockstep_command", stale).get("ok", true)), "stale lockstep command is rejected")
	var current_tick_command: Dictionary = command_a.duplicate(true)
	current_tick_command["sequence"] = int(current_tick_command.get("sequence", 0)) + 20
	current_tick_command["lockstep_tick"] = int(bus.call("current_lockstep_tick"))
	current_tick_command["checksum"] = bus.call("command_checksum", current_tick_command)
	_expect(not bool(bus.call("enqueue_lockstep_command", current_tick_command).get("ok", true)), "current lockstep tick command is rejected")
	_expect(bool(bus.call("enqueue_lockstep_command", command_b).get("ok", false)), "remote team command queues for lockstep")
	_expect(bool(bus.call("enqueue_lockstep_command", command_a).get("ok", false)), "local team command queues for lockstep")
	var pending: Array = bus.call("pending_lockstep_commands")
	_expect(pending.size() == 2, "pending lockstep queue exposes queued commands")

	bus.call("process_lockstep_tick", tick)
	var order: Array = bus.call("applied_order_for_tick", tick)
	_expect(order.size() == 2, "processing a tick applies all due commands")
	_expect(int(order[0].get("team", 0)) == GameState.TEAM_KINGDOM, "same-tick order sorts lower team first")
	_expect(int(order[1].get("team", 0)) == GameState.TEAM_HORDE, "same-tick order sorts higher team second")
	_expect(int(bus.call("lockstep_order_checksum")) != 0, "lockstep order checksum changes after applied commands")
	var heartbeat: Dictionary = bus.call("make_sync_heartbeat")
	_expect(heartbeat.has("lockstep_tick"), "heartbeat includes local lockstep tick")
	_expect(heartbeat.has("lockstep_order_checksum"), "heartbeat includes lockstep order checksum")
	var remote_heartbeat: Dictionary = heartbeat.duplicate(true)
	remote_heartbeat["lockstep_order_checksum"] = int(heartbeat.get("lockstep_order_checksum", 0)) + 1
	var report: Dictionary = bus.call("validate_remote_heartbeat", remote_heartbeat)
	_expect(not bool(report.get("ok", true)), "heartbeat validation catches lockstep order mismatch")
	_expect(String(report.get("reason", "")).contains("lockstep order mismatch"), "desync report names lockstep order mismatch")

	get_tree().root.remove_child(unit_a)
	unit_a.queue_free()
	get_tree().root.remove_child(unit_b)
	unit_b.queue_free()
	get_tree().root.remove_child(bus)
	bus.queue_free()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] lockstep command bus probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
