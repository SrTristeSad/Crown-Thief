extends RefCounted
class_name MapCatalog
## Canonical map and map-asset catalog.
##
## Menus should list maps from here. Runtime loading still goes through
## MapRegistry/MapData so JSON validation remains the gate before play.

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

const GLOBAL_MAP_ASSETS := {
	&"world": "res://maps/global/world.png",
	&"political": "res://maps/global/political.svg",
	&"geographical": "res://maps/global/geographical.svg",
	&"terrain": "res://maps/global/terrain.svg",
	&"climate": "res://maps/global/climate.svg",
	&"trade": "res://maps/global/trade.svg",
}

const MAP_ASSET_SETS := {
	&"forest": {
		"source": "code_built_map_world_builder",
		"ground_color": "#526b47",
		"sky_color": "#8fb7d4",
		"ambient_color": "#a7c49a",
		"props": [&"tree", &"rock", &"ground_patch", &"bush", &"water_pool"],
		"landmarks": [&"root_bridge", &"old_growth", &"amber_waymark"],
	},
	&"oceanic": {
		"source": "code_built_map_world_builder",
		"ground_color": "#4a6a58",
		"sky_color": "#8caed1",
		"ambient_color": "#b0c8d8",
		"props": [&"tree", &"rock", &"ground_patch", &"bush", &"ruins_column", &"water_pool", &"ulpian_castle"],
		"landmarks": [&"salt_river", &"basalt_quay", &"council_road"],
	},
	&"marsh": {
		"source": "code_built_map_world_builder",
		"ground_color": "#4a573b",
		"sky_color": "#7c8b7a",
		"ambient_color": "#8a8f72",
		"props": [&"tree", &"rock", &"ground_patch", &"water_pool", &"dead_tree", &"bone_pile", &"totem_post", &"daorson_keep"],
		"landmarks": [&"flood_stake", &"reed_mire", &"bone_rack"],
	},
	&"ash": {
		"source": "code_built_map_world_builder",
		"ground_color": "#51434a",
		"sky_color": "#8a7782",
		"ambient_color": "#7c6872",
		"props": [&"rock", &"ground_patch", &"tree", &"dead_tree", &"lava_pool", &"ruins_column"],
		"landmarks": [&"ash_drift", &"bone_lamp", &"bell_post"],
	},
	&"desert": {
		"source": "code_built_map_world_builder",
		"ground_color": "#94713d",
		"sky_color": "#c2a46e",
		"ambient_color": "#d0ad6f",
		"props": [&"rock", &"ground_patch", &"tree", &"cactus", &"dune", &"palm_tree", &"ruins_column", &"water_pool"],
		"landmarks": [&"oasis_wall", &"caravan_post", &"sun_disc"],
	},
	&"glacier": {
		"source": "code_built_map_world_builder",
		"ground_color": "#a8b0b8",
		"sky_color": "#b7c5d1",
		"ambient_color": "#c6d0d6",
		"props": [&"rock", &"ground_patch", &"tree", &"pine_tree", &"snow_patch"],
		"landmarks": [&"standing_stone", &"ice_shelf", &"runic_cairn"],
	},
	&"alpine": {
		"source": "code_built_map_world_builder",
		"ground_color": "#6a6258",
		"sky_color": "#9aa9b3",
		"ambient_color": "#a7aaa8",
		"props": [&"rock", &"ground_patch", &"tree", &"pine_tree", &"brass_pipe"],
		"landmarks": [&"spine_cliff", &"brass_pipe", &"calibration_stone"],
	},
	&"lowland": {
		"source": "code_built_map_world_builder",
		"ground_color": "#5a4a32",
		"sky_color": "#9ca678",
		"ambient_color": "#a69670",
		"props": [&"tree", &"rock", &"ground_patch", &"bush", &"bone_pile", &"totem_post"],
		"landmarks": [&"neutral_waystone", &"spring_hollow", &"clan_totem"],
	},
}

const REGION_MAP_IDS := {
	&"ulpian": "ulpian_capital",
	&"daorson": "daorson_warseat",
	&"lothenor": "lothenor_groveheart",
	&"velkun": "velkun_ash_spires",
	&"idrisar": "idrisar_sun_terraces",
	&"edorath": "edorath_holdfast",
	&"skadar": "skadar_foundry",
	&"maugrad": "maugrad_waystone",
	&"vault": "forest_crossing",
}

const FACTION_MAP_IDS := {
	&"dardanor": "salt_river_bend",
	&"mirgath": "daorson_flats",
	&"verdant": "forest_crossing",
	&"ashen": "velkun_approach",
	&"sahanar": "idrisar_caravan",
	&"granmar": "edorath_cirque",
	&"pirust": "spine_pass",
	&"houndar": "maugrad_outskirts",
}

const STRATEGIC_REGIONS: Array[Dictionary] = [
	{
		"id": &"edorath",
		"x": 0.18,
		"y": 0.20,
		"name": "Edorath",
		"region": "Frosthold Expanses",
		"faction": &"granmar",
		"garrison": 240,
		"income": 80,
		"status": "neutral",
		"flavor": "Glacial fastness. Runebearer holdings. Ice locks the keeps in place for half the year.",
	},
	{
		"id": &"ulpian",
		"x": 0.21,
		"y": 0.45,
		"name": "Ulpian",
		"region": "Windward Coast",
		"faction": &"dardanor",
		"garrison": 360,
		"income": 120,
		"status": "ally",
		"flavor": "Council seat of Dardanor. Templar barracks ring the cobalt keep.",
	},
	{
		"id": &"lothenor",
		"x": 0.62,
		"y": 0.27,
		"name": "Lothenor",
		"region": "Evergreen Realm",
		"faction": &"verdant",
		"garrison": 280,
		"income": 95,
		"status": "neutral",
		"flavor": "Living oak grown into a fortress. Grove-wardens watch every approach.",
	},
	{
		"id": &"skadar",
		"x": 0.86,
		"y": 0.50,
		"name": "Skadar",
		"region": "Spine Range",
		"faction": &"pirust",
		"garrison": 220,
		"income": 140,
		"status": "ally",
		"flavor": "Foundry-city carved into the ridgeline. Brass Sentries stand a perfect circle round the works.",
	},
	{
		"id": &"vault",
		"x": 0.67,
		"y": 0.49,
		"name": "Vault of the Old Crown",
		"region": "Heartland Hills",
		"faction": &"",
		"garrison": 60,
		"income": 0,
		"status": "vault",
		"flavor": "Sealed for two hundred and thirty years. The Compact's spine. Whatever opens the Vault rewrites the year.",
	},
	{
		"id": &"daorson",
		"x": 0.39,
		"y": 0.61,
		"name": "Daorson",
		"region": "Mirewoods edge",
		"faction": &"mirgath",
		"garrison": 320,
		"income": 70,
		"status": "hostile",
		"flavor": "Throng-city of Mirgath. Half-built, half-flooded, never finished.",
	},
	{
		"id": &"maugrad",
		"x": 0.52,
		"y": 0.69,
		"name": "Maugrad",
		"region": "Ashfall edge",
		"faction": &"houndar",
		"garrison": 200,
		"income": 50,
		"status": "hostile",
		"flavor": "Ruined since the Eight Wars. Houndar clans still gather here; the markets simply moved underground.",
	},
	{
		"id": &"velkun",
		"x": 0.51,
		"y": 0.79,
		"name": "Velkun",
		"region": "Ashfall Wastes",
		"faction": &"ashen",
		"garrison": 180,
		"income": 60,
		"status": "hostile",
		"flavor": "Bell-spires through the ash. Cinder-priests count the dead as census.",
	},
	{
		"id": &"idrisar",
		"x": 0.84,
		"y": 0.66,
		"name": "Idrisar",
		"region": "Sunscorched Dunes",
		"faction": &"sahanar",
		"garrison": 260,
		"income": 160,
		"status": "ally",
		"flavor": "Pale terraces above the dunes. Caravans stop only here, and only to change camels.",
	},
]

const BUILTIN_MAPS: Array[Dictionary] = [
	{
		"id": "forest_crossing",
		"display_name": "Forest Crossing",
		"role": "skirmish",
		"region_id": &"lothenor",
		"climate": "forest",
		"signature_faction": &"verdant",
		"zone": "Eastern forest",
		"size_label": "Medium 2P",
		"tint": "#3a5a2a",
		"path": "res://maps/forest_crossing.json",
		"preview_asset": "res://maps/previews/forest_crossing.svg",
		"asset_set": MAP_ASSET_SETS[&"forest"],
	},
	{
		"id": "lothenor_groveheart",
		"display_name": "Lothenor, Groveheart of the Verdant",
		"role": "capital",
		"region_id": &"lothenor",
		"climate": "forest",
		"signature_faction": &"verdant",
		"zone": "Capital grove",
		"size_label": "Large 2P",
		"tint": "#3f6b36",
		"path": "res://maps/lothenor_groveheart.json",
		"preview_asset": "res://maps/previews/lothenor_groveheart.svg",
		"asset_set": MAP_ASSET_SETS[&"forest"],
	},
	{
		"id": "salt_river_bend",
		"display_name": "Salt River Bend",
		"role": "skirmish",
		"region_id": &"ulpian",
		"climate": "oceanic",
		"signature_faction": &"dardanor",
		"zone": "Coastal estuary",
		"size_label": "Large 2P",
		"tint": "#4a6a8a",
		"path": "res://maps/salt_river_bend.json",
		"preview_asset": "res://maps/previews/salt_river_bend.svg",
		"asset_set": MAP_ASSET_SETS[&"oceanic"],
	},
	{
		"id": "ulpian_capital",
		"display_name": "Ulpian, Capital of the Dardanor",
		"role": "capital",
		"region_id": &"ulpian",
		"climate": "oceanic",
		"signature_faction": &"dardanor",
		"zone": "Capital citadel",
		"size_label": "Large 2P",
		"tint": "#3b6db4",
		"path": "res://maps/ulpian_capital.json",
		"preview_asset": "res://maps/previews/ulpian_capital.svg",
		"asset_set": MAP_ASSET_SETS[&"oceanic"],
	},
	{
		"id": "daorson_flats",
		"display_name": "Daorson Flats",
		"role": "skirmish",
		"region_id": &"daorson",
		"climate": "marsh",
		"signature_faction": &"mirgath",
		"zone": "Mirewoods edge",
		"size_label": "Medium 2P",
		"tint": "#4a5a3a",
		"path": "res://maps/daorson_flats.json",
		"preview_asset": "res://maps/previews/daorson_flats.svg",
		"asset_set": MAP_ASSET_SETS[&"marsh"],
	},
	{
		"id": "daorson_warseat",
		"display_name": "Daorson, War-Seat of the Mirgath",
		"role": "capital",
		"region_id": &"daorson",
		"climate": "marsh",
		"signature_faction": &"mirgath",
		"zone": "Capital hummock",
		"size_label": "Large 2P",
		"tint": "#a13b29",
		"path": "res://maps/daorson_warseat.json",
		"preview_asset": "res://maps/previews/daorson_warseat.svg",
		"asset_set": MAP_ASSET_SETS[&"marsh"],
	},
	{
		"id": "velkun_approach",
		"display_name": "Velkun Approach",
		"role": "skirmish",
		"region_id": &"velkun",
		"climate": "ash",
		"signature_faction": &"ashen",
		"zone": "Ash plain",
		"size_label": "Medium 2P",
		"tint": "#5a3a4a",
		"path": "res://maps/velkun_approach.json",
		"preview_asset": "res://maps/previews/velkun_approach.svg",
		"asset_set": MAP_ASSET_SETS[&"ash"],
	},
	{
		"id": "velkun_ash_spires",
		"display_name": "Velkun, Ash-Spire of the Ashen",
		"role": "capital",
		"region_id": &"velkun",
		"climate": "ash",
		"signature_faction": &"ashen",
		"zone": "Capital ash spires",
		"size_label": "Large 2P",
		"tint": "#6f3d4f",
		"path": "res://maps/velkun_ash_spires.json",
		"preview_asset": "res://maps/previews/velkun_ash_spires.svg",
		"asset_set": MAP_ASSET_SETS[&"ash"],
	},
	{
		"id": "idrisar_caravan",
		"display_name": "Idrisar Caravan",
		"role": "skirmish",
		"region_id": &"idrisar",
		"climate": "desert",
		"signature_faction": &"sahanar",
		"zone": "Desert dunes",
		"size_label": "Large 2P",
		"tint": "#b88a3e",
		"path": "res://maps/idrisar_caravan.json",
		"preview_asset": "res://maps/previews/idrisar_caravan.svg",
		"asset_set": MAP_ASSET_SETS[&"desert"],
	},
	{
		"id": "idrisar_sun_terraces",
		"display_name": "Idrisar, Sun Terraces of Sahanar",
		"role": "capital",
		"region_id": &"idrisar",
		"climate": "desert",
		"signature_faction": &"sahanar",
		"zone": "Capital terraces",
		"size_label": "Large 2P",
		"tint": "#c49a48",
		"path": "res://maps/idrisar_sun_terraces.json",
		"preview_asset": "res://maps/previews/idrisar_sun_terraces.svg",
		"asset_set": MAP_ASSET_SETS[&"desert"],
	},
	{
		"id": "edorath_cirque",
		"display_name": "Edorath Cirque",
		"role": "skirmish",
		"region_id": &"edorath",
		"climate": "glacier",
		"signature_faction": &"granmar",
		"zone": "Glacial cirque",
		"size_label": "Small 2P",
		"tint": "#a8b0b8",
		"path": "res://maps/edorath_cirque.json",
		"preview_asset": "res://maps/previews/edorath_cirque.svg",
		"asset_set": MAP_ASSET_SETS[&"glacier"],
	},
	{
		"id": "edorath_holdfast",
		"display_name": "Edorath, Holdfast of Granmar",
		"role": "capital",
		"region_id": &"edorath",
		"climate": "glacier",
		"signature_faction": &"granmar",
		"zone": "Capital holdfast",
		"size_label": "Large 2P",
		"tint": "#9fb2bd",
		"path": "res://maps/edorath_holdfast.json",
		"preview_asset": "res://maps/previews/edorath_holdfast.svg",
		"asset_set": MAP_ASSET_SETS[&"glacier"],
	},
	{
		"id": "spine_pass",
		"display_name": "Spine Pass",
		"role": "skirmish",
		"region_id": &"skadar",
		"climate": "alpine",
		"signature_faction": &"pirust",
		"zone": "Alpine ridge",
		"size_label": "Small 2P",
		"tint": "#6a6258",
		"path": "res://maps/spine_pass.json",
		"preview_asset": "res://maps/previews/spine_pass.svg",
		"asset_set": MAP_ASSET_SETS[&"alpine"],
	},
	{
		"id": "skadar_foundry",
		"display_name": "Skadar, Foundry-City of Pirust",
		"role": "capital",
		"region_id": &"skadar",
		"climate": "alpine",
		"signature_faction": &"pirust",
		"zone": "Capital foundry",
		"size_label": "Large 2P",
		"tint": "#6a6258",
		"path": "res://maps/skadar_foundry.json",
		"preview_asset": "res://maps/previews/skadar_foundry.svg",
		"asset_set": MAP_ASSET_SETS[&"alpine"],
	},
	{
		"id": "maugrad_outskirts",
		"display_name": "Maugrad Outskirts",
		"role": "skirmish",
		"region_id": &"maugrad",
		"climate": "lowland",
		"signature_faction": &"houndar",
		"zone": "Interior wild",
		"size_label": "Medium 2P",
		"tint": "#5a4a32",
		"path": "res://maps/maugrad_outskirts.json",
		"preview_asset": "res://maps/previews/maugrad_outskirts.svg",
		"asset_set": MAP_ASSET_SETS[&"lowland"],
	},
	{
		"id": "maugrad_waystone",
		"display_name": "Maugrad, Waystone of the Houndar",
		"role": "capital",
		"region_id": &"maugrad",
		"climate": "lowland",
		"signature_faction": &"houndar",
		"zone": "Meeting waystone",
		"size_label": "Large 2P",
		"tint": "#7a4a2a",
		"path": "res://maps/maugrad_waystone.json",
		"preview_asset": "res://maps/previews/maugrad_waystone.svg",
		"asset_set": MAP_ASSET_SETS[&"lowland"],
	},
]


static func global_assets() -> Dictionary:
	return GLOBAL_MAP_ASSETS.duplicate(true)


static func builtin_maps() -> Array[Dictionary]:
	return BUILTIN_MAPS.duplicate(true)


static func skirmish_maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for map: Dictionary in BUILTIN_MAPS:
		if String(map.get("role", "")) == "skirmish":
			out.append(map.duplicate(true))
	return out


static func strategic_regions() -> Array[Dictionary]:
	return STRATEGIC_REGIONS.duplicate(true)


static func strategic_region(region_id: StringName) -> Dictionary:
	for region: Dictionary in STRATEGIC_REGIONS:
		if StringName(String(region.id)) == region_id:
			return region.duplicate(true)
	return {}


static func skirmish_ui_maps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for map: Dictionary in skirmish_maps():
		var entry: Dictionary = map.duplicate(true)
		entry["name"] = String(map.display_name)
		entry["size"] = String(map.size_label)
		entry["sig"] = String(map.signature_faction).capitalize()
		entry["flag"] = false
		out.append(entry)
	return out


static func builtin_map(id: String) -> Dictionary:
	for map: Dictionary in BUILTIN_MAPS:
		if String(map.id) == id:
			return map.duplicate(true)
	return {}


static func builtin_map_for_region(region_id: StringName) -> Dictionary:
	var map_id: String = String(REGION_MAP_IDS.get(region_id, ""))
	if map_id.is_empty():
		return {}
	return builtin_map(map_id)


static func builtin_map_for_faction(faction_id: StringName) -> Dictionary:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	var map_id: String = String(FACTION_MAP_IDS.get(normalized, ""))
	if map_id.is_empty():
		return {}
	return builtin_map(map_id)


static func capital_map_for_faction(faction_id: StringName) -> Dictionary:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	for region: Dictionary in STRATEGIC_REGIONS:
		if StringName(String(region.get("faction", ""))) != normalized:
			continue
		return builtin_map_for_region(StringName(String(region.get("id", ""))))
	return {}


static func builtin_map_path(id: String) -> String:
	var map: Dictionary = builtin_map(id)
	return String(map.get("path", ""))


static func default_map() -> Dictionary:
	return BUILTIN_MAPS[0].duplicate(true)


static func map_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for map: Dictionary in BUILTIN_MAPS:
		out.append(String(map.id))
	return out
