extends Node3D
const Art = preload("res://scripts/data/crown_art.gd")
const World = preload("res://scripts/maps/map_world_builder.gd")
var failures: Array[String] = []


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


func _ready() -> void:
	var pos := Vector3(-12.4, 0.0, 15.7)
	var trees: Array[String] = Art.nature_candidates(&"tree", "forest", pos)
	_expect(trees.size() == 4, "forest has four tree alternatives")
	_expect(trees == Art.nature_candidates(&"tree", "forest", pos), "position selection is deterministic")
	var variants: Dictionary = {}
	for x: int in range(-20, 20):
		var choices: Array[String] = Art.nature_candidates(&"tree", "forest", Vector3(x * 0.1, 0, 0))
		if not choices.is_empty():
			variants[choices[0]] = true
	_expect(variants.size() > 1, "different positions select different trees")
	for path: String in Art.nature_candidates(&"pine_tree", "glacier", pos):
		_expect(path.contains("snow"), "glacier uses snow-covered pines")
	for path: String in Art.nature_candidates(&"rock", "desert", pos):
		_expect(path.contains("rock-sand"), "desert uses sandstone")
	_expect(Art.nature_candidates(&"unknown", "forest", pos).is_empty(), "unknown props retain fallback")
	var wrapper := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 4, 3)
	mesh.mesh = box
	mesh.position = Vector3(1, 5, -2)
	wrapper.add_child(mesh)
	_expect(Art.fit_nature(wrapper, 3.0, 2.0), "fit a valid prop")
	var bounds: AABB = Art.mesh_bounds(wrapper)
	_expect(bounds.size.y <= 3.001 and maxf(bounds.size.x, bounds.size.z) <= 2.001, "prop stays within target dimensions")
	_expect(absf(bounds.position.y) < 0.001, "prop sits on ground")
	_expect(absf(bounds.get_center().x) < 0.001 and absf(bounds.get_center().z) < 0.001, "prop centered")
	_expect(absf(bounds.size.y / bounds.size.z - 4.0 / 3.0) < 0.001, "prop aspect ratio preserved")
	_expect(Art._is_pure_visual(wrapper), "mesh-only scene accepted")
	var forbidden := StaticBody3D.new()
	wrapper.add_child(forbidden)
	_expect(not Art._is_pure_visual(wrapper), "embedded collision rejected")
	wrapper.free()
	_expect(Art.nature_model(&"tree", "forest", pos, 0.0) == null, "invalid scale rejected")
	var world := Node3D.new()
	add_child(world)
	var ordinary: Node3D = World.spawn_tree_prop(world, pos, 0.3, 1.2, false, 0, "forest")
	_expect(ordinary.is_in_group("trees"), "original tree group preserved")
	_expect(not ordinary.is_in_group("regrown_trees"), "ordinary tree is not regrown")
	var regrown: Node3D = World.spawn_tree_prop(world, pos + Vector3(4, 0, 0), 0.6, 1.2, true, 1, "forest")
	_expect(regrown.is_in_group("trees") and regrown.is_in_group("regrown_trees") and regrown.is_in_group("tree_team_1"), "regrown metadata preserved")
	_expect(regrown.get_meta("team") == 1 and is_equal_approx(float(regrown.get_meta("scale")), 1.2), "regrown team and size preserved")
	var blocker := regrown.get_node_or_null("TreeBlocker") as StaticBody3D
	_expect(blocker != null and blocker.collision_layer == World.TREE_BLOCKER_COLLISION_LAYER, "original blocker preserved")
	for tree: Node3D in [ordinary, regrown]:
		var count: int = 0
		for child: Node in tree.get_children():
			if child is NavigationObstacle3D:
				count += 1
				var nav := child as NavigationObstacle3D
				_expect(is_equal_approx(nav.radius, 0.65 * 1.2), "original tree navigation radius")
				_expect(nav.affect_navigation_mesh, "original tree bake behavior")
				_expect(nav.avoidance_enabled == (tree == regrown), "original avoidance behavior")
		_expect(count == 1, "exactly one original navigation obstacle")
	# Validate real imported assets when present, otherwise exercise fallback.
	for entry: Array in [[&"tree", "forest"], [&"tree", "marsh"], [&"pine_tree", "glacier"], [&"rock", "forest"], [&"rock", "desert"], [&"grass", "forest"]]:
		var kind: StringName = entry[0]
		var climate: String = entry[1]
		var any_asset: bool = false
		for path: String in Art.nature_candidates(kind, climate, pos):
			if ResourceLoader.exists(Art.ROOT + path, "PackedScene"):
				any_asset = true
		var model: Node3D = Art.nature_model(kind, climate, pos)
		_expect((model != null) == any_asset, "%s/%s art availability matches model load" % [kind, climate])
		if model != null:
			_expect(Art._is_pure_visual(model), "real asset is visual only")
			var profile: Dictionary = Art.NATURE_PROFILES[kind]
			var real_bounds: AABB = Art.mesh_bounds(model)
			_expect(real_bounds.size.y <= float(profile["height"]) + 0.001, "real height within limit")
			_expect(maxf(real_bounds.size.x, real_bounds.size.z) <= float(profile["width"]) + 0.001, "real width within limit")
			model.free()
	world.free()
	for failure: String in failures:
		push_error(failure)
	print("[Crown Nature] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
