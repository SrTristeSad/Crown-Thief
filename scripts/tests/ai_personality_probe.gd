extends SceneTree

var _failures: PackedStringArray = []
var _ai_script: GDScript
var _ai_source: String = ""

const FIRST_ATTACK_MIN_TIME := 120.0
const FIRST_ATTACK_MAX_TIME := 240.0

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


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_ai_script = load("res://scripts/ai/ai_controller.gd")
	_ai_source = _read_source("res://scripts/ai/ai_controller.gd")
	_expect(_ai_script != null, "AIController script loads")
	if _ai_script == null:
		_finish()
		return

	_expect_all_factions_have_build_profiles()
	_expect_all_factions_have_wave_profiles()
	_expect_build_orders_are_distinct()
	_expect_wave_profiles_are_distinct()
	_expect_first_attack_timing_is_v1_window()
	_expect_no_prethreshold_wave_fallback()
	_expect_difficulty_profiles_differ()
	_expect_legacy_aliases_normalize()
	_finish()


func _expect_all_factions_have_build_profiles() -> void:
	for faction_id: StringName in EXPECTED_FACTIONS:
		var order: Array = _ai_script.build_order_for_faction(faction_id)
		_expect(not order.is_empty(), "%s has AI build order" % String(faction_id))
		_expect(_building_count(order, &"farm") >= 2, "%s AI builds economy" % String(faction_id))
		_expect(_building_count(order, &"barracks") >= 1, "%s AI builds barracks" % String(faction_id))
		_expect(_building_count(order, &"archery") >= 1, "%s AI builds archery" % String(faction_id))
		_expect(_building_count(order, &"stable") >= 1, "%s AI builds stable" % String(faction_id))

	_expect(_first_index(_ai_script.build_order_for_faction(&"mirgath"), &"barracks")
		< _first_index(_ai_script.build_order_for_faction(&"mirgath"), &"tower"),
		"Mirgath prioritizes aggression before towers")
	_expect(_first_index(_ai_script.build_order_for_faction(&"sahanar"), &"stable")
		< _first_index(_ai_script.build_order_for_faction(&"sahanar"), &"tower"),
		"Sahanar prioritizes cavalry mobility before towers")
	_expect(_building_count(_ai_script.build_order_for_faction(&"pirust"), &"tower") >= 3,
		"Pirust prioritizes turret coverage")
	_expect(_building_count(_ai_script.build_order_for_faction(&"pirust"), &"mine") >= 2,
		"Pirust prioritizes mineral economy")


func _expect_all_factions_have_wave_profiles() -> void:
	for faction_id: StringName in EXPECTED_FACTIONS:
		var waves: Array = _ai_script.wave_table_for_faction(faction_id)
		_expect(waves.size() >= 4, "%s has staged AI wave table" % String(faction_id))
		for entry: Dictionary in waves:
			_expect(entry.has("at"), "%s wave has time threshold" % String(faction_id))
			_expect(entry.has("comp"), "%s wave has composition" % String(faction_id))
			_expect((entry.get("comp", []) as Array).size() > 0, "%s wave composition is non-empty" % String(faction_id))


func _expect_build_orders_are_distinct() -> void:
	var unique: Dictionary = {}
	for faction_id: StringName in EXPECTED_FACTIONS:
		unique[_build_order_key(_ai_script.build_order_for_faction(faction_id))] = true
	_expect(unique.keys().size() >= 6, "AI build orders are meaningfully per-faction")


func _expect_wave_profiles_are_distinct() -> void:
	var sahanar_late: Dictionary = _late_wave_counts(&"sahanar")
	_expect(int(sahanar_late.get(&"cavalry", 0)) >= int(sahanar_late.get(&"melee", 0)),
		"Sahanar late wave leans mobile")
	var granmar_late: Dictionary = _late_wave_counts(&"granmar")
	_expect(int(granmar_late.get(&"melee", 0)) >= int(granmar_late.get(&"ranged", 0)),
		"Granmar late wave leans durable melee")
	var houndar_late: Dictionary = _late_wave_counts(&"houndar")
	_expect(_total_units(houndar_late) >= 16, "Houndar late wave is swarm-sized")
	var pirust_late: Dictionary = _late_wave_counts(&"pirust")
	_expect(int(pirust_late.get(&"ranged", 0)) > 0 and int(pirust_late.get(&"cavalry", 0)) > 0,
		"Pirust late wave uses ranged plus mechanical cavalry")


func _expect_first_attack_timing_is_v1_window() -> void:
	for faction_id: StringName in EXPECTED_FACTIONS:
		var waves: Array = _ai_script.wave_table_for_faction(faction_id)
		_expect(not waves.is_empty(), "%s has wave timing data" % String(faction_id))
		if waves.is_empty():
			continue
		var first_at: float = float(waves[0].get("at", -1.0))
		_expect(first_at >= FIRST_ATTACK_MIN_TIME and first_at <= FIRST_ATTACK_MAX_TIME,
			"%s first AI wave starts in the %.0f-%.0fs V1 pressure window" % [
				String(faction_id),
				FIRST_ATTACK_MIN_TIME,
				FIRST_ATTACK_MAX_TIME,
			])
		var previous_at := first_at
		for i in range(1, waves.size()):
			var next_at: float = float(waves[i].get("at", -1.0))
			_expect(next_at > previous_at, "%s AI wave timings strictly increase" % String(faction_id))
			previous_at = next_at


func _expect_no_prethreshold_wave_fallback() -> void:
	_expect(not _ai_source.contains("comp = waves[0].comp"),
		"AI does not send the opening wave before its time threshold")


func _expect_difficulty_profiles_differ() -> void:
	var easy: Dictionary = _ai_script.difficulty_profile(&"easy")
	var normal: Dictionary = _ai_script.difficulty_profile(&"normal")
	var hard: Dictionary = _ai_script.difficulty_profile(&"hard")
	_expect(not easy.is_empty() and not normal.is_empty() and not hard.is_empty(),
		"AI exposes Easy / Normal / Hard difficulty profiles")
	_expect(float(easy.get("gold_mult", 0.0)) < float(normal.get("gold_mult", 0.0))
		and float(normal.get("gold_mult", 0.0)) < float(hard.get("gold_mult", 0.0)),
		"AI difficulty changes gold handicap")
	_expect(_ai_script.gold_handicap_per_second_for_difficulty(&"easy")
		< _ai_script.gold_handicap_per_second_for_difficulty(&"normal")
		and _ai_script.gold_handicap_per_second_for_difficulty(&"normal")
		< _ai_script.gold_handicap_per_second_for_difficulty(&"hard"),
		"AI difficulty gold handicap helper is ordered")

	var sample_wave: Array = [[&"melee", 4], [&"ranged", 2]]
	var easy_total: int = _composition_total(_ai_script.difficulty_adjusted_wave_composition(sample_wave, &"easy"))
	var normal_total: int = _composition_total(_ai_script.difficulty_adjusted_wave_composition(sample_wave, &"normal"))
	var hard_total: int = _composition_total(_ai_script.difficulty_adjusted_wave_composition(sample_wave, &"hard"))
	_expect(easy_total < normal_total and normal_total < hard_total,
		"AI difficulty changes required wave size")
	_expect(float(hard.get("research_headroom_mult", 9.0)) < float(normal.get("research_headroom_mult", 9.0))
		and float(normal.get("research_headroom_mult", 9.0)) < float(easy.get("research_headroom_mult", 9.0)),
		"AI difficulty changes tech-rush headroom")
	_expect(_ai_source.contains("_difficulty_headroom(cost, &\"research\")"),
		"AI research spending uses difficulty headroom")
	_expect(_ai_source.contains("_difficulty_headroom(cost, &\"producer\")"),
		"AI producer upgrades use difficulty headroom")


func _expect_legacy_aliases_normalize() -> void:
	_expect(_ai_script.build_order_for_faction(&"kingdom") == _ai_script.build_order_for_faction(&"dardanor"),
		"legacy kingdom AI profile resolves to Dardanor")
	_expect(_ai_script.wave_table_for_faction(&"iron_horde") == _ai_script.wave_table_for_faction(&"mirgath"),
		"legacy iron_horde AI profile resolves to Mirgath")


func _building_count(order: Array, building_id: StringName) -> int:
	var max_count := 0
	for step: Array in order:
		if step.size() >= 2 and step[0] == building_id:
			max_count = max(max_count, int(step[1]))
	return max_count


func _build_order_key(order: Array) -> String:
	var parts: PackedStringArray = []
	for step: Array in order:
		if step.size() >= 2:
			parts.append("%s:%d" % [String(step[0]), int(step[1])])
	return "|".join(parts)


func _first_index(order: Array, building_id: StringName) -> int:
	for i in range(order.size()):
		var step: Array = order[i]
		if step.size() >= 1 and step[0] == building_id:
			return i
	return 9999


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


func _total_units(counts: Dictionary) -> int:
	var total := 0
	for key in counts.keys():
		total += int(counts[key])
	return total


func _composition_total(comp: Array) -> int:
	var total := 0
	for need in comp:
		if need is Array and need.size() >= 2:
			total += int(need[1])
	return total


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures.append("Cannot read %s" % path)
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("[PASS] AI personality probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
