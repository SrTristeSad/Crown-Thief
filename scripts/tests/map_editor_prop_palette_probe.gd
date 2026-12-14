extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var map_data_source: String = _read_source("res://scripts/maps/map_data.gd")
	var ui_source: String = _read_source("res://scripts/editor/map_editor_ui.gd")
	var preview_source: String = _read_source("res://scripts/editor/map_editor_preview.gd")
	var construct: String = _read_source("res://CONSTRUCT.md")
	var factions_doc: String = _read_source("res://docs/Factions.md")
	var stitch_factions_doc: String = _read_source("res://docs/stitch_godot_tactical_rts/factions.md")
	var checklist: String = _read_source("res://docs/v1-release-checklist.md")
	var prop_ids: PackedStringArray = _source_stringname_array_values(map_data_source, "const PROP_IDS")
	var preview_body: String = _source_func_body(preview_source, "static func _make_prop_preview")

	_expect(ui_source.contains("MapDataScript := preload(\"res://scripts/maps/map_data.gd\")"),
		"MapEditorUI loads the map schema prop ids")
	_expect(ui_source.contains("for prop_id in MapDataScript.PROP_IDS"),
		"MapEditorUI builds prop buttons from MapData.PROP_IDS")
	_expect(not _has_legacy_only_prop_buttons(ui_source),
		"MapEditorUI no longer hardcodes only tree/rock/ground_patch props")
	_expect(ui_source.contains("team <= 0"),
		"MapEditorUI keeps neutral prop tooltips out of team 0 wording")

	for prop_id: String in prop_ids:
		_expect(preview_body.contains("&\"%s\"" % prop_id), "MapEditorPreview supports prop %s" % prop_id)

	_expect(construct.contains("props from `MapData.PROP_IDS`"),
		"CONSTRUCT documents schema-driven editor prop buttons")
	_expect(factions_doc.contains("MapData.PROP_IDS") and not factions_doc.contains("The map editor's palette doesn't need changes"),
		"Factions doc no longer says the map editor prop palette stays unchanged")
	_expect(stitch_factions_doc.contains("MapData.PROP_IDS") and not stitch_factions_doc.contains("The map editor's palette doesn't need changes"),
		"Stitch factions mirror no longer says the map editor prop palette stays unchanged")
	_expect(checklist.contains(".bin/godot --headless --path . --script res://scripts/tests/map_editor_prop_palette_probe.gd"),
		"release checklist includes this map editor prop palette probe")

	_finish()


func _has_legacy_only_prop_buttons(source: String) -> bool:
	return (
		source.contains("_palette_button(&\"prop\", &\"tree\"")
		and source.contains("_palette_button(&\"prop\", &\"rock\"")
		and source.contains("_palette_button(&\"prop\", &\"ground_patch\"")
	)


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


func _source_func_body(source: String, marker: String) -> String:
	var start: int = source.find(marker)
	if start < 0:
		_failures.append("Cannot find source function %s" % marker)
		return ""
	var next_section: int = source.find("\n\n# --- Helpers ---", start + marker.length())
	if next_section < 0:
		return source.substr(start)
	return source.substr(start, next_section - start)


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
		quit(1)
		return
	print("[PASS] map editor prop palette probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
