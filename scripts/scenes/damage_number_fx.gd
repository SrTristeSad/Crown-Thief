extends RefCounted
class_name DamageNumberFx
## Floating combat damage number. Label3D keeps this cheap and art-free
## while still making landed hits readable.

const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const Pool = preload("res://scripts/scenes/crown_fx_pool.gd")

const DURATION := 0.70
const RISE_DISTANCE := 1.05
const DEFAULT_COLOR := Color(1.0, 0.86, 0.45, 1.0)


static func _make_label() -> Label3D:
	var label := Label3D.new()
	label.name = "DamageNumberFx"
	label.font_size = 34
	label.pixel_size = 0.018
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.outline_modulate = Color(0.05, 0.035, 0.02, 0.82)
	label.outline_size = 8
	return label


static func spawn(parent: Node, at: Vector3, amount: int, color: Color = DEFAULT_COLOR) -> void:
	if amount <= 0 or not Budget.can_spawn(parent, at, &"damage_number"):
		return
	var label := Pool.acquire(parent, &"damage_number", _make_label) as Label3D
	if label == null:
		return
	label.text = str(amount)
	label.modulate = color
	label.position = Vector3(at.x, maxf(0.4, at.y + 1.15), at.z)

	var tween := label.create_tween()
	tween.set_parallel(true)
	var end_pos: Vector3 = label.position + Vector3(0.0, RISE_DISTANCE, 0.0)
	tween.tween_property(label, "position", end_pos, DURATION)
	var faded: Color = color
	faded.a = 0.0
	tween.tween_property(label, "modulate", faded, DURATION)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(label):
			Pool.release(label, &"damage_number")
	)
