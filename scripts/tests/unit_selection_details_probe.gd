extends Node

var _failures: PackedStringArray = []


func _ready() -> void:
	GameState.reset_match()
	Selection.clear()

	var HUDScript: GDScript = load("res://scripts/ui/hud.gd")
	var hud: CanvasLayer = HUDScript.new()
	add_child(hud)
	await get_tree().process_frame

	await _expect_regular_unit_details(hud)
	await _expect_multi_unit_health()
	await _expect_hero_status_details(hud)

	Selection.clear()
	remove_child(hud)
	hud.free()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return

	print("[PASS] unit selection details probe")
	get_tree().quit(0)


func _expect_regular_unit_details(hud: CanvasLayer) -> void:
	var unit := Unit.new()
	unit.setup(&"footguard", GameState.TEAM_KINGDOM)
	add_child(unit)
	await get_tree().process_frame
	unit.hp = 37
	unit.move_to(Vector3(10, 0, 0))
	Selection.select_units([unit])
	await get_tree().process_frame

	var text: String = _hud_text(hud)
	_expect("FOOTGUARD" in text, "Single regular unit selection shows unit name")
	_expect("HP 37/%d" % int(unit.max_hp) in text, "Single regular unit selection shows current HP")
	_expect("STATUS MOVING" in text, "Single regular unit selection shows current status")
	_expect("LEVEL 1" in text, "Single regular unit selection shows level")

	Selection.clear()
	remove_child(unit)
	unit.free()


func _expect_hero_status_details(hud: CanvasLayer) -> void:
	var hero := Unit.new()
	hero.setup(&"captain_lieutenant", GameState.TEAM_KINGDOM)
	add_child(hero)
	await get_tree().process_frame
	hero.hp = 321
	hero.state = Unit.STATE_ATTACK
	Selection.select_units([hero])
	await get_tree().process_frame

	var text: String = _hud_text(hud)
	_expect("CAPTAIN-LIEUTENANT" in text, "Hero selection shows hero name")
	_expect("HP 321/%d" % int(hero.max_hp) in text, "Hero selection shows current HP")
	_expect("STATUS ATTACKING" in text, "Hero selection shows current status")
	_expect("LEVEL 1" in text, "Hero selection shows level")

	Selection.clear()
	remove_child(hero)
	hero.free()


func _expect_multi_unit_health() -> void:
	var panel = preload("res://scripts/ui/hud_selection_panel.gd").new()
	add_child(panel)
	panel.set_process(false)
	var troops: Array = []
	for i: int in range(12):
		var unit := Unit.new()
		unit.setup(&"footguard", GameState.human_team)
		add_child(unit)
		unit.set_physics_process(false)
		troops.append(unit)
	Selection.select_units(troops)
	await get_tree().process_frame
	var bar: ProgressBar = panel._multi_health_bar
	_expect(is_instance_valid(bar), "multi selection creates health bar")
	if is_instance_valid(bar):
		var children: Array = panel._box.get_children()
		var previous: float = bar.value
		troops[0].hp -= 10
		panel._refresh_multi_health()
		_expect(bar.value == previous - 10, "multi selection reflects damage")
		_expect(panel._multi_health_bar == bar and panel._box.get_children() == children, "health refresh preserves existing controls")
		troops[0].hp += 10
		panel._refresh_multi_health()
		_expect(bar.value == previous, "multi selection reflects healing")
	Selection.clear()
	panel.free()
	for troop in troops:
		troop.free()
	await get_tree().process_frame


func _hud_text(node: Node) -> String:
	var out := PackedStringArray()
	_collect_label_text(node, out)
	return "\n".join(out)


func _collect_label_text(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_label_text(child, out)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
