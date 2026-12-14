extends Node
## Runtime stability probe for the full HUD/game boot path.
##
## Runs scene-bound (extends Node, launched via .tscn) so autoloads resolve at
## parse time. The probe configures a no-socket LAN-style idle match to keep AI
## from legitimately spawning units/buildings while it samples HUD/world churn.

const GAME_SCENE_PATH := "res://scenes/game.tscn"
const IDLE_MAP_PATH := "res://maps/forest_crossing.json"
const WARMUP_FRAMES := 30
const SAMPLE_FRAMES := 240
const MAX_STATIC_MEMORY_GROWTH_BYTES := 8 * 1024 * 1024
const MAX_NODE_COUNT_GROWTH := 8
const MAX_ORPHAN_NODES := 0

var _failures: PackedStringArray = []
var _game: Node = null


func _ready() -> void:
	await get_tree().process_frame
	await _run()
	await _cleanup()
	_finish()


func _run() -> void:
	_prepare_idle_match_state()
	var scene: PackedScene = load(GAME_SCENE_PATH) as PackedScene
	_expect(scene != null, "game scene loads for HUD idle stability probe")
	if scene == null:
		return

	_game = scene.instantiate()
	_expect(_game != null, "game scene instantiates for HUD idle stability probe")
	if _game == null:
		return
	add_child(_game)

	for _i in range(WARMUP_FRAMES):
		await get_tree().process_frame
	var baseline: Dictionary = _sample_performance()

	for _i in range(SAMPLE_FRAMES):
		await get_tree().process_frame
	var final: Dictionary = _sample_performance()

	var baseline_memory: int = int(baseline.get("static_memory", 0))
	var final_memory: int = int(final.get("static_memory", 0))
	var baseline_nodes: int = int(baseline.get("node_count", 0))
	var final_nodes: int = int(final.get("node_count", 0))
	var final_orphans: int = int(final.get("orphan_nodes", 0))

	_expect(final_memory <= baseline_memory + MAX_STATIC_MEMORY_GROWTH_BYTES,
		"HUD idle static memory stays bounded: baseline=%d final=%d max_growth=%d" %
		[baseline_memory, final_memory, MAX_STATIC_MEMORY_GROWTH_BYTES])
	_expect(final_nodes <= baseline_nodes + MAX_NODE_COUNT_GROWTH,
		"HUD idle node count stays bounded: baseline=%d final=%d max_growth=%d" %
		[baseline_nodes, final_nodes, MAX_NODE_COUNT_GROWTH])
	_expect(final_orphans <= MAX_ORPHAN_NODES,
		"HUD idle leaves zero orphan nodes: final=%d max=%d" %
		[final_orphans, MAX_ORPHAN_NODES])


func _prepare_idle_match_state() -> void:
	get_tree().paused = false
	GameState.reset_match()
	Selection.clear()
	MapSession.clear()
	MapSession.select_builtin(IDLE_MAP_PATH)
	MapSession.select_factions(&"dardanor", &"mirgath")
	# configure_lan_host only mutates deterministic lobby state. It does not
	# open a socket; host_lan is the method that creates the ENet peer.
	MultiplayerState.configure_lan_host(
		MultiplayerState.DEFAULT_PORT,
		&"dardanor",
		&"mirgath",
		IDLE_MAP_PATH,
		10101
	)


func _sample_performance() -> Dictionary:
	return {
		"static_memory": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"node_count": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphan_nodes": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
	}


func _cleanup() -> void:
	if _game != null and is_instance_valid(_game):
		remove_child(_game)
		_game.queue_free()
		_game = null
	for _i in range(2):
		await get_tree().process_frame
	GameState.reset_match()
	Selection.clear()
	MapSession.clear()
	MultiplayerState.reset_session()
	get_tree().paused = false
	var cleanup_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_expect(cleanup_orphans <= MAX_ORPHAN_NODES,
		"HUD idle cleanup leaves zero orphan nodes: final=%d max=%d" %
		[cleanup_orphans, MAX_ORPHAN_NODES])


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] hud idle stability probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
