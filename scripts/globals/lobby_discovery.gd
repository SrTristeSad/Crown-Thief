extends Node
## LobbyDiscovery (autoload)
##
## UDP broadcast discovery for LAN hosts. The packet helpers are pure and
## probe-friendly; socket methods only run when the setup screen starts scan
## or advertising.

const StableSerializeScript: GDScript = preload("res://scripts/globals/stable_serialize.gd")
signal hosts_changed(hosts: Array)
signal discovery_status_changed(status: StringName, message: String)

const PROTOCOL := "banners_of_the_eight_lan"
const VERSION := 1
const DISCOVERY_PORT := 24581
const BROADCAST_ADDRESS := "255.255.255.255"
const ADVERTISE_INTERVAL_SEC := 1.0
const SCAN_POLL_INTERVAL_SEC := 0.15
const HOST_TTL_MSEC := 5000

var _advertising: bool = false
var _scanning: bool = false
var _advertise_packet: Dictionary = {}
var _advertise_accum: float = 0.0
var _scan_accum: float = 0.0
var _hosts_by_key: Dictionary = {}
var _sender: PacketPeerUDP = null
var _receiver: PacketPeerUDP = null


func _process(delta: float) -> void:
	if _advertising:
		_advertise_accum += delta
		if _advertise_accum >= ADVERTISE_INTERVAL_SEC:
			_advertise_accum = 0.0
			_send_advertisement()
	if _scanning:
		_scan_accum += delta
		if _scan_accum >= SCAN_POLL_INTERVAL_SEC:
			_scan_accum = 0.0
			_poll_discovery_packets()
			expire_hosts()


func advertisement_packet(listen_port: int, host_faction: StringName, guest_faction: StringName,
		map_path: String, seed: int, map_name: String = "") -> Dictionary:
	var packet: Dictionary = {
		"protocol": PROTOCOL,
		"version": VERSION,
		"listen_port": clampi(listen_port, MultiplayerState.MIN_PORT, MultiplayerState.MAX_PORT),
		"host_faction": String(FactionDB.normalize_faction_id(host_faction)),
		"guest_faction": String(FactionDB.normalize_faction_id(guest_faction)),
		"map_path": map_path,
		"map_name": map_name,
		"match_seed": max(0, seed),
		"config_digest": _config_digest(listen_port, host_faction, guest_faction, map_path, seed),
		"advertised_msec": Time.get_ticks_msec(),
	}
	return packet


func encode_packet(packet: Dictionary) -> PackedByteArray:
	return JSON.stringify(packet).to_utf8_buffer()


func decode_packet(bytes: PackedByteArray) -> Dictionary:
	var text: String = bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func validate_packet(packet: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	if String(packet.get("protocol", "")) != PROTOCOL:
		errors.append("protocol mismatch")
	if int(packet.get("version", 0)) != VERSION:
		errors.append("version mismatch")
	var listen_port: int = int(packet.get("listen_port", 0))
	if listen_port < MultiplayerState.MIN_PORT or listen_port > MultiplayerState.MAX_PORT:
		errors.append("invalid listen port")
	var host_faction: StringName = FactionDB.normalize_faction_id(StringName(String(packet.get("host_faction", ""))))
	if FactionDB.faction(host_faction).is_empty():
		errors.append("invalid host faction")
	var guest_faction: StringName = FactionDB.normalize_faction_id(StringName(String(packet.get("guest_faction", ""))))
	if FactionDB.faction(guest_faction).is_empty():
		errors.append("invalid guest faction")
	if String(packet.get("map_path", "")).strip_edges() == "":
		errors.append("missing map path")
	if String(packet.get("config_digest", "")).strip_edges() == "":
		errors.append("missing config digest")
	return {"ok": errors.is_empty(), "errors": errors}


func start_advertising(listen_port: int, host_faction: StringName, guest_faction: StringName,
		map_path: String, seed: int, map_name: String = "") -> Dictionary:
	stop_advertising()
	var packet: Dictionary = advertisement_packet(listen_port, host_faction, guest_faction, map_path, seed, map_name)
	var validation: Dictionary = validate_packet(packet)
	if not bool(validation.get("ok", false)):
		return validation
	_sender = PacketPeerUDP.new()
	_sender.set_broadcast_enabled(true)
	var dest_err: int = _sender.set_dest_address(BROADCAST_ADDRESS, DISCOVERY_PORT)
	if dest_err != OK:
		_sender = null
		return {"ok": false, "errors": ["broadcast destination failed: %d" % dest_err]}
	_advertise_packet = packet
	_advertising = true
	_advertise_accum = ADVERTISE_INTERVAL_SEC
	discovery_status_changed.emit(&"advertising", "Advertising LAN lobby on port %d." % listen_port)
	return {"ok": true, "packet": packet}


func stop_advertising() -> void:
	_advertising = false
	_advertise_packet = {}
	_advertise_accum = 0.0
	if _sender != null:
		_sender.close()
		_sender = null


func start_scanning(listen_port: int = DISCOVERY_PORT) -> Dictionary:
	stop_scanning()
	_receiver = PacketPeerUDP.new()
	var err: int = _receiver.bind(listen_port, "*")
	if err != OK:
		_receiver = null
		return {"ok": false, "errors": ["discovery bind failed: %d" % err], "port": listen_port}
	_scanning = true
	_scan_accum = SCAN_POLL_INTERVAL_SEC
	discovery_status_changed.emit(&"scanning", "Scanning LAN hosts on UDP %d." % listen_port)
	return {"ok": true, "port": listen_port}


func stop_scanning() -> void:
	_scanning = false
	_scan_accum = 0.0
	if _receiver != null:
		_receiver.close()
		_receiver = null


func stop_all() -> void:
	stop_advertising()
	stop_scanning()


func clear_hosts() -> void:
	_hosts_by_key.clear()
	hosts_changed.emit(discovered_hosts())


func discovered_hosts() -> Array:
	var hosts: Array = _hosts_by_key.values()
	return _sort_hosts(hosts)


func record_discovered_host(packet: Dictionary, address: String, source_port: int) -> Dictionary:
	var validation: Dictionary = validate_packet(packet)
	if not bool(validation.get("ok", false)):
		return {"ok": false, "errors": validation.get("errors", [])}
	var host: Dictionary = packet.duplicate(true)
	host["ok"] = true
	host["address"] = address
	host["source_port"] = source_port
	host["last_seen_msec"] = Time.get_ticks_msec()
	var key: String = _host_key(host)
	_hosts_by_key[key] = host
	hosts_changed.emit(discovered_hosts())
	return host


func expire_hosts(now_msec: int = -1) -> void:
	var now: int = Time.get_ticks_msec() if now_msec < 0 else now_msec
	var changed: bool = false
	for key in _hosts_by_key.keys():
		var host: Dictionary = _hosts_by_key.get(key, {}) as Dictionary
		if now - int(host.get("last_seen_msec", 0)) > HOST_TTL_MSEC:
			_hosts_by_key.erase(key)
			changed = true
	if changed:
		hosts_changed.emit(discovered_hosts())


func configure_join_from_host(host: Dictionary, guest_faction: StringName = &"") -> Dictionary:
	var validation: Dictionary = validate_packet(host)
	if not bool(validation.get("ok", false)):
		return validation
	var local_faction: StringName = FactionDB.normalize_faction_id(guest_faction)
	if FactionDB.faction(local_faction).is_empty():
		local_faction = FactionDB.normalize_faction_id(StringName(String(host.get("guest_faction", "dardanor"))))
	var host_faction: StringName = FactionDB.normalize_faction_id(StringName(String(host.get("host_faction", "mirgath"))))
	return MultiplayerState.configure_lan_join(
		String(host.get("address", MultiplayerState.DEFAULT_ADDRESS)),
		int(host.get("listen_port", MultiplayerState.DEFAULT_PORT)),
		local_faction,
		host_faction,
		String(host.get("map_path", "")),
		int(host.get("match_seed", 0))
	)


func _send_advertisement() -> void:
	if _sender == null or _advertise_packet.is_empty():
		return
	_sender.put_packet(encode_packet(_advertise_packet))


func _poll_discovery_packets() -> void:
	if _receiver == null:
		return
	while _receiver.get_available_packet_count() > 0:
		var packet: Dictionary = decode_packet(_receiver.get_packet())
		if packet.is_empty():
			continue
		record_discovered_host(packet, _receiver.get_packet_ip(), _receiver.get_packet_port())


func _config_digest(listen_port: int, host_faction: StringName, guest_faction: StringName,
		map_path: String, seed: int) -> String:
	var payload: Dictionary = {
		"listen_port": clampi(listen_port, MultiplayerState.MIN_PORT, MultiplayerState.MAX_PORT),
		"team_1_faction": String(FactionDB.normalize_faction_id(host_faction)),
		"team_2_faction": String(FactionDB.normalize_faction_id(guest_faction)),
		"selected_map_path": map_path,
		"match_seed": max(0, seed),
	}
	return "%08x" % (int(_stable_string(payload).hash()) & 0x7FFFFFFF)


func _host_key(host: Dictionary) -> String:
	return "%s:%d:%s" % [
		String(host.get("address", "")),
		int(host.get("listen_port", 0)),
		String(host.get("config_digest", "")),
	]


func _sort_hosts(hosts: Array) -> Array:
	var keyed: Dictionary = {}
	for i in range(hosts.size()):
		var host: Dictionary = hosts[i] as Dictionary
		var key: String = "%s#%04d" % [_host_key(host), i]
		keyed[key] = host
	var keys: Array = keyed.keys()
	keys.sort()
	var out: Array = []
	for key in keys:
		out.append(keyed[key])
	return out


func _stable_string(value: Variant) -> String:
	return StableSerializeScript.stable_string(value)
