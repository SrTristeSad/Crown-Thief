extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var building: String = _read_source("res://scripts/core/building.gd")
	var unit: String = _read_source("res://scripts/core/unit.gd")
	var command_controller: String = _read_source("res://scripts/input/command_controller.gd")
	var command_ping: String = _read_source("res://scripts/scenes/command_ping.gd")
	var hit_fx: String = _read_source("res://scripts/scenes/hit_fx.gd")
	var build_fx: String = _read_source("res://scripts/scenes/build_complete_fx.gd")
	var muzzle_fx: String = _read_source("res://scripts/scenes/muzzle_flash_fx.gd")
	var trail_fx: String = _read_source("res://scripts/scenes/motion_trail_fx.gd")
	var plan: String = _read_source("res://docs/plans/v0.3.md")

	_expect_build_feedback(building, build_fx)
	_expect_combat_feedback(unit, hit_fx, muzzle_fx)
	_expect_move_feedback(unit, command_controller, command_ping, trail_fx)
	_expect(plan.contains("scripts/tests/visual_feedback_probe.gd"),
		"v0.3 plan names the visual feedback probe")

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] visual feedback probe")
	quit(0)


func _expect_build_feedback(building: String, build_fx: String) -> void:
	_expect(building.contains("const BuildCompleteFxScript: Script = preload(\"res://scripts/scenes/build_complete_fx.gd\")"),
		"Building preloads build-completion FX")
	_expect(building.contains("BuildCompleteFxScript.spawn(_effect_parent(), global_position, data.footprint, GameState.team_overlay_color(team))"),
		"Building completion spawns team-color flash and dust")
	_expect(building.contains("const CONSTRUCTION_STAGES := 5"),
		"Building construction uses stepped visual rise stages")
	_expect(building.contains("_visual_root.scale.y = lerpf(_visual_root.scale.y, target_y, delta * RISE_LERP_SPEED)"),
		"Building construction visibly rises during build progress")
	_expect(build_fx.contains("BuildCompleteDustRing"), "Build-completion FX includes a dust ring node")
	_expect(build_fx.contains("BuildCompleteFlash"), "Build-completion FX includes a flash node")
	_expect(build_fx.contains("queue_free()"), "Build-completion FX self-cleans")


func _expect_combat_feedback(unit: String, hit_fx: String, muzzle_fx: String) -> void:
	_expect(unit.contains("const HitFxScript: Script = preload(\"res://scripts/scenes/hit_fx.gd\")"),
		"Unit preloads hit spark FX")
	_expect(unit.contains("const MuzzleFlashFxScript: Script = preload(\"res://scripts/scenes/muzzle_flash_fx.gd\")"),
		"Unit preloads muzzle-flash FX")
	_expect(unit.contains("if data.archetype == FactionDB.ARCH_RANGED:"),
		"Unit gates muzzle flash to ranged attacks")
	_expect(unit.contains("MuzzleFlashFxScript.spawn(_effect_parent(), global_position, hit_pos, GameState.team_overlay_color(team))"),
		"Ranged unit attacks spawn a muzzle flash")
	_expect(unit.contains("HitFxScript.spawn(_effect_parent(), hit_pos)"),
		"Unit attacks spawn impact hit sparks")
	_expect(not unit.contains("DamageNumberFxScript"),
		"Unit no longer spawns floating damage numbers")
	_expect(hit_fx.contains("HitFx") and hit_fx.contains("queue_free()"), "Hit spark FX exists and self-cleans")
	_expect(muzzle_fx.contains("MuzzleFlashFx") and muzzle_fx.contains("queue_free()"), "Muzzle-flash FX exists and self-cleans")


func _expect_move_feedback(unit: String, command_controller: String, command_ping: String, trail_fx: String) -> void:
	_expect(command_controller.contains("CommandPingScript.spawn(_effect_parent(), world_pos, CommandPingScript.COLOR_MOVE)"),
		"Move commands spawn a ground ping")
	_expect(command_controller.contains("CommandPingScript.spawn(_effect_parent(), world_pos, CommandPingScript.COLOR_ATTACK_MOVE)"),
		"Attack-move commands spawn a distinct ground ping")
	_expect(command_ping.contains("COLOR_MOVE") and command_ping.contains("COLOR_ATTACK_MOVE") and command_ping.contains("queue_free()"),
		"Command ping colors move modes and self-cleans")
	_expect(unit.contains("const MotionTrailFxScript: Script = preload(\"res://scripts/scenes/motion_trail_fx.gd\")"),
		"Unit preloads motion-trail FX")
	_expect(unit.contains("const MOTION_TRAIL_INTERVAL"),
		"Unit throttles motion trail spawning")
	_expect(unit.contains("func _tick_motion_trail(delta: float) -> void:"),
		"Unit owns motion trail tick")
	_expect(unit.contains("MotionTrailFxScript.spawn(_effect_parent(), global_position, GameState.team_overlay_color(team))"),
		"Moving units spawn team-color motion trails")
	_expect(trail_fx.contains("MotionTrailFx") and trail_fx.contains("queue_free()"),
		"Motion trail FX exists and self-cleans")


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
