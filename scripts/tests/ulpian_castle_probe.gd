extends Node3D
## Verifies the Ulpian Castle landmark .blend imports and instantiates.
## The viewing chrome (sky, sun, camera) is built in code so the runner
## .tscn stays a minimal script-attached stub per the text-first rule.

const CASTLE_PATH := "res://assets/factions/dardanor/landmarks/ulpian_castle.blend"

# Every capital landmark ships as a procedurally built .blend
# (tools/build_landmarks.py + tools/build_daorson_keep.py lineage).
const ALL_LANDMARK_PATHS: Array[String] = [
	CASTLE_PATH,
	"res://assets/factions/mirgath/landmarks/daorson_keep.blend",
	"res://assets/factions/verdant/landmarks/lothenor_grove.blend",
	"res://assets/factions/ashen/landmarks/velkun_cone.blend",
	"res://assets/factions/sahanar/landmarks/idrisar_oasis.blend",
	"res://assets/factions/granmar/landmarks/edorath_cirque.blend",
	"res://assets/factions/pirust/landmarks/skadar_face.blend",
	"res://assets/factions/houndar/landmarks/maugrad_waystone.blend",
]


func _ready() -> void:
	_build_viewing_chrome()
	var failures: int = 0
	for path: String in ALL_LANDMARK_PATHS:
		var packed: PackedScene = load(path)
		if packed == null:
			push_error("Capital landmark is not importable: %s" % path)
			failures += 1
			continue
		var landmark := packed.instantiate()
		add_child(landmark)
		landmark.name = path.get_file().get_basename().to_pascal_case()
	await get_tree().process_frame
	if failures > 0:
		printerr("ulpian castle probe: %d landmark(s) failed to load" % failures)
		get_tree().quit(1)
		return
	print("[PASS] ulpian castle probe")
	get_tree().quit(0)


func _build_viewing_chrome() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.435, 0.557, 0.69)
	sky_material.sky_horizon_color = Color(0.78, 0.81, 0.83)
	sky_material.ground_horizon_color = Color(0.55, 0.56, 0.5)
	sky_material.ground_bottom_color = Color(0.33, 0.34, 0.31)
	sky_material.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.position = Vector3(30, 60, 20)
	sun.rotation_degrees = Vector3(-24.1, 60.0, 0.0)
	add_child(sun)

	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 45.0
	camera.position = Vector3(50, 30, 50)
	add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.current = true
