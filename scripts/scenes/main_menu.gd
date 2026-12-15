extends Control
## MainMenu
##
## Layout ports the Stitch design at
## docs/stitch_godot_tactical_rts/banners_of_the_eight_main_menu/.
## Anchors: title top-left, year badge top-right, central button slab on
## the left third, footer bottom.
##
## The Skirmish button routes to the dedicated setup flow. Settings routes
## to the dedicated preferences screen.

const DEFAULT_MAP_PATH := "res://maps/forest_crossing.json"
const FactionCatalogScript: GDScript = preload("res://scripts/data/faction_catalog.gd")

# Left dock geometry (2560x1440 design space).
const DOCK_LEFT := 64
const DOCK_WIDTH := 480
const DOCK_TOP := 56
const DOCK_BOTTOM := -64

# --- Stitch design system (docs/stitch_godot_tactical_rts/banners_of_the_eight_design_system/DESIGN.md) ---
const COL_BG := Color("#131313")
const COL_SURFACE := Color("#1f2020")
const COL_SURFACE_LOW := Color("#1b1c1c")
const COL_SURFACE_LOWEST := Color("#0e0e0e")
const COL_SURFACE_HIGH := Color("#2a2a2a")
const COL_OUTLINE := Color("#9b8f80")
const COL_OUTLINE_VARIANT := Color("#4f4539")
const COL_PRIMARY := Color("#eebf7a")           # burnished brass
const COL_PRIMARY_BRIGHT := Color("#ffddb1")
const COL_PRIMARY_DIM := Color("#b58b4c")
const COL_ON_SURFACE := Color("#e4e2e1")
const COL_ON_SURFACE_VARIANT := Color("#d3c4b4")
const COL_TERTIARY := Color("#c6c7c2")
const COL_TERTIARY_DIM := Color("#92938f")
const COL_ERROR := Color("#ffb4ab")

const FONT_HEADLINE_LG := 48
const FONT_HEADLINE_MD := 26
const FONT_HEADLINE_SM := 20
const FONT_BODY_LG := 18
const FONT_BODY_MD := 16
const FONT_LABEL_CAPS := 12

const SPACING_MARGIN_EDGE := 40
const SPACING_GUTTER := 24
const SPACING_PANEL_PADDING := 16
const SPACING_STACK_SM := 8
const SPACING_STACK_MD := 16
const SPACING_STACK_LG := 32

# --- Map state ---
var _maps: Array = []
var _map_index: int = 0

# --- UI refs ---
var _main_panel: Panel
var _skirmish_panel: Panel
var _skirmish_map_label: Label
var _skirmish_source_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	MapSession.clear()
	if has_node("/root/AudioDirector"):
		AudioDirector.play_main_theme("main_menu")

	_build_background()
	_build_hero_logo()
	_build_year_badge()
	_build_main_panel()
	_build_skirmish_panel()
	_build_footer()
	_refresh_map_list()


# --- Background ---


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Left-edge gradient seats the menu dock against the stage. A full-
	# screen flat overlay (the old approach) crushed the whole canvas to
	# near-black and flattened the hero art.
	var seat := TextureRect.new()
	seat.name = "DockSeat"
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0, 0)
	grad_tex.fill_to = Vector2(1, 0)
	seat.texture = grad_tex
	seat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seat.stretch_mode = TextureRect.STRETCH_SCALE
	seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seat.anchor_right = 0.52
	seat.anchor_bottom = 1.0
	add_child(seat)

	# Bottom gradient grounds the footer band.
	var floor_grad := Gradient.new()
	floor_grad.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.5)])
	floor_grad.offsets = PackedFloat32Array([0.0, 1.0])
	var floor_tex := GradientTexture2D.new()
	floor_tex.gradient = floor_grad
	floor_tex.fill_from = Vector2(0, 0)
	floor_tex.fill_to = Vector2(0, 1)
	var floor_rect := TextureRect.new()
	floor_rect.name = "FloorSeat"
	floor_rect.texture = floor_tex
	floor_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	floor_rect.stretch_mode = TextureRect.STRETCH_SCALE
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_rect.anchor_top = 0.86
	floor_rect.anchor_right = 1.0
	floor_rect.anchor_bottom = 1.0
	add_child(floor_rect)


# --- Hero logo (right side, centered — fills the empty stage) ---


func _build_hero_logo() -> void:
	var logo := TextureRect.new()
	logo.name = "HeroLogo"
	logo.texture = load("res://assets/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Anchor to the right half of the viewport, vertically centered.
	# Right block ~ 60%..98% horizontal, full vertical with edge gaps.
	logo.anchor_left = 0.45
	logo.anchor_right = 1.0
	logo.anchor_top = 0.04
	logo.anchor_bottom = 0.86
	logo.offset_left = 0
	logo.offset_right = -SPACING_MARGIN_EDGE
	logo.offset_top = SPACING_MARGIN_EDGE
	logo.offset_bottom = 0
	logo.modulate = Color(1, 1, 1, 0.95)
	add_child(logo)

	# Tagline beneath the wordmark.
	var tagline := Label.new()
	tagline.name = "Tagline"
	tagline.text = "EIGHT PEOPLES · ONE UNBROKEN LINE"
	tagline.add_theme_font_size_override("font_size", FONT_HEADLINE_SM)
	tagline.add_theme_color_override("font_color", COL_PRIMARY_DIM)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tagline.anchor_left = 0.45
	tagline.anchor_right = 1.0
	tagline.anchor_top = 0.86
	tagline.anchor_bottom = 0.9
	tagline.offset_right = -SPACING_MARGIN_EDGE
	add_child(tagline)


# --- Year badge (top-right) ---


func _build_year_badge() -> void:
	var badge := Panel.new()
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -340
	badge.offset_right = -SPACING_MARGIN_EDGE
	badge.offset_top = SPACING_MARGIN_EDGE
	badge.offset_bottom = SPACING_MARGIN_EDGE + 56
	badge.add_theme_stylebox_override("panel",
		_make_panel_style(COL_SURFACE_LOW, COL_OUTLINE_VARIANT, 2, true))
	add_child(badge)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = SPACING_PANEL_PADDING
	hb.offset_right = -SPACING_PANEL_PADDING
	hb.offset_top = 4
	hb.offset_bottom = -4
	hb.add_theme_constant_override("separation", SPACING_STACK_SM)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	badge.add_child(hb)

	var icon := Label.new()
	icon.text = "⧗"
	icon.add_theme_font_size_override("font_size", FONT_HEADLINE_SM)
	icon.add_theme_color_override("font_color", COL_PRIMARY)
	hb.add_child(icon)

	var lbl := Label.new()
	lbl.text = "Year 214 of the Compact"
	lbl.add_theme_font_size_override("font_size", FONT_HEADLINE_SM)
	lbl.add_theme_color_override("font_color", COL_ON_SURFACE)
	hb.add_child(lbl)


# --- Main panel (default state) ---


func _build_main_panel() -> void:
	_main_panel = _make_dock_panel()
	add_child(_main_panel)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = SPACING_STACK_LG + 8
	vb.offset_right = -(SPACING_STACK_LG + 8)
	vb.offset_top = SPACING_STACK_LG + 8
	vb.offset_bottom = -(SPACING_STACK_LG)
	vb.add_theme_constant_override("separation", SPACING_STACK_LG)
	_main_panel.add_child(vb)

	vb.add_child(_make_dock_header())

	# Primary actions
	var primary := VBoxContainer.new()
	primary.add_theme_constant_override("separation", SPACING_STACK_MD)
	vb.add_child(primary)

	_add_slab(primary, "⛨", "CAMPAIGN", _on_campaign, false)
	_add_slab(primary, "⚔", "SKIRMISH", _on_skirmish, false)
	_add_slab(primary, "▤", "MAP EDITOR", _on_editor, false)

	# Divider
	var divider := ColorRect.new()
	divider.color = COL_OUTLINE_VARIANT
	divider.custom_minimum_size = Vector2(0, 1)
	vb.add_child(divider)

	# Secondary actions
	var secondary := VBoxContainer.new()
	secondary.add_theme_constant_override("separation", SPACING_STACK_SM)
	vb.add_child(secondary)

	_add_link(secondary, "⚙", "Settings", _on_settings, false)
	var benchmark_button: Button = _add_link(secondary, "▥", "Benchmark", _on_benchmark, false)
	benchmark_button.name = "BenchmarkButton"
	_add_link(secondary, "⛨", "Banners", _on_banners, false)
	_add_link(secondary, "📖", "Codex", _on_codex, false)
	_add_link(secondary, "↩", "Exit", _on_quit, false)

	# Flexible gap pushes the faction strip + version line to the dock floor.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	vb.add_child(_make_faction_strip())

	var version := Label.new()
	version.text = "V%s · SKIRMISH PREVIEW" % String(ProjectSettings.get_setting("application/config/version", ""))
	version.add_theme_font_size_override("font_size", FONT_LABEL_CAPS)
	version.add_theme_color_override("font_color", COL_TERTIARY_DIM)
	vb.add_child(version)


func _make_dock_panel() -> Panel:
	# Full-height left dock: the menu column can never outgrow its frame
	# the way the old fixed-380px floating slab did.
	var panel := Panel.new()
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = DOCK_LEFT
	panel.offset_right = DOCK_LEFT + DOCK_WIDTH
	panel.offset_top = DOCK_TOP
	panel.offset_bottom = DOCK_BOTTOM
	panel.add_theme_stylebox_override("panel",
		_make_panel_style(COL_SURFACE, COL_OUTLINE_VARIANT, 2, true))
	return panel


func _make_dock_header() -> Control:
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", SPACING_STACK_SM)

	var kicker := Label.new()
	kicker.text = "THE CONTINENT OF CALENMARK"
	kicker.add_theme_font_size_override("font_size", FONT_LABEL_CAPS)
	kicker.add_theme_color_override("font_color", COL_PRIMARY_DIM)
	header.add_child(kicker)

	var title := Label.new()
	title.text = "Year of Disquiet"
	title.add_theme_font_size_override("font_size", FONT_HEADLINE_MD)
	title.add_theme_color_override("font_color", COL_ON_SURFACE)
	header.add_child(title)

	var rule := ColorRect.new()
	rule.color = COL_PRIMARY_DIM
	rule.custom_minimum_size = Vector2(56, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(rule)
	return header


func _make_faction_strip() -> Control:
	# The Eight, as accent-colored banner chips above the dock floor.
	var strip := VBoxContainer.new()
	strip.add_theme_constant_override("separation", SPACING_STACK_SM)

	var caption := Label.new()
	caption.text = "THE EIGHT"
	caption.add_theme_font_size_override("font_size", FONT_LABEL_CAPS)
	caption.add_theme_color_override("font_color", COL_TERTIARY)
	strip.add_child(caption)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SPACING_STACK_SM)
	strip.add_child(row)

	for entry: Dictionary in FactionCatalogScript.faction_ui_entries():
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(22, 34)
		chip.tooltip_text = String(entry.get("name", ""))
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		var accent := Color(String(entry.get("accent", "#9b8f80")))
		chip.add_theme_stylebox_override("panel",
			_make_panel_style(Color(accent.r, accent.g, accent.b, 0.85), COL_OUTLINE_VARIANT, 1, false))
		row.add_child(chip)
	return strip


# --- Skirmish sub-panel (hidden by default) ---


func _build_skirmish_panel() -> void:
	_skirmish_panel = _make_dock_panel()
	_skirmish_panel.visible = false
	add_child(_skirmish_panel)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = SPACING_STACK_LG
	vb.offset_right = -SPACING_STACK_LG
	vb.offset_top = SPACING_STACK_LG
	vb.offset_bottom = -SPACING_STACK_LG
	vb.add_theme_constant_override("separation", SPACING_STACK_LG)
	_skirmish_panel.add_child(vb)

	# Header row: back arrow + title
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", SPACING_STACK_MD)
	vb.add_child(header)

	var back := Button.new()
	back.text = "←"
	back.custom_minimum_size = Vector2(40, 40)
	_style_slab_button(back)
	back.pressed.connect(_on_back_to_main)
	header.add_child(back)

	var hdr_label := Label.new()
	hdr_label.text = "SKIRMISH"
	hdr_label.add_theme_font_size_override("font_size", FONT_HEADLINE_MD)
	hdr_label.add_theme_color_override("font_color", COL_PRIMARY)
	hdr_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(hdr_label)

	# Map cycler row
	var cycler_caption := Label.new()
	cycler_caption.text = "MAP"
	cycler_caption.add_theme_font_size_override("font_size", FONT_LABEL_CAPS)
	cycler_caption.add_theme_color_override("font_color", COL_TERTIARY)
	vb.add_child(cycler_caption)

	var cycler_hb := HBoxContainer.new()
	cycler_hb.add_theme_constant_override("separation", SPACING_STACK_SM)
	cycler_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(cycler_hb)

	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(48, 40)
	_style_slab_button(prev_btn)
	prev_btn.pressed.connect(_on_prev_map)
	cycler_hb.add_child(prev_btn)

	_skirmish_map_label = Label.new()
	_skirmish_map_label.text = "—"
	_skirmish_map_label.custom_minimum_size = Vector2(220, 40)
	_skirmish_map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skirmish_map_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skirmish_map_label.add_theme_font_size_override("font_size", FONT_HEADLINE_SM)
	_skirmish_map_label.add_theme_color_override("font_color", COL_ON_SURFACE)
	cycler_hb.add_child(_skirmish_map_label)

	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(48, 40)
	_style_slab_button(next_btn)
	next_btn.pressed.connect(_on_next_map)
	cycler_hb.add_child(next_btn)

	_skirmish_source_label = Label.new()
	_skirmish_source_label.text = ""
	_skirmish_source_label.add_theme_font_size_override("font_size", FONT_LABEL_CAPS)
	_skirmish_source_label.add_theme_color_override("font_color", COL_TERTIARY_DIM)
	_skirmish_source_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_skirmish_source_label)

	# Begin button
	var begin := Button.new()
	begin.text = "BEGIN BATTLE"
	begin.custom_minimum_size = Vector2(0, 56)
	_style_slab_button(begin, true)  # primary variant
	begin.pressed.connect(_on_start)
	vb.add_child(begin)


# --- Footer ---


func _build_footer() -> void:
	var footer := HBoxContainer.new()
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = SPACING_MARGIN_EDGE
	footer.offset_right = -SPACING_MARGIN_EDGE
	footer.offset_top = -32
	footer.offset_bottom = -SPACING_STACK_SM
	add_child(footer)

	var copyright := Label.new()
	copyright.text = "© 214 COMPACT ERA · CALENMARK CARTOGRAPHY GUILD"
	copyright.add_theme_font_size_override("font_size", FONT_LABEL_CAPS)
	copyright.add_theme_color_override("font_color", COL_TERTIARY)
	copyright.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(copyright)

	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", SPACING_GUTTER)
	footer.add_child(links)

	for label in ["TERMS OF WAR", "EMPIRE PRIVACY"]:
		var l := Label.new()
		l.text = label
		l.add_theme_font_size_override("font_size", FONT_LABEL_CAPS)
		l.add_theme_color_override("font_color", COL_TERTIARY_DIM)
		links.add_child(l)


# --- Helpers ---


func _add_slab(parent: Container, glyph: String, label_text: String, callback: Callable, disabled: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 56)
	_style_slab_button(btn)
	btn.disabled = disabled
	btn.pressed.connect(callback)
	parent.add_child(btn)

	# We need a custom inner layout (icon-left + label-center + chevron-right),
	# so we attach a HBoxContainer as a child of the button via a Control
	# overlay that ignores mouse to keep button clicks intact.
	var overlay := HBoxContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.offset_left = SPACING_PANEL_PADDING
	overlay.offset_right = -SPACING_PANEL_PADDING
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_theme_constant_override("separation", SPACING_STACK_MD)
	btn.add_child(overlay)

	var icon := Label.new()
	icon.text = glyph
	icon.add_theme_font_size_override("font_size", FONT_HEADLINE_SM)
	icon.add_theme_color_override("font_color", COL_PRIMARY if not disabled else COL_OUTLINE_VARIANT)
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.custom_minimum_size = Vector2(28, 0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(icon)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", FONT_HEADLINE_MD)
	lbl.add_theme_color_override("font_color", COL_ON_SURFACE if not disabled else COL_OUTLINE)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(lbl)

	var chev := Label.new()
	chev.text = "›"
	chev.add_theme_font_size_override("font_size", FONT_HEADLINE_SM)
	chev.add_theme_color_override("font_color", COL_OUTLINE_VARIANT)
	chev.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(chev)

	# Hide the button's own text since we've replaced it with the overlay.
	btn.text = ""
	if disabled:
		btn.tooltip_text = "%s unavailable" % label_text
	return btn


func _add_link(parent: Container, glyph: String, label_text: String, callback: Callable, disabled: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 32)
	_style_link_button(btn)
	btn.disabled = disabled
	btn.pressed.connect(callback)
	parent.add_child(btn)

	var overlay := HBoxContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.offset_left = SPACING_PANEL_PADDING
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_theme_constant_override("separation", SPACING_STACK_SM)
	btn.add_child(overlay)

	var icon := Label.new()
	icon.text = glyph
	icon.add_theme_font_size_override("font_size", FONT_BODY_LG)
	icon.add_theme_color_override("font_color", COL_ON_SURFACE_VARIANT if not disabled else COL_OUTLINE_VARIANT)
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.custom_minimum_size = Vector2(20, 0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(icon)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", FONT_BODY_LG)
	lbl.add_theme_color_override("font_color", COL_ON_SURFACE_VARIANT if not disabled else COL_OUTLINE)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(lbl)

	btn.text = ""
	if disabled:
		btn.tooltip_text = "%s unavailable" % label_text
	return btn


func _style_slab_button(btn: Button, primary: bool = false) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg: Color = COL_SURFACE_LOW if not primary else COL_SURFACE_HIGH
	var border: Color = COL_OUTLINE_VARIANT if not primary else COL_PRIMARY
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 2, false))
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg, COL_PRIMARY, 2, false))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(COL_SURFACE_LOWEST, COL_PRIMARY_DIM, 2, false))
	btn.add_theme_stylebox_override("disabled", _make_panel_style(COL_SURFACE_LOW, COL_OUTLINE_VARIANT, 2, false))
	btn.add_theme_color_override("font_color", COL_PRIMARY if primary else COL_ON_SURFACE)
	btn.add_theme_color_override("font_hover_color", COL_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", COL_OUTLINE)


func _style_link_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", sb)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(COL_SURFACE_HIGH.r, COL_SURFACE_HIGH.g, COL_SURFACE_HIGH.b, 0.4)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("disabled", sb)


func _make_panel_style(bg: Color, border: Color, border_width: int, shadow: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	if shadow:
		sb.shadow_color = Color(0, 0, 0, 0.65)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 4)
	return sb


# --- Map list ---


func _refresh_map_list() -> void:
	_maps = []
	var MapRegistryScript: GDScript = load("res://scripts/maps/map_registry.gd")
	_maps.append_array(MapRegistryScript.list_builtin_maps())
	_maps.append_array(MapRegistryScript.list_user_maps())
	if _maps.is_empty():
		_maps.append({"id": "forest_crossing", "display_name": "Forest Crossing", "path": DEFAULT_MAP_PATH, "source": "builtin"})
	_map_index = clamp(_map_index, 0, _maps.size() - 1)
	_render_selected()


func _render_selected() -> void:
	if _maps.is_empty() or _skirmish_map_label == null:
		return
	var entry: Dictionary = _maps[_map_index]
	_skirmish_map_label.text = String(entry.get("display_name", entry.get("id", "Untitled")))
	_skirmish_source_label.text = "%s  ·  %d / %d" % [String(entry.get("source", "")).to_upper(), _map_index + 1, _maps.size()]


func _on_prev_map() -> void:
	if _maps.is_empty():
		return
	_map_index = (_map_index - 1 + _maps.size()) % _maps.size()
	_render_selected()


func _on_next_map() -> void:
	if _maps.is_empty():
		return
	_map_index = (_map_index + 1) % _maps.size()
	_render_selected()


func _start_selected_map() -> void:
	if _maps.is_empty():
		MapSession.select_builtin(DEFAULT_MAP_PATH)
		return
	var entry: Dictionary = _maps[_map_index]
	if String(entry.get("source", "")) == "user":
		MapSession.select_user_map(String(entry.get("id", "")))
	else:
		MapSession.select_builtin(String(entry.get("path", DEFAULT_MAP_PATH)))


# --- Button handlers ---


func _on_campaign() -> void:
	# Campaign starts at "Take a Banner"; taking one advances into War Room.
	SceneTransition.go("res://scenes/faction_select.tscn")


func _on_skirmish() -> void:
	# Old inline cycler is preserved as a fallback (still wired) but the
	# default action now opens the dedicated three-column setup screen.
	SceneTransition.go("res://scenes/skirmish_setup.tscn")


func _on_back_to_main() -> void:
	_skirmish_panel.visible = false
	_main_panel.visible = true


func _on_editor() -> void:
	SceneTransition.go("res://scenes/map_editor.tscn")


func _on_settings() -> void:
	SceneTransition.go("res://scenes/settings_screen.tscn")


func _on_benchmark() -> void:
	SceneTransition.go("res://scenes/crown_benchmark.tscn")


func _on_codex() -> void:
	SceneTransition.go("res://scenes/codex_screen.tscn")


func _on_banners() -> void:
	SceneTransition.go("res://scenes/banners_screen.tscn")


func _on_start() -> void:
	_start_selected_map()
	SceneTransition.go("res://scenes/loading_screen.tscn")


func _on_quit() -> void:
	get_tree().quit()
