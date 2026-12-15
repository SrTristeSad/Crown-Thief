extends Node
## One bounded visual updater for natural props. Never changes the
## props' visibility, collision, navigation or groups used by gameplay.
const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const GROUP := &"crown_nature_visual"
const INTERVAL := 0.25
const MAX_PER_UPDATE := 48
var _timer: float = 0.0
var _cursor: int = 0
var _records: Dictionary = {}


func _ready() -> void:
	name = "NatureVisualBudget"
	set_process(DisplayServer.get_name().to_lower() != "headless")


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = INTERVAL
	var viewport: Viewport = get_viewport()
	update_batch(viewport.get_camera_3d() if viewport != null else null)


func update_batch(camera: Camera3D) -> void:
	var props: Array[Node] = get_tree().get_nodes_in_group(GROUP)
	if props.is_empty():
		_records.clear()
		_cursor = 0
		return
	var count: int = mini(props.size(), MAX_PER_UPDATE)
	for i: int in range(count):
		var prop: Node = props[(_cursor + i) % props.size()]
		if not is_instance_valid(prop) or not prop is Node3D or not get_parent().is_ancestor_of(prop):
			continue
		update_prop(prop, camera)
	_cursor = (_cursor + count) % props.size()
	for id: int in _records.keys():
		if not is_instance_valid(_records[id]["prop"]):
			_records.erase(id)


func update_prop(prop: Node3D, camera: Camera3D) -> void:
	if not is_instance_valid(prop):
		return
	var id: int = prop.get_instance_id()
	if not _records.has(id):
		_records[id] = {"prop": prop, "shadows": Budget.capture_shadows(prop), "tier": Budget.FULL}
	var record: Dictionary = _records[id]
	var tier: int = Budget.tier_for(prop.global_position + Vector3.UP, camera, prop.is_visible_in_tree(), false, int(record["tier"]))
	if tier == int(record["tier"]):
		return
	var shadows: Array[Dictionary] = record["shadows"]
	Budget.set_shadows(shadows, tier <= Budget.REDUCED)
	record["tier"] = tier


func _exit_tree() -> void:
	for record: Dictionary in _records.values():
		var shadows: Array[Dictionary] = record["shadows"]
		Budget.set_shadows(shadows, true)
	_records.clear()
