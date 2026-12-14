extends Node

var _failures: PackedStringArray = []


func _ready() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 5000)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 5000)
	Selection.clear()

	var hud_script: GDScript = load("res://scripts/ui/hud.gd")
	var hud: CanvasLayer = hud_script.new()
	add_child(hud)

	var builder := Unit.new()
	builder.setup(&"mason", GameState.TEAM_KINGDOM)
	add_child(builder)
	await get_tree().process_frame

	Selection.select_units([builder])
	await get_tree().process_frame
	var baseline_descendants: int = _descendant_count(hud)
	var baseline_build_controls: int = _build_panel_descendant_count(hud)

	for _i in range(40):
		hud._refresh_selection()
		await get_tree().process_frame

	var final_descendants: int = _descendant_count(hud)
	var final_build_controls: int = _build_panel_descendant_count(hud)
	_expect(final_descendants == baseline_descendants, "HUD selection refresh keeps descendant count stable")
	_expect(final_build_controls == baseline_build_controls, "HUD build panel cache avoids control churn")

	Selection.clear()
	remove_child(builder)
	builder.free()
	remove_child(hud)
	hud.free()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] hud memory churn probe")
	get_tree().quit(0)


func _build_panel_descendant_count(hud: CanvasLayer) -> int:
	var panel := hud.get_node_or_null("BuildPanel")
	if panel == null:
		return 0
	return _descendant_count(panel)


func _descendant_count(node: Node) -> int:
	var count := 1
	for child: Node in node.get_children():
		count += _descendant_count(child)
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
