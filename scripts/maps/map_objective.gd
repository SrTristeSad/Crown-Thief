extends Node3D
class_name MapObjective
## Neutral/capturable tactical map feature.
##
## Map-authored objectives are intentionally lightweight Node3D markers. They
## are captured by standing exactly one team's living units inside the capture
## radius, then grant a small map-control effect to the owning team.

const DEFAULT_CAPTURE_RADIUS := 8.0
const DEFAULT_CAPTURE_TIME := 8.0
const DEFAULT_VISION_RANGE := 24.0
const DEFAULT_INCOME_PER_TICK := 10
const DEFAULT_INCOME_INTERVAL := 25.0
const DEFAULT_MORALE_RADIUS := 12.0
const DEFAULT_MORALE_KIND := "damage_mult"
const DEFAULT_MORALE_VALUE := 1.10
const DEFAULT_MORALE_DURATION := 3.5
const DEFAULT_MORALE_INTERVAL := 3.0

@export var objective_id: StringName = &""
@export var kind: StringName = &"vision"
@export var owner_team: int = 0
@export var capture_radius: float = DEFAULT_CAPTURE_RADIUS
@export var capture_time: float = DEFAULT_CAPTURE_TIME
@export var vision_range: float = DEFAULT_VISION_RANGE
@export var income_per_tick: int = DEFAULT_INCOME_PER_TICK
@export var income_interval: float = DEFAULT_INCOME_INTERVAL
@export var morale_radius: float = DEFAULT_MORALE_RADIUS
@export var morale_kind: String = DEFAULT_MORALE_KIND
@export var morale_value: float = DEFAULT_MORALE_VALUE
@export var morale_duration: float = DEFAULT_MORALE_DURATION
@export var morale_interval: float = DEFAULT_MORALE_INTERVAL

var _capture_progress: float = 0.0
var _capturing_team: int = 0
var _income_timer: float = 0.0
var _morale_timer: float = 0.0
var _vision_team: int = -1
var _visual_root: Node3D = null
var _owner_ring: MeshInstance3D = null
var _progress_ring: MeshInstance3D = null
var _label: Label3D = null


func setup(data: Dictionary) -> void:
	objective_id = StringName(String(data.get("id", "")))
	kind = StringName(String(data.get("kind", "vision")))
	owner_team = int(data.get("owner_team", GameState.TEAM_NEUTRAL))
	capture_radius = maxf(0.1, float(data.get("capture_radius", DEFAULT_CAPTURE_RADIUS)))
	capture_time = maxf(0.1, float(data.get("capture_time", DEFAULT_CAPTURE_TIME)))
	vision_range = maxf(0.1, float(data.get("vision_range", DEFAULT_VISION_RANGE)))
	income_per_tick = maxi(0, int(data.get("income_per_tick", DEFAULT_INCOME_PER_TICK)))
	income_interval = maxf(0.1, float(data.get("income_interval", DEFAULT_INCOME_INTERVAL)))
	morale_radius = maxf(0.1, float(data.get("morale_radius", DEFAULT_MORALE_RADIUS)))
	morale_kind = String(data.get("morale_kind", DEFAULT_MORALE_KIND))
	morale_value = maxf(0.01, float(data.get("morale_value", DEFAULT_MORALE_VALUE)))
	morale_duration = maxf(0.1, float(data.get("morale_duration", DEFAULT_MORALE_DURATION)))
	morale_interval = maxf(0.1, float(data.get("morale_interval", DEFAULT_MORALE_INTERVAL)))
	position = _v3(data.get("pos", [0, 0, 0]))
	rotation.y = deg_to_rad(float(data.get("rot_y", 0.0)))
	name = "MapObjective_%s" % String(objective_id)
	set_meta("objective_id", String(objective_id))
	set_meta("objective_kind", String(kind))
	set_meta("vision_range", vision_range)
	add_to_group("map_objectives")
	_build_visuals()
	_set_owner_team(owner_team)
	set_process(true)


func _exit_tree() -> void:
	_set_vision_team(GameState.TEAM_NEUTRAL)


func _process(delta: float) -> void:
	if _simulation_paused_for_lan():
		return
	_tick_capture(delta)
	_tick_owned_effects(delta)


func to_save_dict() -> Dictionary:
	return {
		"ref": "objective:%s" % String(objective_id),
		"id": String(objective_id),
		"kind": String(kind),
		"owner_team": owner_team,
		"capturing_team": _capturing_team,
		"capture_progress": _capture_progress,
		"income_timer": _income_timer,
		"morale_timer": _morale_timer,
		"pos": _v3_to_array(global_position),
		"rot_y": rad_to_deg(rotation.y),
	}


func restore_from_save_dict(data: Dictionary) -> void:
	var saved_id: String = String(data.get("id", ""))
	if saved_id != "" and objective_id != &"" and saved_id != String(objective_id):
		return
	_capturing_team = max(0, int(data.get("capturing_team", 0)))
	_capture_progress = clampf(float(data.get("capture_progress", 0.0)), 0.0, capture_time)
	_income_timer = clampf(float(data.get("income_timer", 0.0)), 0.0, income_interval)
	_morale_timer = clampf(float(data.get("morale_timer", 0.0)), 0.0, morale_interval)
	_set_owner_team(max(0, int(data.get("owner_team", owner_team))))


func deterministic_state_snapshot() -> Dictionary:
	return {
		"ref": "objective:%s" % String(objective_id),
		"id": String(objective_id),
		"kind": String(kind),
		"owner_team": owner_team,
		"capturing_team": _capturing_team,
		"capture_progress_msec": int(round(_capture_progress * 1000.0)),
		"income_timer_msec": int(round(_income_timer * 1000.0)),
		"morale_timer_msec": int(round(_morale_timer * 1000.0)),
	}


func _tick_capture(delta: float) -> void:
	var teams: Array[int] = _contesting_teams()
	if teams.size() != 1:
		_decay_capture(delta)
		return
	var team: int = int(teams[0])
	if team == owner_team:
		_decay_capture(delta)
		return
	if _capturing_team != team:
		_capturing_team = team
		_capture_progress = 0.0
	_capture_progress += delta
	if _capture_progress >= capture_time:
		_set_owner_team(team)
		_capturing_team = 0
		_capture_progress = 0.0
	_update_progress_visual()


func _decay_capture(delta: float) -> void:
	if _capture_progress <= 0.0:
		_capturing_team = 0
		return
	_capture_progress = maxf(0.0, _capture_progress - delta)
	if _capture_progress <= 0.0:
		_capturing_team = 0
	_update_progress_visual()


func _contesting_teams() -> Array[int]:
	var by_team: Dictionary = {}
	if not is_inside_tree():
		return []
	for n in get_tree().get_nodes_in_group("units"):
		if not (n is Node3D):
			continue
		var unit_node: Node3D = n
		if not is_instance_valid(unit_node):
			continue
		if "dead" in unit_node and bool(unit_node.get("dead")):
			continue
		if "state" in unit_node and int(unit_node.get("state")) == Unit.STATE_DEAD:
			continue
		var team: int = int(unit_node.get("team")) if "team" in unit_node else 0
		if team <= 0:
			continue
		if unit_node.global_position.distance_to(global_position) <= capture_radius:
			by_team[team] = true
	var teams: Array[int] = []
	for raw_team in by_team.keys():
		teams.append(int(raw_team))
	teams.sort()
	return teams


func _tick_owned_effects(delta: float) -> void:
	if owner_team <= 0:
		_income_timer = 0.0
		_morale_timer = 0.0
		return
	match kind:
		&"income", &"forward_base":
			_tick_income(delta)
		&"morale":
			_tick_morale(delta)


func _tick_income(delta: float) -> void:
	if income_per_tick <= 0:
		return
	_income_timer += delta
	while _income_timer >= income_interval:
		_income_timer -= income_interval
		GameState.add_gold(owner_team, income_per_tick)


func _tick_morale(delta: float) -> void:
	_morale_timer += delta
	if _morale_timer < morale_interval:
		return
	_morale_timer = 0.0
	for n in get_tree().get_nodes_in_group("team_%d" % owner_team):
		if not (n is Node3D):
			continue
		var unit_node: Node3D = n
		if not is_instance_valid(unit_node):
			continue
		if "dead" in unit_node and bool(unit_node.get("dead")):
			continue
		if unit_node.global_position.distance_to(global_position) > morale_radius:
			continue
		if unit_node.has_method("add_buff"):
			unit_node.call("add_buff", morale_kind, morale_value, morale_duration)


func _set_owner_team(team: int) -> void:
	owner_team = max(0, team)
	_set_vision_team(owner_team if _grants_vision() else GameState.TEAM_NEUTRAL)
	_refresh_visuals()


func _grants_vision() -> bool:
	return kind == &"vision" or kind == &"forward_base"


func _set_vision_team(team: int) -> void:
	if _vision_team == team:
		return
	if _vision_team > 0:
		remove_from_group("vision_markers_team_%d" % _vision_team)
	if team > 0:
		add_to_group("vision_markers")
		add_to_group("vision_markers_team_%d" % team)
		set_meta("vision_range", vision_range)
	elif is_in_group("vision_markers"):
		remove_from_group("vision_markers")
	_vision_team = team


func _build_visuals() -> void:
	if _visual_root != null:
		return
	_visual_root = Node3D.new()
	_visual_root.name = "ObjectiveVisual"
	add_child(_visual_root)

	var base := MeshInstance3D.new()
	base.name = "Base"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 1.0
	base_mesh.bottom_radius = 1.15
	base_mesh.height = 0.28
	base.mesh = base_mesh
	base.position.y = 0.14
	_visual_root.add_child(base)

	var pillar := MeshInstance3D.new()
	pillar.name = "Marker"
	pillar.mesh = _marker_mesh_for_kind()
	pillar.position.y = 0.95
	_visual_root.add_child(pillar)

	_owner_ring = MeshInstance3D.new()
	_owner_ring.name = "OwnerRing"
	var owner_mesh := TorusMesh.new()
	owner_mesh.inner_radius = capture_radius * 0.92
	owner_mesh.outer_radius = capture_radius
	_owner_ring.mesh = owner_mesh
	_owner_ring.position.y = 0.08
	_visual_root.add_child(_owner_ring)

	_progress_ring = MeshInstance3D.new()
	_progress_ring.name = "CaptureProgress"
	var progress_mesh := TorusMesh.new()
	progress_mesh.inner_radius = 1.35
	progress_mesh.outer_radius = 1.55
	_progress_ring.mesh = progress_mesh
	_progress_ring.position.y = 0.35
	_visual_root.add_child(_progress_ring)

	_label = Label3D.new()
	_label.name = "ObjectiveLabel"
	_label.text = _label_text()
	_label.font_size = 28
	_label.position = Vector3(0, 2.35, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_visual_root.add_child(_label)


func _marker_mesh_for_kind() -> Mesh:
	match kind:
		&"income":
			var income_mesh := BoxMesh.new()
			income_mesh.size = Vector3(1.1, 1.4, 1.1)
			return income_mesh
		&"morale":
			var morale_mesh := CylinderMesh.new()
			morale_mesh.top_radius = 0.32
			morale_mesh.bottom_radius = 0.58
			morale_mesh.height = 1.5
			return morale_mesh
		&"forward_base":
			var base_mesh := BoxMesh.new()
			base_mesh.size = Vector3(1.4, 1.3, 0.38)
			return base_mesh
	var vision_mesh := CylinderMesh.new()
	vision_mesh.top_radius = 0.18
	vision_mesh.bottom_radius = 0.48
	vision_mesh.height = 1.7
	return vision_mesh


func _refresh_visuals() -> void:
	if _visual_root == null:
		return
	var owner_color: Color = GameState.team_overlay_color(owner_team)
	var accent: Color = _kind_color()
	for child in _visual_root.get_children():
		if not (child is MeshInstance3D):
			continue
		var mesh_node: MeshInstance3D = child
		var color: Color = owner_color
		if mesh_node.name == "Marker":
			color = accent if owner_team <= 0 else accent.lerp(owner_color, 0.35)
		elif mesh_node.name == "CaptureProgress":
			color = GameState.team_overlay_color(_capturing_team) if _capturing_team > 0 else Color(0.15, 0.15, 0.15, 0.35)
		_set_material(mesh_node, color, mesh_node.name == "OwnerRing" or mesh_node.name == "CaptureProgress")
	if _label != null:
		_label.text = _label_text()
		_label.modulate = owner_color
	_update_progress_visual()


func _update_progress_visual() -> void:
	if _progress_ring == null:
		return
	_progress_ring.visible = _capture_progress > 0.0 and _capturing_team > 0
	var ratio: float = clampf(_capture_progress / maxf(0.1, capture_time), 0.0, 1.0)
	_progress_ring.scale = Vector3.ONE * lerpf(0.35, 1.0, ratio)


func _kind_color() -> Color:
	match kind:
		&"income":
			return Color(0.88, 0.64, 0.28)
		&"morale":
			return Color(0.84, 0.28, 0.20)
		&"forward_base":
			return Color(0.42, 0.66, 0.92)
	return Color(0.54, 0.74, 0.92)


func _label_text() -> String:
	var label_id: String = String(objective_id).replace("_", " ").capitalize()
	return "%s\n%s" % [label_id, String(kind).replace("_", " ").capitalize()]


func _set_material(mesh_node: MeshInstance3D, color: Color, alpha: bool = false) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh_node.material_override = mat


func _simulation_paused_for_lan() -> bool:
	return has_node("/root/MultiplayerState") and not MultiplayerState.can_advance_simulation()


func _v3(arr: Variant) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


func _v3_to_array(v: Vector3) -> Array[float]:
	return [float(v.x), float(v.y), float(v.z)]
