extends RefCounted
class_name MapEditorState
## Editor data model. Holds the in-progress map dictionary, the selected
## object id, and the dirty flag. All mutations go through this class so
## the UI/preview can subscribe to a small set of signals.

signal changed
signal selection_changed
signal dirty_changed(dirty: bool)

var map: Dictionary = {}
var selected_object_id: int = -1
var dirty: bool = false

var _next_id: int = 1


func new_map(id: String, display_name: String, size: Vector2) -> void:
	map = MapData.create_empty(id, display_name, size)
	_next_id = 1
	selected_object_id = -1
	_set_dirty(false)
	changed.emit()
	selection_changed.emit()


func load_map(p_map: Dictionary) -> void:
	map = p_map.duplicate(true)
	_next_id = 1
	# Tag every object with an editor id so UI can address them stably.
	for obj in map.get("objects", []):
		obj["_editor_id"] = _next_id
		_next_id += 1
	selected_object_id = -1
	_set_dirty(false)
	changed.emit()
	selection_changed.emit()


func export_map() -> Dictionary:
	var out: Dictionary = map.duplicate(true)
	var clean_objects: Array = []
	for obj in out.get("objects", []):
		var copy: Dictionary = obj.duplicate(true)
		copy.erase("_editor_id")
		clean_objects.append(copy)
	out.objects = clean_objects
	return out


func add_object(object: Dictionary) -> int:
	var copy: Dictionary = object.duplicate(true)
	var id: int = _next_id
	_next_id += 1
	copy["_editor_id"] = id
	_assign_unique_objective_id(copy, id)
	if not map.has("objects"):
		map.objects = []
	map.objects.append(copy)
	selected_object_id = id
	_set_dirty(true)
	changed.emit()
	selection_changed.emit()
	return id


func update_object(editor_id: int, patch: Dictionary) -> void:
	var obj: Dictionary = _find_object(editor_id)
	if obj.is_empty():
		return
	for k in patch.keys():
		obj[k] = patch[k]
	_set_dirty(true)
	changed.emit()


func delete_object(editor_id: int) -> void:
	var idx: int = _index_of(editor_id)
	if idx < 0:
		return
	map.objects.remove_at(idx)
	if selected_object_id == editor_id:
		selected_object_id = -1
		selection_changed.emit()
	_set_dirty(true)
	changed.emit()


func delete_selected() -> void:
	if selected_object_id < 0:
		return
	delete_object(selected_object_id)


func select_object(editor_id: int) -> void:
	if editor_id != selected_object_id:
		selected_object_id = editor_id
		selection_changed.emit()


func clear_selection() -> void:
	if selected_object_id != -1:
		selected_object_id = -1
		selection_changed.emit()


func get_selected_object() -> Dictionary:
	if selected_object_id < 0:
		return {}
	return _find_object(selected_object_id)


func objects() -> Array:
	return map.get("objects", [])


func move_selected(pos: Vector3) -> void:
	var obj: Dictionary = get_selected_object()
	if obj.is_empty():
		return
	obj.pos = [float(pos.x), float(pos.y), float(pos.z)]
	_set_dirty(true)
	changed.emit()


func rotate_selected(rot_y_deg: float) -> void:
	var obj: Dictionary = get_selected_object()
	if obj.is_empty():
		return
	obj.rot_y = float(rot_y_deg)
	_set_dirty(true)
	changed.emit()


func duplicate_selected(offset: Vector3 = Vector3(2, 0, 2)) -> int:
	var obj: Dictionary = get_selected_object()
	if obj.is_empty():
		return -1
	var copy: Dictionary = obj.duplicate(true)
	copy.erase("_editor_id")
	var pos: Array = copy.get("pos", [0, 0, 0])
	copy.pos = [float(pos[0]) + offset.x, float(pos[1]) + offset.y, float(pos[2]) + offset.z]
	return add_object(copy)


func validate() -> Dictionary:
	return MapData.validate(export_map())


# --- Internals ---


func _find_object(editor_id: int) -> Dictionary:
	for obj in map.get("objects", []):
		if int(obj.get("_editor_id", -1)) == editor_id:
			return obj
	return {}


func _index_of(editor_id: int) -> int:
	var arr: Array = map.get("objects", [])
	for i in range(arr.size()):
		if int(arr[i].get("_editor_id", -1)) == editor_id:
			return i
	return -1


func _set_dirty(v: bool) -> void:
	if dirty == v:
		return
	dirty = v
	dirty_changed.emit(dirty)


func _assign_unique_objective_id(obj: Dictionary, editor_id: int) -> void:
	if String(obj.get("type", "")) != "objective":
		return
	var kind: String = String(obj.get("kind", "objective"))
	var raw_id: String = String(obj.get("id", "")).strip_edges()
	if raw_id != "" and raw_id != kind and not _objective_id_exists(raw_id):
		return
	obj["id"] = "%s_objective_%d" % [kind, editor_id]


func _objective_id_exists(objective_id: String) -> bool:
	for obj in map.get("objects", []):
		if not (obj is Dictionary):
			continue
		var data: Dictionary = obj as Dictionary
		if String(data.get("type", "")) == "objective" and String(data.get("id", "")) == objective_id:
			return true
	return false
