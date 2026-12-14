extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

const SOAK_TICKS := 24000
const COMMAND_INTERVAL_TICKS := 20
const INPUT_DELAY_TICKS := 2

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	await _run_lockstep_soak()
	_finish()


func _run_lockstep_soak() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	_expect(BusScript != null, "CommandBus script loads for LAN soak")
	_expect(UnitScript != null, "Unit script loads for LAN soak")
	if BusScript == null or UnitScript == null:
		return

	var bus: Node = BusScript.new()
	bus.name = "LanSoakCommandBus"
	get_tree().root.add_child(bus)

	GameState.reset_match()
	MultiplayerState.configure_lan_host(24580, &"dardanor", &"mirgath", "res://maps/forest_crossing.json", 77)
	MultiplayerState.set("status", MultiplayerState.STATUS_CONNECTED)
	MultiplayerState.set_local_ready(true)
	MultiplayerState.set_remote_ready(true, MultiplayerState.match_config_digest())
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.HUMAN, &"mirgath", 500)
	GameState.start_match()

	var unit_a: Unit = UnitScript.new()
	unit_a.setup(&"mason", GameState.TEAM_KINGDOM)
	get_tree().root.add_child(unit_a)
	var unit_b: Unit = UnitScript.new()
	unit_b.setup(&"pit_reaver", GameState.TEAM_HORDE)
	get_tree().root.add_child(unit_b)
	await get_tree().process_frame

	var ref_a: String = String(bus.call("register_node", unit_a, &"unit"))
	var ref_b: String = String(bus.call("register_node", unit_b, &"unit"))
	_expect(ref_a != "" and ref_b != "", "soak units register stable command refs")
	var first_checksum: int = int(bus.call("simulation_checksum"))
	_expect(first_checksum != 0, "soak starts with non-zero checksum")

	for tick in range(1, SOAK_TICKS + 1):
		if tick % COMMAND_INTERVAL_TICKS == 0:
			_queue_stop(bus, GameState.TEAM_KINGDOM, ref_a, tick + INPUT_DELAY_TICKS)
			_queue_stop(bus, GameState.TEAM_HORDE, ref_b, tick + INPUT_DELAY_TICKS)
		bus.call("process_lockstep_tick", tick)
		if tick % (COMMAND_INTERVAL_TICKS * 10) == 0:
			_expect(int(bus.call("simulation_checksum")) != 0, "soak checksum remains non-zero at tick %d" % tick)

	bus.call("process_lockstep_tick", SOAK_TICKS + INPUT_DELAY_TICKS + 1)
	var pending: Array = bus.call("pending_lockstep_commands")
	_expect(pending.is_empty(), "soak drains pending lockstep commands")
	_expect(int(bus.call("lockstep_order_checksum")) != 0, "soak produces lockstep order checksum")
	_expect(not bool(bus.call("is_desync_locked")), "soak leaves desync lock clear")

	get_tree().root.remove_child(unit_a)
	unit_a.queue_free()
	get_tree().root.remove_child(unit_b)
	unit_b.queue_free()
	get_tree().root.remove_child(bus)
	bus.queue_free()
	GameState.reset_match()
	MultiplayerState.reset_session(false)


func _queue_stop(bus: Node, team: int, ref: String, tick: int) -> void:
	var command: Dictionary = bus.call("make_command", &"stop", team, [ref], "", Vector3.ZERO, {}, tick)
	var result: Dictionary = bus.call("enqueue_lockstep_command", command)
	_expect(bool(result.get("ok", false)), "soak queues stop command for team %d at tick %d" % [team, tick])


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] LAN deterministic soak probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
