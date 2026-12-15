extends RefCounted
## Opt-in instrumentation for selected Unit script methods. Disabled
## in normal gameplay and ordinary benchmark runs. Nested timings may
## overlap; they are not exclusive engine or GPU execution times.
const ACQUIRE := 0
const MOVEMENT_PLAN := 1
const MOVEMENT_APPLY := 2
const PRESENTATION := 3
const KEYS: Array[String] = ["target_acquisition", "movement_planning", "movement_application", "presentation_script"]
static var enabled: bool = false
static var _calls: Array[int] = [0, 0, 0, 0]
static var _total_usec: Array[int] = [0, 0, 0, 0]
static var _peak_usec: Array[int] = [0, 0, 0, 0]


static func begin() -> void:
	_calls.fill(0)
	_total_usec.fill(0)
	_peak_usec.fill(0)
	enabled = true


static func stop() -> void:
	enabled = false


static func record(kind: int, elapsed_usec: int) -> void:
	if not enabled or kind < 0 or kind >= KEYS.size() or elapsed_usec < 0:
		return
	_calls[kind] += 1
	_total_usec[kind] += elapsed_usec
	_peak_usec[kind] = maxi(_peak_usec[kind], elapsed_usec)


static func snapshot() -> Dictionary:
	var result: Dictionary = {}
	for i: int in range(KEYS.size()):
		var count: int = _calls[i]
		result[KEYS[i]] = {
			"calls": count,
			"total_usec": _total_usec[i],
			"mean_usec": float(_total_usec[i]) / float(count) if count > 0 else -1.0,
			"peak_usec": _peak_usec[i] if count > 0 else -1,
		}
	return result


static func format_report(result: Dictionary) -> String:
	if not bool(result.get("unit_timing_enabled", false)):
		return "Detailed unit timing: disabled."
	var seconds: float = float(result.get("metrics", {}).get("seconds", 0.0))
	var timing: Dictionary = result.get("unit_timing", {})
	var lines: Array[String] = ["DETAILED UNIT SCRIPT TIMING | opt-in instrumentation"]
	for key: String in KEYS:
		var row: Dictionary = timing.get(key, {})
		var calls: int = int(row.get("calls", 0))
		if calls <= 0:
			lines.append(key + ": no timed calls")
			continue
		var total: float = float(row["total_usec"]) / 1000.0
		var share: String = "%.1f%% of real duration" % (total / (seconds * 10.0)) if seconds > 0.0 else "duration unavailable"
		lines.append("%s: %d calls | %.2f ms total | %.3f ms/call | %.3f ms peak | %s" % [
			key, calls, total, float(row["mean_usec"]) / 1000.0, float(row["peak_usec"]) / 1000.0, share])
	if bool(result.get("headless", true)):
		lines.append("Headless: visual script updates are not timed.")
	lines.append("Includes timing overhead and nested work (including navigation). Do not sum the rows. Presentation excludes automatic AnimationPlayer evaluation, skeleton processing and GPU work.")
	return "\n".join(lines)
