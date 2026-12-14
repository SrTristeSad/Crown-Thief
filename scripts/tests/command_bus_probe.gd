extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_project_autoload()
	_expect_command_bus_contract()
	_expect_serialization_and_checksums()
	_expect_order_stable_checksums()
	_expect_move_formation_offsets()
	_finish()


func _expect_project_autoload() -> void:
	var autoload_path: Variant = ProjectSettings.get_setting("autoload/CommandBus", "")
	_expect(String(autoload_path) == "*res://scripts/globals/command_bus.gd", "CommandBus is registered as a project autoload")


func _expect_command_bus_contract() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	_expect(BusScript != null, "CommandBus script loads")
	if BusScript == null:
		return
	var bus: Node = BusScript.new()
	_expect(bus.has_method("make_command"), "CommandBus exposes make_command")
	_expect(bus.has_method("submit_local_command"), "CommandBus exposes submit_local_command")
	_expect(bus.has_method("apply_command"), "CommandBus exposes apply_command")
	_expect(bus.has_method("register_node"), "CommandBus exposes register_node")
	_expect(bus.has_method("node_to_ref"), "CommandBus exposes node_to_ref")
	_expect(bus.has_method("refs_for_nodes"), "CommandBus exposes refs_for_nodes")
	_expect(bus.has_method("resolve_ref"), "CommandBus exposes resolve_ref")
	_expect(bus.has_method("serialize_vector3"), "CommandBus exposes serialize_vector3")
	_expect(bus.has_method("deserialize_vector3"), "CommandBus exposes deserialize_vector3")
	_expect(bus.has_method("command_checksum"), "CommandBus exposes command_checksum")
	_expect(bus.has_method("last_command"), "CommandBus exposes last_command")
	_expect(bus.has_method("command_history"), "CommandBus exposes command_history")
	_expect(bus.has_method("reset_history"), "CommandBus exposes reset_history")
	_expect(bus.has_method("reset_match_refs"), "CommandBus exposes reset_match_refs")
	_expect(bus.has_method("reset_for_match"), "CommandBus exposes reset_for_match")

	for kind: StringName in [
		&"move",
		&"attack_move",
		&"attack_target",
		&"repair",
		&"harvest",
		&"stop",
		&"rally",
		&"train_unit",
		&"upgrade_tower",
		&"upgrade_producer",
		&"research_tech",
		&"build_structure",
		&"hero_power",
	]:
		_expect(bus.call("is_supported_kind", kind), "CommandBus supports command kind: %s" % kind)


func _expect_serialization_and_checksums() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	if BusScript == null:
		_expect(false, "CommandBus script loads for serialization")
		return
	var bus: Node = BusScript.new()
	get_tree().root.add_child(bus)

	var marker := Node3D.new()
	marker.name = "CommandProbeMarker"
	get_tree().root.add_child(marker)
	var ref: String = String(bus.call("node_to_ref", marker))
	_expect(ref.ends_with("CommandProbeMarker"), "node_to_ref stores stable NodePath text")
	_expect(bus.call("resolve_ref", ref) == marker, "resolve_ref resolves NodePath text")

	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	var unit: Unit = UnitScript.new()
	unit.setup(&"mason", GameState.TEAM_KINGDOM)
	get_tree().root.add_child(unit)
	var semantic_ref: String = String(bus.call("register_node", unit, &"unit"))
	_expect(semantic_ref.begins_with("cmd://unit/1/mason/"), "register_node gives units semantic command refs")
	_expect(String(bus.call("node_to_ref", unit)) == semantic_ref, "node_to_ref prefers semantic command refs")
	_expect(bus.call("resolve_ref", semantic_ref) == unit, "resolve_ref resolves semantic command refs")

	var serialized: Array = bus.call("serialize_vector3", Vector3(1.23456, 0.0, -9.87654))
	_expect(serialized == [1.235, 0.0, -9.877], "serialize_vector3 quantizes world positions")
	var restored: Vector3 = bus.call("deserialize_vector3", serialized)
	_expect(is_equal_approx(restored.x, 1.235) and is_equal_approx(restored.z, -9.877), "deserialize_vector3 restores quantized values")

	var command_a: Dictionary = bus.call("make_command", &"move", GameState.TEAM_KINGDOM, [ref], "", Vector3(4.0, 0.0, 8.0), {"queued": false})
	var command_b: Dictionary = command_a.duplicate(true)
	command_b["checksum"] = 0
	command_b["checksum"] = bus.call("command_checksum", command_b)
	_expect(StringName(command_a.get("kind", &"")) == &"move", "make_command records kind")
	_expect(int(command_a.get("team", 0)) == GameState.TEAM_KINGDOM, "make_command records team")
	_expect(int(command_a.get("sequence", 0)) == 1, "make_command starts sequence at one")
	_expect(int(command_a.get("checksum", 0)) == int(command_b.get("checksum", -1)), "command checksum is deterministic for identical payloads")

	bus.call("reset_history")
	_expect((bus.call("command_history") as Array).is_empty(), "reset_history clears history")

	get_tree().root.remove_child(marker)
	marker.queue_free()
	get_tree().root.remove_child(unit)
	unit.queue_free()
	get_tree().root.remove_child(bus)
	bus.queue_free()
	GameState.reset_match()


func _expect_order_stable_checksums() -> void:
	# The shared serializer must be insensitive to dict key insertion order,
	# and entity records must hash identically regardless of group-iteration
	# order (sorted by semantic ref in _sort_records).
	var StableSerializeScript: GDScript = load("res://scripts/globals/stable_serialize.gd")
	var a: Dictionary = {}
	a["alpha"] = 1
	a["beta"] = [&"x", 2.5]
	var b: Dictionary = {}
	b["beta"] = [&"x", 2.5]
	b["alpha"] = 1
	_expect(StableSerializeScript.stable_string(a) == StableSerializeScript.stable_string(b),
		"stable_string ignores dictionary insertion order")
	_expect(StableSerializeScript.stable_checksum(a) == StableSerializeScript.stable_checksum(b),
		"stable_checksum ignores dictionary insertion order")
	_expect(StableSerializeScript.stable_string(&"x") != StableSerializeScript.stable_string("x"),
		"stable_string distinguishes StringName from String")
	var records: Array = [
		{"ref": "cmd://unit/1/footguard/2", "hp": 10},
		{"ref": "cmd://unit/1/footguard/1", "hp": 20},
		{"ref": "cmd://building/1/keep/1", "hp": 30},
	]
	var reversed_records: Array = records.duplicate()
	reversed_records.reverse()
	var sorted_a: Array = CommandBus._sort_records(records)
	var sorted_b: Array = CommandBus._sort_records(reversed_records)
	_expect(StableSerializeScript.stable_string(sorted_a) == StableSerializeScript.stable_string(sorted_b),
		"entity records hash identically regardless of collection order")


func _expect_move_formation_offsets() -> void:
	var BusScript: GDScript = load("res://scripts/globals/command_bus.gd")
	var UnitScript: GDScript = load("res://scripts/core/unit.gd")
	if BusScript == null or UnitScript == null:
		_expect(false, "CommandBus and Unit scripts load for formation offsets")
		return
	var bus: Node = BusScript.new()
	get_tree().root.add_child(bus)
	GameState.reset_match()
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)

	var units: Array = []
	for i in range(3):
		var unit: Unit = UnitScript.new()
		unit.setup(&"mason", GameState.TEAM_KINGDOM)
		get_tree().root.add_child(unit)
		bus.call("register_node", unit, &"unit")
		units.append(unit)

	var center := Vector3(10.0, 0.0, 20.0)
	var refs: Array = bus.call("refs_for_nodes", units)
	var command: Dictionary = bus.call("make_command", &"move", GameState.TEAM_KINGDOM, refs, "", center)
	var result: Dictionary = bus.call("apply_command", command)
	_expect(bool(result.get("ok", false)), "multi-unit move command applies")
	_expect(int(result.get("applied", 0)) == 3, "multi-unit move applies to every actor")
	_expect(_near(units[0].move_target, center), "first moved unit keeps the exact clicked target")
	_expect(_near(units[1].move_target, center + Vector3(0.75, 0.0, 0.0)),
		"second moved unit receives deterministic formation offset")
	_expect(_near(units[2].move_target, center + Vector3(-0.75, 0.0, 1.5)),
		"third moved unit receives deterministic formation offset")

	for raw in units:
		var unit: Unit = raw
		get_tree().root.remove_child(unit)
		unit.queue_free()
	get_tree().root.remove_child(bus)
	bus.queue_free()
	GameState.reset_match()


func _near(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) < 0.001


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] command bus probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
