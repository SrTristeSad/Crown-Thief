extends RefCounted
class_name CommandPing
## Spawns a brief expanding ground ring at a world position to give
## visual feedback for move / attack-move / attack-target orders.
## No particle systems, no per-frame cost after the tween finishes —
## the ring queue_frees itself when the animation ends.

const DURATION := 0.6
const START_RADIUS := 0.6
const END_RADIUS := 2.2
const THICKNESS := 0.18

const COLOR_MOVE := Color(0.36, 0.72, 0.96)      # friendly blue
const COLOR_ATTACK_MOVE := Color(0.96, 0.66, 0.24)  # warning orange
const COLOR_ATTACK := Color(0.94, 0.30, 0.26)    # ember red


static func spawn(parent: Node, at: Vector3, color: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var fx := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = max(0.05, START_RADIUS - THICKNESS)
	torus.outer_radius = START_RADIUS
	fx.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Don't depth-test against the ground — keep the ring visible even
	# when partially clipped by terrain micro-bumps.
	mat.no_depth_test = true
	mat.render_priority = 1
	fx.material_override = mat
	fx.position = Vector3(at.x, 0.05, at.z)
	parent.add_child(fx)

	# Animate radius + alpha in parallel, then free.
	var tween := fx.create_tween()
	tween.set_parallel(true)
	tween.tween_property(torus, "inner_radius", max(0.05, END_RADIUS - THICKNESS), DURATION)
	tween.tween_property(torus, "outer_radius", END_RADIUS, DURATION)
	var target_color: Color = color
	target_color.a = 0.0
	tween.tween_property(mat, "albedo_color", target_color, DURATION)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	)
