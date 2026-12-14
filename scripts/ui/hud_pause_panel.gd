extends Panel
## Pause overlay (full-screen). HOLD title, "at a glance" scoreboard,
## button grid (Resume / Resign / Save x N / Load x N / Settings /
## Quit / Back-to-Editor), autosave + match-seed footer.
##
## Self-contained for scene-change actions (Quit to Menu, Back to
## Editor). Signals out for actions the HUD must coordinate
## (Resume to unpause + close peer overlays, Settings to open the
## settings overlay, Save/Load to push user-facing alerts).

signal resume_requested
signal resign_requested
signal settings_requested
signal save_requested(slot: int)
signal load_requested(slot: int)

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")

var _scoreboard_holder: Control = null
var _scoreboard_panel: Panel = null


func _ready() -> void:
	# Ported from screens/pause.jsx — center 720px column with HOLD
	# title, scoreboard, 4×2 button grid, autosave footer.
	name = "PausePanel"
	anchor_right = 1.0
	anchor_bottom = 1.0
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override(
		"panel", HUDThemeScript.make_panel_style(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), 0)
	)

	var dim := ColorRect.new()
	dim.color = Color(0.078, 0.075, 0.060, 0.78)  # ink @78
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	add_child(dim)

	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_top = 0.5
	col.anchor_right = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = -360
	col.offset_right = 360
	col.offset_top = -330
	col.offset_bottom = 340
	col.add_theme_constant_override("separation", 18)
	add_child(col)

	_build_header(col)
	_scoreboard_holder = VBoxContainer.new()
	col.add_child(_scoreboard_holder)
	_rebuild_scoreboard()
	_build_button_grid(col)
	_build_footer(col)


func open() -> void:
	# Re-render the scoreboard so player names/gold reflect current state.
	_rebuild_scoreboard()
	visible = true


func close() -> void:
	visible = false


# --- header ---


func _build_header(col: VBoxContainer) -> void:
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	col.add_child(header)
	var kicker := Label.new()
	kicker.text = "MATCH PAUSED · BOTH PLAYERS AGREE"
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(kicker)
	var hold := Label.new()
	hold.text = "HOLD"
	hold.add_theme_font_size_override("font_size", 64)
	hold.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	hold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(hold)
	var quote := Label.new()
	quote.text = "“The line will keep until the bell rings.”"
	quote.add_theme_font_size_override("font_size", 18)
	quote.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(quote)


# --- scoreboard ---


func _rebuild_scoreboard() -> void:
	if _scoreboard_holder == null:
		return
	for c in _scoreboard_holder.get_children():
		_scoreboard_holder.remove_child(c)
		c.queue_free()
	_scoreboard_panel = _build_scoreboard()
	_scoreboard_holder.add_child(_scoreboard_panel)


func _build_scoreboard() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.94)
	sb.border_color = HUDThemeScript.BORDER
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(0, 168)

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 16
	inner.offset_right = -16
	inner.offset_top = 12
	inner.offset_bottom = -12
	inner.add_theme_constant_override("separation", 8)
	p.add_child(inner)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	inner.add_child(head)
	var title := Label.new()
	title.text = "At a glance"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	@warning_ignore("integer_division")
	var mins: int = int(GameState.match_time) / 60
	var secs: int = int(GameState.match_time) % 60
	var elapsed := Label.new()
	elapsed.text = "%02d:%02d ELAPSED" % [mins, secs]
	elapsed.add_theme_font_size_override("font_size", 10)
	elapsed.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	head.add_child(elapsed)

	var sep := ColorRect.new()
	sep.color = HUDThemeScript.BORDER
	sep.custom_minimum_size = Vector2(0, 1)
	inner.add_child(sep)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	inner.add_child(row)
	row.add_child(_make_score_column(true))
	var vs_col := VBoxContainer.new()
	vs_col.alignment = BoxContainer.ALIGNMENT_CENTER
	vs_col.custom_minimum_size = Vector2(80, 0)
	row.add_child(vs_col)
	var vs := Label.new()
	vs.text = "vs"
	vs.add_theme_font_size_override("font_size", 22)
	vs.add_theme_color_override("font_color", HUDThemeScript.GOLD)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_col.add_child(vs)
	var lead := Label.new()
	lead.text = "+ live tally"
	lead.add_theme_font_size_override("font_size", 10)
	lead.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	lead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_col.add_child(lead)
	row.add_child(_make_score_column(false))

	return p


func _make_score_column(is_player: bool) -> Control:
	var p := Panel.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	if is_player:
		sb.bg_color = Color(HUDThemeScript.GOLD.r, HUDThemeScript.GOLD.g, HUDThemeScript.GOLD.b, 0.06)
		sb.border_color = HUDThemeScript.GOLD
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = HUDThemeScript.BORDER
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 12
	inner.offset_right = -12
	inner.offset_top = 10
	inner.offset_bottom = -10
	inner.add_theme_constant_override("separation", 8)
	p.add_child(inner)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	inner.add_child(head)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	head.add_child(col)
	var who := Label.new()
	who.text = "YOU" if is_player else "AI · STANDARD"
	who.add_theme_font_size_override("font_size", 10)
	who.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	col.add_child(who)
	var name_l := Label.new()
	var p_obj = GameState.get_player(GameState.human_team) if is_player else GameState.get_player(GameState.ai_team)
	var fid: StringName = p_obj.faction_id if p_obj != null else (&"dardanor" if is_player else &"mirgath")
	var faction: Dictionary = FactionDB.faction(fid)
	name_l.text = str(faction.get("short_name", str(fid).capitalize()))
	name_l.add_theme_font_size_override("font_size", 16)
	name_l.add_theme_color_override("font_color", HUDThemeScript.TEXT)
	col.add_child(name_l)
	var score := Label.new()
	# Until per-match scoring lands, gold stands in as the running tally.
	var gold: int = int(p_obj.gold) if p_obj != null else 0
	score.text = "%d" % gold
	score.add_theme_font_size_override("font_size", 18)
	score.add_theme_color_override("font_color", HUDThemeScript.GOLD)
	head.add_child(score)

	var stat_grid := GridContainer.new()
	stat_grid.columns = 4
	stat_grid.add_theme_constant_override("h_separation", 10)
	stat_grid.add_theme_constant_override("v_separation", 2)
	inner.add_child(stat_grid)
	for entry in [["KEEP", "—"], ["UNITS", "—"], ["KILLS", "—"], ["LOST", "—"]]:
		var col_v := VBoxContainer.new()
		var k_l := Label.new()
		k_l.text = str(entry[0])
		k_l.add_theme_font_size_override("font_size", 9)
		k_l.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
		col_v.add_child(k_l)
		var v_l := Label.new()
		v_l.text = str(entry[1])
		v_l.add_theme_font_size_override("font_size", 14)
		v_l.add_theme_color_override("font_color", HUDThemeScript.TEXT)
		col_v.add_child(v_l)
		stat_grid.add_child(col_v)

	return p


# --- button grid + footer ---


func _build_button_grid(col: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)

	var resume_btn := _make_pause_button("Resume the field", "Esc", "primary", func(): resume_requested.emit())
	grid.add_child(resume_btn)
	var resign_btn := _make_pause_button("Resign · raze our keep", "R", "danger", func(): resign_requested.emit())
	grid.add_child(resign_btn)

	var save_policy: Dictionary = MatchSave.multiplayer_policy()
	var save_policy_reason: String = str(save_policy.get("reason", ""))
	for slot: int in range(1, MatchSave.SLOT_COUNT + 1):
		var save_hotkey: String = "S" if slot == 1 else ""
		var load_hotkey: String = "L" if slot == 1 else ""
		var save_btn := _make_pause_button("Save · slot %d" % slot, save_hotkey, "ghost",
			func(): save_requested.emit(slot))
		save_btn.name = "PauseSaveSlot%dButton" % slot
		save_btn.disabled = not bool(save_policy.get("allow_save", true))
		if save_btn.disabled:
			save_btn.tooltip_text = save_policy_reason
		grid.add_child(save_btn)
		var load_btn := _make_pause_button("Load · slot %d" % slot, load_hotkey, "ghost",
			func(): load_requested.emit(slot))
		load_btn.name = "PauseLoadSlot%dButton" % slot
		load_btn.disabled = not bool(save_policy.get("allow_load", true))
		if load_btn.disabled:
			load_btn.tooltip_text = save_policy_reason
		grid.add_child(load_btn)

	var settings_btn := _make_pause_button("Settings", "K", "ghost", func(): settings_requested.emit())
	settings_btn.name = "PauseSettingsButton"
	grid.add_child(settings_btn)
	var quit_btn := _make_pause_button("Quit to Menu", "Q", "ghost", func():
		get_tree().paused = false
		SceneTransition.go("res://scenes/main_menu.tscn"))
	grid.add_child(quit_btn)

	if MapSession.return_to_editor_after_playtest:
		var editor_btn := _make_pause_button("Back to Editor", "E", "ghost", func():
			get_tree().paused = false
			SceneTransition.go("res://scenes/map_editor.tscn"))
		grid.add_child(editor_btn)


func _make_pause_button(text: String, hk: String, kind: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = "%s   [%s]" % [text, hk] if hk != "" else text
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	var bg: Color = HUDThemeScript.BUTTON_PRESSED if kind == "primary" else HUDThemeScript.BUTTON_BG
	var border: Color = HUDThemeScript.BRASS_DIM if kind == "primary" else (
		HUDThemeScript.RED if kind == "danger" else HUDThemeScript.BORDER)
	var fc: Color = HUDThemeScript.TEXT if kind != "danger" else HUDThemeScript.RED
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", HUDThemeScript.TEXT_MUTED)
	b.add_theme_stylebox_override("normal", HUDThemeScript.make_button_style(bg, border))
	b.add_theme_stylebox_override("hover",
		HUDThemeScript.make_button_style(bg.lerp(Color(1, 1, 1), 0.08), HUDThemeScript.GOLD))
	b.add_theme_stylebox_override("pressed",
		HUDThemeScript.make_button_style(bg.darkened(0.1), HUDThemeScript.GOLD))
	b.add_theme_stylebox_override("disabled",
		HUDThemeScript.make_button_style(HUDThemeScript.BUTTON_DISABLED, HUDThemeScript.BORDER))
	b.pressed.connect(action)
	return b


func _build_footer(col: VBoxContainer) -> void:
	var rule := HBoxContainer.new()
	rule.add_theme_constant_override("separation", 10)
	col.add_child(rule)
	var rl := ColorRect.new()
	rl.color = HUDThemeScript.BORDER
	rl.custom_minimum_size = Vector2(0, 1)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.add_child(rl)
	var rl_label := Label.new()
	rl_label.text = "THE BELL WILL RING WHEN BOTH COUNCILS CONSENT"
	rl_label.add_theme_font_size_override("font_size", 10)
	rl_label.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	rule.add_child(rl_label)
	var rr := ColorRect.new()
	rr.color = HUDThemeScript.BORDER
	rr.custom_minimum_size = Vector2(0, 1)
	rr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.add_child(rr)

	var save_policy: Dictionary = MatchSave.multiplayer_policy()
	var foot := HBoxContainer.new()
	col.add_child(foot)
	var foot_l := Label.new()
	foot_l.text = "LAN load syncs the slot with the remote peer." if bool(save_policy.get("requires_remote_resume", false)) else "Manual save: three slots."
	foot_l.add_theme_font_size_override("font_size", 11)
	foot_l.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	foot_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(foot_l)
	var foot_r := Label.new()
	foot_r.text = "MATCH SEED 0x%X" % (hash(MapSession.selected_map_path) & 0xFFFFFF)
	foot_r.add_theme_font_size_override("font_size", 11)
	foot_r.add_theme_color_override("font_color", HUDThemeScript.TEXT_MUTED)
	foot.add_child(foot_r)
