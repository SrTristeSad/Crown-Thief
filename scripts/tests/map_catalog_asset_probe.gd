extends SceneTree

var _failures: PackedStringArray = []
var _map_catalog: GDScript
var _faction_catalog: GDScript
var _map_data: GDScript
var _map_registry: GDScript

const REQUIRED_GLOBAL_ASSETS: Array[StringName] = [
	&"world",
	&"political",
	&"geographical",
	&"terrain",
	&"climate",
	&"trade",
]

const GLOBAL_SVG_VIEWBOX := "viewBox=\"0 0 1000 800\""
const GLOBAL_SVG_YEAR_MARKER := "year 214"
const GLOBAL_SVG_COMPACT_MARKER := "compact"
const GLOBAL_SVG_COAST_PATH_PREFIX := "<path id=\"coast\" d=\""

const REQUIRED_MAP_FIELDS: Array[String] = [
	"id",
	"display_name",
	"role",
	"region_id",
	"climate",
	"signature_faction",
	"zone",
	"size_label",
	"tint",
	"path",
	"preview_asset",
	"asset_set",
]

const EXPECTED_SKIRMISH_MAP_IDS: Array[String] = [
	"forest_crossing",
	"salt_river_bend",
	"daorson_flats",
	"velkun_approach",
	"idrisar_caravan",
	"edorath_cirque",
	"spine_pass",
	"maugrad_outskirts",
]

const EXPECTED_CAPITAL_MAP_IDS: Dictionary = {
	&"ulpian": "ulpian_capital",
	&"daorson": "daorson_warseat",
	&"lothenor": "lothenor_groveheart",
	&"velkun": "velkun_ash_spires",
	&"idrisar": "idrisar_sun_terraces",
	&"edorath": "edorath_holdfast",
	&"skadar": "skadar_foundry",
	&"maugrad": "maugrad_waystone",
}

const REQUIRED_REGION_IDS: Array[StringName] = [
	&"ulpian",
	&"daorson",
	&"lothenor",
	&"velkun",
	&"idrisar",
	&"edorath",
	&"skadar",
	&"maugrad",
	&"vault",
]

const REQUIRED_STRATEGIC_REGION_FIELDS: Array[String] = [
	"id",
	"x",
	"y",
	"name",
	"region",
	"faction",
	"garrison",
	"income",
	"status",
	"flavor",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_map_catalog = load("res://scripts/data/map_catalog.gd")
	_faction_catalog = load("res://scripts/data/faction_catalog.gd")
	_map_data = load("res://scripts/maps/map_data.gd")
	_map_registry = load("res://scripts/maps/map_registry.gd")

	_expect(_map_catalog != null, "MapCatalog loads")
	_expect(_faction_catalog != null, "FactionCatalog loads")
	_expect(_map_data != null, "MapData loads")
	_expect(_map_registry != null, "MapRegistry loads")
	if _map_catalog == null or _faction_catalog == null or _map_data == null or _map_registry == null:
		_finish()
		return

	_expect_global_assets()
	_expect_builtin_maps()
	_expect_asset_palette_props_are_supported()
	_expect_squad_spawn_contract()
	_expect_faction_map_aliases()
	_expect_world_builder_consumes_asset_sets()
	_expect_strategic_regions()
	_expect_asset_readmes()
	_expect_registry_uses_catalog_order()

	_finish()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] map catalog asset probe")
	quit(0)


func _expect_global_assets() -> void:
	var assets: Dictionary = _map_catalog.global_assets()
	var shared_coast_path := ""
	for asset_id: StringName in REQUIRED_GLOBAL_ASSETS:
		_expect(assets.has(asset_id), "global map asset %s is cataloged" % String(asset_id))
		if not assets.has(asset_id):
			continue
		var path: String = String(assets[asset_id])
		_expect(_file_exists(path), "global map asset exists: %s" % path)
		_expect(_file_exists("%s.import" % path), "global map asset has Godot import metadata: %s" % path)
		_expect_import_source_matches("%s.import" % path, path)
		var coast_path: String = _expect_global_svg_conventions(asset_id, path)
		if not coast_path.is_empty():
			if shared_coast_path.is_empty():
				shared_coast_path = coast_path
			else:
				_expect(coast_path == shared_coast_path, "%s global SVG shares the same coast outline" % String(asset_id))


func _expect_global_svg_conventions(asset_id: StringName, path: String) -> String:
	if not path.ends_with(".svg"):
		return ""
	var svg: String = FileAccess.get_file_as_string(path)
	var lower_svg: String = svg.to_lower()
	_expect(svg.contains(GLOBAL_SVG_VIEWBOX), "%s global SVG uses the shared overlay viewBox" % String(asset_id))
	_expect(lower_svg.contains(GLOBAL_SVG_YEAR_MARKER) and lower_svg.contains(GLOBAL_SVG_COMPACT_MARKER),
		"%s global SVG shows Year 214 of the Compact" % String(asset_id))
	var coast_path: String = _extract_coast_path(svg)
	_expect(not coast_path.is_empty(), "%s global SVG exposes the shared coast path id" % String(asset_id))
	return coast_path


func _extract_coast_path(svg: String) -> String:
	var start: int = svg.find(GLOBAL_SVG_COAST_PATH_PREFIX)
	if start < 0:
		return ""
	start += GLOBAL_SVG_COAST_PATH_PREFIX.length()
	var end: int = svg.find("\"", start)
	if end <= start:
		return ""
	return svg.substr(start, end - start)


func _expect_builtin_maps() -> void:
	var maps: Array[Dictionary] = _map_catalog.builtin_maps()
	var skirmish_maps: Array[Dictionary] = _map_catalog.skirmish_maps()
	_expect(skirmish_maps.size() == EXPECTED_SKIRMISH_MAP_IDS.size(), "exactly eight built-in skirmish maps are cataloged")
	_expect(maps.size() >= skirmish_maps.size() + EXPECTED_CAPITAL_MAP_IDS.size(), "built-in map catalog also carries authored capital tactical maps")
	var faction_ids: Array[StringName] = _faction_catalog.faction_ids()
	var seen_ids: Dictionary = {}
	var seen_factions: Dictionary = {}
	var seen_paths: Dictionary = {}
	var seen_preview_assets: Dictionary = {}
	var seen_regions: Dictionary = {}
	var seen_skirmish_maps: Dictionary = {}
	for map: Dictionary in maps:
		for field: String in REQUIRED_MAP_FIELDS:
			_expect(map.has(field), "%s has map field %s" % [String(map.get("id", "<missing>")), field])
		var map_id: String = String(map.get("id", ""))
		var role: String = String(map.get("role", ""))
		var region_id: StringName = StringName(String(map.get("region_id", "")))
		var faction_id: StringName = StringName(String(map.get("signature_faction", "")))
		var path: String = String(map.get("path", ""))
		var preview_asset: String = String(map.get("preview_asset", ""))
		var asset_set: Dictionary = map.get("asset_set", {}) as Dictionary
		_expect(not map_id.is_empty(), "map id is non-empty")
		_expect(role in ["skirmish", "capital"], "%s map role is skirmish or capital" % map_id)
		_expect(not seen_ids.has(map_id), "map id is unique: %s" % map_id)
		seen_ids[map_id] = true
		_expect(region_id != &"", "%s region id is non-empty" % map_id)
		var region_map: Dictionary = _map_catalog.builtin_map_for_region(region_id)
		_expect(faction_ids.has(faction_id), "%s signature faction is canonical" % map_id)
		if role == "skirmish":
			_expect(EXPECTED_SKIRMISH_MAP_IDS.has(map_id), "%s is one of the eight skirmish maps" % map_id)
			_expect(not seen_regions.has(region_id), "%s skirmish region id is unique" % map_id)
			seen_regions[region_id] = true
			seen_factions[faction_id] = true
			seen_skirmish_maps[map_id] = true
		elif EXPECTED_CAPITAL_MAP_IDS.has(region_id):
			_expect(String(EXPECTED_CAPITAL_MAP_IDS[region_id]) == map_id, "%s is the authored capital map for %s" % [map_id, String(region_id)])
			_expect(String(region_map.get("id", "")) == map_id, "%s resolves from capital region id %s" % [map_id, String(region_id)])
		_expect(_valid_hex(String(map.get("tint", ""))), "%s tint is valid hex" % map_id)
		_expect(_file_exists(path), "%s JSON map path exists: %s" % [map_id, path])
		_expect(not seen_paths.has(path), "%s JSON map path is unique" % map_id)
		seen_paths[path] = true
		_expect(_file_exists(preview_asset), "%s preview asset exists: %s" % [map_id, preview_asset])
		_expect(_file_exists("%s.import" % preview_asset), "%s preview asset has Godot import metadata" % map_id)
		_expect_import_source_matches("%s.import" % preview_asset, preview_asset)
		_expect(preview_asset.begins_with("res://maps/previews/"), "%s uses a dedicated tactical preview asset" % map_id)
		_expect(preview_asset.find(map_id) >= 0, "%s preview asset path contains map id" % map_id)
		_expect(not seen_preview_assets.has(preview_asset), "%s preview asset path is unique" % map_id)
		seen_preview_assets[preview_asset] = true
		_expect(not asset_set.is_empty(), "%s has map asset set metadata" % map_id)
		_expect(String(asset_set.get("source", "")) == "code_built_map_world_builder", "%s asset set declares code-built source" % map_id)
		_expect(_valid_hex(String(asset_set.get("ground_color", ""))), "%s asset set ground color is valid hex" % map_id)
		_expect(_valid_hex(String(asset_set.get("sky_color", ""))), "%s asset set sky color is valid hex" % map_id)
		_expect((asset_set.get("props", []) as Array).size() >= 2, "%s asset set has prop palette" % map_id)
		_expect((asset_set.get("landmarks", []) as Array).size() >= 2, "%s asset set has landmark tags" % map_id)
		if _file_exists(path):
			var result: Dictionary = _map_data.validate(_load_json(path))
			_expect(bool(result.ok), "%s map data validates: %s" % [map_id, str(result.get("errors", []))])
			_expect_asset_set_covers_map_props(map_id, path, asset_set)

	for map_id: String in EXPECTED_SKIRMISH_MAP_IDS:
		_expect(seen_skirmish_maps.has(map_id), "skirmish catalog includes %s" % map_id)

	for faction_id: StringName in faction_ids:
		_expect(seen_factions.has(faction_id), "built-in map set covers %s climate/faction" % String(faction_id))
		var faction_map: Dictionary = _map_catalog.builtin_map_for_faction(faction_id)
		_expect(String(faction_map.get("role", "")) == "skirmish", "%s resolves to its skirmish map" % String(faction_id))
		_expect(StringName(String(faction_map.get("signature_faction", ""))) == faction_id, "%s resolves to its built-in map" % String(faction_id))

	for region_id: StringName in REQUIRED_REGION_IDS:
		var region_map: Dictionary = _map_catalog.builtin_map_for_region(region_id)
		_expect(not region_map.is_empty(), "strategic region %s resolves to a tactical map" % String(region_id))
		if EXPECTED_CAPITAL_MAP_IDS.has(region_id):
			_expect(String(region_map.get("id", "")) == String(EXPECTED_CAPITAL_MAP_IDS[region_id]),
				"strategic region %s launches its capital tactical map" % String(region_id))

	_expect_skirmish_ui_maps()


func _expect_skirmish_ui_maps() -> void:
	var ui_maps: Array[Dictionary] = _map_catalog.skirmish_ui_maps()
	_expect(ui_maps.size() == EXPECTED_SKIRMISH_MAP_IDS.size(), "Skirmish setup lists only the eight skirmish maps")
	for map: Dictionary in ui_maps:
		var map_id: String = String(map.get("id", ""))
		_expect(EXPECTED_SKIRMISH_MAP_IDS.has(map_id), "Skirmish setup map list excludes capital-only map %s" % map_id)


func _expect_faction_map_aliases() -> void:
	for pair in [
		[&"kingdom", &"dardanor"],
		[&"argent", &"dardanor"],
		[&"argent_dominion", &"dardanor"],
		[&"horde", &"mirgath"],
		[&"iron", &"mirgath"],
		[&"iron_horde", &"mirgath"],
		[&"verdant_pact", &"verdant"],
		[&"ashen_cult", &"ashen"],
		[&"sandstrider_caliphate", &"sahanar"],
		[&"frostbound_kin", &"granmar"],
		[&"bronzeworks_guild", &"pirust"],
		[&"hollowkin_clans", &"houndar"],
	]:
		var legacy_id: StringName = pair[0]
		var canonical_id: StringName = pair[1]
		var legacy_map: Dictionary = _map_catalog.builtin_map_for_faction(legacy_id)
		var canonical_map: Dictionary = _map_catalog.builtin_map_for_faction(canonical_id)
		_expect(String(legacy_map.get("id", "")) == String(canonical_map.get("id", "")),
			"legacy faction id %s resolves to the %s tactical map" % [String(legacy_id), String(canonical_id)])


func _expect_squad_spawn_contract() -> void:
	var forest: Dictionary = _load_json("res://maps/forest_crossing.json")
	var found_forest_squad: bool = false
	for obj_value in forest.get("objects", []):
		if not (obj_value is Dictionary):
			continue
		var obj: Dictionary = obj_value as Dictionary
		if String(obj.get("type", "")) != "unit":
			continue
		if String(obj.get("id", "")) != "stagrider":
			continue
		found_forest_squad = int(obj.get("count", 0)) == 8 and int(obj.get("group", 0)) == 1 and bool(obj.get("squad", false))
	_expect(found_forest_squad, "forest_crossing squad spawn declares count/group/squad")

	var map_data_source: String = _read_source("res://scripts/maps/map_data.gd")
	for token: String in [
		"MAX_UNIT_SPAWN_COUNT",
		"CONTROL_GROUP_MIN",
		"CONTROL_GROUP_MAX",
		"_validate_unit_spawn_fields",
		"squad unit spawn count must be > 1",
	]:
		_expect(map_data_source.contains(token), "MapData guards unit squad spawn token `%s`" % token)

	var world_builder_source: String = _read_source("res://scripts/maps/map_world_builder.gd")
	for token: String in [
		"_squad_counter = 0",
		"_formation_offset(base_pos, i, count)",
		"u.squad_id = squad_id",
		"Selection.groups[group_idx] = spawned",
	]:
		_expect(world_builder_source.contains(token), "MapWorldBuilder realizes unit squad spawn token `%s`" % token)

	var command_source: String = _read_source("res://scripts/input/command_controller.gd")
	for token: String in [
		"_friendly_squadmates",
		"_expand_squads",
		"BFME-style squad",
	]:
		_expect(command_source.contains(token), "CommandController keeps squad selection token `%s`" % token)


func _expect_asset_set_covers_map_props(map_id: String, path: String, asset_set: Dictionary) -> void:
	var prop_palette: Array = asset_set.get("props", []) as Array
	var map_body: Dictionary = _load_json(path)
	var seen: Dictionary = {}
	for obj_value in map_body.get("objects", []):
		if not (obj_value is Dictionary):
			continue
		var obj: Dictionary = obj_value as Dictionary
		if String(obj.get("type", "")) != "prop":
			continue
		var prop_id: StringName = StringName(String(obj.get("id", "")))
		if seen.has(prop_id):
			continue
		seen[prop_id] = true
		_expect(prop_palette.has(prop_id), "%s asset set props lists map prop %s" % [map_id, String(prop_id)])


func _expect_asset_palette_props_are_supported() -> void:
	var map_data_source: String = _read_source("res://scripts/maps/map_data.gd")
	var world_builder_source: String = _read_source("res://scripts/maps/map_world_builder.gd")
	var supported_prop_ids: PackedStringArray = _source_stringname_array_values(map_data_source, "const PROP_IDS")
	var spawn_prop_body: String = _source_func_body(world_builder_source, "static func _spawn_prop")
	for prop_id: StringName in _asset_palette_prop_ids():
		var prop_name: String = String(prop_id)
		_expect(supported_prop_ids.has(prop_name), "MapData.PROP_IDS supports catalog prop %s" % prop_name)
		_expect(spawn_prop_body.contains("&\"%s\"" % prop_name), "MapWorldBuilder._spawn_prop supports catalog prop %s" % prop_name)


func _asset_palette_prop_ids() -> Array[StringName]:
	var seen: Dictionary = {}
	for map: Dictionary in _map_catalog.builtin_maps():
		var asset_set: Dictionary = map.get("asset_set", {}) as Dictionary
		var prop_values: Array = asset_set.get("props", []) as Array
		for prop_value in prop_values:
			var prop_id: StringName = StringName(String(prop_value))
			seen[prop_id] = true
	var prop_ids: Array[StringName] = []
	for key in seen.keys():
		prop_ids.append(StringName(String(key)))
	prop_ids.sort()
	return prop_ids


func _expect_strategic_regions() -> void:
	var regions: Array[Dictionary] = _map_catalog.strategic_regions()
	var faction_ids: Array[StringName] = _faction_catalog.faction_ids()
	_expect(regions.size() == REQUIRED_REGION_IDS.size(), "strategic region catalog covers the eight capitals plus Vault")
	var seen_regions: Dictionary = {}
	for region: Dictionary in regions:
		for field: String in REQUIRED_STRATEGIC_REGION_FIELDS:
			_expect(region.has(field), "%s has strategic region field %s" % [String(region.get("id", "<missing>")), field])
		var region_id: StringName = StringName(String(region.get("id", "")))
		var faction_id: StringName = _faction_catalog.normalize_faction_id(StringName(String(region.get("faction", ""))))
		_expect(REQUIRED_REGION_IDS.has(region_id), "%s is a required strategic region id" % String(region_id))
		_expect(not seen_regions.has(region_id), "%s strategic region id is unique" % String(region_id))
		seen_regions[region_id] = true
		_expect(float(region.get("x", -1.0)) >= 0.0 and float(region.get("x", -1.0)) <= 1.0, "%s strategic x is normalized" % String(region_id))
		_expect(float(region.get("y", -1.0)) >= 0.0 and float(region.get("y", -1.0)) <= 1.0, "%s strategic y is normalized" % String(region_id))
		_expect(int(region.get("garrison", -1)) >= 0, "%s strategic garrison is non-negative" % String(region_id))
		_expect(int(region.get("income", -1)) >= 0, "%s strategic income is non-negative" % String(region_id))
		_expect(not String(region.get("status", "")).is_empty(), "%s strategic status is authored" % String(region_id))
		_expect(not String(region.get("flavor", "")).is_empty(), "%s strategic flavor is authored" % String(region_id))
		var region_map: Dictionary = _map_catalog.builtin_map_for_region(region_id)
		_expect(not region_map.is_empty(), "%s strategic region resolves to a tactical map" % String(region_id))
		if region_id == &"vault":
			_expect(faction_id == &"", "Vault strategic region is unaligned")
			_expect(String(region.get("name", "")).find("Vault") >= 0, "Vault strategic region names the Vault")
		else:
			_expect(faction_ids.has(faction_id), "%s strategic region uses a canonical faction" % String(region_id))
			var faction: Dictionary = _faction_catalog.faction(faction_id)
			_expect(String(region.get("name", "")) == String(faction.get("capital", "")),
				"%s strategic region uses the renamed faction capital" % String(region_id))
			_expect(StringName(String(region_map.get("signature_faction", ""))) == faction_id,
				"%s tactical map signature faction matches its strategic capital" % String(region_id))

	for region_id: StringName in REQUIRED_REGION_IDS:
		_expect(seen_regions.has(region_id), "strategic region catalog includes %s" % String(region_id))


func _expect_world_builder_consumes_asset_sets() -> void:
	var source: String = _read_source("res://scripts/maps/map_world_builder.gd")
	for token: String in [
		"MapCatalogScript.builtin_map",
		"catalog_entry.get(\"asset_set\", {})",
		"asset_set.get(\"sky_color\"",
		"asset_set.get(\"ambient_color\"",
		"asset_set.get(\"ground_color\"",
		"ground.get(\"base_color\", ground_fallback)",
		"\"asset_set\": asset_set.duplicate(true)",
		"\"map_asset_status\": String(asset_set.get(\"source\", \"code_built_map_world_builder\"))",
		"static func build_match_environment",
		"_spawn_objects(parent, map, ctx, false)",
	]:
		_expect(source.contains(token), "MapWorldBuilder consumes catalog asset-set token `%s`" % token)


func _expect_asset_readmes() -> void:
	var global_readme: String = _read_source("res://maps/global/README.md")
	var preview_readme: String = _read_source("res://maps/previews/README.md")
	_expect(not global_readme.is_empty(), "global map README is readable")
	_expect(not preview_readme.is_empty(), "tactical preview README is readable")

	var global_assets: Dictionary = _map_catalog.global_assets()
	for asset_id: StringName in REQUIRED_GLOBAL_ASSETS:
		var asset_path: String = String(global_assets.get(asset_id, ""))
		var file_name: String = asset_path.get_file()
		_expect(global_readme.contains("`%s`" % file_name), "global map README lists %s" % file_name)

	for map: Dictionary in _map_catalog.builtin_maps():
		var preview_file: String = String(map.get("preview_asset", "")).get_file()
		var display_name: String = String(map.get("display_name", ""))
		_expect(preview_readme.contains("`%s`" % preview_file), "preview README lists %s" % preview_file)
		_expect(preview_readme.contains(display_name), "preview README names %s" % display_name)


func _expect_registry_uses_catalog_order() -> void:
	var catalog_ids: PackedStringArray = _map_catalog.map_ids()
	var registry_maps: Array[Dictionary] = _map_registry.list_builtin_maps()
	_expect(registry_maps.size() == catalog_ids.size(), "MapRegistry exposes every cataloged built-in map")
	for i in range(min(registry_maps.size(), catalog_ids.size())):
		_expect(String(registry_maps[i].get("id", "")) == catalog_ids[i], "MapRegistry built-in order follows MapCatalog at %d" % i)


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source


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
	var next_func: int = source.find("\n\nstatic func ", start + marker.length())
	if next_func < 0:
		return source.substr(start)
	return source.substr(start, next_func - start)


func _file_exists(path: String) -> bool:
	return not path.is_empty() and FileAccess.file_exists(path)


func _expect_import_source_matches(import_path: String, source_path: String) -> void:
	if not _file_exists(import_path):
		return
	var text: String = _read_source(import_path)
	_expect(text.contains("source_file=\"%s\"" % source_path), "%s source_file points at %s" % [import_path, source_path])
	_expect(_file_exists(source_path), "%s import source exists" % import_path)


func _valid_hex(value: String) -> bool:
	if value.length() != 7 or not value.begins_with("#"):
		return false
	for i in range(1, value.length()):
		var c: String = value.substr(i, 1).to_lower()
		if not ((c >= "0" and c <= "9") or (c >= "a" and c <= "f")):
			return false
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
