extends RefCounted
## Local-only benchmark export and explicit baseline comparison.
## No settings, saved matches or simulation state are modified.
const UnitTiming = preload("res://scripts/benchmark/crown_unit_timing.gd")
const DIRECTORY := "user://benchmarks"
const BASELINE_PATH := DIRECTORY + "/baseline.json"
const SCHEMA := 1
const GRAPHICS_KEYS: Array[String] = ["render_scale_percent", "shadow_quality", "antialiasing", "adaptive_visuals"]
const MATCH_KEYS: Array[String] = ["version", "mode", "initial", "target_seconds", "viewport", "renderer", "cpu", "logical_cpus", "gpu", "vsync", "fps_limit"]


static func _json_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var result: Dictionary = {}
			for key: Variant in value:
				result[String(key)] = _json_value(value[key])
			return result
		TYPE_ARRAY:
			var result: Array = []
			for item: Variant in value:
				result.append(_json_value(item))
			return result
		TYPE_VECTOR2I, TYPE_VECTOR2:
			# JSON parsers return numeric values as floats. Canonicalize
			# native and reloaded reports to the same numeric representation.
			return [float(value.x), float(value.y)]
		TYPE_STRING_NAME:
			return String(value)
		TYPE_INT:
			return float(value)
		TYPE_FLOAT:
			return value if is_finite(value) else null
		TYPE_NIL, TYPE_BOOL, TYPE_STRING:
			return value
	return str(value)


static func snapshot(result: Dictionary) -> Dictionary:
	return {"schema": SCHEMA, "report": _json_value(result)}


static func _write(path: String, content: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(content)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	return error


static func _ensure_directory(directory: String) -> Error:
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))


static func export_report(result: Dictionary, report: String, directory: String = DIRECTORY) -> Dictionary:
	if result.is_empty():
		return {"error": ERR_INVALID_DATA}
	var error: Error = _ensure_directory(directory)
	if error != OK:
		return {"error": error}
	var stamp: String = Time.get_datetime_string_from_system(true).replace(":", "-")
	var stem: String = directory.path_join("benchmark_" + stamp + "_" + str(Time.get_ticks_usec()))
	# Never overwrite a previously exported run, including across sessions.
	var suffix: int = 0
	var unique: String = stem
	while FileAccess.file_exists(unique + ".json") or FileAccess.file_exists(unique + ".txt"):
		suffix += 1
		unique = stem + "_" + str(suffix)
	error = _write(unique + ".json", JSON.stringify(snapshot(result), "\t"))
	if error != OK:
		return {"error": error}
	error = _write(unique + ".txt", report)
	return {"error": error, "json": unique + ".json", "text": unique + ".txt" if error == OK else ""}


static func _positive(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) > 0.0


static func eligible(result: Dictionary) -> bool:
	if result.get("status") != "COMPLETE" or result.get("headless", true) != false:
		return false
	var stats: Variant = result.get("metrics")
	if not stats is Dictionary or not _positive(stats.get("fps")) or not _positive(stats.get("seconds")) or not _positive(result.get("target_seconds")):
		return false
	if float(stats["seconds"]) < float(result["target_seconds"]):
		return false
	for key: String in MATCH_KEYS:
		if not result.has(key):
			return false
	var settings: Variant = result.get("settings")
	if not settings is Dictionary:
		return false
	for key: String in GRAPHICS_KEYS:
		if not settings.has(key):
			return false
	return true


static func save_baseline(result: Dictionary, path: String = BASELINE_PATH) -> Error:
	if not eligible(result):
		return ERR_INVALID_DATA
	var error: Error = _ensure_directory(path.get_base_dir())
	if error != OK:
		return error
	return _write(path, JSON.stringify(snapshot(result), "\t"))


static func load_baseline(path: String = BASELINE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 2097152:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or parsed.get("schema") != SCHEMA:
		return {}
	var report: Variant = parsed.get("report")
	if not report is Dictionary or not eligible(report):
		return {}
	return report


static func compare(baseline: Dictionary, current: Dictionary) -> Dictionary:
	if not eligible(baseline) or not eligible(current):
		return {"ok": false, "reason": "Both runs must be complete graphical measurements."}
	var a: Dictionary = snapshot(baseline)["report"]
	var b: Dictionary = snapshot(current)["report"]
	var mismatch: Array[String] = []
	for key: String in MATCH_KEYS:
		if a[key] != b[key]:
			mismatch.append(key)
	if bool(a.get("unit_timing_enabled", false)) != bool(b.get("unit_timing_enabled", false)):
		mismatch.append("unit_timing_enabled")
	if not mismatch.is_empty():
		return {"ok": false, "reason": "Different test conditions: " + ", ".join(mismatch)}
	var changes: Array[String] = []
	for key: String in GRAPHICS_KEYS:
		if a["settings"][key] != b["settings"][key]:
			changes.append("%s: %s -> %s" % [key, str(a["settings"][key]), str(b["settings"][key])])
	var rows: Array[Dictionary] = []
	for key: String in ["fps", "p95_ms", "p99_ms", "worst_ms"]:
		var before: Variant = a["metrics"].get(key)
		var after: Variant = b["metrics"].get(key)
		if _positive(before) and _positive(after):
			rows.append({"metric": key, "baseline": before, "current": after, "delta_percent": 100.0 * (float(after) / float(before) - 1.0)})
	return {"ok": true, "changes": changes, "rows": rows, "baseline": a, "current": b}


static func format_comparison(baseline: Dictionary, current: Dictionary) -> String:
	if baseline.is_empty():
		return "No baseline selected. Complete a graphical test and choose Set baseline."
	var comparison: Dictionary = compare(baseline, current)
	if not bool(comparison.get("ok", false)):
		return "Comparison unavailable: " + String(comparison["reason"])
	var lines: Array[String] = ["BASELINE COMPARISON | baseline -> current"]
	var changes: Array = comparison["changes"]
	if changes.is_empty():
		lines.append("Same reported graphics settings.")
	else:
		for change: String in changes:
			lines.append(change)
	for row: Dictionary in comparison["rows"]:
		lines.append("%s: %.2f -> %.2f (%+.1f%%)" % [row["metric"], row["baseline"], row["current"], row["delta_percent"]])
	var a: Dictionary = comparison["baseline"]
	var b: Dictionary = comparison["current"]
	var a_avg: Dictionary = a["metrics"].get("engine_average", {})
	var b_avg: Dictionary = b["metrics"].get("engine_average", {})
	lines.append("Simulation seconds: %.2f -> %.2f" % [float(a.get("simulation_seconds", 0)), float(b.get("simulation_seconds", 0))])
	lines.append("Sampled mean alive: %.1f -> %.1f | fighting: %.1f -> %.1f" % [float(a_avg.get("alive", -1)), float(b_avg.get("alive", -1)), float(a_avg.get("fighting", -1)), float(b_avg.get("fighting", -1))])
	lines.append("Higher FPS and lower frame times are better. Workload, hardware load and build differences can affect results; this is not a causal isolation test.")
	return "\n".join(lines)


static func format_suite(runs: Array[Dictionary], status: String) -> String:
	var lines: Array[String] = ["CROWN THIEF | GRAPHICS SUITE | " + status, "%d/3 recorded runs" % runs.size()]
	var reference: Dictionary = {}
	for report: Dictionary in runs:
		var stats: Dictionary = report.get("metrics", {})
		var average: Dictionary = stats.get("engine_average", {})
		var profile: String = String(report.get("graphics_profile", "Unknown"))
		lines.append("%s | %s | FPS %s | P95 %s ms | mean alive %s | mean fighting %s" % [
			profile, String(report.get("status", "")), _suite_value(stats.get("fps")), _suite_value(stats.get("p95_ms")),
			_suite_value(average.get("alive")), _suite_value(average.get("fighting"))])
		if bool(report.get("unit_timing_enabled", false)):
			lines.append(UnitTiming.format_report(report))
		var diagnosis: Dictionary = report.get("diagnosis", {})
		for hint: Dictionary in diagnosis.get("hints", []):
			lines.append("  " + String(hint["detail"]))
		if reference.is_empty() and eligible(report):
			reference = report
		elif not reference.is_empty():
			lines.append(format_comparison(reference, report))
			var comparison: Dictionary = compare(reference, report)
			if comparison.get("ok", false):
				var ref_fps: float = float(reference["metrics"]["fps"])
				var current_fps: float = float(stats["fps"])
				var difference: float = absf(current_fps / ref_fps - 1.0)
				if difference >= 0.15:
					lines.append("Profile sensitivity: FPS differs by at least 15%; graphics workload is worth investigating, but this is not proof of GPU limitation.")
	lines.append("Fixed order: Performance, Balanced, Quality. Each run rebuilds the arena and warms up for 3 seconds. Shared engine/resource caches and thermal state may differ across runs.")
	if not runs.is_empty():
		var first: Dictionary = runs.front()
		lines.append("Workload: %s | %d initial units | %ss per profile" % [String(first.get("mode", "")), int(first.get("initial", 0)), str(first.get("target_seconds", 0))])
	return "\n".join(lines)


static func _suite_value(value: Variant) -> String:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value) < 0.0:
		return "N/A"
	return "%.2f" % float(value)


static func suite_report(runs: Array[Dictionary], status: String) -> Dictionary:
	return {"kind": "graphics_suite", "status": status, "runs": runs.duplicate(true)}
