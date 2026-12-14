extends Node
## Scene-bound (extends Node, launched via .tscn) so autoloads — AudioDirector
## and GameState — resolve at parse time. Standalone --script can't load them.

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

const EXPECTED_MUSIC_PROFILES := {
	&"dardanor": {"bpm": 80, "lead": "lower brass", "texture": "slow civic march", "mood": "stoic continuation"},
	&"mirgath": {"bpm": 120, "lead": "hand drum + low percussion", "texture": "chant without melody", "mood": "aggression"},
	&"verdant": {"bpm": 70, "lead": "wooden flute", "texture": "sustained low strings", "mood": "patience"},
	&"ashen": {"bpm": 50, "lead": "tuned bell", "texture": "sustained strings", "mood": "grief"},
	&"sahanar": {"bpm": 140, "lead": "ud-like plucked strings", "texture": "frame-drum pulse", "mood": "movement"},
	&"granmar": {"bpm": 60, "lead": "low voice", "texture": "horns and wind", "mood": "endurance"},
	&"pirust": {"bpm": 100, "lead": "anvil rhythm", "texture": "hammer-strike brass", "mood": "industry"},
	&"houndar": {"bpm": 110, "lead": "drums + howling chorus", "texture": "animal-call layers", "mood": "pack"},
}

var _failures: PackedStringArray = []


func _ready() -> void:
	await get_tree().process_frame
	await _run()


func _run() -> void:
	_expect_project_autoload()
	await _expect_audio_director_profiles_and_players()
	_expect_match_end_sting_hook()
	await _expect_runtime_routes()
	_finish()


func _expect_project_autoload() -> void:
	var autoload_path: Variant = ProjectSettings.get_setting("autoload/AudioDirector", "")
	_expect(String(autoload_path) == "*res://scripts/globals/audio_director.gd", "AudioDirector is registered as a project autoload")


func _expect_audio_director_profiles_and_players() -> void:
	var DirectorScript: GDScript = load("res://scripts/globals/audio_director.gd")
	_expect(DirectorScript != null, "AudioDirector script loads")
	if DirectorScript == null:
		return

	var director: Node = get_tree().root.get_node_or_null("/root/AudioDirector")
	var owns_director: bool = false
	if director == null:
		director = DirectorScript.new()
		director.name = "AudioDirectorProbe"
		get_tree().root.add_child(director)
		owns_director = true
		await get_tree().process_frame

	_expect(director.has_method("music_profile_for_faction"), "AudioDirector exposes music_profile_for_faction")
	_expect(director.has_method("music_profiles"), "AudioDirector exposes music_profiles")
	_expect(director.has_method("event_cues"), "AudioDirector exposes event_cues")
	_expect(director.has_method("play_faction_music"), "AudioDirector exposes play_faction_music")
	_expect(director.has_method("play_main_theme"), "AudioDirector exposes play_main_theme")
	_expect(director.has_method("play_event"), "AudioDirector exposes play_event")
	_expect(director.has_method("on_fog_enemy_base_revealed"), "AudioDirector exposes fog encounter route")
	_expect(director.has_method("on_signature_unit_trained"), "AudioDirector exposes signature completion route")
	_expect(director.has_method("last_music_profile"), "AudioDirector exposes last_music_profile")
	_expect(director.has_method("last_event"), "AudioDirector exposes last_event")

	var profiles: Dictionary = director.call("music_profiles")
	_expect(profiles.size() == FactionCatalogScript.faction_ids().size(), "AudioDirector has one music profile per canonical faction")
	for fid: StringName in FactionCatalogScript.faction_ids():
		var profile: Dictionary = director.call("music_profile_for_faction", fid)
		var catalog_data: Dictionary = FactionCatalogScript.faction(fid)
		var expected_profile: Dictionary = EXPECTED_MUSIC_PROFILES.get(fid, {})
		_expect(not profile.is_empty(), "Audio profile exists for %s" % fid)
		_expect(not expected_profile.is_empty(), "Documented audio expectation exists for %s" % fid)
		_expect(int(profile.get("bpm", 0)) == int(expected_profile.get("bpm", 0)), "Audio profile BPM mirrors docs for %s" % fid)
		_expect(String(profile.get("meter", "")) != "", "Audio profile meter is set for %s" % fid)
		_expect(String(profile.get("lead", "")) == String(expected_profile.get("lead", "")), "Audio profile lead mirrors docs for %s" % fid)
		_expect(String(profile.get("texture", "")) == String(expected_profile.get("texture", "")), "Audio profile texture mirrors docs for %s" % fid)
		_expect(String(profile.get("mood", "")) == String(expected_profile.get("mood", "")), "Audio profile mood mirrors docs for %s" % fid)
		_expect(String(profile.get("cue", "")) != "", "Audio profile cue is set for %s" % fid)
		_expect(String(profile.get("asset_status", "")) == "code_built_preview", "Audio profile marks generated preview status for %s" % fid)
		_expect(String(profile.get("display_name", "")) == String(catalog_data.get("display_name", "")), "Audio profile display name follows faction catalog for %s" % fid)
		_expect(String(profile.get("capital", "")) == String(catalog_data.get("capital", "")), "Audio profile capital follows renamed catalog for %s" % fid)

	var cues: Dictionary = director.call("event_cues")
	for event_id: StringName in [
		&"ui_confirm",
		&"build_complete",
		&"unit_trained",
		&"signature_unit_ready",
		&"hero_power",
		&"unit_death",
		&"building_destroyed",
		&"match_start",
		&"match_victory",
		&"match_defeat",
		&"fog_enemy_base_revealed",
	]:
		var cue: Dictionary = cues.get(event_id, {})
		_expect(not cue.is_empty(), "Audio event cue exists: %s" % event_id)
		_expect(String(cue.get("bus", "")) == "SFX", "Audio event cue routes to SFX bus: %s" % event_id)
		_expect(float(cue.get("duration", 0.0)) > 0.0, "Audio event cue has duration: %s" % event_id)

	var music_player: AudioStreamPlayer = director.get_node_or_null("MusicPlayer") as AudioStreamPlayer
	var sfx_player: AudioStreamPlayer = director.get_node_or_null("SfxPlayer") as AudioStreamPlayer
	_expect(music_player != null, "AudioDirector owns a MusicPlayer")
	_expect(sfx_player != null, "AudioDirector owns a SfxPlayer")
	_expect(music_player != null and music_player.bus == "Music", "MusicPlayer routes to Music bus")
	_expect(sfx_player != null and sfx_player.bus == "SFX", "SfxPlayer routes to SFX bus")

	if owns_director:
		get_tree().root.remove_child(director)
		director.queue_free()


func _expect_match_end_sting_hook() -> void:
	var source := _read_source("res://scripts/globals/audio_director.gd")
	_expect(not source.is_empty(), "AudioDirector source opens for match-end sting probe")
	for token: String in [
		"&\"match_victory\":",
		"&\"match_defeat\":",
		"var ended_cb: Callable = Callable(self, \"_on_match_ended\")",
		"GameState.match_ended.connect(ended_cb)",
		"func _on_match_ended(winner_team: int) -> void:",
		"var kind: StringName = &\"match_defeat\"",
		"if winner_team == GameState.human_team:",
		"kind = &\"match_victory\"",
		"play_event(kind, GameState.faction_for_team_id(winner_team), 1.0)",
	]:
		_expect(source.contains(token), "AudioDirector match-end sting route keeps `%s`" % token)


func _expect_runtime_routes() -> void:
	var DirectorScript: GDScript = load("res://scripts/globals/audio_director.gd")
	if DirectorScript == null:
		_expect(false, "AudioDirector script loads for runtime routes")
		return
	var director: Node = DirectorScript.new()
	director.name = "AudioDirectorProbe"
	get_tree().root.add_child(director)
	await get_tree().process_frame

	var theme_snapshot: Dictionary = director.call("play_main_theme", "main_menu")
	_expect(String(theme_snapshot.get("type", "")) == "main_theme", "main theme route records theme type")
	var theme_quotes: Array = theme_snapshot.get("quotes", []) as Array
	_expect(theme_quotes.size() == FactionCatalogScript.faction_ids().size(), "main theme quotes all eight faction motifs")
	_expect(String(theme_snapshot.get("bus", "")) == "Music", "main theme routes to Music bus")

	var selection_snapshot: Dictionary = director.call("play_faction_music", &"dardanor", "selection")
	_expect(StringName(selection_snapshot.get("faction", &"")) == &"dardanor", "selection music normalizes faction id")
	_expect(String(selection_snapshot.get("context", "")) == "selection", "selection music records selection context")
	var last_music: Dictionary = director.call("last_music_profile")
	_expect(StringName(last_music.get("faction", &"")) == &"dardanor", "last music profile stores selected faction")

	var signature_event: Dictionary = director.call("play_event", &"signature_unit_ready", &"pirust", 1.0)
	_expect(StringName(signature_event.get("kind", &"")) == &"signature_unit_ready", "signature ready event records kind")
	_expect(StringName(signature_event.get("faction", &"")) == &"pirust", "signature ready event records faction")
	var last_event: Dictionary = director.call("last_event")
	_expect(StringName(last_event.get("kind", &"")) == &"signature_unit_ready", "last event stores signature ready cue")

	director.call("on_fog_enemy_base_revealed", &"mirgath")
	last_music = director.call("last_music_profile")
	last_event = director.call("last_event")
	_expect(StringName(last_music.get("faction", &"")) == &"mirgath", "fog reveal routes to encountered faction music")
	_expect(String(last_music.get("context", "")) == "encounter", "fog reveal records encounter context")
	_expect(StringName(last_event.get("kind", &"")) == &"fog_enemy_base_revealed", "fog reveal records reveal event")

	director.call("on_signature_unit_trained", &"houndar")
	last_music = director.call("last_music_profile")
	last_event = director.call("last_event")
	_expect(StringName(last_music.get("faction", &"")) == &"houndar", "signature completion routes faction leitmotif")
	_expect(String(last_music.get("context", "")) == "signature_unit_complete", "signature completion records music context")
	_expect(StringName(last_event.get("kind", &"")) == &"signature_unit_ready", "signature completion records ready event")

	GameState.reset_match()
	GameState.human_team = GameState.TEAM_KINGDOM
	GameState.ai_team = GameState.TEAM_HORDE
	GameState.register_player(GameState.TEAM_KINGDOM, GameState.HUMAN, &"dardanor", 500)
	GameState.register_player(GameState.TEAM_HORDE, GameState.AI, &"mirgath", 500)

	GameState.start_match()
	GameState.end_match(GameState.TEAM_KINGDOM)
	last_event = director.call("last_event")
	_expect(StringName(last_event.get("kind", &"")) == &"match_victory", "human win routes victory sting")
	_expect(StringName(last_event.get("faction", &"")) == &"dardanor", "victory sting uses winning faction")

	GameState.start_match()
	GameState.end_match(GameState.TEAM_HORDE)
	last_event = director.call("last_event")
	_expect(StringName(last_event.get("kind", &"")) == &"match_defeat", "human loss routes defeat sting")
	_expect(StringName(last_event.get("faction", &"")) == &"mirgath", "defeat sting uses winning foe faction")

	GameState.reset_match()
	get_tree().root.remove_child(director)
	director.queue_free()


func _finish() -> void:
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		get_tree().quit(1)
		return
	print("[PASS] audio director probe")
	get_tree().quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _read_source(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var source: String = file.get_as_text()
	file.close()
	return source
