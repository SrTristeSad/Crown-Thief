extends Node3D
const Plan = preload("res://scripts/benchmark/crown_benchmark_plan.gd")
const Arena = preload("res://scripts/benchmark/crown_benchmark_arena.gd")
const Metrics = preload("res://scripts/benchmark/crown_benchmark_metrics.gd")
const Screen = preload("res://scripts/benchmark/crown_benchmark.gd")
const Menu = preload("res://scripts/scenes/main_menu.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _ready() -> void:
	# Verify all workload sizes without allocating 400 models in CI.
	for count: int in Plan.COUNTS:
		for mode: StringName in Plan.MODES:
			var entries: Array[Dictionary] = Plan.entries(count, mode)
			_expect(entries.size() == count, "exact total initial units")
			var unique: Dictionary = {}
			var enemy_count: int = 0
			for entry: Dictionary in entries:
				var start: Vector3 = entry["start"]
				_expect(absf(start.x) < Plan.HALF_X and absf(start.z) < Plan.HALF_Z, "spawn in arena")
				_expect(not unique.has(start), "no duplicate start positions")
				unique[start] = true
				_expect(not FactionDB.unit(entry["id"]).is_empty(), "real unit archetype")
				if int(entry["team"]) == 2:
					enemy_count += 1
			@warning_ignore("integer_division")
			_expect(enemy_count == (count / 2 if mode == &"battle" else 0), "mode has correct team distribution")
	_expect(Plan.entries(500, &"march").is_empty() and Plan.entries(50, &"invalid").is_empty(), "invalid workloads rejected")

	var recorder = Metrics.new()
	recorder.begin(1000000, {"queries": 10, "direct": 5, "cache_hits": 2, "astar_searches": 3, "epoch": 8})
	recorder.record(1010000)
	recorder.record(1030000)
	recorder.record(1100000)
	recorder.record_engine({"draw_calls": 50, "memory_mib": 100})
	recorder.record_engine({"draw_calls": 70, "memory_mib": 120, "video_mib": -1})
	var result: Dictionary = recorder.finish({"queries": 30, "direct": 15, "cache_hits": 8, "astar_searches": 7, "epoch": 8})
	_expect(is_equal_approx(result.fps, 30.0) and result.frames == 3, "measured throughput uses monotonic intervals")
	_expect(is_equal_approx(result.p95_ms, 70.0) and is_equal_approx(result.p99_ms, 70.0), "nearest-rank frame percentile")
	_expect(result.engine_average.draw_calls == 60.0 and result.engine_peak.memory_mib == 120.0, "sample mean and peak")
	_expect(result.engine_average.video_mib < 0.0 and result.navigation.astar_searches == 4, "unavailable renderer and nav delta")
	_expect(recorder.finish({"epoch": 9}).navigation.queries == -1, "reset counters not interpreted as valid")
	_expect(recorder.finish({"epoch": 8}, false).fps == -1.0, "headless reports no graphics FPS")

	var menu := Menu.new()
	add_child(menu)
	_expect(menu.find_child("BenchmarkButton", true, false) is Button, "main menu exposes benchmark")
	menu.free()
	var screen := Screen.new()
	add_child(screen)
	screen.set_process(false)
	_expect(screen.find_child("BenchmarkCount", true, false) is OptionButton and screen._count_picker.item_count == 4, "user can select all four workloads")
	# Exercise the actual UI flow and simulate 50 real units. Advance
	# preparation manually, skipping the real-time warmup delay in CI.
	screen._count_picker.select(0)
	screen._mode_picker.select(0)
	screen._start_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var arena = screen._arena
	_expect(is_instance_valid(arena), "screen prepares arena")
	if not is_instance_valid(arena):
		push_error("Benchmark arena not created")
		get_tree().quit(1)
		return
	screen._process(0.0)
	_expect(arena.spawned_count() == 20, "incremental spawning")
	screen._process(0.0)
	screen._process(0.0)
	_expect(arena.spawned_count() == 50 and screen._phase == Screen.PHASE_WARMUP, "exact final batch, warmup entered")
	_expect(arena.counts().alive == 50 and arena.counts().team2 == 0, "50 real friendly units registered")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var first: Unit = arena._units[0]
	var origin: Vector3 = first.global_position
	screen._begin_measurement()
	_expect(first.state == Unit.STATE_MOVE and screen._phase == Screen.PHASE_MEASURE, "screen issues real movement orders")
	for i: int in range(24):
		await get_tree().physics_frame
	_expect(first.global_position.distance_to(origin) > 0.05, "unit physically advances, not just a static model")
	_expect(arena.counts().alive == 50, "march has no combat losses")
	screen._process(0.0)
	var frames: int = screen._metrics._frames
	screen._abort_button.pressed.emit()
	_expect(screen._result["status"] == "ABORTED" and screen._result["metrics"]["frames"] == frames, "abort does not count a partial frame")
	_expect(screen._result["headless"] and screen._result["metrics"]["fps"] == -1.0 and screen._output.text.contains("50 initial units"), "real user report, graphical performance unavailable")
	_expect(not GameState.match_active and not first.is_physics_processing(), "finished benchmark stops simulation")
	screen.free()
	_expect(GameState.players.is_empty(), "arena removal resets test players")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Benchmark] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
