extends RefCounted
class_name MuzzleFlashFx
## Brief ranged-attack flash near the firing unit, before the target hit spark.

const Budget = preload("res://scripts/ui/crown_visual_budget.gd")

const DURATION := 0.12
const FLASH_COLOR := Color(1.0, 0.74, 0.32, 0.72)

static var _cached_mesh: SphereMesh


static func spawn(parent: Node, from_pos: Vector3, to_pos: Vector3, team_color: Color) -> void:
	if not Budget.can_spawn(parent, from_pos, &"muzzle"):
		return
	var dir: Vector3 = to_pos - from_pos
	dir.y = 0.0
	var offset: Vector3 = Vector3.ZERO
	if dir.length() > 0.001:
		offset = dir.normalized() * 0.72
	var flash := MeshInstance3D.new()
	flash.name = "MuzzleFlashFx"
	flash.mesh = _shared_sphere()
	var mat := StandardMaterial3D.new()
	var flash_color: Color = FLASH_COLOR.lerp(team_color.lightened(0.35), 0.25)
	mat.albedo_color = flash_color
	mat.emission_enabled = true
	mat.emission = flash_color
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 3
	flash.material_override = mat
	flash.position = Vector3(from_pos.x + offset.x, maxf(0.6, from_pos.y + 0.85), from_pos.z + offset.z)
	parent.add_child(flash)
	Budget.track_effect(flash, &"muzzle")

	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3(1.75, 1.75, 1.75), DURATION)
	var faded: Color = flash_color
	faded.a = 0.0
	tween.tween_property(mat, "albedo_color", faded, DURATION)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(flash):
			flash.queue_free()
	)


# Only the immutable mesh is shared; each fade owns its material.
static func _shared_sphere() -> SphereMesh:
	if _cached_mesh == null:
		_cached_mesh = SphereMesh.new()
		_cached_mesh.radius = 0.18
		_cached_mesh.height = 0.28
		_cached_mesh.radial_segments = 12
		_cached_mesh.rings = 6
	return _cached_mesh
