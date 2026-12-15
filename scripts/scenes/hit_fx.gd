extends RefCounted
class_name HitFx
## Combat-hit visual feedback: a small warm-white spark ring at the
## impact point. Unshaded, queue_frees itself when the tween ends.
##
## Driven from Unit._perform_attack so every melee / ranged hit gives
## the player a visible "I just landed a hit" cue. DamageNumberFx carries
## the exact damage amount while this spark marks impact location.

const Budget = preload("res://scripts/ui/crown_visual_budget.gd")

const SPARK_DURATION := 0.22
const SPARK_START_RADIUS := 0.25
const SPARK_END_RADIUS := 0.95
const SPARK_THICKNESS := 0.12
const SPARK_COLOR := Color(1.0, 0.96, 0.78)  # warm white


static func spawn(parent: Node, at: Vector3) -> void:
	if not Budget.can_spawn(parent, at, &"hit"):
		return
	var fx := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = max(0.05, SPARK_START_RADIUS - SPARK_THICKNESS)
	torus.outer_radius = SPARK_START_RADIUS
	fx.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SPARK_COLOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 2
	fx.material_override = mat
	fx.position = Vector3(at.x, max(0.1, at.y + 0.6), at.z)
	parent.add_child(fx)
	Budget.track_effect(fx, &"hit")

	var tween := fx.create_tween()
	tween.set_parallel(true)
	tween.tween_property(torus, "inner_radius", max(0.05, SPARK_END_RADIUS - SPARK_THICKNESS), SPARK_DURATION)
	tween.tween_property(torus, "outer_radius", SPARK_END_RADIUS, SPARK_DURATION)
	var faded: Color = SPARK_COLOR
	faded.a = 0.0
	tween.tween_property(mat, "albedo_color", faded, SPARK_DURATION)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	)
