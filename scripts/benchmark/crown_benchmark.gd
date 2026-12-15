extends Node3D
## User-facing standalone benchmark. Measurements are local and opt-in.
const Plan = preload("res://scripts/benchmark/crown_benchmark_plan.gd")
const Arena = preload("res://scripts/benchmark/crown_benchmark_arena.gd")
const Metrics = preload("res://scripts/benchmark/crown_benchmark_metrics.gd")
const PerformanceReport = preload("res://scripts/ui/crown_performance_report.gd")
const Tokens = preload("res://scripts/ui/hud_theme.gd")
const Graphics = preload("res://scripts/ui/crown_graphics_policy.gd")
const ReportExport = preload("res://scripts/benchmark/crown_benchmark_export.gd")
const Diagnosis = preload("res://scripts/benchmark/crown_benchmark_diagnosis.gd")
const UnitTiming = preload("res://scripts/benchmark/crown_unit_timing.gd")
const FxPool = preload("res://scripts/scenes/crown_fx_pool.gd")
const VisualBudget = preload("res://scripts/ui/crown_visual_budget.gd")
const POOLED_KINDS: Array[StringName] = [&"arrow", &"siege_stone", &"hit", &"wreck", &"damage_number"]
const PHASE_CONFIG := 0
const PHASE_SPAWN := 1
const PHASE_WARMUP := 2
const PHASE_MEASURE := 3
const PHASE_DONE := 4
const PHASE_BETWEEN := 5
const SUITE_PROFILES: Array[int] = [1, 2, 3]
const SUITE_SETTLE_SECONDS := 1.0
var _phase: int = PHASE_CONFIG
var _arena = null
var _memory_before_measurement: Dictionary = {}


func _memory_snapshot() -> Dictionary:
	var headless: bool = DisplayServer.get_name().to_lower() == "headless"
	return {"static_mib": float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0,
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"video_mib": -1.0 if headless else float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0}

var _metrics = Metrics.new()
var _engine_sampler = PerformanceReport.new()
var _count: int = 100
var _mode: StringName = &"march"
var _measure_seconds: float = Plan.MEASURE_SECONDS
var _settings: Dictionary = {}
var _graphics_preview_active: bool = false
var _path_timing_active: bool = false
var _unit_timing_active: bool = false
var _detailed_timing: bool = false
var _profile_name: String = "Current"
var _suite_running: bool = false
var _suite_index: int = 0
var _suite_runs: Array[Dictionary] = []
var _suite_adaptive: bool = true
var _suite_next_usec: int = 0
var _suite_status: String = ""
var _setup_start: int = 0
var _setup_seconds: float = 0.0
var _warmup_start: int = 0
var _simulation_start: float = 0.0
var _order_ms: float = 0.0
var _sample_at: int = 0
var _result: Dictionary = {}
var _baseline: Dictionary = {}
var _count_picker: OptionButton
var _mode_picker: OptionButton
var _duration_picker: OptionButton
var _profile_picker: OptionButton
var _adaptive_picker: CheckButton
var _timing_picker: CheckButton
var _profile_summary: Label
var _start_button: Button
var _suite_button: Button
var _abort_button: Button
var _again_button: Button
var _copy_button: Button
var _export_button: Button
var _baseline_button: Button
var _status: Label
var _progress: ProgressBar
var _output: Label


func _ready() -> void:
	name = "CrownBenchmark"
	# Fixed view for reproducible comparisons. No camera controls or
	# normal match HUD/AI are installed in this scene.
	var camera := Camera3D.new()
	add_child(camera)
	camera.global_position = Plan.CAMERA_POSITION
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.fov = 55.0
	camera.current = true
	_baseline = ReportExport.load_baseline()
	_build_ui()


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := Panel.new()
	panel.anchor_left = 0
	panel.anchor_top = 0
	panel.offset_left = 18
	panel.offset_top = 18
	panel.offset_right = 790
	panel.offset_bottom = 670
	Tokens.style_panel(panel, true)
	canvas.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 16
	box.offset_right = -16
	box.offset_top = 12
	box.offset_bottom = -12
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := _label("PERFORMANCE BENCHMARK", 22)
	Tokens.style_title(title, 22)
	box.add_child(title)
	var note := _label("Choose an initial army size and workload. Choose a temporary graphics profile. Your saved settings will not change. 3s warmup, then the selected measurement duration.", 14, true)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	var choices := HBoxContainer.new()
	box.add_child(choices)
	_count_picker = OptionButton.new()
	_count_picker.name = "BenchmarkCount"
	for count: int in Plan.COUNTS:
		_count_picker.add_item("%d units" % count)
	_count_picker.select(1)
	_count_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Tokens.style_command_button(_count_picker, Vector2(160, 38), true)
	choices.add_child(_count_picker)
	_mode_picker = OptionButton.new()
	_mode_picker.name = "BenchmarkMode"
	_mode_picker.add_item("March (no enemy)")
	_mode_picker.add_item("Battle (two factions)")
	_mode_picker.add_item("Sustained battle (reinforcements)")
	_mode_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Tokens.style_command_button(_mode_picker, Vector2(230, 38), true)
	choices.add_child(_mode_picker)
	_duration_picker = OptionButton.new()
	_duration_picker.name = "BenchmarkDuration"
	for seconds: int in Plan.MEASURE_DURATIONS:
		_duration_picker.add_item("%d s" % seconds)
	_duration_picker.select(0)
	_duration_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Tokens.style_command_button(_duration_picker, Vector2(100, 38), true)
	choices.add_child(_duration_picker)
	var graphics_row := HBoxContainer.new()
	box.add_child(graphics_row)
	_profile_picker = OptionButton.new()
	_profile_picker.name = "BenchmarkGraphicsProfile"
	_profile_picker.add_item("Current", -1)
	for index: int in range(Graphics.PRESETS.size()):
		_profile_picker.add_item(Graphics.PRESET_NAMES[index], index)
	_profile_picker.select(0)
	_profile_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Tokens.style_command_button(_profile_picker, Vector2(230, 38), true)
	graphics_row.add_child(_profile_picker)
	_adaptive_picker = CheckButton.new()
	_adaptive_picker.name = "BenchmarkAdaptiveVisuals"
	_adaptive_picker.text = "Adaptive visuals"
	_adaptive_picker.set_pressed_no_signal(SettingsState.adaptive_visuals)
	graphics_row.add_child(_adaptive_picker)
	_profile_summary = _label("", 13, true)
	_profile_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_profile_summary)
	_timing_picker = CheckButton.new()
	_timing_picker.name = "BenchmarkUnitTiming"
	_timing_picker.text = "Detailed unit timing (adds instrumentation overhead)"
	box.add_child(_timing_picker)
	_profile_picker.item_selected.connect(func(_index: int) -> void: _refresh_profile_summary())
	_adaptive_picker.toggled.connect(func(_enabled: bool) -> void: _refresh_profile_summary())
	_refresh_profile_summary()
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	_start_button = _button("Start", _start)
	buttons.add_child(_start_button)
	_suite_button = _button("Run 3 profiles", _start_suite)
	buttons.add_child(_suite_button)
	_abort_button = _button("Abort", _abort)
	_abort_button.disabled = true
	buttons.add_child(_abort_button)
	_again_button = _button("New test", _new_test)
	_again_button.disabled = true
	buttons.add_child(_again_button)
	var back: Button = _button("Main menu", _back)
	buttons.add_child(back)
	_status = _label("Ready. The test does not change saved games." + (" Baseline available." if not _baseline.is_empty() else ""), 15)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	_progress = ProgressBar.new()
	_progress.min_value = 0
	_progress.max_value = 100
	_progress.show_percentage = true
	_progress.custom_minimum_size.y = 20
	box.add_child(_progress)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_output = _label("March: two friendly groups cross the same field without combat.\nBattle: Dardanor and Mirgath fight without replacements.\nSustained: the same factions fight with bounded replacements for fallen units.\n\nCounts are total initial units, not units per faction.", 14, true)
	_output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_output.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(_output)
	var report_buttons := HBoxContainer.new()
	box.add_child(report_buttons)
	_copy_button = _button("Copy report", _copy_report)
	_copy_button.disabled = true
	report_buttons.add_child(_copy_button)
	_export_button = _button("Export", _export_report)
	_export_button.disabled = true
	report_buttons.add_child(_export_button)
	_baseline_button = _button("Set baseline", _set_baseline)
	_baseline_button.disabled = true
	report_buttons.add_child(_baseline_button)


func _label(value: String, font_size: int, muted: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	Tokens.style_body_label(label, muted)
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	Tokens.style_command_button(button, Vector2(110, 34), true)
	button.pressed.connect(callback)
	return button


func _selected_graphics() -> Dictionary:
	var values: Dictionary = SettingsState.benchmark_graphics_snapshot()
	var preset_index: int = _profile_picker.selected - 1
	if preset_index >= 0:
		values.merge(Graphics.preset(preset_index), true)
	values["adaptive_visuals"] = _adaptive_picker.button_pressed
	return values


func _refresh_profile_summary() -> void:
	var values: Dictionary = _selected_graphics()
	_profile_summary.text = "3D %d%% | Shadows %s | AA %s | Adaptive %s" % [
		int(values["render_scale_percent"]), Graphics.SHADOW_OPTIONS[int(values["shadow_quality"])],
		Graphics.AA_OPTIONS[int(values["antialiasing"])], "On" if values["adaptive_visuals"] else "Off"]


func _restore_graphics() -> void:
	if _graphics_preview_active:
		_graphics_preview_active = false
		SettingsState.end_benchmark_graphics()


func _stop_path_timing() -> void:
	if _path_timing_active:
		_path_timing_active = false
		NavSystem.set_benchmark_path_timing(false)
	if _unit_timing_active:
		_unit_timing_active = false
		UnitTiming.stop()


func _exit_tree() -> void:
	_stop_path_timing()
	_restore_graphics()


func _read_workload() -> void:
	_count = Plan.COUNTS[_count_picker.selected]
	_mode = Plan.MODES[_mode_picker.selected]
	_measure_seconds = float(Plan.MEASURE_DURATIONS[_duration_picker.selected])
	_detailed_timing = _timing_picker.button_pressed


func _start() -> void:
	if _phase != PHASE_CONFIG:
		return
	_read_workload()
	_start_run(_profile_picker.get_item_text(_profile_picker.selected), _selected_graphics())


func _start_suite() -> void:
	if _phase != PHASE_CONFIG:
		return
	_read_workload()
	_suite_running = true
	_suite_index = 0
	_suite_runs.clear()
	_suite_status = ""
	_suite_adaptive = _adaptive_picker.button_pressed
	_start_suite_run()


func _start_suite_run() -> void:
	var profile: int = SUITE_PROFILES[_suite_index]
	var values: Dictionary = Graphics.preset(profile)
	values["adaptive_visuals"] = _suite_adaptive
	_start_run(Graphics.PRESET_NAMES[profile], values)


func _start_run(profile: String, values: Dictionary) -> void:
	_profile_name = profile
	if not SettingsState.begin_benchmark_graphics(values):
		if _suite_running:
			_end_suite("FAILED", "Another graphics preview is active.")
		else:
			_status.text = "Another graphics preview is active."
		return
	_graphics_preview_active = true
	_settings = SettingsState.to_dict()
	_result = {}
	_phase = PHASE_SPAWN
	_count_picker.disabled = true
	_mode_picker.disabled = true
	_duration_picker.disabled = true
	_profile_picker.disabled = true
	_adaptive_picker.disabled = true
	_timing_picker.disabled = true
	_start_button.disabled = true
	_suite_button.disabled = true
	_abort_button.disabled = false
	_status.text = _suite_prefix() + "Preparing fixed benchmark arena..."
	_progress.value = 0
	_output.text = ReportExport.format_suite(_suite_runs, "RUNNING") if _suite_running else ""
	_setup_start = Time.get_ticks_usec()
	# Allow the status to paint before the synchronous world setup.
	call_deferred("_prepare_arena")


func _prepare_arena() -> void:
	if _phase != PHASE_SPAWN:
		return
	_arena = Arena.new()
	add_child(_arena)
	if not _arena.prepare(_count, _mode):
		_finish_without_measurement("Unable to prepare arena.")


func _suite_prefix() -> String:
	return "%d/%d %s | " % [_suite_index + 1, SUITE_PROFILES.size(), _profile_name] if _suite_running else ""


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	match _phase:
		PHASE_BETWEEN:
			if now >= _suite_next_usec:
				_start_suite_run()
		PHASE_SPAWN:
			if not is_instance_valid(_arena):
				return
			_arena.spawn_batch()
			var spawned: int = _arena.spawned_count()
			_status.text = _suite_prefix() + "Creating units: %d / %d" % [spawned, _count]
			_progress.value = 100.0 * float(spawned) / float(_count)
			if spawned == _count:
				_setup_seconds = float(Time.get_ticks_usec() - _setup_start) / 1000000.0
				if not _arena.begin_warmup():
					_finish_without_measurement("Unable to start warmup.")
					return
				_phase = PHASE_WARMUP
				_warmup_start = Time.get_ticks_usec()
		PHASE_WARMUP:
			var elapsed: float = float(now - _warmup_start) / 1000000.0
			_status.text = _suite_prefix() + "Warmup: %.1f / %.1f s" % [elapsed, Plan.WARMUP_SECONDS]
			_progress.value = 100.0 * clampf(elapsed / Plan.WARMUP_SECONDS, 0.0, 1.0)
			if elapsed >= Plan.WARMUP_SECONDS:
				_begin_measurement()
		PHASE_MEASURE:
			_metrics.record(now)
			if _metrics.elapsed() < _measure_seconds:
				_arena.tick_reinforcements()
			if now >= _sample_at:
				_sample_at = now + 500000
				var sample: Dictionary = _capture_sample()
				_metrics.record_engine(sample)
				_metrics.record_checkpoint(sample)
				_status.text = _suite_prefix() + "Measuring: %.1f / %.1f s | %d alive" % [_metrics.elapsed(), _measure_seconds, int(sample["alive"])]
				if _mode == &"sustained":
					_status.text += " | %d replacements" % int(sample["replacements"])
				_progress.value = 100.0 * clampf(_metrics.elapsed() / _measure_seconds, 0.0, 1.0)
			if _metrics.elapsed() >= _measure_seconds:
				_finish("COMPLETE")


func _begin_measurement() -> void:
	_simulation_start = GameState.match_time
	_engine_sampler.reset()
	_memory_before_measurement = _memory_snapshot()
	var now: int = Time.get_ticks_usec()
	NavSystem.set_benchmark_path_timing(true)
	_path_timing_active = true
	if _detailed_timing:
		UnitTiming.begin()
		_unit_timing_active = true
	_metrics.begin(now, NavSystem.path_metrics(), CombatIndex.metrics())
	_metrics.record_checkpoint(_capture_sample())
	_arena.issue_orders()
	_order_ms = float(Time.get_ticks_usec() - now) / 1000.0
	_sample_at = now
	_phase = PHASE_MEASURE
	_status.text = _suite_prefix() + "Measuring..."
	_progress.value = 0


# Read the arena-owned effect pool.
# These counters are presentation-only and sampled at the existing cadence.
func _capture_sample() -> Dictionary:
	var sample: Dictionary = _engine_sampler.capture(get_viewport(), null, false)
	var live: Dictionary = _arena.counts()
	sample["alive"] = int(live["alive"])
	sample["fighting"] = int(live["fighting"])
	var reinforcement: Dictionary = _arena.reinforcement_metrics()
	sample["replacements"] = int(reinforcement["replacements"])
	sample["blocked_spawn_attempts"] = int(reinforcement["blocked_attempts"])
	var owner: Node = _arena
	var idle: Dictionary = owner.get_meta(FxPool.IDLE_META, {})
	var idle_count: int = 0
	var active_count: int = 0
	for kind: StringName in POOLED_KINDS:
		for node: Variant in idle.get(kind, []):
			if is_instance_valid(node) and not node.is_queued_for_deletion():
				idle_count += 1
		active_count += get_tree().get_node_count_in_group(StringName(VisualBudget.GROUP_PREFIX + String(kind)))
	sample["fx_active"] = active_count
	sample["fx_idle"] = idle_count
	sample["fx_allocations"] = int(owner.get_meta(FxPool.ALLOCATIONS_META, 0))
	sample["fx_reuses"] = int(owner.get_meta(FxPool.REUSES_META, 0))
	if _unit_timing_active:
		sample["unit_timing"] = UnitTiming.snapshot()
	return sample


func _finish(status: String) -> void:
	# Capture before freezing or clearing any actors. An abort remains
	# visibly marked and can never be confused with a complete run.
	# The final process frame was already recorded. Abort also uses the
	# last complete interval rather than inventing a partial frame.
	var headless: bool = DisplayServer.get_name().to_lower() == "headless"
	_metrics.record_checkpoint(_capture_sample(), true)
	_result = {"version": ProjectSettings.get_setting("application/config/version", ""),
		"target_seconds": _measure_seconds, "graphics_profile": _profile_name,
		"mode": _mode, "initial": _count, "status": status, "settings": _settings.duplicate(),
		"viewport": Vector2i(get_viewport().get_visible_rect().size),
		"renderer": RenderingServer.get_current_rendering_method(),
		"cpu": OS.get_processor_name(), "logical_cpus": OS.get_processor_count(),
		"gpu": RenderingServer.get_video_adapter_name() if not headless else "N/A",
		"vsync": int(DisplayServer.window_get_vsync_mode()) if not headless else -1,
		"fps_limit": Engine.max_fps,
		"physics_ticks_per_second": Engine.physics_ticks_per_second,
		"unit_timing_enabled": _detailed_timing,
		"unit_timing": UnitTiming.snapshot() if _unit_timing_active else {},
		"simulation_seconds": maxf(0.0, GameState.match_time - _simulation_start),
		"setup_seconds": _setup_seconds, "order_ms": _order_ms, "headless": headless,
		"memory_start": _memory_before_measurement.duplicate(), "memory_end": _memory_snapshot(),
		"ending": _arena.counts(), "reinforcements": _arena.reinforcement_metrics(),
		"metrics": _metrics.finish(NavSystem.path_metrics(), not headless, CombatIndex.metrics())}
	_stop_path_timing()
	_result["diagnosis"] = Diagnosis.analyze(_result)
	_arena.freeze()
	_restore_graphics()
	if _suite_running:
		_suite_runs.append(_result.duplicate(true))
		_dispose_arena()
		if status != "COMPLETE":
			_end_suite("ABORTED", "Graphics suite aborted.")
		elif _suite_index + 1 >= SUITE_PROFILES.size():
			_end_suite("COMPLETE", "Graphics suite complete.")
		else:
			_suite_index += 1
			_phase = PHASE_BETWEEN
			_suite_next_usec = Time.get_ticks_usec() + int(SUITE_SETTLE_SECONDS * 1000000.0)
			_status.text = "Preparing next profile..."
			_output.text = ReportExport.format_suite(_suite_runs, "RUNNING")
		return
	_phase = PHASE_DONE
	_status.text = "Benchmark " + status.to_lower() + "."
	_output.text = _format_full_report()
	_abort_button.disabled = true
	_again_button.disabled = false
	_copy_button.disabled = false
	_export_button.disabled = false
	_baseline_button.disabled = not ReportExport.eligible(_result)
	if status == "COMPLETE":
		_progress.value = 100


func _dispose_arena() -> void:
	if is_instance_valid(_arena):
		_arena.freeze()
		_arena.free()
	_arena = null


func _end_suite(status: String, message: String) -> void:
	_restore_graphics()
	_dispose_arena()
	_suite_running = false
	_suite_status = status
	_phase = PHASE_DONE
	_status.text = message
	_output.text = ReportExport.format_suite(_suite_runs, status)
	_abort_button.disabled = true
	_again_button.disabled = false
	_copy_button.disabled = _suite_runs.is_empty()
	_export_button.disabled = _suite_runs.is_empty()
	_baseline_button.disabled = true
	if status == "COMPLETE":
		_progress.value = 100


func _finish_without_measurement(message: String, suite_status: String = "FAILED") -> void:
	_stop_path_timing()
	if is_instance_valid(_arena):
		_arena.freeze()
	_restore_graphics()
	if _suite_running:
		_end_suite(suite_status, message)
		return
	_phase = PHASE_DONE
	_status.text = message
	_output.text = "No measurement report was produced."
	_abort_button.disabled = true
	_again_button.disabled = false


func _abort() -> void:
	if _phase == PHASE_MEASURE:
		_finish("ABORTED")
	elif _phase in [PHASE_SPAWN, PHASE_WARMUP, PHASE_BETWEEN]:
		_finish_without_measurement("Aborted before measurement.", "ABORTED")


func _new_test() -> void:
	if _phase == PHASE_DONE:
		# Reload the disposable scene, removing corpses, active effects,
		# units, nav obstacles and previous measurement data.
		get_tree().call_deferred("reload_current_scene")


func _back() -> void:
	if _phase in [PHASE_SPAWN, PHASE_WARMUP, PHASE_MEASURE, PHASE_BETWEEN]:
		_abort()
	if is_instance_valid(_arena):
		_arena.freeze()
	SceneTransition.go("res://scenes/main_menu.tscn")


func _copy_report() -> void:
	if (not _result.is_empty() or not _suite_runs.is_empty()) and DisplayServer.get_name().to_lower() != "headless":
		DisplayServer.clipboard_set(_format_full_report())


func _export_report() -> void:
	if _result.is_empty() and _suite_runs.is_empty():
		return
	var data: Dictionary = ReportExport.suite_report(_suite_runs, _suite_status) if not _suite_status.is_empty() else _result
	var exported: Dictionary = ReportExport.export_report(data, _format_full_report())
	var error: int = int(exported["error"])
	if error == OK:
		_status.text = "Saved TXT + JSON to " + ProjectSettings.globalize_path(String(exported["json"]).get_base_dir())
	elif exported.has("json"):
		_status.text = "JSON saved; TXT failed: " + error_string(error)
	else:
		_status.text = "Export failed: " + error_string(error)


func _set_baseline() -> void:
	var error: int = ReportExport.save_baseline(_result)
	if error == OK:
		_baseline = ReportExport.snapshot(_result)["report"]
		_status.text = "Baseline saved locally. Run the same workload with different graphics settings."
		_output.text = _format_full_report()
	else:
		_status.text = "Baseline not saved: " + error_string(error)


func _format_full_report() -> String:
	if not _suite_status.is_empty():
		return ReportExport.format_suite(_suite_runs, _suite_status)
	var report: String = Metrics.format_report(_result)
	for phase: String in ["start", "end"]:
		var snapshot: Dictionary = _result.get("memory_" + phase, {})
		if snapshot.is_empty():
			continue
		var video: float = float(snapshot["video_mib"])
		report += "\nMemory %s: static %.2f MiB | resources %d | nodes %d | video %s" % [phase, float(snapshot["static_mib"]), int(snapshot["resources"]), int(snapshot["nodes"]), "N/A" if video < 0.0 else "%.2f MiB" % video]
	return report + "\n\n" + Diagnosis.format_diagnosis(_result["diagnosis"]) + "\n\n" + UnitTiming.format_report(_result) + "\n\n" + ReportExport.format_comparison(_baseline, _result)
