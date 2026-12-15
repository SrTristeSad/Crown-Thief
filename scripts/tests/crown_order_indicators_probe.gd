extends Node3D
const Report = preload("res://scripts/ui/crown_order_report.gd")
const Overlay = preload("res://scripts/ui/crown_order_overlay.gd")
const Army = preload("res://scripts/ui/hud_military_overlay.gd")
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


func _building(id: StringName, team: int, pos: Vector3) -> Building:
	var building := Building.new()
	building.setup(id, team, true)
	add_child(building)
	building.global_position = pos
	building.set_physics_process(false)
	return building


func _test_fog_coverage() -> void:
	var positions := PackedVector3Array()
	var ranges := PackedFloat32Array()
	for i: int in range(100):
		positions.append(Vector3(-180 + (i % 10) * 36, float(i % 3) * 2.0, -180 + floori(float(i) / 10.0) * 36))
		ranges.append(14.0 + float(i % 5) * 4.0)
	# Wide markers use a bounded fallback instead of huge cell coverage.
	positions.append(Vector3(230, 0, 0))
	ranges.append(90.0)
	var coverage: Dictionary = FogController._build_coverage(positions, ranges)
	_expect(not coverage.is_empty(), "large army uses vision coverage index")
	for x: int in range(-200, 201, 11):
		for z: int in range(-200, 201, 13):
			var point := Vector3(x, float((x + z) % 7), z)
			_expect(FogController._within_vision(point, positions, ranges, coverage) == FogController._within_vision(point, positions, ranges, {}), "indexed vision matches original scan")
	for point: Vector3 in [positions[0] + Vector3(ranges[0], 0, 0), positions[0] + Vector3(0, ranges[0] + 1, 0), Vector3(310, 0, 0)]:
		_expect(FogController._within_vision(point, positions, ranges, coverage) == FogController._within_vision(point, positions, ranges, {}), "inclusive boundary, height and large marker fallback")
	positions[0] = Vector3(-350, 0, -350)
	coverage = FogController._build_coverage(positions, ranges)
	_expect(FogController._within_vision(positions[0], positions, ranges, coverage), "next tick sees moved vision source")
	_expect(not FogController._within_vision(Vector3(-900, 0, -900), positions, ranges, coverage), "uncovered area remains hidden")


func _ready() -> void:
	_test_fog_coverage()
	GameState.reset_match()
	GameState.human_team = 1
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 2000)
	GameState.register_player(2, GameState.AI, &"mirgath", 2000)
	GameState.start_match()
	NavSystem.build_grid(50, 40)
	Selection.clear()
	Selection.show_order_indicators = true
	var keep: Building = _building(&"keep", 1, Vector3(-25, 0, 0))
	var mine: Building = _building(&"mine", 1, Vector3(-15, 0, 8))
	var enemy_keep: Building = _building(&"keep", 2, Vector3(25, 0, 0))
	var soldier: Unit = _unit(&"footguard", 1, Vector3(-15, 0, 0))
	var worker: Unit = _unit(&"mason", 1, Vector3(-17, 0, 6))
	var enemy: Unit = _unit(&"pit_reaver", 2, Vector3(8, 0, 0))
	var view := Overlay.new()
	add_child(view)
	view.set_process(false)
	soldier.move_to(Vector3(5, 0, -8))
	_expect(soldier.get_node_or_null("PathDebug") == null, "legacy per-unit debug mesh removed")
	_expect(view._last_orders.is_empty(), "unselected unit has no displayed order")
	Selection.select_units([soldier])
	_expect(view._last_orders.size() == 1 and view._mesh.get_surface_count() == 1, "selected move renders batched mesh")
	var order: Dictionary = Report.unit_order(soldier, 1)
	_expect(order.get("kind") == &"move" and order.get("destination") == soldier.move_target, "actual movement destination")
	_expect(not order.get("path", []).is_empty(), "remaining path available")
	var saved_path: Array[Vector3] = soldier._custom_path.duplicate()
	var saved_index: int = soldier._custom_path_index
	var prior_rebuilds: int = view._mesh_rebuilds
	for i: int in range(10):
		view.refresh_now()
	_expect(view._mesh_rebuilds == prior_rebuilds, "unchanged order report reuses existing geometry")
	soldier.global_position += Vector3(0.4, 0, 0)
	view.refresh_now()
	_expect(view._mesh_rebuilds == prior_rebuilds + 1, "movement updates selected-order geometry")
	soldier.global_position -= Vector3(0.4, 0, 0)
	view.refresh_now()
	_expect(soldier._custom_path == saved_path and soldier._custom_path_index == saved_index, "visualization is read-only")
	var rebuilds: int = view._mesh_rebuilds
	for i: int in range(10):
		view.refresh_now()
	_expect(view._mesh_rebuilds == rebuilds, "unchanged orders reuse mesh")
	soldier.global_position += Vector3(0.25, 0, 0)
	view.refresh_now()
	_expect(view._mesh_rebuilds == rebuilds + 1, "changed origin refreshes mesh")
	soldier.attack_move_to(Vector3(6, 0, -6))
	view.refresh_now()
	_expect(view._last_orders[0]["kind"] == &"attack_move", "attack move distinct")
	soldier.attack_target(enemy)
	view.refresh_now()
	_expect(view._last_orders[0]["kind"] == &"attack_target" and view._last_orders[0]["destination"] == enemy.global_position, "visible attack target")
	enemy.set_fog_visible(false)
	view.refresh_now()
	_expect(view._last_orders.is_empty() and view._mesh.get_surface_count() == 0, "hidden enemy not exposed")
	enemy.set_fog_visible(true)
	worker.start_harvest(mine)
	Selection.select_units([worker])
	_expect(Report.unit_order(worker, 1).get("kind") == &"harvest", "gathering marker")
	worker._harvest_returning = true
	_expect(Report.unit_order(worker, 1).get("destination") == keep.global_position, "return trip indicates deposit")
	worker.start_repair(keep)
	_expect(Report.unit_order(worker, 1).get("kind") == &"repair", "repair marker")
	worker.start_build(&"farm", Vector3(-12, 0, -10))
	_expect(Report.unit_order(worker, 1).get("kind") == &"build_structure", "construction marker")
	worker.stop()
	view.refresh_now()
	_expect(view._last_orders.is_empty(), "stop removes old order")
	var rally: Dictionary = CommandBus.submit_local_command(&"rally", 1, [], keep, Vector3(-8, 0, -8))
	_expect(bool(rally.get("ok", false)) and keep.has_rally, "friendly keep accepts rally")
	Selection.select_building(keep)
	_expect(view._last_orders.size() == 1 and view._last_orders[0]["kind"] == &"rally", "selected keep rally visible")
	var denied: Dictionary = CommandBus.submit_local_command(&"rally", 1, [], enemy_keep, Vector3.ZERO)
	_expect(not bool(denied.get("ok", false)) and not enemy_keep.has_rally, "enemy rally rejected")
	Selection.select_building(enemy_keep)
	_expect(view._last_orders.is_empty(), "enemy rally never displayed")
	soldier.move_to(Vector3(5, 0, -5))
	Selection.select_units([soldier, enemy, soldier])
	_expect(view._last_orders.size() == 1, "enemy and duplicate excluded")
	var many: Array = []
	for i: int in range(35):
		var member: Unit = _unit(&"footguard", 1, Vector3(-10, 0, float(i - 17)))
		member.move_target = Vector3(10, 0, float(i - 17))
		member.state = Unit.STATE_MOVE
		many.append(member)
	_expect(Report.selected_orders(many, null, 1).size() == Report.MAX_ACTORS, "large selection bounded")
	Selection.show_order_indicators = false
	_expect(view._mesh.get_surface_count() == 0, "toggle hides immediately")
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var army := Army.new()
	canvas.add_child(army)
	army._set_indicators(true)
	_expect(Selection.show_order_indicators and view._mesh.get_surface_count() == 1, "army setting restores indicators")
	var command: Dictionary = CommandBus.make_command(&"move", 1, [], "", Vector3(3, 0, 4))
	_expect(Report.accepted_feedback(command, {"ok": true, "applied": 1}, 1).get("point") == Vector3(3, 0, 4), "accepted feedback location")
	_expect(Report.accepted_feedback(command, {"ok": false, "applied": 0}, 1).is_empty(), "rejected command no feedback")
	_expect(Report.accepted_feedback(command, {"ok": true, "applied": 1}, 2).is_empty(), "opposing team no feedback")
	Selection.clear()
	_expect(view._last_orders.is_empty() and view._mesh.get_surface_count() == 0, "deselection clears mesh immediately")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Order Indicators] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
