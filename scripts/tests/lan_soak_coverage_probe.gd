extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_soak_harness_contract()
	_finish()


func _expect_soak_harness_contract() -> void:
	var source: String = _read_source("res://scripts/tests/lan_deterministic_soak_probe.gd")
	_expect(not source.is_empty(), "LAN deterministic soak probe exists")
	_expect(source.contains("const SOAK_TICKS"), "soak probe declares explicit long-run tick budget")
	_expect(source.contains("const COMMAND_INTERVAL_TICKS"), "soak probe declares command cadence")
	_expect(source.contains("process_lockstep_tick"), "soak probe advances lockstep ticks")
	_expect(source.contains("enqueue_lockstep_command"), "soak probe queues deterministic commands")
	_expect(source.contains("simulation_checksum"), "soak probe samples simulation checksum")
	_expect(source.contains("pending_lockstep_commands"), "soak probe verifies pending queue drains")
	_expect(source.contains("is_desync_locked"), "soak probe checks desync lock remains clear")


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] LAN soak coverage probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
