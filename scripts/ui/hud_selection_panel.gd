extends Panel
## Bottom-center selection panel. Dispatches between unit and
## building branches and re-renders on Selection.selection_changed.
## Self-ticks at REFRESH_INTERVAL while a live selection has state
## that needs to redraw (queue progress, HP, hero cooldowns) so the
## HUD orchestrator does not have to drive the periodic refresh.
##
## Signals out:
##   command_rejected — HUD flashes the gold label.
##   power_requested(hero, power_id) — HUD coordinates with the
##     power targeter and cancels any pending placement.
##   selection_refreshed — HUD refreshes the build panel visibility
##     and contents (the buildable id set depends on selection).

signal command_rejected
signal power_requested(hero: Object, power_id: StringName)
signal selection_refreshed

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
const REFRESH_INTERVAL := 0.5
const EconomyReport = preload("res://scripts/ui/crown_economy_report.gd")

var _box: VBoxContainer = null
var _refresh_pending: bool = false
var _refreshing: bool = false
var _refresh_timer: float = 0.0
var _multi_health_bar: ProgressBar = null


func _ready() -> void:
	name = "SelectionPanel"
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -HUDThemeScript.BOTTOM_HEIGHT - HUDThemeScript.EDGE_GAP
	offset_left = HUDThemeScript.SIDE_DOCK_WIDTH - 40
	offset_right = -HUDThemeScript.SIDE_DOCK_WIDTH - 20
	offset_bottom = -HUDThemeScript.EDGE_GAP
	HUDThemeScript.style_panel(self)

	_box = VBoxContainer.new()
	_box.anchor_right = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = 16
	_box.offset_right = -16
	_box.offset_top = 12
	_box.offset_bottom = -12
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)

	Selection.selection_changed.connect(_request_refresh)
	set_process(true)
	_refresh()


func _process(delta: float) -> void:
	if _refresh_pending:
		return
	if is_instance_valid(_multi_health_bar) and Selection.units.size() > 1:
		_refresh_timer -= delta
		if _refresh_timer <= 0.0:
			_refresh_timer = REFRESH_INTERVAL
			_refresh_multi_health()
		return
	if not _needs_periodic_refresh():
		return
	_refresh_timer -= delta
	if _refresh_timer > 0.0:
		return
	_refresh_timer = REFRESH_INTERVAL
	_refresh()


# --- public hooks ---


func has_builder_selected() -> bool:
	if not Selection.has_units():
		return false
	for u in Selection.units:
		if not is_instance_valid(u):
			continue
		if not (u is Unit):
			continue
		var unit_node: Unit = u
		if unit_node.team != GameState.human_team:
			continue
		if unit_node.has_method("can_build") and unit_node.can_build():
			return true
	return false


func selected_builder_can_build(building_id: StringName) -> bool:
	if not Selection.has_units():
		return false
	for u in Selection.units:
		if not is_instance_valid(u):
			continue
		if not (u is Unit):
			continue
		var unit_node: Unit = u
		if unit_node.team != GameState.human_team:
			continue
		if unit_node.has_method("can_build_structure"):
			if unit_node.can_build_structure(building_id):
				return true
		elif unit_node.has_method("can_build") and unit_node.can_build():
			return true
	return false


# --- refresh dispatch ---


func _request_refresh() -> void:
	if _refresh_pending:
		return
	_refresh_pending = true
	call_deferred("_flush_refresh")


func _flush_refresh() -> void:
	if not _refresh_pending:
		return
	_refresh_pending = false
	_refresh()


func _refresh() -> void:
	# Keep rendering non-reentrant so a listener-triggered selection
	# mutation cannot partially rebuild the panel. Selection queries
	# themselves stay read-only; stale refs are pruned by
	# Selection.prune_invalid() from HUD._process.
	if _refreshing:
		return
	_refreshing = true
	_multi_health_bar = null
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()

	if Selection.has_building():
		_render_building_selection(Selection.building)
	elif Selection.has_units():
		_render_unit_selection(Selection.units)
	else:
		var hint := Label.new()
		hint.text = "NO SELECTION"
		HUDThemeScript.style_title(hint, 14)
		_box.add_child(hint)
	_refreshing = false
	selection_refreshed.emit()


func _needs_periodic_refresh() -> bool:
	if Selection.has_building():
		var b: Object = Selection.building
		if b == null or not is_instance_valid(b):
			return false
		if b.has_method("is_gate") and b.is_gate():
			return true
		if b is Building and b.team == GameState.human_team and b.is_economy():
			return true
		if "under_construction" in b and bool(b.under_construction):
			return true
		if "upgrading_producer" in b and bool(b.upgrading_producer):
			return true
		if "researching_tech" in b and bool(b.researching_tech):
			return true
		if "queue" in b and b.queue.size() > 0:
			return true
		if "hp" in b and "max_hp" in b and int(b.hp) < int(b.max_hp):
			return true
		return false
	if not Selection.has_units() or Selection.units.size() != 1:
		return false
	var u: Object = Selection.units[0]
	if u == null or not is_instance_valid(u) or not (u is Unit):
		return false
	if u.has_method("is_hero") and u.is_hero():
		return true
	if u.team == GameState.human_team and u.can_build():
		return true
	if "team" in u and int(u.team) != GameState.human_team:
		return true
	if "hp" in u and "max_hp" in u and int(u.hp) < int(u.max_hp):
		return true
	return false


# --- unit branch ---


func _render_unit_selection(units: Array) -> void:
	if units.size() == 1 and is_instance_valid(units[0]) and units[0].has_method("is_hero") and units[0].is_hero():
		_render_hero_selection(units[0])
		return
	if units.size() == 1 and is_instance_valid(units[0]) and units[0] is Unit and units[0].team != GameState.human_team:
		_render_enemy_unit_inspection(units[0])
		return
	if units.size() == 1 and is_instance_valid(units[0]) and units[0] is Unit:
		_render_single_unit_selection(units[0])
		return

	var counts: Dictionary = {}
	var hp_sum: int = 0
	var hp_max_sum: int = 0
	for u in units:
		if not is_instance_valid(u):
			continue
		counts[u.unit_id] = counts.get(u.unit_id, 0) + 1
		if "hp" in u and "max_hp" in u:
			hp_sum += int(u.hp)
			hp_max_sum += int(u.max_hp)

	var hdr := Label.new()
	hdr.text = _multi_select_header(units)
	HUDThemeScript.style_title(hdr, 15)
	_box.add_child(hdr)

	if hp_max_sum > 0:
		_multi_health_bar = _make_hp_bar(hp_sum, hp_max_sum)
		_box.add_child(_multi_health_bar)

	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	_box.add_child(chips)
	for uid in counts:
		var udata: Dictionary = FactionDB.unit(uid)
		var name_str: String = udata.display_name if not udata.is_empty() else str(uid)
		chips.add_child(_make_type_chip("%s x %d" % [name_str, int(counts[uid])]))

	_add_command_row(units)


func _refresh_multi_health() -> void:
	# A large selection only needs a new aggregate health value, not
	# new labels, chips, command buttons or build-panel refresh signals.
	if not is_instance_valid(_multi_health_bar) or Selection.units.size() <= 1:
		return
	var hp_sum: int = 0
	var max_sum: int = 0
	for node in Selection.units:
		if is_instance_valid(node) and "hp" in node and "max_hp" in node:
			hp_sum += int(node.hp)
			max_sum += int(node.max_hp)
	var maximum: float = float(maxi(1, max_sum))
	var current: float = float(clampi(hp_sum, 0, maxi(0, max_sum)))
	if _multi_health_bar.max_value == maximum and _multi_health_bar.value == current:
		return
	_multi_health_bar.max_value = maximum
	_multi_health_bar.value = current
	var fill := _multi_health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		var color: Color = HUDThemeScript.hp_color(current / maximum)
		if fill.bg_color != color:
			fill.bg_color = color


func _multi_select_header(units: Array) -> String:
	# When the whole selection is one squad, present it as the battalion it
	# is rather than a loose unit count.
	var squad_tag: StringName = &""
	for u in units:
		if not (is_instance_valid(u) and "squad_id" in u):
			return "%d UNITS SELECTED" % units.size()
		var tag: StringName = u.squad_id
		if tag == &"":
			return "%d UNITS SELECTED" % units.size()
		if squad_tag == &"":
			squad_tag = tag
		elif tag != squad_tag:
			return "%d UNITS SELECTED" % units.size()
	return "SQUAD OF %d" % units.size()


func _render_single_unit_selection(u: Unit) -> void:
	var info: VBoxContainer = _add_unit_card(u, false)
	var details := Label.new()
	details.text = "LEVEL %d  HP %d/%d  STATUS %s" % [int(u.get_level()), int(u.hp), int(u.max_hp), u.get_status_text()]
	HUDThemeScript.style_body_label(details)
	info.add_child(details)
	info.add_child(_make_stat_line(u))
	if u.team == GameState.human_team:
		if u.can_build():
			var job := Label.new()
			job.text = "%s  |  Cargo: %d/%d gold" % [EconomyReport.worker_task(u), u.harvest_cargo(), Unit.HARVEST_CARGO_CAPACITY]
			HUDThemeScript.style_body_label(job, true)
			info.add_child(job)
		_add_command_row([u])


func _render_enemy_unit_inspection(u: Unit) -> void:
	var info: VBoxContainer = _add_unit_card(u, true)
	var role := Label.new()
	role.text = "ENEMY %s  LEVEL %d  HP %d/%d  STATUS %s" % [
		str(u.get_archetype()).to_upper(),
		int(u.get_level()),
		int(u.hp),
		int(u.max_hp),
		u.get_status_text()
	]
	HUDThemeScript.style_body_label(role)
	info.add_child(role)
	info.add_child(_make_stat_line(u))


func _render_hero_selection(hero: Object) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	var info: VBoxContainer = _add_unit_card(hero, hero.team != GameState.human_team)

	var details := Label.new()
	details.text = "LEVEL %d  HP %d/%d  STATUS %s" % [
		int(hero.get_level()),
		int(hero.hp),
		int(hero.max_hp),
		hero.get_status_text() if hero.has_method("get_status_text") else "UNKNOWN"
	]
	HUDThemeScript.style_body_label(details)
	info.add_child(details)

	var xp_to_next: int = hero.get_xp_to_next()
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	info.add_child(xp_row)
	var xp_label := Label.new()
	if xp_to_next < 0:
		xp_label.text = "XP MAX"
	else:
		xp_label.text = "XP %d / %d" % [int(hero.get_xp()), xp_to_next]
	HUDThemeScript.style_body_label(xp_label, true)
	xp_row.add_child(xp_label)
	var xp_bar := ProgressBar.new()
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if xp_to_next < 0:
		xp_bar.max_value = 1.0
		xp_bar.value = 1.0
	else:
		xp_bar.max_value = float(max(1, xp_to_next))
		xp_bar.value = float(hero.get_xp())
	HUDThemeScript.style_stat_bar(xp_bar, HUDThemeScript.GOLD, 8.0)
	xp_row.add_child(xp_bar)

	if hero.team != GameState.human_team:
		return
	var power_ids: Array[StringName] = FactionDB.powers_for_hero(hero.unit_id)
	if power_ids.is_empty():
		return

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 6)
	_box.add_child(grid)

	for pid in power_ids:
		var pdata: Dictionary = FactionDB.power(pid)
		if pdata.is_empty():
			continue
		var btn := Button.new()
		var lvl_req: int = int(pdata.level_required)
		var cd: float = float(hero.get_power_cooldown(pid))
		var locked := int(hero.get_level()) < lvl_req
		var label_str: String = "%s" % str(pdata.display_name)
		if locked:
			label_str += " (L%d)" % lvl_req
		elif cd > 0.01:
			label_str += " (%ds)" % int(ceil(cd))
		btn.text = label_str
		btn.tooltip_text = "%s\nRadius %dm. Cooldown %ds." % [str(pdata.description), int(pdata.radius), int(pdata.cooldown)]
		btn.disabled = locked or cd > 0.01
		HUDThemeScript.style_command_button(btn, Vector2(150, 42))
		btn.pressed.connect(_on_power_pressed.bind(hero, pid))
		grid.add_child(btn)


func _on_power_pressed(hero: Object, power_id: StringName) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if not hero.can_use_power(power_id):
		print("[trace] selection: power ", power_id, " cannot be used")
		return
	power_requested.emit(hero, power_id)


# --- unit card widgets ---


func _add_unit_card(u: Object, enemy: bool) -> VBoxContainer:
	## Portrait block + info column. Returns the info column so callers
	## append their branch-specific rows (details, XP, stat line).
	var accent: Color = HUDThemeScript.RED if enemy else GameState.team_overlay_color(int(u.team))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_box.add_child(row)

	var portrait := Panel.new()
	portrait.custom_minimum_size = Vector2(56, 56)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var pstyle: StyleBoxFlat = HUDThemeScript.make_panel_style(HUDThemeScript.PANEL_BG_STRONG, accent, 2)
	pstyle.shadow_size = 0
	portrait.add_theme_stylebox_override("panel", pstyle)
	row.add_child(portrait)
	var glyph := Label.new()
	glyph.text = HUDThemeScript.archetype_glyph(u.get_archetype() if u.has_method("get_archetype") else &"")
	glyph.add_theme_font_size_override("font_size", 28)
	glyph.add_theme_color_override("font_color", accent)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(glyph)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)

	var udata: Dictionary = FactionDB.unit(u.unit_id)
	var name_str: String = udata.display_name if not udata.is_empty() else str(u.unit_id)
	var hdr := Label.new()
	hdr.text = name_str.to_upper()
	HUDThemeScript.style_title(hdr, 16)
	if enemy:
		hdr.add_theme_color_override("font_color", HUDThemeScript.RED)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.add_child(hdr)
	info.add_child(_make_hp_bar(int(u.hp), int(u.max_hp)))
	return info


func _make_hp_bar(hp: int, max_hp: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = float(max(1, max_hp))
	bar.value = float(clampi(hp, 0, max_hp))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ratio: float = float(hp) / float(max(1, max_hp))
	HUDThemeScript.style_stat_bar(bar, HUDThemeScript.hp_color(ratio), 10.0)
	return bar


func _make_stat_line(u: Object) -> Label:
	var udata: Dictionary = FactionDB.unit(u.unit_id)
	var line := Label.new()
	var dmg: int = int(udata.get("damage", 0))
	var rng: float = float(udata.get("attack_range", 0.0))
	var spd: float = float(udata.get("move_speed", 0.0))
	if dmg > 0:
		line.text = "DMG %d · RNG %.1fm · SPD %.1f" % [dmg, rng, spd]
	else:
		line.text = "NO ATTACK · SPD %.1f" % spd
	HUDThemeScript.style_body_label(line, true)
	return line


func _make_type_chip(text: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", HUDThemeScript.make_button_style(HUDThemeScript.PANEL_BG_SOFT, HUDThemeScript.BORDER))
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	HUDThemeScript.style_body_label(label)
	chip.add_child(label)
	return chip


func _add_command_row(units: Array) -> void:
	## Shared order buttons for friendly unit selections.
	var friendly: Array = []
	for u in units:
		if is_instance_valid(u) and "team" in u and int(u.team) == GameState.human_team:
			friendly.append(u)
	if friendly.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_box.add_child(row)
	var stop_btn := Button.new()
	stop_btn.text = "STOP  (S)"
	stop_btn.tooltip_text = "Halt movement and cancel current orders."
	HUDThemeScript.style_command_button(stop_btn, Vector2(110, 34), true)
	stop_btn.pressed.connect(_on_stop_pressed)
	row.add_child(stop_btn)


func _on_stop_pressed() -> void:
	if not Selection.has_units():
		return
	var result: Dictionary = CommandBus.submit_local_command(&"stop", GameState.human_team, Selection.units, null, Vector3.ZERO)
	if not bool(result.get("ok", false)):
		command_rejected.emit()


# --- building branch ---


func _render_building_selection(b: Object) -> void:
	if b == null or not is_instance_valid(b):
		return
	var hdr := Label.new()
	var name_str: String = b.data.display_name if not b.data.is_empty() else str(b.building_id)
	hdr.text = "%s  [%d/%d HP]" % [name_str.to_upper(), b.hp, b.max_hp]
	HUDThemeScript.style_title(hdr, 16)
	_box.add_child(hdr)
	_box.add_child(_make_hp_bar(int(b.hp), int(b.max_hp)))

	if b.team != GameState.human_team:
		var enemy := Label.new()
		enemy.text = "ENEMY STRUCTURE"
		enemy.add_theme_color_override("font_color", HUDThemeScript.RED)
		_box.add_child(enemy)
		return

	if b.under_construction:
		var ratio: float = 1.0 - (float(b.build_time_left) / max(0.001, float(b.data.build_time)))
		var pl := Label.new()
		pl.text = "CONSTRUCTING %d%%" % int(ratio * 100.0)
		HUDThemeScript.style_body_label(pl)
		_box.add_child(pl)
		return

	if b.has_method("is_fortification") and b.is_fortification():
		var info := Label.new()
		info.text = "PASSIVE WALL" if not b.is_gate() else ("GATE OPEN — ALL UNITS MAY PASS" if b.gate_open else "GATE CLOSED")
		HUDThemeScript.style_body_label(info)
		_box.add_child(info)
		if b.is_gate():
			var requested_open: bool = not b.gate_open
			var button := Button.new()
			button.text = "Open gate" if requested_open else "Close gate"
			button.disabled = not b.can_set_gate_open(requested_open)
			button.tooltip_text = "A gate cannot close while a unit occupies the passage."
			HUDThemeScript.style_command_button(button, Vector2(220, 42))
			button.pressed.connect(_on_gate_pressed.bind(b, requested_open))
			_box.add_child(button)
	elif b.is_producer() or b.is_keep():
		_render_producer_options(b)
	elif b.is_economy():
		var info := Label.new()
		var active_workers: int = b.active_harvester_count() if b.has_method("active_harvester_count") else 0
		var worker_capacity: int = b.harvest_worker_capacity() if b.has_method("harvest_worker_capacity") else 0
		var rate: float = b.harvest_gold_per_second() if b.has_method("harvest_gold_per_second") else 0.0
		info.text = "COLLECTION %d/%d ASSIGNED  |  %.1f GOLD/S PER WORKER WHILE GATHERING" % [active_workers, worker_capacity, rate]
		HUDThemeScript.style_body_label(info)
		_box.add_child(info)
	elif b.is_defense():
		var info := Label.new()
		info.text = "TIER %d  DMG %d  RNG %dm  CD %.1fs" % [
			int(b.tier),
			int(b.get_effective_damage()),
			int(b.get_effective_range()),
			float(b.data.attack_cooldown)
		]
		HUDThemeScript.style_body_label(info)
		_box.add_child(info)
		if b.team == GameState.human_team and b.has_method("can_upgrade_tier") and b.can_upgrade_tier():
			var cost: int = int(b.next_tier_cost())
			var btn := Button.new()
			btn.text = "Upgrade to Tier %d  %dg" % [int(b.tier) + 1, cost]
			btn.tooltip_text = "Boosts damage, range, and max HP."
			btn.disabled = not GameState.can_afford(GameState.human_team, cost)
			HUDThemeScript.style_command_button(btn, Vector2(220, 42))
			btn.pressed.connect(_on_tower_upgrade_pressed.bind(b))
			_box.add_child(btn)


func _render_producer_options(b: Object) -> void:
	var p = GameState.get_player(b.team)
	if p == null:
		return
	var faction_id: StringName = p.faction_id
	if "upgrading_producer" in b and b.upgrading_producer:
		var active_target_id: StringName = b.current_producer_upgrade_target() if b.has_method("current_producer_upgrade_target") else &""
		var active_target_data: Dictionary = FactionDB.building(active_target_id)
		var active_target_name: String = active_target_data.display_name if not active_target_data.is_empty() else "Producer"
		var progress: float = b.producer_upgrade_progress_ratio() if b.has_method("producer_upgrade_progress_ratio") else 0.0
		var upgrading := Label.new()
		upgrading.text = "UPGRADING %s  %d%%  %.1fs" % [active_target_name.to_upper(), int(progress * 100.0), float(b.producer_upgrade_left)]
		HUDThemeScript.style_body_label(upgrading, true)
		_box.add_child(upgrading)
		return
	if "researching_tech" in b and b.researching_tech:
		var tech_id: StringName = b.current_tech_research_target() if b.has_method("current_tech_research_target") else &""
		var tech_data: Dictionary = FactionDB.tech(tech_id)
		var tech_name: String = str(tech_data.get("display_name", "Research")) if not tech_data.is_empty() else "Research"
		var progress: float = b.tech_research_progress_ratio() if b.has_method("tech_research_progress_ratio") else 0.0
		var researching := Label.new()
		researching.text = "RESEARCHING %s  %d%%  %.1fs" % [tech_name.to_upper(), int(progress * 100.0), float(b.tech_research_left)]
		HUDThemeScript.style_body_label(researching, true)
		_box.add_child(researching)
		return
	var options: Array[StringName] = FactionDB.producer_units(faction_id, b.get_building_id())
	if not options.is_empty():
		var grid := GridContainer.new()
		var train_columns: int = 3 if b.get_building_id() == &"keep" else max(1, options.size())
		grid.columns = train_columns
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		_box.add_child(grid)
		for uid in options:
			var udata: Dictionary = FactionDB.unit(uid)
			if udata.is_empty():
				continue
			var btn := Button.new()
			var locked: bool = not FactionDB.unit_unlocked(b.team, uid)
			var train_cost: int = FactionDB.unit_train_cost(uid)
			var batch_count: int = FactionDB.unit_train_batch_count(uid)
			var label_str: String = "%s\n%dg" % [str(udata.display_name), train_cost]
			if batch_count > 1:
				label_str = "%s x%d\n%dg" % [str(udata.display_name), batch_count, train_cost]
			if locked:
				label_str += "\n[LOCKED]"
			btn.text = label_str
			var tip: String = "Train %s - %d gold, %.1fs" % [udata.display_name, train_cost, float(udata.train_time)]
			if batch_count > 1:
				tip = "Train %d %s - %d gold total, %.1fs each" % [batch_count, str(udata.display_name), train_cost, float(udata.train_time)]
			if locked:
				var requirements: Array[String] = FactionDB.unit_unlock_requirements(uid)
				if not requirements.is_empty():
					tip += "\nRequires: %s" % ", ".join(requirements)
			if udata.get("archetype", &"") == FactionDB.ARCH_SIEGE:
				tip += "\n" + String(udata.get("tooltip", ""))
			btn.tooltip_text = tip
			btn.disabled = locked
			var button_size: Vector2 = Vector2(154, 58) if b.get_building_id() == &"keep" else Vector2(132, 44)
			HUDThemeScript.style_command_button(btn, button_size, true)
			btn.pressed.connect(_on_train_pressed.bind(b, uid))
			grid.add_child(btn)

	if b.team == GameState.human_team and b.has_method("can_upgrade_producer") and b.can_upgrade_producer():
		var upgrade_target_id: StringName = b.next_producer_upgrade_target()
		var upgrade_target_data: Dictionary = FactionDB.building(upgrade_target_id)
		var upgrade_target_name: String = upgrade_target_data.display_name if not upgrade_target_data.is_empty() else str(upgrade_target_id)
		var cost: int = int(b.next_producer_upgrade_cost())
		var upgrade_btn := Button.new()
		upgrade_btn.text = "Upgrade: %s\n%dg" % [upgrade_target_name, cost]
		upgrade_btn.tooltip_text = "Unlocks this faction's signature unit. Takes %.1fs and raises producer HP." % float(b.next_producer_upgrade_time())
		upgrade_btn.disabled = not GameState.can_afford(GameState.human_team, cost)
		HUDThemeScript.style_command_button(upgrade_btn, Vector2(220, 44), true)
		upgrade_btn.pressed.connect(_on_producer_upgrade_pressed.bind(b))
		_box.add_child(upgrade_btn)

	_render_tech_research_options(b)

	if b.queue.size() > 0:
		var ql := Label.new()
		var first_data: Dictionary = FactionDB.unit(b.queue[0])
		var first_name: String = first_data.display_name if not first_data.is_empty() else str(b.queue[0])
		ql.text = "TRAINING %s  (%d QUEUED, %.1fs)" % [first_name.to_upper(), b.queue.size(), b.current_train_left]
		HUDThemeScript.style_body_label(ql, true)
		_box.add_child(ql)


func _render_tech_research_options(b: Object) -> void:
	if b.team != GameState.human_team or not b.has_method("tech_research_options"):
		return
	var tech_ids: Array[StringName] = b.tech_research_options()
	var buttons: Array[Button] = []
	for tech_id: StringName in tech_ids:
		var tech_data: Dictionary = FactionDB.tech(tech_id)
		if tech_data.is_empty() or FactionDB.team_has_tech(b.team, tech_id):
			continue
		var cost: int = int(tech_data.get("cost", 0))
		var btn := Button.new()
		btn.text = "%s\n%dg" % [str(tech_data.get("display_name", tech_id)), cost]
		btn.tooltip_text = "%s. Research time %.1fs." % [str(tech_data.get("description", "Faction upgrade")), float(tech_data.get("research_time", 0.0))]
		btn.disabled = not (b.can_research_tech(tech_id) and GameState.can_afford(GameState.human_team, cost))
		HUDThemeScript.style_command_button(btn, Vector2(150, 44), true)
		btn.pressed.connect(_on_tech_research_pressed.bind(b, tech_id))
		buttons.append(btn)
	if buttons.is_empty():
		return
	var title := Label.new()
	title.text = "RESEARCH"
	HUDThemeScript.style_title(title, 13)
	_box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_box.add_child(row)
	for btn in buttons:
		row.add_child(btn)


# --- command dispatch ---


func _on_train_pressed(b: Object, uid: StringName) -> void:
	if b == null or not is_instance_valid(b):
		return
	var result: Dictionary = CommandBus.submit_local_command(&"train_unit", GameState.human_team, [], b as Node, Vector3.ZERO, {"unit_id": uid})
	if not bool(result.get("ok", false)):
		command_rejected.emit()
	_refresh()


func _on_gate_pressed(b: Object, requested_open: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	var result: Dictionary = CommandBus.submit_local_command(&"set_gate", GameState.human_team, [], b as Node, Vector3.ZERO, {"open": requested_open})
	if not bool(result.get("ok", false)):
		command_rejected.emit()
	_refresh()


func _on_tower_upgrade_pressed(b: Object) -> void:
	if b == null or not is_instance_valid(b):
		return
	var result: Dictionary = CommandBus.submit_local_command(&"upgrade_tower", GameState.human_team, [], b as Node, Vector3.ZERO)
	if not bool(result.get("ok", false)):
		command_rejected.emit()
	_refresh()


func _on_producer_upgrade_pressed(b: Object) -> void:
	if b == null or not is_instance_valid(b):
		return
	var result: Dictionary = CommandBus.submit_local_command(&"upgrade_producer", GameState.human_team, [], b as Node, Vector3.ZERO)
	if not bool(result.get("ok", false)):
		command_rejected.emit()
	_refresh()


func _on_tech_research_pressed(b: Object, tech_id: StringName) -> void:
	if b == null or not is_instance_valid(b):
		return
	var result: Dictionary = CommandBus.submit_local_command(&"research_tech", GameState.human_team, [], b as Node, Vector3.ZERO, {"tech_id": tech_id})
	if not bool(result.get("ok", false)):
		command_rejected.emit()
	_refresh()
