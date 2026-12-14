extends SceneTree

var _failures: PackedStringArray = []
var _asset_catalog: GDScript
var _faction_catalog: GDScript
var _map_catalog: GDScript

const EXPECTED_CAPITALS := {
	&"dardanor": "Ulpian",
	&"mirgath": "Daorson",
	&"verdant": "Lothenor",
	&"ashen": "Velkun",
	&"sahanar": "Idrisar",
	&"granmar": "Edorath",
	&"pirust": "Skadar",
	&"houndar": "Maugrad",
}

const REQUIRED_FIELDS: Array[String] = [
	"id",
	"display_name",
	"capital",
	"field",
	"charge",
	"accent",
	"glyph",
	"silhouette_profile",
	"silhouette_marker",
	"producer_marker",
	"banner_asset",
	"asset_status",
	"map_id",
	"map_path",
	"preview_asset",
	"climate",
	"map_asset_set",
	"capital_map_id",
	"capital_map_path",
	"capital_preview_asset",
	"capital_climate",
	"capital_map_asset_set",
	"material_tags",
	"map_dressing",
	"audio_asset_status",
]

const LEGACY_PATH_TOKENS: Array[String] = [
	"argent",
	"iron_horde",
	"verdant_pact",
	"ashen_cult",
	"sandstrider",
	"frostbound",
	"bronzeworks",
	"hollowkin",
	"kingdom",
	"horde",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_asset_catalog = load("res://scripts/data/faction_asset_catalog.gd")
	_faction_catalog = load("res://scripts/data/faction_catalog.gd")
	_map_catalog = load("res://scripts/data/map_catalog.gd")
	_expect(_asset_catalog != null, "FactionAssetCatalog loads")
	_expect(_faction_catalog != null, "FactionCatalog loads")
	_expect(_map_catalog != null, "MapCatalog loads")
	if _asset_catalog == null or _faction_catalog == null or _map_catalog == null:
		_finish()
		return

	_expect_asset_entries()
	_expect_asset_readme()
	_expect_alias_resolution()
	_finish()


func _expect_asset_entries() -> void:
	var faction_ids: Array[StringName] = _faction_catalog.faction_ids()
	var entries: Array[Dictionary] = _asset_catalog.asset_entries()
	_expect(entries.size() == faction_ids.size(), "one faction asset entry exists per canonical faction")

	var seen_paths: Dictionary = {}
	for fid: StringName in faction_ids:
		var entry: Dictionary = _asset_catalog.asset_for_faction(fid)
		var faction: Dictionary = _faction_catalog.faction(fid)
		var map: Dictionary = _map_catalog.builtin_map_for_faction(fid)
		var capital_map: Dictionary = _map_catalog.capital_map_for_faction(fid)
		_expect(not entry.is_empty(), "%s asset profile exists" % String(fid))
		if entry.is_empty():
			continue
		for field: String in REQUIRED_FIELDS:
			_expect(entry.has(field), "%s asset profile has %s" % [String(fid), field])
		_expect(StringName(entry.id) == fid, "%s asset profile id is canonical" % String(fid))
		_expect(String(entry.display_name) == String(faction.display_name), "%s asset display follows FactionCatalog" % String(fid))
		_expect(String(entry.capital) == String(EXPECTED_CAPITALS[fid]), "%s asset capital is renamed" % String(fid))
		_expect(String(entry.capital) == String(faction.capital), "%s asset capital follows FactionCatalog" % String(fid))
		_expect(String(entry.map_id) == String(map.id), "%s asset profile links the faction tactical map" % String(fid))
		_expect(String(entry.map_path) == String(map.path), "%s asset profile links the map JSON" % String(fid))
		_expect(String(entry.preview_asset) == String(map.preview_asset), "%s asset profile links the map preview" % String(fid))
		_expect(String(entry.climate) == String(map.climate), "%s asset profile links the map climate" % String(fid))
		_expect_map_asset_set(fid, entry, map)
		_expect(not capital_map.is_empty(), "%s asset profile resolves a capital tactical map" % String(fid))
		_expect(String(capital_map.get("role", "")) == "capital", "%s capital tactical map has capital role" % String(fid))
		_expect(StringName(String(capital_map.get("signature_faction", ""))) == fid, "%s capital tactical map signature faction is canonical" % String(fid))
		_expect(String(entry.capital_map_id) == String(capital_map.id), "%s asset profile links the capital tactical map" % String(fid))
		_expect(String(entry.capital_map_path) == String(capital_map.path), "%s asset profile links the capital map JSON" % String(fid))
		_expect(String(entry.capital_preview_asset) == String(capital_map.preview_asset), "%s asset profile links the capital map preview" % String(fid))
		_expect(String(entry.capital_climate) == String(capital_map.climate), "%s asset profile links the capital map climate" % String(fid))
		_expect_capital_map_asset_set(fid, entry, capital_map)
		_expect((entry.material_tags as Array).size() >= 3, "%s has at least three material tags" % String(fid))
		_expect((entry.map_dressing as Array).size() >= 3, "%s has at least three map dressing tags" % String(fid))
		_expect(String(entry.asset_status) == "generated_source_vector", "%s banner asset is tracked as generated source vector" % String(fid))
		_expect(String(entry.audio_asset_status) == "code_built_preview", "%s audio status stays explicit" % String(fid))

		var banner_path: String = String(entry.banner_asset)
		_expect(banner_path.begins_with("res://assets/factions/%s/" % String(fid)), "%s banner path is under canonical faction directory" % String(fid))
		_expect(_file_exists(banner_path), "%s generated banner source exists: %s" % [String(fid), banner_path])
		_expect(_file_exists("%s.import" % banner_path), "%s generated banner import metadata exists" % String(fid))
		_expect_import_source_matches("%s.import" % banner_path, banner_path)
		_expect(_file_exists(String(entry.capital_map_path)), "%s capital map JSON exists: %s" % [String(fid), String(entry.capital_map_path)])
		_expect(_file_exists(String(entry.capital_preview_asset)), "%s capital map preview exists: %s" % [String(fid), String(entry.capital_preview_asset)])
		_expect(_file_exists("%s.import" % String(entry.capital_preview_asset)), "%s capital map preview import metadata exists" % String(fid))
		_expect_import_source_matches("%s.import" % String(entry.capital_preview_asset), String(entry.capital_preview_asset))
		_expect(not seen_paths.has(banner_path), "%s banner source path is unique" % String(fid))
		seen_paths[banner_path] = true
		for token: String in LEGACY_PATH_TOKENS:
			_expect(banner_path.find(token) == -1, "%s banner path has no legacy token %s" % [String(fid), token])
			_expect(String(entry.capital_map_path).find(token) == -1, "%s capital map path has no legacy token %s" % [String(fid), token])
			_expect(String(entry.capital_preview_asset).find(token) == -1, "%s capital preview path has no legacy token %s" % [String(fid), token])
		if _file_exists(banner_path):
			_expect_svg_markers(fid, banner_path)


func _expect_asset_readme() -> void:
	var readme: String = _read_source("res://assets/factions/README.md")
	_expect(not readme.is_empty(), "faction asset README is readable")
	for group_id: String in _asset_catalog.required_svg_groups():
		_expect(readme.contains("`%s`" % group_id), "faction asset README documents SVG group %s" % group_id)

	for fid: StringName in _faction_catalog.faction_ids():
		var entry: Dictionary = _asset_catalog.asset_for_faction(fid)
		var banner_path: String = String(entry.get("banner_asset", "")).replace("res://", "")
		var capital_map_path: String = String(entry.get("capital_map_path", "")).replace("res://", "")
		var capital_preview_path: String = String(entry.get("capital_preview_asset", "")).replace("res://", "")
		_expect(readme.contains("`%s`" % String(fid)), "faction asset README lists %s" % String(fid))
		_expect(readme.contains(String(entry.get("capital", ""))), "faction asset README lists %s capital" % String(fid))
		_expect(readme.contains("`%s`" % banner_path), "faction asset README lists %s banner path" % String(fid))
		_expect(readme.contains("`%s`" % capital_map_path), "faction asset README lists %s capital map path" % String(fid))
		_expect(readme.contains("`%s`" % capital_preview_path), "faction asset README lists %s capital preview path" % String(fid))


func _expect_map_asset_set(fid: StringName, entry: Dictionary, map: Dictionary) -> void:
	var entry_set: Dictionary = entry.get("map_asset_set", {}) as Dictionary
	var map_set: Dictionary = map.get("asset_set", {}) as Dictionary
	_expect(not entry_set.is_empty(), "%s asset profile carries its tactical map asset set" % String(fid))
	_expect(String(entry_set.get("source", "")) == String(map_set.get("source", "")),
		"%s asset set source follows MapCatalog" % String(fid))
	for field: String in ["ground_color", "sky_color", "ambient_color"]:
		_expect(String(entry_set.get(field, "")) == String(map_set.get(field, "")),
			"%s asset set %s follows MapCatalog" % [String(fid), field])
	_expect((entry_set.get("props", []) as Array) == (map_set.get("props", []) as Array),
		"%s asset set prop palette follows MapCatalog" % String(fid))
	_expect((entry_set.get("landmarks", []) as Array) == (map_set.get("landmarks", []) as Array),
		"%s asset set landmarks follow MapCatalog" % String(fid))


func _expect_capital_map_asset_set(fid: StringName, entry: Dictionary, capital_map: Dictionary) -> void:
	var entry_set: Dictionary = entry.get("capital_map_asset_set", {}) as Dictionary
	var map_set: Dictionary = capital_map.get("asset_set", {}) as Dictionary
	_expect(not entry_set.is_empty(), "%s asset profile carries its capital map asset set" % String(fid))
	_expect(String(entry_set.get("source", "")) == String(map_set.get("source", "")),
		"%s capital asset set source follows MapCatalog" % String(fid))
	for field: String in ["ground_color", "sky_color", "ambient_color"]:
		_expect(String(entry_set.get(field, "")) == String(map_set.get(field, "")),
			"%s capital asset set %s follows MapCatalog" % [String(fid), field])
	_expect((entry_set.get("props", []) as Array) == (map_set.get("props", []) as Array),
		"%s capital asset set prop palette follows MapCatalog" % String(fid))
	_expect((entry_set.get("landmarks", []) as Array) == (map_set.get("landmarks", []) as Array),
		"%s capital asset set landmarks follow MapCatalog" % String(fid))


func _expect_svg_markers(fid: StringName, banner_path: String) -> void:
	var svg: String = FileAccess.get_file_as_string(banner_path)
	for group_id: String in _asset_catalog.required_svg_groups():
		_expect(svg.find("id=\"%s\"" % group_id) != -1, "%s SVG contains group id %s" % [String(fid), group_id])
	_expect(svg.find(String(EXPECTED_CAPITALS[fid])) != -1, "%s SVG contains renamed capital" % String(fid))


func _expect_alias_resolution() -> void:
	for pair in [
		[&"kingdom", &"dardanor"],
		[&"horde", &"mirgath"],
		[&"sandstrider_caliphate", &"sahanar"],
		[&"frostbound_kin", &"granmar"],
		[&"bronzeworks_guild", &"pirust"],
		[&"hollowkin_clans", &"houndar"],
	]:
		var legacy: StringName = pair[0]
		var canonical: StringName = pair[1]
		var entry: Dictionary = _asset_catalog.asset_for_faction(legacy)
		var canonical_entry: Dictionary = _asset_catalog.asset_for_faction(canonical)
		_expect(StringName(entry.get("id", &"")) == canonical, "%s asset profile resolves to %s" % [String(legacy), String(canonical)])
		_expect(String(entry.get("capital_map_id", "")) == String(canonical_entry.get("capital_map_id", "")),
			"%s asset profile resolves to %s capital tactical map" % [String(legacy), String(canonical)])
		_expect(String(entry.get("capital_preview_asset", "")) == String(canonical_entry.get("capital_preview_asset", "")),
			"%s asset profile resolves to %s capital preview asset" % [String(legacy), String(canonical)])


func _file_exists(path: String) -> bool:
	return not path.is_empty() and FileAccess.file_exists(path)


func _expect_import_source_matches(import_path: String, source_path: String) -> void:
	if not _file_exists(import_path):
		return
	var text: String = _read_source(import_path)
	_expect(text.contains("source_file=\"%s\"" % source_path), "%s source_file points at %s" % [import_path, source_path])
	_expect(_file_exists(source_path), "%s import source exists" % import_path)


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
	print("[PASS] faction asset catalog probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
