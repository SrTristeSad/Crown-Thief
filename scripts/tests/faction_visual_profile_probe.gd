extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _asset_catalog: GDScript
var _faction_catalog: GDScript


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_asset_catalog = load("res://scripts/data/faction_asset_catalog.gd")
	_faction_catalog = load("res://scripts/data/faction_catalog.gd")
	_expect(_asset_catalog != null, "FactionAssetCatalog loads")
	_expect(_faction_catalog != null, "FactionCatalog loads")
	if _asset_catalog == null or _faction_catalog == null:
		_finish()
		return

	await _expect_unit_visual_profiles()
	await _expect_upgraded_producer_profiles()
	_finish()


func _expect_unit_visual_profiles() -> void:
	for fid: StringName in _faction_catalog.faction_ids():
		GameState.reset_match()
		GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, fid, 500)
		var profile: Dictionary = _asset_catalog.asset_for_faction(fid)
		var unit_id: StringName = _faction_catalog.unit_for_archetype(fid, &"melee")
		var unit := Unit.new()
		unit.setup(unit_id, GameState.TEAM_KINGDOM)
		get_tree().root.add_child(unit)
		await get_tree().process_frame

		# Factions with rigged unit models carry their silhouette in the
		# model itself; capsule-rig factions still need the named marker.
		var marker: Node = _find_descendant(unit, "FactionSilhouette")
		var model: Node = _find_descendant(unit, "FactionModel")
		_expect(marker != null or model != null,
			"%s unit has faction silhouette marker or faction model" % String(fid))
		if marker != null:
			var marker_part: Node = _find_descendant(marker, String(profile.silhouette_marker))
			_expect(marker_part != null, "%s unit uses catalog silhouette marker %s" % [String(fid), String(profile.silhouette_marker)])

		get_tree().root.remove_child(unit)
		unit.free()


func _expect_upgraded_producer_profiles() -> void:
	for fid: StringName in _faction_catalog.faction_ids():
		GameState.reset_match()
		GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, fid, 500)
		var profile: Dictionary = _asset_catalog.asset_for_faction(fid)
		var producer_spec: Dictionary = _faction_catalog.signature_producer(fid)
		var producer_id: StringName = producer_spec.get("upgrade", &"")
		var building := Building.new()
		building.setup(producer_id, GameState.TEAM_KINGDOM, true)
		get_tree().root.add_child(building)
		await get_tree().process_frame

		var marker: Node = _find_descendant(building, "FactionProducerMarker")
		_expect(marker != null, "%s upgraded producer has faction producer marker" % String(fid))
		if marker != null:
			var marker_part: Node = _find_descendant(marker, String(profile.producer_marker))
			_expect(marker_part != null, "%s producer uses catalog marker %s" % [String(fid), String(profile.producer_marker)])

		get_tree().root.remove_child(building)
		building.free()


func _find_descendant(node: Node, node_name: String) -> Node:
	if node.name == node_name:
		return node
	for child: Node in node.get_children():
		var found: Node = _find_descendant(child, node_name)
		if found != null:
			return found
	return null


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] faction visual profile probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
