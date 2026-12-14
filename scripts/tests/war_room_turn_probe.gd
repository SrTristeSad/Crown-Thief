extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var source_file: FileAccess = FileAccess.open("res://scripts/scenes/war_room.gd", FileAccess.READ)
	_expect(source_file != null, "War Room source opens")
	if source_file != null:
		var source: String = source_file.get_as_text()
		source_file.close()
		_expect(source.contains("EndTurnButton"), "War Room exposes a named end-turn button")
		_expect(source.contains("_advance_turn_state"), "War Room has deterministic turn resolution")
		_expect(source.contains("_income_per_turn"), "War Room computes strategic income")
		_expect(source.contains("_select_region_by_id"), "War Room hotspot callbacks resolve refreshed region state")
		_expect(source.contains("MapCatalogScript.strategic_regions()"), "War Room reads strategic regions from MapCatalog")
		_expect(not source.contains("const REGIONS"), "War Room does not fork the strategic region catalog")
		_expect(not source.contains("stubbed"), "War Room no longer labels turn mechanics as stubbed")
		_expect(not source.contains("place" + "holder"), "War Room no longer ships placeholder turn controls")
		_expect(not source.contains("Turn-based mechanics arrive"), "War Room no longer exposes deferred turn copy")

	var MapCatalogScript: GDScript = load("res://scripts/data/map_catalog.gd")
	var WarRoomScript: GDScript = load("res://scripts/scenes/war_room.gd")
	_expect(MapCatalogScript != null, "MapCatalog script loads")
	_expect(WarRoomScript != null, "War Room script loads")
	if WarRoomScript != null and MapCatalogScript != null:
		var room: Control = WarRoomScript.new()
		root.add_child(room)
		await process_frame
		var catalog_regions: Array[Dictionary] = MapCatalogScript.strategic_regions()
		var room_regions: Array = room.get("_regions")
		_expect(room_regions.size() == catalog_regions.size(), "War Room region state mirrors MapCatalog region count")
		for catalog_region: Dictionary in catalog_regions:
			var region_id: StringName = StringName(String(catalog_region.get("id", "")))
			var expected_map: Dictionary = MapCatalogScript.builtin_map_for_region(region_id)
			var launch_map: Dictionary = room.call("_battle_map_for_region", catalog_region)
			_expect(String(launch_map.get("path", "")) == String(expected_map.get("path", "")),
				"War Room launches the cataloged tactical map for %s" % String(region_id))
		var end_turn: Button = _find_node(room, "EndTurnButton") as Button
		var turn_label: Label = _find_node(room, "WarRoomTurnLabel") as Label
		var treasury_label: Label = _find_node(room, "TreasuryValue") as Label
		_expect(end_turn != null and not end_turn.disabled, "End Turn button is active")
		_expect(turn_label != null, "War Room has a named turn label")
		_expect(treasury_label != null, "War Room has a named treasury label")
		var start_turn: int = int(room.get("_turn"))
		var start_treasury: int = int(room.get("_treasury"))
		var income: int = int(room.call("_income_per_turn"))
		room.call("_on_end_turn")
		await process_frame
		_expect(int(room.get("_turn")) == start_turn + 1, "End Turn increments the strategic turn")
		_expect(int(room.get("_treasury")) == start_treasury + income, "End Turn applies strategic income")
		if turn_label != null:
			_expect(turn_label.text.contains("TURN %d" % int(room.get("_turn"))), "turn label refreshes after end turn")
		if treasury_label != null:
			_expect(treasury_label.text == str(int(room.get("_treasury"))), "treasury label refreshes after end turn")
		root.remove_child(room)
		room.queue_free()

	_finish()


func _find_node(root_node: Node, node_name: String) -> Node:
	if root_node.name == node_name:
		return root_node
	for child: Node in root_node.get_children():
		var found: Node = _find_node(child, node_name)
		if found != null:
			return found
	return null


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] war room turn probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
