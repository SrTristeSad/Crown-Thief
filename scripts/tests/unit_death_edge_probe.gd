extends Node
## unit_death_edge_probe — BFME TODO P0-4 (verified subset).
## (a) A lethal DoT tick must not leave stale entries in _status_effects —
##     the survivor list processed so far is committed before the early
##     return on death.
## (d) Hero level-up must deep-copy the catalog data snapshot so the shared
##     FactionDB dict can never be mutated through a leveled hero.
## The AOE helpers and tech stacking claims from the same audit item were
## verified BENIGN (validity re-checks and hard caps already present).
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at parse
## time.

const UnitScript: GDScript = preload("res://scripts/core/unit.gd")

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_reset()
	_expect_lethal_dot_commits_survivors()
	_expect_level_up_isolates_catalog_data()
	_expect_dot_survives_freed_source()
	GameState.reset_match()
	_finish()


func _reset() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 1000)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 1000)


func _expect_lethal_dot_commits_survivors() -> void:
	var unit: Unit = UnitScript.new()
	unit.setup(&"footguard", GameState.TEAM_KINGDOM)
	get_tree().root.add_child(unit)
	unit.hp = 4
	# First effect kills on its first whole-damage tick; the second has not
	# been processed yet at that point and must not survive as stale state.
	unit.add_status_effect(&"bleed", 10.0, 3.0, null)
	unit.add_status_effect(&"burn", 1.0, 3.0, null)
	_expect(unit._status_effects.size() == 2, "two DoT effects active before the lethal tick")
	unit._tick_status_effects(0.6)
	_expect(unit.dead, "lethal DoT tick kills the unit")
	_expect(unit._status_effects.is_empty(),
		"no stale status entries outlive the death frame (got %d)" % unit._status_effects.size())
	get_tree().root.remove_child(unit)
	unit.free()


func _expect_level_up_isolates_catalog_data() -> void:
	var catalog: Dictionary = FactionDB.unit(&"captain_lieutenant")
	var catalog_damage: int = int(catalog.get("damage", 0))
	var hero: Unit = UnitScript.new()
	hero.setup(&"captain_lieutenant", GameState.TEAM_KINGDOM)
	get_tree().root.add_child(hero)
	hero.gain_xp(100)
	_expect(hero.get_level() == 2, "hero levels up from granted XP")
	_expect(not is_same(hero.data, catalog), "leveled hero data is a local copy, not the catalog dict")
	_expect(int(hero.data.get("damage", 0)) > catalog_damage, "leveled hero damage increased locally")
	_expect(int(FactionDB.unit(&"captain_lieutenant").get("damage", 0)) == catalog_damage,
		"FactionDB catalog damage is untouched by hero level-up")
	get_tree().root.remove_child(hero)
	hero.free()


func _expect_dot_survives_freed_source() -> void:
	# A DoT whose attacker died mid-effect must keep ticking cleanly —
	# passing the freed Object into the typed damage path spammed script
	# errors and drowned the 2026-06-11 balance soak.
	var unit: Unit = UnitScript.new()
	unit.setup(&"footguard", GameState.TEAM_KINGDOM)
	get_tree().root.add_child(unit)
	unit.hp = 50
	var attacker: Unit = UnitScript.new()
	attacker.setup(&"pit_reaver", GameState.TEAM_HORDE)
	get_tree().root.add_child(attacker)
	unit.add_status_effect(&"bleed", 10.0, 3.0, attacker)
	get_tree().root.remove_child(attacker)
	attacker.free()
	var before: int = unit.hp
	unit._tick_status_effects(1.0)
	_expect(unit.hp < before, "DoT keeps dealing damage after its source is freed")
	_expect(not unit.dead, "victim survives the sanitized tick")
	get_tree().root.remove_child(unit)
	unit.free()


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
	else:
		_failures.append(label)
		printerr("FAIL: %s" % label)


func _finish() -> void:
	if _failures.is_empty():
		print("[PASS] unit death edge probe")
		get_tree().quit(0)
	else:
		printerr("unit death edge probe: %d failure(s)" % _failures.size())
		get_tree().quit(1)
