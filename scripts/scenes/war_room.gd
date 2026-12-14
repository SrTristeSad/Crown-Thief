extends Control
## WarRoom — strategic meta-layer in the spirit of BFME2's War of the Ring.
##
## Big illustrated parchment of Calenmark fills the screen. Each capital and
## the Vault of the Old Crown is a clickable hotspot; selecting one opens a
## region card on the right with garrison + income + relations vs the
## chosen banner. "Launch Battle" drops into the tactical match (game.tscn)
## using the chosen faction.
##
## Turn resolution is deterministic: End Turn applies controlled-holding
## income, advances hostile garrison pressure, refreshes the strategic chips,
## and keeps tactical launch selection pointed at the refreshed region.

const COL_BG := Color("#0a0805")
const COL_INK := Color(0.078, 0.075, 0.060, 1.0)
const COL_OAK := Color(0.165, 0.137, 0.106, 1.0)
const COL_OAK_LINE := Color(0.290, 0.239, 0.173, 1.0)
const COL_BONE := Color(0.925, 0.894, 0.816, 1.0)
const COL_BONE_2 := Color(0.804, 0.769, 0.678, 1.0)
const COL_BONE_DIM := Color(0.545, 0.506, 0.439, 1.0)
const COL_BRASS := Color(0.788, 0.627, 0.384, 1.0)
const COL_BRASS_DIM := Color(0.541, 0.435, 0.263, 1.0)
const COL_EMBER := Color(0.831, 0.388, 0.294, 1.0)
const COL_MOSS := Color(0.420, 0.541, 0.290, 1.0)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")
const MapCatalogScript := preload("res://scripts/data/map_catalog.gd")

const STARTING_TREASURY := 1200
const STARTING_ARMIES := 3

# Status copy per relation kind. The "your_capital" / "ally" / "hostile" /
# "neutral" / "vault" tag determines pin color and panel chrome.
const STATUS: Dictionary = {
	"your_capital": {"label": "YOUR CAPITAL", "color": Color(0.788, 0.627, 0.384)},
	"ally": {"label": "ALLY · UNDER THE COMPACT", "color": Color(0.420, 0.541, 0.290)},
	"hostile": {"label": "HOSTILE", "color": Color(0.831, 0.388, 0.294)},
	"neutral": {"label": "NEUTRAL", "color": Color(0.545, 0.506, 0.439)},
	"vault": {"label": "SEALED · THE VAULT", "color": Color(0.788, 0.627, 0.384)},
}

# --- State ---
var _selected_region: Dictionary = {}
var _player_faction_id: StringName = &""
var _player_faction_name: String = ""
var _regions: Array[Dictionary] = []
var _factions: Dictionary = {}
var _hotspots: Array = []
var _turn: int = 1
var _year: int = 214
var _treasury: int = STARTING_TREASURY
var _field_armies: int = STARTING_ARMIES
var _detail_root: VBoxContainer
var _launch_button: Button
var _end_turn_button: Button
var _turn_label: Label
var _treasury_label: Label
var _army_label: Label
var _holding_label: Label
var _advisor_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_factions = FactionCatalogScript.faction_ui_map()
	_player_faction_id = FactionCatalogScript.normalize_faction_id(MapSession.selected_faction_design)
	if _player_faction_id == &"":
		_player_faction_id = &"dardanor"
		MapSession.set_human_faction(_player_faction_id)
	_player_faction_name = _faction_display_name(_player_faction_id, "the Compact")
	_regions = _build_region_state()
	_build_background()
	_build_world_map()
	_build_top_bar()
	_build_detail_panel()
	_build_footer()
	# Pick the player's home region by default; otherwise the Vault.
	var initial: Dictionary = _find_player_region()
	if initial.is_empty():
		initial = _regions[4]  # Vault
	_select_region(initial)


# --- Background ---


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


# --- World map + hotspots ---


func _build_world_map() -> void:
	# The world map fills the left ~70% of the screen so the right gutter
	# can carry the region detail card without overlapping the parchment.
	var holder := Control.new()
	holder.name = "MapHolder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.offset_left = 24
	holder.offset_top = 96
	holder.offset_right = -420
	holder.offset_bottom = -88
	add_child(holder)

	var tex := TextureRect.new()
	tex.texture = load("res://maps/global/world.png")
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tex)

	# Brass frame around the map area.
	var frame := Panel.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = COL_BRASS_DIM
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	frame.add_theme_stylebox_override("panel", sb)
	holder.add_child(frame)

	# Hotspot pins.
	_hotspots.clear()
	for r in _regions:
		var pin := _make_hotspot(r)
		pin.anchor_left = float(r.x)
		pin.anchor_right = float(r.x)
		pin.anchor_top = float(r.y)
		pin.anchor_bottom = float(r.y)
		pin.offset_left = -22
		pin.offset_right = 22
		pin.offset_top = -22
		pin.offset_bottom = 22
		holder.add_child(pin)
		_hotspots.append({"region": r, "node": pin})


func _make_hotspot(r: Dictionary) -> Button:
	var status: String = String(r.status)
	var ring_color: Color = STATUS[status].color if STATUS.has(status) else COL_BRASS_DIM
	# Bias pin color: vault uses brass, your_capital uses your charge color.
	if status == "your_capital":
		ring_color = Color(r.charge)
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", _pin_style(ring_color, false))
	btn.add_theme_stylebox_override("hover", _pin_style(ring_color, true))
	btn.add_theme_stylebox_override("pressed", _pin_style(ring_color, true))
	btn.tooltip_text = "%s · %s" % [String(r.name), String(r.region)]
	btn.pressed.connect(_select_region_by_id.bind(StringName(String(r.id))))
	# Inner charge color dot.
	var dot := ColorRect.new()
	dot.color = Color(r.charge)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.offset_left = -7
	dot.offset_right = 7
	dot.offset_top = -7
	dot.offset_bottom = 7
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(dot)
	return btn


func _pin_style(ring: Color, hover: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.62)
	sb.border_color = ring
	var w: int = 3 if hover else 2
	sb.border_width_left = w
	sb.border_width_right = w
	sb.border_width_top = w
	sb.border_width_bottom = w
	sb.corner_radius_top_left = 22
	sb.corner_radius_top_right = 22
	sb.corner_radius_bottom_left = 22
	sb.corner_radius_bottom_right = 22
	return sb


# --- Top bar ---


func _build_top_bar() -> void:
	var bar := Panel.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 24
	bar.offset_right = -24
	bar.offset_top = 24
	bar.offset_bottom = 80
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.92)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	bar.add_theme_stylebox_override("panel", sb)
	add_child(bar)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 22
	hb.offset_right = -22
	hb.offset_top = 8
	hb.offset_bottom = -8
	hb.add_theme_constant_override("separation", 22)
	bar.add_child(hb)

	# Left: kicker + title
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	hb.add_child(left)
	_turn_label = Label.new()
	_turn_label.name = "WarRoomTurnLabel"
	_turn_label.text = _turn_header_text()
	_turn_label.add_theme_font_size_override("font_size", 14)
	_turn_label.add_theme_color_override("font_color", COL_BRASS)
	left.add_child(_turn_label)
	var title := Label.new()
	var leader := _player_faction_name
	if leader == "":
		leader = "The Compact"
	title.text = "%s · the field is yours to take" % leader
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", COL_BONE)
	left.add_child(title)

	# Center: treasury / strength chips
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 12)
	hb.add_child(chips)
	var treasury_chip := _make_chip("◆ TREASURY", str(_treasury))
	chips.add_child(treasury_chip)
	_treasury_label = treasury_chip.find_child("Value", true, false) as Label
	if _treasury_label != null:
		_treasury_label.name = "TreasuryValue"
	var army_chip := _make_chip("⚔ ARMIES", str(_field_armies))
	chips.add_child(army_chip)
	_army_label = army_chip.find_child("Value", true, false) as Label
	if _army_label != null:
		_army_label.name = "ArmyValue"
	var holding_chip := _make_chip("⚐ HOLDINGS", str(_player_holding_count()))
	chips.add_child(holding_chip)
	_holding_label = holding_chip.find_child("Value", true, false) as Label
	if _holding_label != null:
		_holding_label.name = "HoldingsValue"

	# Right: turn resolution + back to menu
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	hb.add_child(actions)
	var end_turn := _make_button("End Turn ▸", false)
	end_turn.name = "EndTurnButton"
	end_turn.tooltip_text = "Resolve treasury and region pressure."
	end_turn.pressed.connect(_on_end_turn)
	actions.add_child(end_turn)
	_end_turn_button = end_turn
	var back_btn := _make_button("Menu", false)
	back_btn.pressed.connect(_on_back)
	actions.add_child(back_btn)
	_repaint_strategic_chips()


func _make_chip(label: String, value: String) -> Control:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.137, 0.106, 0.82)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(120, 40)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 10
	vb.offset_right = -10
	vb.offset_top = 4
	vb.offset_bottom = -4
	vb.add_theme_constant_override("separation", 0)
	p.add_child(vb)
	var k := Label.new()
	k.text = label
	k.add_theme_font_size_override("font_size", 11)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	vb.add_child(k)
	var v := Label.new()
	v.name = "Value"
	v.text = value
	v.add_theme_font_size_override("font_size", 18)
	v.add_theme_color_override("font_color", COL_BONE)
	vb.add_child(v)
	return p


# --- Detail panel (right gutter) ---


func _build_detail_panel() -> void:
	var card := Panel.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	card.offset_left = -396
	card.offset_right = -24
	card.offset_top = 96
	card.offset_bottom = -88
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.075, 0.060, 0.94)
	sb.border_color = COL_OAK_LINE
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	card.add_theme_stylebox_override("panel", sb)
	add_child(card)

	_detail_root = VBoxContainer.new()
	_detail_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_root.offset_left = 18
	_detail_root.offset_right = -18
	_detail_root.offset_top = 18
	_detail_root.offset_bottom = -18
	_detail_root.add_theme_constant_override("separation", 12)
	card.add_child(_detail_root)


func _select_region(r: Dictionary) -> void:
	_selected_region = r
	# Repaint hotspot rings to mark the selected one.
	for entry in _hotspots:
		var node: Button = entry.node
		var reg: Dictionary = entry.region
		var status: String = String(reg.status)
		var ring: Color = STATUS[status].color if STATUS.has(status) else COL_BRASS_DIM
		if status == "your_capital":
			ring = Color(reg.charge)
		var selected: bool = String(reg.id) == String(r.id)
		node.add_theme_stylebox_override("normal", _pin_style(ring, selected))

	# Repaint detail.
	for c in _detail_root.get_children():
		c.queue_free()

	var status_meta: Dictionary = STATUS.get(String(r.status), {"label": "—", "color": COL_BONE_DIM})
	var kicker := Label.new()
	kicker.text = String(status_meta.label)
	kicker.add_theme_font_size_override("font_size", 14)
	kicker.add_theme_color_override("font_color", status_meta.color)
	_detail_root.add_child(kicker)

	var name_l := Label.new()
	name_l.text = String(r.name)
	name_l.add_theme_font_size_override("font_size", 28)
	name_l.add_theme_color_override("font_color", COL_BONE)
	_detail_root.add_child(name_l)

	var region_l := Label.new()
	region_l.text = String(r.region).to_upper()
	region_l.add_theme_font_size_override("font_size", 14)
	region_l.add_theme_color_override("font_color", COL_BONE_DIM)
	_detail_root.add_child(region_l)

	# Banner stripe.
	var stripe := Panel.new()
	stripe.custom_minimum_size = Vector2(0, 6)
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(r.field)
	ssb.border_color = Color(r.charge)
	ssb.border_width_left = 0
	ssb.border_width_right = 0
	ssb.border_width_top = 0
	ssb.border_width_bottom = 1
	stripe.add_theme_stylebox_override("panel", ssb)
	_detail_root.add_child(stripe)

	# Holding faction.
	var fac_id: StringName = StringName(String(r.faction))
	var fac_name: String = "Unaligned"
	if fac_id != &"":
		fac_name = _faction_display_name(fac_id, String(fac_id))
	_detail_root.add_child(_make_kv("Held by", fac_name))
	_detail_root.add_child(_make_kv("Garrison", "%d levy" % int(r.garrison)))
	_detail_root.add_child(_make_kv("Income", "%d gold / turn" % int(r.income)))

	# Flavor paragraph.
	var div := ColorRect.new()
	div.color = COL_OAK_LINE
	div.custom_minimum_size = Vector2(0, 1)
	_detail_root.add_child(div)
	var flavor := Label.new()
	flavor.text = String(r.flavor)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.add_theme_font_size_override("font_size", 18)
	flavor.add_theme_color_override("font_color", COL_BONE_2)
	_detail_root.add_child(flavor)

	# Update launch button affordance.
	if _launch_button != null:
		_launch_button.disabled = not _can_launch_region(r)
		_launch_button.text = "Launch Battle: %s →" % String(r.name)


func _select_region_by_id(region_id: StringName) -> void:
	var region: Dictionary = _region_by_id(region_id)
	if not region.is_empty():
		_select_region(region)


func _make_kv(key: String, value: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	var k := Label.new()
	k.text = key.to_upper()
	k.add_theme_font_size_override("font_size", 14)
	k.add_theme_color_override("font_color", COL_BONE_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(k)
	var v := Label.new()
	v.text = value
	v.add_theme_font_size_override("font_size", 18)
	v.add_theme_color_override("font_color", COL_BONE)
	hb.add_child(v)
	return hb


# --- Footer (bottom strip with launch + advisor flavor) ---


func _build_footer() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hb.offset_left = 24
	hb.offset_right = -24
	hb.offset_top = -64
	hb.offset_bottom = -24
	add_child(hb)

	_advisor_label = Label.new()
	_advisor_label.name = "WarRoomAdvisorLabel"
	_advisor_label.text = "Pick a region. The Eight watch — and so do their accountants."
	_advisor_label.add_theme_font_size_override("font_size", 16)
	_advisor_label.add_theme_color_override("font_color", COL_BONE_DIM)
	_advisor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_advisor_label)

	_launch_button = _make_button("Launch Battle →", true)
	_launch_button.pressed.connect(_on_launch)
	hb.add_child(_launch_button)


# --- Actions ---


func _on_back() -> void:
	SceneTransition.go("res://scenes/main_menu.tscn")


func _on_launch() -> void:
	if _selected_region.is_empty():
		return
	if not _can_launch_region(_selected_region):
		return
	var map: Dictionary = _battle_map_for_region(_selected_region)
	var path: String = String(map.get("path", ""))
	if path.is_empty():
		var default_map: Dictionary = MapCatalogScript.default_map()
		path = String(default_map.get("path", "res://maps/forest_crossing.json"))
	var defender_faction: StringName = _defender_faction_for_region(_selected_region, map)
	MapSession.select_builtin(path)
	MapSession.select_factions(_player_faction_id, defender_faction)
	SceneTransition.go("res://scenes/loading_screen.tscn")


func _on_end_turn() -> void:
	var selected_id: StringName = StringName(String(_selected_region.get("id", "")))
	var summary: Dictionary = _advance_turn_state()
	_repaint_strategic_chips()
	if selected_id != &"":
		var refreshed: Dictionary = _region_by_id(selected_id)
		if not refreshed.is_empty():
			_select_region(refreshed)
	if _advisor_label != null:
		_advisor_label.text = "Turn %d resolved. Treasury +%d; hostile garrisons +%d." % [
			int(summary.get("turn", _turn)),
			int(summary.get("income", 0)),
			int(summary.get("pressure", 0)),
		]


func _advance_turn_state() -> Dictionary:
	_turn += 1
	if _turn > 1 and (_turn - 1) % 4 == 0:
		_year += 1
	var income: int = _income_per_turn()
	_treasury += income
	var pressure: int = _advance_region_pressure()
	if _turn > 1 and (_turn - 1) % 3 == 0:
		_field_armies += 1
	return {
		"turn": _turn,
		"year": _year,
		"income": income,
		"pressure": pressure,
		"armies": _field_armies,
	}


func _advance_region_pressure() -> int:
	var pressure: int = 0
	for i in range(_regions.size()):
		var region: Dictionary = _regions[i]
		var status: String = String(region.get("status", ""))
		if status == "hostile":
			var hostile_gain: int = 8 + int((i + _turn) % 3) * 4
			region["garrison"] = int(region.get("garrison", 0)) + hostile_gain
			pressure += hostile_gain
		elif status == "neutral":
			region["garrison"] = int(region.get("garrison", 0)) + 2
		elif status == "vault":
			region["garrison"] = int(region.get("garrison", 0)) + 1
		_regions[i] = region
	return pressure


func _income_per_turn() -> int:
	var income: int = 0
	for region: Dictionary in _regions:
		if _is_controlled_holding(region):
			income += int(region.get("income", 0))
	return income


func _player_holding_count() -> int:
	var count: int = 0
	for region: Dictionary in _regions:
		if _is_controlled_holding(region):
			count += 1
	return count


func _is_controlled_holding(region: Dictionary) -> bool:
	var status: String = String(region.get("status", ""))
	return status == "your_capital" or status == "ally"


func _repaint_strategic_chips() -> void:
	if _turn_label != null:
		_turn_label.text = _turn_header_text()
	if _treasury_label != null:
		_treasury_label.text = str(_treasury)
	if _army_label != null:
		_army_label.text = str(_field_armies)
	if _holding_label != null:
		_holding_label.text = str(_player_holding_count())


func _turn_header_text() -> String:
	return "WAR OF THE EIGHT · TURN %d · YEAR %d OF THE COMPACT" % [_turn, _year]


func _region_by_id(region_id: StringName) -> Dictionary:
	for region: Dictionary in _regions:
		if StringName(String(region.get("id", ""))) == region_id:
			return region
	return {}


# --- Helpers ---


func _find_player_region() -> Dictionary:
	for r in _regions:
		if String(r.faction) == String(_player_faction_id):
			return r
	return {}


func _can_launch_region(region: Dictionary) -> bool:
	var status: String = String(region.get("status", ""))
	return status == "hostile" or status == "neutral" or status == "vault"


func _build_region_state() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in MapCatalogScript.strategic_regions():
		var copy: Dictionary = r.duplicate(true)
		_apply_region_presentation(copy)
		if String(copy.get("faction", "")) == String(_player_faction_id):
			copy["status"] = "your_capital"
		out.append(copy)
	return out


func _apply_region_presentation(region: Dictionary) -> void:
	var faction_id: StringName = FactionCatalogScript.normalize_faction_id(StringName(String(region.get("faction", ""))))
	if faction_id == &"":
		region["field"] = String(region.get("field", "#4f4539"))
		region["charge"] = String(region.get("charge", "#eebf7a"))
		return
	var faction: Dictionary = _factions.get(faction_id, {})
	if faction.is_empty():
		faction = FactionCatalogScript.faction(faction_id)
	region["name"] = String(faction.get("capital", region.get("name", "")))
	region["field"] = String(faction.get("field", region.get("field", "#4f4539")))
	region["charge"] = String(faction.get("charge", region.get("charge", "#eebf7a")))


func _battle_map_for_region(region: Dictionary) -> Dictionary:
	var region_id: StringName = StringName(String(region.get("id", "")))
	var map: Dictionary = MapCatalogScript.builtin_map_for_region(region_id)
	if not map.is_empty():
		return map
	var faction_id: StringName = FactionCatalogScript.normalize_faction_id(StringName(String(region.get("faction", ""))))
	if faction_id != &"":
		map = MapCatalogScript.builtin_map_for_faction(faction_id)
	if not map.is_empty():
		return map
	return MapCatalogScript.default_map()


func _defender_faction_for_region(region: Dictionary, map: Dictionary) -> StringName:
	var faction_id: StringName = FactionCatalogScript.normalize_faction_id(StringName(String(region.get("faction", ""))))
	if faction_id == &"":
		faction_id = FactionCatalogScript.normalize_faction_id(StringName(String(map.get("signature_faction", "mirgath"))))
	if faction_id == &"" or faction_id == _player_faction_id:
		faction_id = _first_non_player_faction()
	return faction_id


func _first_non_player_faction() -> StringName:
	for fid: StringName in FactionCatalogScript.faction_ids():
		if fid != _player_faction_id:
			return fid
	return &"mirgath"


func _faction_display_name(faction_id: StringName, fallback: String) -> String:
	var normalized: StringName = FactionCatalogScript.normalize_faction_id(faction_id)
	var f: Dictionary = _factions.get(normalized, {})
	if f.is_empty():
		return fallback
	return String(f.get("name", fallback))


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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_on_back()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_on_launch()
			get_viewport().set_input_as_handled()
