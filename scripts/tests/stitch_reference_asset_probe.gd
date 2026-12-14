extends SceneTree

var _failures: PackedStringArray = []

const STITCH_ROOT := "res://docs/stitch_godot_tactical_rts"
const DOC_PARITY_PAIRS: Dictionary = {
	"res://docs/Game.md": "res://docs/stitch_godot_tactical_rts/game.md",
	"res://docs/Factions.md": "res://docs/stitch_godot_tactical_rts/factions.md",
	"res://maps/global/README.md": "res://docs/stitch_godot_tactical_rts/readme.md",
	"res://maps/forest_crossing.json": "res://docs/stitch_godot_tactical_rts/forest_crossing.json",
	"res://docs/factions/dardanor.md": "res://docs/stitch_godot_tactical_rts/dardanor.md",
	"res://docs/factions/mirgath.md": "res://docs/stitch_godot_tactical_rts/mirgath.md",
	"res://docs/factions/verdant.md": "res://docs/stitch_godot_tactical_rts/verdant.md",
	"res://docs/factions/ashen.md": "res://docs/stitch_godot_tactical_rts/ashen.md",
	"res://docs/factions/sahanar.md": "res://docs/stitch_godot_tactical_rts/sahanar.md",
	"res://docs/factions/granmar.md": "res://docs/stitch_godot_tactical_rts/granmar.md",
	"res://docs/factions/pirust.md": "res://docs/stitch_godot_tactical_rts/pirust.md",
	"res://docs/factions/houndar.md": "res://docs/stitch_godot_tactical_rts/houndar.md",
}

const REMOVED_LEGACY_BRIEFS: Array[String] = [
	"argent_dominion.md",
	"iron_horde.md",
	"verdant_pact.md",
	"ashen_cult.md",
	"sandstrider_caliphate.md",
	"frostbound_kin.md",
	"bronzeworks_guild.md",
	"hollowkin_clans.md",
]

const REMOVED_LEGACY_DIRS: Array[String] = [
	"argent_dominion_banner",
	"argent_dominion_tactical_briefing",
	"ashen_cult_banner",
	"bronzeworks_guild_banner",
	"bronzeworks_guild_design_system",
	"faction_detail_argent_dominion",
	"faction_detail_ashen_cult",
	"faction_detail_bronzeworks_guild",
	"faction_detail_hollowkin_clans",
	"faction_detail_iron_horde",
	"faction_detail_sandstrider_caliphate",
	"faction_detail_verdant_pact",
	"frostbound_kin_banner",
	"hollowkin_clans_banner",
	"iron_horde_banner",
	"sandstrider_caliphate_banner",
	"verdant_pact_banner",
]

const LEGACY_IMPORT_SOURCE_TOKENS: Array[String] = [
	"argent_dominion",
	"iron_horde",
	"verdant_pact",
	"ashen_cult",
	"sandstrider_caliphate",
	"frostbound_kin",
	"bronzeworks_guild",
	"hollowkin_clans",
]

const CANONICAL_FACTION_BRIEFS: Array[String] = [
	"dardanor.md",
	"mirgath.md",
	"verdant.md",
	"ashen.md",
	"sahanar.md",
	"granmar.md",
	"pirust.md",
	"houndar.md",
]

const REQUIRED_SCREEN_REFS: Dictionary = {
	"banners_of_the_eight_main_menu": "screen-level main menu mockup exists",
	"faction_selection_banners_of_the_eight": "screen-level faction grid mockup exists",
	"faction_selection_horizontal_selector": "screen-level horizontal selector mockup exists",
	"faction_detail_dardanor": "Dardanor faction detail mockup exists",
	"faction_detail_mirgath": "Mirgath faction detail mockup exists",
	"faction_detail_verdant": "Verdant faction detail mockup exists",
	"faction_detail_ashen": "Ashen faction detail mockup exists",
	"faction_detail_sahanar": "Sahanar faction detail mockup exists",
	"faction_detail_granmar": "Granmar faction detail mockup exists",
	"faction_detail_pirust": "Pirust faction detail mockup exists",
	"faction_detail_houndar": "Houndar faction detail mockup exists",
}

const REQUIRED_RENDERED_TEXT: Dictionary = {
	"hero_profile_marshal_theoda_coldfields/code.html": "Mount: Chestnut Courser",
}

const FORBIDDEN_RENDERED_TEXT: Array[String] = [
	"The Iron Kingdom",
	"Iron Kingdom's",
	"Praetor Lemnos",
	"ARGENT DOMINION",
	"IRON HORDE",
	"VERDANT PACT",
	"ASHEN CULT",
	"SANDSTRIDER CALIPHATE",
	"FROSTBOUND KIN",
	"BRONZEWORKS GUILD",
	"HOLLOWKIN CLANS",
	"Dominion",
	"Caliphate",
	"argent steel",
	"missing " + "horse info",
	"disciplined human kingdom",
	"A disciplined human kingdom",
	"temperate coastal kingdom",
	"Atlantic coastal kingdom",
	"kingdom's structural mindset",
	"prayer-spire",
	"dominion-",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect(FileAccess.file_exists("%s/RENAMES.md" % STITCH_ROOT), "stitch rename map exists")
	_expect_doc_parity()
	_expect_markdown_links_resolve(STITCH_ROOT)
	_expect_canonical_briefs()
	_expect_removed_legacy_briefs()
	_expect_removed_legacy_dirs()
	_expect_required_refs()
	_expect_required_rendered_text()
	_expect_all_code_refs_have_local_screenshots(STITCH_ROOT)
	_expect_screen_imports_have_sources(STITCH_ROOT)
	_expect_import_sources_resolve(STITCH_ROOT)
	_expect_no_forbidden_rendered_text(STITCH_ROOT)
	_finish()


func _expect_doc_parity() -> void:
	for source_path: String in DOC_PARITY_PAIRS.keys():
		var stitch_path: String = String(DOC_PARITY_PAIRS[source_path])
		_expect(FileAccess.file_exists(source_path), "root doc exists: %s" % source_path)
		_expect(FileAccess.file_exists(stitch_path), "stitch doc exists: %s" % stitch_path)
		if not FileAccess.file_exists(source_path) or not FileAccess.file_exists(stitch_path):
			continue
		var source_text: String = _normalize_doc_for_parity(source_path, _read_text(source_path))
		var stitch_text: String = _normalize_doc_for_parity(stitch_path, _read_text(stitch_path))
		_expect(source_text == stitch_text, "root and stitch docs match: %s" % source_path.get_file())


func _expect_removed_legacy_briefs() -> void:
	for file_name: String in REMOVED_LEGACY_BRIEFS:
		_expect(not FileAccess.file_exists("%s/%s" % [STITCH_ROOT, file_name]), "legacy stitch brief removed: %s" % file_name)


func _expect_canonical_briefs() -> void:
	for file_name: String in CANONICAL_FACTION_BRIEFS:
		_expect(FileAccess.file_exists("%s/%s" % [STITCH_ROOT, file_name]), "canonical stitch faction brief exists: %s" % file_name)


func _expect_removed_legacy_dirs() -> void:
	for dir_name: String in REMOVED_LEGACY_DIRS:
		_expect(not DirAccess.dir_exists_absolute("%s/%s" % [STITCH_ROOT, dir_name]), "legacy stitch directory removed: %s" % dir_name)


func _expect_required_refs() -> void:
	for dir_name: String in REQUIRED_SCREEN_REFS.keys():
		var base: String = "%s/%s" % [STITCH_ROOT, dir_name]
		_expect(FileAccess.file_exists("%s/code.html" % base), "%s code.html" % REQUIRED_SCREEN_REFS[dir_name])
		_expect(FileAccess.file_exists("%s/screen.png" % base), "%s screen.png" % REQUIRED_SCREEN_REFS[dir_name])
		_expect(FileAccess.file_exists("%s/screen.png.import" % base), "%s screen import metadata" % REQUIRED_SCREEN_REFS[dir_name])


func _expect_required_rendered_text() -> void:
	for rel_path: String in REQUIRED_RENDERED_TEXT.keys():
		var path: String = "%s/%s" % [STITCH_ROOT, rel_path]
		_expect(FileAccess.file_exists(path), "required stitch reference exists: %s" % rel_path)
		if not FileAccess.file_exists(path):
			continue
		var text: String = _read_text(path)
		var phrase: String = String(REQUIRED_RENDERED_TEXT[rel_path])
		_expect(text.find(phrase) != -1, "%s renders required text: %s" % [rel_path, phrase])


func _expect_all_code_refs_have_local_screenshots(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	_expect(dir != null, "stitch root opens for code-reference screenshot audit")
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child: String = "%s/%s" % [root_path, name]
		if dir.current_is_dir():
			_expect_all_code_refs_have_local_screenshots(child)
		elif name == "code.html":
			var base: String = child.get_base_dir()
			var screen_path: String = "%s/screen.png" % base
			var import_path: String = "%s/screen.png.import" % base
			_expect(FileAccess.file_exists(screen_path), "%s has local screen.png mirror" % child)
			_expect(FileAccess.file_exists(import_path), "%s has local screen import metadata" % child)
			if FileAccess.file_exists(import_path):
				var import_text: String = _read_text(import_path)
				_expect(import_text.contains("source_file=\"%s/screen.png\"" % base),
					"%s source_file points at its local screen.png" % import_path)
		name = dir.get_next()
	dir.list_dir_end()


func _expect_markdown_links_resolve(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	_expect(dir != null, "stitch root opens for markdown-link audit")
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child: String = "%s/%s" % [root_path, name]
		if dir.current_is_dir():
			_expect_markdown_links_resolve(child)
		elif name.ends_with(".md"):
			_expect_markdown_links_in_file(child)
		name = dir.get_next()
	dir.list_dir_end()


func _expect_markdown_links_in_file(path: String) -> void:
	var text: String = _read_text(path)
	var cursor := 0
	while true:
		var marker: int = text.find("](", cursor)
		if marker == -1:
			return
		var end: int = text.find(")", marker + 2)
		if end == -1:
			return
		var target: String = text.substr(marker + 2, end - marker - 2).strip_edges()
		cursor = end + 1
		var hash_index: int = target.find("#")
		if hash_index == 0:
			continue
		if hash_index > 0:
			target = target.substr(0, hash_index)
		if target.is_empty() or target.begins_with("http://") or target.begins_with("https://") or target.begins_with("mailto:"):
			continue
		var resolved: String = target if target.begins_with("res://") else "%s/%s" % [path.get_base_dir(), target]
		resolved = resolved.simplify_path()
		_expect(FileAccess.file_exists(resolved), "%s markdown link resolves: %s" % [path, target])


func _expect_screen_imports_have_sources(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	_expect(dir != null, "stitch root opens")
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if dir.current_is_dir() and not name.begins_with("."):
			var child: String = "%s/%s" % [root_path, name]
			if FileAccess.file_exists("%s/screen.png.import" % child):
				_expect(FileAccess.file_exists("%s/screen.png" % child), "%s imported screen has source png" % child)
		name = dir.get_next()
	dir.list_dir_end()


func _expect_import_sources_resolve(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	_expect(dir != null, "stitch root opens for import-source audit")
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child: String = "%s/%s" % [root_path, name]
		if dir.current_is_dir():
			_expect_import_sources_resolve(child)
		elif name.ends_with(".import"):
			_expect_import_source_file(child)
		name = dir.get_next()
	dir.list_dir_end()


func _expect_import_source_file(import_path: String) -> void:
	var text: String = _read_text(import_path)
	var marker_text := "source_file=\""
	var cursor := 0
	var found := false
	while true:
		var marker: int = text.find(marker_text, cursor)
		if marker == -1:
			break
		var start: int = marker + marker_text.length()
		var end: int = text.find("\"", start)
		if end == -1:
			_failures.append("%s has unterminated source_file metadata" % import_path)
			break
		found = true
		var source_path: String = text.substr(start, end - start)
		_expect(source_path.begins_with("res://"), "%s source_file uses res:// path" % import_path)
		_expect(source_path.begins_with("%s/" % STITCH_ROOT), "%s source_file stays under stitch root" % import_path)
		_expect(FileAccess.file_exists(source_path), "%s source_file exists: %s" % [import_path, source_path])
		for token: String in LEGACY_IMPORT_SOURCE_TOKENS:
			_expect(source_path.find(token) == -1, "%s source_file has no stale rename token %s" % [import_path, token])
		cursor = end + 1
	_expect(found, "%s declares source_file metadata" % import_path)


func _expect_no_forbidden_rendered_text(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	_expect(dir != null, "stitch root opens for rendered-text audit")
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child: String = "%s/%s" % [root_path, name]
		if dir.current_is_dir():
			_expect_no_forbidden_rendered_text(child)
		elif name == "code.html" or name.ends_with(".md"):
			var text: String = _read_text(child)
			for phrase: String in FORBIDDEN_RENDERED_TEXT:
				_expect(text.find(phrase) == -1, "%s does not render stale phrase: %s" % [child, phrase])
		name = dir.get_next()
	dir.list_dir_end()


func _normalize_doc_for_parity(path: String, text: String) -> String:
	if path == "res://docs/stitch_godot_tactical_rts/game.md":
		text = text.replace("../../maps/global/", "../maps/global/")
		text = text.replace("](dardanor.md)", "](factions/dardanor.md)")
	return text


func _read_text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text: String = f.get_as_text()
	f.close()
	return text


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] stitch reference asset probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
