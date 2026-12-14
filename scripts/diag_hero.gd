extends Node
## Diagnostic: spawn a hero, give it XP, assert level/HP/damage scales.

func _ready() -> void:
	# Wait one frame so autoloads are ready.
	await get_tree().process_frame

	GameState.reset_match()
	GameState.register_player(1, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(2, GameState.AI, &"mirgath", 500)

	var hero := Unit.new()
	hero.setup(&"captain_lieutenant", 1)
	add_child(hero)

	var base_hp: int = hero.max_hp
	var base_dmg: int = hero.data.damage
	print("[diag] base level=", hero.get_level(), " hp=", base_hp, " dmg=", base_dmg, " xp_to_next=", hero.get_xp_to_next())
	assert(hero.is_hero())
	assert(hero.get_level() == 1)

	hero.gain_xp(120)
	print("[diag] after 120 xp: level=", hero.get_level(), " hp=", hero.max_hp, " dmg=", hero.data.damage)
	assert(hero.get_level() == 2, "should be level 2 after 120 xp")
	assert(hero.max_hp > base_hp, "hp should grow")
	assert(hero.data.damage > base_dmg, "damage should grow")

	hero.gain_xp(250)
	print("[diag] after +250 xp: level=", hero.get_level(), " hp=", hero.max_hp, " dmg=", hero.data.damage)
	assert(hero.get_level() == 3, "should be level 3")

	var ally := Unit.new()
	ally.setup(&"footguard", 1)
	add_child(ally)
	ally.global_position = hero.global_position + Vector3(2, 0, 0)
	ally.hp = 10
	var before_hp: int = ally.hp
	var ok: bool = hero.use_power(&"heal_aura", hero.global_position)
	print("[diag] heal_aura ok=", ok, " ally hp ", before_hp, "->", ally.hp)
	assert(ok)
	assert(ally.hp > before_hp, "ally should be healed")

	var enemy := Unit.new()
	enemy.setup(&"pit_reaver", 2)
	add_child(enemy)
	enemy.global_position = hero.global_position + Vector3(3, 0, 0)
	var enemy_hp_before: int = enemy.hp
	var ok2: bool = hero.use_power(&"smite", hero.global_position)
	print("[diag] smite ok=", ok2, " enemy hp ", enemy_hp_before, "->", enemy.hp)
	assert(ok2)
	assert(enemy.hp < enemy_hp_before, "enemy should be hit")

	var cd: float = hero.get_power_cooldown(&"heal_aura")
	print("[diag] heal_aura cooldown=", cd)
	assert(cd > 0.0)
	assert(not hero.can_use_power(&"heal_aura"))

	print("[diag] OK — all hero checks passed")
	get_tree().quit()
