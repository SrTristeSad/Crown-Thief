extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []

const EXPECTED_OBJECTIVE_KINDS: Array[String] = [
	"vision",
	"income",
	"morale",
	"forward_base",
]


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	var map_data: String = _read_source("res://scripts/maps/map_data.gd")
	var objective: String = _read_source("res://scripts/maps/map_objective.gd")
	var world_builder: String = _read_source("res://scripts/maps/map_world_builder.gd")
	var match_save: String = _read_source("res://scripts/globals/match_save.gd")
	var command_bus: String = _read_source("res://scripts/globals/command_bus.gd")
	var editor_ui: String = _read_source("res://scripts/editor/map_editor_ui.gd")
	var editor_controller: String = _read_source("res://scripts/editor/map_editor_controller.gd")
	var editor_preview: String = _read_source("res://scripts/editor/map_editor_preview.gd")
	var construct: String = _read_source("res://CONSTRUCT.md")
	var factions_doc: String = _read_source("res://docs/Factions.md")
	var stitch_factions_doc: String = _read_source("res://docs/stitch_godot_tactical_rts/factions.md")
	var checklist: String = _read_source("res://docs/v1-release-checklist.md")

	_expect_schema_contract(map_data)
	_expect_runtime_contract(objective)
	_expect_world_builder_contract(world_builder)
	_expect_save_contract(match_save)
	_expect_lockstep_contract(command_bus)
	_expect_editor_contract(editor_ui, editor_controller, editor_preview)
	_expect_doc_contract(construct, factions_doc, stitch_factions_doc, checklist)
	_expect_builtin_map_objectives()

	_finish()


func _expect_schema_contract(source: String) -> void:
	_expect(source.contains("OBJECTIVE_KINDS"), "MapData declares objective kinds")
	_expect(source.contains("_validate_objective_fields"), "MapData validates objective objects")
	_expect(source.contains("\"objective\""), "MapData recognizes objective object type")
	_expect(source.contains("duplicate objective id"), "MapData rejects duplicate objective ids")
	var kinds: PackedStringArray = _source_stringname_array_values(source, "const OBJECTIVE_KINDS")
	for expected: String in EXPECTED_OBJECTIVE_KINDS:
		_expect(kinds.has(expected), "MapData supports %s objectives" % expected)


func _expect_runtime_contract(source: String) -> void:
	for token: String in [
		"class_name MapObjective",
		"add_to_group(\"map_objectives\")",
		"_contesting_teams",
		"vision_markers_team_%d",
		"GameState.add_gold",
		"add_buff",
		"to_save_dict",
		"restore_from_save_dict",
		"deterministic_state_snapshot",
		"MultiplayerState.can_advance_simulation()",
	]:
		_expect(source.contains(token), "MapObjective runtime contains `%s`" % token)


func _expect_world_builder_contract(source: String) -> void:
	for token: String in [
		"MapObjectiveScript",
		"\"objective\"",
		"_spawn_objective",
		"_spawn_objects(parent, map, ctx, false)",
	]:
		_expect(source.contains(token), "MapWorldBuilder objective contract contains `%s`" % token)


func _expect_save_contract(source: String) -> void:
	for token: String in [
		"\"objectives\": _capture_objectives()",
		"_capture_objectives",
		"_restore_objectives",
		"restore_from_save_dict",
	]:
		_expect(source.contains(token), "MatchSave objective persistence contains `%s`" % token)


func _expect_lockstep_contract(source: String) -> void:
	for token: String in [
		"\"objectives\": _objective_snapshot()",
		"_objective_snapshot",
		"deterministic_state_snapshot",
	]:
		_expect(source.contains(token), "CommandBus objective checksum contains `%s`" % token)


func _expect_editor_contract(ui: String, controller: String, preview: String) -> void:
	_expect(ui.contains("for objective_kind in MapDataScript.OBJECTIVE_KINDS"),
		"MapEditorUI builds objective palette from MapData.OBJECTIVE_KINDS")
	_expect(controller.contains("&\"objective\"") and controller.contains("\"capture_radius\""),
		"MapEditorController creates schema-valid objective objects")
	_expect(preview.contains("_make_objective_preview") and preview.contains("\"ObjectivePreview\""),
		"MapEditorPreview renders objective objects")


func _expect_doc_contract(construct: String, factions_doc: String, stitch_factions_doc: String, checklist: String) -> void:
	_expect(construct.contains("MapObjective") and construct.contains("capturable"),
		"CONSTRUCT documents capturable MapObjective runtime")
	_expect(factions_doc.contains("MapObjective") and factions_doc.contains("Capturable map objectives"),
		"Factions doc documents capturable map objectives")
	_expect(stitch_factions_doc.contains("MapObjective") and stitch_factions_doc.contains("Capturable map objectives"),
		"Stitch factions mirror documents capturable map objectives")
	_expect(checklist.contains("map_objective_probe"),
		"release checklist includes map objective probe")


func _expect_builtin_map_objectives() -> void:
	var seen_kinds: Dictionary = {}
	var maps_with_objectives: int = 0
	for path: String in _map_json_paths():
		var parsed: Variant = JSON.parse_string(_read_source(path))
		if not (parsed is Dictionary):
			_failures.append("Cannot parse map JSON: %s" % path)
			continue
		var map: Dictionary = parsed as Dictionary
		var size_value: Variant = map.get("size", [140.0, 140.0])
		var size: Array = [140.0, 140.0]
		if size_value is Array:
			size = size_value as Array
		var objective_ids: Dictionary = {}
		var map_has_objective: bool = false
		for obj_value in map.get("objects", []):
			if not (obj_value is Dictionary):
				continue
			var obj: Dictionary = obj_value as Dictionary
			if String(obj.get("type", "")) != "objective":
				continue
			map_has_objective = true
			_expect_objective_fields(path, obj, size, objective_ids)
			seen_kinds[String(obj.get("kind", ""))] = true
		if map_has_objective:
			maps_with_objectives += 1
	_expect(maps_with_objectives >= 6, "built-in capital maps carry authored objective objects")
	for expected: String in EXPECTED_OBJECTIVE_KINDS:
		_expect(seen_kinds.has(expected), "built-in maps include %s objective" % expected)


func _expect_objective_fields(path: String, obj: Dictionary, size: Array, objective_ids: Dictionary) -> void:
	var objective_id: String = String(obj.get("id", ""))
	var kind: String = String(obj.get("kind", ""))
	_expect(not objective_id.strip_edges().is_empty(), "%s objective id is non-empty" % path)
	_expect(not objective_ids.has(objective_id), "%s objective id is unique: %s" % [path, objective_id])
	objective_ids[objective_id] = true
	_expect(EXPECTED_OBJECTIVE_KINDS.has(kind), "%s objective kind is supported: %s" % [path, kind])
	_expect(int(obj.get("owner_team", 0)) >= 0, "%s objective owner_team is neutral or positive" % path)
	_expect(_pos_inside_bounds(obj.get("pos", []), size), "%s objective position is inside bounds: %s" % [path, objective_id])
	_expect_positive_number(obj, "capture_radius", path, objective_id)
	_expect_positive_number(obj, "capture_time", path, objective_id)
	match kind:
		"vision":
			_expect_positive_number(obj, "vision_range", path, objective_id)
		"income":
			_expect_positive_integer(obj, "income_per_tick", path, objective_id)
			_expect_positive_number(obj, "income_interval", path, objective_id)
		"morale":
			_expect(not String(obj.get("morale_kind", "")).strip_edges().is_empty(), "%s objective morale_kind is non-empty: %s" % [path, objective_id])
			_expect_positive_number(obj, "morale_value", path, objective_id)
			_expect_positive_number(obj, "morale_duration", path, objective_id)
			_expect_positive_number(obj, "morale_radius", path, objective_id)
		"forward_base":
			_expect_positive_number(obj, "vision_range", path, objective_id)
			_expect_positive_integer(obj, "income_per_tick", path, objective_id)
			_expect_positive_number(obj, "income_interval", path, objective_id)


func _expect_positive_number(obj: Dictionary, field: String, path: String, objective_id: String) -> void:
	var raw: Variant = obj.get(field, null)
	var ok: bool = (typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT) and float(raw) > 0.0
	_expect(ok, "%s objective %s has positive %s" % [path, objective_id, field])


func _expect_positive_integer(obj: Dictionary, field: String, path: String, objective_id: String) -> void:
	var raw: Variant = obj.get(field, null)
	var ok: bool = false
	if typeof(raw) == TYPE_INT:
		ok = int(raw) > 0
	elif typeof(raw) == TYPE_FLOAT:
		var raw_float: float = float(raw)
		ok = is_equal_approx(raw_float, float(int(raw_float))) and int(raw_float) > 0
	_expect(ok, "%s objective %s has positive integer %s" % [path, objective_id, field])


func _pos_inside_bounds(pos_value: Variant, size: Array) -> bool:
	if not (pos_value is Array):
		return false
	var pos: Array = pos_value as Array
	if pos.size() < 3 or size.size() < 2:
		return false
	var hx: float = float(size[0]) * 0.5
	var hz: float = float(size[1]) * 0.5
	return float(pos[0]) >= -hx and float(pos[0]) <= hx and float(pos[2]) >= -hz and float(pos[2]) <= hz


func _map_json_paths() -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open("res://maps")
	if dir == null:
		_failures.append("Cannot open res://maps")
		return paths
	dir.list_dir_begin()
	while true:
		var file_name: String = dir.get_next()
		if file_name == "":
			break
		if dir.current_is_dir():
			continue
		if file_name.ends_with(".json"):
			paths.append("res://maps/%s" % file_name)
	dir.list_dir_end()
	paths.sort()
	return paths


func _source_stringname_array_values(source: String, marker: String) -> PackedStringArray:
	var values: PackedStringArray = []
	var start: int = source.find(marker)
	if start < 0:
		_failures.append("Cannot find source marker %s" % marker)
		return values
	var array_start: int = source.find("[", start)
	if array_start < 0:
		_failures.append("Cannot read source array for %s" % marker)
		return values
	var array_end: int = source.find("]", array_start)
	if array_end <= array_start:
		_failures.append("Cannot read source array for %s" % marker)
		return values
	var body: String = source.substr(array_start, array_end - array_start)
	for chunk: String in body.split("&\""):
		var end_quote: int = chunk.find("\"")
		if end_quote > 0:
			values.append(chunk.substr(0, end_quote))
	return values


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] map objective probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
