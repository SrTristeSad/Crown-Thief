extends RefCounted
## Actual monotonic frame intervals, not Engine FPS samples. A bounded
## sample list is used only for percentiles; total throughput is exact.
const Plan = preload("res://scripts/benchmark/crown_benchmark_plan.gd")
const MAX_INTERVALS := 20000
const RENDER_KEYS: Array[String] = ["draw_calls", "primitives", "video_mib", "memory_mib", "process_ms", "physics_ms", "nodes", "resources", "fx_active", "fx_idle", "alive", "fighting"]
const SLOW_FRAME_MS: Array[float] = [1000.0 / 30.0, 50.0, 100.0]
var _start: int = -1
var _last: int = -1
var _frames: int = 0
var _worst_ms: float = 0.0
var _intervals: Array[float] = []
var _render_sums: Dictionary = {}
var _render_counts: Dictionary = {}
var _render_peaks: Dictionary = {}
var _render_minima: Dictionary = {}
var _nav_start: Dictionary = {}
var _combat_start: Dictionary = {}
var _slow_frames: Array[int] = [0, 0, 0]
var _checkpoints: Array[Dictionary] = []
var _window_worst_ms: float = 0.0


func begin(now: int, nav: Dictionary, combat: Dictionary = {}) -> void:
	_start = now
	_last = now
	_frames = 0
	_worst_ms = 0.0
	_intervals.clear()
	_render_sums.clear()
	_render_counts.clear()
	_render_peaks.clear()
	_render_minima.clear()
	_nav_start = nav.duplicate()
	_combat_start = combat.duplicate()
	_slow_frames = [0, 0, 0]
	_checkpoints.clear()
	_window_worst_ms = 0.0


func record(now: int) -> void:
	if _start < 0 or now <= _last:
		return
	var interval: float = float(now - _last) / 1000.0
	_last = now
	_frames += 1
	_worst_ms = maxf(_worst_ms, interval)
	_window_worst_ms = maxf(_window_worst_ms, interval)
	for i: int in range(SLOW_FRAME_MS.size()):
		if interval > SLOW_FRAME_MS[i]:
			_slow_frames[i] += 1
	if _intervals.size() < MAX_INTERVALS:
		_intervals.append(interval)


func elapsed() -> float:
	return maxf(0.0, float(_last - _start) / 1000000.0) if _start >= 0 else 0.0


func record_engine(sample: Dictionary) -> void:
	for key: String in RENDER_KEYS:
		var value: float = float(sample.get(key, -1.0))
		if value < 0.0 or not is_finite(value):
			continue
		_render_sums[key] = float(_render_sums.get(key, 0.0)) + value
		_render_counts[key] = int(_render_counts.get(key, 0)) + 1
		_render_peaks[key] = maxf(float(_render_peaks.get(key, 0.0)), value)
		_render_minima[key] = minf(float(_render_minima.get(key, value)), value)


# Checkpoints are measured at actual sample times, not idealized
# ten-second boundaries. Never split a stalled frame into fake frames.
func record_checkpoint(sample: Dictionary, force: bool = false) -> void:
	if _start < 0:
		return
	var seconds: float = elapsed()
	var previous: Dictionary = _checkpoints.back() if not _checkpoints.is_empty() else {}
	var span: float = seconds - float(previous.get("seconds", 0.0))
	if not previous.is_empty() and (span <= 0.0 or (not force and span < Plan.CHECKPOINT_SECONDS)):
		return
	var row: Dictionary = sample.duplicate()
	row["seconds"] = seconds
	row["frames"] = _frames
	row["window_seconds"] = span
	row["window_frames"] = _frames - int(previous.get("frames", 0))
	row["window_fps"] = float(row["window_frames"]) / span if span > 0.0 else -1.0
	row["window_worst_ms"] = _window_worst_ms if span > 0.0 else -1.0
	_checkpoints.append(row)
	_window_worst_ms = 0.0


static func percentile(values: Array[float], fraction: float) -> float:
	if values.is_empty():
		return -1.0
	var ordered: Array[float] = values.duplicate()
	ordered.sort()
	var index: int = clampi(ceili(float(ordered.size()) * clampf(fraction, 0.0, 1.0)) - 1, 0, ordered.size() - 1)
	return ordered[index]


func finish(nav: Dictionary, graphical: bool = true, combat: Dictionary = {}) -> Dictionary:
	var seconds: float = elapsed()
	var averages: Dictionary = {}
	var deltas: Dictionary = {}
	for key: String in RENDER_KEYS:
		var count: int = int(_render_counts.get(key, 0))
		averages[key] = float(_render_sums[key]) / float(count) if count > 0 else -1.0
	for key: String in ["queries", "direct", "cache_hits", "astar_searches", "timed_queries", "timed_usec", "los_cache_hits", "los_cache_misses", "crowd_detours", "crowd_rejoins", "crowd_replans", "passage_yields", "passage_exits", "passage_shortcuts"]:
		var valid: bool = nav.has(key) and _nav_start.has(key) and nav.get("epoch", -1) == _nav_start.get("epoch", -2) and int(nav.get(key, 0)) >= int(_nav_start.get(key, 0))
		deltas[key] = int(nav.get(key, 0)) - int(_nav_start.get(key, 0)) if valid else -1
	var combat_deltas: Dictionary = {}
	for key: String in ["queries", "candidates", "full_scan", "fallbacks", "cell_changes", "empty_cache_hits", "cell_probes", "bucket_snapshot_hits", "bucket_snapshot_builds", "melee_distribution_checks", "melee_redirects", "melee_approach_checks", "melee_approach_planned", "ranged_approach_checks", "ranged_approach_planned", "ranged_screened_approaches", "siege_approach_checks", "ram_approach_planned", "catapult_approach_planned"]:
		var valid: bool = combat.has(key) and _combat_start.has(key) and combat.get("epoch", -1) == _combat_start.get("epoch", -2) and int(combat.get(key, 0)) >= int(_combat_start.get(key, 0))
		combat_deltas[key] = int(combat.get(key, 0)) - int(_combat_start.get(key, 0)) if valid else -1
	return {"seconds": seconds, "frames": _frames,
		"fps": float(_frames) / seconds if graphical and seconds > 0.0 else -1.0,
		"p95_ms": percentile(_intervals, 0.95) if graphical else -1.0,
		"p99_ms": percentile(_intervals, 0.99) if graphical else -1.0,
		"worst_ms": _worst_ms if graphical and _frames > 0 else -1.0,
		"interval_samples": _intervals.size(), "sample_truncated": _frames > _intervals.size(),
		"slow_frames": _slow_frames.duplicate(), "checkpoints": _checkpoints.duplicate(true),
		"engine_average": averages, "engine_peak": _render_peaks.duplicate(), "engine_minimum": _render_minima.duplicate(), "navigation": deltas, "combat": combat_deltas}


static func _display(value: Variant, digits: int = 1) -> String:
	var number: float = float(value)
	if not is_finite(number) or number < 0.0:
		return "N/A"
	return "%.*f" % [digits, number]


static func format_report(result: Dictionary) -> String:
	var settings: Dictionary = result["settings"]
	var stats: Dictionary = result["metrics"]
	var ending: Dictionary = result["ending"]
	var average: Dictionary = stats["engine_average"]
	var nav: Dictionary = stats["navigation"]
	var dimensions: Vector2i = result["viewport"]
	var lines: Array[String] = [
		"CROWN THIEF | BENCHMARK %s" % String(result["version"]),
		"%s | %d initial units | %s" % [String(result["mode"]).capitalize(), int(result["initial"]), String(result["status"])],
		"Graphics profile: %s" % String(result.get("graphics_profile", "Current")), 
		"3D %d%% | Shadows %d | AA %d | Adaptive %s" % [int(settings["render_scale_percent"]), int(settings["shadow_quality"]), int(settings["antialiasing"]), str(settings["adaptive_visuals"])],
		"Viewport %dx%d | Renderer %s" % [dimensions.x, dimensions.y, String(result["renderer"])],
		"CPU: %s (%d logical) | GPU: %s" % [String(result.get("cpu", "N/A")), int(result.get("logical_cpus", 0)), String(result.get("gpu", "N/A"))],
		"VSync mode %s | FPS limit %s" % [_display(result.get("vsync", -1), 0), "Unlimited" if int(result.get("fps_limit", 0)) == 0 else str(result["fps_limit"])],
		"Real %.2fs | Simulation %.2fs | Frames %d" % [float(stats["seconds"]), float(result["simulation_seconds"]), int(stats["frames"])],
		"Average FPS %s | P95 frame %s ms | P99 %s ms" % [_display(stats["fps"]), _display(stats["p95_ms"]), _display(stats["p99_ms"])],
		"Worst frame %s ms | Interval samples %d" % [_display(stats["worst_ms"]), int(stats["interval_samples"])],
		"Mean process %s ms | Physics %s ms" % [_display(average["process_ms"], 2), _display(average["physics_ms"], 2)],
		"Mean draw calls %s | Primitives %s" % [_display(average["draw_calls"], 0), _display(average["primitives"], 0)],
		"Peak sampled engine memory %s MiB | Video %s MiB" % [_display(stats["engine_peak"].get("memory_mib", -1)), _display(stats["engine_peak"].get("video_mib", -1))],
		"Navigation: %s requests | %s A* | %s cached | %s direct" % [_display(nav["queries"], 0), _display(nav["astar_searches"], 0), _display(nav["cache_hits"], 0), _display(nav["direct"], 0)],
		"End: %d alive (T1 %d / T2 %d) | %d arrived | %d waiting" % [ending.alive, ending.team1, ending.team2, ending.arrived, ending.waiting],
		"Build/spawn %.2fs | Initial orders %.1fms" % [float(result["setup_seconds"]), float(result["order_ms"])],
	]
	lines.append("Grid visibility cache: %s hits | %s misses" % [_display(nav.get("los_cache_hits", -1), 0), _display(nav.get("los_cache_misses", -1), 0)])
	lines.append("Crowd recovery: %s detours | %s reused routes | %s recovery replans" % [_display(nav.get("crowd_detours", -1), 0), _display(nav.get("crowd_rejoins", -1), 0), _display(nav.get("crowd_replans", -1), 0)])
	lines.append("Narrow-passage following: %s speed-limited steering updates" % _display(nav.get("passage_yields", -1), 0))
	lines.append("Passage exits: %s | Direct rejoins to assigned destinations: %s" % [_display(nav.get("passage_exits", -1), 0), _display(nav.get("passage_shortcuts", -1), 0)])
	var combat: Dictionary = stats.get("combat", {})
	if int(combat.get("queries", -1)) >= 0:
		lines.append("Combat broad phase: %d queries | %d candidates vs %d full-scan equivalent" % [int(combat["queries"]), int(combat["candidates"]), int(combat["full_scan"])])
		lines.append("Combat index: %d fallback queries | %d cell updates" % [int(combat["fallbacks"]), int(combat["cell_changes"])])
		lines.append("Combat empty-cache hits: %s | Cell probes: %s" % [_display(combat.get("empty_cache_hits", -1), 0), _display(combat.get("cell_probes", -1), 0)])
		lines.append("Combat bucket snapshot reuse: %s hits | %s builds" % [_display(combat.get("bucket_snapshot_hits", -1), 0), _display(combat.get("bucket_snapshot_builds", -1), 0)])
		lines.append("Melee target distribution: %s checks | %s redirects" % [_display(combat.get("melee_distribution_checks", -1), 0), _display(combat.get("melee_redirects", -1), 0)])
		lines.append("Melee approach positions: %s checks | %s planned" % [_display(combat.get("melee_approach_checks", -1), 0), _display(combat.get("melee_approach_planned", -1), 0)])
		lines.append("Ranged approach positions: %s checks | %s planned | %s infantry-screened" % [_display(combat.get("ranged_approach_checks", -1), 0), _display(combat.get("ranged_approach_planned", -1), 0), _display(combat.get("ranged_screened_approaches", -1), 0)])
		lines.append("Siege approach positions: %s checks | %s ram | %s catapult" % [_display(combat.get("siege_approach_checks", -1), 0), _display(combat.get("ram_approach_planned", -1), 0), _display(combat.get("catapult_approach_planned", -1), 0)])
	if bool(stats["sample_truncated"]):
		lines.append("Percentiles use the first %d intervals (bounded sample)." % int(stats["interval_samples"]))
	if bool(result["headless"]):
		lines.append("Headless: graphics FPS and frame percentiles unavailable.")
	var slow: Array = stats.get("slow_frames", [])
	if slow.size() == 3 and not bool(result["headless"]):
		lines.append("Slow frames >33.3 / >50 / >100 ms: %d / %d / %d (overlapping thresholds)" % [slow[0], slow[1], slow[2]])
	var peak: Dictionary = stats["engine_peak"]
	lines.append("Peak sampled nodes %s | resources %s | pooled active %s | idle %s" % [_display(peak.get("nodes", -1), 0), _display(peak.get("resources", -1), 0), _display(peak.get("fx_active", -1), 0), _display(peak.get("fx_idle", -1), 0)])
	var minima: Dictionary = stats.get("engine_minimum", {})
	lines.append("Sampled live units: mean %s | minimum %s | peak %s | mean fighting %s" % [_display(average.get("alive", -1)), _display(minima.get("alive", -1), 0), _display(peak.get("alive", -1), 0), _display(average.get("fighting", -1))])
	var sustained: bool = result.get("mode", &"march") == &"sustained"
	if sustained:
		var reinforcements: Dictionary = result.get("reinforcements", {})
		lines.append("Replacements: %d (T1 %d / T2 %d) | blocked spawn attempts %d" % [int(reinforcements.get("replacements", 0)), int(reinforcements.get("team1", 0)), int(reinforcements.get("team2", 0)), int(reinforcements.get("blocked_attempts", 0))])
	var checkpoints: Array = stats.get("checkpoints", [])
	if not checkpoints.is_empty():
		lines.append("TIMELINE | real seconds / live units / fighting / FPS / worst ms / engine MiB / pooled nodes" + (" / replacements" if sustained else ""))
		for row: Dictionary in checkpoints:
			var line: String = "%.1fs | %d | %d | %s | %s | %s | %s active + %s idle" % [float(row["seconds"]), int(row.get("alive", 0)), int(row.get("fighting", 0)), _display(-1 if result["headless"] else row["window_fps"]), _display(-1 if result["headless"] else row["window_worst_ms"]), _display(row.get("memory_mib", -1)), _display(row.get("fx_active", -1), 0), _display(row.get("fx_idle", -1), 0)]
			if sustained:
				line += " | %d replacements" % int(row.get("replacements", 0))
			lines.append(line)
		var first: Dictionary = checkpoints.front()
		var last: Dictionary = checkpoints.back()
		var created: int = int(last.get("fx_allocations", 0)) - int(first.get("fx_allocations", 0))
		var reused: int = int(last.get("fx_reuses", 0)) - int(first.get("fx_reuses", 0))
		lines.append("FX pool: %d new roots | %d reused roots during measurement" % [created, reused])
	lines.append("Fixed camera, 3s warmup, up to %ds real measurement." % int(result.get("target_seconds", Plan.MEASURE_SECONDS)))
	if sustained:
		lines.append("Sustained: at most %d replacements per %.2fs of simulation; occupied spawn slots wait. Live count can fall below target." % [Plan.REINFORCEMENT_BATCH, Plan.REINFORCEMENT_INTERVAL])
	else:
		lines.append("No reinforcements; battle losses change the live workload.")
	lines.append("Engine counters are sampled, not total RAM or exclusive GPU timings. No data is uploaded.")
	return "\n".join(lines)
