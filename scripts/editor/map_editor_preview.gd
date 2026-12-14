extends RefCounted
class_name MapEditorPreview
## Factory for editor preview meshes. Editor objects use simplified shapes
## (boxes + capsules) instead of instantiating real Building/Unit nodes —
## that keeps the editor responsive and avoids accidental GameState
## registration. Faction colors come from FactionDB so previews still read
## as friendly/enemy.


static func create_preview(object: Dictionary) -> Node3D:
	var t: String = String(object.get("type", ""))
	var node: Node3D
	match t:
		"building":
			node = _make_building_preview(object)
		"unit":
			node = _make_unit_preview(object)
		"prop":
			node = _make_prop_preview(object)
		"objective":
			node = _make_objective_preview(object)
		_:
			node = Node3D.new()
	node.set_meta("editor_id", int(object.get("_editor_id", -1)))
	node.set_meta("object_type", t)
	var pos: Vector3 = _v3(object.get("pos", [0, 0, 0]))
	node.position = pos
	node.rotation.y = deg_to_rad(float(object.get("rot_y", 0.0)))
	return node


static func apply_selection_visual(node: Node3D, selected: bool) -> void:
	if node == null:
		return
	var ring: MeshInstance3D = node.get_node_or_null("SelectionRing")
	if ring == null and selected:
		ring = MeshInstance3D.new()
		ring.name = "SelectionRing"
		var torus := TorusMesh.new()
		torus.inner_radius = 1.4
		torus.outer_radius = 1.7
		ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.96, 0.88, 0.42)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = mat
		ring.position.y = 0.1
		node.add_child(ring)
	elif ring != null:
		ring.visible = selected


static func set_invalid_visual(node: Node3D, invalid: bool) -> void:
	if node == null:
		return
	var tint: Color = Color(1.0, 0.4, 0.35) if invalid else Color(1.0, 1.0, 1.0)
	for child in node.get_children():
		if child is MeshInstance3D:
			var mat: StandardMaterial3D = child.material_override
			if mat != null:
				mat.albedo_color = mat.albedo_color.lerp(tint, 0.55) if invalid else mat.get_meta("base_color", mat.albedo_color)


# --- Building preview ---


static func _make_building_preview(obj: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "BuildingPreview"
	var bid: StringName = StringName(String(obj.get("id", "")))
	var bdata: Dictionary = FactionDB.building(bid)
	if bdata.is_empty():
		return root
	var fp: Vector2 = bdata.footprint
	var team: int = int(obj.get("team", 0))
	var fac: Dictionary = FactionDB.faction_for_team(team)
	var base: Color = fac.color if not fac.is_empty() else Color(0.7, 0.7, 0.7)
	var height: float = 6.0 if bdata.kind == FactionDB.KIND_KEEP else (4.0 if bdata.kind == FactionDB.KIND_PRODUCER else (7.0 if bdata.kind == FactionDB.KIND_DEFENSE else 3.0))
	_add_box(root, "Body", base, Vector3(0, height * 0.5, 0), Vector3(fp.x * 0.85, height, fp.y * 0.85))
	# Footprint outline on the ground.
	_add_box(root, "Footprint", Color(0.96, 0.88, 0.42, 0.35), Vector3(0, 0.04, 0), Vector3(fp.x, 0.06, fp.y), true)
	_add_label_3d(root, String(bdata.get("display_name", String(bid))), Vector3(0, height + 0.6, 0))
	return root


# --- Unit preview ---


static func _make_unit_preview(obj: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "UnitPreview"
	var uid: StringName = StringName(String(obj.get("id", "")))
	var udata: Dictionary = FactionDB.unit(uid)
	if udata.is_empty():
		return root
	var color: Color = udata.color
	var mesh := MeshInstance3D.new()
	mesh.name = "Body"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	mesh.mesh = capsule
	mesh.position.y = 0.8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	root.add_child(mesh)
	_add_label_3d(root, String(udata.get("display_name", String(uid))), Vector3(0, 2.4, 0))
	return root


# --- Objective preview ---


static func _make_objective_preview(obj: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ObjectivePreview"
	var kind: StringName = StringName(String(obj.get("kind", "")))
	var radius: float = float(obj.get("capture_radius", 8.0))
	var accent: Color = Color(0.54, 0.74, 0.92)
	match kind:
		&"income":
			accent = Color(0.88, 0.64, 0.28)
		&"morale":
			accent = Color(0.84, 0.28, 0.20)
		&"forward_base":
			accent = Color(0.42, 0.66, 0.92)
	var ring := MeshInstance3D.new()
	ring.name = "CaptureRadius"
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(1.0, radius * 0.92)
	torus.outer_radius = maxf(1.2, radius)
	ring.mesh = torus
	ring.position.y = 0.08
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.38)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_mat
	root.add_child(ring)
	_add_cylinder(root, "ObjectiveBase", accent.darkened(0.35), Vector3(0, 0.15, 0), 0.9, 0.3)
	match kind:
		&"income":
			_add_box(root, "ObjectiveMarker", accent, Vector3(0, 0.95, 0), Vector3(1.1, 1.4, 1.1))
		&"morale":
			_add_cylinder(root, "ObjectiveMarker", accent, Vector3(0, 1.0, 0), 0.45, 1.5)
		&"forward_base":
			_add_box(root, "ObjectiveMarker", accent, Vector3(0, 1.0, 0), Vector3(1.4, 1.3, 0.38))
		_:
			_add_cylinder(root, "ObjectiveMarker", accent, Vector3(0, 1.0, 0), 0.38, 1.7)
	_add_label_3d(root, "%s\n%s" % [
		String(obj.get("id", String(kind))).replace("_", " ").capitalize(),
		String(kind).replace("_", " ").capitalize(),
	], Vector3(0, 2.6, 0))
	return root


# --- Prop preview ---


static func _make_prop_preview(obj: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "PropPreview"
	var id: StringName = StringName(String(obj.get("id", "")))
	var scale: float = float(obj.get("scale", 1.0))
	match id:
		&"tree":
			_add_box(root, "Trunk", Color(0.30, 0.21, 0.13), Vector3(0, 1.3 * scale, 0), Vector3(0.4, 2.6 * scale, 0.4))
			_add_box(root, "Foliage", Color(0.18, 0.42, 0.20), Vector3(0, 3.6 * scale, 0), Vector3(2.4 * scale, 1.6 * scale, 2.4 * scale))
		&"rock":
			_add_box(root, "Rock", Color(0.45, 0.44, 0.42), Vector3(0, 0.4 * scale, 0), Vector3(1.2 * scale, 0.8 * scale, 1.05 * scale))
		&"ground_patch":
			_add_flat_patch(root, "Patch", Color(0.35, 0.45, 0.30, 0.55), Vector2(8, 8))
		&"ulpian_castle":
			_add_box(root, "KeepBase", Color(0.18, 0.24, 0.42), Vector3(0, 0.9 * scale, 0), Vector3(3.0 * scale, 1.8 * scale, 3.0 * scale))
			_add_box(root, "KeepTower", Color(0.58, 0.62, 0.72), Vector3(0, 2.7 * scale, 0), Vector3(1.4 * scale, 2.0 * scale, 1.4 * scale))
			_add_box(root, "CobaltRoof", Color(0.12, 0.25, 0.68), Vector3(0, 3.9 * scale, 0), Vector3(1.8 * scale, 0.35 * scale, 1.8 * scale))
			_add_label_3d(root, "Ulpian Castle", Vector3(0, 4.7 * scale, 0))
		&"daorson_keep":
			_add_box(root, "MireBase", Color(0.23, 0.20, 0.15), Vector3(0, 0.8 * scale, 0), Vector3(3.2 * scale, 1.6 * scale, 3.0 * scale))
			_add_box(root, "BoneCrown", Color(0.72, 0.66, 0.54), Vector3(0, 2.0 * scale, 0), Vector3(2.4 * scale, 0.55 * scale, 2.4 * scale))
			_add_box(root, "IronRack", Color(0.12, 0.12, 0.11), Vector3(0, 3.0 * scale, 0), Vector3(1.1 * scale, 1.6 * scale, 1.1 * scale))
			_add_label_3d(root, "Daorson Keep", Vector3(0, 4.2 * scale, 0))
		&"palm_tree":
			_add_cylinder(root, "Trunk", Color(0.46, 0.31, 0.16), Vector3(0, 2.0 * scale, 0), 0.18 * scale, 4.0 * scale)
			_add_box(root, "Crown", Color(0.16, 0.45, 0.18), Vector3(0, 4.25 * scale, 0), Vector3(2.8 * scale, 0.35 * scale, 1.0 * scale))
			_add_box(root, "Fronds", Color(0.12, 0.38, 0.14), Vector3(0, 4.35 * scale, 0), Vector3(1.0 * scale, 0.35 * scale, 2.8 * scale))
		&"pine_tree":
			_add_cylinder(root, "Trunk", Color(0.32, 0.22, 0.14), Vector3(0, 1.2 * scale, 0), 0.18 * scale, 2.4 * scale)
			_add_box(root, "LowerBoughs", Color(0.09, 0.28, 0.16), Vector3(0, 2.6 * scale, 0), Vector3(2.7 * scale, 1.0 * scale, 2.7 * scale))
			_add_box(root, "UpperBoughs", Color(0.08, 0.23, 0.14), Vector3(0, 3.5 * scale, 0), Vector3(1.8 * scale, 1.0 * scale, 1.8 * scale))
		&"dead_tree":
			var dead_trunk: MeshInstance3D = _add_cylinder(root, "DeadTrunk", Color(0.28, 0.23, 0.18), Vector3(0, 1.7 * scale, 0), 0.22 * scale, 3.4 * scale)
			dead_trunk.rotation_degrees.z = 8.0
			var dead_branch: MeshInstance3D = _add_box(root, "DeadBranch", Color(0.28, 0.23, 0.18), Vector3(0.65 * scale, 2.7 * scale, 0), Vector3(1.35 * scale, 0.18 * scale, 0.18 * scale))
			dead_branch.rotation_degrees.z = 28.0
		&"lava_pool":
			_add_flat_patch(root, "LavaPool", Color(0.88, 0.25, 0.06, 0.78), Vector2(6.0 * scale, 4.0 * scale))
			_add_box(root, "LavaRim", Color(0.16, 0.13, 0.12), Vector3(0, 0.12 * scale, 0), Vector3(6.4 * scale, 0.12 * scale, 4.4 * scale), true)
		&"water_pool":
			_add_flat_patch(root, "WaterPool", Color(0.12, 0.36, 0.56, 0.62), Vector2(6.0 * scale, 4.0 * scale))
		&"snow_patch":
			_add_flat_patch(root, "SnowPatch", Color(0.86, 0.91, 0.94, 0.78), Vector2(7.0 * scale, 5.0 * scale))
		&"bone_pile":
			_add_box(root, "BoneOne", Color(0.78, 0.72, 0.60), Vector3(-0.35 * scale, 0.18 * scale, 0), Vector3(1.1 * scale, 0.22 * scale, 0.28 * scale))
			_add_box(root, "BoneTwo", Color(0.70, 0.64, 0.52), Vector3(0.32 * scale, 0.28 * scale, 0.18 * scale), Vector3(0.9 * scale, 0.20 * scale, 0.24 * scale))
			_add_box(root, "Skull", Color(0.82, 0.76, 0.64), Vector3(0.05 * scale, 0.52 * scale, -0.25 * scale), Vector3(0.55 * scale, 0.48 * scale, 0.48 * scale))
		&"ruins_column":
			_add_cylinder(root, "Column", Color(0.58, 0.56, 0.50), Vector3(0, 1.8 * scale, 0), 0.34 * scale, 3.6 * scale)
			_add_box(root, "Base", Color(0.46, 0.45, 0.41), Vector3(0, 0.18 * scale, 0), Vector3(1.3 * scale, 0.36 * scale, 1.3 * scale))
			_add_box(root, "Cap", Color(0.50, 0.49, 0.45), Vector3(0, 3.75 * scale, 0), Vector3(1.1 * scale, 0.28 * scale, 1.1 * scale))
		&"brass_pipe":
			var pipe: MeshInstance3D = _add_cylinder(root, "Pipe", Color(0.62, 0.43, 0.20), Vector3(0, 0.45 * scale, 0), 0.18 * scale, 3.2 * scale)
			pipe.rotation_degrees.z = 90.0
			_add_box(root, "PipeBraceA", Color(0.18, 0.17, 0.15), Vector3(-1.0 * scale, 0.22 * scale, 0), Vector3(0.18 * scale, 0.45 * scale, 0.55 * scale))
			_add_box(root, "PipeBraceB", Color(0.18, 0.17, 0.15), Vector3(1.0 * scale, 0.22 * scale, 0), Vector3(0.18 * scale, 0.45 * scale, 0.55 * scale))
		&"bush":
			_add_box(root, "BushLow", Color(0.13, 0.33, 0.14), Vector3(0, 0.45 * scale, 0), Vector3(1.8 * scale, 0.8 * scale, 1.5 * scale))
			_add_box(root, "BushHigh", Color(0.18, 0.42, 0.19), Vector3(0.25 * scale, 0.95 * scale, 0.1 * scale), Vector3(1.2 * scale, 0.7 * scale, 1.0 * scale))
		&"cactus":
			_add_cylinder(root, "CactusTrunk", Color(0.18, 0.44, 0.22), Vector3(0, 1.5 * scale, 0), 0.28 * scale, 3.0 * scale)
			_add_box(root, "CactusArmA", Color(0.16, 0.38, 0.20), Vector3(-0.65 * scale, 1.95 * scale, 0), Vector3(0.9 * scale, 0.22 * scale, 0.22 * scale))
			_add_box(root, "CactusArmB", Color(0.16, 0.38, 0.20), Vector3(0.65 * scale, 1.35 * scale, 0), Vector3(0.9 * scale, 0.22 * scale, 0.22 * scale))
		&"dune":
			_add_flat_patch(root, "DunePatch", Color(0.70, 0.52, 0.26, 0.74), Vector2(7.0 * scale, 4.2 * scale))
			_add_box(root, "DuneRidge", Color(0.80, 0.63, 0.35, 0.85), Vector3(0, 0.28 * scale, 0), Vector3(5.5 * scale, 0.35 * scale, 0.7 * scale), true)
		&"totem_post":
			_add_cylinder(root, "Post", Color(0.34, 0.22, 0.13), Vector3(0, 1.7 * scale, 0), 0.24 * scale, 3.4 * scale)
			_add_box(root, "TotemFace", Color(0.78, 0.64, 0.36), Vector3(0, 2.4 * scale, -0.26 * scale), Vector3(0.55 * scale, 0.7 * scale, 0.08 * scale))
			_add_box(root, "TotemCrown", Color(0.70, 0.22, 0.16), Vector3(0, 3.45 * scale, 0), Vector3(0.9 * scale, 0.25 * scale, 0.55 * scale))
	return root


# --- Helpers ---


static func _add_flat_patch(parent: Node3D, node_name: String, color: Color, size: Vector2) -> MeshInstance3D:
	var patch := MeshInstance3D.new()
	patch.name = node_name
	var qm := QuadMesh.new()
	qm.size = size
	patch.mesh = qm
	patch.rotation = Vector3(deg_to_rad(-90.0), 0, 0)
	patch.position.y = 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	patch.material_override = mat
	parent.add_child(patch)
	return patch


static func _add_box(parent: Node3D, node_name: String, color: Color, pos: Vector3, size: Vector3, alpha: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	parent.add_child(mesh)
	return mesh


static func _add_cylinder(parent: Node3D, node_name: String, color: Color, pos: Vector3, radius: float, height: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mesh.mesh = cm
	mesh.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	parent.add_child(mesh)
	return mesh


static func _add_label_3d(parent: Node3D, text: String, pos: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 32
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1, 1, 1, 0.85)
	parent.add_child(label)


static func _v3(arr: Variant) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO
