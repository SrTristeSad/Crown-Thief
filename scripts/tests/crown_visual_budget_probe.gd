extends Node3D
const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const Nature = preload("res://scripts/maps/crown_nature_visual_budget.gd")
const Hit = preload("res://scripts/scenes/hit_fx.gd")
const Trail = preload("res://scripts/scenes/motion_trail_fx.gd")
const Arrow = preload("res://scripts/scenes/arrow_projectile_fx.gd")
const Muzzle = preload("res://scripts/scenes/muzzle_flash_fx.gd")
const BuildFX = preload("res://scripts/scenes/build_complete_fx.gd")
const Siege = preload("res://scripts/core/crown_siege.gd")
const Damage = preload("res://scripts/scenes/damage_number_fx.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _mesh(parent: Node3D, mode: int) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.cast_shadow = mode
	parent.add_child(mesh)
	return mesh


func _ready() -> void:
	var saved: Dictionary = SettingsState.to_dict()
	SettingsState.apply_dict({"adaptive_visuals": true}, false)
	_expect(Budget.tier_from_view(28.0, true, true, false, true) == Budget.FULL, "default RTS zoom keeps full detail")
	_expect(Budget.tier_from_view(65.0, true, true, false, true) == Budget.REDUCED, "middle distance reduced")
	_expect(Budget.tier_from_view(120.0, true, true, false, true) == Budget.DISTANT, "far zoom distant")
	_expect(Budget.tier_from_view(20.0, false, true, false, true) == Budget.OUTSIDE, "offscreen suspends")
	_expect(Budget.tier_from_view(120.0, true, true, true, true) == Budget.FULL, "visible selected unit full quality")
	_expect(Budget.tier_from_view(28.0, true, false, true, true) == Budget.OUTSIDE, "fog-hidden selection never exposed")
	_expect(Budget.tier_from_view(120.0, false, true, false, false) == Budget.FULL, "opt out preserves original presentation")
	_expect(Budget.tier_from_view(48.0, true, true, false, true, Budget.FULL) == Budget.FULL, "near hysteresis")
	_expect(Budget.tier_from_view(48.0, true, true, false, true, Budget.REDUCED) == Budget.REDUCED, "no boundary oscillation")
	_expect(is_equal_approx(Budget.animation_interval(Budget.REDUCED), 1.0 / 15.0) and is_equal_approx(Budget.animation_interval(Budget.DISTANT), 0.125), "bounded sampling rates")
	_expect(not Budget.effect_allowed_at_tier(&"trail", Budget.REDUCED) and Budget.effect_allowed_at_tier(&"hit", Budget.DISTANT), "decorative trails drop before impact cues")
	_expect(not Budget.effect_allowed_at_tier(&"arrow", Budget.DISTANT) and Budget.cap_for(&"arrow") == 48, "tracer cap")
	_expect(Budget.cap_for(&"wreck") == 16 and not Budget.effect_allowed_at_tier(&"hit", Budget.OUTSIDE), "wreck and offscreen budgets")

	var actor := Node3D.new()
	add_child(actor)
	var original_on: MeshInstance3D = _mesh(actor, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var original_off: MeshInstance3D = _mesh(actor, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var shadows: Array[Dictionary] = Budget.capture_shadows(actor)
	Budget.set_shadows(shadows, false)
	_expect(original_on.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and actor.visible, "far shadow pass removed without hiding geometry")
	Budget.set_shadows(shadows, true)
	_expect(original_on.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and original_off.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "original shadow modes restored")
	var player := AnimationPlayer.new()
	actor.add_child(player)
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = 2.0
	clip.loop_mode = Animation.LOOP_LINEAR
	library.add_animation(&"walk", clip)
	player.add_animation_library(&"", library)
	player.play(&"walk")
	var callback: int = player.callback_mode_process
	Budget.apply_animation_tier(player, Budget.REDUCED, callback, true)
	_expect(player.active and player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "medium animation manually sampled")
	player.advance(0.25)
	_expect(player.current_animation == "walk", "manual evaluation preserves clip")
	Budget.apply_animation_tier(player, Budget.OUTSIDE, callback, true)
	_expect(not player.active, "offscreen animation track processing disabled")
	Budget.apply_animation_tier(player, Budget.FULL, callback, true)
	_expect(player.active and player.callback_mode_process == callback and player.current_animation == "walk", "near animation resumes original mode")
	# Mesh-only nature policy leaves physics/navigation nodes untouched.
	var prop := Node3D.new()
	add_child(prop)
	prop.add_to_group(Nature.GROUP)
	var foliage: MeshInstance3D = _mesh(prop, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var blocker := StaticBody3D.new()
	blocker.collision_layer = 64
	prop.add_child(blocker)
	var obstacle := NavigationObstacle3D.new()
	obstacle.radius = 0.8
	prop.add_child(obstacle)
	var controller := Nature.new()
	add_child(controller)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 120, 0)
	cam.rotation_degrees.x = -90.0
	controller.update_prop(prop, cam)
	_expect(foliage.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and prop.visible and blocker.collision_layer == 64 and is_equal_approx(obstacle.radius, 0.8), "distant nature only changes shadow casting")
	SettingsState.apply_dict({"adaptive_visuals": false}, false)
	controller.update_prop(prop, cam)
	_expect(foliage.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not SettingsState.to_dict()["adaptive_visuals"], "setting opt-out restores shadows")
	SettingsState.apply_dict({"adaptive_visuals": true}, false)
	# Real unit simulation state is unchanged by a local visual tier.
	GameState.reset_match()
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 5000)
	GameState.register_player(2, GameState.AI, &"mirgath", 5000)
	NavSystem.build_grid(25, 18)
	var unit := Unit.new()
	unit.setup(&"footguard", 1)
	add_child(unit)
	unit.set_physics_process(false)
	unit.move_to(Vector3(8, 0, 0))
	var before: Dictionary = unit.deterministic_state_snapshot()
	var goal: Vector3 = unit.move_target
	var life: int = unit.hp
	unit._apply_visual_tier(Budget.DISTANT)
	unit._apply_visual_tier(Budget.OUTSIDE)
	unit._apply_visual_tier(Budget.FULL)
	_expect(unit.deterministic_state_snapshot() == before and unit.move_target == goal and unit.hp == life and unit.state == Unit.STATE_MOVE, "visual tiers never mutate simulation state")
	# Resource sharing is testable even when cosmetic nodes are disabled.
	var shaft: BoxMesh = Arrow._shared_part_mesh(&"shaft")
	var head: BoxMesh = Arrow._shared_part_mesh(&"head")
	var fletch: BoxMesh = Arrow._shared_part_mesh(&"fletch")
	_expect(shaft == Arrow._shared_part_mesh(&"shaft") and head == Arrow._shared_part_mesh(&"head") and fletch == Arrow._shared_part_mesh(&"fletch"), "identical arrow parts share mesh resources")
	_expect(shaft != head and head != fletch and shaft != fletch, "arrow part geometry stays distinct")
	_expect(shaft.size.is_equal_approx(Vector3(0.035, 0.035, 0.62)) and head.size.is_equal_approx(Vector3(0.07, 0.07, 0.14)) and fletch.size.is_equal_approx(Vector3(0.12, 0.02, 0.14)), "arrow dimensions preserved")
	var red: StandardMaterial3D = Arrow._flat_material(Color.RED)
	_expect(red == Arrow._flat_material(Color.RED) and red != Arrow._flat_material(Color.BLUE), "shared arrow materials preserve team colours")
	for i: int in range(64):
		Arrow._flat_material(Color(float(i) / 64.0, 0.4, 0.2, 0.9))
	_expect(Arrow._materials.size() <= Arrow.MATERIAL_CACHE_LIMIT, "arrow material cache bounded")
	var sphere: SphereMesh = Muzzle._shared_sphere()
	var disc: CylinderMesh = Trail._shared_disc()
	_expect(sphere == Muzzle._shared_sphere() and is_equal_approx(sphere.radius, 0.18) and sphere.radial_segments == 12, "muzzle sphere geometry reused")
	_expect(disc == Trail._shared_disc() and is_equal_approx(disc.top_radius, Trail.START_RADIUS) and disc.radial_segments == 18, "trail disc geometry reused")
	var before_count: int = get_child_count()
	Hit.spawn(self, Vector3.ZERO)
	Trail.spawn(self, Vector3.ZERO, Color.WHITE)
	Arrow.spawn(self, Vector3.ZERO, Vector3(5, 0, 0), Color.WHITE)
	Muzzle.spawn(self, Vector3.ZERO, Vector3.RIGHT, Color.WHITE)
	BuildFX.spawn(self, Vector3.ZERO, Vector2(4, 4), Color.WHITE)
	Siege.launch(self, Vector3.ZERO, Vector3.RIGHT)
	Siege.wreck(self, &"ram", Color.WHITE, Vector3.ZERO, 0.0)
	Damage.spawn(self, Vector3.ZERO, 15)
	_expect(Budget.cap_for(&"damage_number") == 96 and Budget.effect_allowed_at_tier(&"damage_number", Budget.DISTANT) and not Budget.effect_allowed_at_tier(&"damage_number", Budget.OUTSIDE), "damage label budget preserves visible distant feedback")
	_expect(get_child_count() == before_count, "headless combat effects allocate no scene nodes")
	# Reuse the fog broad-phase index, never the visibility result.
	var fog := FogController.new()
	var positions := PackedVector3Array([Vector3(12, 0, 12)])
	var ranges := PackedFloat32Array([8.0])
	for i: int in range(8):
		positions.append(Vector3(200 + i * 30, 0, 200))
		ranges.append(18.0)
	var point := Vector3(21, 0, 12)
	var coverage: Dictionary = fog._coverage_for_snapshot(positions, ranges)
	var rebuilds: int = fog._coverage_rebuilds
	_expect(not FogController._within_vision(point, positions, ranges, coverage), "target outside initial exact vision")
	positions[0].x += 2.0
	coverage = fog._coverage_for_snapshot(positions, ranges)
	_expect(fog._coverage_rebuilds == rebuilds, "same cell rectangle retains coverage")
	_expect(FogController._within_vision(point, positions, ranges, coverage), "movement inside cached rectangle changes exact vision")
	positions[0] = Vector3(50, 0, 12)
	coverage = fog._coverage_for_snapshot(positions, ranges)
	_expect(fog._coverage_rebuilds == rebuilds + 1 and not FogController._within_vision(point, positions, ranges, coverage), "crossing cell coverage invalidates index")
	ranges[0] = 80.0
	coverage = fog._coverage_for_snapshot(positions, ranges)
	_expect(FogController._within_vision(point, positions, ranges, coverage), "large-range source retains fallback")
	for x: int in range(-30, 260, 5):
		var target := Vector3(x, 7, 12)
		var expected_visible: bool = false
		for i: int in range(positions.size()):
			if positions[i].distance_to(target) <= ranges[i]:
				expected_visible = true
				break
		_expect(FogController._within_vision(target, positions, ranges, coverage) == expected_visible, "cached fog equals exact 3D scan")
	positions.resize(1)
	ranges.resize(1)
	coverage = fog._coverage_for_snapshot(positions, ranges)
	_expect(coverage.is_empty() and FogController._within_vision(point, positions, ranges, coverage), "small group returns to full scan")
	fog.free()
	SettingsState.apply_dict(saved, false)
	for failure: String in failures:
		push_error(failure)
	print("[Crown Visual Budget] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
