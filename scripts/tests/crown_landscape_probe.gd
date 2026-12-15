extends Node3D
const Landscape = preload("res://scripts/maps/crown_landscape.gd")
const World = preload("res://scripts/maps/map_world_builder.gd")
var failures: Array[String] = []


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)


func _ready() -> void:
	var profiles: Dictionary = {}
	for climate: String in ["forest", "oceanic", "marsh", "ash", "desert", "glacier", "alpine", "lowland"]:
		var p: Dictionary = Landscape.profile(climate)
		_expect(p.has("key") and p.has("shore") and p.has("variation"), "%s palette is complete" % climate)
		profiles[String(p["key"])] = true
		var sun := DirectionalLight3D.new()
		var env := Environment.new()
		Landscape.apply_lighting(sun, env, climate)
		_expect(sun.light_energy > 0.0 and env.ambient_light_energy > 0.0, "readable lighting")
		_expect(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR, "explicit ambient source")
		sun.free()
	_expect(profiles.size() == 8, "all eight biomes have distinct sunlight")
	_expect(Landscape.profile("custom") == Landscape.profile("forest"), "custom map fallback")
	var tint := Color(0.35, 0.52, 0.24)
	var mat: ShaderMaterial = Landscape.ground_material(tint, Vector2(140, 120), "forest")
	_expect(mat.get_shader_parameter("ground_color") == tint, "authored ground tint retained")
	_expect(mat.get_shader_parameter("map_size") == Vector2(140, 120), "ground size retained")
	_expect(is_zero_approx(float(mat.get_shader_parameter("texture_strength"))), "missing texture fallback")
	var root := Node3D.new()
	add_child(root)
	World._spawn_ground_patch(root, {"pos": [4, 0.02, -3], "size": [16, 72], "rot_y": -18, "surface": "river", "color": "#415a66"}, "oceanic")
	_expect(root.get_child_count() == 1, "one authored patch")
	var patch := root.get_child(0) as MeshInstance3D
	_expect(patch != null, "ground patch is visual only")
	if patch != null:
		var plane := patch.mesh as PlaneMesh
		var patch_material := patch.material_override as ShaderMaterial
		_expect(plane != null and plane.size == Vector2(16, 72), "original patch size")
		_expect(patch.position.is_equal_approx(Vector3(4, 0.02, -3)), "original patch position")
		_expect(is_equal_approx(patch.rotation.y, deg_to_rad(-18)), "original patch rotation")
		_expect(int(patch_material.get_shader_parameter("surface_kind")) == 2, "river profile")
		_expect(not bool(patch_material.get_shader_parameter("radial")), "elongated surface")
	World._spawn_water_pool(root, {"pos": [-10, 0, 10], "scale": 2.4, "rot_y": 30}, "oceanic")
	var water := root.get_node_or_null("WaterPool") as Node3D
	_expect(water != null, "water root retained")
	if water != null:
		_expect(water.get_child_count() == 1 and water.get_child(0) is MeshInstance3D, "water contains no navigation or physics body")
		var water_mesh := water.get_child(0) as MeshInstance3D
		var water_plane := water_mesh.mesh as PlaneMesh
		var water_material := water_mesh.material_override as ShaderMaterial
		_expect(water_plane.size.is_equal_approx(Vector2.ONE * 2.2 * 2.0 * 2.4), "original water footprint")
		_expect(bool(water_material.get_shader_parameter("radial")), "radial water edge")
	World._spawn_lava_pool(root, {"pos": [12, 0, 3], "scale": 1.2}, "ash")
	var lava := root.get_node_or_null("LavaPool/LiquidSurface") as MeshInstance3D
	_expect(lava != null, "lava surface retained")
	if lava != null:
		var lava_material := lava.material_override as ShaderMaterial
		_expect(int(lava_material.get_shader_parameter("surface_kind")) == 3, "lava profile")
		_expect((lava.mesh as PlaneMesh).size.is_equal_approx(Vector2.ONE * 1.8 * 2.0 * 1.2), "original lava footprint")
	World._spawn_snow_patch(root, {"pos": [0, 0, 0], "scale": 1.3}, "glacier")
	var snow := root.get_node_or_null("SnowPatch") as Node3D
	_expect(snow != null and snow.get_child_count() == 1 and snow.get_child(0) is MeshInstance3D, "snow remains visual only")
	var unknown: ShaderMaterial = Landscape.surface_material("unknown", tint, Vector2.ONE, "forest")
	_expect(int(unknown.get_shader_parameter("surface_kind")) == 0, "unknown surface fallback")
	_expect(World._ground_texture_for_climate("glacier").ends_with("/snow.jpg"), "glacier texture alias")
	_expect(World._hdri_path_for_climate("lowland").ends_with("/interior.hdr"), "lowland sky alias")
	var decor := Node3D.new()
	add_child(decor)
	World._spawn_bone_pile(decor, {"pos": [4, 0, 4], "scale": 1.2, "rot_y": 25})
	World._spawn_bone_pile(decor, {"pos": [8, 0, 8], "scale": 0.8})
	var expected: Array[Transform3D] = []
	for pile: Node in decor.get_children():
		for part: Node in pile.get_children():
			var instance := part as MeshInstance3D
			var pose: Transform3D = instance.global_transform
			pose.basis = pose.basis * Basis.from_scale((instance.mesh as BoxMesh).size)
			expected.append(pose)
	World._batch_bone_piles(decor)
	var batch := decor.get_node_or_null("BoneBatch") as MultiMeshInstance3D
	_expect(batch != null and decor.get_child_count() == 3, "two authored roots and one static batch")
	if batch != null:
		_expect(batch.multimesh.instance_count == expected.size(), "all decorative instances retained")
		for i: int in range(batch.multimesh.instance_count):
			_expect((batch.global_transform * batch.multimesh.get_instance_transform(i)).is_equal_approx(expected[i]), "original decorative world transform")
	World._batch_bone_piles(decor)
	_expect(decor.get_child_count() == 3, "repeated batching is idempotent")
	decor.free()
	var vegetation := Node3D.new()
	add_child(vegetation)
	for i: int in range(4):
		World._spawn_bush(vegetation, {"pos": [4 + i * 2, 0, 4], "scale": 0.8 + i * 0.2}, "desert")
	World._batch_bush_lobes(vegetation)
	var batches: int = 0
	var instances: int = 0
	for child: Node in vegetation.get_children():
		if child is MultiMeshInstance3D:
			batches += 1
			instances += child.multimesh.instance_count
			_expect(child.is_in_group(&"crown_nature_visual"), "bush batch retains adaptive shadow registration")
	_expect(batches == 3 and instances == 12, "four bushes retain twelve lobes in three batches")
	World._batch_bush_lobes(vegetation)
	_expect(vegetation.get_child_count() == 7, "bush batching is idempotent")
	vegetation.free()
	# Deterministic fixture independent of optional imported packs.
	var grass_root := Node3D.new()
	add_child(grass_root)
	var shared := BoxMesh.new()
	var opaque := StandardMaterial3D.new()
	shared.material = opaque
	var transparent := StandardMaterial3D.new()
	transparent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var grass_poses: Array[Transform3D] = []
	var excluded: MeshInstance3D
	for i: int in range(4):
		var bush := Node3D.new()
		grass_root.add_child(bush)
		bush.add_to_group(&"crown_nature_visual")
		bush.position = Vector3(3 + i * 2, 0, 5)
		var tuft := Node3D.new()
		tuft.set_meta("static_grass", true)
		bush.add_child(tuft)
		var blade := MeshInstance3D.new()
		blade.mesh = shared
		blade.scale = Vector3.ONE * (0.5 + i * 0.2)
		blade.rotation.y = float(i) * 0.2
		tuft.add_child(blade)
		if i == 3:
			blade.material_override = transparent
			excluded = blade
		else:
			grass_poses.append(blade.global_transform)
	World._batch_grass(grass_root)
	var grass_batch := grass_root.get_node_or_null("GrassBatch") as MultiMeshInstance3D
	_expect(grass_batch != null and is_instance_valid(excluded), "compatible grass grouped, transparent grass retained")
	if grass_batch != null:
		_expect(grass_batch.multimesh.mesh == shared and grass_batch.multimesh.instance_count == 3, "grass retains original mesh and material")
		for i: int in range(grass_batch.multimesh.instance_count):
			_expect((grass_batch.global_transform * grass_batch.multimesh.get_instance_transform(i)).is_equal_approx(grass_poses[i]), "grass world transform preserved")
	World._batch_grass(grass_root)
	_expect(grass_root.get_child_count() == 5, "grass batching is idempotent")
	grass_root.free()
	# Exercise the hit shader with the real OpenGL renderer and camera.
	# The same mesh is shared but fading/expansion progress is independent.
	var spark_a: MeshInstance3D = HitFx._make_spark(Vector3(-1.5, 0, 0))
	var spark_b: MeshInstance3D = HitFx._make_spark(Vector3(1.5, 0, 0))
	add_child(spark_a)
	add_child(spark_b)
	var spark_material_a := spark_a.material_override as ShaderMaterial
	var spark_material_b := spark_b.material_override as ShaderMaterial
	_expect(spark_a.mesh == spark_b.mesh and spark_material_a.shader == spark_material_b.shader, "impact geometry and shader shared")
	_expect(spark_material_a != spark_material_b, "individual spark parameters")
	spark_material_a.set_shader_parameter("progress", 0.75)
	_expect(is_equal_approx(float(spark_material_b.get_shader_parameter("progress")), 0.0), "one spark fade cannot affect another")
	_expect(is_equal_approx((spark_a.mesh as TorusMesh).outer_radius, HitFx.SPARK_START_RADIUS), "impact mesh stays unchanged")
	_expect(is_equal_approx(float(spark_material_a.get_shader_parameter("radial_growth")), HitFx.SPARK_END_RADIUS - HitFx.SPARK_START_RADIUS), "original radial expansion retained")
	_expect(spark_a.custom_aabb.has_point(Vector3(HitFx.SPARK_END_RADIUS - 0.001, 0, 0)), "expanded spark covered by culling bounds")
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 6, 8)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	spark_a.free()
	spark_b.free()
	camera.free()
	await _test_effect_recycling()
	await _test_wreck_and_damage_recycling()
	for failure: String in failures:
		push_error(failure)
	root.free()
	print("[Crown Landscape] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _test_effect_recycling() -> void:
	var pool = preload("res://scripts/scenes/crown_fx_pool.gd")
	var arrow = preload("res://scripts/scenes/arrow_projectile_fx.gd")
	var siege = preload("res://scripts/core/crown_siege.gd")
	var owner := Node3D.new()
	add_child(owner)
	# No camera is active: exercise the normal graphical spawn path.
	arrow.spawn(owner, Vector3(-2, 1, 0), Vector3(2, 1, 0), Color.BLUE)
	siege.launch(owner, Vector3(-2, 1, 1), Vector3(2, 1, 1))
	_expect(owner.get_child_count() == 2, "two real projectile nodes created")
	if owner.get_child_count() != 2:
		owner.free()
		return
	var first_arrow := owner.get_child(0) as Node3D
	var first_stone := owner.get_child(1) as Node3D
	await get_tree().create_timer(1.0).timeout
	_expect(is_instance_valid(first_arrow) and not first_arrow.visible and not first_arrow.is_in_group(&"crown_cosmetic_arrow"), "finished arrow retained outside active budget")
	_expect(is_instance_valid(first_stone) and not first_stone.visible and not first_stone.is_in_group(&"crown_cosmetic_siege_stone"), "finished stone retained outside active budget")
	var allocated: int = int(owner.get_meta(pool.ALLOCATIONS_META, 0))
	arrow.spawn(owner, Vector3(4, 1, 0), Vector3(8, 1, 0), Color.RED)
	siege.launch(owner, Vector3(4, 1, 1), Vector3(8, 1, 1))
	_expect(int(owner.get_meta(pool.ALLOCATIONS_META, 0)) == allocated, "next volley allocates no projectile nodes")
	if is_instance_valid(first_arrow) and is_instance_valid(first_stone):
		_expect(first_arrow.visible and first_arrow.global_position.is_equal_approx(Vector3(4, 1, 0)) and first_stone.visible, "reused projectiles reset visibility and origin")
		var fletch := first_arrow.get_node("Fletch") as MeshInstance3D
		var expected_color := Color.RED
		expected_color.a = arrow.FLETCH_ALPHA
		_expect((fletch.material_override as StandardMaterial3D).albedo_color.is_equal_approx(expected_color), "reused arrow resets faction color")
	await get_tree().create_timer(1.0).timeout
	_expect(int(owner.get_meta(pool.REUSES_META, 0)) >= 2, "reuse counter records second volley")
	owner.free()
	_expect(not is_instance_valid(first_arrow) and not is_instance_valid(first_stone), "scene owner frees idle projectiles")
	# A separate fixture verifies the idle bound and duplicate release guard.
	var limit_owner := Node3D.new()
	add_child(limit_owner)
	var nodes: Array[Node3D] = []
	for i: int in range(pool.idle_limit(&"hit") + 3):
		nodes.append(pool.acquire(limit_owner, &"hit", func() -> Node3D: return Node3D.new()))
	for node: Node3D in nodes:
		pool.release(node, &"hit")
		pool.release(node, &"hit")
	await get_tree().process_frame
	var idle: Dictionary = limit_owner.get_meta(pool.IDLE_META, {})
	_expect(idle.get(&"hit", []).size() == pool.idle_limit(&"hit"), "idle cache is bounded and duplicate release ignored")
	_expect(limit_owner.get_child_count() == pool.idle_limit(&"hit"), "overflow nodes freed")
	limit_owner.free()


func _test_wreck_and_damage_recycling() -> void:
	var pool = preload("res://scripts/scenes/crown_fx_pool.gd")
	var siege = preload("res://scripts/core/crown_siege.gd")
	var damage = preload("res://scripts/scenes/damage_number_fx.gd")
	var owner := Node3D.new()
	add_child(owner)
	# Exercise the same pool variant selector used by timed wrecks.
	var ram: Node3D = pool.acquire(owner, &"wreck", func() -> Node3D: return siege._make_wreck(&"ram", Color.BLUE), &"ram")
	pool.release(ram, &"wreck")
	var catapult: Node3D = pool.acquire(owner, &"wreck", func() -> Node3D: return siege._make_wreck(&"catapult", Color.RED), &"catapult")
	_expect(catapult != ram and catapult.get_meta("siege_kind") == &"catapult", "different wreck model cannot reuse ram")
	pool.release(catapult, &"wreck")
	siege.wreck(owner, &"ram", Color.RED, Vector3(3, 0, 2), 1.25)
	_expect(ram.visible and ram.is_in_group(&"crown_cosmetic_wreck") and ram.global_position.is_equal_approx(Vector3(3, 0, 2)) and is_equal_approx(ram.rotation.y, 1.25), "matching wreck reused with new position and yaw")
	_expect(not catapult.visible and pool.idle_limit(&"wreck") == 8 and is_equal_approx(siege.WRECK_DURATION, 12.0), "other wreck remains idle and common cap and lifetime retained")
	damage.spawn(owner, Vector3.ZERO, 18, Color.BLUE)
	var label := owner.get_node_or_null("DamageNumberFx") as Label3D
	_expect(label != null, "damage label created")
	if label == null:
		owner.free()
		return
	_expect(label.text == "18" and label.modulate == Color.BLUE, "initial damage label text and color")
	await get_tree().create_timer(damage.DURATION + 0.15).timeout
	_expect(is_instance_valid(label) and not label.visible and not label.is_in_group(&"crown_cosmetic_damage_number"), "finished label is idle")
	var allocations: int = int(owner.get_meta(pool.ALLOCATIONS_META, 0))
	damage.spawn(owner, Vector3(4, 0, 2), 37, Color.RED)
	_expect(int(owner.get_meta(pool.ALLOCATIONS_META, 0)) == allocations and label.visible and label.text == "37" and label.modulate == Color.RED and label.position.is_equal_approx(Vector3(4, 1.15, 2)), "recycled damage label resets amount color and position")
	owner.free()
	_expect(not is_instance_valid(ram) and not is_instance_valid(catapult) and not is_instance_valid(label), "active and idle effects removed with scene owner")
