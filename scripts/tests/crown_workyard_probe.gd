extends Node3D
const Art = preload("res://scripts/data/crown_art.gd")
const Yard = preload("res://scripts/maps/crown_workyard.gd")
var failures: Array[String] = []


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


func _box(parent: Node3D, name_value: String, size: Vector3, position_value: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.name = name_value
	instance.position = position_value
	parent.add_child(instance)
	return instance


func _ready() -> void:
	_expect(Yard.profile(&"unknown").is_empty(), "unmapped roles retain their original visuals")
	var fp := Vector2(4, 4)
	var root := Node3D.new()
	_box(root, "Foundation", Vector3(4, 0.22, 4), Vector3.ZERO)
	var center: MeshInstance3D = _box(root, "Hall", Vector3(1.6, 2, 1.6), Vector3(0, 1.11, 0))
	var occupied: Array[AABB] = [Art.mesh_bounds(center)]
	# The actual layout operates in local coordinates even while the whole
	# building is visually compressed by construction.
	root.scale.y = 0.001
	var yard: Node3D = Yard.build(root, fp, &"farm")
	if ResourceLoader.exists(Art.ROOT + "kenney_survival/bucket.glb", "PackedScene"):
		_expect(yard != null, "committed farm props must actually load")
	if yard != null:
		_expect(yard.get_child_count() <= Yard.MAX_PROPS, "bounded prop count")
		_expect(Yard.build(root, fp, &"farm") == yard, "idempotent yard attachment")
		for child: Node in yard.get_children():
			var prop := child as Node3D
			_expect(prop != null and Art._is_pure_visual(prop), "visual-only imported prop")
			if prop != null:
				var bounds: AABB = Art.mesh_bounds(prop)
				_expect(Yard.within_footprint(bounds, fp), "inside foundation and above ground")
				_expect(Yard.clear_of_existing(bounds, occupied), "no intersecting visible props")
				occupied.append(bounds)
	root.free()
	var full := Node3D.new()
	_box(full, "FullHall", Vector3(4, 4, 4), Vector3(0, 2, 0))
	_expect(Yard.build(full, fp, &"keep") == null, "full footprint never forces overlapping props")
	_expect(full.get_child_count() == 1, "no empty workyard nodes")
	full.free()
	# Real assets for every role, with enough room to exercise the model
	# loader independently of the original building's decorative layout.
	for role: StringName in Yard.PROFILES:
		var open := Node3D.new()
		var dressed: Node3D = Yard.build(open, fp, role)
		var available: bool = false
		for entry: Dictionary in Yard.profile(role):
			for path: String in entry["models"]:
				if ResourceLoader.exists(Art.ROOT + path, "PackedScene"):
					available = true
		_expect((dressed != null) == available, "%s asset availability" % role)
		if dressed != null:
			_expect(dressed.get_child_count() <= Yard.MAX_PROPS, "%s bounded details" % role)
			for node: Node in dressed.get_children():
				_expect(Yard.within_footprint(Art.mesh_bounds(node as Node3D), fp), "%s prop within footprint" % role)
		open.free()
	# Exercise the actual building path, not only the layout helper.
	GameState.reset_match()
	var farm := Building.new()
	farm.setup(&"farm", GameState.TEAM_KINGDOM, true)
	add_child(farm)
	var actual := farm.get_node_or_null("VisualRoot/CrownWorkyard") as Node3D
	if actual != null:
		_expect(actual.visible, "finished building supplies visible")
		farm._apply_construction_look(true)
		_expect(not actual.visible, "construction conceals supplies")
		farm._apply_construction_look(false)
		_expect(actual.visible, "completion restores supplies")
	_expect(farm.data.footprint == Vector2(3, 3), "original farm footprint")
	farm.free()
	for failure: String in failures:
		push_error(failure)
	print("[Crown Workyard] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
