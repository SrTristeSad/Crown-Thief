extends RefCounted
class_name BuildCompleteFx
## Build-completion visual feedback: a brief team-color flash plus a low
## dust ring around the finished footprint. Code-built and self-cleaning.

const Budget = preload("res://scripts/ui/crown_visual_budget.gd")

const DUST_DURATION := 0.58
const FLASH_DURATION := 0.22
const DUST_COLOR := Color(0.74, 0.66, 0.50, 0.42)


static func spawn(parent: Node, at: Vector3, footprint: Vector2, team_color: Color) -> void:
	if not Budget.can_spawn(parent, at, &"build"):
		return
	var base_radius: float = maxf(maxf(footprint.x, footprint.y) * 0.42, 0.75)
	var end_radius: float = base_radius + 1.15

	var dust := MeshInstance3D.new()
	dust.name = "BuildCompleteDustRing"
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.05, base_radius - 0.18)
	torus.outer_radius = base_radius
	dust.mesh = torus
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = DUST_COLOR
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.no_depth_test = true
	dust_mat.render_priority = 1
	dust.material_override = dust_mat
	dust.position = Vector3(at.x, 0.08, at.z)
	parent.add_child(dust)
	Budget.track_effect(dust, &"build")

	var flash := MeshInstance3D.new()
	flash.name = "BuildCompleteFlash"
	var flash_mesh := BoxMesh.new()
	flash_mesh.size = Vector3(maxf(footprint.x, 1.0), 0.14, maxf(footprint.y, 1.0))
	flash.mesh = flash_mesh
	var flash_mat := StandardMaterial3D.new()
	var flash_color: Color = team_color.lightened(0.35)
	flash_color.a = 0.46
	flash_mat.albedo_color = flash_color
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.no_depth_test = true
	flash_mat.render_priority = 2
	flash.material_override = flash_mat
	flash.position = Vector3(at.x, 0.22, at.z)
	parent.add_child(flash)
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var tween := dust.create_tween()
	tween.set_parallel(true)
	tween.tween_property(torus, "inner_radius", maxf(0.05, end_radius - 0.20), DUST_DURATION)
	tween.tween_property(torus, "outer_radius", end_radius, DUST_DURATION)
	var faded_dust: Color = DUST_COLOR
	faded_dust.a = 0.0
	tween.tween_property(dust_mat, "albedo_color", faded_dust, DUST_DURATION)
	tween.tween_property(flash, "scale", Vector3(1.12, 1.0, 1.12), FLASH_DURATION)
	var faded_flash: Color = flash_color
	faded_flash.a = 0.0
	tween.tween_property(flash_mat, "albedo_color", faded_flash, FLASH_DURATION)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(dust):
			dust.queue_free()
		if is_instance_valid(flash):
			flash.queue_free()
	)
