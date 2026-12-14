extends Node
## AudioDirector (autoload)
##
## Central audio router for music motifs and battle/UI event cues. Until final
## recorded assets exist, it generates short deterministic tone previews from
## the documented faction music profiles so every route is live and testable.

signal music_changed(snapshot: Dictionary)
signal event_played(snapshot: Dictionary)

const FactionCatalogScript := preload("res://scripts/data/faction_catalog.gd")

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const PREVIEW_MIX_RATE := 22050
const EVENT_HISTORY_LIMIT := 32
const MUSIC_HISTORY_LIMIT := 16

const MUSIC_PROFILES := {
	&"dardanor": {
		"bpm": 80,
		"meter": "4/4",
		"lead": "lower brass",
		"texture": "slow civic march",
		"mood": "stoic continuation",
		"cue": "rising fourth phrase end",
		"tone_base": 196.0,
		"palette": [196.0, 261.6, 293.7, 392.0],
	},
	&"mirgath": {
		"bpm": 120,
		"meter": "4/4",
		"lead": "hand drum + low percussion",
		"texture": "chant without melody",
		"mood": "aggression",
		"cue": "bone-rattle downbeat",
		"tone_base": 146.8,
		"palette": [146.8, 146.8, 110.0, 174.6],
	},
	&"verdant": {
		"bpm": 70,
		"meter": "modal",
		"lead": "wooden flute",
		"texture": "sustained low strings",
		"mood": "patience",
		"cue": "modal flute rise",
		"tone_base": 220.0,
		"palette": [220.0, 261.6, 293.7, 349.2],
	},
	&"ashen": {
		"bpm": 50,
		"meter": "slow three-note",
		"lead": "tuned bell",
		"texture": "sustained strings",
		"mood": "grief",
		"cue": "repeated three-note bell phrase",
		"tone_base": 164.8,
		"palette": [164.8, 196.0, 185.0, 164.8],
	},
	&"sahanar": {
		"bpm": 140,
		"meter": "syncopated",
		"lead": "ud-like plucked strings",
		"texture": "frame-drum pulse",
		"mood": "movement",
		"cue": "bronze sun-disc accent",
		"tone_base": 246.9,
		"palette": [246.9, 329.6, 293.7, 370.0],
	},
	&"granmar": {
		"bpm": 60,
		"meter": "free horn calls",
		"lead": "low voice",
		"texture": "horns and wind",
		"mood": "endurance",
		"cue": "deep horn fifth",
		"tone_base": 130.8,
		"palette": [130.8, 196.0, 130.8, 174.6],
	},
	&"pirust": {
		"bpm": 100,
		"meter": "marching",
		"lead": "anvil rhythm",
		"texture": "hammer-strike brass",
		"mood": "industry",
		"cue": "gear-click pickup",
		"tone_base": 185.0,
		"palette": [185.0, 185.0, 246.9, 277.2],
	},
	&"houndar": {
		"bpm": 110,
		"meter": "mixed pack pulse",
		"lead": "drums + howling chorus",
		"texture": "animal-call layers",
		"mood": "pack",
		"cue": "low howl answer",
		"tone_base": 174.6,
		"palette": [174.6, 130.8, 174.6, 261.6],
	},
}

const EVENT_CUES := {
	&"ui_confirm": {"bus": "SFX", "family": "wood click", "tone": 660.0, "interval": 1.25, "duration": 0.08, "priority": 0.20},
	&"ui_error": {"bus": "SFX", "family": "dull block", "tone": 180.0, "interval": 0.75, "duration": 0.12, "priority": 0.50},
	&"build_started": {"bus": "SFX", "family": "hammer lift", "tone": 220.0, "interval": 1.15, "duration": 0.14, "priority": 0.35},
	&"build_complete": {"bus": "SFX", "family": "banner snap", "tone": 523.3, "interval": 1.50, "duration": 0.18, "priority": 0.75},
	&"producer_upgrade_complete": {"bus": "SFX", "family": "workshop unlock", "tone": 440.0, "interval": 1.33, "duration": 0.20, "priority": 0.85},
	&"research_complete": {"bus": "SFX", "family": "scribe seal", "tone": 587.3, "interval": 1.20, "duration": 0.16, "priority": 0.65},
	&"unit_trained": {"bus": "SFX", "family": "muster step", "tone": 330.0, "interval": 1.12, "duration": 0.11, "priority": 0.25},
	&"signature_unit_ready": {"bus": "SFX", "family": "signature flourish", "tone": 392.0, "interval": 1.50, "duration": 0.24, "priority": 1.00},
	&"hero_power": {"bus": "SFX", "family": "hero gesture", "tone": 740.0, "interval": 0.84, "duration": 0.18, "priority": 0.80},
	&"combat_hit": {"bus": "SFX", "family": "weapon strike", "tone": 260.0, "interval": 1.08, "duration": 0.06, "priority": 0.10},
	&"unit_death": {"bus": "SFX", "family": "body fall", "tone": 140.0, "interval": 0.70, "duration": 0.14, "priority": 0.35},
	&"building_destroyed": {"bus": "SFX", "family": "stone break", "tone": 110.0, "interval": 0.60, "duration": 0.24, "priority": 0.85},
	&"keep_destroyed": {"bus": "SFX", "family": "keep collapse", "tone": 82.4, "interval": 0.50, "duration": 0.38, "priority": 1.00},
	&"match_start": {"bus": "SFX", "family": "banner raise", "tone": 392.0, "interval": 1.50, "duration": 0.22, "priority": 0.80},
	&"match_victory": {"bus": "SFX", "family": "victory cadence", "tone": 523.3, "interval": 1.50, "duration": 0.35, "priority": 1.00},
	&"match_defeat": {"bus": "SFX", "family": "defeat toll", "tone": 174.6, "interval": 0.75, "duration": 0.35, "priority": 1.00},
	&"fog_enemy_base_revealed": {"bus": "SFX", "family": "scout reveal", "tone": 349.2, "interval": 1.20, "duration": 0.20, "priority": 0.90},
}

var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _last_music_profile: Dictionary = {}
var _last_event: Dictionary = {}
var _music_history: Array[Dictionary] = []
var _event_history: Array[Dictionary] = []
var _revealed_enemy_base_factions: Dictionary = {}


func _ready() -> void:
	_ensure_buses()
	_ensure_players()
	_connect_global_signals()
	if has_node("/root/SettingsState"):
		SettingsState.apply_audio()


func music_profile_for_faction(faction_id: StringName) -> Dictionary:
	var normalized: StringName = _normalize_faction_id(faction_id)
	var base: Dictionary = MUSIC_PROFILES.get(normalized, {})
	if base.is_empty():
		return {}
	var profile: Dictionary = base.duplicate(true)
	var catalog_data: Dictionary = FactionCatalogScript.faction(normalized)
	profile["faction"] = normalized
	profile["display_name"] = String(catalog_data.get("display_name", String(normalized)))
	profile["capital"] = String(catalog_data.get("capital", ""))
	profile["catalog_leitmotif"] = String(catalog_data.get("leitmotif", ""))
	profile["asset_status"] = "code_built_preview"
	profile["bus"] = BUS_MUSIC
	return profile


func music_profiles() -> Dictionary:
	var out: Dictionary = {}
	for fid: StringName in FactionCatalogScript.faction_ids():
		out[fid] = music_profile_for_faction(fid)
	return out


func event_cues() -> Dictionary:
	return EVENT_CUES.duplicate(true)


func last_music_profile() -> Dictionary:
	return _last_music_profile.duplicate(true)


func last_event() -> Dictionary:
	return _last_event.duplicate(true)


func music_history() -> Array[Dictionary]:
	return _music_history.duplicate(true)


func event_history() -> Array[Dictionary]:
	return _event_history.duplicate(true)


func play_main_theme(context: String = "menu") -> Dictionary:
	_ensure_players()
	var quotes: Array[Dictionary] = []
	var tones: Array[float] = []
	for fid: StringName in FactionCatalogScript.faction_ids():
		var profile: Dictionary = music_profile_for_faction(fid)
		quotes.append({
			"faction": fid,
			"cue": String(profile.get("cue", "")),
			"mood": String(profile.get("mood", "")),
		})
		tones.append(float(profile.get("tone_base", 220.0)))
	var snapshot: Dictionary = {
		"type": "main_theme",
		"faction": &"",
		"context": context,
		"bpm": 92,
		"meter": "4/4",
		"lead": "eight-faction theme",
		"texture": "code-built motif sequence",
		"mood": "campaign overview",
		"cue": "quotes one interval from each faction",
		"asset_status": "code_built_preview",
		"quotes": quotes,
		"bus": BUS_MUSIC,
		"trigger_time_msec": Time.get_ticks_msec(),
	}
	_record_music(snapshot)
	_play_tone_sequence(_music_player, tones, 2.8, 0.05)
	music_changed.emit(last_music_profile())
	return last_music_profile()


func play_faction_music(faction_id: StringName, context: String = "selection") -> Dictionary:
	_ensure_players()
	var profile: Dictionary = music_profile_for_faction(faction_id)
	if profile.is_empty():
		return {}
	profile["type"] = "faction_motif"
	profile["context"] = context
	profile["trigger_time_msec"] = Time.get_ticks_msec()
	_record_music(profile)
	var tones: Array = profile.get("palette", []) as Array
	var seconds_per_beat: float = 60.0 / maxf(1.0, float(profile.get("bpm", 90.0)))
	_play_tone_sequence(_music_player, tones, clampf(seconds_per_beat * 4.0, 0.75, 3.2), 0.055)
	music_changed.emit(last_music_profile())
	return last_music_profile()


func play_event(kind: StringName, faction_id: StringName = &"", intensity: float = 1.0) -> Dictionary:
	_ensure_players()
	var normalized: StringName = _normalize_faction_id(faction_id)
	var cue: Dictionary = EVENT_CUES.get(kind, {})
	if cue.is_empty():
		cue = EVENT_CUES.get(&"ui_confirm", {})
	var event: Dictionary = cue.duplicate(true)
	event["kind"] = kind
	event["faction"] = normalized
	event["intensity"] = clampf(intensity, 0.0, 4.0)
	event["trigger_time_msec"] = Time.get_ticks_msec()
	_record_event(event)
	_play_event_preview(event)
	event_played.emit(last_event())
	return last_event()


func on_fog_enemy_base_revealed(faction_id: StringName) -> Dictionary:
	var normalized: StringName = _normalize_faction_id(faction_id)
	if normalized == &"":
		return {}
	if bool(_revealed_enemy_base_factions.get(normalized, false)):
		return {
			"first_reveal": false,
			"music": last_music_profile(),
			"event": {},
		}
	_revealed_enemy_base_factions[normalized] = true
	var music_snapshot: Dictionary = play_faction_music(normalized, "encounter")
	var event_snapshot: Dictionary = play_event(&"fog_enemy_base_revealed", normalized, 1.0)
	return {
		"first_reveal": true,
		"music": music_snapshot,
		"event": event_snapshot,
	}


func on_signature_unit_trained(faction_id: StringName) -> Dictionary:
	var normalized: StringName = _normalize_faction_id(faction_id)
	var music_snapshot: Dictionary = play_faction_music(normalized, "signature_unit_complete")
	var event_snapshot: Dictionary = play_event(&"signature_unit_ready", normalized, 1.0)
	return {
		"music": music_snapshot,
		"event": event_snapshot,
	}


func on_unit_trained(unit_id: StringName, faction_id: StringName) -> Dictionary:
	var normalized: StringName = _normalize_faction_id(faction_id)
	if has_node("/root/FactionDB") and FactionDB.signature_unit_for_faction(normalized) == FactionDB.normalize_unit_id(unit_id):
		return on_signature_unit_trained(normalized)
	return {
		"event": play_event(&"unit_trained", normalized, 0.55),
	}


func on_building_complete(faction_id: StringName, building_id: StringName) -> Dictionary:
	var intensity: float = 0.95 if building_id == &"keep" else 0.65
	return play_event(&"build_complete", faction_id, intensity)


func on_producer_upgrade_complete(faction_id: StringName) -> Dictionary:
	return play_event(&"producer_upgrade_complete", faction_id, 0.85)


func on_research_complete(faction_id: StringName) -> Dictionary:
	return play_event(&"research_complete", faction_id, 0.70)


func on_unit_death(faction_id: StringName, unit_id: StringName) -> Dictionary:
	var intensity: float = 0.75 if _is_hero_unit(unit_id) else 0.35
	return play_event(&"unit_death", faction_id, intensity)


func on_building_destroyed(faction_id: StringName, building_id: StringName) -> Dictionary:
	var kind: StringName = &"keep_destroyed" if building_id == &"keep" else &"building_destroyed"
	return play_event(kind, faction_id, 1.0)


func on_hero_power_used(faction_id: StringName, _power_id: StringName) -> Dictionary:
	return play_event(&"hero_power", faction_id, 0.85)


func _on_match_started() -> void:
	_revealed_enemy_base_factions.clear()
	var faction_id: StringName = &""
	if has_node("/root/GameState"):
		faction_id = GameState.faction_for_human()
	play_event(&"match_start", faction_id, 0.90)


func _on_match_ended(winner_team: int) -> void:
	var kind: StringName = &"match_defeat"
	if has_node("/root/GameState"):
		if winner_team == GameState.human_team:
			kind = &"match_victory"
		play_event(kind, GameState.faction_for_team_id(winner_team), 1.0)
		return
	play_event(kind, &"", 1.0)


func _on_settings_changed(_snapshot: Dictionary) -> void:
	_ensure_buses()


func _ensure_buses() -> void:
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_SFX)


func _ensure_bus(bus_name: String) -> int:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx >= 0:
		return bus_idx
	var insert_at: int = AudioServer.get_bus_count()
	AudioServer.add_bus(insert_at)
	AudioServer.set_bus_name(insert_at, bus_name)
	AudioServer.set_bus_send(insert_at, BUS_MASTER)
	return insert_at


func _ensure_players() -> void:
	if _music_player == null or not is_instance_valid(_music_player):
		_music_player = get_node_or_null("MusicPlayer") as AudioStreamPlayer
		if _music_player == null:
			_music_player = AudioStreamPlayer.new()
			_music_player.name = "MusicPlayer"
			add_child(_music_player)
	_music_player.bus = BUS_MUSIC

	if _sfx_player == null or not is_instance_valid(_sfx_player):
		_sfx_player = get_node_or_null("SfxPlayer") as AudioStreamPlayer
		if _sfx_player == null:
			_sfx_player = AudioStreamPlayer.new()
			_sfx_player.name = "SfxPlayer"
			add_child(_sfx_player)
	_sfx_player.bus = BUS_SFX


func _connect_global_signals() -> void:
	if has_node("/root/GameState"):
		var started_cb: Callable = Callable(self, "_on_match_started")
		if not GameState.match_started.is_connected(started_cb):
			GameState.match_started.connect(started_cb)
		var ended_cb: Callable = Callable(self, "_on_match_ended")
		if not GameState.match_ended.is_connected(ended_cb):
			GameState.match_ended.connect(ended_cb)
	if has_node("/root/SettingsState"):
		var settings_cb: Callable = Callable(self, "_on_settings_changed")
		if not SettingsState.settings_changed.is_connected(settings_cb):
			SettingsState.settings_changed.connect(settings_cb)


func _record_music(snapshot: Dictionary) -> void:
	_last_music_profile = snapshot.duplicate(true)
	_music_history.append(_last_music_profile.duplicate(true))
	while _music_history.size() > MUSIC_HISTORY_LIMIT:
		_music_history.pop_front()


func _record_event(event: Dictionary) -> void:
	_last_event = event.duplicate(true)
	_event_history.append(_last_event.duplicate(true))
	while _event_history.size() > EVENT_HISTORY_LIMIT:
		_event_history.pop_front()


func _play_event_preview(event: Dictionary) -> void:
	var faction_id: StringName = event.get("faction", &"")
	var base_tone: float = float(event.get("tone", _tone_base_for_faction(faction_id)))
	var interval: float = float(event.get("interval", 1.0))
	var duration: float = float(event.get("duration", 0.10))
	var intensity: float = clampf(float(event.get("intensity", 1.0)), 0.0, 4.0)
	var tones: Array[float] = [base_tone, maxf(30.0, base_tone * interval)]
	_play_tone_sequence(_sfx_player, tones, duration, clampf(0.05 + intensity * 0.025, 0.03, 0.14))


func _play_tone_sequence(player: AudioStreamPlayer, tones: Array, total_duration: float, amplitude: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if tones.is_empty():
		return
	var duration: float = clampf(total_duration, 0.04, 4.0)
	var stream: AudioStreamGenerator = AudioStreamGenerator.new()
	stream.mix_rate = float(PREVIEW_MIX_RATE)
	stream.buffer_length = duration + 0.08
	player.stream = stream
	player.volume_db = linear_to_db(clampf(amplitude * 8.0, 0.001, 1.0))
	if not player.is_inside_tree():
		return
	player.play()
	var playback: AudioStreamGeneratorPlayback = player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var frames: int = maxi(1, int(float(PREVIEW_MIX_RATE) * duration))
	var frames_per_tone: int = maxi(1, int(ceil(float(frames) / float(tones.size()))))
	for i in range(frames):
		var tone_index: int = clampi(int(floor(float(i) / float(frames_per_tone))), 0, tones.size() - 1)
		var freq: float = maxf(30.0, float(tones[tone_index]))
		var t: float = float(i) / float(PREVIEW_MIX_RATE)
		var env: float = _envelope(float(i) / float(maxi(1, frames - 1)))
		var sample: float = sin(TAU * freq * t) * amplitude * env
		playback.push_frame(Vector2(sample, sample))


func _envelope(ratio: float) -> float:
	if ratio < 0.10:
		return ratio / 0.10
	if ratio > 0.86:
		return maxf(0.0, (1.0 - ratio) / 0.14)
	return 1.0


func _tone_base_for_faction(faction_id: StringName) -> float:
	var profile: Dictionary = music_profile_for_faction(faction_id)
	if profile.is_empty():
		return 220.0
	return float(profile.get("tone_base", 220.0))


func _is_hero_unit(unit_id: StringName) -> bool:
	if not has_node("/root/FactionDB"):
		return false
	var data: Dictionary = FactionDB.unit(unit_id)
	return not data.is_empty() and data.get("archetype", &"") == FactionDB.ARCH_HERO


func _normalize_faction_id(faction_id: StringName) -> StringName:
	if faction_id == &"":
		return &""
	return FactionCatalogScript.normalize_faction_id(faction_id)
