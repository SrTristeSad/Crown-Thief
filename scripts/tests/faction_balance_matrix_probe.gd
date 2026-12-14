extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _catalog: GDScript
var _ai_script: GDScript

const EXPECTED_FACTIONS: Array[StringName] = [
	&"dardanor",
	&"mirgath",
	&"verdant",
	&"ashen",
	&"sahanar",
	&"granmar",
	&"pirust",
	&"houndar",
]

const FINAL_WAVE_MIN_ARCHETYPES := 4
const FINAL_WAVE_MIN_UNITS := 9
const FINAL_WAVE_MAX_UNITS := 16
const MAX_COST_DEVIATION_FROM_MEDIAN := 0.30
const MAX_POWER_DEVIATION_FROM_MEDIAN := 0.30
const STATIC_DOMINANCE_RATIO := 1.20
const MAX_DOMINANT_FIELD_SHARE := 0.60


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_catalog = load("res://scripts/data/faction_catalog.gd")
	_ai_script = load("res://scripts/ai/ai_controller.gd")
	_expect(_catalog != null, "FactionCatalog loads")
	_expect(_ai_script != null, "AIController loads")
	if _catalog == null or _ai_script == null:
		_finish()
		return

	_expect_final_waves_have_balanced_shapes()
	_expect_final_wave_costs_are_bounded()
	_expect_static_power_budget_is_bounded()
	_expect_static_matchup_matrix_has_no_dominant_outlier()

	_finish()


func _expect_final_waves_have_balanced_shapes() -> void:
	for faction_id: StringName in EXPECTED_FACTIONS:
		var counts: Dictionary = _late_wave_counts(faction_id)
		_expect(counts.keys().size() >= FINAL_WAVE_MIN_ARCHETYPES,
			"%s final AI wave uses at least four combat archetypes" % String(faction_id))
		_expect(counts.has(FactionDB.ARCH_MELEE), "%s final AI wave includes melee" % String(faction_id))
		_expect(counts.has(FactionDB.ARCH_RANGED), "%s final AI wave includes ranged" % String(faction_id))
		_expect(counts.has(FactionDB.ARCH_CAVALRY), "%s final AI wave includes cavalry" % String(faction_id))
		_expect(counts.has(FactionDB.ARCH_HERO), "%s final AI wave includes a hero" % String(faction_id))
		var total_units: int = _wave_unit_count(counts)
		_expect(total_units >= FINAL_WAVE_MIN_UNITS and total_units <= FINAL_WAVE_MAX_UNITS,
			"%s final AI wave size stays in %d..%d units" % [
				String(faction_id),
				FINAL_WAVE_MIN_UNITS,
				FINAL_WAVE_MAX_UNITS,
			])


func _expect_final_wave_costs_are_bounded() -> void:
	var costs: Dictionary = {}
	var cost_values: Array = []
	for faction_id: StringName in EXPECTED_FACTIONS:
		var cost: float = _late_wave_cost(faction_id)
		costs[faction_id] = cost
		cost_values.append(cost)
	var median_cost: float = _median(cost_values)
	_expect(median_cost > 0.0, "final AI wave median cost is positive")
	if median_cost <= 0.0:
		return
	for faction_id: StringName in EXPECTED_FACTIONS:
		var deviation: float = _relative_deviation(float(costs[faction_id]), median_cost)
		_expect(deviation <= MAX_COST_DEVIATION_FROM_MEDIAN,
			"%s final AI wave cost is within %.0f%% of median" % [
				String(faction_id),
				MAX_COST_DEVIATION_FROM_MEDIAN * 100.0,
			])


func _expect_static_power_budget_is_bounded() -> void:
	var powers: Dictionary = {}
	var power_values: Array = []
	for faction_id: StringName in EXPECTED_FACTIONS:
		var score: float = _army_base_power(faction_id)
		powers[faction_id] = score
		power_values.append(score)
	var median_power: float = _median(power_values)
	_expect(median_power > 0.0, "final AI wave median static power is positive")
	if median_power <= 0.0:
		return
	for faction_id: StringName in EXPECTED_FACTIONS:
		var deviation: float = _relative_deviation(float(powers[faction_id]), median_power)
		_expect(deviation <= MAX_POWER_DEVIATION_FROM_MEDIAN,
			"%s final AI wave static power is within %.0f%% of median" % [
				String(faction_id),
				MAX_POWER_DEVIATION_FROM_MEDIAN * 100.0,
			])


func _expect_static_matchup_matrix_has_no_dominant_outlier() -> void:
	for faction_id: StringName in EXPECTED_FACTIONS:
		var dominant_wins := 0
		var opponents := 0
		for opponent_id: StringName in EXPECTED_FACTIONS:
			if opponent_id == faction_id:
				continue
			opponents += 1
			var own_score: float = _army_score_against(faction_id, opponent_id)
			var opponent_score: float = _army_score_against(opponent_id, faction_id)
			if opponent_score <= 0.0:
				continue
			if own_score / opponent_score > STATIC_DOMINANCE_RATIO:
				dominant_wins += 1
		var dominant_share := float(dominant_wins) / float(max(1, opponents))
		_expect(dominant_share <= MAX_DOMINANT_FIELD_SHARE,
			"%s static matchup dominance stays at or below %.0f%% of the field" % [
				String(faction_id),
				MAX_DOMINANT_FIELD_SHARE * 100.0,
			])


func _late_wave_counts(faction_id: StringName) -> Dictionary:
	var waves: Array = _ai_script.wave_table_for_faction(faction_id)
	if waves.is_empty():
		return {}
	var entry: Dictionary = waves[waves.size() - 1]
	var counts: Dictionary = {}
	for need: Array in entry.get("comp", []):
		if need.size() >= 2:
			counts[need[0]] = int(need[1])
	return counts


func _representative_late_wave(faction_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var counts: Dictionary = _late_wave_counts(faction_id)
	for archetype in counts.keys():
		var uid: StringName = _unit_for_core_archetype(faction_id, StringName(archetype))
		var unit_data: Dictionary = FactionDB.unit(uid)
		_expect(uid != &"" and not unit_data.is_empty(),
			"%s has representative %s unit for final AI wave" % [String(faction_id), String(archetype)])
		if uid == &"" or unit_data.is_empty():
			continue
		for _i in range(int(counts[archetype])):
			out.append(unit_data)
	return out


func _unit_for_core_archetype(faction_id: StringName, archetype: StringName) -> StringName:
	var faction: Dictionary = _catalog.faction(faction_id)
	for uid in faction.get("core_unit_ids", []):
		var unit_id: StringName = StringName(uid)
		var unit_data: Dictionary = FactionDB.unit(unit_id)
		if not unit_data.is_empty() and unit_data.get("archetype", &"") == archetype:
			return unit_id
	return &""


func _late_wave_cost(faction_id: StringName) -> float:
	var total := 0.0
	for unit_data: Dictionary in _representative_late_wave(faction_id):
		total += float(FactionDB.unit_train_cost(StringName(unit_data.get("id", &""))))
	return total


func _army_base_power(faction_id: StringName) -> float:
	var total := 0.0
	for unit_data: Dictionary in _representative_late_wave(faction_id):
		total += _unit_power_against_average_target(unit_data, 1.0)
	return total


func _army_score_against(attacker_faction: StringName, defender_faction: StringName) -> float:
	var attackers: Array[Dictionary] = _representative_late_wave(attacker_faction)
	var defenders: Array[Dictionary] = _representative_late_wave(defender_faction)
	if attackers.is_empty() or defenders.is_empty():
		return 0.0
	var total := 0.0
	for attacker: Dictionary in attackers:
		var base_damage: int = max(1, int(attacker.get("damage", 0)))
		var damage_mult := 0.0
		for defender: Dictionary in defenders:
			var adjusted_damage: int = FactionDB.damage_after_bonus(
				attacker.get("archetype", &""),
				defender.get("archetype", &""),
				base_damage,
				attacker_faction,
				defender_faction
			)
			damage_mult += float(adjusted_damage) / float(base_damage)
		damage_mult /= float(defenders.size())
		total += _unit_power_against_average_target(attacker, damage_mult)
	return total


func _unit_power_against_average_target(unit_data: Dictionary, damage_mult: float) -> float:
	var hp: float = max(1.0, float(unit_data.get("hp", 1)))
	var damage: float = max(0.0, float(unit_data.get("damage", 0)))
	var cooldown: float = max(0.1, float(unit_data.get("attack_cooldown", 1.0)))
	var attack_range: float = max(0.0, float(unit_data.get("attack_range", 0.0)))
	var move_speed: float = max(0.0, float(unit_data.get("move_speed", 0.0)))
	var dps: float = damage * damage_mult / cooldown
	var range_factor: float = 1.0 + min(attack_range, 12.0) / 40.0
	var speed_factor: float = 1.0 + move_speed / 80.0
	return hp * dps * range_factor * speed_factor


func _wave_unit_count(counts: Dictionary) -> int:
	var total := 0
	for key in counts.keys():
		total += int(counts[key])
	return total


func _median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array = values.duplicate()
	sorted.sort()
	var mid := int(floor(float(sorted.size()) * 0.5))
	if sorted.size() % 2 == 1:
		return float(sorted[mid])
	return (float(sorted[mid - 1]) + float(sorted[mid])) * 0.5


func _relative_deviation(value: float, basis: float) -> float:
	if basis <= 0.0:
		return 0.0
	return abs(value - basis) / basis


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] faction balance matrix probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
