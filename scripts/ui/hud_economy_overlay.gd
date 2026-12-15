extends Panel
## Local economy overview. Rows remain stable while values change so
## refreshes do not destroy buttons during a click or reset scrolling.

signal closed
const ThemeTokens = preload("res://scripts/ui/hud_theme.gd")
const Model = preload("res://scripts/ui/crown_economy_report.gd")
const REFRESH_INTERVAL := 0.5
var _samples: Array[Dictionary] = []
var _sample_player: Player = null
var _timer: float = 0.0
var _summary: Label = null
var _income: Label = null
var _workers: Label = null
var _idle_button: Button = null
var _source_list: VBoxContainer = null
var _producer_list: VBoxContainer = null
var _source_rows: Dictionary = {}
var _producer_rows: Dictionary = {}
var _source_empty: Label = null
var _producer_empty: Label = null


func _ready() -> void:
	name = "EconomyPanel"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -360
	offset_right = 360
	offset_top = -295
	offset_bottom = 295
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	ThemeTokens.style_panel(self, true)
	hide()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 20
	box.offset_right = -20
	box.offset_top = 15
	box.offset_bottom = -15
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := Label.new()
	title.text = "KINGDOM ECONOMY"
	ThemeTokens.style_title(title, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.name = "CloseEconomy"
	close_button.text = "Close"
	ThemeTokens.style_command_button(close_button, Vector2(86, 34))
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_summary = _label("", 18)
	box.add_child(_summary)
	_income = _label("", 13, true)
	_income.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_income)
	_workers = _label("", 14)
	_workers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_workers)
	_idle_button = Button.new()
	_idle_button.name = "SelectIdleWorkers"
	_idle_button.text = "Select idle workers"
	ThemeTokens.style_command_button(_idle_button, Vector2(190, 36))
	_idle_button.pressed.connect(_select_idle)
	box.add_child(_idle_button)
	var scroll := ScrollContainer.new()
	scroll.name = "EconomyScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	box.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	content.add_child(_heading("FARMS & MINES"))
	_source_empty = _label("No resource buildings", 13, true)
	content.add_child(_source_empty)
	_source_list = VBoxContainer.new()
	_source_list.add_theme_constant_override("separation", 4)
	content.add_child(_source_list)
	content.add_child(_heading("RECRUITMENT & PRODUCTION"))
	_producer_empty = _label("No recruitment buildings", 13, true)
	content.add_child(_producer_empty)
	_producer_list = VBoxContainer.new()
	_producer_list.add_theme_constant_override("separation", 4)
	content.add_child(_producer_list)
	var note: Label = _label("Select a row to inspect the building. Training time shows remaining base work, not a guaranteed finish time.", 12, true)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	_sample()


func _label(value: String, font_size: int, muted: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	ThemeTokens.style_body_label(label, muted)
	return label


func _heading(value: String) -> Label:
	var label := Label.new()
	label.text = value
	ThemeTokens.style_title(label, 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = REFRESH_INTERVAL
	_sample()
	if visible:
		refresh_now()


func _sample() -> void:
	var player := GameState.get_player(GameState.human_team) as Player
	if player != _sample_player:
		_samples.clear()
		_sample_player = player
	if player == null:
		return
	var received: int = int(GameState.match_stats_for_team(player.team).get("resources_gathered", 0))
	Model.record_sample(_samples, GameState.match_time, received)


func open() -> void:
	_sample()
	refresh_now()
	show()


func close() -> void:
	hide()
	closed.emit()


func refresh_now() -> void:
	if _summary == null:
		return
	var player := GameState.get_player(GameState.human_team) as Player
	var report: Dictionary = Model.snapshot(player)
	var income: float = Model.received_rate(_samples)
	var rate_text: String = "%.1f gold/s" % income if income >= 0.0 else "Sampling..."
	_summary.text = "%d GOLD    |    %d QUEUED    |    %d ACTIVE QUEUES" % [report.gold, report.queued, report.active_queues]
	_income.text = "Gold received: %s (recent ~10s; all income sources)\nAssigned collection potential: %.1f gold/s before transport. Slots: %d/%d." % [rate_text, report.potential, report.occupied, report.capacity]
	_workers.text = "Workers: %d  |  Idle: %d  |  Collecting/transport: %d\nBuilding: %d  |  Repairing: %d  |  Other: %d  |  Carrying: %d gold" % [report.workers, report.idle, report.harvesting, report.building, report.repairing, report.other, report.cargo]
	_idle_button.text = "Select idle workers (%d)" % report.idle
	_idle_button.disabled = int(report.idle) == 0
	_sync_rows(_source_list, _source_rows, report.sources)
	_sync_rows(_producer_list, _producer_rows, report.producers)
	_source_empty.visible = report.sources.is_empty()
	_producer_empty.visible = report.producers.is_empty()


func _sync_rows(container: VBoxContainer, cache: Dictionary, entries: Array) -> void:
	var live: Dictionary = {}
	for entry: Dictionary in entries:
		var building: Building = entry["building"]
		if not is_instance_valid(building):
			continue
		var id: int = building.get_instance_id()
		live[id] = true
		var row := cache.get(id) as Button
		if not is_instance_valid(row):
			row = Button.new()
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ThemeTokens.style_command_button(row, Vector2(0, 56))
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.pressed.connect(_select_building.bind(building))
			container.add_child(row)
			cache[id] = row
		var value: String = "%s  [%d/%d HP]\n%s" % [entry["title"], building.hp, building.max_hp, entry["detail"]]
		if entry.has("queue"):
			value += "\n" + String(entry["queue"])
			row.custom_minimum_size.y = 70
		if row.text != value:
			row.text = value
			row.tooltip_text = value
	for id: int in cache.keys():
		if live.has(id):
			continue
		var row := cache[id] as Button
		if is_instance_valid(row):
			container.remove_child(row)
			row.queue_free()
		cache.erase(id)


func _select_idle() -> void:
	var player := GameState.get_player(GameState.human_team) as Player
	var units: Array[Unit] = Model.idle_workers(player)
	if units.is_empty():
		refresh_now()
		return
	Selection.select_units(units)
	close()


func _select_building(candidate: Variant) -> void:
	if not is_instance_valid(candidate) or not candidate is Building or candidate.dead or candidate.team != GameState.human_team:
		refresh_now()
		return
	Selection.select_building(candidate)
	close()
