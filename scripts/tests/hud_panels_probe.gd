extends Node
## Behavioural coverage for the HUD panel scripts extracted in v0.3
## Phase 2. Each section instantiates one panel, calls its public API,
## and asserts the observable contract — no script errors, expected
## visibility, expected child-count caps.
##
## Runs scene-bound (extends Node, launched via .tscn) so autoloads
## resolve at parse time. See docs/plans/v0.3.md Phase 1b for why
## `--script` SceneTree probes do not work in Godot 4.6.

const AlertsScript: Script = preload("res://scripts/ui/hud_alerts.gd")
const BuildPanelScript: Script = preload("res://scripts/ui/hud_build_panel.gd")
const EndScreenScript: Script = preload("res://scripts/ui/hud_end_screen.gd")
const HelpOverlayScript: Script = preload("res://scripts/ui/hud_help_overlay.gd")
const SettingsOverlayScript: Script = preload("res://scripts/ui/hud_settings_overlay.gd")
const DesyncOverlayScript: Script = preload("res://scripts/ui/hud_desync_overlay.gd")
const TechOverlayScript: Script = preload("res://scripts/ui/hud_tech_overlay.gd")
const PausePanelScript: Script = preload("res://scripts/ui/hud_pause_panel.gd")
const SelectionPanelScript: Script = preload("res://scripts/ui/hud_selection_panel.gd")
const FactionPowerBarScript: Script = preload("res://scripts/ui/hud_faction_power_bar.gd")
const TopBarScript: Script = preload("res://scripts/ui/hud_top_bar.gd")
const LeftRailScript: Script = preload("res://scripts/ui/hud_left_rail.gd")
const PlacementBannerScript: Script = preload("res://scripts/ui/hud_placement_banner.gd")
const MinimapPanelScript: Script = preload("res://scripts/ui/hud_minimap_panel.gd")

var _failures: PackedStringArray = []


func _ready() -> void:
	# Defer one frame so the harness scene finishes setting up children
	# before we start instantiating panels under the tree root.
	await get_tree().process_frame
	await _run()
	_finish()


func _run() -> void:
	await _test_alerts_caps_at_three()
	await _test_alerts_rejects_deferred_free_trap()
	await _test_build_panel_refresh_and_affordability()
	await _test_end_screen_shows_outcome()
	await _test_help_overlay_toggles()
	await _test_settings_overlay_open_close_signals()
	await _test_desync_overlay_show_report()
	await _test_tech_overlay_open_close_signals()
	await _test_pause_panel_emits_action_signals()
	await _test_selection_panel_no_selection_hint()
	await _test_faction_power_bar_builds_without_match()
	await _test_top_bar_emits_actions_and_refreshes_labels()
	await _test_left_rail_emits_build_request()
	await _test_placement_banner_show_hide()
	await _test_minimap_panel_builds_minimap_child()


# --- hud_alerts ---


func _test_alerts_caps_at_three() -> void:
	var alerts: VBoxContainer = AlertsScript.new()
	get_tree().root.add_child(alerts)
	await get_tree().process_frame
	for i in range(50):
		alerts.call("push", "00:00", "lore", "msg %d" % i, false)
	_expect(alerts.get_child_count() == 3,
		"hud_alerts caps at MAX_ENTRIES=3 after 50 pushes (got %d)" % alerts.get_child_count())
	_cleanup(alerts)


func _test_alerts_rejects_deferred_free_trap() -> void:
	# 50 rapid pushes in the same call shouldn't spin — if the cap
	# loop ever regresses to a deferred-free trap this test would
	# hang or OOM rather than complete.
	var alerts: VBoxContainer = AlertsScript.new()
	get_tree().root.add_child(alerts)
	await get_tree().process_frame
	var start_us: int = Time.get_ticks_usec()
	for i in range(500):
		alerts.call("push", "00:00", "combat", "spam %d" % i, false)
	var elapsed_ms: float = float(Time.get_ticks_usec() - start_us) / 1000.0
	_expect(elapsed_ms < 2000.0,
		"500 alert pushes complete in under 2s (took %.1fms)" % elapsed_ms)
	_expect(alerts.get_child_count() == 3,
		"hud_alerts still capped at 3 after rapid burst (got %d)" % alerts.get_child_count())
	_cleanup(alerts)


# --- hud_build_panel ---


func _test_build_panel_refresh_and_affordability() -> void:
	var panel: Panel = BuildPanelScript.new()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	# Ensure GameState has a player so can_afford has something to read.
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 150)
	GameState.human_team = GameState.TEAM_KINGDOM
	panel.visible = true
	var ids: Array[StringName] = [&"farm", &"mine", &"barracks", &"archery", &"stable", &"tower"]
	panel.call("refresh", ids, false)
	var grid: Node = panel.find_child("BuildCommandGrid", true, false)
	_expect(grid != null, "build panel renders BuildCommandGrid")
	if grid != null:
		var btns: Array = grid.get_children()
		_expect(btns.size() == ids.size(),
			"build panel renders one button per id (got %d, expected %d)" % [btns.size(), ids.size()])

		# At 150 gold the cheapest (farm @100) should be enabled and
		# the expensive ones (stable @350, archery @250) disabled.
		var farm_btn: Button = _find_button_with_cost(grid, 100)
		var stable_btn: Button = _find_button_with_cost(grid, 350)
		_expect(farm_btn != null and not farm_btn.disabled,
			"farm button enabled at 150g")
		_expect(stable_btn != null and stable_btn.disabled,
			"stable button disabled at 150g (cost 350)")

		# Bump gold past every cost and confirm update_affordability
		# enables them all without a rebuild.
		var player = GameState.get_player(GameState.TEAM_KINGDOM)
		if player != null:
			player.gold = 1000
		panel.call("update_affordability")
		var stable_btn_after: Button = _find_button_with_cost(grid, 350)
		_expect(stable_btn_after != null and not stable_btn_after.disabled,
			"stable button enables after gold bump + update_affordability (no rebuild)")
	GameState.reset_match()
	_cleanup(panel)


func _find_button_with_cost(grid: Node, cost: int) -> Button:
	for child in grid.get_children():
		if not (child is Button):
			continue
		var btn: Button = child
		if btn.has_meta("build_cost") and int(btn.get_meta("build_cost")) == cost:
			return btn
	return null


# --- hud_end_screen ---


func _test_end_screen_shows_outcome() -> void:
	var screen: Panel = EndScreenScript.new()
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	_expect(not screen.visible, "end screen starts hidden")
	screen.call("show_outcome", GameState.TEAM_KINGDOM, GameState.TEAM_KINGDOM)
	_expect(screen.visible, "end screen becomes visible after show_outcome")
	_cleanup(screen)


# --- hud_help_overlay ---


func _test_help_overlay_toggles() -> void:
	var overlay: Panel = HelpOverlayScript.new()
	get_tree().root.add_child(overlay)
	await get_tree().process_frame
	_expect(not overlay.visible, "help overlay starts hidden")
	overlay.call("set_open", true)
	_expect(overlay.visible, "help overlay opens with set_open(true)")
	overlay.call("set_open", false)
	_expect(not overlay.visible, "help overlay closes with set_open(false)")
	_cleanup(overlay)


# --- hud_settings_overlay ---


func _test_settings_overlay_open_close_signals() -> void:
	var overlay: Panel = SettingsOverlayScript.new()
	get_tree().root.add_child(overlay)
	await get_tree().process_frame
	var counts: Dictionary = {"opens": 0, "closes": 0}
	overlay.connect("opened", func() -> void: counts["opens"] = int(counts["opens"]) + 1)
	overlay.connect("closed", func() -> void: counts["closes"] = int(counts["closes"]) + 1)
	_expect(not overlay.visible, "settings overlay starts hidden")
	overlay.call("open")
	_expect(overlay.visible, "settings overlay is visible after open()")
	_expect(int(counts["opens"]) == 1, "settings overlay emits opened once (got %d)" % int(counts["opens"]))
	overlay.call("close")
	_expect(not overlay.visible, "settings overlay is hidden after close()")
	_expect(int(counts["closes"]) == 1, "settings overlay emits closed once (got %d)" % int(counts["closes"]))
	_cleanup(overlay)


# --- hud_desync_overlay ---


func _test_desync_overlay_show_report() -> void:
	var overlay: Panel = DesyncOverlayScript.new()
	get_tree().root.add_child(overlay)
	await get_tree().process_frame
	_expect(not overlay.visible, "desync overlay starts hidden")
	var report: Dictionary = {
		"reason": "checksum_mismatch",
		"local_checksum": 12345,
		"remote_checksum": 67890,
		"local_lockstep_tick": 42,
		"remote_lockstep_tick": 41,
		"local_order_checksum": 1,
		"remote_order_checksum": 2,
		"command_count": 100,
		"remote_command_count": 99,
		"pending_command_count": 0,
		"remote_pending_command_count": 1,
	}
	overlay.call("show_report", report)
	_expect(overlay.visible, "desync overlay is visible after show_report")
	_expect(get_tree().paused, "desync overlay pauses the tree on show_report")
	# Walk children for any Label whose text contains the formatted reason.
	var found_body: bool = false
	for child in overlay.get_children():
		found_body = _label_contains(child, "Reason: checksum_mismatch") or found_body
	_expect(found_body, "desync overlay body renders the formatted report")
	get_tree().paused = false
	_cleanup(overlay)


func _label_contains(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	for child in node.get_children():
		if _label_contains(child, needle):
			return true
	return false


# --- hud_tech_overlay ---


func _test_tech_overlay_open_close_signals() -> void:
	# Need a registered human player so the refresh path can read
	# faction/buildings without bailing.
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.human_team = GameState.TEAM_KINGDOM
	var overlay: Panel = TechOverlayScript.new()
	get_tree().root.add_child(overlay)
	await get_tree().process_frame
	var counts: Dictionary = {"opens": 0, "closes": 0}
	overlay.connect("opened", func() -> void: counts["opens"] = int(counts["opens"]) + 1)
	overlay.connect("closed", func() -> void: counts["closes"] = int(counts["closes"]) + 1)
	_expect(not overlay.visible, "tech overlay starts hidden")
	overlay.call("open")
	_expect(overlay.visible, "tech overlay is visible after open()")
	_expect(int(counts["opens"]) == 1, "tech overlay emits opened once (got %d)" % int(counts["opens"]))
	# Refreshing the body should have populated header + body labels.
	var has_header: bool = _label_contains(overlay, "TECH TREE")
	var has_tier_one: bool = _label_contains(overlay, "TIER 1")
	_expect(has_header, "tech overlay renders TECH TREE header")
	_expect(has_tier_one, "tech overlay renders TIER 1 section")
	overlay.call("close")
	_expect(not overlay.visible, "tech overlay is hidden after close()")
	_expect(int(counts["closes"]) == 1, "tech overlay emits closed once (got %d)" % int(counts["closes"]))
	GameState.reset_match()
	_cleanup(overlay)


# --- hud_pause_panel ---


func _test_pause_panel_emits_action_signals() -> void:
	# A registered player keeps the scoreboard renderer happy.
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 500)
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	var panel: Panel = PausePanelScript.new()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	var emitted: Dictionary = {
		"resume": 0, "resign": 0, "settings": 0,
		"save_slot": -1, "load_slot": -1,
	}
	panel.connect("resume_requested", func() -> void:
		emitted["resume"] = int(emitted["resume"]) + 1)
	panel.connect("resign_requested", func() -> void:
		emitted["resign"] = int(emitted["resign"]) + 1)
	panel.connect("settings_requested", func() -> void:
		emitted["settings"] = int(emitted["settings"]) + 1)
	panel.connect("save_requested", func(slot: int) -> void:
		emitted["save_slot"] = slot)
	panel.connect("load_requested", func(slot: int) -> void:
		emitted["load_slot"] = slot)

	_expect(not panel.visible, "pause panel starts hidden")
	panel.call("open")
	_expect(panel.visible, "pause panel is visible after open()")

	# Walk children to find named buttons and click them, asserting the
	# corresponding signal fires.
	var resume_btn: Button = _find_pause_button(panel, "Resume the field")
	_expect(resume_btn != null, "pause panel has Resume button")
	if resume_btn != null:
		resume_btn.pressed.emit()
		_expect(int(emitted["resume"]) == 1, "Resume click emits resume_requested")

	var resign_btn: Button = _find_pause_button(panel, "Resign · raze our keep")
	_expect(resign_btn != null, "pause panel has Resign button")
	if resign_btn != null:
		resign_btn.pressed.emit()
		_expect(int(emitted["resign"]) == 1, "Resign click emits resign_requested")

	var settings_btn: Button = panel.find_child("PauseSettingsButton", true, false) as Button
	_expect(settings_btn != null, "pause panel has Settings button")
	if settings_btn != null:
		settings_btn.pressed.emit()
		_expect(int(emitted["settings"]) == 1, "Settings click emits settings_requested")

	var save_slot1_btn: Button = panel.find_child("PauseSaveSlot1Button", true, false) as Button
	_expect(save_slot1_btn != null, "pause panel has Save Slot 1 button")
	if save_slot1_btn != null and not save_slot1_btn.disabled:
		save_slot1_btn.pressed.emit()
		_expect(int(emitted["save_slot"]) == 1, "Save Slot 1 click emits save_requested(1)")

	var load_slot1_btn: Button = panel.find_child("PauseLoadSlot1Button", true, false) as Button
	_expect(load_slot1_btn != null, "pause panel has Load Slot 1 button")
	if load_slot1_btn != null and not load_slot1_btn.disabled:
		load_slot1_btn.pressed.emit()
		_expect(int(emitted["load_slot"]) == 1, "Load Slot 1 click emits load_requested(1)")

	panel.call("close")
	_expect(not panel.visible, "pause panel is hidden after close()")
	GameState.reset_match()
	_cleanup(panel)


func _find_pause_button(root_node: Node, text_prefix: String) -> Button:
	for child in _walk(root_node):
		if child is Button and (child as Button).text.begins_with(text_prefix):
			return child
	return null


func _find_button_with_text(root_node: Node, text: String) -> Button:
	for child in _walk(root_node):
		if child is Button and (child as Button).text == text:
			return child
	return null


func _find_button_with_tooltip(root_node: Node, tooltip: String) -> Button:
	for child in _walk(root_node):
		if child is Button and (child as Button).tooltip_text == tooltip:
			return child
	return null


func _find_button_with_tooltip_prefix(root_node: Node, prefix: String) -> Button:
	for child in _walk(root_node):
		if child is Button and (child as Button).tooltip_text.begins_with(prefix):
			return child
	return null


func _walk(node: Node) -> Array:
	var out: Array = [node]
	for child in node.get_children():
		out.append_array(_walk(child))
	return out


# --- hud_selection_panel ---


func _test_selection_panel_no_selection_hint() -> void:
	# With nothing selected the panel renders the "NO SELECTION" hint
	# and has_builder_selected/selected_builder_can_build return false.
	Selection.clear()
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.human_team = GameState.TEAM_KINGDOM
	var panel: Panel = SelectionPanelScript.new()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	_expect(_label_contains(panel, "NO SELECTION"),
		"selection panel renders NO SELECTION hint when nothing selected")
	_expect(not bool(panel.call("has_builder_selected")),
		"has_builder_selected is false with empty selection")
	_expect(not bool(panel.call("selected_builder_can_build", &"farm")),
		"selected_builder_can_build is false with empty selection")
	# selection_refreshed should fire when Selection changes.
	var refresh_count: Dictionary = {"n": 0}
	panel.connect("selection_refreshed", func() -> void:
		refresh_count["n"] = int(refresh_count["n"]) + 1)
	Selection.clear()  # triggers selection_changed even if already empty
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(int(refresh_count["n"]) >= 1,
		"selection_refreshed emits after Selection mutations (got %d)" % int(refresh_count["n"]))
	GameState.reset_match()
	Selection.clear()
	_cleanup(panel)


# --- hud_faction_power_bar ---


func _test_faction_power_bar_builds_without_match() -> void:
	# When there is no active match / human faction, the bar should
	# refresh cleanly without crashing or leaving stray children.
	GameState.reset_match()
	var bar: HBoxContainer = FactionPowerBarScript.new()
	get_tree().root.add_child(bar)
	await get_tree().process_frame
	# Force a refresh — no match → no track → no buttons.
	bar.call("_refresh")
	_expect(bar.get_child_count() == 0,
		"faction power bar has no children when no faction is active (got %d)" % bar.get_child_count())
	_cleanup(bar)


# --- hud_top_bar ---


func _test_top_bar_emits_actions_and_refreshes_labels() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 1500)
	GameState.match_active = true
	GameState.match_time = 125.0
	var bar: Control = TopBarScript.new()
	get_tree().root.add_child(bar)
	await get_tree().process_frame
	var counts: Dictionary = {"tech": 0, "pause": 0, "help": 0}
	bar.connect("tech_requested", func() -> void: counts["tech"] = int(counts["tech"]) + 1)
	bar.connect("pause_requested", func() -> void: counts["pause"] = int(counts["pause"]) + 1)
	bar.connect("help_requested", func() -> void: counts["help"] = int(counts["help"]) + 1)
	bar.call("refresh_gold")
	bar.call("refresh_time")
	_expect(_label_contains(bar, "1,500"), "top bar renders formatted gold")
	_expect(_label_contains(bar, "02:05"), "top bar renders match clock")
	var tech_btn: Button = _find_button_with_text(bar, "TECH")
	var pause_btn: Button = _find_button_with_text(bar, "PAUSE")
	var help_btn: Button = _find_button_with_text(bar, "?")
	_expect(tech_btn != null, "top bar renders TECH button")
	_expect(pause_btn != null, "top bar renders PAUSE button")
	_expect(help_btn != null, "top bar renders help button")
	if tech_btn != null:
		tech_btn.pressed.emit()
	if pause_btn != null:
		pause_btn.pressed.emit()
	if help_btn != null:
		help_btn.pressed.emit()
	_expect(int(counts["tech"]) == 1, "TECH button emits tech_requested")
	_expect(int(counts["pause"]) == 1, "PAUSE button emits pause_requested")
	_expect(int(counts["help"]) == 1, "help button emits help_requested")
	GameState.reset_match()
	_cleanup(bar)


# --- hud_left_rail ---


func _test_left_rail_emits_build_request() -> void:
	var rail: VBoxContainer = LeftRailScript.new()
	get_tree().root.add_child(rail)
	await get_tree().process_frame
	var requested: Dictionary = {"id": &""}
	rail.connect("build_requested", func(building_id: StringName) -> void:
		requested["id"] = building_id)
	# Rail pin tooltips carry the build cost ("Farm — 100g"), so match on
	# the name prefix rather than the full string.
	var farm_btn: Button = _find_button_with_tooltip_prefix(rail, "Farm")
	_expect(farm_btn != null, "left rail renders Farm pin")
	if farm_btn != null:
		farm_btn.pressed.emit()
	_expect(StringName(requested["id"]) == &"farm", "Farm pin emits build_requested(farm)")
	_cleanup(rail)


# --- hud_placement_banner ---


func _test_placement_banner_show_hide() -> void:
	var banner: Panel = PlacementBannerScript.new()
	get_tree().root.add_child(banner)
	await get_tree().process_frame
	_expect(not banner.visible, "placement banner starts hidden")
	banner.call("show_building", "Farm")
	_expect(banner.visible, "placement banner becomes visible")
	_expect(_label_contains(banner, "Placing FARM"), "placement banner renders building name")
	banner.call("hide_banner")
	_expect(not banner.visible, "placement banner hides")
	_cleanup(banner)


# --- hud_minimap_panel ---


func _test_minimap_panel_builds_minimap_child() -> void:
	var panel: Panel = MinimapPanelScript.new()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	_expect(
		panel.find_child("Minimap", true, false) != null,
		"minimap panel instantiates Minimap child"
	)
	_cleanup(panel)


# --- helpers ---


func _cleanup(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] hud panels probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
