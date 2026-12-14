extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var source_file: FileAccess = FileAccess.open("res://scripts/ui/hud.gd", FileAccess.READ)
	_expect(source_file != null, "HUD source opens")
	if source_file != null:
		var source: String = source_file.get_as_text()
		source_file.close()
		_expect(not source.contains("coming " + "soon"), "HUD does not expose coming-soon placeholder copy")
		_expect(not source.contains("placeholder " + "lines"), "HUD alert ticker comments describe live alerts")

	var HUDScript: GDScript = load("res://scripts/ui/hud.gd")
	var hud: CanvasLayer = HUDScript.new()
	root.add_child(hud)
	await process_frame

	var top_bar: Control = _find_node(hud, "TopBar") as Control
	var objective_banner: Panel = _find_node(hud, "ObjectiveBanner") as Panel
	var resource_band: Panel = _find_node(hud, "ResourceBand") as Panel
	var build_panel: Panel = _find_node(hud, "BuildPanel") as Panel
	var selection_panel: Panel = _find_node(hud, "SelectionPanel") as Panel
	var minimap_panel: Panel = _find_node(hud, "MinimapPanel") as Panel
	var command_grid: GridContainer = _find_node(hud, "BuildCommandGrid") as GridContainer

	_expect(top_bar != null, "TopBar helper exists")
	_expect(objective_banner != null, "ObjectiveBanner panel exists")
	_expect(resource_band != null, "ResourceBand panel exists")
	_expect(build_panel != null, "BuildPanel exists")
	_expect(selection_panel != null, "SelectionPanel exists")
	_expect(minimap_panel != null, "MinimapPanel exists")
	_expect(command_grid != null, "BuildCommandGrid exists")

	if top_bar != null:
		_expect(top_bar.anchor_right == 1.0 and top_bar.anchor_bottom == 1.0, "TopBar helper covers the HUD canvas")
	if objective_banner != null:
		_expect(_has_panel_style(objective_banner), "ObjectiveBanner uses an explicit HUD frame style")
		_expect(
			objective_banner.anchor_left == 0.5 and objective_banner.anchor_right == 0.5,
			"ObjectiveBanner is a compact centered objective slab"
		)
	if resource_band != null:
		_expect(_has_panel_style(resource_band), "ResourceBand uses an explicit HUD frame style")
		_expect(
			resource_band.anchor_left == 1.0 and resource_band.anchor_right == 1.0,
			"ResourceBand is docked top-right"
		)
	if build_panel != null:
		_expect(_has_panel_style(build_panel), "BuildPanel uses an explicit HUD frame style")
		_expect(build_panel.visible == false, "BuildPanel is hidden until a valid build context is selected")
		_expect(build_panel.anchor_left == 1.0 and build_panel.anchor_right == 1.0, "BuildPanel is docked as a bottom-right command deck")
	if selection_panel != null:
		_expect(_has_panel_style(selection_panel), "SelectionPanel uses an explicit HUD frame style")
		_expect(selection_panel.offset_left >= 220.0, "SelectionPanel leaves room for the minimap")
		_expect(selection_panel.offset_right <= -280.0, "SelectionPanel leaves room for the command deck")
	if minimap_panel != null:
		_expect(_has_panel_style(minimap_panel), "MinimapPanel uses an explicit HUD frame style")
		_expect(minimap_panel.anchor_left == 0.0 and minimap_panel.anchor_right == 0.0, "MinimapPanel is docked bottom-left")
	if command_grid != null:
		_expect(command_grid.columns == 2, "BuildCommandGrid uses a compact two-column layout")

	root.remove_child(hud)
	hud.queue_free()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return

	print("[PASS] HUD clean style probe")
	quit(0)


func _find_node(from_node: Node, node_name: String) -> Node:
	if from_node.name == node_name:
		return from_node
	for child: Node in from_node.get_children():
		var found: Node = _find_node(child, node_name)
		if found != null:
			return found
	return null


func _has_panel_style(panel: Panel) -> bool:
	return panel.has_theme_stylebox_override("panel")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
