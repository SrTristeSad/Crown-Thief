extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var faction_db: Variant = root.get_node("/root/FactionDB")
	for pair in [
		[&"captain_lieutenant", &"pit_reaver"],
		[&"kazran", &"footguard"],
		[&"sila_heartwarden", &"pit_reaver"],
		[&"zeb_caretaker", &"footguard"],
		[&"aman_vizier", &"pit_reaver"],
		[&"vrenn_jarl", &"footguard"],
		[&"ilta_foundress", &"pit_reaver"],
		[&"vona_packmother", &"footguard"],
	]:
		_expect_hero_handles_basic_melee_wave(faction_db, pair[0], pair[1], 3, 1.5)

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return

	print("[PASS] hero balance probe")
	quit(0)


func _expect_hero_handles_basic_melee_wave(faction_db: Variant, hero_id: StringName, enemy_id: StringName, enemy_count: int, min_margin: float) -> void:
	var hero: Dictionary = faction_db.unit(hero_id)
	var enemy: Dictionary = faction_db.unit(enemy_id)
	if hero.is_empty() or enemy.is_empty():
		_failures.append("Missing unit data for %s vs %s" % [String(hero_id), String(enemy_id)])
		return

	var enemy_dps: float = float(enemy.damage * enemy_count) / float(enemy.attack_cooldown)
	var hero_time_to_die: float = float(hero.hp) / enemy_dps
	var hits_per_enemy: int = int(ceil(float(enemy.hp) / float(hero.damage)))
	var hero_time_to_clear: float = float(hits_per_enemy * enemy_count) * float(hero.attack_cooldown)
	var margin: float = hero_time_to_die - hero_time_to_clear

	if margin < min_margin:
		_failures.append(
			"%s loses basic-wave math: survives %.2fs, needs %.2fs to clear %d x %s (margin %.2fs, required %.2fs)" %
			[String(hero.display_name), hero_time_to_die, hero_time_to_clear, enemy_count, String(enemy.display_name), margin, min_margin]
		)
