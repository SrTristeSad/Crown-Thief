extends Node
const Art = preload("res://scripts/data/crown_art.gd")
var failures: Array[String] = []


func _expect(value: bool, description: String) -> void:
	if not value:
		failures.append(description)


func _ready() -> void:
	_expect(Art.unit_profile(&"lance_knight", true).is_empty(), "mounted units use a temporary procedural rig")
	_expect(Art.unit_profile(&"commander_bevan").is_empty(), "heroes use a temporary procedural rig")
	_expect(Art.unit_profile(&"footguard", true).is_empty(), "mounted guard rejects infantry model")
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	for clip: String in ["Idle_A", "Idle_B", "Walking_A", "Use_Item", "Death_A", "Hit_A", "Throw"]:
		library.add_animation(StringName(clip), Animation.new())
	player.add_animation_library(&"KayKit", library)
	_expect(Art.resolve_unit_clip(player, "idle") == &"KayKit/Idle_A", "preferred idle")
	_expect(Art.resolve_unit_clip(player, "walk") == &"KayKit/Walking_A", "walking clip")
	_expect(Art.resolve_unit_clip(player, "work") == &"KayKit/Use_Item", "work clip")
	_expect(Art.resolve_unit_clip(player, "death") == &"KayKit/Death_A", "death clip")
	_expect(Art.resolve_unit_clip(player, "attack") == &"", "no unrelated animation substituted for attack")
	player.free()
	var skeleton := Skeleton3D.new()
	skeleton.add_bone("root")
	skeleton.add_bone("handslot.r")
	skeleton.add_bone("HandSlot_L")
	add_child(skeleton)
	_expect(Art.hand_bone(skeleton, "r") == 1, "right hand bone")
	_expect(Art.hand_bone(skeleton, "l") == 2, "left hand bone")
	_expect(Art.hand_bone(skeleton, "x") == -1, "invalid hand rejected")
	var item := Node3D.new()
	var attachment: BoneAttachment3D = Art.attach_item(skeleton, "r", item)
	_expect(attachment != null, "equipment attachment created")
	if attachment != null:
		_expect(item.get_parent() == attachment, "equipment follows bone attachment")
		_expect(attachment.bone_idx == 1, "attachment uses correct bone")
	else:
		item.free()
	skeleton.free()
	var wrapper := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 4, 2)
	mesh.mesh = box
	mesh.position.y = 3.0
	wrapper.add_child(mesh)
	_expect(Art.fit_unit(wrapper, 1.9), "fit unit")
	var bounds: AABB = Art.mesh_bounds(wrapper)
	_expect(absf(bounds.size.y - 1.9) < 0.001, "unit scale")
	_expect(absf(bounds.position.y) < 0.001, "feet on ground")
	wrapper.free()
	# Retired legacy model directories must not be present in the shipped project.
	for faction: String in ["dardanor", "mirgath", "verdant", "ashen", "sahanar", "granmar", "pirust", "houndar"]:
		for folder: String in ["units", "buildings"]:
			var legacy_dir: String = "res://assets/factions/%s/%s" % [faction, folder]
			var directory := DirAccess.open(legacy_dir)
			if directory != null:
				for filename: String in directory.get_files():
					_expect(not filename.ends_with(".blend") and not filename.ends_with(".blend1") and not filename.ends_with(".blend.import"), "retired model remains: %s/%s" % [legacy_dir, filename])
	# With the separate art archive installed, every supported unit must
	# instantiate with the genuine skeleton, animations and all equipment.
	for unit_id: StringName in Art.UNIT_PROFILES:
		var profile: Dictionary = Art.unit_profile(unit_id)
		var model_path: String = Art.ROOT + String(profile["model"])
		var model: Node3D = Art.unit_model(unit_id)
		if ResourceLoader.exists(model_path, "PackedScene"):
			_expect(model != null, "%s real model and equipment" % unit_id)
			if model != null:
				add_child(model)
				var rig: Skeleton3D = Art.find_skeleton(model)
				var animation: AnimationPlayer = Art.find_player(model)
				_expect(rig != null, "%s real skeleton" % unit_id)
				_expect(Art.resolve_unit_clip(animation, "walk") != &"", "%s real walk" % unit_id)
				if rig != null:
					for gear: Dictionary in profile["gear"]:
						var socket := rig.get_node_or_null("CrownHand_" + String(gear["slot"])) as BoneAttachment3D
						_expect(socket != null and socket.get_child_count() == 1, "%s equipped hand" % unit_id)
		else:
			_expect(model == null, "%s missing model falls back" % unit_id)
		if model != null:
			model.free()
	for failure: String in failures:
		push_error(failure)
	print("[Crown Units] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
