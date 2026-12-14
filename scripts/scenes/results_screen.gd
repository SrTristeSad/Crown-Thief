extends Control
## ResultsScreen — match-end card.
##
## Ports .../screens/results.jsx — VICTORY/DEFEAT title, two-column duel
## header (player vs foe with VICTOR badge), tally of comparison stats,
## honors awarded panel, footer buttons. The HUD writes the outcome into
## MapSession before scene-changing here.

const COL_BG := Color("#0a0805")
const COL_INK := Color(0.078, 0.075, 0.060, 1.0)
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_EMBER := Color(0.831, 0.388, 0.294, 1.0)
const COL_MOSS := Color(0.420, 0.541, 0.290, 1.0)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

const STAT_ROWS: Array[Dictionary] = [
	{"label": "Keeps razed", "key": "keeps_razed"},
	{"label": "Units killed", "key": "units_killed"},
	{"label": "Units lost", "key": "units_lost"},
	{"label": "Buildings razed", "key": "buildings_razed"},
	{"label": "Resources gathered", "key": "resources_gathered"},
	{"label": "Peak army", "key": "peak_units"},
	{"label": "Hero kills", "key": "hero_kills"},
	{"label": "Hero deaths", "key": "hero_deaths"},
]

# --- State ---
var _player_faction_id: StringName = &"dardanor"
var _foe_faction_id: StringName = &"mirgath"
var _is_victory: bool = true
var _match_time: float = 0.0
var _factions: Dictionary = {}
var _match_stats: Dictionary = {}


func _ready() -> void:
	_factions = FactionCatalogScript.faction_ui_map()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_resolve_state()
	_build_background()
	_build_header()
	_build_duel_row()
	_build_tally_panel()
	_build_honors_panel()
	_build_footer()


func _resolve_state() -> void:
	var hum: int = MapSession.last_match_human_team
	var win: int = MapSession.last_match_winner_team
	_is_victory = (hum != 0 and hum == win)
	_match_time = MapSession.last_match_time
	_match_stats = MapSession.last_match_stats.duplicate(true)
	# Player banner.
	if MapSession.selected_faction_design != &"":
		_player_faction_id = FactionCatalogScript.normalize_faction_id(MapSession.selected_faction_design)
	# Pick a foe — opposite gameplay archetype.
	if MapSession.selected_ai_faction_design != &"":
		_foe_faction_id = FactionCatalogScript.normalize_faction_id(MapSession.selected_ai_faction_design)
	else:
		var ai_player = GameState.get_player(GameState.ai_team)
		if ai_player != null:
			_foe_faction_id = FactionCatalogScript.normalize_faction_id(ai_player.faction_id)
		elif _player_faction_id == &"mirgath":
			_foe_faction_id = &"dardanor"


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Faded world map under heavy vignette.
	var world := TextureRect.new()
	world.texture = load("res://maps/global/world.png")
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.modulate = Color(1, 1, 1, 0.10)
	add_child(world)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


func _build_header() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 56
	hb.offset_bottom = 196
	add_child(hb)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)

	@warning_ignore("integer_division")
	var mins: int = int(_match_time) / 60
	var secs: int = int(_match_time) % 60
	var concl := Label.new()
	concl.text = "MATCH CONCLUDED · %02d:%02d ELAPSED" % [mins, secs]
	concl.add_theme_font_size_override("font_size", 15)
	concl.add_theme_color_override("font_color", COL_BONE_DIM)
	left.add_child(concl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	left.add_child(row)
	var title := Label.new()
	title.text = "VICTORY" if _is_victory else "DEFEAT"
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", COL_BONE if _is_victory else COL_EMBER)
	row.add_child(title)
	var quote := Label.new()
	var p: Dictionary = _factions.get(_player_faction_id, _factions.get(&"dardanor", {}))
	quote.text = "“%s”" % (String(p.motto) if _is_victory else "The line did not hold.")
	quote.add_theme_font_size_override("font_size", 24)
	quote.add_theme_color_override("font_color", COL_BRASS if _is_victory else COL_BONE_DIM)
	quote.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(quote)

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 4)
	hb.add_child(right)
	var mapname := Label.new()
	mapname.text = "%s · SKIRMISH" % _resolve_map_display_name().to_upper()
	mapname.add_theme_font_size_override("font_size", 15)
	mapname.add_theme_color_override("font_color", COL_BONE_DIM)
	mapname.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(mapname)
	var seed_l := Label.new()
	seed_l.text = "seed 0x%X · v%s" % [
		hash(_resolve_map_display_name()) & 0xFFFFFF,
		str(ProjectSettings.get_setting("application/config/version", "0.0.0")),
	]
	seed_l.add_theme_font_size_override("font_size", 15)
	seed_l.add_theme_color_override("font_color", COL_BONE_DIM)
	seed_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(seed_l)


func _build_duel_row() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = 64
	row.offset_right = -64
	row.offset_top = 224
	row.offset_bottom = 432
	row.add_theme_constant_override("separation", 24)
	add_child(row)

	var p_card := _make_duel_side(_player_faction_id, _is_victory)
	p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(p_card)

	var sep := VBoxContainer.new()
	sep.alignment = BoxContainer.ALIGNMENT_CENTER
	sep.add_theme_constant_override("separation", 6)
	var vs := Label.new()
	vs.text = "vs"
	vs.add_theme_font_size_override("font_size", 44)
	vs.add_theme_color_override("font_color", COL_BRASS)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sep.add_child(vs)
	var meta := Label.new()
	meta.text = "1V1 · Y214"
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", COL_BONE_DIM)
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sep.add_child(meta)
	sep.custom_minimum_size = Vector2(80, 0)
	row.add_child(sep)

	var f_card := _make_duel_side(_foe_faction_id, not _is_victory)
	f_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(f_card)


func _make_duel_side(fid: StringName, is_winner: bool) -> Control:
	var f: Dictionary = _factions.get(fid, _factions.get(&"dardanor", {}))
	var card := Panel.new()
	var sb := StyleBoxFlat.new()
	if is_winner:
		var fade: Color = Color(f.field)
		fade.a = 0.30
		sb.bg_color = fade
		sb.border_color = Color(f.charge)
	else:
		sb.bg_color = Color(0, 0, 0, 0.30)
		sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", sb)

	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 22
	inner.offset_right = -22
	inner.offset_top = 22
	inner.offset_bottom = -22
	inner.add_theme_constant_override("separation", 14)
	card.add_child(inner)

	# VICTOR badge if winner — anchored as a tab on the card frame, not a
	# flow row: the duel row has a fixed height, and an extra flow row
	# pushed the winner card's quote out the card bottom.
	if is_winner:
		var badge := Label.new()
		badge.text = "  VICTOR  "
		badge.add_theme_font_size_override("font_size", 14)
		badge.add_theme_color_override("font_color", Color(f.field))
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(f.charge)
		bsb.content_margin_left = 8
		bsb.content_margin_right = 8
		bsb.content_margin_top = 2
		bsb.content_margin_bottom = 2
		badge.add_theme_stylebox_override("normal", bsb)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		badge.offset_left = 22
		badge.offset_top = -12
		badge.offset_right = 22 + 96
		badge.offset_bottom = -12 + 26
		card.add_child(badge)

	# Banner + meta row.
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	inner.add_child(hb)
	var banner := _Banner.new()
	banner.field_color = Color(f.field)
	banner.charge_color = Color(f.charge)
	banner.accent_color = Color(f.accent)
	banner.glyph = String(f.glyph)
	banner.custom_minimum_size = Vector2(70, 96)
	hb.add_child(banner)

	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", 4)
	hb.add_child(meta)
	var cap := Label.new()
	cap.text = String(f.capital).to_upper()
	cap.add_theme_font_size_override("font_size", 14)
	cap.add_theme_color_override("font_color", COL_BONE_DIM)
	meta.add_child(cap)
	var name_l := Label.new()
	name_l.text = String(f.short)
	name_l.add_theme_font_size_override("font_size", 26)
	name_l.add_theme_color_override("font_color", COL_BONE)
	meta.add_child(name_l)
	var mvp := Label.new()
	mvp.text = "MVP · %s · %s" % [String(f.mvp), String(f.mvp_role)]
	mvp.add_theme_font_size_override("font_size", 15)
	mvp.add_theme_color_override("font_color", COL_BONE_DIM)
	meta.add_child(mvp)

	# Quote block.
	var quote_box := PanelContainer.new()
	var qsb := StyleBoxFlat.new()
	qsb.bg_color = Color(0, 0, 0, 0)
	qsb.border_color = Color(f.charge)
	qsb.border_width_left = 2
	qsb.content_margin_left = 12
	quote_box.add_theme_stylebox_override("panel", qsb)
	var qvb := VBoxContainer.new()
	qvb.add_theme_constant_override("separation", 4)
	quote_box.add_child(qvb)
	var quote_l := Label.new()
	quote_l.text = "“%s”" % String(f.motto)
	quote_l.add_theme_font_size_override("font_size", 16)
	quote_l.add_theme_color_override("font_color", COL_BONE_2)
	quote_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qvb.add_child(quote_l)
	var quote_attr := Label.new()
	quote_attr.text = "— %s creed" % String(f.short).to_upper()
	quote_attr.add_theme_font_size_override("font_size", 14)
	quote_attr.add_theme_color_override("font_color", COL_BONE_DIM)
	qvb.add_child(quote_attr)
	inner.add_child(quote_box)

	return card


func _build_tally_panel() -> void:
	var p := _make_panel("Tally of the field", "COMPARED")
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	p.offset_left = 64
	p.offset_top = 460
	p.offset_right = -64 - 540 - 18
	p.offset_bottom = -120
	add_child(p)

	var body: VBoxContainer = p.get_node("Body")
	body.add_theme_constant_override("separation", 0)
	var p_faction: Dictionary = _factions.get(_player_faction_id, _factions.get(&"dardanor", {}))
	var foe_fallback: Dictionary = _factions.get(&"mirgath", _factions.get(&"dardanor", {}))
	var f_faction: Dictionary = _factions.get(_foe_faction_id, foe_fallback)
	var p_field: Color = Color(p_faction.field)
	var f_field: Color = Color(f_faction.field)
	var human_team: int = MapSession.last_match_human_team
	var foe_team: int = GameState.enemy_team_of(human_team)
	var p_stats: Dictionary = _stats_for_team(human_team)
	var f_stats: Dictionary = _stats_for_team(foe_team)
	for i in range(STAT_ROWS.size()):
		var row: Dictionary = STAT_ROWS[i]
		var key: String = String(row.get("key", ""))
		var label: String = String(row.get("label", key))
		var you: String = _format_stat(p_stats, key)
		var foe: String = _format_stat(f_stats, key)
		body.add_child(_make_stat_row(label, you, foe, p_field, f_field))


func _make_stat_row(label: String, you: String, foe: String, p_color: Color, f_color: Color) -> Control:
	var hb := HBoxContainer.new()
	hb.custom_minimum_size = Vector2(0, 40)
	hb.add_theme_constant_override("separation", 14)

	var you_l := Label.new()
	you_l.text = you
	you_l.add_theme_font_size_override("font_size", 18)
	you_l.add_theme_color_override("font_color", COL_BONE)
	you_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	you_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(you_l)

	var center := VBoxContainer.new()
	center.custom_minimum_size = Vector2(220, 0)
	center.add_theme_constant_override("separation", 2)
	hb.add_child(center)
	var name_l := Label.new()
	name_l.text = label.to_upper()
	name_l.add_theme_font_size_override("font_size", 16)
	name_l.add_theme_color_override("font_color", COL_BONE_2)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(name_l)
	# Comparison bar (mirror layout).
	var bar_row := HBoxContainer.new()
	bar_row.custom_minimum_size = Vector2(0, 4)
	center.add_child(bar_row)
	var p_n := _to_num(you)
	var f_n := _to_num(foe)
	var maxn: float = max(p_n, f_n, 1.0)
	# Left half (player, right-aligned bar).
	var lh := Control.new()
	lh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lh.custom_minimum_size = Vector2(0, 4)
	bar_row.add_child(lh)
	var l_bar := ColorRect.new()
	l_bar.color = p_color
	l_bar.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	l_bar.anchor_left = 1.0 - (p_n / maxn)
	lh.add_child(l_bar)
	var div := ColorRect.new()
	div.color = COL_BONE_DIM
	div.custom_minimum_size = Vector2(1, 4)
	bar_row.add_child(div)
	var rh := Control.new()
	rh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.custom_minimum_size = Vector2(0, 4)
	bar_row.add_child(rh)
	var r_bar := ColorRect.new()
	r_bar.color = f_color
	r_bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	r_bar.anchor_right = f_n / maxn
	rh.add_child(r_bar)

	var foe_l := Label.new()
	foe_l.text = foe
	foe_l.add_theme_font_size_override("font_size", 18)
	foe_l.add_theme_color_override("font_color", COL_BONE_2)
	foe_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(foe_l)

	# Border-bottom dashed look via a thin line beneath.
	var wrap := VBoxContainer.new()
	wrap.add_child(hb)
	var line := ColorRect.new()
	line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	return wrap


func _to_num(s: String) -> float:
	var clean := s.replace(",", "").replace("—", "").replace(" ", "")
	if clean.is_empty():
		return 0.0
	return clean.to_float()


func _stats_for_team(team: int) -> Dictionary:
	var stats_value: Variant = _match_stats.get(team, _match_stats.get(str(team), {}))
	if stats_value is Dictionary:
		return (stats_value as Dictionary).duplicate(true)
	return {}


func _format_stat(stats: Dictionary, key: String) -> String:
	var value: int = int(stats.get(key, 0))
	if key == "resources_gathered":
		return _format_int(value)
	return str(value)


func _format_int(value: int) -> String:
	var negative: bool = value < 0
	var digits: String = str(abs(value))
	var out: String = ""
	while digits.length() > 3:
		out = ",%s%s" % [digits.substr(digits.length() - 3, 3), out]
		digits = digits.substr(0, digits.length() - 3)
	out = "%s%s" % [digits, out]
	return "-%s" % out if negative else out


func _build_honors_panel() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	col.offset_left = -64 - 540
	col.offset_right = -64
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.offset_top = 460
	col.offset_bottom = -120
	col.anchor_bottom = 1.0
	col.add_theme_constant_override("separation", 14)
	add_child(col)

	var tl := _make_panel("Match record", "FINAL SNAPSHOT")
	col.add_child(tl)
	var tl_body: VBoxContainer = tl.get_node("Body")
	var human_stats: Dictionary = _stats_for_team(MapSession.last_match_human_team)
	var record := Label.new()
	record.text = "Peak army %s · resources %s · unit trades %s / %s" % [
		_format_stat(human_stats, "peak_units"),
		_format_stat(human_stats, "resources_gathered"),
		_format_stat(human_stats, "units_killed"),
		_format_stat(human_stats, "units_lost"),
	]
	record.add_theme_font_size_override("font_size", 16)
	record.add_theme_color_override("font_color", COL_BONE_DIM)
	record.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl_body.add_child(record)
	var time_l := Label.new()
	time_l.text = "Recorded at %02d:%02d match time" % [
		int(_match_time) / 60, int(_match_time) % 60
	]
	time_l.add_theme_font_size_override("font_size", 14)
	time_l.add_theme_color_override("font_color", COL_BONE_DIM)
	tl_body.add_child(time_l)

	# Honors awarded.
	var honors := _make_panel("Honors awarded", "PER THE COMPACT'S HEARING")
	col.add_child(honors)
	var hb: VBoxContainer = honors.get_node("Body")
	var entries := [
		["Bridgewarden",     "Held the line against repeated raids.",      "✦"],
		["Levyspeaker",      "Maintained roster discipline through Tier II.", "◆"],
		["Patient Marshal",  "No hero lost on the field.",                 "◇"],
	]
	if not _is_victory:
		entries = [
			["Last Standard",  "Held a banner past the keep's fall.", "✦"],
			["Stubborn Levy",  "Refused rout under pressure.",       "◆"],
			["Witness",        "Logged the field for the next host.",  "◇"],
		]
	for entry in entries:
		hb.add_child(_make_honor_row(String(entry[0]), String(entry[1]), String(entry[2])))


func _make_honor_row(title: String, sub: String, glyph: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.custom_minimum_size = Vector2(0, 40)
	var g := Label.new()
	g.text = glyph
	g.add_theme_font_size_override("font_size", 22)
	g.add_theme_color_override("font_color", COL_BRASS)
	g.custom_minimum_size = Vector2(32, 0)
	hb.add_child(g)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 16)
	t.add_theme_color_override("font_color", COL_BONE)
	vb.add_child(t)
	var s := Label.new()
	s.text = sub
	s.add_theme_font_size_override("font_size", 15)
	s.add_theme_color_override("font_color", COL_BONE_DIM)
	vb.add_child(s)
	var xp := Label.new()
	xp.text = "+50 XP"
	xp.add_theme_font_size_override("font_size", 14)
	xp.add_theme_color_override("font_color", COL_BONE_DIM)
	hb.add_child(xp)
	var wrap := VBoxContainer.new()
	wrap.add_child(hb)
	var line := ColorRect.new()
	line.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	return wrap


func _build_footer() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = -64
	hb.offset_bottom = -32
	add_child(hb)

	var record := Label.new()
	record.text = "MATCH RECORD · %s VS %s" % [
		String(_player_faction_id).to_upper(),
		String(_foe_faction_id).to_upper(),
	]
	record.add_theme_font_size_override("font_size", 15)
	record.add_theme_color_override("font_color", COL_BONE_DIM)
	record.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(record)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	hb.add_child(actions)
	var codex := _make_button("Codex →", false)
	codex.pressed.connect(func():
		SceneTransition.go("res://scenes/codex_screen.tscn"))
	actions.add_child(codex)
	var rematch := _make_button("Rematch", false)
	rematch.pressed.connect(_on_rematch)
	actions.add_child(rematch)
	var new_game := _make_button("New Skirmish", true)
	new_game.pressed.connect(_on_new_skirmish)
	actions.add_child(new_game)


func _resolve_map_display_name() -> String:
	if MapSession.selected_map_path != "":
		var stem: String = MapSession.selected_map_path.get_file().get_basename()
		var parts: PackedStringArray = stem.replace("-", "_").split("_")
		var out := ""
		for w in parts:
			if w.is_empty():
				continue
			out += " " + w.substr(0, 1).to_upper() + w.substr(1)
		return out.strip_edges()
	return "Forest Crossing"


func _on_rematch() -> void:
	SceneTransition.go("res://scenes/loading_screen.tscn")


func _on_new_skirmish() -> void:
	MapSession.clear()
	SceneTransition.go("res://scenes/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_on_new_skirmish()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			_on_rematch()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_on_new_skirmish()
			get_viewport().set_input_as_handled()


# --- Helpers ---


func _make_panel(title: String, kicker: String) -> PanelContainer:
	# PanelContainer, not Panel: a bare Panel reports zero minimum size
	# inside a VBoxContainer, so stacked sections rendered on top of each
	# other. The container sizes itself to the Body; padding lives in the
	# stylebox content margins so get_node("Body") keeps resolving.
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.94)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.name = "Body"
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", COL_BONE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var k := Label.new()
	k.text = kicker
	k.add_theme_font_size_override("font_size", 14)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	head.add_child(k)
	var sep := ColorRect.new()
	sep.color = COL_OAK_LINE
	sep.custom_minimum_size = Vector2(0, 1)
	vb.add_child(sep)
	return p


func _make_button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 18)
	b.focus_mode = Control.FOCUS_NONE
	var bg: Color = Color(0.345, 0.267, 0.122, 1.0) if primary else Color(0.227, 0.188, 0.141, 1.0)
	var border: Color = COL_BRASS_DIM if primary else COL_OAK_LINE
	var fc: Color = Color(0.965, 0.933, 0.804, 1.0) if primary else COL_BONE
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", COL_BONE_DIM)
	b.add_theme_stylebox_override("normal", _btn_style(bg, border))
	b.add_theme_stylebox_override("hover", _btn_style(bg.lerp(Color(1, 1, 1), 0.08), COL_BRASS))
	b.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.1), COL_BRASS))
	b.add_theme_stylebox_override("disabled", _btn_style(Color(0.078, 0.075, 0.060, 0.74), Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.7)))
	return b


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


# --- Banner widget (inner class) ---


class _Banner:
	extends Control
	var field_color: Color = Color.WHITE
	var charge_color: Color = Color.BLACK
	var accent_color: Color = Color.WHITE
	var glyph: String = "chevron"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var notch: float = h * 0.10
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(0, 0),
			Vector2(w, 0),
			Vector2(w, h - notch),
			Vector2(w * 0.5, h),
			Vector2(0, h - notch),
		])
		draw_colored_polygon(pts, field_color)
		var line_pts := pts.duplicate()
		line_pts.append(pts[0])
		draw_polyline(line_pts, accent_color, 1.5, true)
		draw_rect(Rect2(0, 0, w, max(2.0, h * 0.04)), accent_color)
		var cx: float = w * 0.5
		var cy: float = h * 0.45
		var r: float = min(w, h) * 0.28
		match glyph:
			"chevron":
				var top := Vector2(cx, cy - r)
				var l := Vector2(cx - r, cy + r * 0.4)
				var rr := Vector2(cx + r, cy + r * 0.4)
				var ml := Vector2(cx - r * 0.45, cy + r * 0.55)
				var mr := Vector2(cx + r * 0.45, cy + r * 0.55)
				draw_colored_polygon(PackedVector2Array([top, rr, mr, ml, l]), charge_color)
			"sun":
				draw_circle(Vector2(cx, cy), r * 0.9, charge_color)
				for i in range(8):
					var a: float = i * PI / 4.0
					var p1 := Vector2(cx + cos(a) * r, cy + sin(a) * r)
					var p2 := Vector2(cx + cos(a) * r * 1.45, cy + sin(a) * r * 1.45)
					draw_line(p1, p2, charge_color, max(1.5, r * 0.10))
			"oak":
				var top2 := Vector2(cx, cy - r * 1.1)
				var bl := Vector2(cx - r, cy + r * 0.7)
				var br := Vector2(cx + r, cy + r * 0.7)
				draw_colored_polygon(PackedVector2Array([top2, br, bl]), charge_color)
				draw_rect(Rect2(cx - r * 0.15, cy + r * 0.5, r * 0.3, r * 0.55), charge_color)
			"circle":
				draw_circle(Vector2(cx, cy), r, charge_color)
				draw_arc(Vector2(cx, cy), r * 0.55, 0, TAU, 32, accent_color, max(1.0, r * 0.08))
			"disc":
				draw_circle(Vector2(cx, cy), r, charge_color)
			"antler":
				var stem_top := Vector2(cx, cy - r * 0.9)
				var stem_bot := Vector2(cx, cy + r * 0.6)
				draw_line(stem_top, stem_bot, charge_color, max(2.0, r * 0.18))
				for sgn in [-1.0, 1.0]:
					var p_a := Vector2(cx, cy - r * 0.5)
					var p_b := Vector2(cx + sgn * r * 0.7, cy - r * 0.9)
					var p_c := Vector2(cx + sgn * r * 1.0, cy - r * 0.3)
					draw_line(p_a, p_b, charge_color, max(2.0, r * 0.14))
					draw_line(p_b, p_c, charge_color, max(2.0, r * 0.14))
			"cog":
				draw_circle(Vector2(cx, cy), r, charge_color)
				for i in range(8):
					var a2: float = i * PI / 4.0
					var tooth := Rect2(
						cx + cos(a2) * r - r * 0.18,
						cy + sin(a2) * r - r * 0.18,
						r * 0.36, r * 0.36
					)
					draw_rect(tooth, charge_color)
				draw_circle(Vector2(cx, cy), r * 0.35, field_color)
			"paw":
				draw_circle(Vector2(cx, cy + r * 0.2), r * 0.75, charge_color)
				for i in range(4):
					var a3: float = -PI * 0.85 + i * (PI * 0.7 / 3.0)
					draw_circle(Vector2(cx + cos(a3) * r * 0.85, cy + sin(a3) * r * 0.85), r * 0.28, charge_color)
			_:
				draw_circle(Vector2(cx, cy), r * 0.7, charge_color)
