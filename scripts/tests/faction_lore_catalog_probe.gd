extends SceneTree

var _failures: PackedStringArray = []

const EXPECTED_CAPITALS: Dictionary = {
	&"dardanor": "Ulpian",
	&"mirgath": "Daorson",
	&"verdant": "Lothenor",
	&"ashen": "Velkun",
	&"sahanar": "Idrisar",
	&"granmar": "Edorath",
	&"pirust": "Skadar",
	&"houndar": "Maugrad",
}

var _catalog: GDScript
var _lore: GDScript


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_catalog = load("res://scripts/data/faction_catalog.gd")
	_lore = load("res://scripts/data/faction_lore_catalog.gd")
	_expect(_catalog != null, "FactionCatalog loads")
	_expect(_lore != null, "FactionLoreCatalog loads")
	if _catalog == null or _lore == null:
		_finish()
		return

	for faction_id: StringName in _catalog.faction_ids():
		_expect_lore_package(faction_id)
	_expect_codex_topics()
	_expect_requirement_copy()
	_expect_markdown_rename_mirrors()
	_finish()


func _expect_lore_package(faction_id: StringName) -> void:
	var faction: Dictionary = _catalog.faction(faction_id)
	_expect(String(faction.get("capital", "")) == String(EXPECTED_CAPITALS[faction_id]),
		"%s canonical capital is current" % String(faction_id))

	var history: Array[Dictionary] = _lore.history_rows(faction_id)
	var diplomacy: Array[Dictionary] = _lore.diplomacy_rows(faction_id)
	var tactics: Array[Dictionary] = _lore.tactics_rows(faction_id)
	var music: Array[Dictionary] = _lore.music_rows(faction_id)
	var capital: Dictionary = _lore.capital_profile(faction_id)
	var vault_posture: String = _lore.vault_posture(faction_id)

	_expect(history.size() >= 3, "%s has at least three history rows" % String(faction_id))
	_expect(diplomacy.size() >= 3, "%s has at least three diplomacy rows" % String(faction_id))
	_expect(tactics.size() >= 4, "%s has at least four tactical rows" % String(faction_id))
	_expect(music.size() >= 3, "%s has at least three music rows" % String(faction_id))
	_expect(not capital.is_empty(), "%s has a capital profile" % String(faction_id))
	_expect(not vault_posture.is_empty(), "%s has a Vault posture" % String(faction_id))

	var joined: String = "%s %s %s %s %s" % [
		_join_rows(history),
		_join_rows(diplomacy),
		_join_rows(tactics),
		_join_rows(music),
		_join_dict(capital) + " " + vault_posture,
	]
	_expect(joined.find(String(EXPECTED_CAPITALS[faction_id])) >= 0,
		"%s lore package names the renamed capital" % String(faction_id))
	for stale: String in _stale_faction_words():
		_expect(joined.find(stale) == -1,
			"%s lore package does not use stale faction name %s" % [String(faction_id), stale])


func _expect_requirement_copy() -> void:
	var units: Dictionary = _catalog.unit_definitions()
	var bevan: Dictionary = units.get(&"commander_bevan", {})
	var unspeaker: Dictionary = units.get(&"unspeaker", {})
	_expect(_lore.requirement_text(bevan).find("Tier 3 Watchtower") >= 0,
		"Dardanor ultimate requirement copy names tiered tower gate")
	_expect(_lore.requirement_text(unspeaker).find("Crypt Reliquary") >= 0,
		"Ashen ultimate requirement copy names faction producer")


func _expect_codex_topics() -> void:
	for topic: String in ["The Old Crown", "The Hollow Years", "The Eight Wars", "The Compact", "The Vault", "Calendar"]:
		var rows: Array[Dictionary] = _lore.topic_rows(topic)
		_expect(rows.size() >= 3, "%s Codex topic has authored rows" % topic)


func _expect_markdown_rename_mirrors() -> void:
	for path: String in [
		"res://docs/Game.md",
		"res://docs/Factions.md",
		"res://docs/stitch_godot_tactical_rts/game.md",
		"res://docs/stitch_godot_tactical_rts/factions.md",
		"res://docs/stitch_godot_tactical_rts/RENAMES.md",
	]:
		var source: String = _read_source(path)
		_expect(not source.is_empty(), "%s is readable for rename mirror audit" % path)
		_expect_no_stale_faction_words(path, source)
	for faction_id: StringName in _catalog.faction_ids():
		var faction: Dictionary = _catalog.faction(faction_id)
		var display_name: String = String(faction.get("display_name", ""))
		var capital: String = String(EXPECTED_CAPITALS[faction_id])
		var doc_path: String = "res://docs/factions/%s.md" % String(faction_id)
		var stitch_path: String = "res://docs/stitch_godot_tactical_rts/%s.md" % String(faction_id)
		for path: String in [doc_path, stitch_path]:
			var source: String = _read_source(path)
			_expect(not source.is_empty(), "%s exists for %s" % [path, String(faction_id)])
			_expect(source.contains(capital), "%s names renamed capital %s" % [path, capital])
			_expect(source.contains(display_name), "%s names renamed faction %s" % [path, display_name])
			_expect_no_stale_faction_words(path, source)
		var rename_map: String = _read_source("res://docs/stitch_godot_tactical_rts/RENAMES.md")
		var row_token: String = "| `%s` | %s | %s | `%s.md` |" % [
			String(faction_id),
			display_name,
			capital,
			String(faction_id),
		]
		_expect(rename_map.contains(row_token), "Stitch rename map pins %s -> %s / %s" % [String(faction_id), display_name, capital])


func _join_rows(rows: Array[Dictionary]) -> String:
	var parts: PackedStringArray = []
	for row: Dictionary in rows:
		for key in row.keys():
			parts.append(String(row[key]))
	return " ".join(parts)


func _join_dict(data: Dictionary) -> String:
	var parts: PackedStringArray = []
	for key in data.keys():
		parts.append(String(data[key]))
	return " ".join(parts)


func _stale_faction_words() -> Array[String]:
	return [
		"Argent " + "Dominion",
		"Iron " + "Horde",
		"Verdant " + "Pact",
		"Ashen " + "Cult",
		"Sandstrider " + "Caliphate",
		"Frostbound " + "Kin",
		"Bronzeworks " + "Guild",
		"Hollowkin " + "Clans",
	]


func _expect_no_stale_faction_words(path: String, source: String) -> void:
	for stale: String in _stale_faction_words():
		_expect(source.find(stale) == -1, "%s does not use stale faction name %s" % [path, stale])


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] faction lore catalog probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
