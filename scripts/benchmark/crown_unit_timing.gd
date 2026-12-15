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
