extends Node3D
const Report = preload("res://scripts/ui/crown_military_report.gd")
const Overlay = preload("res://scripts/ui/hud_military_overlay.gd")
const TopBar = preload("res://scripts/ui/hud_top_bar.gd")
const Formation = preload("res://scripts/input/crown_player_formation.gd")
const InputController = preload("res://scripts/input/command_controller.gd")
const Catalog = preload("res://scripts/data/faction_catalog.gd")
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
	GameState.reset_match()
	GameState.human_team = 1
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 2000)
	GameState.register_player(2, GameState.AI, &"mirgath", 2000)
	GameState.start_match()
	Selection.clear()
	Selection.groups.clear()
	Selection.command_formation = &"classic"
	NavSystem.build_grid(50, 40)
	var infantry: Unit = _unit(&"footguard", 1, Vector3(-18, 0, -4))
	var infantry_two: Unit = _unit(&"footguard", 1, Vector3(-18, 0, -2))
	var archer: Unit = _unit(&"longbow_marshal", 1, Vector3(-20, 0, 1))
	var rider: Unit = _unit(&"lance_knight", 1, Vector3(-18, 0, 4))
	var catapult: Unit = _unit(Catalog.siege_unit_id(&"dardanor", &"catapult"), 1, Vector3(-21, 0, 4))
	var worker: Unit = _unit(&"mason", 1, Vector3(-22, 0, 6))
	var foe: Unit = _unit(&"pit_reaver", 2, Vector3(30, 0, 0))
	var player := GameState.get_player(1) as Player
	_expect(Report.roster(player, &"all").size() == 5, "local combat units only")
	_expect(Report.roster(player, &"melee") == [infantry, infantry_two], "infantry category")
	_expect(Report.roster(player, &"siege") == [catapult], "siege category")
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := Overlay.new()
	canvas.add_child(panel)
	var top := TopBar.new()
	canvas.add_child(top)
	top.military_requested.connect(panel.open)
	var open_button := top.find_child("MilitaryButton", true, false) as Button
	_expect(open_button != null, "ARMY button exists")
	if open_button != null:
		open_button.pressed.emit()
	_expect(panel.visible, "top button opens military panel")
	panel._category_buttons[&"melee"].pressed.emit()
	_expect(Selection.units == [infantry, infantry_two] and not panel.visible, "category selects friendly infantry")
	panel.open()
	panel._assign_buttons[3].pressed.emit()
	_expect(Selection.live_group_units(3) == [infantry, infantry_two], "existing group system stores current selection")
	Selection.clear()
	panel.refresh_now()
	panel._recall_buttons[3].pressed.emit()
	_expect(Selection.units == [infantry, infantry_two] and not panel.visible, "recall through UI")
	panel.open()
	panel._formation_buttons[&"mixed"].pressed.emit()
	_expect(Selection.command_formation == &"mixed", "mode selected locally")
	var controller := InputController.new()
	_expect(controller._formation_command_data().get("formation") == "mixed", "input passes mode into command data")
	var units: Array[Unit] = [infantry, infantry_two, archer, rider, catapult, worker]
	var layout: Array[Dictionary] = Formation.offsets(units, &"mixed")
	var front: float = 0.0
	var rear: float = 0.0
	var ranged: float = 0.0
	for entry: Dictionary in layout:
		if entry["unit"] == infantry:
			front = entry["offset"].y
		elif entry["unit"] == archer:
			ranged = entry["offset"].y
		elif entry["unit"] == catapult:
			rear = entry["offset"].y
	_expect(layout.size() == units.size() and front > ranged and ranged > rear, "mixed order protects ranged and artillery")
	var line: Array[Dictionary] = Formation.offsets(units, &"line")
	_expect(line.size() == units.size() and is_equal_approx(line[0]["offset"].y, line[-1]["offset"].y), "line destination slots")
	var column: Array[Dictionary] = Formation.offsets(units, &"column")
	_expect(column[0]["offset"].y > column[-1]["offset"].y, "column has successive ranks")
	var destination := Vector3(8, 0, 0)
	var actors: Array[Node] = [infantry, infantry_two, archer, rider, catapult, worker]
	var expected: Array[Dictionary] = Formation.plan(actors, destination, &"mixed")
	_expect(expected.size() == actors.size(), "valid destinations for all units")
	var result: Dictionary = CommandBus.submit_local_command(&"attack_move", 1, actors + [foe], null, destination, {"formation": "mixed"})
	_expect(bool(result.get("ok", false)) and int(result.get("applied", 0)) == actors.size(), "serialized formation order applies only to local actors")
	for entry: Dictionary in expected:
		var unit: Unit = entry["unit"]
		_expect(unit.move_target == entry["point"], "actual movement uses planned destination")
	_expect(foe.state == Unit.STATE_IDLE, "enemy actor rejected")
	Selection.command_formation = &"classic"
	_expect(controller._formation_command_data().is_empty(), "classic commands remain unchanged")
	controller.free()
	player.remove_unit(infantry_two)
	infantry_two.free()
	panel.refresh_now()
	_expect(Selection.live_group_units(3) == [infantry], "group excludes destroyed units")
	Selection.clear()
	Selection.groups.clear()
	# Terrain projection is independent of live marker/camera updates.
	var minimap = preload("res://scripts/ui/minimap.gd").new()
	canvas.add_child(minimap)
	minimap.set_process(false)
	minimap.size = Vector2(200, 160)
	minimap.setup_bounds(Vector2(-50, -40), Vector2(50, 40))
	_expect(is_instance_valid(minimap._background) and minimap._background.show_behind_parent, "terrain canvas behind live markers")
	var baseline: int = minimap._tree_points.size()
	var tree := Node3D.new()
	add_child(tree)
	tree.position = Vector3(10, 0, 5)
	tree.add_to_group(&"trees")
	_expect(minimap._refresh_tree_cache(), "new tree invalidates static projection")
	_expect(minimap._tree_points.size() == baseline + 1 and _contains_approx(minimap._tree_points, Vector2(120, 90)), "tree projected into map bounds")
	_expect(not minimap._refresh_tree_cache(), "unchanged terrain needs no redraw")
	tree.position.x += 10.0
	_expect(minimap._refresh_tree_cache() and _contains_approx(minimap._tree_points, Vector2(140, 90)), "tree relocation updates projection")
	tree.free()
	_expect(minimap._refresh_tree_cache() and minimap._tree_points.size() == baseline, "removed tree invalidates static projection")
	minimap.free()
	for failure: String in failures:
		push_error(failure)
	print("[Crown Military HUD] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _contains_approx(points: PackedVector2Array, expected: Vector2) -> bool:
	for point: Vector2 in points:
		if point.is_equal_approx(expected):
			return true
	return false
