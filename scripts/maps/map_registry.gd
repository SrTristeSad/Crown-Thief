extends RefCounted
class_name MapRegistry
## Reads/writes map JSON files. User maps live in `user://maps/`; built-in
## maps in `res://maps/`. All save/load goes through this class so the
## file layout, validation, and id sanitization are consistent.

const USER_MAP_DIR := "user://maps"
const BUILTIN_MAP_DIR := "res://maps"

const MapCatalogScript := preload("res://scripts/data/map_catalog.gd")


static func sanitize_id(raw: String) -> String:
	var lower: String = raw.strip_edges().to_lower().replace(" ", "_")
	var out: String = ""
	for i in range(lower.length()):
		var c: String = lower.substr(i, 1)
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_":
			out += c
	return out


static func user_map_path(id: String) -> String:
	return "%s/%s.json" % [USER_MAP_DIR, sanitize_id(id)]


static func ensure_user_dir() -> void:
	if DirAccess.dir_exists_absolute(USER_MAP_DIR):
		return
	DirAccess.make_dir_recursive_absolute(USER_MAP_DIR)


static func save_user_map(map: Dictionary) -> Dictionary:
	var validation: Dictionary = MapData.validate(map)
	if not validation.ok:
		return {"ok": false, "map": {}, "path": "", "errors": validation.errors}
	ensure_user_dir()
	var id: String = sanitize_id(String(map.get("id", "")))
	if id.is_empty():
		return {"ok": false, "map": {}, "path": "", "errors": ["empty id"]}
	var path: String = user_map_path(id)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "map": {}, "path": path, "errors": ["cannot open for write: %s" % path]}
	f.store_string(JSON.stringify(map, "\t"))
	f.close()
	return {"ok": true, "map": map, "path": path, "errors": []}


static func load_user_map(id: String) -> Dictionary:
	return load_map_path(user_map_path(id))


static func load_map_path(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "map": {}, "path": path, "errors": ["file not found: %s" % path]}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "map": {}, "path": path, "errors": ["cannot open: %s" % path]}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"ok": false, "map": {}, "path": path, "errors": ["json parse failed"]}
	var map: Dictionary = parsed
	# Footprint values arrive as untyped Arrays from JSON; rebuild Vector2s where needed.
	# We don't mutate map.size — validate accepts arrays. Object positions stay arrays too.
	var validation: Dictionary = MapData.validate(map)
	if not validation.ok:
		return {"ok": false, "map": map, "path": path, "errors": validation.errors}
	return {"ok": true, "map": map, "path": path, "errors": []}


static func list_builtin_maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for map: Dictionary in MapCatalogScript.builtin_maps():
		var path: String = String(map.get("path", ""))
		var summary: Dictionary = _summarize(path, "builtin")
		if summary.is_empty():
			continue
		summary["climate"] = String(map.get("climate", ""))
		summary["signature_faction"] = map.get("signature_faction", &"")
		summary["zone"] = String(map.get("zone", ""))
		summary["preview_asset"] = String(map.get("preview_asset", ""))
		out.append(summary)
	return out


static func list_user_maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	ensure_user_dir()
	var dir := DirAccess.open(USER_MAP_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".json"):
			var path: String = "%s/%s" % [USER_MAP_DIR, name]
			var summary: Dictionary = _summarize(path, "user")
			if not summary.is_empty():
				out.append(summary)
		name = dir.get_next()
	dir.list_dir_end()
	return out


static func _summarize(path: String, source: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	var map: Dictionary = parsed
	return {
		"id": String(map.get("id", "")),
		"display_name": String(map.get("display_name", "")),
		"path": path,
		"source": source
	}
