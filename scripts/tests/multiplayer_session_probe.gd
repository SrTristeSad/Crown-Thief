extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_project_autoload()
	_expect_multiplayer_state_contract()
	await _expect_setup_screen_controls()
	_expect_game_setup_ai_gate()
	_finish()


func _expect_project_autoload() -> void:
	var autoload_path: Variant = ProjectSettings.get_setting("autoload/MultiplayerState", "")
	_expect(String(autoload_path) == "*res://scripts/globals/multiplayer_state.gd", "MultiplayerState is registered as a project autoload")


func _expect_multiplayer_state_contract() -> void:
	var StateScript: GDScript = load("res://scripts/globals/multiplayer_state.gd")
	_expect(StateScript != null, "MultiplayerState script loads")
	if StateScript == null:
		return

	var state: Node = StateScript.new()
	_expect(state.has_method("configure_offline"), "MultiplayerState exposes configure_offline")
	_expect(state.has_method("configure_lan_host"), "MultiplayerState exposes configure_lan_host")
	_expect(state.has_method("configure_lan_join"), "MultiplayerState exposes configure_lan_join")
	_expect(state.has_method("host_lan"), "MultiplayerState exposes host_lan")
	_expect(state.has_method("join_lan"), "MultiplayerState exposes join_lan")
	_expect(state.has_method("reset_session"), "MultiplayerState exposes reset_session")
	_expect(state.has_method("has_multiplayer_match"), "MultiplayerState exposes has_multiplayer_match")
	_expect(state.has_method("player_kind_for_team"), "MultiplayerState exposes player_kind_for_team")
	_expect(state.has_method("faction_for_team"), "MultiplayerState exposes faction_for_team")
	_expect(state.has_method("validate_lobby"), "MultiplayerState exposes validate_lobby")
	_expect(state.has_method("snapshot"), "MultiplayerState exposes snapshot")

	state.call("configure_offline", &"verdant", &"mirgath", "res://maps/forest_crossing.json", 99)
	_expect(not bool(state.call("has_multiplayer_match")), "offline configuration is not treated as multiplayer")
	_expect(int(state.call("player_kind_for_team", GameState.TEAM_KINGDOM)) == GameState.HUMAN, "offline local team is human")
	_expect(int(state.call("player_kind_for_team", GameState.TEAM_HORDE)) == GameState.AI, "offline opponent remains AI")

	state.call("configure_lan_host", 24580, &"dardanor", &"ashen", "res://maps/velkun_approach.json", 1234)
	var host_snapshot: Dictionary = state.call("snapshot")
	_expect(bool(state.call("has_multiplayer_match")), "LAN host configuration is treated as multiplayer")
	_expect(StringName(host_snapshot.get("mode", &"")) == &"lan_host", "LAN host stores host mode")
	_expect(int(host_snapshot.get("local_team", 0)) == GameState.TEAM_KINGDOM, "LAN host controls team 1 locally")
	_expect(int(host_snapshot.get("remote_team", 0)) == GameState.TEAM_HORDE, "LAN host assigns remote team 2")
	_expect(int(state.call("player_kind_for_team", GameState.TEAM_KINGDOM)) == GameState.HUMAN, "LAN host local team is human")
	_expect(int(state.call("player_kind_for_team", GameState.TEAM_HORDE)) == GameState.HUMAN, "LAN host remote team is human, not AI")
	_expect(StringName(state.call("faction_for_team", GameState.TEAM_KINGDOM)) == &"dardanor", "LAN host local faction normalizes")
	_expect(StringName(state.call("faction_for_team", GameState.TEAM_HORDE)) == &"ashen", "LAN host remote faction normalizes")

	state.call("configure_lan_join", "127.0.0.1", 24581, &"houndar", &"pirust", "res://maps/maugrad_outskirts.json", 5678)
	var join_snapshot: Dictionary = state.call("snapshot")
	_expect(StringName(join_snapshot.get("mode", &"")) == &"lan_join", "LAN join stores client mode")
	_expect(int(join_snapshot.get("local_team", 0)) == GameState.TEAM_HORDE, "LAN join controls team 2 locally")
	_expect(int(join_snapshot.get("remote_team", 0)) == GameState.TEAM_KINGDOM, "LAN join assigns host to team 1")
	_expect(StringName(state.call("faction_for_team", GameState.TEAM_HORDE)) == &"houndar", "LAN join local faction normalizes")
	_expect(StringName(state.call("faction_for_team", GameState.TEAM_KINGDOM)) == &"pirust", "LAN join remote faction normalizes")
	var validation: Dictionary = state.call("validate_lobby")
	_expect(bool(validation.get("ok", false)), "valid LAN join lobby passes validation")

	state.call("configure_lan_join", "", 80, &"houndar", &"pirust", "", 0)
	validation = state.call("validate_lobby")
	_expect(not bool(validation.get("ok", true)), "invalid LAN join lobby fails validation")
	var errors: Array = validation.get("errors", []) as Array
	_expect(errors.has("address required"), "invalid LAN join reports missing address")
	_expect(errors.has("port out of range"), "invalid LAN join reports invalid port")


func _expect_setup_screen_controls() -> void:
	var ScreenScript: GDScript = load("res://scripts/scenes/skirmish_setup.gd")
	_expect(ScreenScript != null, "Skirmish setup script loads")
	if ScreenScript == null:
		return
	var screen: Control = ScreenScript.new()
	get_tree().root.add_child(screen)
	await get_tree().process_frame

	_expect(_find_node(screen, "MultiplayerModeButton") is Button, "Skirmish setup exposes a multiplayer mode button")
	_expect(_find_node(screen, "MultiplayerAddressEdit") is LineEdit, "Skirmish setup exposes a LAN address field")
	_expect(_find_node(screen, "MultiplayerPortSpinBox") is SpinBox, "Skirmish setup exposes a LAN port field")
	_expect(_find_node(screen, "MultiplayerStatusLabel") is Label, "Skirmish setup exposes multiplayer status")

	get_tree().root.remove_child(screen)
	screen.queue_free()


func _expect_game_setup_ai_gate() -> void:
	var GameSetupScript: GDScript = load("res://scripts/scenes/game_setup.gd")
	_expect(GameSetupScript != null, "Game setup script loads")
	if GameSetupScript == null:
		return
	var setup: Node = GameSetupScript.new()
	_expect(setup.has_method("should_spawn_ai"), "Game setup exposes should_spawn_ai")


func _find_node(from_node: Node, node_name: String) -> Node:
	if from_node.name == node_name:
		return from_node
	for child: Node in from_node.get_children():
		var found: Node = _find_node(child, node_name)
		if found != null:
			return found
	return null


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] multiplayer session probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
