extends RefCounted
## Diagnostic hints, not exclusive CPU/GPU attribution. Thresholds
## are documented screening heuristics and never modify gameplay.
const MIN_SECONDS := 5.0
const TARGET_FPS := 60.0
const PHYSICS_PRESSURE_RATIO := 0.8
const NAVIGATION_PRESSURE_PERCENT := 10.0
const SIMULATION_SLOW_RATIO := 0.9


static func _number(value: Variant) -> float:
	if not (value is int or value is float):
		return -1.0
	return float(value) if is_finite(float(value)) and float(value) >= 0.0 else -1.0


static func analyze(result: Dictionary) -> Dictionary:
	var stats: Dictionary = result.get("metrics", {})
	var average: Dictionary = stats.get("engine_average", {})
	var nav: Dictionary = stats.get("navigation", {})
	var combat: Dictionary = stats.get("combat", {})
	var seconds: float = _number(stats.get("seconds"))
	var fps: float = _number(stats.get("fps"))
	var headless: bool = bool(result.get("headless", true))
	var hints: Array[Dictionary] = []
	var evidence: Dictionary = {}
	var sufficient: bool = seconds >= MIN_SECONDS and result.get("status") == "COMPLETE"
	if not sufficient:
		return {"sufficient": false, "hints": hints, "evidence": evidence}
	var simulation: float = _number(result.get("simulation_seconds"))
	var physics: float = _number(average.get("physics_ms"))
	var ticks: float = _number(result.get("physics_ticks_per_second"))
	var nav_usec: float = _number(nav.get("timed_usec"))
	var timed_queries: float = _number(nav.get("timed_queries"))
	var queries: float = _number(nav.get("queries"))
	if simulation >= 0.0:
		evidence["simulation_ratio"] = simulation / seconds
		if simulation / seconds < SIMULATION_SLOW_RATIO:
			hints.append({"code": "simulation_slow", "detail": "Simulation advanced %.1f%% of real time; inspect physics and script workload." % (100.0 * simulation / seconds)})
	if physics >= 0.0 and ticks > 0.0:
		var budget: float = 1000.0 / ticks
		evidence["physics_mean_ms"] = physics
		evidence["physics_tick_budget_ms"] = budget
		if physics >= budget * PHYSICS_PRESSURE_RATIO:
			hints.append({"code": "physics_pressure", "detail": "Mean sampled physics %.2f ms approaches the %.2f ms tick budget. Includes script work; inspect movement, avoidance and combat." % [physics, budget]})
	if nav_usec >= 0.0 and timed_queries > 0.0:
		var share: float = nav_usec / (seconds * 1000000.0) * 100.0
		evidence["path_elapsed_ms"] = nav_usec / 1000.0
		evidence["path_calls"] = timed_queries
		evidence["path_mean_ms"] = nav_usec / timed_queries / 1000.0
		evidence["path_wall_percent"] = share
		if share >= NAVIGATION_PRESSURE_PERCENT:
			hints.append({"code": "navigation_pressure", "detail": "Timed path calls consumed %.1f%% of real measurement duration (includes the initial orders). Inspect route requests and A*." % share})
	if queries > 0.0:
		var searches: float = _number(nav.get("astar_searches"))
		if searches >= 0.0:
			evidence["astar_per_second"] = searches / seconds
			evidence["astar_per_query"] = searches / queries
	var candidates: float = _number(combat.get("candidates"))
	var full_scan: float = _number(combat.get("full_scan"))
	if candidates >= 0.0 and full_scan > 0.0:
		evidence["combat_candidate_ratio"] = candidates / full_scan
	# The engine's counters do not report exclusive GPU execution time.
	# Do not infer GPU limitation merely from high draw calls.
	if not headless and fps > 0.0:
		evidence["mean_frame_ms"] = 1000.0 / fps
		var limit: float = _number(result.get("fps_limit"))
		var goal: float = minf(TARGET_FPS, limit) if limit > 0.0 else TARGET_FPS
		evidence["screening_target_fps"] = goal
		if fps < goal * 0.9:
			hints.append({"code": "frame_throughput_low", "detail": "Average %.1f FPS is below the %.1f FPS screening target. Compare matched graphics profiles; GPU timing is not available." % [fps, goal]})
		var p99: float = _number(stats.get("p99_ms"))
		if p99 >= 0.0 and p99 > 2.0 * 1000.0 / fps:
			hints.append({"code": "frame_spikes", "detail": "P99 frame time %.1f ms exceeds twice the mean interval; inspect long-frame events and allocations." % p99})
	return {"sufficient": true, "headless": headless, "hints": hints, "evidence": evidence}


static func format_diagnosis(diagnosis: Dictionary) -> String:
	var lines: Array[String] = ["PERFORMANCE DIAGNOSIS | screening hints"]
	if not bool(diagnosis.get("sufficient", false)):
		lines.append("Insufficient complete measurement (at least 5 seconds required).")
		return "\n".join(lines)
	var evidence: Dictionary = diagnosis.get("evidence", {})
	if evidence.has("path_calls"):
		lines.append("Path timing: %d calls | %.2f ms total | %.3f ms/call | %.1f%% of real duration" % [int(evidence["path_calls"]), evidence["path_elapsed_ms"], evidence["path_mean_ms"], evidence["path_wall_percent"]])
	if evidence.has("astar_per_second"):
		lines.append("A* searches: %.1f/s | %.1f%% of path queries" % [evidence["astar_per_second"], 100.0 * float(evidence["astar_per_query"])])
	if evidence.has("combat_candidate_ratio"):
		lines.append("Combat candidates: %.1f%% of full-scan equivalent" % (100.0 * float(evidence["combat_candidate_ratio"])))
	var hints: Array = diagnosis.get("hints", [])
	if hints.is_empty():
		lines.append("No screening threshold exceeded; this does not rule out bottlenecks.")
	else:
		for hint: Dictionary in hints:
			lines.append("- " + String(hint["detail"]))
	if bool(diagnosis.get("headless", true)):
		lines.append("Headless: no graphics diagnosis.")
	lines.append("Path timings overlap engine script/physics counters; do not add them. These are heuristic signals, not exclusive subsystem utilization or GPU profiling.")
	return "\n".join(lines)
