extends RefCounted
## Local diagnostics, sampled only while requested. None of these
## wall-clock or renderer measurements feed the gameplay simulation.
const HISTORY_LIMIT := 20
const SAMPLE_SECONDS := 0.5
const BYTES_PER_MIB := 1048576.0
const RATE_KEYS: Array[String] = ["queries", "direct", "cache_hits", "astar_searches"]

var _previous_nav: Dictionary = {}
var _previous_usec: int = -1
var _fps_history: Array[float] = []


func reset() -> void:
	_previous_nav.clear()
	_previous_usec = -1
	_fps_history.clear()


func navigation_rates(current: Dictionary, now_usec: int) -> Dictionary:
	var rates: Dictionary = {}
	for key: String in RATE_KEYS:
		rates[key] = -1.0
	var elapsed: float = float(now_usec - _previous_usec) / 1000000.0
	var valid: bool = not _previous_nav.is_empty() and _previous_usec >= 0 and elapsed >= 0.05 and elapsed <= 5.0 and current.get("epoch", -1) == _previous_nav.get("epoch", -2)
	if valid:
		for key: String in RATE_KEYS:
			if int(current.get(key, 0)) < int(_previous_nav.get(key, 0)):
				valid = false
				break
	if valid:
		for key: String in RATE_KEYS:
			rates[key] = float(int(current.get(key, 0)) - int(_previous_nav.get(key, 0))) / elapsed
	# Repeated immediate reads must not discard a valid sampling baseline.
	if _previous_usec < 0 or elapsed >= 0.05 or elapsed < 0.0 or current.get("epoch", -1) != _previous_nav.get("epoch", -2):
		_previous_nav = current.duplicate()
		_previous_usec = now_usec
	return rates


func record_fps(value: float) -> Dictionary:
	if is_finite(value) and value > 0.0:
		_fps_history.append(value)
		if _fps_history.size() > HISTORY_LIMIT:
			_fps_history.pop_front()
	if _fps_history.is_empty():
		return {"average": -1.0, "minimum": -1.0, "maximum": -1.0, "samples": 0}
	var sum: float = 0.0
	var minimum: float = INF
	var maximum: float = 0.0
	for fps: float in _fps_history:
		sum += fps
		minimum = minf(minimum, fps)
		maximum = maxf(maximum, fps)
	return {"average": sum / float(_fps_history.size()), "minimum": minimum, "maximum": maximum, "samples": _fps_history.size()}


static func local_counts(player: Player) -> Dictionary:
	var counts: Dictionary = {"units": 0, "workers": 0, "combatants": 0, "waiting": 0, "buildings": 0, "queued": 0}
	if player == null:
		return counts
	for node in player.units:
		if not is_instance_valid(node) or not node is Unit or node.dead or node.team != player.team:
			continue
		var unit: Unit = node
		counts.units += 1
		if unit.can_build():
			counts.workers += 1
		elif unit.can_attack():
			counts.combatants += 1
		if unit._route_waiting and unit.state != Unit.STATE_IDLE:
			counts.waiting += 1
	for node in player.buildings:
		if not is_instance_valid(node) or not node is Building or node.dead or node.team != player.team:
			continue
		var building: Building = node
		counts.buildings += 1
		counts.queued += building.queue.size()
	return counts


func capture(viewport: Viewport, player: Player, paused: bool) -> Dictionary:
	var now: int = Time.get_ticks_usec()
	var headless: bool = DisplayServer.get_name().to_lower() == "headless"
	var fps: float = Performance.get_monitor(Performance.TIME_FPS) if not headless else -1.0
	var nav: Dictionary = NavSystem.path_metrics()
	var data: Dictionary = {
		"fps": fps,
		"history": record_fps(fps),
		"process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"memory_mib": Performance.get_monitor(Performance.MEMORY_STATIC) / BYTES_PER_MIB,
		"memory_peak_mib": Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / BYTES_PER_MIB,
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"draw_calls": -1,
		"render_objects": -1,
		"primitives": -1,
		"video_mib": -1.0,
		"render_scale": SettingsState.render_scale_percent,
		"viewport": Vector2i.ZERO,
		"nav": nav,
		"rates": navigation_rates(nav, now),
		"local": local_counts(player),
		"paused": paused,
		"headless": headless,
	}
	if is_instance_valid(viewport):
		data.viewport = Vector2i(viewport.get_visible_rect().size)
		if not headless:
			# These are engine-wide counters, not GPU timing or utilization.
			data.draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			data.render_objects = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
			data.primitives = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			var video_bytes: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
			if video_bytes > 0.0:
				data.video_mib = video_bytes / BYTES_PER_MIB
	return data


static func _value(value: Variant, digits: int = 0, suffix: String = "") -> String:
	var number: float = float(value)
	if not is_finite(number) or number < 0.0:
		return "N/A"
	return (("%.*f" % [digits, number]) + suffix)


static func _rate(value: Variant) -> String:
	return _value(value, 1, "/s")


static func lines(data: Dictionary) -> Array[String]:
	var history: Dictionary = data["history"]
	var nav: Dictionary = data["nav"]
	var rates: Dictionary = data["rates"]
	var local: Dictionary = data["local"]
	var dimensions: Vector2i = data["viewport"]
	var status: String = "PAUSED" if bool(data["paused"]) else "LIVE"
	var result: Array[String] = [
		"PERFORMANCE  |  " + status,
		"FPS %s  |  ~%s/frame" % [_value(data["fps"]), _value(1000.0 / float(data["fps"]) if float(data["fps"]) > 0.0 else -1.0, 1, " ms")],
		"Recent FPS samples: avg %s / min %s / max %s" % [_value(history["average"], 1), _value(history["minimum"]), _value(history["maximum"])],
		"Process %s  |  Physics %s" % [_value(data["process_ms"], 2, " ms"), _value(data["physics_ms"], 2, " ms")],
		"Engine memory %s  |  Peak %s" % [_value(data["memory_mib"], 1, " MiB"), _value(data["memory_peak_mib"], 1, " MiB")],
		"Video memory reported: %s" % _value(data["video_mib"], 1, " MiB"),
		"Draw calls %s  |  Objects %s" % [_value(data["draw_calls"]), _value(data["render_objects"])],
		"Primitives %s  |  Nodes %s  |  Resources %s" % [_value(data["primitives"]), _value(data["nodes"]), _value(data["resources"])],
		"Viewport %dx%d  |  3D scale %d%%" % [dimensions.x, dimensions.y, int(data["render_scale"])],
		"Local units %d  |  Workers %d  |  Combatants %d" % [local.units, local.workers, local.combatants],
		"Local buildings %d  |  Queued %d  |  Waiting path %d" % [local.buildings, local.queued, local.waiting],
		"Nav requests %s  |  A* %s" % [_rate(rates.queries), _rate(rates.astar_searches)],
		"Direct %s  |  Cache hits %s" % [_rate(rates.direct), _rate(rates.cache_hits)],
		"Cached routes %d  |  Total A* %d" % [int(nav.get("cached_routes", 0)), int(nav.get("astar_searches", 0))],
	]
	return result


static func report_text(data: Dictionary) -> String:
	var header: String = "Crown Thief %s - local performance snapshot" % String(ProjectSettings.get_setting("application/config/version", ""))
	return header + "\n" + "\n".join(lines(data)) + "\nSampled engine statistics; FPS range is not a frame-time percentile. Memory is not total process RAM. No GPU utilization measurement.\n";
