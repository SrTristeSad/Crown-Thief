extends Node
## Scene-bound (runner stub in scenes/tests/) so autoloads resolve at
## parse time; the bare --script path fails to compile autoload identifiers.

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_project_autoload()
	_expect_discovery_contract()
	_expect_setup_screen_controls()
	_finish()


func _expect_project_autoload() -> void:
	var autoload_path: Variant = ProjectSettings.get_setting("autoload/LobbyDiscovery", "")
	_expect(String(autoload_path) == "*res://scripts/globals/lobby_discovery.gd", "LobbyDiscovery is registered as a project autoload")


func _expect_discovery_contract() -> void:
	var DiscoveryScript: GDScript = load("res://scripts/globals/lobby_discovery.gd")
	_expect(DiscoveryScript != null, "LobbyDiscovery script loads")
	if DiscoveryScript == null:
		return
	var discovery: Node = DiscoveryScript.new()
	_expect(discovery.has_method("advertisement_packet"), "LobbyDiscovery exposes advertisement_packet")
	_expect(discovery.has_method("encode_packet"), "LobbyDiscovery exposes encode_packet")
	_expect(discovery.has_method("decode_packet"), "LobbyDiscovery exposes decode_packet")
	_expect(discovery.has_method("validate_packet"), "LobbyDiscovery exposes validate_packet")
	_expect(discovery.has_method("record_discovered_host"), "LobbyDiscovery exposes record_discovered_host")
	_expect(discovery.has_method("discovered_hosts"), "LobbyDiscovery exposes discovered_hosts")
	_expect(discovery.has_method("clear_hosts"), "LobbyDiscovery exposes clear_hosts")
	_expect(discovery.has_method("expire_hosts"), "LobbyDiscovery exposes expire_hosts")
	_expect(discovery.has_method("start_advertising"), "LobbyDiscovery exposes start_advertising")
	_expect(discovery.has_method("stop_advertising"), "LobbyDiscovery exposes stop_advertising")
	_expect(discovery.has_method("start_scanning"), "LobbyDiscovery exposes start_scanning")
	_expect(discovery.has_method("stop_scanning"), "LobbyDiscovery exposes stop_scanning")
	_expect(discovery.has_method("configure_join_from_host"), "LobbyDiscovery exposes configure_join_from_host")

	var packet: Dictionary = discovery.call(
		"advertisement_packet",
		24580,
		&"dardanor",
		&"mirgath",
		"res://maps/forest_crossing.json",
		123,
		"Forest Crossing"
	)
	_expect(String(packet.get("protocol", "")) == "banners_of_the_eight_lan", "advertisement carries protocol id")
	_expect(int(packet.get("listen_port", 0)) == 24580, "advertisement carries ENet listen port")
	_expect(StringName(String(packet.get("host_faction", ""))) == &"dardanor", "advertisement carries host faction")
	_expect(StringName(String(packet.get("guest_faction", ""))) == &"mirgath", "advertisement carries guest faction")
	_expect(String(packet.get("config_digest", "")) != "", "advertisement carries config digest")
	var StateScript: GDScript = load("res://scripts/globals/multiplayer_state.gd")
	var state: Node = StateScript.new()
	state.call("configure_lan_host", 24580, &"dardanor", &"mirgath", "res://maps/forest_crossing.json", 123)
	_expect(String(packet.get("config_digest", "")) == String(state.call("match_config_digest")), "advertisement digest matches MultiplayerState host digest")
	state.queue_free()
	var encoded: PackedByteArray = discovery.call("encode_packet", packet)
	_expect(encoded.size() > 0, "advertisement encodes to UDP bytes")
	var decoded: Dictionary = discovery.call("decode_packet", encoded)
	_expect(bool(discovery.call("validate_packet", decoded).get("ok", false)), "decoded advertisement validates")

	var host: Dictionary = discovery.call("record_discovered_host", decoded, "192.168.1.10", 24581)
	_expect(String(host.get("address", "")) == "192.168.1.10", "record_discovered_host stores sender address")
	_expect(int(host.get("listen_port", 0)) == 24580, "record_discovered_host keeps advertised listen port")
	_expect((discovery.call("discovered_hosts") as Array).size() == 1, "discovered_hosts returns recorded host")
	discovery.call("expire_hosts", Time.get_ticks_msec() + 6000)
	_expect((discovery.call("discovered_hosts") as Array).is_empty(), "expire_hosts drops stale hosts")


func _expect_setup_screen_controls() -> void:
	var screen_file := FileAccess.open("res://scripts/scenes/skirmish_setup.gd", FileAccess.READ)
	_expect(screen_file != null, "Skirmish setup source opens")
	if screen_file == null:
		return
	var source: String = screen_file.get_as_text()
	screen_file.close()
	_expect(source.contains("LobbyScanButton"), "Skirmish setup exposes a lobby scan button")
	_expect(source.contains("LobbyHostList"), "Skirmish setup exposes a discovered-host list")
	_expect(source.contains("LobbyDiscovery.start_scanning"), "Skirmish setup can start LAN discovery scanning")
	_expect(source.contains("LobbyDiscovery.start_advertising"), "Skirmish setup advertises hosted LAN lobbies")


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] lobby discovery probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
