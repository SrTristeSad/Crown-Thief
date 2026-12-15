extends Node3D
## GameSetup
##
## Entry node of game.tscn. Loads the active map (via MapSession or the
## built-in default), builds the world through MapWorldBuilder, then wires
## the camera, overlay, AI, and fog of war on top.

const DEFAULT_MAP_PATH := "res://maps/forest_crossing.json"

var _camera_rig: Node3D
var _placement: Node3D
var _power_targeter: Node3D
var _hud: CanvasLayer
var _map_bounds: Dictionary = {}
var _pending_match_snapshot: Dictionary = {}


func _ready() -> void:
	var incremental: bool = SceneTransition.consume_incremental_match_request()
	if MapSession.has_pending_match_snapshot():
		_pending_match_snapshot = MapSession.consume_pending_match_snapshot()
	var map: Dictionary = _resolve_map()
	set_meta("match_map", map.duplicate(true))
	var MapWorldBuilderScript: GDScript = load("res://scripts/maps/map_world_builder.gd")
	_map_bounds = MapWorldBuilderScript.map_bounds(map)
	var ctx: Dictionary = {}
	if _pending_match_snapshot.is_empty():
		if incremental and not MultiplayerState.has_multiplayer_match():
			set_meta("match_boot_pending", true)
			set_meta("match_boot_status", "Preparing battlefield")
			ctx = await MapWorldBuilderScript.build_match_world_incremental(self, map)
		else:
			ctx = MapWorldBuilderScript.build_match_world(self, map)
	else:
		ctx = MapWorldBuilderScript.build_match_environment(self, map)
		if bool(ctx.get("ok", false)):
			var restore_result: Dictionary = MatchSave.restore_snapshot_into_scene(self, _pending_match_snapshot)
			if not bool(restore_result.get("ok", false)):
				ctx["ok"] = false
				ctx["errors"] = restore_result.get("errors", ["restore failed"])
			else:
				ctx["human_keep"] = restore_result.get("human_keep", null)
				ctx["ai_keep"] = restore_result.get("ai_keep", null)
	if not bool(ctx.get("ok", false)):
		push_error("MapWorldBuilder failed: %s" % str(ctx.get("errors", [])))
		set_meta("match_boot_pending", false)
		return
	var ai_keep: Variant = ctx.get("ai_keep", null)
	if ai_keep is Node:
		set_meta("ai_keep", ai_keep)

	set_meta("match_boot_status", "Preparing command interface")
	_build_camera()
	_build_overlay()
	_build_ai()
	_build_fog()

	# Wait one frame so NavigationRegion3D has time to bake before units act.
	await get_tree().process_frame
	var start_time: float = float(_pending_match_snapshot.get("match_time", 0.0)) if not _pending_match_snapshot.is_empty() else 0.0
	GameState.start_match(start_time)
	MapWorldBuilderScript.resume_initial_actors(ctx)
	set_meta("match_boot_pending", false)


func _resolve_map() -> Dictionary:
	return resolve_map_for_snapshot(_pending_match_snapshot)


static func resolve_map_for_snapshot(snapshot: Dictionary = {}) -> Dictionary:
	var MapRegistryScript: GDScript = load("res://scripts/maps/map_registry.gd")
	# 0) saved match snapshot carries its exact source map body
	if not snapshot.is_empty():
		var saved_map: Dictionary = snapshot.get("map", {}) as Dictionary
		if not saved_map.is_empty():
			return saved_map.duplicate(true)
	# 1) explicit playtest dictionary in MapSession
	if MapSession.playtest_map.size() > 0:
		return MapSession.playtest_map.duplicate(true)
	# 2) selected user map id
	if MapSession.selected_user_map_id != "":
		var user_result: Dictionary = MapRegistryScript.load_user_map(MapSession.selected_user_map_id)
		if bool(user_result.get("ok", false)):
			return (user_result.get("map", {}) as Dictionary).duplicate(true)
		push_warning("MapSession user map '%s' failed to load: %s" % [MapSession.selected_user_map_id, str(user_result.get("errors", []))])
	# 3) selected absolute path (built-in)
	if MapSession.selected_map_path != "":
		var path_result: Dictionary = MapRegistryScript.load_map_path(MapSession.selected_map_path)
		if bool(path_result.get("ok", false)):
			return (path_result.get("map", {}) as Dictionary).duplicate(true)
		push_warning("MapSession path '%s' failed to load: %s" % [MapSession.selected_map_path, str(path_result.get("errors", []))])
	# 4) built-in default
	var default_result: Dictionary = MapRegistryScript.load_map_path(DEFAULT_MAP_PATH)
	if bool(default_result.get("ok", false)):
		return (default_result.get("map", {}) as Dictionary).duplicate(true)
	push_error("Default map failed to load: %s" % str(default_result.get("errors", [])))
	return {}


# --- Subsystems ---


func _build_camera() -> void:
	var Camera := load("res://scripts/camera/rts_camera.gd")
	_camera_rig = Camera.new()
	_camera_rig.name = "CameraRig"
	if _map_bounds.has("min") and _map_bounds.has("max"):
		_camera_rig.bounds_min = _map_bounds.min
		_camera_rig.bounds_max = _map_bounds.max
	add_child(_camera_rig)
	# Start above the human player's start position if present.
	var human_start := _human_start_position()
	_camera_rig.global_position = Vector3(human_start.x, 0, human_start.z)


func _human_start_position() -> Vector3:
	var p = GameState.get_player(GameState.human_team)
	if p == null:
		return Vector3.ZERO
	for b in p.buildings:
		if is_instance_valid(b) and b.has_method("is_keep") and b.is_keep():
			return b.global_position
	return Vector3.ZERO


func _build_overlay() -> void:
	var SelectionBox := load("res://scripts/input/selection_box.gd")
	var box: Control = SelectionBox.new()
	box.name = "SelectionBox"
	var overlay := CanvasLayer.new()
	overlay.name = "Overlay"
	add_child(overlay)
	overlay.add_child(box)

	var Placement := load("res://scripts/input/placement_ghost.gd")
	_placement = Placement.new()
	_placement.name = "Placement"
	_placement.camera_path = _camera_rig.get_path()
	add_child(_placement)

	var PowerTargeter := load("res://scripts/input/power_targeter.gd")
	_power_targeter = PowerTargeter.new()
	_power_targeter.name = "PowerTargeter"
	_power_targeter.camera_path = _camera_rig.get_path()
	add_child(_power_targeter)
	_power_targeter.cast.connect(_on_power_cast)
	_power_targeter.faction_cast.connect(_on_faction_power_cast)

	var Cmd := load("res://scripts/input/command_controller.gd")
	var cmd: Node = Cmd.new()
	cmd.name = "CommandController"
	cmd.camera_path = _camera_rig.get_path()
	cmd.selection_box_path = box.get_path()
	add_child(cmd)
	cmd.set_placement(_placement)
	if cmd.has_method("set_power_targeter"):
		cmd.set_power_targeter(_power_targeter)

	var HUDScript := load("res://scripts/ui/hud.gd")
	_hud = HUDScript.new()
	_hud.name = "HUD"
	_hud.placement_path = _placement.get_path()
	_hud.power_targeter_path = _power_targeter.get_path()
	_hud.camera_path = _camera_rig.get_path()
	add_child(_hud)


func _on_power_cast(hero: Object, power_id: StringName, world_pos: Vector3) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	var hero_node: Node = hero as Node
	if hero_node == null:
		return
	var team: int = int(hero.get("team")) if "team" in hero else GameState.human_team
	var ok: bool = bool(CommandBus.submit_local_command(&"hero_power", team, [], hero_node, world_pos, {"power_id": power_id}).get("ok", false))
	print("[trace] game_setup: power cast ", power_id, " ok=", ok)


func _on_faction_power_cast(team: int, power_id: StringName, world_pos: Vector3) -> void:
	if team <= GameState.TEAM_NEUTRAL:
		return
	var ok: bool = bool(CommandBus.submit_local_command(&"faction_power", team, [], null, world_pos, {"power_id": power_id}).get("ok", false))
	print("[trace] game_setup: faction power cast ", power_id, " ok=", ok)


func _build_ai() -> void:
	if not should_spawn_ai():
		return
	var AI := load("res://scripts/ai/ai_controller.gd")
	var ai: Node = AI.new()
	ai.name = "AIController"
	ai.team = GameState.ai_team
	ai.difficulty = 1.0
	ai.difficulty_level = AI.difficulty_label_from_id(MapSession.selected_ai_difficulty)
	add_child(ai)
	if has_meta("ai_keep"):
		var k = get_meta("ai_keep")
		if k is Node:
			ai.keep_path = k.get_path()


func should_spawn_ai() -> bool:
	if MultiplayerState.has_multiplayer_match():
		return false
	var player = GameState.get_player(GameState.ai_team)
	if player == null:
		return false
	return int(player.kind) == GameState.AI


func _build_fog() -> void:
	var FogScript := load("res://scripts/scenes/fog_controller.gd")
	var fog: Node = FogScript.new()
	fog.name = "FogController"
	fog.human_team = GameState.human_team
	add_child(fog)
	if fog.has_method("_update"):
		fog._update()
