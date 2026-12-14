extends RefCounted
class_name FactionAssetCatalog
## Canonical faction visual/audio/map asset profile catalog.
##
## FactionCatalog owns faction identity and roster data. MapCatalog owns
## tactical map coverage. This catalog joins those sources to the generated
## source-vector faction assets and code-built visual profile names so UI,
## runtime meshes, docs, and tests do not invent parallel asset conventions.

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")
const MapCatalogScript := preload("res://scripts/data/map_catalog.gd")

const ASSET_ROOT := "res://assets/factions"
const ASSET_STATUS := "generated_source_vector"
const AUDIO_ASSET_STATUS := "code_built_preview"

const REQUIRED_SVG_GROUPS: Array[String] = [
	"banner",
	"sigil",
	"unit-silhouette",
	"producer-marker",
]

const PROFILES := {
	&"dardanor": {
		"silhouette_marker": "CivicShieldMark",
		"producer_marker": "CouncilSpireMark",
		"material_tags": ["basalt", "cobalt cloth", "brushed steel", "pale civic stone"],
		"map_dressing": ["salt-river quay", "council banner", "basalt wall", "estuary road"],
	},
	&"mirgath": {
		"silhouette_marker": "FloodSpikeMark",
		"producer_marker": "BoneForgeMark",
		"material_tags": ["reed mat", "rust iron", "bone lash", "charred marshwood"],
		"map_dressing": ["mire flat", "flood stake", "bone rack", "smoke pit"],
	},
	&"verdant": {
		"silhouette_marker": "HeartwoodBranchMark",
		"producer_marker": "GreenheartSpireMark",
		"material_tags": ["heartwood", "moss cloth", "amber sap", "dark bark"],
		"map_dressing": ["old-growth stand", "root bridge", "amber waymark", "leaf shadow"],
	},
	&"ashen": {
		"silhouette_marker": "BoneRingMark",
		"producer_marker": "ReliquaryPyreMark",
		"material_tags": ["violet ash cloth", "bone white", "black iron", "dull ember"],
		"map_dressing": ["ash drift", "bone lamp", "charcoal cairn", "bell post"],
	},
	&"sahanar": {
		"silhouette_marker": "CaravanArchMark",
		"producer_marker": "WindDiscMark",
		"material_tags": ["deep indigo cloth", "sun bronze", "salt white", "palm wood"],
		"map_dressing": ["oasis wall", "caravan post", "sun disc", "wind rope"],
	},
	&"granmar": {
		"silhouette_marker": "StandingStoneMark",
		"producer_marker": "RuneforgeAntlerMark",
		"material_tags": ["standing stone", "glacier wool", "black horn", "frost iron"],
		"map_dressing": ["cirque stone", "snow flag", "runic cairn", "ice shelf"],
	},
	&"pirust": {
		"silhouette_marker": "GearFrameMark",
		"producer_marker": "SteamworksCogMark",
		"material_tags": ["hammered brass", "soot iron", "sandstone", "black gearwork"],
		"map_dressing": ["brass pipe", "spine cliff", "calibration stone", "gear waystation"],
	},
	&"houndar": {
		"silhouette_marker": "PackClawMark",
		"producer_marker": "ElderTotemMark",
		"material_tags": ["umber hide", "ochre paint", "weathered bone", "river stone"],
		"map_dressing": ["neutral waystone", "hide line", "clan totem", "spring hollow"],
	},
}


static func required_svg_groups() -> Array[String]:
	return REQUIRED_SVG_GROUPS.duplicate()


static func asset_for_faction(faction_id: StringName) -> Dictionary:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	var faction: Dictionary = FactionCatalogScript.faction(normalized)
	var profile: Dictionary = PROFILES.get(normalized, {}).duplicate(true)
	if faction.is_empty() or profile.is_empty():
		return {}
	var map: Dictionary = MapCatalogScript.builtin_map_for_faction(normalized)
	var capital_map: Dictionary = MapCatalogScript.capital_map_for_faction(normalized)
	profile["id"] = normalized
	profile["display_name"] = String(faction.display_name)
	profile["capital"] = String(faction.capital)
	profile["field"] = String(faction.field)
	profile["charge"] = String(faction.charge)
	profile["accent"] = String(faction.accent)
	profile["glyph"] = String(faction.glyph)
	profile["silhouette_profile"] = String(faction.silhouette)
	profile["signature"] = String(faction.signature)
	profile["banner_asset"] = "%s/%s/banner.svg" % [ASSET_ROOT, String(normalized)]
	profile["asset_status"] = ASSET_STATUS
	profile["audio_asset_status"] = AUDIO_ASSET_STATUS
	profile["svg_groups"] = required_svg_groups()
	profile["map_id"] = String(map.get("id", ""))
	profile["map_path"] = String(map.get("path", ""))
	profile["preview_asset"] = String(map.get("preview_asset", ""))
	profile["climate"] = String(map.get("climate", ""))
	profile["map_asset_set"] = (map.get("asset_set", {}) as Dictionary).duplicate(true)
	profile["capital_map_id"] = String(capital_map.get("id", ""))
	profile["capital_map_path"] = String(capital_map.get("path", ""))
	profile["capital_preview_asset"] = String(capital_map.get("preview_asset", ""))
	profile["capital_climate"] = String(capital_map.get("climate", ""))
	profile["capital_map_asset_set"] = (capital_map.get("asset_set", {}) as Dictionary).duplicate(true)
	return profile


static func asset_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for faction_id: StringName in FactionCatalogScript.faction_ids():
		out.append(asset_for_faction(faction_id))
	return out


static func asset_map() -> Dictionary:
	var out: Dictionary = {}
	for faction_id: StringName in FactionCatalogScript.faction_ids():
		out[faction_id] = asset_for_faction(faction_id)
	return out


static func banner_asset_for_faction(faction_id: StringName) -> String:
	return String(asset_for_faction(faction_id).get("banner_asset", ""))
