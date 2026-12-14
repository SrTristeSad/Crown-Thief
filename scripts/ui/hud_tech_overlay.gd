extends Panel
## Tech-tree overlay: tier 1/2 unit lists, faction research status,
## and defense ladder summary. Always-processed so it stays usable
## while the match is paused, and self-ticks its refresh at
## REFRESH_INTERVAL when visible — no external scheduler needed.
##
## open() / close() handle visibility + emit signals so the HUD can
## coordinate mutual exclusion with the help / settings overlays.

signal opened
signal closed

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
const REFRESH_INTERVAL := 0.5

var _box: VBoxContainer = null
var _refresh_timer: float = 0.0


func _ready() -> void:
	name = "TechPanel"
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -360
	offset_right = 360
	offset_top = -260
	offset_bottom = 260
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	HUDThemeScript.style_panel(self, true)
	set_process(true)

	_box = VBoxContainer.new()
	_box.anchor_right = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = 24
	_box.offset_right = -24
	_box.offset_top = 18
	_box.offset_bottom = -54
	_box.add_theme_constant_override("separation", 8)
	add_child(_box)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.anchor_left = 0.5
	close_btn.anchor_right = 0.5
	close_btn.anchor_top = 1.0
	close_btn.anchor_bottom = 1.0
	close_btn.offset_left = -70
	close_btn.offset_right = 70
	close_btn.offset_top = -42
	close_btn.offset_bottom = -10
	HUDThemeScript.style_command_button(close_btn, Vector2(140, 32))
	close_btn.pressed.connect(close)
	add_child(close_btn)


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_timer -= delta
	if _refresh_timer > 0.0:
		return
	_refresh_timer = REFRESH_INTERVAL
	_refresh()


func open() -> void:
	_refresh()
	visible = true
	opened.emit()


func close() -> void:
	visible = false
	closed.emit()


func _refresh() -> void:
	if _box == null:
		return
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var p_obj = GameState.get_player(GameState.human_team)
	var faction_id: StringName = p_obj.faction_id if p_obj != null else &"dardanor"
	var has_barracks: bool = p_obj != null and p_obj.has_finished_building(&"barracks")
	var faction: Dictionary = FactionDB.faction(faction_id)
	var core_ids: Array = faction.get("core_unit_ids", []) as Array
	var tier_one: Array[StringName] = []
	var tier_two: Array[StringName] = []
	for uid in core_ids:
		var udata: Dictionary = FactionDB.unit(uid)
		if udata.is_empty():
			continue
		if StringName(udata.get("requires", &"")) == &"":
			tier_one.append(uid)
		else:
			tier_two.append(uid)

	var hdr := Label.new()
	hdr.text = "TECH TREE"
	HUDThemeScript.style_title(hdr, 22)
	_box.add_child(hdr)

	var t1 := Label.new()
	t1.text = "TIER 1  (no requirement)"
	HUDThemeScript.style_title(t1, 14)
	_box.add_child(t1)
	_add_unit_rows(faction_id, tier_one, true)

	var t2 := Label.new()
	t2.text = "TIER 2  —  Requires Barracks  [%s]" % ("UNLOCKED" if has_barracks else "LOCKED")
	t2.add_theme_color_override("font_color", HUDThemeScript.GOLD if has_barracks else HUDThemeScript.RED)
	_box.add_child(t2)
	_add_unit_rows(faction_id, tier_two, has_barracks)

	var research := Label.new()
	research.text = "FACTION RESEARCH"
	HUDThemeScript.style_title(research, 14)
	_box.add_child(research)
	_add_research_rows(faction_id)

	var def := Label.new()
	def.text = "DEFENSE  (per-tower upgrade)"
	HUDThemeScript.style_title(def, 14)
	_box.add_child(def)
	var def_line := Label.new()
	def_line.text = "Watchtower  T1  →  T2 (200g)  →  T3 (400g)   |   each tier scales DMG, RNG, HP"
	HUDThemeScript.style_body_label(def_line, true)
	_box.add_child(def_line)


func _add_unit_rows(faction_id: StringName, ids: Array, available: bool) -> void:
	for uid in ids:
		var udata := FactionDB.unit(uid)
		if udata.is_empty():
			continue
		var line := Label.new()
		var fac_match: bool = udata.faction == faction_id
		line.text = "  %s  (%dg, %.1fs, %s)" % [
			str(udata.display_name),
			FactionDB.unit_train_cost(uid),
			float(udata.train_time),
			str(udata.archetype).to_upper()
		]
		var color := HUDThemeScript.TEXT if (available and fac_match) else HUDThemeScript.TEXT_MUTED
		line.add_theme_color_override("font_color", color)
		_box.add_child(line)


func _add_research_rows(faction_id: StringName) -> void:
	var p_obj = GameState.get_player(GameState.human_team)
	for tech_data in FactionDB.techs_for_faction(faction_id):
		var tech: Dictionary = tech_data
		var tech_id: StringName = tech.get("id", &"")
		var building_id: StringName = tech.get("building", &"")
		var building_data: Dictionary = FactionDB.building(building_id)
		var building_name: String = building_data.display_name if not building_data.is_empty() else str(building_id)
		var status: String = "LOCKED"
		var color: Color = HUDThemeScript.TEXT_MUTED
		if p_obj != null and p_obj.has_researched_tech(tech_id):
			status = "DONE"
			color = HUDThemeScript.MOSS
		elif p_obj != null and p_obj.has_finished_building(building_id):
			status = "READY"
			color = HUDThemeScript.TEXT
		var line := Label.new()
		line.text = "  %s  (%s, %dg, %.0fs)  [%s]" % [
			str(tech.get("display_name", tech_id)),
			building_name,
			int(tech.get("cost", 0)),
			float(tech.get("research_time", 0.0)),
			status
		]
		line.add_theme_color_override("font_color", color)
		_box.add_child(line)
