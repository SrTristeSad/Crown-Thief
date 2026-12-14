extends SceneTree

var _failures: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect_project_autoload()
	_expect_settings_state()
	await _expect_settings_screen()
	await _expect_hud_pause_settings()
	await _expect_camera_settings()
	_finish()


func _expect_project_autoload() -> void:
	var autoload_path: Variant = ProjectSettings.get_setting("autoload/SettingsState", "")
	_expect(String(autoload_path) == "*res://scripts/globals/settings_state.gd", "SettingsState is registered as a project autoload")


func _expect_settings_state() -> void:
	var SettingsScript: GDScript = load("res://scripts/globals/settings_state.gd")
	_expect(SettingsScript != null, "SettingsState script loads")
	if SettingsScript == null:
		return
	var settings: Node = SettingsScript.new()
	_expect(settings.has_method("to_dict"), "SettingsState exposes to_dict")
	_expect(settings.has_method("apply_dict"), "SettingsState exposes apply_dict")
	_expect(settings.has_method("save_to_path"), "SettingsState exposes save_to_path")
	_expect(settings.has_method("load_from_path"), "SettingsState exposes load_from_path")
	_expect(settings.has_method("reset_defaults"), "SettingsState exposes reset_defaults")

	settings.call("reset_defaults", false)
	settings.call("apply_dict", {
		"master_volume": 2.5,
		"music_volume": -0.5,
		"sfx_volume": 0.25,
		"fullscreen": true,
		"edge_scroll": false,
		"camera_speed": 9.0,
	}, false)
	_expect(is_equal_approx(float(settings.get("master_volume")), 1.0), "master volume clamps to 1.0")
	_expect(is_equal_approx(float(settings.get("music_volume")), 0.0), "music volume clamps to 0.0")
	_expect(is_equal_approx(float(settings.get("sfx_volume")), 0.25), "sfx volume stores fractional values")
	_expect(bool(settings.get("fullscreen")), "fullscreen stores true")
	_expect(not bool(settings.get("edge_scroll")), "edge scroll stores false")
	_expect(is_equal_approx(float(settings.get("camera_speed")), 2.0), "camera speed clamps to max")

	var save_path := "user://settings_probe.cfg"
	var save_error: int = int(settings.call("save_to_path", save_path))
	_expect(save_error == OK, "SettingsState saves to a ConfigFile path")
	settings.call("reset_defaults", false)
	var load_error: int = int(settings.call("load_from_path", save_path, false))
	_expect(load_error == OK, "SettingsState loads from a ConfigFile path")
	_expect(is_equal_approx(float(settings.get("master_volume")), 1.0), "master volume round-trips from ConfigFile")
	_expect(not bool(settings.get("edge_scroll")), "edge scroll round-trips from ConfigFile")
	_expect(is_equal_approx(float(settings.get("camera_speed")), 2.0), "camera speed round-trips from ConfigFile")


func _expect_settings_screen() -> void:
	var ScreenScript: GDScript = load("res://scripts/scenes/settings_screen.gd")
	_expect(ScreenScript != null, "Settings screen script loads")
	if ScreenScript == null:
		return
	var screen: Control = ScreenScript.new()
	root.add_child(screen)
	await process_frame

	_expect(_find_node(screen, "SettingsContent") != null, "Settings screen has a named content root")
	_expect(_find_node(screen, "FullscreenToggle") is CheckButton, "Settings screen exposes a real fullscreen toggle")
	_expect(_find_node(screen, "EdgeScrollToggle") is CheckButton, "Settings screen exposes a real edge-scroll toggle")
	_expect(_find_node(screen, "MasterVolumeSlider") is HSlider, "Settings screen exposes a real master-volume slider")
	_expect(_find_node(screen, "MusicVolumeSlider") is HSlider, "Settings screen exposes a real music-volume slider")
	_expect(_find_node(screen, "SfxVolumeSlider") is HSlider, "Settings screen exposes a real sfx-volume slider")
	_expect(_find_node(screen, "CameraSpeedSlider") is HSlider, "Settings screen exposes a real camera-speed slider")
	var apply_btn := _find_node(screen, "ApplySettingsButton") as Button
	var defaults_btn := _find_node(screen, "RestoreDefaultsButton") as Button
	_expect(apply_btn != null and not apply_btn.disabled, "Apply settings button is available")
	_expect(defaults_btn != null and not defaults_btn.disabled, "Restore defaults button is available")

	root.remove_child(screen)
	screen.queue_free()


func _expect_hud_pause_settings() -> void:
	var HUDScript: GDScript = load("res://scripts/ui/hud.gd")
	_expect(HUDScript != null, "HUD script loads")
	if HUDScript == null:
		return
	var hud: CanvasLayer = HUDScript.new()
	root.add_child(hud)
	await process_frame

	var settings_btn := _find_node(hud, "PauseSettingsButton") as Button
	var settings_panel := _find_node(hud, "HudSettingsPanel") as Panel
	_expect(settings_btn != null, "Pause menu has a named Settings button")
	_expect(settings_btn != null and not settings_btn.disabled, "Pause Settings button is enabled")
	_expect(settings_panel != null, "HUD has an in-match settings panel")
	if settings_btn != null and settings_panel != null:
		settings_btn.emit_signal("pressed")
		await process_frame
		_expect(settings_panel.visible, "Pause Settings button opens the in-match settings panel")

	paused = false
	root.remove_child(hud)
	hud.queue_free()


func _expect_camera_settings() -> void:
	var settings: Node = root.get_node_or_null("/root/SettingsState")
	_expect(settings != null, "SettingsState autoload is live for camera integration")
	if settings != null:
		settings.call("apply_dict", {"edge_scroll": false, "camera_speed": 1.75}, false)

	var CameraScript: GDScript = load("res://scripts/camera/rts_camera.gd")
	_expect(CameraScript != null, "RTS camera script loads")
	if CameraScript == null:
		return
	var cam: Node3D = CameraScript.new()
	root.add_child(cam)
	await process_frame

	_expect(cam.has_method("edge_scroll_enabled"), "RTS camera exposes edge_scroll_enabled")
	_expect(cam.has_method("effective_pan_speed"), "RTS camera exposes effective_pan_speed")
	if settings != null and cam.has_method("edge_scroll_enabled") and cam.has_method("effective_pan_speed"):
		_expect(not bool(cam.call("edge_scroll_enabled")), "RTS camera reads edge-scroll from SettingsState")
		_expect(is_equal_approx(float(cam.call("effective_pan_speed")), 42.0), "RTS camera scales pan speed from SettingsState")

	root.remove_child(cam)
	cam.queue_free()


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
		quit(1)
		return
	print("[PASS] settings menu probe")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
