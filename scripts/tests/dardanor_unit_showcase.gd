extends Node3D
## Visual showcase for the Dardanor unit models — spawns the full roster in
## a line with idle/walk/attack states active so a --write-movie capture
## shows the rigs animating. Not a probe; a review tool:
##   .bin/godot --path . res://scenes/tests/dardanor_unit_showcase.tscn \
##     --write-movie /tmp/ui/dard/f.png --quit-after 36 --fixed-fps 12

const UnitScript: GDScript = preload("res://scripts/core/unit.gd")

const ROSTER: Array[StringName] = [
	&"mason", &"footguard", &"longbow_marshal", &"lance_knight",
	&"sunward_templar", &"captain_lieutenant", &"lance_orin",
	&"marshal_theoda", &"commander_bevan",
]


func _ready() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 0)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 0)

	_build_stage()
	var spacing: float = 2.4
	var x: float = -spacing * (ROSTER.size() - 1) * 0.5
	for unit_id: StringName in ROSTER:
		var u: Unit = UnitScript.new()
		u.setup(unit_id, GameState.TEAM_KINGDOM)
		add_child(u)
		u.global_position = Vector3(x, 0, 0)
		u.rotation.y = deg_to_rad(180.0)  # face the camera (-Z side)
		x += spacing

	await get_tree().create_timer(0.4).timeout
	var kids: Array = get_children()
	# Walker: lance knight strolls so the horse cycle shows.
	for child in kids:
		if child is Unit and child.unit_id == &"lance_knight":
			child.move_to(child.global_position + Vector3(0, 0, -6))
	# Mason hammers at a damaged keep (repair loop drives the strike anim).
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var keep: Node3D = BuildingScript.new()
	keep.setup(&"keep", GameState.TEAM_KINGDOM, true)
	add_child(keep)
	keep.global_position = Vector3(-12.5, 0, -2.5)
	keep.hp = int(keep.max_hp * 0.5)
	for child in kids:
		if child is Unit and child.unit_id == &"mason":
			child.start_repair(keep)
	# Attackers: templar swings, longbow marshal looses arrows at a dummy.
	var dummy: Unit = UnitScript.new()
	dummy.setup(&"pit_reaver", GameState.TEAM_HORDE)
	add_child(dummy)
	dummy.global_position = Vector3(0.0, 0, -3.0)
	dummy.max_hp = 5000
	dummy.hp = 5000
	for child in kids:
		if child is Unit and (child.unit_id == &"sunward_templar" or child.unit_id == &"longbow_marshal"):
			child.attack_target(dummy)


func _build_stage() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.15, 0.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.75)
	env.ambient_light_energy = 0.6
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 30)
	ground.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.36, 0.30)
	ground.material_override = mat
	add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 4.5, -13)
	cam.fov = 42.0
	add_child(cam)
	cam.look_at(Vector3(0, 1.1, 0), Vector3.UP)
	cam.current = true
