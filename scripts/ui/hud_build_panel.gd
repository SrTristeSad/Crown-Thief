extends Panel
## Bottom-right structures deck. Lists every building the currently
## selected builder can construct, each as a Button. Affordability
## state ticks live via update_affordability() — no rebuild on gold
## changes. The grid is only fully rebuilt when the set of selected
## builders changes.
##
## Emits build_requested(bid) when the user clicks a button. The HUD
## owns the actual placement begin logic so it can keep alert/banner
## responsibilities centralised.

signal build_requested(building_id: StringName)

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")

var _box: VBoxContainer = null
var _grid: GridContainer = null
var _last_signature: String = ""
var _ids: Array[StringName] = []


func _ready() -> void:
	name = "BuildPanel"
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -HUDThemeScript.SIDE_DOCK_WIDTH - HUDThemeScript.EDGE_GAP
	offset_right = -HUDThemeScript.EDGE_GAP
	offset_top = -HUDThemeScript.BOTTOM_HEIGHT - HUDThemeScript.EDGE_GAP
	offset_bottom = -HUDThemeScript.EDGE_GAP
	visible = false
	HUDThemeScript.style_panel(self)

	_box = VBoxContainer.new()
	_box.anchor_right = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = 12
	_box.offset_right = -12
	_box.offset_top = 10
	_box.offset_bottom = -10
	_box.add_theme_constant_override("separation", 8)
	add_child(_box)
	# Title + grid are persistent chrome — refresh() only rebuilds the
	# buttons inside the grid, so the panel skeleton never churns.
	var title := Label.new()
	title.text = "STRUCTURES"
	HUDThemeScript.style_title(title)
	_box.add_child(title)
	_grid = GridContainer.new()
	_grid.name = "BuildCommandGrid"
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	var scroll := ScrollContainer.new()
	scroll.name = "BuildCommandScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_box.add_child(scroll)
	scroll.add_child(_grid)


func refresh(ids: Array[StringName], placement_active: bool) -> void:
	# Rebuild the grid buttons only if the set of buildable ids OR
	# placement state changed. Affordability lives on a separate update
	# path so gold ticks never force a rebuild.
	var signature: String = _signature_for(ids, placement_active)
	if signature == _last_signature:
		update_affordability()
		return
	_last_signature = signature
	_ids = ids.duplicate()
	_clear()
	if not visible:
		return
	for bid: StringName in _ids:
		var bdata: Dictionary = FactionDB.building(bid)
		if bdata.is_empty():
			continue
		var btn := Button.new()
		btn.text = "%s\n%dg" % [str(bdata.display_name), int(bdata.cost)]
		HUDThemeScript.style_command_button(btn, Vector2(104, 46), true)
		btn.set_meta("build_cost", int(bdata.cost))
		btn.set_meta("build_tip", "Build %s — costs %d gold, %.0fs." % [str(bdata.display_name), int(bdata.cost), float(bdata.get("build_time", 0.0))])
		btn.pressed.connect(_on_button_pressed.bind(bid))
		_grid.add_child(btn)
	update_affordability()


func update_affordability() -> void:
	if _grid == null:
		return
	var player: Object = GameState.get_player(GameState.human_team)
	var gold: int = int(player.gold) if player != null else -1
	for child in _grid.get_children():
		if not (child is Button):
			continue
		var btn: Button = child
		if not btn.has_meta("build_cost"):
			continue
		var cost: int = int(btn.get_meta("build_cost"))
		var affordable: bool = GameState.can_afford(GameState.human_team, cost)
		btn.disabled = not affordable
		var tip: String = str(btn.get_meta("build_tip", ""))
		if affordable:
			btn.tooltip_text = tip
			btn.add_theme_stylebox_override("disabled", HUDThemeScript.make_button_style(HUDThemeScript.BUTTON_DISABLED, Color(0.16, 0.14, 0.11, 0.7)))
		else:
			# Ember-accented shortfall state so "can't afford" reads at a
			# glance instead of blending into generic disabled gray.
			if gold >= 0:
				btn.tooltip_text = "%s\nNeed %d more gold." % [tip, cost - gold]
			else:
				btn.tooltip_text = tip
			var short_style: StyleBoxFlat = HUDThemeScript.make_button_style(HUDThemeScript.BUTTON_DISABLED, HUDThemeScript.RED)
			short_style.border_color.a = 0.55
			btn.add_theme_stylebox_override("disabled", short_style)


func set_visible_state(v: bool) -> void:
	if visible == v:
		return
	visible = v


func _clear() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()


func _signature_for(ids: Array[StringName], placement_active: bool) -> String:
	var sig_ids: Array[String] = []
	for id in ids:
		sig_ids.append(str(id))
	sig_ids.sort()
	return "%s|%s|%s" % [str(visible), str(placement_active), ",".join(sig_ids)]


func _on_button_pressed(bid: StringName) -> void:
	build_requested.emit(bid)
