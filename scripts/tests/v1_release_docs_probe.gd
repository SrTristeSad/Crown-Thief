extends SceneTree

const TEXT_FIRST_SCAN_ROOTS: Array[String] = [
	"res://assets",
	"res://docs",
	"res://maps",
	"res://scenes",
	"res://scripts",
]

const MAX_SCENE_STUB_LINES := 16

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var checklist: String = _read_source("res://docs/v1-release-checklist.md")
	var controls: String = _read_source("res://docs/v1-controls.md")
	var construct: String = _read_source("res://CONSTRUCT.md")
	var historical_plans: String = _read_source("res://docs/superpowers/plans/README.md")
	var stitch_readme: String = _read_source("res://docs/stitch_godot_tactical_rts/readme.md")
	var stitch_probe: String = _read_source("res://scripts/tests/stitch_reference_asset_probe.gd")
	var settings_screen: String = _read_source("res://scripts/scenes/settings_screen.gd")
	# Help/keybind text moved into the extracted help panel during the v0.3
	# HUD modularization — mirror checks read the orchestrator plus the panel.
	var hud: String = _read_source("res://scripts/ui/hud.gd") + _read_source("res://scripts/ui/hud_help_overlay.gd")

	for item: String in [
		"- [ ] Start game from main menu",
		"- [ ] Select friendly unit, enemy unit, friendly building, enemy building",
		"- [ ] Build farm, mine, barracks, archery, stable",
		"- [ ] Train all regular unit types and hero",
		"- [ ] Use both hero powers",
		"- [ ] Set rally point",
		"- [ ] Win by destroying enemy Keep",
		"- [ ] Lose when own Keep dies",
		"- [ ] Restart match",
		"- [ ] Pause/resume",
		"- [ ] Run all headless probes",
	]:
		_expect(checklist.contains(item), "release checklist contains `%s`" % item)

	_expect(checklist.contains("Static-only work cannot check these boxes"),
		"release checklist distinguishes static work from runtime sign-off")
	_expect(checklist.contains("Real LAN soak") and checklist.contains("AI-vs-AI balance soak"),
		"release checklist tracks soak gates")
	_expect(checklist.contains("Stitch visual-reference code dirs carry local screen.png mirrors"),
		"release checklist tracks Stitch local screenshot mirror gate")
	_expect(checklist.contains("hud_event_feedback_probe.gd"),
		"release checklist includes the HUD event-feedback probe")
	_expect(checklist.contains("res://scenes/tests/hud_idle_stability_probe.tscn"),
		"release checklist includes the scene-bound HUD idle stability probe")
	_expect(checklist.contains("v1_release_docs_probe.gd"),
		"release checklist includes this release-docs probe")
	_expect_headless_probe_commands_are_unique(checklist)
	_expect_headless_probe_inventory_is_listed(checklist)

	for keybind: String in [
		"LMB / Drag",
		"Shift + LMB",
		"Double-click LMB",
		"Ctrl + A",
		"RMB",
		"X + RMB",
		"S",
		"Esc",
		"Ctrl + 1..9",
		"1..9",
		"Shift + 1..9",
		"F1..F5",
		"WASD / Arrows",
		"T",
		"? / H",
		"K",
		"Space + LMB drag",
		"MMB drag",
		"Alt + LMB drag",
		"Mouse wheel / Pinch",
		"Ctrl + LMB",
	]:
		_expect(controls.contains(keybind), "controls doc includes `%s`" % keybind)
		_expect(settings_screen.contains(keybind), "Settings screen mirrors `%s`" % keybind)
		_expect(hud.contains(keybind), "HUD help mirrors `%s`" % keybind)

	_expect(construct.contains("docs/v1-release-checklist.md"),
		"CONSTRUCT links the V1 release checklist")
	_expect(construct.contains("docs/v1-controls.md"),
		"CONSTRUCT links the V1 controls reference")
	_expect(construct.contains("building_completed(team, building_id)"),
		"CONSTRUCT documents GameState event-feedback signals")
	_expect(construct.contains("base_under_attack(team, attacker_team, target_id)"),
		"CONSTRUCT documents throttled base-under-attack alerts")
	_expect(construct.contains("scripts/tests/hud_idle_stability_probe.gd"),
		"CONSTRUCT documents the HUD idle stability probe")
	_expect(construct.contains("match-end victory/defeat sting routing"),
		"CONSTRUCT documents AudioDirector match-end sting coverage")
	_expect(construct.contains("living units, unit `squad_id`, dynamic regrown tree props"),
		"CONSTRUCT documents MatchSave squad_id persistence")
	_expect(construct.contains("every `code.html` visual reference has a local `screen.png` mirror"),
		"CONSTRUCT documents Stitch local screenshot mirror coverage")
	_expect(stitch_readme.contains("Every visual-reference directory with `code.html` must keep a local `screen.png`"),
		"Stitch README documents local screenshot mirror rule")
	_expect(stitch_probe.contains("_expect_all_code_refs_have_local_screenshots"),
		"Stitch probe enforces local screenshot mirror rule")
	_expect_hud_helpers_are_documented(construct)
	for token: String in [
		"historical execution plans",
		"not current release scope",
		"CONSTRUCT.md",
		"docs/Game.md",
		"docs/Factions.md",
		"docs/factions/*.md",
		"docs/v1-release-checklist.md",
		"docs/v1-controls.md",
	]:
		_expect(historical_plans.contains(token), "historical plans README identifies `%s`" % token)
	_expect_text_first_architecture()

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] V1 release docs probe")
	quit(0)


func _expect_headless_probe_inventory_is_listed(checklist: String) -> void:
	var dir := DirAccess.open("res://scripts/tests")
	_expect(dir != null, "scripts/tests opens for release checklist inventory")
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if file_name.ends_with("_probe.gd"):
			var script_path: String = "res://scripts/tests/%s" % file_name
			var source: String = _read_source(script_path)
			var command: String = _release_command_for_probe(file_name, source)
			if not command.is_empty():
				_expect(checklist.contains(command), "release checklist lists `%s`" % command)
		file_name = dir.get_next()
	dir.list_dir_end()


func _expect_headless_probe_commands_are_unique(checklist: String) -> void:
	var seen := {}
	for raw_line: String in checklist.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.begins_with(".bin/godot "):
			_expect(not seen.has(line), "release checklist has one command entry for `%s`" % line)
			seen[line] = true


func _expect_hud_helpers_are_documented(construct: String) -> void:
	var dir := DirAccess.open("res://scripts/ui")
	_expect(dir != null, "scripts/ui opens for HUD helper inventory")
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if file_name.begins_with("hud_") and file_name.ends_with(".gd"):
			var helper_path: String = "scripts/ui/%s" % file_name
			_expect(construct.contains(helper_path), "CONSTRUCT documents `%s`" % helper_path)
		file_name = dir.get_next()
	dir.list_dir_end()


func _release_command_for_probe(file_name: String, source: String) -> String:
	if source.begins_with("extends SceneTree"):
		return ".bin/godot --headless --path . --script res://scripts/tests/%s" % file_name
	if source.begins_with("extends Node"):
		var scene_path: String = "res://scenes/tests/%s.tscn" % file_name.replace(".gd", "")
		_expect(FileAccess.file_exists(scene_path), "Node probe has runner scene: %s" % scene_path)
		return ".bin/godot --headless --path . --scene %s" % scene_path
	_failures.append("Unknown probe base class for %s" % file_name)
	return ""


func _expect_text_first_architecture() -> void:
	var files := PackedStringArray()
	for root_path: String in TEXT_FIRST_SCAN_ROOTS:
		_collect_files(root_path, files)
	for path: String in files:
		_expect(not path.ends_with(".tres") and not path.ends_with(".res"),
			"CONSTRUCT text-first rule forbids Godot resource blobs: %s" % path)
		if path.ends_with(".tscn"):
			_expect_minimal_scene_stub(path)


func _collect_files(root_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(root_path)
	if dir == null:
		_failures.append("Cannot open directory %s" % root_path)
		return
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if not file_name.begins_with("."):
			var child_path: String = "%s/%s" % [root_path, file_name]
			if dir.current_is_dir():
				_collect_files(child_path, out)
			else:
				out.append(child_path)
		file_name = dir.get_next()
	dir.list_dir_end()


func _expect_minimal_scene_stub(path: String) -> void:
	var source: String = _read_source(path)
	var line_count: int = source.split("\n", false).size()
	_expect(line_count <= MAX_SCENE_STUB_LINES, "%s remains a minimal .tscn stub" % path)
	_expect(source.contains("[gd_scene") and source.contains("ExtResource"),
		"%s is a script-attached code-built scene stub" % path)
	_expect(source.contains("script = ExtResource"),
		"%s attaches behavior through script rather than hand-built nodes" % path)


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
