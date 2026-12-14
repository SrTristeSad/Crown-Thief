extends Node
## squad_entity_probe — BFME TODO P1-1, foundation slice.
## Covers: units sharing a squad_id form one Squad coordinator on enter-tree;
## aggregate HP tracks members; partial losses shrink membership; the squad
## frees itself when wiped; batch training stamps one fresh tag per batch
## (Houndar pair-train) so trained members squad up; squad_id round-trips
## through unit save dicts and squads re-form on restore.
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at parse
## time.

const UnitScript: GDScript = preload("res://scripts/core/unit.gd")
const BuildingScript: GDScript = preload("res://scripts/core/building.gd")
const SquadScript: GDScript = preload("res://scripts/core/squad.gd")

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_reset()
	await _expect_squad_forms_and_wipes()
	await _expect_batch_training_squads_up()
	await _expect_save_round_trip()
	GameState.reset_match()
	_finish()


func _reset() -> void:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"houndar", 1000)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 1000)


func _spawn_member(world: Node3D, tag: StringName, at: Vector3) -> Unit:
	var u: Unit = UnitScript.new()
	u.setup(&"tooth_and_claw", GameState.TEAM_KINGDOM)
	u.squad_id = tag
	world.add_child(u)
	u.global_position = at
	return u


func _expect_squad_forms_and_wipes() -> void:
	var world := Node3D.new()
	get_tree().root.add_child(world)
	var a := _spawn_member(world, &"probe_squad", Vector3.ZERO)
	var b := _spawn_member(world, &"probe_squad", Vector3(2, 0, 0))
	var c := _spawn_member(world, &"probe_squad", Vector3(4, 0, 0))
	var squad: Node = SquadScript.for_unit(a)
	_expect(squad != null, "units sharing a tag form one Squad")
	if squad != null:
		_expect(squad.alive_members().size() == 3, "squad tracks all three members")
		_expect(is_same(SquadScript.for_unit(c), squad), "all members resolve to the same Squad")
		var agg: Vector2i = squad.aggregate_hp()
		_expect(agg.x == agg.y and agg.x > 0, "aggregate HP sums healthy members")
		b.apply_damage(999999)
		_expect(squad.alive_members().size() == 2, "losses shrink squad membership")
		a.apply_damage(999999)
		c.apply_damage(999999)
		await get_tree().process_frame
		_expect(SquadScript.lookup(GameState.TEAM_KINGDOM, &"probe_squad") == null,
			"wiped squad leaves the registry")
	get_tree().root.remove_child(world)
	world.queue_free()
	await get_tree().process_frame


func _expect_batch_training_squads_up() -> void:
	var world := Node3D.new()
	get_tree().root.add_child(world)
	var keep: Node3D = BuildingScript.new()
	keep.setup(&"keep", GameState.TEAM_KINGDOM, true)
	world.add_child(keep)
	keep.global_position = Vector3.ZERO
	# Houndar Pup-handlers pair-train (batch 2) — the established batch path.
	_expect(keep.enqueue_unit(&"pup_handler"), "keep enqueues the pair-trained builder")
	_expect(keep.queue.size() == 2, "pair-train occupies two queue slots")
	_expect(keep.queue_squad_tags.size() == 2, "tag queue stays parallel to the unit queue")
	var tag: StringName = keep.queue_squad_tags[0]
	_expect(tag != &"" and tag == keep.queue_squad_tags[1], "batch entries share one fresh squad tag")
	# Drain training instantly.
	keep.current_train_left = 0.01
	keep._producer_tick(1.0)
	keep.current_train_left = 0.01
	keep._producer_tick(1.0)
	await get_tree().process_frame
	var squad: Node = SquadScript.lookup(GameState.TEAM_KINGDOM, tag)
	_expect(squad != null and squad.alive_members().size() == 2,
		"both pair-trained members join the same Squad")
	get_tree().root.remove_child(world)
	world.queue_free()
	await get_tree().process_frame


func _expect_save_round_trip() -> void:
	var world := Node3D.new()
	get_tree().root.add_child(world)
	var u := _spawn_member(world, &"saved_squad", Vector3.ZERO)
	var saved: Dictionary = u.to_save_dict()
	_expect(String(saved.get("squad_id", "")) == "saved_squad", "unit save dict records squad_id")
	var clone: Unit = UnitScript.new()
	clone.setup(&"tooth_and_claw", GameState.TEAM_KINGDOM)
	world.add_child(clone)
	clone.restore_from_save_dict(saved)
	_expect(clone.squad_id == &"saved_squad", "restore reinstates squad_id")
	var squad: Node = SquadScript.for_unit(clone)
	_expect(squad != null and squad.alive_members().has(clone),
		"restored unit rejoins its Squad")
	get_tree().root.remove_child(world)
	world.queue_free()
	await get_tree().process_frame


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("PASS: %s" % label)
	else:
		_failures.append(label)
		printerr("FAIL: %s" % label)


func _finish() -> void:
	if _failures.is_empty():
		print("[PASS] squad entity probe")
		get_tree().quit(0)
	else:
		printerr("squad entity probe: %d failure(s)" % _failures.size())
		get_tree().quit(1)
