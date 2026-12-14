extends Control
## FactionSelect — "Take a Banner" screen.
##
## Ports the design at /tmp/design_unpack/banners-of-the-eight/project/
## screens/faction-select.jsx — header, 4x2 banner grid on the left, big
## banner + heraldry + ethos + stats on the right, footer with Take Banner.
##
## All UI is built in code. Banners are drawn as flat geometry (field rect
## with a per-glyph charge) by the inline `_BannerDraw` helper class so we
## don't need imported textures for every faction tile.

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

const COL_BG := Color("#131313")
const COL_INK := Color(0.078, 0.075, 0.060, 1.0)
const COL_OAK := Color(0.165, 0.137, 0.106, 1.0)
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_EMBER := Color(0.831, 0.388, 0.294, 1.0)

const STAT_LABELS: Array = [
	["economy", "Economy"],
	["infantry", "Infantry"],
	["cavalry", "Cavalry"],
	["ranged", "Ranged"],
	["magic", "Magic"],
	["special", "Signature"],
]

# --- State ---
var _selected_index: int = 5  # Granmar, matching the design's focus
var _factions: Array[Dictionary] = []
var _tile_buttons: Array = []
var _detail_root: VBoxContainer
var _footer_kicker: Label


func _ready() -> void:
	_factions = FactionCatalogScript.faction_ui_entries()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_header()
	_build_grid()
	_build_detail_pane()
	_build_footer()
	_select(_selected_index)


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Calenmark world map as a faded parchment backdrop. Sits between the
	# solid bg and the foreground UI; mouse-through so tiles + buttons own
	# input.
	var world := TextureRect.new()
	world.texture = load("res://maps/global/world.png")
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.modulate = Color(1, 1, 1, 0.18)
	add_child(world)
	# Vignette to keep readable contrast under the UI.
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)


# --- Header (top, full width) ---


func _build_header() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = 32
	hb.offset_bottom = 92
	add_child(hb)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)

	var kicker := Label.new()
	kicker.text = "STEP 1 OF 3 · CHOOSE YOUR BANNER"
	kicker.add_theme_font_size_override("font_size", 15)
	kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	left.add_child(kicker)

	var title := Label.new()
	title.text = "Take a Banner"
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", COL_BONE)
	left.add_child(title)

	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 18)
	hb.add_child(right)

	var step := Label.new()
	step.text = "1 / 3"
	step.add_theme_font_size_override("font_size", 15)
	step.add_theme_color_override("font_color", COL_BONE_DIM)
	right.add_child(step)

	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	right.add_child(pips)
	for i in range(3):
		var pip := ColorRect.new()
		pip.color = COL_BRASS if i == 0 else COL_OAK_LINE
		pip.custom_minimum_size = Vector2(28, 4)
		pips.add_child(pip)

	var back := Button.new()
	back.text = "← Back"
	back.add_theme_font_size_override("font_size", 16)
	back.add_theme_color_override("font_color", COL_BONE_DIM)
	back.add_theme_color_override("font_hover_color", COL_BONE)
	back.flat = true
	back.pressed.connect(_on_back)
	right.add_child(back)


# --- Banner grid (left column) ---


func _build_grid() -> void:
	var wrap := GridContainer.new()
	wrap.columns = 4
	wrap.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	wrap.offset_left = 64
	wrap.offset_top = 160
	wrap.custom_minimum_size = Vector2(720, 0)
	wrap.add_theme_constant_override("h_separation", 16)
	wrap.add_theme_constant_override("v_separation", 16)
	add_child(wrap)

	_tile_buttons.clear()
	for i in range(_factions.size()):
		var tile := _make_tile(_factions[i], i)
		_tile_buttons.append(tile)
		wrap.add_child(tile)


func _make_tile(f: Dictionary, idx: int) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(165, 200)
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", _tile_style(false, f))
	btn.add_theme_stylebox_override("hover", _tile_style(true, f))
	btn.add_theme_stylebox_override("pressed", _tile_style(true, f))
	btn.pressed.connect(_select.bind(idx))

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 14
	vb.offset_right = -14
	vb.offset_top = 14
	vb.offset_bottom = -14
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var banner := _BannerDraw.new()
	banner.field_color = Color(f.field)
	banner.charge_color = Color(f.charge)
	banner.accent_color = Color(f.accent)
	banner.glyph = String(f.glyph)
	banner.custom_minimum_size = Vector2(64, 88)
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(banner)

	var name_label := Label.new()
	name_label.text = String(f.short)
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", COL_BONE)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_label)

	var sil := Label.new()
	sil.text = String(f.silhouette).to_upper()
	sil.add_theme_font_size_override("font_size", 11)
	sil.add_theme_color_override("font_color", COL_BONE_DIM)
	sil.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sil)

	return btn


func _tile_style(selected: bool, f: Dictionary) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if selected:
		var field: Color = Color(f.field)
		field.a = 0.20
		sb.bg_color = field
		sb.border_color = Color(f.charge)
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


# --- Detail pane (right column) ---


func _build_detail_pane() -> void:
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	root.offset_left = -1040
	root.offset_right = -64
	root.offset_top = 160
	root.offset_bottom = 880
	root.add_theme_constant_override("separation", 18)
	add_child(root)

	# Banner column
	var banner_col := VBoxContainer.new()
	banner_col.custom_minimum_size = Vector2(320, 0)
	banner_col.add_theme_constant_override("separation", 18)
	root.add_child(banner_col)

	var hero := _BannerDraw.new()
	hero.name = "HeroBanner"
	hero.custom_minimum_size = Vector2(320, 380)
	banner_col.add_child(hero)

	var heraldry := _build_panel("Heraldry", "FIELD · CHARGE · TRIM")
	banner_col.add_child(heraldry)

	var swatches := HBoxContainer.new()
	swatches.name = "Swatches"
	swatches.add_theme_constant_override("separation", 8)
	swatches.size_flags_vertical = Control.SIZE_EXPAND_FILL
	heraldry.get_node("Body").add_child(swatches)

	# Detail column
	_detail_root = VBoxContainer.new()
	_detail_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_root.add_theme_constant_override("separation", 14)
	root.add_child(_detail_root)


func _build_panel(title: String, kicker: String) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.137, 0.106, 0.92)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.name = "Body"
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 14
	vb.offset_right = -14
	vb.offset_top = 12
	vb.offset_bottom = -12
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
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


# --- Footer ---


func _build_footer() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hb.offset_left = 64
	hb.offset_right = -64
	hb.offset_top = -64
	hb.offset_bottom = -32
	add_child(hb)

	_footer_kicker = Label.new()
	_footer_kicker.add_theme_font_size_override("font_size", 15)
	_footer_kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	_footer_kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_footer_kicker)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	hb.add_child(actions)

	var compare := _make_button("Compare", false)
	actions.add_child(compare)
	var preview := _make_button("Preview unit", false)
	actions.add_child(preview)
	var take := _make_button("Take this Banner →", true)
	take.pressed.connect(_on_take)
	actions.add_child(take)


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
	b.add_theme_stylebox_override("normal", _btn_style(bg, border))
	b.add_theme_stylebox_override("hover", _btn_style(bg.lerp(Color(1, 1, 1), 0.08), COL_BRASS))
	b.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.1), COL_BRASS))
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


# --- Selection ---


func _select(idx: int) -> void:
	_selected_index = idx
	var f: Dictionary = _factions[idx]
	if has_node("/root/AudioDirector"):
		AudioDirector.play_faction_music(StringName(f.id), "selection")

	# Repaint all tiles for selected/normal styling.
	for i in range(_tile_buttons.size()):
		var btn: Button = _tile_buttons[i]
		var sel := i == idx
		var fac: Dictionary = _factions[i]
		btn.add_theme_stylebox_override("normal", _tile_style(sel, fac))
		btn.add_theme_stylebox_override("pressed", _tile_style(sel, fac))

	# Hero banner repaint.
	var hero: Node = find_child("HeroBanner", true, false)
	if hero is _BannerDraw:
		var hd: _BannerDraw = hero
		hd.field_color = Color(f.field)
		hd.charge_color = Color(f.charge)
		hd.accent_color = Color(f.accent)
		hd.glyph = String(f.glyph)
		hd.queue_redraw()

	# Heraldry swatches.
	var swatches: Node = find_child("Swatches", true, false)
	if swatches != null:
		for c in swatches.get_children():
			c.queue_free()
		for hex in [String(f.field), String(f.charge), String(f.accent)]:
			swatches.add_child(_make_swatch(hex))

	# Detail column body.
	for c in _detail_root.get_children():
		c.queue_free()
	_detail_root.add_child(_make_detail_header(f))
	_detail_root.add_child(_make_ethos_paragraph(f))
	_detail_root.add_child(_make_stats_row(f))

	_footer_kicker.text = "SELECTING %s · BANNER COLORS WILL LOCK FOR THIS MATCH" % String(f.name).to_upper()


func _make_swatch(hex: String) -> Control:
	var p := Panel.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 56)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(hex)
	sb.border_color = Color(0, 0, 0, 0.4)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = hex.to_upper()
	l.add_theme_font_size_override("font_size", 11)
	# Pick text color that survives on the swatch background.
	var bg := Color(hex)
	var luma := 0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b
	l.add_theme_color_override("font_color", Color(0.078, 0.075, 0.060) if luma > 0.5 else COL_BONE)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	l.offset_left = 6
	l.offset_top = -18
	l.offset_right = 80
	l.offset_bottom = -4
	p.add_child(l)
	return p


func _make_detail_header(f: Dictionary) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var meta := Label.new()
	meta.text = "%s · CAPITAL %s · POPULATION %s" % [
		String(f.formed).to_upper(), String(f.capital).to_upper(), String(f.population)
	]
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", COL_BONE_DIM)
	vb.add_child(meta)
	var name_l := Label.new()
	name_l.text = String(f.name)
	name_l.add_theme_font_size_override("font_size", 44)
	name_l.add_theme_color_override("font_color", COL_BONE)
	vb.add_child(name_l)
	var motto := Label.new()
	motto.text = "“%s”" % String(f.motto)
	motto.add_theme_font_size_override("font_size", 18)
	motto.add_theme_color_override("font_color", COL_BONE_2)
	vb.add_child(motto)
	return vb


func _make_ethos_paragraph(f: Dictionary) -> Control:
	var l := Label.new()
	l.text = String(f.ethos)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", COL_BONE_2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(620, 0)
	return l


func _make_stats_row(f: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	var stats_panel := _build_panel("Battlefield profile", "0 — 5 SCALE")
	stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_panel.custom_minimum_size = Vector2(280, 220)
	row.add_child(stats_panel)
	var stats_body: VBoxContainer = stats_panel.get_node("Body")
	for entry in STAT_LABELS:
		var key: String = String(entry[0])
		var label: String = String(entry[1])
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var name_l := Label.new()
		name_l.text = label
		name_l.add_theme_font_size_override("font_size", 18)
		name_l.add_theme_color_override("font_color", COL_BONE_2)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_l)
		var pip_color: Color = Color(f.charge) if String(f.charge) != "#16161a" else Color(0.863, 0.855, 0.804)
		line.add_child(_make_stat_pips(int(f[key]), pip_color))
		stats_body.add_child(line)
		var dash := ColorRect.new()
		dash.color = Color(COL_OAK_LINE.r, COL_OAK_LINE.g, COL_OAK_LINE.b, 0.5)
		dash.custom_minimum_size = Vector2(0, 1)
		stats_body.add_child(dash)

	var sig_panel := _build_panel("Signature", "IDENTITY AT A GLANCE")
	sig_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sig_panel.custom_minimum_size = Vector2(280, 220)
	row.add_child(sig_panel)
	var sig_body: VBoxContainer = sig_panel.get_node("Body")
	var sig := Label.new()
	sig.text = String(f.signature)
	sig.add_theme_font_size_override("font_size", 22)
	sig.add_theme_color_override("font_color", COL_BONE)
	sig_body.add_child(sig)
	var trait_kicker := Label.new()
	trait_kicker.text = "TRAIT"
	trait_kicker.add_theme_font_size_override("font_size", 14)
	trait_kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	sig_body.add_child(trait_kicker)
	var trait_l := Label.new()
	trait_l.text = String(f.trait)
	trait_l.add_theme_font_size_override("font_size", 18)
	trait_l.add_theme_color_override("font_color", COL_BONE_2)
	trait_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sig_body.add_child(trait_l)
	var leit_kicker := Label.new()
	leit_kicker.text = "LEITMOTIF"
	leit_kicker.add_theme_font_size_override("font_size", 14)
	leit_kicker.add_theme_color_override("font_color", COL_BONE_DIM)
	sig_body.add_child(leit_kicker)
	var leit := Label.new()
	leit.text = String(f.leitmotif)
	leit.add_theme_font_size_override("font_size", 16)
	leit.add_theme_color_override("font_color", COL_BONE)
	sig_body.add_child(leit)

	return row


func _make_stat_pips(value: int, color: Color) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	for i in range(5):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(12, 12)
		pip.color = color if i < value else Color(color.r, color.g, color.b, 0.18)
		hb.add_child(pip)
	return hb


# --- Actions ---


func _on_back() -> void:
	SceneTransition.go("res://scenes/main_menu.tscn")


func _on_take() -> void:
	var f: Dictionary = _factions[_selected_index]
	MapSession.set_human_faction(StringName(f.id))
	# Banner taken — advance to the strategic War Room (BFME2-style
	# region pick) instead of dropping straight into a tactical match.
	SceneTransition.go("res://scenes/war_room.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ui_cancel") or event.keycode == KEY_ESCAPE:
			_on_back()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_on_take()
			get_viewport().set_input_as_handled()


# --- Banner widget (inner class) ---
#
# Draws a hanging cloth banner with a per-faction glyph charge. Stays inside
# this script so the screen has no extra moving parts to scene-wire.

class _BannerDraw:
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
		# Hanging-banner shape: rectangle + bottom V notch.
		var notch: float = h * 0.10
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(0, 0),
			Vector2(w, 0),
			Vector2(w, h - notch),
			Vector2(w * 0.5, h),
			Vector2(0, h - notch),
		])
		draw_colored_polygon(pts, field_color)
		# Trim border.
		var line_pts := pts.duplicate()
		line_pts.append(pts[0])
		draw_polyline(line_pts, accent_color, 1.5, true)
		# Top crossbar accent.
		draw_rect(Rect2(0, 0, w, max(2.0, h * 0.04)), accent_color)
		# Charge glyph in centered region.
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
				# Triangular oak silhouette.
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
				# Two outward-curving lines from a stem.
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
