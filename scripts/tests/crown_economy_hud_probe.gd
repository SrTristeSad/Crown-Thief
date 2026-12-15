extends Node3D
const Report = preload("res://scripts/ui/crown_economy_report.gd")
const Overlay = preload("res://scripts/ui/hud_economy_overlay.gd")
const TopBar = preload("res://scripts/ui/hud_top_bar.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _building(id: StringName, team: int, pos: Vector3) -> Building:
	var b := Building.new()
	b.setup(id, team, true)
	add_child(b)
	b.global_position = pos
	b.set_physics_process(false)
	return b


func _worker(id: StringName, team: int, pos: Vector3) -> Unit:
	var worker := Unit.new()
	worker.setup(id, team)
	add_child(worker)
	worker.global_position = pos
	worker.set_physics_process(false)
	return worker


func _ready() -> void:
	GameState.reset_match()
	GameState.human_team = 1
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 2000)
	GameState.register_player(2, GameState.AI, &"mirgath", 8000)
	GameState.start_match()
	NavSystem.build_grid(48, 32)
	var player := GameState.get_player(1) as Player
	var keep: Building = _building(&"keep", 1, Vector3(-20, 0, 0))
	var farm: Building = _building(&"farm", 1, Vector3(-20, 0, 8))
	var mine: Building = _building(&"mine", 1, Vector3(-12, 0, 0))
	var barracks: Building = _building(&"barracks", 1, Vector3(-28, 0, 0))
	var hostile: Building = _building(&"mine", 2, Vector3(20, 0, 0))
	var idle: Unit = _worker(&"mason", 1, Vector3(-18, 0, 5))
	var gatherer: Unit = _worker(&"mason", 1, Vector3(-16, 0, 2))
	var builder: Unit = _worker(&"mason", 1, Vector3(-22, 0, 6))
	var enemy: Unit = _worker(&"drudge", 2, Vector3(18, 0, 5))
	var soldier: Unit = _worker(&"footguard", 1, Vector3(-15, 0, -5))
	gatherer.start_harvest(mine)
	gatherer._harvest_cargo = 7
	builder.state = Unit.STATE_BUILD
	_expect(keep.enqueue_unit(&"mason") and keep.enqueue_unit(&"mason"), "real queue populated")
	var report: Dictionary = Report.snapshot(player)
	_expect(report.workers == 3 and report.idle == 1 and report.harvesting == 1 and report.building == 1, "worker task counts")
	_expect(report.cargo == 7 and report.capacity == 2 and report.occupied == 1, "cargo and staffed slots")
	_expect(is_equal_approx(float(report.potential), 10.0), "nominal yield not confused with received gold")
	_expect(report.queued == 2 and report.active_queues == 1, "real training queue")
	_expect(report.sources.size() == 2 and report.producers.size() == 2 and report.gold == player.gold, "only local buildings and gold")
	var samples: Array[Dictionary] = []
	Report.record_sample(samples, 0.0, 0)
	Report.record_sample(samples, 5.0, 100)
	_expect(is_equal_approx(Report.received_rate(samples), 20.0), "received rate")
	Report.record_sample(samples, 5.0, 110)
	_expect(samples.size() == 2, "paused time does not add samples")
	Report.record_sample(samples, 15.0, 130)
	_expect(is_equal_approx(Report.received_rate(samples), 3.0), "rolling window")
	Report.record_sample(samples, 1.0, 0)
	_expect(samples.size() == 1 and Report.received_rate(samples) < 0.0, "load/reset clears history")
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := Overlay.new()
	canvas.add_child(panel)
	var top := TopBar.new()
	canvas.add_child(top)
	top.economy_requested.connect(panel.open)
	var button := top.find_child("EconomyButton", true, false) as Button
	_expect(button != null, "actual top-bar economy button")
	if button != null:
		button.pressed.emit()
	_expect(panel.visible and panel._source_rows.size() == 2 and panel._producer_rows.size() == 2, "overlay opened through signal")
	var original_row: Button = panel._source_rows.get(mine.get_instance_id())
	var initial_gold: int = player.gold
	GameState.add_gold(1, 20)
	GameState.match_time = 5.0
	panel._sample()
	panel.refresh_now()
	_expect(panel._source_rows.get(mine.get_instance_id()) == original_row, "rows remain stable")
	_expect(panel._summary.text.contains(str(initial_gold + 20)), "live gold reflected")
	_expect(panel._income.text.contains("4.0 gold/s"), "actual received rate distinct from potential")
	_expect(panel._idle_button.text.contains("(1)") and not panel._idle_button.disabled, "idle worker action enabled")
	panel._idle_button.pressed.emit()
	_expect(not panel.visible and Selection.units == [idle], "select only local idle worker")
	panel.open()
	var row: Button = panel._producer_rows.get(barracks.get_instance_id())
	if row != null:
		row.pressed.emit()
	_expect(Selection.building == barracks and not panel.visible, "producer row selects existing building")
	panel.open()
	player.remove_building(farm)
	farm.free()
	panel.refresh_now()
	_expect(panel._source_rows.size() == 1, "removed buildings pruned from UI")
	panel._select_building(hostile)
	_expect(Selection.building == barracks, "enemy building cannot be selected from economy panel")
	_expect(enemy.team != player.team and soldier.can_build() == false, "probe includes excluded units")
	_expect(player.gold == initial_gold + 20, "report and selection do not spend gold")
	# Matching foundations and indicator geometry are immutable resources.
	var mine_foundation := mine.get_node("VisualRoot/Foundation") as MeshInstance3D
	var hostile_foundation := hostile.get_node("VisualRoot/Foundation") as MeshInstance3D
	_expect(mine_foundation.mesh == hostile_foundation.mesh, "matching foundation geometry shared")
	_expect(mine._ring.mesh == hostile._ring.mesh and mine._build_ring.mesh == hostile._build_ring.mesh, "matching rings share geometry")
	_expect(mine._hpbar_bg.mesh == hostile._hpbar_bg.mesh and mine._hpbar_fg.mesh != hostile._hpbar_fg.mesh, "background shared and health fill individual")
	var hostile_mat: StandardMaterial3D = hostile_foundation.material_override
	var hostile_color: Color = hostile_mat.albedo_color
	mine._apply_construction_look(true)
	_expect(mine_foundation.material_override != hostile_mat and hostile_mat.albedo_color == hostile_color and hostile_mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "construction appearance isolated per building")
	mine._apply_construction_look(false)
	mine.set_selected(false)
	mine._update_hpbar()
	hostile._update_hpbar()
	var old_width: float = hostile._hpbar_fg.mesh.size.x
	var original_hp: int = mine.hp
	mine.hp = maxi(1, int(mine.max_hp * 0.5))
	mine._update_hpbar()
	_expect(mine._hpbar_fg.mesh.size.x < old_width and hostile._hpbar_fg.mesh.size.x == old_width, "health damage only changes local fill")
	var cached_ratio: float = mine._hpbar_last_ratio
	mine._update_hpbar()
	_expect(mine._hpbar_last_ratio == cached_ratio, "unchanged health keeps cached ratio")
	mine.hp = original_hp
	mine._update_hpbar()
	_expect(not mine._hpbar_fg.visible, "restored full HP hides unselected bar")
	mine.set_selected(true)
	mine._update_hpbar()
	_expect(mine._hpbar_fg.visible and mine._hpbar_bg.visible, "selection updates visibility at same health ratio")
	mine.set_selected(false)
	mine._update_hpbar()
	_expect(not mine._hpbar_fg.visible, "deselection restores hidden bar")
	mine.under_construction = true
	mine._update_hpbar()
	_expect(mine._hpbar_fg.visible, "construction shows bar without HP change")
	mine.under_construction = false
	mine._update_hpbar()
	_expect(not mine._hpbar_fg.visible, "completed construction hides full-health bar")

	Selection.clear()
	for failure: String in failures:
		push_error(failure)
	print("[Crown Economy HUD] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
