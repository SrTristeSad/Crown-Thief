extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []
var _faction_db: Variant = null


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_faction_db = get_tree().root.get_node("/root/FactionDB")
	_expect_pair_train_helpers()
	_expect_pup_handler_keep_click_queues_pair()
	_expect_normal_builder_still_queues_single()
	_finish()


func _expect_pair_train_helpers() -> void:
	_expect(_faction_db.unit_train_batch_count(&"pup_handler") == 2,
		"Pup-handler trains in a pair")
	_expect(_faction_db.unit_train_cost(&"pup_handler") == 75,
		"Pup-handler pair costs one and a half builders")
	_expect(_faction_db.unit_train_batch_count(&"mason") == 1,
		"other builders train singly")
	_expect(_faction_db.unit_train_cost(&"mason") == int(_faction_db.unit(&"mason").cost),
		"other builders use normal unit cost")


func _expect_pup_handler_keep_click_queues_pair() -> void:
	var world := _new_world(&"houndar", &"mirgath", 1000)
	var keep: Building = _spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before_gold: int = player.gold
	_expect(keep.enqueue_unit(&"pup_handler"), "Houndar Keep accepts Pup-handler training")
	_expect(player.gold == before_gold - 75, "Pup-handler pair spends 75 gold")
	_expect(keep.queue.size() == 2, "Pup-handler click queues two builders")
	_expect(keep.queue[0] == &"pup_handler" and keep.queue[1] == &"pup_handler",
		"Pup-handler batch contains two Pup-handlers")
	_expect(keep.current_train_left > 0.0, "Pup-handler pair starts training immediately")
	_free_world(world)


func _expect_normal_builder_still_queues_single() -> void:
	var world := _new_world(&"dardanor", &"mirgath", 1000)
	var keep: Building = _spawn_building(world, &"keep", GameState.TEAM_KINGDOM, Vector3.ZERO)
	var player = GameState.get_player(GameState.TEAM_KINGDOM)
	var before_gold: int = player.gold
	var mason_cost: int = int(_faction_db.unit(&"mason").cost)
	_expect(keep.enqueue_unit(&"mason"), "Dardanor Keep accepts Mason training")
	_expect(player.gold == before_gold - mason_cost, "Mason spends normal single-unit cost")
	_expect(keep.queue.size() == 1 and keep.queue[0] == &"mason", "Mason click queues one builder")
	_free_world(world)


func _new_world(human_faction: StringName, ai_faction: StringName, gold: int) -> Node3D:
	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, human_faction, gold)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, ai_faction, gold)
	var world := Node3D.new()
	get_tree().root.add_child(world)
	return world


func _spawn_building(parent: Node, building_id: StringName, team: int, pos: Vector3) -> Building:
	var BuildingScript: GDScript = load("res://scripts/core/building.gd")
	var building: Building = BuildingScript.new()
	building.setup(building_id, team, true)
	parent.add_child(building)
	building.global_position = pos
	return building


func _free_world(world: Node) -> void:
	if world != null and is_instance_valid(world):
		world.free()
	GameState.reset_match()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] Houndar pair-train probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
