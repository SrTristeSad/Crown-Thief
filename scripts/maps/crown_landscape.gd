extends RefCounted
## Crown Thief terrain presentation. No map geometry, collider, resource
## quantity, walkability, combat rule or simulation RNG is changed here.

const GroundShader = preload("res://assets/shaders/crown_ground.gdshader")
const SurfaceShader = preload("res://assets/shaders/crown_surface.gdshader")

# Sun angle, warm/cool key light, energy, fill light, terrain variation,
# and shoreline palette. Angles and palettes are authored visual defaults.
const PROFILES := {
	"forest": {"sun": Vector3(-52, 35, 0), "key": "#fff2d9", "energy": 1.15, "fill": "#bfd5b9", "ambient": 0.65, "variation": 0.26, "shore": "#777a56"},
	"oceanic": {"sun": Vector3(-58, 48, 0), "key": "#fff5e2", "energy": 1.18, "fill": "#c1d5e2", "ambient": 0.69, "variation": 0.24, "shore": "#a29b76"},
	"marsh": {"sun": Vector3(-49, 24, 0), "key": "#e9eed2", "energy": 0.98, "fill": "#b1bf9d", "ambient": 0.72, "variation": 0.31, "shore": "#676749"},
	"ash": {"sun": Vector3(-46, 38, 0), "key": "#ffd5b8", "energy": 1.05, "fill": "#bcafc4", "ambient": 0.68, "variation": 0.28, "shore": "#5b4745"},
	"desert": {"sun": Vector3(-62, 42, 0), "key": "#fff0ce", "energy": 1.27, "fill": "#e1cfae", "ambient": 0.64, "variation": 0.24, "shore": "#c5a36e"},
	"glacier": {"sun": Vector3(-44, 30, 0), "key": "#e5f1ff", "energy": 1.09, "fill": "#d5e2f0", "ambient": 0.73, "variation": 0.15, "shore": "#b5c7d3"},
	"alpine": {"sun": Vector3(-56, 53, 0), "key": "#fff0e0", "energy": 1.14, "fill": "#c0c8d3", "ambient": 0.67, "variation": 0.30, "shore": "#888478"},
	"lowland": {"sun": Vector3(-51, 29, 0), "key": "#ffe5ba", "energy": 1.16, "fill": "#d0c4a5", "ambient": 0.65, "variation": 0.29, "shore": "#94825c"},
}
const SURFACES := {"ground": 0, "trail": 1, "water": 2, "river": 2, "coast": 2, "lava": 3, "snow": 4}


static func profile(climate: String) -> Dictionary:
	return (PROFILES.get(climate, PROFILES["forest"]) as Dictionary).duplicate(true)


static func color_from(value: Variant) -> Color:
	return Color.from_string(String(value), Color.WHITE)


static func apply_lighting(sun: DirectionalLight3D, env: Environment, climate: String) -> void:
	var p: Dictionary = profile(climate)
	sun.rotation_degrees = p["sun"]
	sun.light_color = color_from(p["key"])
	sun.light_energy = float(p["energy"])
	# Keep the original sky background, but make the fill predictable and
	# readable with or without an imported HDRI.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = color_from(p["fill"])
	env.ambient_light_energy = float(p["ambient"])


static func ground_material(tint: Color, map_size: Vector2, climate: String, texture: Texture2D = null) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GroundShader
	material.set_shader_parameter("ground_color", tint)
	material.set_shader_parameter("map_size", map_size)
	material.set_shader_parameter("variation", float(profile(climate)["variation"]))
	material.set_shader_parameter("texture_strength", 0.46 if texture != null else 0.0)
	if texture != null:
		material.set_shader_parameter("terrain_texture", texture)
	return material


static func surface_material(surface: String, tint: Color, size: Vector2, climate: String, radial: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SurfaceShader
	material.set_shader_parameter("surface_kind", int(SURFACES.get(surface, 0)))
	material.set_shader_parameter("surface_color", tint)
	material.set_shader_parameter("surface_size", size)
	material.set_shader_parameter("shore_color", color_from(profile(climate)["shore"]))
	material.set_shader_parameter("radial", radial)
	return material
