extends Node

var _failures: PackedStringArray = []


func _ready() -> void:
	GameState.reset_match()

	# Dardanor units are covered by _expect_dardanor_model_path().
	# Retired Blender assets must not be required for any unit.
	var expectations := {
		&"drudge": [&"ToolHammer"],
		&"pit_reaver": [&"WeaponSpear"],
		&"bone_slinger": [&"WeaponCrossbow"],
		&"tusker_rider": [&"Mount"],
		&"kazran": [&"HeroCape", &"HeroCrest", &"WeaponAxe"],
		&"grovekeeper": [&"ToolHammer"],
		&"thornblade": [&"Shield", &"WeaponBlade"],
		&"briar_caster": [&"WeaponBow"],
		&"stagrider": [&"Mount"],
		&"sila_heartwarden": [&"HeroCape", &"HeroCrest", &"WeaponBlade"],
		&"censurer": [&"ToolHammer"],
		&"husk_bearer": [&"Shield", &"WeaponBlade"],
		&"pyre_lobber": [&"WeaponBow"],
		&"pale_charger": [&"Mount"],
		&"zeb_caretaker": [&"HeroCape", &"HeroCrest", &"WeaponBlade"],
		&"wayfarer": [&"ToolHammer"],
		&"curved_blade": [&"Shield", &"WeaponBlade"],
		&"horse_archer": [&"Mount", &"WeaponBow"],
		&"dune_lancer": [&"Mount"],
		&"aman_vizier": [&"HeroCape", &"HeroCrest", &"WeaponBlade"],
		&"hearthward": [&"ToolHammer"],
		&"berserkskin": [&"WeaponSpear"],
		&"axe_caster": [&"WeaponBow"],
		&"wolfback": [&"Mount"],
		&"vrenn_jarl": [&"HeroCape", &"HeroCrest", &"WeaponBlade"],
		&"cog_tinker": [&"ToolHammer"],
		&"hammerwright": [&"WeaponSpear"],
		&"crank_bowyer": [&"WeaponCrossbow"],
		&"steam_walker": [&"Mount"],
		&"ilta_foundress": [&"HeroCape", &"HeroCrest", &"WeaponBlade"],
		&"pup_handler": [&"ToolHammer"],
		&"tooth_and_claw": [&"WeaponSpear"],
		&"stone_thrower": [&"WeaponBow"],
		&"ridgeback": [&"Mount"],
		&"vona_packmother": [&"HeroCape", &"HeroCrest", &"WeaponBlade"],
	}

	for unit_id: StringName in expectations.keys():
		await _expect_unit_model(unit_id, expectations[unit_id])

	await _expect_dardanor_model_path()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return

	print("[PASS] unit visual model probe")
	get_tree().quit(0)


func _expect_dardanor_model_path() -> void:
	# Selected art is optional until the full asset pack is integrated.
	# Every roster entry must still have visible geometry and team color.
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 0)
	var dardanor_units: Array[StringName] = [
		&"mason", &"footguard", &"longbow_marshal", &"lance_knight",
		&"sunward_templar", &"captain_lieutenant", &"lance_orin",
		&"marshal_theoda", &"commander_bevan",
	]
	for unit_id: StringName in dardanor_units:
		var unit := Unit.new()
		unit.setup(unit_id, GameState.TEAM_KINGDOM)
		add_child(unit)
		await get_tree().process_frame
		var visual_root: Node = _find_descendant(unit, "VisualRoot")
		var model: Node = _find_descendant(unit, "FactionModel") if visual_root != null else null
		_expect(visual_root != null and _mesh_count(visual_root) >= 4, "%s has visible geometry" % String(unit_id))
		_expect(_find_descendant(unit, "TeamOverlay") != null,
			"%s keeps its team overlay" % String(unit_id))
		if model != null:
			_expect(unit.get("_crown_unit_model") == model, "%s uses selected Crown art" % String(unit_id))
			var anim_names: Dictionary = unit.get("_anim_names")
			for logical: String in ["idle", "walk"]:
				_expect(anim_names.has(logical), "%s resolves the %s animation" % [String(unit_id), logical])
		else:
			_expect(_find_descendant(unit, "Body") != null and _find_descendant(unit, "Head") != null, "%s has procedural placeholder" % String(unit_id))
		remove_child(unit)
		unit.free()
	GameState.reset_match()


func _expect_unit_model(unit_id: StringName, required_parts: Array) -> void:
	var unit := Unit.new()
	unit.setup(unit_id, GameState.TEAM_KINGDOM)
	add_child(unit)
	await get_tree().process_frame

	var visual_root: Node = _find_descendant(unit, "VisualRoot")
	_expect(visual_root != null, "%s has a named VisualRoot" % String(unit_id))
	if visual_root != null and _find_descendant(visual_root, "FactionModel") != null:
		_expect(unit.get("_crown_unit_model") != null, "%s uses selected Crown art" % String(unit_id))
		_expect(_find_descendant(unit, "TeamOverlay") != null, "%s keeps its team overlay" % String(unit_id))
	elif visual_root != null:
		_expect(_mesh_count(visual_root) >= 4, "%s is built from multiple visible mesh parts" % String(unit_id))
		_expect(_find_descendant(visual_root, "Body") != null, "%s has a Body mesh" % String(unit_id))
		_expect(_find_descendant(visual_root, "Head") != null, "%s has a Head mesh" % String(unit_id))
		_expect(_find_descendant(visual_root, "TeamBand") != null, "%s has a readable team/accent band" % String(unit_id))
		_expect(_find_descendant(visual_root, "TeamOverlay") != null, "%s has a team-color mirror-match overlay" % String(unit_id))
		for part in required_parts:
			_expect(_find_descendant(visual_root, String(part)) != null, "%s has %s" % [String(unit_id), String(part)])

	remove_child(unit)
	unit.free()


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
