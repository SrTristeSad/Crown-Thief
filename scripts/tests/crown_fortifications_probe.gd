extends Node3D
const Art = preload("res://scripts/data/crown_art.gd")
const Fort = preload("res://scripts/maps/crown_fortifications.gd")
var failures: Array[String] = []


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


func _available(parts: Array[String]) -> bool:
	for part: String in parts:
		if not ResourceLoader.exists(Art.ROOT + Fort.ROOT + part + ".glb", "PackedScene"):
			return false
	return true


func _check_bounds(model: Node3D, fp: Vector2, limit: float) -> void:
	var bounds: AABB = Art.mesh_bounds(model)
	_expect(bounds.position.y >= 0.109, "fort sits on original foundation")
	_expect(bounds.end.y <= limit + 0.112, "fort retains bounded height")
	_expect(bounds.position.x >= -fp.x * 0.5 and bounds.end.x <= fp.x * 0.5, "fort inside X footprint")
	_expect(bounds.position.z >= -fp.y * 0.5 and bounds.end.z <= fp.y * 0.5, "fort inside Z footprint")
	_expect(Art._is_pure_visual(model), "no extra navigation or physics nodes")


func _ready() -> void:
	_expect(Fort.build(&"unknown", &"keep", Vector2(6, 6)) == null, "unknown faction rejected")
	_expect(Fort.build_producer(&"unknown", &"farm", Vector2(3, 3)) == null, "unknown producer faction rejected")
	_expect(Fort.build_producer(&"dardanor", &"unknown", Vector2(3, 3)) == null, "unknown producer role rejected")
	_expect(Fort.build(&"dardanor", &"farm", Vector2(3, 3)) == null, "other building role retains its own art")
	_expect(Fort.build(&"dardanor", &"tower", Vector2.ZERO) == null, "invalid footprint rejected")
	_expect(Fort.siege_path(&"unknown").is_empty(), "unknown siege type rejected")
	for kind: StringName in Fort.SIEGE_MODELS:
		for demolished: bool in [false, true]:
			var path: String = Fort.siege_path(kind, demolished)
			var model: Node3D = Fort.siege_model(kind, demolished)
			var present: bool = ResourceLoader.exists(Art.ROOT + path, "PackedScene")
			_expect((model != null) == present, "%s siege asset load" % path)
			if model != null:
				_expect(Art._is_pure_visual(model), "siege model visual only")
				_expect(absf(Art.mesh_bounds(model).position.y) < 0.001, "siege model grounded")
				model.free()
	var keep: Node3D = Fort.build(&"dardanor", &"keep", Vector2(6, 6))
	_expect((keep != null) == _available(Fort.KEEP_PARTS), "modular keep availability")
	if keep != null:
		_check_bounds(keep, Vector2(6, 6), 6.4)
		_expect(keep.has_node("CentralKeep") and keep.has_node("Gatehouse") and keep.has_node("ClosedGate"), "complete keep entrance")
		_expect(keep.has_node("Corner_-2_-2") and keep.has_node("Corner_2_2"), "corner towers")
		keep.free()
	var tower: Node3D = Fort.build(&"dardanor", &"tower", Vector2(3, 3))
	_expect((tower != null) == _available(Fort.TOWER_PARTS), "modular tower availability")
	if tower != null:
		_check_bounds(tower, Vector2(3, 3), 6.8)
		add_child(tower)
		var pivot := tower.get_node_or_null("BallistaPivot") as Node3D
		_expect(pivot != null, "ballista pivot")
		if pivot != null:
			_expect(pivot.has_node("Muzzle"), "bolt launch marker")
			var target: Vector3 = tower.to_global(Vector3(0, 0, 8))
			_expect(Fort.aim_ballista(pivot, target), "ballista aims")
			var forward: Vector3 = pivot.global_basis.x.normalized()
			var direction: Vector3 = target - pivot.global_position
			direction.y = 0.0
			_expect(forward.dot(direction.normalized()) > 0.99, "ballista +X points at target")
			_check_bounds(tower, Vector2(3, 3), 6.8)
		tower.free()
	# The selected Castle and Survival kits cover all eight factions.
	for faction: StringName in Fort.FACTIONS:
		var faction_keep: Node3D = Fort.build(faction, &"keep", Vector2(6, 6))
		var faction_tower: Node3D = Fort.build(faction, &"tower", Vector2(3, 3))
		_expect(faction_keep != null and faction_tower != null, "%s uses selected modular fortifications" % faction)
		if faction_keep != null:
			_check_bounds(faction_keep, Vector2(6, 6), 6.4)
			_expect(faction_keep.get_meta("crown_faction") == faction, "%s identity retained" % faction)
			faction_keep.free()
		if faction_tower != null:
			_check_bounds(faction_tower, Vector2(3, 3), 6.8)
			faction_tower.free()
		for role: StringName in Fort.PRODUCER_ROLES:
			var production: Node3D = Fort.build_producer(faction, role, Vector2(4, 3))
			_expect(production != null, "%s/%s uses committed modular assets" % [faction, role])
			if production != null:
				_check_bounds(production, Vector2(4, 3), 3.5)
				_expect(production.get_meta("crown_modular_producer") == role, "%s composition role" % role)
				_expect(production.get_child_count() == Fort.PRODUCER_LAYOUTS[role].size(), "%s complete layout" % role)
				for piece: Node in production.get_children():
					var source: String = String(piece.get_meta("crown_source", ""))
					_expect(ResourceLoader.exists(Art.ROOT + source, "PackedScene"), "%s uses a committed source mesh" % role)
				production.free()
	# Check runtime integration for the faction seen in the reported screenshot.
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"granmar", 1000)
	for role: StringName in [&"keep", &"tower", &"farm", &"mine", &"barracks", &"archery", &"stable", &"siege_workshop"]:
		var building := Building.new()
		building.setup(role, GameState.TEAM_KINGDOM, true)
		add_child(building)
		var actual_model := building.get_node_or_null("VisualRoot/FactionModel") as Node3D
		_expect(actual_model != null and actual_model.has_meta("crown_art"), "%s real Granmar building uses selected artwork" % role)
		_expect(building.get_footprint() == FactionDB.building(role).footprint, "%s unchanged footprint" % role)
		GameState.get_player(GameState.TEAM_KINGDOM).remove_building(building)
		building.free()
	# Real building integration and unchanged tier balance.
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 1000)
	var actual := Building.new()
	actual.setup(&"tower", GameState.TEAM_KINGDOM, true)
	add_child(actual)
	_expect(actual.get_footprint() == Vector2(3, 3), "tower footprint preserved")
	_expect(actual.get_effective_damage() == 25, "original base damage")
	_expect(is_equal_approx(actual.get_effective_range(), 14.0), "original base range")
	_expect(actual.max_hp == 600, "original base HP")
	if _available(Fort.TOWER_PARTS):
		_expect(actual.has_node("VisualRoot/FactionModel/BallistaPivot"), "real tower uses modular model")
		_expect(actual.has_node("VisualRoot/TierMark"), "tier indicator preserved")
	actual.tier = 3
	actual._refresh_tier_mark()
	_expect(actual.get_effective_damage() == 75, "original tier-three damage")
	_expect(is_equal_approx(actual.get_effective_range(), 18.2), "original tier-three range")
	GameState.get_player(GameState.TEAM_KINGDOM).remove_building(actual)
	actual.free()
	GameState.reset_match()
	for failure: String in failures:
		push_error(failure)
	print("[Crown Fortifications] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
