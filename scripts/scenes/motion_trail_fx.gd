extends RefCounted
class_name MotionTrailFx
## Faint ground smudge behind moving units. Spawned at a throttled cadence by
## Unit so there is no persistent process cost after the tween.

const Budget = preload("res://scripts/ui/crown_visual_budget.gd")

const DURATION := 0.46
const START_RADIUS := 0.18
const END_SCALE := Vector3(1.85, 1.0, 1.85)

static var _cached_mesh: CylinderMesh


static func spawn(parent: Node, at: Vector3, color: Color) -> void:
	if not Budget.can_spawn(parent, at, &"trail"):
		return
	var trail := MeshInstance3D.new()
	trail.name = "MotionTrailFx"
	trail.mesh = _shared_disc()
	var mat := StandardMaterial3D.new()
	var trail_color: Color = color.lightened(0.25)
	trail_color.a = 0.16
	mat.albedo_color = trail_color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 0
	trail.material_override = mat
	trail.position = Vector3(at.x, 0.035, at.z)
	parent.add_child(trail)
	Budget.track_effect(trail, &"trail")

	var tween := trail.create_tween()
	tween.set_parallel(true)
	tween.tween_property(trail, "scale", END_SCALE, DURATION)
	var faded: Color = trail_color
	faded.a = 0.0
	tween.tween_property(mat, "albedo_color", faded, DURATION)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(trail):
			trail.queue_free()
	)


# Only the immutable mesh is shared; each fade owns its material.
static func _shared_disc() -> CylinderMesh:
	if _cached_mesh == null:
		_cached_mesh = CylinderMesh.new()
		_cached_mesh.top_radius = START_RADIUS
		_cached_mesh.bottom_radius = START_RADIUS
		_cached_mesh.height = 0.018
		_cached_mesh.radial_segments = 18
	return _cached_mesh
