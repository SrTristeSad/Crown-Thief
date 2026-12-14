class_name StableSerialize
extends RefCounted
## Canonical deterministic serialization for digests and checksums.
## One implementation, shared by CommandBus / MultiplayerState / MatchSave /
## LobbyDiscovery — four hand-copied variants drifted on StringName encoding
## before this was extracted. Dictionary keys sort; arrays keep caller order
## (callers are responsible for order-stable inputs, e.g. CommandBus sorts
## entity records by semantic ref via _sort_records).


static func stable_string(value: Variant) -> String:
	if value is Dictionary:
		var dict: Dictionary = value as Dictionary
		var keys: Array = dict.keys()
		keys.sort()
		var parts: Array[String] = []
		for key in keys:
			parts.append("%s:%s" % [String(key), stable_string(dict[key])])
		return "{%s}" % ",".join(parts)
	if value is Array:
		var arr: Array = value as Array
		var parts: Array[String] = []
		for item in arr:
			parts.append(stable_string(item))
		return "[%s]" % ",".join(parts)
	if value is StringName:
		return "&%s" % String(value)
	if value is String:
		return "\"%s\"" % String(value)
	if value is float:
		return "%.6f" % float(value)
	return str(value)


static func stable_checksum(value: Variant) -> int:
	return int(stable_string(value).hash()) & 0x7FFFFFFF
