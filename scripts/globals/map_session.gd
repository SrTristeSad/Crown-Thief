extends Node
## MapSession (autoload)
##
## Holds the player's chosen map between scene changes:
##   - selected_map_path  : absolute res:// or user:// path to a built-in map
##   - selected_user_map_id : id of a user map (resolved through MapRegistry)
##   - playtest_map       : in-memory map dict from the editor's Playtest button
##   - return_to_editor_after_playtest : if true, the match offers
##                                        "Back to Editor" instead of "Quit
##                                        to Menu" on the pause panel.

var selected_map_path: String = ""
var selected_user_map_id: String = ""
var playtest_map: Dictionary = {}
var return_to_editor_after_playtest: bool = false
var pending_match_snapshot: Dictionary = {}

# Canonical factions selected before a match. The old `*_gameplay` names are
# retained as compatibility mirrors, but now store the same canonical ids as
# the design fields instead of the old kingdom/horde prototype split.
var selected_faction_design: StringName = &""
var selected_faction_gameplay: StringName = &""
var selected_ai_faction_design: StringName = &""
var selected_ai_faction_gameplay: StringName = &""
var selected_ai_difficulty: StringName = &"normal"

# Snapshot the most recent match outcome so the Results screen has data
# after the scene change. Populated by the HUD when match_ended fires.
var last_match_winner_team: int = 0
var last_match_human_team: int = 0
var last_match_time: float = 0.0
var last_match_stats: Dictionary = {}


func clear() -> void:
	selected_map_path = ""
	selected_user_map_id = ""
	playtest_map = {}
	return_to_editor_after_playtest = false
	selected_faction_design = &""
	selected_faction_gameplay = &""
	selected_ai_faction_design = &""
	selected_ai_faction_gameplay = &""
	selected_ai_difficulty = &"normal"
	pending_match_snapshot = {}
	last_match_stats = {}


func has_selected_map() -> bool:
	return selected_map_path != "" or selected_user_map_id != "" or not playtest_map.is_empty() or has_pending_match_snapshot()


func select_builtin(path: String) -> void:
	selected_map_path = path
	selected_user_map_id = ""
	playtest_map = {}
	return_to_editor_after_playtest = false
	pending_match_snapshot = {}


func select_factions(human_faction: StringName, ai_faction: StringName = &"") -> void:
	set_human_faction(human_faction)
	if ai_faction != &"":
		set_ai_faction(ai_faction)


func set_human_faction(faction_id: StringName) -> void:
	var normalized: StringName = FactionDB.normalize_faction_id(faction_id)
	selected_faction_design = normalized
	selected_faction_gameplay = normalized


func set_ai_faction(faction_id: StringName) -> void:
	var normalized: StringName = FactionDB.normalize_faction_id(faction_id)
	selected_ai_faction_design = normalized
	selected_ai_faction_gameplay = normalized


func select_ai_difficulty(difficulty_id: StringName) -> void:
	selected_ai_difficulty = normalize_ai_difficulty(difficulty_id)


static func normalize_ai_difficulty(value: Variant) -> StringName:
	var id: StringName = StringName(String(value).strip_edges().to_lower())
	if id == &"easy" or id == &"normal" or id == &"hard":
		return id
	return &"normal"


func select_user_map(id: String) -> void:
	selected_user_map_id = id
	selected_map_path = ""
	playtest_map = {}
	return_to_editor_after_playtest = false
	pending_match_snapshot = {}


func set_playtest_map(map: Dictionary) -> void:
	playtest_map = map.duplicate(true)
	selected_map_path = ""
	selected_user_map_id = ""
	return_to_editor_after_playtest = true
	pending_match_snapshot = {}


func consume_playtest() -> Dictionary:
	# After the match starts, drop the playtest copy so a follow-up Quit
	# doesn't reload the editor map by accident. The flag stays set so the
	# pause panel knows whether to offer "Back to Editor".
	var out: Dictionary = playtest_map
	playtest_map = {}
	return out


func set_pending_match_snapshot(snapshot: Dictionary) -> void:
	pending_match_snapshot = snapshot.duplicate(true)
	playtest_map = {}
	selected_map_path = String(snapshot.get("selected_map_path", selected_map_path))
	selected_user_map_id = String(snapshot.get("selected_user_map_id", selected_user_map_id))
	return_to_editor_after_playtest = false


func has_pending_match_snapshot() -> bool:
	return not pending_match_snapshot.is_empty()


func consume_pending_match_snapshot() -> Dictionary:
	var out: Dictionary = pending_match_snapshot
	pending_match_snapshot = {}
	return out
