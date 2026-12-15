extends RefCounted
class_name HitFx
## Combat-hit visual feedback: a small warm-white spark ring at the
## impact point. Unshaded, recycles its scene node when the tween ends.
##
## Driven from Unit._perform_attack so every melee / ranged hit gives
## the player a visible "I just landed a hit" cue. DamageNumberFx carries
## the exact damage amount while this spark marks impact location.

const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const Pool = preload("res://scripts/scenes/crown_fx_pool.gd")

const SPARK_DURATION := 0.22
const SPARK_START_RADIUS := 0.25
const SPARK_END_RADIUS := 0.95
const SPARK_THICKNESS := 0.12
const SPARK_COLOR := Color(1.0, 0.96, 0.78)  # warm white

# Expanding the torus by shifting its vertices radially preserves its
# thickness. A single immutable mesh replaces two mesh rebuilds per
# tween sample. Each impact keeps an independent progress uniform.
const SPARK_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_back;
uniform vec4 spark_color : source_color;
uniform float radial_growth = 0.7;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float radius = length(VERTEX.xz);
	if (radius > 0.00001) {
		VERTEX.xz += VERTEX.xz / radius * radial_growth * progress;
	}
}

void fragment() {
	ALBEDO = spark_color.rgb;
	ALPHA = spark_color.a * (1.0 - progress);
}
"""
static var _spark_mesh: TorusMesh
static var _spark_shader: Shader


static func _shared_spark_mesh() -> TorusMesh:
	if _spark_mesh == null:
		_spark_mesh = TorusMesh.new()
		_spark_mesh.inner_radius = maxf(0.05, SPARK_START_RADIUS - SPARK_THICKNESS)
		_spark_mesh.outer_radius = SPARK_START_RADIUS
	return _spark_mesh


static func _new_spark_material() -> ShaderMaterial:
	if _spark_shader == null:
		_spark_shader = Shader.new()
		_spark_shader.code = SPARK_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _spark_shader
	mat.render_priority = 2
	mat.set_shader_parameter("spark_color", SPARK_COLOR)
	mat.set_shader_parameter("radial_growth", SPARK_END_RADIUS - SPARK_START_RADIUS)
	mat.set_shader_parameter("progress", 0.0)
	return mat


static func _make_spark(at: Vector3) -> MeshInstance3D:
	var fx := MeshInstance3D.new()
	fx.name = "HitSparkFx"
	fx.mesh = _shared_spark_mesh()
	fx.material_override = _new_spark_material()
	# Shader-displaced vertices extend past the original mesh bounds.
	# Give the renderer the full lifetime envelope for correct culling.
	fx.custom_aabb = AABB(Vector3(-SPARK_END_RADIUS, -SPARK_THICKNESS, -SPARK_END_RADIUS), Vector3(2.0 * SPARK_END_RADIUS, 2.0 * SPARK_THICKNESS, 2.0 * SPARK_END_RADIUS))
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.position = Vector3(at.x, maxf(0.1, at.y + 0.6), at.z)
	return fx



static func spawn(parent: Node, at: Vector3) -> void:
	if not Budget.can_spawn(parent, at, &"hit"):
		return
	var fx := Pool.acquire(parent, &"hit", func() -> Node3D: return _make_spark(at)) as MeshInstance3D
	fx.position = Vector3(at.x, maxf(0.1, at.y + 0.6), at.z)
	var mat: ShaderMaterial = fx.material_override as ShaderMaterial
	mat.set_shader_parameter("progress", 0.0)

	var tween := fx.create_tween()
	tween.tween_method(func(progress: float) -> void:
		mat.set_shader_parameter("progress", progress)
	, 0.0, 1.0, SPARK_DURATION)
	tween.tween_callback(func() -> void:
		if is_instance_valid(fx):
			Pool.release(fx, &"hit")
	)
