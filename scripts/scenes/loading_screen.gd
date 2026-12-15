extends Control
## LoadingScreen — bridge between strategic / setup screens and game.tscn.
##
## Ports the design at .../screens/loading.jsx — large faction banner
## centerpiece, archive tip on the left, milestone log on the right, master
## progress bar + Compact-factions pip row across the bottom.
## Progress reflects ResourceLoader's actual scene dependency load.
## Scene instantiation and match-world construction still run on the
## main thread; never claim that those phases are already complete.

const GAME_SCENE_PATH := "res://scenes/game.tscn"
const MAX_STARTING_MODELS := 24

const COL_BG := Color("#0a0805")
const COL_INK := Color(0.078, 0.075, 0.060, 1.0)
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_MOSS := Color(0.420, 0.541, 0.290, 1.0)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

# Archive snippets — one is picked at random each load. Each tuple:
# (kicker label, body, attribution).
const TIPS: Array = [
	[
		"Compact lore · Year 0 → 214",
		"The Compact is not a peace treaty. It is a set of informal understandings between the Eight that the borders established by the Eight Wars are not worth re-litigating in major war. Held for two hundred and fourteen years.",
		"— Lothenor grove archive, copy 3 of 8",
	],
	[
		"Battlefield discipline",
		"The longbow is a slow weapon. It punishes the host that closes too eagerly and rewards the host that holds. The Dardanor line is built on this fact.",
		"— Captain's primer, Ulpian muster-house",
	],
	[
		"On gold",
		"Gold buys boots, boots buy ground, ground buys time. Reverse the order at your peril.",
		"— Skadar ledger appendix, year 198",
	],
	[
		"Of the Vault",
		"The Vault of the Old Crown was sealed by no one because no one will admit having sealed it. It opens, says the rumour, only to a banner of the eighth field.",
		"— Maugrad broadside, undated",
	],
	[
		"Throng wages",
		"A soldier idle costs nothing but bread. A soldier marching costs bread and silver. A soldier killed costs the realm a name.",
		"— Daorson throng-clerk's table",
	],
	[
		"Cold endurance",
		"A Granmar shieldwall thaws once per day, at noon, and reforms by dusk. Plan your assault for the hour between.",
		"— Sahanar field memo, year 211",
	],
]

# These rows describe real resource-loader milestones, not simulated
# per-faction pools, shaders or map construction.
const MILESTONES: Array = [
	["Requesting the scene", "request · game.tscn"],
	["Reading scene resources", "load · dependencies"],
	["Starting models", "load · selected battlefield"],
]

# --- State ---
var _scene_requested: bool = false
var _scene_failed: bool = false
var _cancelled: bool = false
var _loaded_scene: PackedScene = null
var _last_progress: float = -1.0
var _art_paths: Array[String] = []
var _art_index: int = 0
var _art_pending_path: String = ""
var _art_warmed: Array[PackedScene] = []
var _art_ready: bool = false
var _art_skipped: int = 0
var _milestone_bars: Array = []      # Array of [bar_fill, percent_label, line_kicker, log_label]
var _master_bar: ColorRect
var _master_label: Label
var _has_routed: bool = false
var _player_id: StringName = &"dardanor"
var _factions: Dictionary = {}
var _faction_pip_entries: Array[Dictionary] = []


func _ready() -> void:
	_factions = FactionCatalogScript.faction_ui_map()
	_faction_pip_entries = FactionCatalogScript.faction_ui_entries()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player_id = FactionCatalogScript.normalize_faction_id(MapSession.selected_faction_design)
	if _player_id == &"":
		_player_id = &"dardanor"
	_build_background()
	_build_top_strip()
	_build_centerpiece()
	_build_tip_box()
	_build_milestone_log()
	_build_bottom_bar()
	_request_game_scene()
	set_process(true)


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Faded world map backdrop, very low alpha.
	var world := TextureRect.new()
	world.texture = load("res://maps/global/world.png")
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.modulate = Color(1, 1, 1, 0.12)
	add_child(world)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


func _build_top_strip() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 64
	hb.offset_bottom = 84
	add_child(hb)

	var left := Label.new()
	left.text = "LOADING MATCH"
	left.add_theme_font_size_override("font_size", 15)
	left.add_theme_color_override("font_color", COL_BONE_DIM)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)

	var right := Label.new()
	var fac: Dictionary = _factions.get(_player_id, _factions.get(&"dardanor", {}))
	var map_name := _resolve_map_display_name()
	right.text = "%s · %s" % [map_name.to_upper(), String(fac.name).to_upper()]
	right.add_theme_font_size_override("font_size", 15)
	right.add_theme_color_override("font_color", COL_BONE_DIM)
	hb.add_child(right)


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


func _build_centerpiece() -> void:
	var fac: Dictionary = _factions.get(_player_id, _factions.get(&"dardanor", {}))
	var card := Panel.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	card.offset_left = -320
	card.offset_right = 320
	card.offset_top = 130
	card.offset_bottom = 600
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(fac.field).darkened(0.4)
	sb.bg_color.a = 0.85
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", sb)
	add_child(card)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 56
	vb.offset_right = -56
	vb.offset_top = 32
	vb.offset_bottom = -32
	vb.add_theme_constant_override("separation", 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	var kicker := Label.new()
	kicker.text = "%s · %s" % [String(fac.name).to_upper(), String(fac.kicker).to_upper()]
	kicker.add_theme_font_size_override("font_size", 15)
	kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(kicker)

	var banner := _Banner.new()
	banner.field_color = Color(fac.field)
	banner.charge_color = Color(fac.charge)
	banner.accent_color = Color(fac.accent)
	banner.glyph = String(fac.glyph)
	banner.custom_minimum_size = Vector2(140, 200)
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(banner)

	var motto := Label.new()
	motto.text = "“%s”" % String(fac.motto)
	motto.add_theme_font_size_override("font_size", 22)
	motto.add_theme_color_override("font_color", COL_BONE_2)
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(motto)

	var attr := Label.new()
	attr.text = "— FIRST CLAUSE OF THE COMPACT"
	attr.add_theme_font_size_override("font_size", 15)
	attr.add_theme_color_override("font_color", COL_BONE_DIM)
	attr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(attr)


func _build_tip_box() -> void:
	var tip: Array = TIPS[randi() % TIPS.size()]
	var p := _make_panel(String(tip[0]), "FROM THE ARCHIVES")
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	p.offset_left = 64
	p.offset_top = -340
	p.offset_right = 64 + 700
	p.offset_bottom = -160
	add_child(p)

	var body: VBoxContainer = p.get_node("Body")
	var paragraph := Label.new()
	paragraph.text = String(tip[1])
	paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paragraph.add_theme_font_size_override("font_size", 16)
	paragraph.add_theme_color_override("font_color", COL_BONE_2)
	body.add_child(paragraph)

	var attr := Label.new()
	attr.text = String(tip[2])
	attr.add_theme_font_size_override("font_size", 15)
	attr.add_theme_color_override("font_color", COL_BONE_DIM)
	body.add_child(attr)


func _build_milestone_log() -> void:
	var p := _make_panel("Mustering the host", "BUILD · 0.4.7-ALPHA")
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.offset_left = -64 - 540
	p.offset_top = -340
	p.offset_right = -64
	p.offset_bottom = -160
	add_child(p)

	var body: VBoxContainer = p.get_node("Body")
	body.add_theme_constant_override("separation", 8)
	_milestone_bars.clear()
	for entry in MILESTONES:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		row.add_child(head)
		var label := Label.new()
		label.text = String(entry[0])
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", COL_BONE_DIM)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(label)
		var log := Label.new()
		log.text = String(entry[1])
		log.add_theme_font_size_override("font_size", 14)
		log.add_theme_color_override("font_color", COL_BONE_DIM)
		head.add_child(log)
		var pct := Label.new()
		pct.text = "0%"
		pct.add_theme_font_size_override("font_size", 15)
		pct.add_theme_color_override("font_color", COL_BRASS)
		pct.custom_minimum_size = Vector2(60, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(pct)

		# Track row.
		var track := Panel.new()
		track.custom_minimum_size = Vector2(0, 2)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = COL_OAK_LINE
		track.add_theme_stylebox_override("panel", tsb)
		row.add_child(track)
		var fill := ColorRect.new()
		fill.color = COL_BRASS
		fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fill.anchor_right = 0.0
		track.add_child(fill)

		body.add_child(row)
		_milestone_bars.append({"fill": fill, "track": track, "label": label, "pct": pct})


func _build_bottom_bar() -> void:
	var box := Control.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 64
	box.offset_right = -64
	box.offset_top = -130
	box.offset_bottom = -64
	add_child(box)

	var head := HBoxContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_bottom = 22
	box.add_child(head)
	var k := Label.new()
	k.text = "OVERALL"
	k.add_theme_font_size_override("font_size", 15)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(k)
	_master_label = Label.new()
	_master_label.text = "0% · requesting scene"
	_master_label.add_theme_font_size_override("font_size", 15)
	_master_label.add_theme_color_override("font_color", COL_BRASS)
	head.add_child(_master_label)

	# Master track.
	var track := Panel.new()
	track.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	track.offset_top = 30
	track.offset_bottom = 34
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = COL_OAK_LINE
	track.add_theme_stylebox_override("panel", tsb)
	box.add_child(track)
	_master_bar = ColorRect.new()
	_master_bar.color = COL_BRASS
	_master_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_master_bar.anchor_right = 0.0
	track.add_child(_master_bar)

	# Pip row + hint footer.
	var foot := HBoxContainer.new()
	foot.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	foot.offset_top = 50
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)

	# Faction marks are decorative, not fabricated load progress.
	for f in _faction_pip_entries:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(8, 8)
		pip.color = Color(f.charge)
		foot.add_child(pip)

	var pip_label := Label.new()
	pip_label.text = "THE EIGHT FACTIONS"
	pip_label.add_theme_font_size_override("font_size", 15)
	pip_label.add_theme_color_override("font_color", COL_BONE_DIM)
	pip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pip_label.name = "PipLabel"
	foot.add_child(pip_label)

	var hint := Label.new()
	hint.text = "PRESS ESC TO CANCEL"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", COL_BONE_DIM)
	foot.add_child(hint)


func _make_panel(title: String, kicker: String) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.92)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.name = "Body"
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 18
	vb.offset_right = -18
	vb.offset_top = 14
	vb.offset_bottom = -14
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


func _request_game_scene() -> void:
	_scene_failed = false
	_last_progress = -1.0
	var error: Error = SceneTransition.request_scene_preload(GAME_SCENE_PATH)
	_scene_requested = error == OK
	if not _scene_requested:
		_show_load_failure()
		return
	_update_progress(0.0)


func _process(_delta: float) -> void:
	if _cancelled:
		if not SceneTransition.is_busy():
			set_process(false)
			SceneTransition.go("res://scenes/main_menu.tscn")
		return
	if _scene_requested:
		var report: Dictionary = SceneTransition.poll_scene_preload(GAME_SCENE_PATH)
		var status: int = int(report.get("status", ResourceLoader.THREAD_LOAD_INVALID_RESOURCE))
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_update_progress(clampf(float(report.get("progress", 0.0)), 0.0, 0.99))
			ResourceLoader.THREAD_LOAD_LOADED:
				_scene_requested = false
				_loaded_scene = report.get("scene") as PackedScene
				if _loaded_scene != null:
					_update_progress(1.0)
					_begin_art_preload()
				else:
					_show_load_failure()
			_:
				_scene_requested = false
				_show_load_failure()
	if _loaded_scene != null and not _art_ready:
		_poll_art_preload()
	# The incoming smoke transition may still be busy when a cached
	# scene finishes instantly. Do not lose the outgoing transition.
	if _loaded_scene != null and _art_ready and not _has_routed and not SceneTransition.is_busy():
		_has_routed = true
		set_process(false)
		SceneTransition.go_packed(_loaded_scene, _art_warmed, true)


func _update_progress(progress: float) -> void:
	if progress == _last_progress:
		return
	_last_progress = progress
	var complete: bool = _loaded_scene != null
	_master_bar.anchor_right = progress
	_master_label.text = "100% · scene ready; preparing battlefield" if complete else "%d%% · loading scene resources" % int(progress * 100.0)
	var values: Array[float] = [1.0, progress, 0.0]
	for i: int in range(_milestone_bars.size()):
		var local: float = values[i]
		var entry: Dictionary = _milestone_bars[i]
		(entry.fill as ColorRect).anchor_right = local
		(entry.fill as ColorRect).color = COL_MOSS if local >= 1.0 else COL_BRASS
		(entry.label as Label).add_theme_color_override("font_color", COL_BONE if local > 0.0 else COL_BONE_DIM)
		(entry.pct as Label).text = "Done" if local >= 1.0 else "%d%%" % int(local * 100.0)
		(entry.pct as Label).add_theme_color_override("font_color", COL_MOSS if local >= 1.0 else COL_BRASS)


func _begin_art_preload() -> void:
	_art_paths.clear()
	_art_index = 0
	_art_skipped = 0
	_art_ready = false
	# Save restoration may contain different actors from the authored
	# map. Keep that path unchanged rather than preloading wrong models.
	if not MapSession.has_pending_match_snapshot():
		var game_script: GDScript = load("res://scripts/scenes/game_setup.gd")
		var world: GDScript = load("res://scripts/maps/map_world_builder.gd")
		var map: Dictionary = game_script.resolve_map_for_snapshot()
		for path: String in world.starting_art_paths(map):
			if ResourceLoader.exists(path, "PackedScene"):
				_art_paths.append(path)
			if _art_paths.size() >= MAX_STARTING_MODELS:
				break
	_update_art_progress()


func _poll_art_preload() -> void:
	if not _art_pending_path.is_empty():
		var report: Dictionary = SceneTransition.poll_scene_preload(_art_pending_path)
		if int(report.get("status", -1)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var scene: PackedScene = report.get("scene") as PackedScene
		if scene != null:
			_art_warmed.append(scene)
		else:
			_art_skipped += 1 # Optional art still uses its normal fallback.
		_art_pending_path = ""
		_art_index += 1
		_update_art_progress()
		return
	if _art_index < _art_paths.size():
		var path: String = _art_paths[_art_index]
		if SceneTransition.request_scene_preload(path) == OK:
			_art_pending_path = path
		else:
			_art_skipped += 1
			_art_index += 1
			_update_art_progress()
	else:
		_art_ready = true
		_update_art_progress()


func _update_art_progress() -> void:
	var ratio: float = float(_art_index) / float(_art_paths.size()) if not _art_paths.is_empty() else 1.0
	var entry: Dictionary = _milestone_bars[2]
	(entry.fill as ColorRect).anchor_right = ratio
	(entry.fill as ColorRect).color = COL_MOSS if _art_ready else COL_BRASS
	(entry.pct as Label).text = "%d/%d" % [_art_index, _art_paths.size()]
	(entry.label as Label).add_theme_color_override("font_color", COL_BONE)
	_master_bar.anchor_right = ratio
	if _art_ready:
		_master_label.text = "Models ready · preparing battlefield" if _art_skipped == 0 else "Models checked · %d fallback(s)" % _art_skipped
	else:
		_master_label.text = "Models · %d/%d checked" % [_art_index, _art_paths.size()]


func _discard_art_preload() -> void:
	if not _art_pending_path.is_empty():
		SceneTransition.discard_scene_preload(_art_pending_path)
		_art_pending_path = ""
	_art_warmed.clear()


func _show_load_failure() -> void:
	_scene_failed = true
	_master_label.text = "Scene load failed · R to retry · ESC to cancel"


func _exit_tree() -> void:
	if _scene_requested:
		SceneTransition.discard_scene_preload(GAME_SCENE_PATH)
	_discard_art_preload()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE and not _has_routed:
		if _scene_requested:
			SceneTransition.discard_scene_preload(GAME_SCENE_PATH)
			_scene_requested = false
		_loaded_scene = null
		_discard_art_preload()
		_cancelled = true
		_master_label.text = "Returning to menu"
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_R and _scene_failed and not _cancelled:
		_request_game_scene()
		get_viewport().set_input_as_handled()


# --- Banner widget (inner class) — same draw style as faction_select. ---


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
