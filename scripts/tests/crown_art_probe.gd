extends Node
const Art = preload("res://scripts/data/crown_art.gd")


func _ready() -> void:
	var failures: Array[String] = []
	var path: String = Art.building_path(&"dardanor", &"keep")
	if not path.ends_with("/building_castle_blue.gltf"):
		failures.append("Dardanor castle path")
	if not Art.building_path(&"verdant", &"mine").ends_with("/building_mine_green.gltf"):
		failures.append("Verdant mine path")
	if not Art.building_path(&"ashen", &"keep").is_empty():
		failures.append("Ashen architecture must use the temporary procedural fallback")
	if not Art.building_path(&"dardanor", &"stable").is_empty():
		failures.append("Stables must use the temporary procedural fallback")
	var wrapper := Node3D.new()
	var offset := Node3D.new()
	offset.position = Vector3(5.0, 2.0, -3.0)
	wrapper.add_child(offset)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 3.0, 4.0)
	mesh.mesh = box
	offset.add_child(mesh)
	var fp := Vector2(4.0, 6.0)
	if not Art.fit_building(wrapper, fp):
		failures.append("valid mesh rejected")
	else:
		var bounds: AABB = Art.mesh_bounds(wrapper)
		if bounds.size.x > fp.x or bounds.size.z > fp.y:
			failures.append("model exceeds footprint")
		if absf(bounds.position.y - 0.11) > 0.001:
			failures.append("model does not sit on foundation")
		if absf(bounds.get_center().x) > 0.001 or absf(bounds.get_center().z) > 0.001:
			failures.append("model not centered")
		if absf(bounds.size.y / bounds.size.z - 0.75) > 0.001:
			failures.append("model proportions changed")
	wrapper.free()
	var empty := Node3D.new()
	if Art.fit_building(empty, fp):
		failures.append("empty model accepted")
	empty.free()
	# Exercise the real imported model whenever the optional art is installed.
	var real: Node3D = Art.building_model(&"dardanor", &"keep", fp)
	if ResourceLoader.exists(path, "PackedScene"):
		if real == null:
			failures.append("installed castle could not be instantiated")
	else:
		if real != null:
			failures.append("missing model must use temporary procedural fallback")
	if real != null:
		real.free()
	# Identical animation catalogs reuse names, not playback state.
	var first := AnimationPlayer.new()
	var second := AnimationPlayer.new()
	add_child(first)
	add_child(second)
	var library := AnimationLibrary.new()
	for name: StringName in [&"idle_a", &"walking_a", &"use_item", &"Armature_walk", &"attack"]:
		var clip := Animation.new()
		clip.length = 1.0
		library.add_animation(name, clip)
	first.add_animation_library(&"", library)
	second.add_animation_library(&"", library)
	var first_clips: Dictionary = Art.resolve_unit_clips(first)
	var second_clips: Dictionary = Art.resolve_unit_clips(second)
	if not is_same(first_clips, second_clips) or not first_clips.is_read_only():
		failures.append("matching animation catalogs share immutable mapping")
	if first_clips.get("idle") != &"idle_a" or first_clips.get("walk") != &"walking_a" or first_clips.get("work") != &"use_item" or first_clips.has("attack"):
		failures.append("original Crown animation aliases preserved")
	var legacy: Dictionary = Art.resolve_unit_clips(first, false)
	if legacy.get("walk") != &"Armature_walk" or legacy.get("attack") != &"attack":
		failures.append("legacy animation policy remains separate")
	first.play(&"walking_a")
	second.play(&"idle_a")
	first.advance(0.25)
	if first.current_animation != "walking_a" or second.current_animation != "idle_a":
		failures.append("independent playback despite shared clips")
	first.free()
	second.free()
	if Art._clip_tables.size() > Art.CLIP_CACHE_LIMIT:
		failures.append("bounded clip mapping cache")
	for failure: String in failures:
		push_error(failure)
	print("[Crown Art] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
