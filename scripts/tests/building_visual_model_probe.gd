extends Node

var _failures: PackedStringArray = []


func _ready() -> void:
	GameState.reset_match()

	var expectations := {
		&"keep": [&"MainTower", &"Gate", &"Banner", &"Battlement"],
		&"farm": [&"Farmhouse", &"FieldA", &"FieldB", &"Silo"],
		&"mine": [&"MineShaft", &"OrePile", &"Crane"],
		&"barracks": [&"TrainingYard", &"WeaponRack", &"Banner"],
		&"archery": [&"RangeWall", &"Target", &"BowRack"],
		&"stable": [&"StableHall", &"Stall", &"HayBale"],
	}

	for building_id: StringName in expectations.keys():
		await _expect_building_model(building_id, expectations[building_id])

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return

	print("[PASS] building visual model probe")
	get_tree().quit(0)


func _expect_building_model(building_id: StringName, required_parts: Array) -> void:
	var building := Building.new()
	building.setup(building_id, GameState.TEAM_KINGDOM, true)
	add_child(building)
	await get_tree().process_frame

	var visual_root: Node = _find_descendant(building, "VisualRoot")
	_expect(visual_root != null, "%s has a named VisualRoot" % String(building_id))
	if visual_root != null:
		_expect(_mesh_count(visual_root) >= 5, "%s is built from multiple mesh parts" % String(building_id))
		_expect(_find_descendant(visual_root, "Foundation") != null, "%s has a Foundation mesh" % String(building_id))
		_expect(_find_descendant(visual_root, "TeamTrim") != null, "%s has team-color trim" % String(building_id))
		_expect(_find_descendant(visual_root, "TeamOverlay") != null, "%s has a team-color mirror-match overlay" % String(building_id))
		for part in required_parts:
			_expect(_find_descendant(visual_root, String(part)) != null, "%s has %s" % [String(building_id), String(part)])

	remove_child(building)
	building.free()


func _find_descendant(node: Node, node_name: String) -> Node:
	if node.name == node_name:
		return node
	for child: Node in node.get_children():
		var found: Node = _find_descendant(child, node_name)
		if found != null:
			return found
	return null


func _mesh_count(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child: Node in node.get_children():
		count += _mesh_count(child)
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
