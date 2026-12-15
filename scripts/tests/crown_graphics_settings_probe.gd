extends Node3D
const Graphics = preload("res://scripts/ui/crown_graphics_policy.gd")
const Controls = preload("res://scripts/ui/crown_graphics_controls.gd")
const Screen = preload("res://scripts/scenes/settings_screen.gd")
const HudSettings = preload("res://scripts/ui/hud_settings_overlay.gd")
const World = preload("res://scripts/maps/map_world_builder.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _ready() -> void:
	var original: Dictionary = SettingsState.to_dict()
	SettingsState.reset_defaults(false)
	_expect(Graphics.matching_preset(SettingsState.to_dict()) == 0, "old-quality defaults use Native")
	var perf: Dictionary = Graphics.preset(1)
	var balanced: Dictionary = Graphics.preset(2)
	var quality: Dictionary = Graphics.preset(3)
	_expect(perf["render_scale_percent"] == 60 and perf["shadow_quality"] == 1, "performance preset")
	_expect(balanced["render_scale_percent"] == 80 and balanced["antialiasing"] == 1, "balanced preset")
	_expect(quality["render_scale_percent"] == 100 and quality["antialiasing"] == 3, "quality preset")
	_expect(Graphics.preset(Graphics.CUSTOM).is_empty(), "custom is derived not a preset")
	_expect(Graphics.normalized({"render_scale_percent": -500, "shadow_quality": 900, "antialiasing": -1}) == {"render_scale_percent": 50, "shadow_quality": 3, "antialiasing": 0}, "invalid numeric settings clamped")
	_expect(Graphics.normalized({"render_scale_percent": INF, "shadow_quality": "bad", "antialiasing": null}) == Graphics.preset(0), "malformed settings recover native defaults")

	# Direct renderer property checks, without resizing the UI or window.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(800, 600)
	add_child(viewport)
	var canvas_size: Vector2i = viewport.size
	Graphics.apply_viewport(viewport, perf)
	_expect(is_equal_approx(viewport.scaling_3d_scale, 0.6) and viewport.size == canvas_size, "only 3D render scale changes")
	_expect(viewport.msaa_3d == Viewport.MSAA_DISABLED and viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "performance AA off")
	Graphics.apply_viewport(viewport, balanced)
	_expect(is_equal_approx(viewport.scaling_3d_scale, 0.8) and viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA, "balanced FXAA")
	Graphics.apply_viewport(viewport, quality)
	_expect(viewport.msaa_3d == Viewport.MSAA_4X and viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "AA choices mutually exclusive")
	Graphics.apply_viewport(viewport, {"antialiasing": 2})
	_expect(viewport.msaa_3d == Viewport.MSAA_2X, "2x AA available")
	Graphics.apply_viewport(viewport, Graphics.preset(0))
	_expect(is_equal_approx(viewport.scaling_3d_scale, 1.0) and viewport.size == canvas_size, "native restoration")

	# Existing maps receive and update the local policy without changing light color.
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.8, 0.7, 0.6)
	sun.light_energy = 1.15
	add_child(sun)
	SettingsState.register_world_sun(sun)
	SettingsState.apply_dict(perf, true)
	_expect(sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and is_equal_approx(sun.directional_shadow_max_distance, 48.0), "registered sunlight updated")
	SettingsState.apply_dict(balanced, true)
	_expect(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and is_equal_approx(sun.directional_shadow_max_distance, 80.0), "medium shadow cascades")
	SettingsState.apply_dict({"shadow_quality": 0}, true)
	_expect(not sun.shadow_enabled, "shadows can be disabled")
	SettingsState.apply_dict(quality, true)
	_expect(sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.light_color == Color(0.8, 0.7, 0.6) and is_equal_approx(sun.light_energy, 1.15), "high restores shadows without changing authored lighting")
	var map_root := Node3D.new()
	add_child(map_root)
	SettingsState.apply_dict(perf, true)
	var ctx: Dictionary = World._build_environment(map_root, {"size": [40, 40], "id": "custom", "ground": {}})
	_expect(bool(ctx.get("ok", false)), "map environment builds")
	var map_sun: DirectionalLight3D = null
	for child: Node in map_root.get_children():
		if child is DirectionalLight3D:
			map_sun = child
			break
	_expect(map_sun != null and map_sun.is_in_group(Graphics.SUN_GROUP) and map_sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "new map sun inherits graphics preferences")
	map_root.free()

	# Local settings round-trip, including old config migration.
	SettingsState.apply_dict({"render_scale_percent": 70, "shadow_quality": 0, "antialiasing": 2, "adaptive_visuals": false}, false)
	_expect(Graphics.matching_preset(SettingsState.to_dict()) == Graphics.CUSTOM, "independent options make a custom profile")
	var path: String = "user://crown_graphics_probe.cfg"
	_expect(SettingsState.save_to_path(path) == OK, "graphics persisted")
	SettingsState.reset_defaults(false)
	_expect(SettingsState.load_from_path(path, false) == OK and SettingsState.render_scale_percent == 70 and SettingsState.shadow_quality == 0 and SettingsState.antialiasing == 2 and not SettingsState.adaptive_visuals, "graphics round-trip")
	var old := ConfigFile.new()
	old.set_value("settings", "master_volume", 0.42)
	_expect(old.save(path) == OK, "legacy config created")
	_expect(SettingsState.load_from_path(path, false) == OK and Graphics.matching_preset(SettingsState.to_dict()) == 0 and is_equal_approx(SettingsState.master_volume, 0.42), "legacy config gets safe native defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var canvas := CanvasLayer.new()
	add_child(canvas)
	var draft: Dictionary = SettingsState.to_dict()
	var panel := Controls.new()
	panel.configure(draft)
	canvas.add_child(panel)
	panel._preset.item_selected.emit(1)
	_expect(Graphics.matching_preset(draft) == 1 and SettingsState.render_scale_percent == 100, "preset edits draft only")
	_expect(panel._scale.selected == 1 and panel._shadow.selected == 1 and panel._aa.selected == 0, "preset updates dependent controls")
	panel._scale.item_selected.emit(2)
	_expect(draft["render_scale_percent"] == 70 and panel._preset.selected == Graphics.CUSTOM, "manual choice updates custom status")
	panel._shadow.item_selected.emit(0)
	_expect(draft["shadow_quality"] == 0, "independent shadow option")
	var screen := Screen.new()
	canvas.add_child(screen)
	var main_options := screen.find_child("GraphicsPreset", true, false) as OptionButton
	_expect(main_options != null and screen.find_child("RenderScale", true, false) is OptionButton and screen.find_child("OtherSettingsScroll", true, false) is ScrollContainer, "main menu offers scrollable graphics controls")
	if main_options != null:
		main_options.item_selected.emit(2)
		_expect(screen._draft["render_scale_percent"] == 80 and SettingsState.render_scale_percent == 100, "main menu uses shared draft")
	var in_game := HudSettings.new()
	canvas.add_child(in_game)
	in_game.open()
	var game_options := in_game.find_child("HudGraphicsPreset", true, false) as OptionButton
	_expect(game_options != null and in_game.find_child("HudShadowQuality", true, false) is OptionButton and in_game.find_child("HudSettingsScroll", true, false) is ScrollContainer, "in-match menu offers same controls")
	if game_options != null:
		game_options.item_selected.emit(3)
		_expect(in_game._draft["antialiasing"] == 3 and SettingsState.antialiasing == 0, "in-match draft does not apply early")
	SettingsState.apply_dict(original, true)
	for failure: String in failures:
		push_error(failure)
	print("[Crown Graphics Settings] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)
