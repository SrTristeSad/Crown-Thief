extends Node3D
const Report = preload("res://scripts/ui/crown_performance_report.gd")
const PanelScript = preload("res://scripts/ui/hud_performance_monitor.gd")
const Graphics = preload("res://scripts/ui/crown_graphics_controls.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _unit(id: StringName, team: int, pos: Vector3) -> Unit:
	var unit := Unit.new()
	unit.setup(id, team)
	add_child(unit)
	unit.global_position = pos
	unit.set_physics_process(false)
	return unit


func _ready() -> void:
	var original: Dictionary = SettingsState.to_dict()
	SettingsState.apply_dict({"show_performance_monitor": false}, false)
	var report = Report.new()
	var start: Dictionary = {"queries": 10, "direct": 2, "cache_hits": 5, "astar_searches": 3, "epoch": 1}
	var end: Dictionary = {"queries": 30, "direct": 6, "cache_hits": 17, "astar_searches": 7, "epoch": 1}
	_expect(report.navigation_rates(start, 1000000)["queries"] < 0.0, "first rate waits for baseline")
	var rates: Dictionary = report.navigation_rates(end, 1500000)
	_expect(is_equal_approx(rates["queries"], 40.0) and is_equal_approx(rates["astar_searches"], 8.0) and is_equal_approx(rates["cache_hits"], 24.0), "rates use actual elapsed wall time")
	var next: Dictionary = end.duplicate()
	next["epoch"] = 2
	next["queries"] = 99
	_expect(report.navigation_rates(next, 2000000)["queries"] < 0.0, "counter reset with larger new total not interpreted as activity")
	report.reset()
	for i: int in range(25):
		report.record_fps(float(30 + i))
	var history: Dictionary = report.record_fps(-1.0)
	_expect(history["samples"] == 20 and history["minimum"] == 35.0 and history["maximum"] == 54.0, "bounded sample history")
	_expect(is_equal_approx(float(history["average"]), 44.5), "mean of sampled FPS, not percentile")
	GameState.reset_match()
	GameState.human_team = 1
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 2000)
	GameState.register_player(2, GameState.AI, &"mirgath", 2000)
	NavSystem.build_grid(30, 20)
	var worker: Unit = _unit(&"mason", 1, Vector3(-12, 0, 0))
	var soldier: Unit = _unit(&"footguard", 1, Vector3(-10, 0, 0))
	var enemy: Unit = _unit(&"pit_reaver", 2, Vector3(10, 0, 0))
	var keep := Building.new()
	keep.setup(&"keep", 1, true)
	add_child(keep)
	keep.global_position = Vector3(-20, 0, 0)
	keep.set_physics_process(false)
	_expect(keep.enqueue_unit(&"mason"), "real queue")
	NavSystem.reserve_area(100, Vector3.ZERO, 2.0, 60.0)
	soldier.move_to(Vector3(10, 0, 0))
	_expect(soldier._route_waiting, "actual blocked unit")
	var local: Dictionary = Report.local_counts(GameState.get_player(1) as Player)
	_expect(local.units == 2 and local.workers == 1 and local.combatants == 1 and local.waiting == 1 and local.buildings == 1 and local.queued == 1, "owned units, actual waiting routes and queued work counted")
	var nav_before: Dictionary = NavSystem.path_metrics()
	var state_before: Dictionary = soldier.deterministic_state_snapshot()
	var snapshot: Dictionary = report.capture(get_viewport(), GameState.get_player(1) as Player, false)
	_expect(snapshot["local"] == local and snapshot["draw_calls"] < 0 and snapshot["video_mib"] < 0, "headless renderer metrics unavailable, not fake zero")
	_expect(Report.report_text(snapshot).contains("Local units 2") and Report.report_text(snapshot).contains("N/A"), "copyable report matches live values")
	_expect(NavSystem.path_metrics() == nav_before and soldier.deterministic_state_snapshot() == state_before, "sampling never queries routes or changes simulation")
	var epoch: int = int(nav_before["epoch"])
	NavSystem.reset_path_metrics()
	_expect(int(NavSystem.path_metrics()["epoch"]) > epoch, "metrics reset generation increments")

	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelScript.new()
	canvas.add_child(panel)
	_expect(not panel.visible and not panel.is_processing(), "hidden monitor performs no sampling")
	GameState.start_match()
	SettingsState.apply_dict({"show_performance_monitor": true}, false)
	_expect(panel.visible and panel.is_processing() and panel.report_text().contains("Local units 2"), "settings immediately activate monitor")
	SettingsState.apply_dict({"show_performance_monitor": false}, false)
	_expect(not panel.visible and not panel.is_processing() and panel._last.is_empty(), "hide stops sampling and clears baseline")
	var draft: Dictionary = SettingsState.to_dict()
	var controls := Graphics.new()
	controls.configure(draft, "Probe")
	canvas.add_child(controls)
	var toggle := controls.find_child("ProbePerformanceMonitorToggle", true, false) as CheckButton
	_expect(toggle != null, "shared graphics toggle exists")
	if toggle != null:
		toggle.toggled.emit(true)
		_expect(bool(draft["show_performance_monitor"]) and not SettingsState.show_performance_monitor, "draft respects Apply")
	SettingsState.apply_dict(draft, false)
	_expect(panel.visible, "applied preference shows monitor")
	var path: String = "user://crown_performance_probe.cfg"
	_expect(SettingsState.save_to_path(path) == OK, "performance preference saved")
	SettingsState.apply_dict({"show_performance_monitor": false}, false)
	_expect(SettingsState.load_from_path(path, false) == OK and SettingsState.show_performance_monitor, "performance preference round-trips")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameState.match_active = false
	panel._process(0.6)
	_expect(not panel.visible and not panel.is_processing(), "inactive match disables monitor")
	_expect(worker.team == 1 and enemy.team == 2, "enemy ownership not included in local unit totals")
	SettingsState.apply_dict(original, false)
	for failure: String in failures:
		push_error(failure)
	print("[Crown Performance Monitor] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
