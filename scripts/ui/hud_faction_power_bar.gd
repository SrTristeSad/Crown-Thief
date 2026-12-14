extends HBoxContainer

const HUDThemeScript: Script = preload("res://scripts/ui/hud_theme.gd")
## Faction power readout — head label ("ABV N") + one button per faction power.
##
## Buttons are built once per faction; per-tick refresh only mutates text /
## tooltip / disabled, so there's no node churn during play. Internal 0.5s
## refresh timer drives the update so the parent HUD does not need to call us.

const REFRESH_INTERVAL := 0.5

var _head: Label = null
var _buttons: Array[Button] = []
var _built_for: StringName = &""
var _refresh_timer: float = 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	set_process(true)
	_refresh()


func _process(delta: float) -> void:
	if not GameState.match_active:
		return
	_refresh_timer -= delta
	if _refresh_timer > 0.0:
		return
	_refresh_timer = REFRESH_INTERVAL
	_refresh()


func _refresh() -> void:
	var faction_id: StringName = GameState.faction_for_human()
	var track: Dictionary = FactionDB.faction_power_track(faction_id)
	if track.is_empty():
		if _built_for != &"":
			_clear()
		return
	var power_ids: Array[StringName] = FactionDB.faction_power_ids(faction_id)
	if faction_id != _built_for:
		_rebuild_for_faction(power_ids)
		_built_for = faction_id
	# Per-tick text + state updates only.
	var points: int = GameState.faction_power_points_for_team(GameState.human_team)
	var abbrev: String = str(track.get("abbrev", "P"))
	_head.text = "%s %d" % [abbrev, points]
	_head.tooltip_text = str(track.get("points", "Faction Power"))
	for i in range(power_ids.size()):
		var btn: Button = _buttons[i] if i < _buttons.size() else null
		if btn == null:
			continue
		var power_id: StringName = power_ids[i]
		var power: Dictionary = FactionDB.faction_power(power_id)
		if power.is_empty():
			continue
		var cost: int = int(power.get("cost", 0))
		var cd: float = GameState.faction_power_cooldown(GameState.human_team, power_id)
		var label: String = "F%d" % (i + 1)
		if cd > 0.01:
			label = "%ds" % int(ceil(cd))
		btn.text = label
		btn.tooltip_text = "%s  [%s]\nCost %d %s. Cooldown %ds." % [
			str(power.get("display_name", "")),
			"F%d" % (i + 1),
			cost,
			abbrev,
			int(power.get("cooldown", 0)),
		]
		btn.disabled = not GameState.can_use_faction_power(GameState.human_team, power_id)


func _rebuild_for_faction(power_ids: Array[StringName]) -> void:
	_clear()
	_head = Label.new()
	_head.add_theme_font_size_override("font_size", 10)
	_head.add_theme_color_override("font_color", HUDThemeScript.GOLD)
	_head.custom_minimum_size = Vector2(52, 30)
	_head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_head)
	for i in range(power_ids.size()):
		var power_id: StringName = power_ids[i]
		var power: Dictionary = FactionDB.faction_power(power_id)
		if power.is_empty():
			_buttons.append(null)
			continue
		var btn := Button.new()
		HUDThemeScript.style_command_button(btn, Vector2(42, 30), true)
		btn.pressed.connect(_on_power_pressed.bind(power_id))
		add_child(btn)
		_buttons.append(btn)


func _clear() -> void:
	for child in get_children():
		child.queue_free()
	_head = null
	_buttons.clear()


func _on_power_pressed(power_id: StringName) -> void:
	# Forward to the HUD orchestrator — it owns the power_targeter node and the
	# can-use gate. Emit a signal so we stay decoupled from HUD internals.
	power_requested.emit(power_id)


signal power_requested(power_id: StringName)
