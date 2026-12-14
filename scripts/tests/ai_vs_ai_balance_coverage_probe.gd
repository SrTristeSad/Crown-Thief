extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_soak_harness_contract()
	_finish()


func _expect_soak_harness_contract() -> void:
	var source: String = _read_source("res://scripts/tests/ai_vs_ai_balance_soak_probe.gd")
	_expect(not source.is_empty(), "AI-vs-AI balance soak probe exists")
	_expect(source.contains("const MATCH_SECONDS"), "AI balance soak declares explicit match duration")
	_expect(source.contains("const TIME_SCALE"), "AI balance soak declares time scale")
	_expect(source.contains("const EXPECTED_FACTIONS"), "AI balance soak declares canonical faction field")
	_expect(source.contains("const MAX_FIELD_WIN_SHARE"), "AI balance soak declares field win-share guardrail")
	_expect(source.contains("MapWorldBuilder.build_match_world"), "AI balance soak builds a real match world")
	_expect(source.contains("scripts/ai/ai_controller.gd"), "AI balance soak attaches real AI controllers")
	_expect(source.contains("GameState.start_match"), "AI balance soak starts the match clock")
	_expect(source.contains("GameState.match_ended.connect"), "AI balance soak records keep-kill winners")
	_expect(source.contains("_decide_score_winner"), "AI balance soak has score fallback for timed matches")
	_expect(source.contains("[AI_BALANCE_REPORT]"), "AI balance soak emits machine-readable report prefix")
	_expect(source.contains("JSON.stringify"), "AI balance soak serializes report JSON")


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
	print("[PASS] AI-vs-AI balance coverage probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
