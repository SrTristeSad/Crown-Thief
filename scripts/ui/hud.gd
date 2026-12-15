extends CanvasLayer
## HUD
##
## Top bar: compact gold + match timer slab.
## Bottom-left: minimap.
## Bottom-center: selection panel — shows selected units' counts or selected building queue.
## Bottom-right: contextual structure command deck when the human Keep is selected.
## End screen: shown when GameState.match_ended.
##
## Built in code (no scene). Pure Control nodes.

@export var placement_path: NodePath
@export var power_targeter_path: NodePath
@export var camera_path: NodePath

var _placement: Node = null
var _power_targeter: Node = null
var _camera_rig: Node3D = null

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
const HudTopBarScript: Script = preload("res://scripts/ui/hud_top_bar.gd")
var _top_bar: Control = null
const HudAlertsScript: Script = preload("res://scripts/ui/hud_alerts.gd")
var _alert_panel: VBoxContainer = null
const HudSelectionPanelScript: Script = preload("res://scripts/ui/hud_selection_panel.gd")
var _selection_panel: Panel = null
const HudBuildPanelScript: Script = preload("res://scripts/ui/hud_build_panel.gd")
var _build_panel: Panel = null
var _build_button_ids: Array[StringName] = []
const HudEndScreenScript: Script = preload("res://scripts/ui/hud_end_screen.gd")
var _end_screen: Panel = null
const HudLeftRailScript: Script = preload("res://scripts/ui/hud_left_rail.gd")
const HudPlacementBannerScript: Script = preload("res://scripts/ui/hud_placement_banner.gd")
var _placement_banner: Panel = null
const HudMinimapPanelScript: Script = preload("res://scripts/ui/hud_minimap_panel.gd")
var _minimap_panel: Panel = null
const HudPausePanelScript: Script = preload("res://scripts/ui/hud_pause_panel.gd")
var _pause_panel: Panel = null
const HudTechOverlayScript: Script = preload("res://scripts/ui/hud_tech_overlay.gd")
var _tech_panel: Panel = null
const HudEconomyOverlayScript: Script = preload("res://scripts/ui/hud_economy_overlay.gd")
var _economy_panel: Panel = null
const HudMilitaryOverlayScript: Script = preload("res://scripts/ui/hud_military_overlay.gd")
var _military_panel: Panel = null
const HudHelpOverlayScript: Script = preload("res://scripts/ui/hud_help_overlay.gd")
var _help_panel: Panel = null
const HudSettingsOverlayScript: Script = preload("res://scripts/ui/hud_settings_overlay.gd")
var _settings_panel: Panel = null
const HudDesyncOverlayScript: Script = preload("res://scripts/ui/hud_desync_overlay.gd")
var _desync_panel: Panel = null
const HudPerformanceMonitor = preload("res://scripts/ui/hud_performance_monitor.gd")
var _performance_monitor: Panel = null

func _ready() -> void:
	if placement_path != NodePath(""):
		_placement = get_node_or_null(placement_path)
	if power_targeter_path != NodePath(""):
		_power_targeter = get_node_or_null(power_targeter_path)
	if camera_path != NodePath(""):
		_camera_rig = get_node_or_null(camera_path)

	_build_top_bar()
	_build_alert_ticker()
	_performance_monitor = HudPerformanceMonitor.new()
	add_child(_performance_monitor)
	_build_left_rail()
	_build_selection_panel()
	_build_build_panel()
	_build_placement_banner()
	_build_minimap()
	_build_end_screen()
	_build_pause_panel()
	_build_tech_panel()
	_build_economy_panel()
	_build_military_panel()
	_build_help_panel()
	_build_settings_panel()
	_build_desync_panel()
	# Receive Esc input even while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

	GameState.player_resource_changed.connect(_on_resource_changed)
	if not GameState.faction_power_changed.is_connected(_on_faction_power_changed):
		GameState.faction_power_changed.connect(_on_faction_power_changed)
	GameState.match_ended.connect(_on_match_ended)
	if not GameState.building_completed.is_connected(_on_building_completed):
		GameState.building_completed.connect(_on_building_completed)
	if not GameState.unit_trained.is_connected(_on_unit_trained):
		GameState.unit_trained.connect(_on_unit_trained)
	if not GameState.hero_leveled.is_connected(_on_hero_leveled):
		GameState.hero_leveled.connect(_on_hero_leveled)
	if not GameState.placement_denied.is_connected(_on_placement_denied):
		GameState.placement_denied.connect(_on_placement_denied)
	if not GameState.base_under_attack.is_connected(_on_base_under_attack):
		GameState.base_under_attack.connect(_on_base_under_attack)
	if not GameState.hero_respawn_queued.is_connected(_on_hero_respawn_queued):
		GameState.hero_respawn_queued.connect(_on_hero_respawn_queued)
	if not GameState.hero_respawned.is_connected(_on_hero_respawned):
		GameState.hero_respawned.connect(_on_hero_respawned)
	if not CommandBus.desync_detected.is_connected(_on_desync_detected):
		CommandBus.desync_detected.connect(_on_desync_detected)
	if not MultiplayerState.reconnect_state_changed.is_connected(_on_reconnect_state_changed):
		MultiplayerState.reconnect_state_changed.connect(_on_reconnect_state_changed)

	if _placement != null:
		if _placement.has_signal("placed"):
			_placement.placed.connect(_on_placement_done)
		if _placement.has_signal("cancelled"):
			_placement.cancelled.connect(_on_placement_done)

	# Initial paint
	_refresh_gold()

func _process(_delta: float) -> void:
	if _top_bar != null:
		_top_bar.call("refresh_time")
	# Prune stale selection entries every frame so the selection panel
	# (which self-ticks its own refresh) does not have to guard against
	# dead unit/building refs in every render branch.
	Selection.prune_invalid()

# --- Top bar / left rail ---

func _build_top_bar() -> void:
	_top_bar = HudTopBarScript.new()
	_top_bar.connect("tech_requested", _toggle_tech)
	_top_bar.connect("economy_requested", _toggle_economy)
	_top_bar.connect("military_requested", _toggle_military)
	_top_bar.connect("pause_requested", _toggle_pause)
	_top_bar.connect("help_requested", _toggle_help)
	_top_bar.connect("faction_power_requested", _on_faction_power_pressed)
	add_child(_top_bar)

func _build_left_rail() -> void:
	var rail: VBoxContainer = HudLeftRailScript.new()
	rail.connect("build_requested", _on_build_pressed)
	add_child(rail)

# --- Alert ticker (right edge, below resource band) ---

func _build_alert_ticker() -> void:
	_alert_panel = HudAlertsScript.new()
	add_child(_alert_panel)
	# Seed the ticker with a neutral opening alert.
	push_alert("00:00", "lore", "Banners raised. The Eight watch.", true)

func push_alert(when: String, kind: String, text: String, italic: bool = false) -> void:
	if _alert_panel == null:
		return
	_alert_panel.call("push", when, kind, text, italic)

# --- Build panel (bottom-right command deck) ---

func _build_build_panel() -> void:
	_build_panel = HudBuildPanelScript.new()
	_build_panel.build_requested.connect(_on_build_pressed)
	add_child(_build_panel)
	_populate_build_buttons()

func _populate_build_buttons(_force: bool = false) -> void:
	if _build_panel == null:
		return
	_build_button_ids = _buildable_structure_ids()
	var placement_active: bool = false
	if _placement != null and _placement.has_method("is_active"):
		placement_active = _placement.is_active()
	_build_panel.call("refresh", _build_button_ids, placement_active)

func _update_build_button_affordability() -> void:
	if _build_panel != null:
		_build_panel.call("update_affordability")

func _on_build_pressed(bid: StringName) -> void:
	var bdata: Dictionary = FactionDB.building(bid)
	if bdata.is_empty():
		print("[trace] hud: build pressed bid=", bid, " — no data, ignored")
		return
	if not _selected_builder_can_build(bid):
		print("[trace] hud: build pressed bid=", bid, " — no selected builder can build it")
		return
	var p: Object = GameState.get_player(GameState.human_team)
	var gold: int = int(p.gold) if p != null else -1
	print("[trace] hud: BUILD pressed bid=", bid, " cost=", int(bdata.cost), " gold=", gold)
	if not GameState.can_afford(GameState.human_team, int(bdata.cost)):
		print("[trace] hud: cannot afford ", bid, " — flashing gold")
		_flash_gold()
		var shortfall: int = max(0, int(bdata.cost) - max(0, gold))
		var message: String = "Need %dg more for %s." % [shortfall, str(bdata.display_name)]
		if shortfall <= 0:
			message = "Cannot build %s right now." % str(bdata.display_name)
		push_alert(_format_match_time(), "econ", message)
		return
	if _placement != null and _placement.has_method("begin"):
		print("[trace] hud: → placement.begin(", bid, ")")
		_placement.begin(bid)
		_show_placement_banner(String(bdata.display_name))
	else:
		print("[trace] hud: ERROR placement node missing or has no begin()")

# --- Placement banner ---

func _build_placement_banner() -> void:
	_placement_banner = HudPlacementBannerScript.new()
	add_child(_placement_banner)

func _show_placement_banner(name_str: String) -> void:
	if _placement_banner == null:
		return
	_placement_banner.call("show_building", name_str)
	# Hide the selection panel while placing — its "Nothing selected" message
	# competes with the placement banner and adds nothing useful.
	if _selection_panel != null:
		_selection_panel.visible = false
	_refresh_build_panel_visibility()

func _on_placement_done(_a = null, _b = null) -> void:
	# Connected to both `placed(building_id, world_pos)` and `cancelled()`.
	if _placement_banner != null:
		_placement_banner.call("hide_banner")
	if _selection_panel != null:
		_selection_panel.visible = true
	_refresh_build_panel_visibility()

# --- Selection panel (bottom) ---

func _build_selection_panel() -> void:
	_selection_panel = HudSelectionPanelScript.new()
	_selection_panel.connect("command_rejected", _flash_gold)
	_selection_panel.connect("power_requested", _on_hero_power_requested)
	_selection_panel.connect("selection_refreshed", _on_selection_refreshed)
	add_child(_selection_panel)

func _on_selection_refreshed() -> void:
	_refresh_build_panel_visibility()
	_populate_build_buttons()

func _refresh_selection() -> void:
	if _selection_panel != null:
		_selection_panel.call("_refresh")

func _on_hero_power_requested(hero: Object, power_id: StringName) -> void:
	if _power_targeter == null:
		push_warning("HUD: power_targeter not wired; cannot cast power")
		return
	# Cancel any active build placement first — they share screen-click input.
	if _placement != null and _placement.has_method("is_active") and _placement.is_active():
		if _placement.has_method("cancel"):
			_placement.cancel()
	_power_targeter.begin(hero, power_id)
	print("[trace] hud: power armed ", power_id)

func _has_builder_selected() -> bool:
	return _selection_panel != null and _selection_panel.call("has_builder_selected")

func _selected_builder_can_build(building_id: StringName) -> bool:
	return _selection_panel != null and _selection_panel.call("selected_builder_can_build", building_id)

func _buildable_structure_ids() -> Array[StringName]:
	# Single source of truth: the catalog's placeable list, plus the
	# contextual Verdant tree when the selected builder is a Grovekeeper.
	var ids: Array[StringName] = FactionDB.placeable_building_ids()
	if _selected_builder_can_build(Unit.VERDANT_TREE_ID):
		ids.append(Unit.VERDANT_TREE_ID)
	return ids

func _refresh_build_panel_visibility() -> void:
	if _build_panel == null:
		return
	var placement_active: bool = false
	if _placement != null and _placement.has_method("is_active"):
		placement_active = _placement.is_active()
	_build_panel.visible = placement_active or _has_builder_selected()

# --- Resource / end ---

func _on_resource_changed(team: int, _gold: int) -> void:
	if team == GameState.human_team:
		_refresh_gold()
		_populate_build_buttons()

func _on_faction_power_changed(team: int, _points: int) -> void:
	if team == GameState.human_team and _top_bar != null:
		_top_bar.call("refresh_faction_power")

func _on_building_completed(team: int, building_id: StringName) -> void:
	if team != GameState.human_team:
		return
	push_alert(_format_match_time(), "econ", "%s complete." % _event_building_name(building_id))

func _on_unit_trained(team: int, unit_id: StringName) -> void:
	if team != GameState.human_team:
		return
	push_alert(_format_match_time(), "tech", "%s trained." % _event_unit_name(unit_id))

func _on_hero_leveled(team: int, unit_id: StringName, new_level: int) -> void:
	if team != GameState.human_team:
		return
	push_alert(_format_match_time(), "combat", "%s reached level %d." % [_event_unit_name(unit_id), new_level])

func _on_hero_respawn_queued(team: int, unit_id: StringName, seconds: float) -> void:
	if team != GameState.human_team:
		return
	push_alert(_format_match_time(), "combat", "%s has fallen — returns to the Keep in %ds." % [_event_unit_name(unit_id), int(round(seconds))])

func _on_hero_respawned(team: int, unit_id: StringName) -> void:
	if team != GameState.human_team:
		return
	push_alert(_format_match_time(), "combat", "%s returns to the field." % _event_unit_name(unit_id))

func _on_placement_denied(team: int, building_id: StringName, reason: String) -> void:
	if team != GameState.human_team:
		return
	var building_name: String = _event_building_name(building_id)
	var message: String = "Cannot place %s." % building_name
	match reason:
		"invalid placement":
			message = "Cannot place %s there." % building_name
		"not enough gold":
			message = "Not enough gold for %s." % building_name
		"no builder selected":
			message = "Select a builder before placing %s." % building_name
		"command rejected":
			message = "Build order rejected for %s." % building_name
	push_alert(_format_match_time(), "combat", message)

func _on_base_under_attack(team: int, attacker_team: int, target_id: StringName) -> void:
	if team != GameState.human_team or attacker_team == GameState.human_team:
		return
	push_alert(_format_match_time(), "combat", "Base under attack: %s." % _event_building_name(target_id))

func _refresh_gold() -> void:
	if _top_bar != null:
		_top_bar.call("refresh_gold")

func _on_faction_power_pressed(power_id: StringName) -> void:
	if power_id == &"" or not GameState.can_use_faction_power(GameState.human_team, power_id):
		return
	if _power_targeter == null:
		push_warning("HUD: power_targeter not wired; cannot cast faction power")
		return
	if _placement != null and _placement.has_method("is_active") and _placement.is_active():
		if _placement.has_method("cancel"):
			_placement.cancel()
	_power_targeter.begin_faction_power(GameState.human_team, power_id)

func _event_building_name(building_id: StringName) -> String:
	var data: Dictionary = FactionDB.building(building_id)
	if not data.is_empty():
		return String(data.get("display_name", _humanize_event_id(building_id)))
	return _humanize_event_id(building_id)

func _event_unit_name(unit_id: StringName) -> String:
	var data: Dictionary = FactionDB.unit(unit_id)
	if not data.is_empty():
		return String(data.get("display_name", _humanize_event_id(unit_id)))
	return _humanize_event_id(unit_id)

func _humanize_event_id(id: StringName) -> String:
	var text := String(id)
	if text.is_empty():
		return "Unknown"
	return text.replace("_", " ").capitalize()

func _flash_gold() -> void:
	if _top_bar != null:
		_top_bar.call("flash_gold", HUDThemeScript.RED)

# --- Minimap (bottom-left) ---

func _build_minimap() -> void:
	_minimap_panel = HudMinimapPanelScript.new()
	add_child(_minimap_panel)
	if _camera_rig != null:
		_minimap_panel.call("setup_camera", _camera_rig)

# --- End screen ---

func _build_end_screen() -> void:
	_end_screen = HudEndScreenScript.new()
	add_child(_end_screen)

func _build_pause_panel() -> void:
	_pause_panel = HudPausePanelScript.new()
	_pause_panel.connect("resume_requested", func(): _set_paused(false))
	_pause_panel.connect("resign_requested", _on_resign)
	_pause_panel.connect("settings_requested", _show_settings_panel)
	_pause_panel.connect("save_requested", _on_save_slot)
	_pause_panel.connect("load_requested", _on_load_slot)
	add_child(_pause_panel)

func _on_resign() -> void:
	# Treat resign as instant defeat — fires the same end-match path as
	# losing the keep so the Results screen lands consistently.
	get_tree().paused = false
	GameState.match_active = false
	GameState.match_ended.emit(GameState.ai_team)

func _on_save_slot(slot: int) -> void:
	var result: Dictionary = MatchSave.save_slot(slot)
	if bool(result.get("ok", false)):
		push_alert(_format_match_time(), "econ", "Saved match slot %d." % slot)
	else:
		push_alert(_format_match_time(), "combat", "Save failed: %s" % _result_error_text(result))

func _on_load_slot(slot: int) -> void:
	var result: Dictionary = MatchSave.queue_slot_load(slot)
	if bool(result.get("ok", false)):
		if bool(result.get("remote_resume_pending", false)):
			push_alert(_format_match_time(), "lore", "Remote resume requested for slot %d." % slot)
		return
	push_alert(_format_match_time(), "combat", "Load failed: %s" % _result_error_text(result))

func _format_match_time() -> String:
	@warning_ignore("integer_division")
	var mins: int = int(GameState.match_time) / 60
	var secs: int = int(GameState.match_time) % 60
	return "%02d:%02d" % [mins, secs]

func _result_error_text(result: Dictionary) -> String:
	var errors: Array = result.get("errors", []) as Array
	if errors.is_empty():
		return "unknown"
	return String(errors[0])

func _set_paused(paused: bool) -> void:
	if paused:
		_set_economy_visible(false)
		_set_military_visible(false)
	get_tree().paused = paused
	if _pause_panel != null:
		if paused:
			_pause_panel.call("open")
		else:
			_pause_panel.call("close")
	if not paused and _settings_panel != null:
		_settings_panel.call("close")

func _toggle_pause() -> void:
	# Don't pause while the user is mid-placement or mid-power-cast — Esc
	# already cancels those, and they're handled before this fires.
	if _placement != null and _placement.has_method("is_active") and _placement.is_active():
		return
	if _power_targeter != null and _power_targeter.has_method("is_active") and _power_targeter.is_active():
		return
	# Don't pause once the match is over (end-screen owns input).
	if _end_screen != null and _end_screen.visible:
		return
	_set_paused(not get_tree().paused)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F10:
			if GameState.match_active and (_settings_panel == null or not _settings_panel.visible):
				SettingsState.apply_dict({"show_performance_monitor": not SettingsState.show_performance_monitor}, false)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("cancel_placement"):
			if _desync_panel != null and _desync_panel.visible:
				get_viewport().set_input_as_handled()
				return
			# If overlays are open, Esc closes them first instead of pausing.
			if _settings_panel != null and _settings_panel.visible:
				_set_settings_visible(false)
				get_viewport().set_input_as_handled()
				return
			if _military_panel != null and _military_panel.visible:
				_set_military_visible(false)
				get_viewport().set_input_as_handled()
				return
			if _economy_panel != null and _economy_panel.visible:
				_set_economy_visible(false)
				get_viewport().set_input_as_handled()
				return
			if _tech_panel != null and _tech_panel.visible:
				_set_tech_visible(false)
				get_viewport().set_input_as_handled()
				return
			if _help_panel != null and _help_panel.visible:
				_set_help_visible(false)
				get_viewport().set_input_as_handled()
				return
			_toggle_pause()
			get_viewport().set_input_as_handled()
			return
		# T = tech tree.
		if event.keycode == KEY_T:
			_toggle_tech()
			get_viewport().set_input_as_handled()
			return
		for i in range(5):
			if event.is_action_pressed("faction_power_%d" % (i + 1)):
				var power_id: StringName = FactionDB.faction_power_for_slot(GameState.faction_for_human(), i)
				_on_faction_power_pressed(power_id)
				get_viewport().set_input_as_handled()
				return
		if event.keycode == KEY_K and get_tree().paused:
			_show_settings_panel()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_S and get_tree().paused:
			_on_save_slot(1)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_L and get_tree().paused:
			_on_load_slot(1)
			get_viewport().set_input_as_handled()
			return
		# Shift+/ on US layouts produces "?" — also accept H as a sane fallback.
		if event.keycode == KEY_QUESTION or (event.keycode == KEY_SLASH and event.shift_pressed) or event.keycode == KEY_H:
			_toggle_help()
			get_viewport().set_input_as_handled()
			return

# --- Desync recovery overlay ---

func _build_desync_panel() -> void:
	_desync_panel = HudDesyncOverlayScript.new()
	_desync_panel.connect("report_copied", _on_desync_report_copied)
	add_child(_desync_panel)

func _on_desync_detected(report: Dictionary) -> void:
	if _desync_panel == null:
		return
	_set_economy_visible(false)
	_set_military_visible(false)
	if _pause_panel != null:
		_pause_panel.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false
	if _tech_panel != null:
		_tech_panel.visible = false
	if _help_panel != null:
		_help_panel.visible = false
	_desync_panel.call("show_report", report)
	push_alert(_format_match_time(), "combat", "LAN desync detected; command input locked.")

func _on_desync_report_copied() -> void:
	push_alert(_format_match_time(), "lore", "Desync report copied.")

func _on_reconnect_state_changed(report: Dictionary) -> void:
	var phase: String = String(report.get("phase", ""))
	if phase == "disconnected" or phase == "scheduled" or phase == "retry failed" or phase == "retry waiting":
		push_alert(_format_match_time(), "combat", "LAN connection lost. Simulation paused.")
	elif phase == "attempting":
		push_alert(_format_match_time(), "lore", "Attempting LAN reconnect...")
	elif phase == "reconnected":
		push_alert(_format_match_time(), "lore", "Reconnected; resync pending.")
	elif phase == "resynced":
		push_alert(_format_match_time(), "econ", "LAN resync complete.")

# --- Settings overlay ---

func _build_settings_panel() -> void:
	_settings_panel = HudSettingsOverlayScript.new()
	add_child(_settings_panel)

func _show_settings_panel() -> void:
	if _settings_panel == null:
		return
	_set_economy_visible(false)
	_set_military_visible(false)
	if not get_tree().paused:
		_set_paused(true)
	if _tech_panel != null:
		_tech_panel.visible = false
	if _help_panel != null:
		_help_panel.visible = false
	_settings_panel.call("open")

func _set_settings_visible(v: bool) -> void:
	if _settings_panel == null:
		return
	if v:
		_show_settings_panel()
	else:
		_settings_panel.call("close")

# --- Tech tree overlay ---

func _build_tech_panel() -> void:
	_tech_panel = HudTechOverlayScript.new()
	add_child(_tech_panel)

func _set_tech_visible(v: bool) -> void:
	if _tech_panel == null:
		return
	if v:
		_set_economy_visible(false)
		_set_military_visible(false)
		if _help_panel != null:
			_help_panel.visible = false
		if _settings_panel != null:
			_settings_panel.visible = false
		_tech_panel.call("open")
	else:
		_tech_panel.call("close")

func _toggle_tech() -> void:
	if _tech_panel == null:
		return
	_set_tech_visible(not _tech_panel.visible)

# --- Economy overlay ---

func _build_economy_panel() -> void:
	_economy_panel = HudEconomyOverlayScript.new()
	add_child(_economy_panel)

func _set_economy_visible(v: bool) -> void:
	if _economy_panel == null:
		return
	if not v:
		_economy_panel.call("close")
		return
	if get_tree().paused or not GameState.match_active or (_end_screen != null and _end_screen.visible) or (_desync_panel != null and _desync_panel.visible):
		return
	if _placement != null and _placement.has_method("is_active") and _placement.is_active():
		return
	if _power_targeter != null and _power_targeter.has_method("is_active") and _power_targeter.is_active():
		return
	_set_tech_visible(false)
	_set_help_visible(false)
	_set_military_visible(false)
	_economy_panel.call("open")

func _toggle_economy() -> void:
	if _economy_panel != null:
		_set_economy_visible(not _economy_panel.visible)

# --- Military management ---

func _build_military_panel() -> void:
	Selection.command_formation = &"classic"
	_military_panel = HudMilitaryOverlayScript.new()
	add_child(_military_panel)

func _set_military_visible(v: bool) -> void:
	if _military_panel == null:
		return
	if not v:
		_military_panel.call("close")
		return
	if get_tree().paused or not GameState.match_active or (_end_screen != null and _end_screen.visible) or (_desync_panel != null and _desync_panel.visible):
		return
	if _placement != null and _placement.has_method("is_active") and _placement.is_active():
		return
	if _power_targeter != null and _power_targeter.has_method("is_active") and _power_targeter.is_active():
		return
	_set_economy_visible(false)
	_set_tech_visible(false)
	_set_help_visible(false)
	_military_panel.call("open")

func _toggle_military() -> void:
	if _military_panel != null:
		_set_military_visible(not _military_panel.visible)

# --- Help / hotkey overlay ---

func _build_help_panel() -> void:
	_help_panel = HudHelpOverlayScript.new()
	add_child(_help_panel)

func _set_help_visible(v: bool) -> void:
	if _help_panel == null:
		return
	if v:
		_set_economy_visible(false)
		_set_military_visible(false)
	if v and _tech_panel != null:
		_tech_panel.visible = false
	if v and _settings_panel != null:
		_settings_panel.visible = false
	_help_panel.call("set_open", v)

func _toggle_help() -> void:
	if _help_panel == null:
		return
	_set_help_visible(not _help_panel.visible)

func _on_match_ended(winner_team: int) -> void:
	_set_economy_visible(false)
	_set_military_visible(false)
	# Snapshot the outcome for the Results screen, then scene-change. The
	# inline _end_screen overlay is kept as a one-frame fallback in case the
	# scene change is interrupted (e.g. quit during transition).
	var result_text: String = "Victory secured." if winner_team == GameState.human_team else "Defeat."
	push_alert(_format_match_time(), "econ" if winner_team == GameState.human_team else "combat", result_text)
	MapSession.last_match_winner_team = winner_team
	MapSession.last_match_human_team = GameState.human_team
	MapSession.last_match_time = GameState.match_time
	MapSession.last_match_stats = GameState.match_stats_snapshot()
	if _end_screen != null:
		_end_screen.call("show_outcome", winner_team, GameState.human_team)
	# Route on the next idle frame so the match-ended signal handlers can
	# finish before the scene swaps out from under them.
	call_deferred("_route_to_results")

func _route_to_results() -> void:
	SceneTransition.go("res://scenes/results_screen.tscn")
