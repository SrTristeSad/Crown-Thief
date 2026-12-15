extends Node3D
const Plan = preload("res://scripts/benchmark/crown_benchmark_plan.gd")
const Arena = preload("res://scripts/benchmark/crown_benchmark_arena.gd")
const Metrics = preload("res://scripts/benchmark/crown_benchmark_metrics.gd")
const Screen = preload("res://scripts/benchmark/crown_benchmark.gd")
const Menu = preload("res://scripts/scenes/main_menu.gd")
const ReportExport = preload("res://scripts/benchmark/crown_benchmark_export.gd")
const Diagnosis = preload("res://scripts/benchmark/crown_benchmark_diagnosis.gd")
const UnitTiming = preload("res://scripts/benchmark/crown_unit_timing.gd")
var failures: Array[String] = []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _ready() -> void:
	await _test_scene_preload()
	_test_report_export()
	_test_diagnosis()
	_test_unit_timing_counters()
	_test_temporary_graphics()
	await _test_graphics_suite()
	_test_starting_art_plan()
	# Verify all workload sizes without allocating 400 models in CI.
	for count: int in Plan.COUNTS:
		for mode: StringName in Plan.MODES:
			var entries: Array[Dictionary] = Plan.entries(count, mode)
			_expect(entries.size() == count, "exact total initial units")
			var unique: Dictionary = {}
			var enemy_count: int = 0
			for entry: Dictionary in entries:
				var start: Vector3 = entry["start"]
				_expect(absf(start.x) < Plan.HALF_X and absf(start.z) < Plan.HALF_Z, "spawn in arena")
				_expect(not unique.has(start), "no duplicate start positions")
				unique[start] = true
				_expect(not FactionDB.unit(entry["id"]).is_empty(), "real unit archetype")
				if int(entry["team"]) == 2:
					enemy_count += 1
			@warning_ignore("integer_division")
			_expect(enemy_count == (0 if mode == &"march" else count / 2), "mode has correct team distribution")
	_expect(Plan.entries(500, &"march").is_empty() and Plan.entries(50, &"invalid").is_empty(), "invalid workloads rejected")
	_expect(Plan.MODES.has(&"sustained") and Plan.REINFORCEMENT_BATCH == 8, "bounded sustained mode is available")

	var recorder = Metrics.new()
	recorder.begin(1000000, {"queries": 10, "direct": 5, "cache_hits": 2, "astar_searches": 3, "epoch": 8})
	recorder.record(1010000)
	recorder.record(1030000)
	recorder.record(1100000)
	recorder.record_engine({"draw_calls": 50, "memory_mib": 100})
	recorder.record_engine({"draw_calls": 70, "memory_mib": 120, "video_mib": -1})
	var result: Dictionary = recorder.finish({"queries": 30, "direct": 15, "cache_hits": 8, "astar_searches": 7, "epoch": 8})
	_expect(is_equal_approx(result.fps, 30.0) and result.frames == 3, "measured throughput uses monotonic intervals")
	_expect(is_equal_approx(result.p95_ms, 70.0) and is_equal_approx(result.p99_ms, 70.0), "nearest-rank frame percentile")
	_expect(result.engine_average.draw_calls == 60.0 and result.engine_peak.memory_mib == 120.0, "sample mean and peak")
	_expect(result.engine_average.video_mib < 0.0 and result.navigation.astar_searches == 4, "unavailable renderer and nav delta")
	_expect(recorder.finish({"epoch": 9}).navigation.queries == -1, "reset counters not interpreted as valid")
	_expect(recorder.finish({"epoch": 8}, false).fps == -1.0, "headless reports no graphics FPS")
	_expect(result.slow_frames == [1, 1, 0], "slow frame counts use exact complete intervals")
	# Synthetic clock exercises extended checkpoints without a two-minute
	# sleep or treating software-rendered CI as a hardware benchmark.
	var extended = Metrics.new()
	extended.begin(0, {"epoch": 1})
	extended.record_checkpoint({"alive": 400, "fighting": 0, "fx_allocations": 4, "fx_reuses": 2, "memory_mib": 100})
	for tick: int in range(1, 1001):
		extended.record(tick * 10000)
	extended.record_checkpoint({"alive": 360, "fighting": 180, "fx_allocations": 40, "fx_reuses": 70, "memory_mib": 120})
	extended.record(10120000)
	extended.record_checkpoint({"alive": 350, "fighting": 170})
	var interim: Dictionary = extended.finish({"epoch": 1})
	_expect(interim.checkpoints.size() == 2, "no duplicate checkpoint between ten-second intervals")
	extended.record_checkpoint({"alive": 350, "fighting": 170, "fx_allocations": 44, "fx_reuses": 81}, true)
	var long_result: Dictionary = extended.finish({"epoch": 1})
	_expect(long_result.checkpoints.size() == 3 and long_result.checkpoints[0].seconds == 0.0, "baseline and partial final window retained")
	_expect(is_equal_approx(long_result.checkpoints[1].window_fps, 100.0) and is_equal_approx(long_result.checkpoints[1].window_worst_ms, 10.0), "first window uses its own elapsed frames")
	_expect(is_equal_approx(long_result.checkpoints[2].window_seconds, 0.12) and long_result.checkpoints[2].window_frames == 1 and is_equal_approx(long_result.checkpoints[2].window_worst_ms, 120.0), "partial window counts a long frame once")
	_expect(long_result.slow_frames == [1, 1, 1], "long frame counted at all applicable thresholds")
	_expect(long_result.checkpoints[2].fx_reuses - long_result.checkpoints[0].fx_reuses == 79, "pool counters retain baseline and end")
	extended.record_checkpoint({"alive": 350}, true)
	_expect(extended.finish({"epoch": 1}).checkpoints.size() == 3, "zero duration checkpoint rejected")
	extended.begin(0, {"epoch": 2})
	_expect(extended.finish({"epoch": 2}).checkpoints.is_empty() and extended.finish({"epoch": 2}).slow_frames == [0, 0, 0], "next measurement clears checkpoint state")


	await _test_sustained_reinforcements()
	var menu := Menu.new()
	add_child(menu)
	_expect(menu.find_child("BenchmarkButton", true, false) is Button, "main menu exposes benchmark")
	menu.free()
	var original_graphics: Dictionary = SettingsState.to_dict()
	var screen := Screen.new()
	add_child(screen)
	screen.set_process(false)
	_expect(screen.find_child("BenchmarkCount", true, false) is OptionButton and screen._count_picker.item_count == 4, "user can select all four army sizes")
	_expect(screen._mode_picker.item_count == Plan.MODES.size(), "all three benchmark modes selectable")
	_expect(screen.find_child("BenchmarkDuration", true, false) is OptionButton and screen._duration_picker.item_count == 3 and Plan.MEASURE_DURATIONS == [20, 60, 120], "user can select short or extended measurements")
	_expect(screen.find_child("BenchmarkGraphicsProfile", true, false) is OptionButton and screen._profile_picker.item_count == 5, "benchmark offers current and four existing graphics presets")
	screen._profile_picker.select(2)
	screen._adaptive_picker.set_pressed_no_signal(not SettingsState.adaptive_visuals)
	screen._refresh_profile_summary()
	_expect(SettingsState.to_dict() == original_graphics and screen._profile_summary.text.contains("60%"), "profile selection is draft only")
	_expect(screen.find_child("BenchmarkUnitTiming", true, false) is CheckButton and not screen._timing_picker.button_pressed, "detailed timing is opt-in")
	screen._timing_picker.set_pressed_no_signal(true)
	screen._duration_picker.select(2)
	# Exercise the actual UI flow and simulate 50 real units. Advance
	# preparation manually, skipping the real-time warmup delay in CI.
	screen._count_picker.select(0)
	screen._mode_picker.select(0)
	screen._start_button.pressed.emit()
	_expect(screen._measure_seconds == 120.0 and screen._duration_picker.disabled, "selected duration is fixed for current run")
	_expect(SettingsState.render_scale_percent == 60 and SettingsState.shadow_quality == 1 and SettingsState.antialiasing == 0 and SettingsState.adaptive_visuals != original_graphics["adaptive_visuals"], "selected benchmark profile applied during preparation")
	_expect(screen._profile_picker.disabled and screen._adaptive_picker.disabled, "graphics controls locked during run")
	await get_tree().process_frame
	await get_tree().process_frame
	var arena = screen._arena
	_expect(is_instance_valid(arena), "screen prepares arena")
	if not is_instance_valid(arena):
		push_error("Benchmark arena not created")
		get_tree().quit(1)
		return
	screen._process(0.0)
	_expect(arena.spawned_count() == 20, "incremental spawning")
	screen._process(0.0)
	screen._process(0.0)
	_expect(arena.spawned_count() == 50 and screen._phase == Screen.PHASE_WARMUP, "exact final batch, warmup entered")
	_expect(arena.counts().alive == 50 and arena.counts().team2 == 0, "50 real friendly units registered")
	# Shared resources must not share per-actor visual state.
	var sample: Unit = arena._units[0]
	var peer: Unit = arena._units[1]
	_expect(sample._hpbar_bg.mesh == peer._hpbar_bg.mesh, "health backgrounds share mesh")
	_expect(sample._hpbar_fg.material_override == peer._hpbar_fg.material_override, "health foregrounds share immutable material")
	_expect(sample._hpbar_fg.mesh != peer._hpbar_fg.mesh, "health geometry remains individual")
	var original_hp: int = sample.hp
	var peer_size: Vector2 = peer._hpbar_fg.mesh.size
	sample.hp = maxi(1, int(sample.max_hp * 0.5))
	sample._update_hpbar()
	_expect(sample._hpbar_fg.mesh.size.x < peer_size.x and peer._hpbar_fg.mesh.size == peer_size, "damage does not resize another health bar")
	sample.hp = original_hp
	sample._update_hpbar()
	_expect(not sample._hpbar_fg.visible and not sample._hpbar_bg.visible, "full health hides unselected bars")
	sample.set_selected(true)
	sample._update_hpbar()
	_expect(sample._hpbar_fg.visible and sample._hpbar_bg.visible, "selection shows full health without health change")
	var cached_ratio: float = sample._hpbar_last_ratio
	var cached_size: Vector2 = sample._hpbar_fg.mesh.size
	sample._update_hpbar()
	_expect(sample._hpbar_last_ratio == cached_ratio and sample._hpbar_fg.mesh.size == cached_size, "unchanged health preserves cached fill")
	var original_max: int = sample.max_hp
	sample.max_hp = original_max * 2
	sample._update_hpbar()
	_expect(is_equal_approx(sample._hpbar_last_ratio, float(original_hp) / float(sample.max_hp)) and sample._hpbar_fg.mesh.size.x < cached_size.x, "max HP changes invalidate fill")
	sample.max_hp = original_max
	sample.set_selected(false)
	sample._update_hpbar()
	_expect(not sample._hpbar_fg.visible, "deselection hides restored full health")
	var original_team: int = sample.team
	var peer_color: Color = peer._ring.material_override.albedo_color
	sample.team = 2
	sample.set_selected(true)
	_expect(sample._ring.material_override.albedo_color != peer_color and peer._ring.material_override.albedo_color == peer_color, "enemy selection does not recolor another ring")
	sample.team = original_team
	sample.set_selected(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var first: Unit = arena._units[0]
	first._set_nav_resting(true)
	_expect(first._agent.avoidance_enabled and first._agent.max_neighbors == 0, "resting unit remains registered for avoidance")
	first._set_nav_resting(false)
	_expect(first._agent.max_neighbors == Unit.NAV_AGENT_MAX_NEIGHBORS, "moving unit restores neighbour budget")
	var origin: Vector3 = first.global_position
	screen._begin_measurement()
	_expect(first.state == Unit.STATE_MOVE and screen._phase == Screen.PHASE_MEASURE, "screen issues real movement orders")
	_expect(UnitTiming.enabled and screen._timing_picker.disabled, "detailed timer enabled only during measurement")
	_expect(NavSystem._benchmark_path_timing and NavSystem.path_metrics()["timed_queries"] >= 50, "real initial orders measured with path timer")
	for i: int in range(24):
		await get_tree().physics_frame
	_expect(first.global_position.distance_to(origin) > 0.05, "unit physically advances, not just a static model")
	_expect(arena.counts().alive == 50, "march has no combat losses")
	first._find_enemy_in_range(10.0)
	var timed_units: Dictionary = UnitTiming.snapshot()
	_expect(timed_units["target_acquisition"]["calls"] > 0 and timed_units["movement_planning"]["calls"] > 0 and timed_units["movement_application"]["calls"] > 0, "real unit methods measured")
	_expect(timed_units["presentation_script"]["calls"] == 0, "headless excludes visual timing")
	screen._process(0.0)
	var frames: int = screen._metrics._frames
	screen._abort_button.pressed.emit()
	_expect(screen._result["status"] == "ABORTED" and screen._result["metrics"]["frames"] == frames, "abort does not count a partial frame")
	_expect(screen._result["headless"] and screen._result["metrics"]["fps"] == -1.0 and screen._output.text.contains("50 initial units"), "real user report, graphical performance unavailable")
	_expect(not screen._export_button.disabled and screen._baseline_button.disabled, "aborted headless report export allowed but baseline forbidden")
	_expect(screen._result["target_seconds"] == 120.0 and screen._output.text.contains("120s real measurement"), "report states selected duration")
	_expect(screen._result["metrics"]["checkpoints"].size() >= 1 and screen._output.text.contains("TIMELINE") and screen._output.text.contains("FX pool:"), "report includes workload and pool checkpoints")
	_expect(not GameState.match_active and not first.is_physics_processing(), "finished benchmark stops simulation")
	_expect(not UnitTiming.enabled and screen._result["unit_timing_enabled"] and screen._result["unit_timing"]["movement_planning"]["calls"] > 0 and screen._output.text.contains("DETAILED UNIT SCRIPT TIMING"), "abort captures timing and disables instrumentation")
	var unit_snapshot: Dictionary = UnitTiming.snapshot()
	first._find_enemy_in_range(10.0)
	_expect(UnitTiming.snapshot() == unit_snapshot, "ordinary target lookup leaves timing counters unchanged")
	_expect(not NavSystem._benchmark_path_timing and screen._result["metrics"]["navigation"]["timed_queries"] >= 50 and screen._result["metrics"]["navigation"]["timed_usec"] >= 0, "path measurements recorded and timer disabled after abort")
	var timed_before: int = int(NavSystem.path_metrics()["timed_queries"])
	NavSystem.find_walkable_path(Vector3(-5, 0, -2), Vector3(-4, 0, -2))
	_expect(int(NavSystem.path_metrics()["timed_queries"]) == timed_before, "ordinary path requests do not run the benchmark timer")
	_expect(not screen._result["diagnosis"]["sufficient"] and screen._output.text.contains("Insufficient complete measurement"), "aborted report never asserts a diagnosis")
	_expect(SettingsState.to_dict() == original_graphics, "measured abort restores every player preference")
	_expect(screen._result["graphics_profile"] == "Performance" and screen._result["settings"]["render_scale_percent"] == 60 and screen._output.text.contains("Graphics profile: Performance"), "report retains tested settings after restoration")
	screen.free()
	_expect(GameState.players.is_empty(), "arena removal resets test players")
	# Exercise full-size real armies in both larger battle workloads.
	# This is a simulation smoke test, not a graphical FPS benchmark.
	for count: int in [100, 200, 400]:
		var stress := Arena.new()
		add_child(stress)
		if not stress.prepare(count, &"battle"):
			_expect(false, "stress arena preparation %d" % count)
			stress.free()
			continue
		while stress.spawned_count() < count:
			if stress.spawn_batch() <= 0:
				break
		_expect(stress.spawned_count() == count, "real battle unit count %d" % count)
		_expect(stress.counts().team1 == count / 2 and stress.counts().team2 == count / 2, "balanced battle teams %d" % count)
		_expect(stress.begin_warmup(), "battle warmup %d" % count)
		_expect(stress.issue_orders() == count, "battle orders %d" % count)
		var stress_origin: Vector3 = stress._units[0].global_position
		for tick: int in range(12):
			await get_tree().physics_frame
		var finite_count: int = 0
		for actor: Unit in stress._units:
			if is_instance_valid(actor) and actor.global_position.is_finite():
				finite_count += 1
		_expect(finite_count == count, "finite positions %d" % count)
		_expect(stress._units[0].global_position.distance_to(stress_origin) > 0.01, "battle movement %d" % count)
		print("[Crown Battle Smoke] ", count, " units | ", stress.counts())
		stress.freeze()
		stress.free()
		await get_tree().process_frame
	# Complete match boot must bake the final navmesh once, not first
	# bake empty terrain and then replace it after creating actors.
	var world := Node3D.new()
	add_child(world)
	var map: Dictionary = {
		"id": "crown_boot_probe",
		"size": [100, 80],
		"players": [
			{"team": 1, "kind": "human", "faction": "dardanor"},
			{"team": 2, "kind": "ai", "faction": "mirgath"},
		],
		"objects": [
			{"type": "building", "id": "keep", "team": 1, "instant": true, "pos": [-30, 0, 0]},
			{"type": "building", "id": "keep", "team": 2, "instant": true, "pos": [30, 0, 0]},
			{"type": "unit", "id": "footguard", "team": 1, "pos": [-18, 0, 8], "count": 2},
			{"type": "prop", "id": "tree", "pos": [0, 0, 0]},
		],
	}
	var boot: Dictionary = preload("res://scripts/maps/map_world_builder.gd").build_match_world(world, map)
	_expect(bool(boot.get("ok", false)) and int(boot.get("navigation_bakes", 0)) == 1, "one synchronous bake for initial match")
	var region: NavigationRegion3D = boot.get("nav_region")
	_expect(is_instance_valid(region) and region.navigation_mesh.get_polygon_count() > 0 and not region.is_baking(), "complete navigation mesh is ready")
	_expect(is_instance_valid(boot.get("human_keep")) and is_instance_valid(boot.get("ai_keep")), "starting keeps retained")
	var boot_player: Player = GameState.get_player(1) as Player
	_expect(boot_player != null and boot_player.units.size() == 2, "starting troops retained")
	var timings: Dictionary = boot.get("build_metrics", {})
	_expect(float(timings.get("total_ms", -1.0)) >= 0.0 and float(timings.get("navigation_ms", -1.0)) >= 0.0, "map boot reports measured timings")
	world.free()
	GameState.reset_match()
	# Exercise the incremental API across multiple frame boundaries, with
	# a single authored squad larger than the per-frame object budget.
	map["objects"][2]["count"] = 25
	map["objects"][2]["group"] = 1
	map["objects"][2]["squad"] = true
	map["objects"][2]["pos"] = [-18, 0, -8]
	map["objects"].append({"type": "objective", "id": "boot_income", "kind": "income", "owner_team": 1, "income_interval": 0.1, "pos": [0, 0, 12]})
	var batch_world := Node3D.new()
	add_child(batch_world)
	var incremental: Dictionary = await MapWorldBuilder.build_match_world_incremental(batch_world, map, 5)
	_expect(bool(incremental.get("ok", false)) and int(incremental.get("spawn_batches", 0)) == 6, "29 authored objects built in six bounded batches")
	_expect(int(incremental.get("navigation_bakes", 0)) == 1, "incremental startup bakes navigation once")
	var batch_player: Player = GameState.get_player(1) as Player
	var group: Array = Selection.groups.get(1, [])
	_expect(batch_player != null and batch_player.units.size() == 25 and group.size() == 25, "squad and control group survive batch boundaries")
	var expected_squad: StringName = &"squad_t1_footguard_0"
	for i: int in range(group.size()):
		var actor: Unit = group[i]
		_expect(actor.squad_id == expected_squad and actor.global_position.is_equal_approx(MapWorldBuilder._formation_offset(Vector3(-18, 0, -8), i, 25)), "squad identity and original formation retained")
		_expect(not actor.is_physics_processing() and not actor.is_processing(), "starting actor stays frozen")
	_expect(not GameState.match_active and GameState.match_time == 0.0, "simulation not started during incremental boot")
	var objective: Node = batch_world.get_node_or_null("MapObjective_boot_income")
	_expect(is_instance_valid(objective) and not objective.is_processing(), "objective cannot grant income during boot")
	for frame: int in range(3):
		await get_tree().physics_frame
	_expect(GameState.match_time == 0.0 and batch_player.gold == 500, "no time or income advances during boot")
	GameState.start_match()
	MapWorldBuilder.resume_initial_actors(incremental)
	_expect(group.size() == 25 and group[0].is_physics_processing() and objective.is_processing(), "match start restores original processing")
	_expect(not incremental.has("boot_frozen"), "boot state released after resuming")
	batch_world.free()
	Selection.clear()
	Selection.groups.clear()
	GameState.reset_match()
	for failure: String in failures:
		push_error(failure)
	print("[Crown Benchmark] ", "PASS" if failures.is_empty() else "FAIL")
	get_tree().quit(0 if failures.is_empty() else 1)


func _test_scene_preload() -> void:
	var path: String = "res://scenes/game.tscn"
	_expect(SceneTransition.request_scene_preload(path) == OK, "threaded scene request accepted")
	# Cancellation does not leak or issue a duplicate engine request if
	# the player immediately returns to the loading screen.
	SceneTransition.discard_scene_preload(path)
	_expect(SceneTransition.request_scene_preload(path) == OK, "cancelled request can be reclaimed")
	var report: Dictionary = {}
	var deadline: int = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		report = SceneTransition.poll_scene_preload(path)
		if int(report.get("status", -1)) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			break
		await get_tree().process_frame
	var loaded: PackedScene = report.get("scene") as PackedScene
	_expect(int(report.get("status", -1)) == ResourceLoader.THREAD_LOAD_LOADED and loaded != null and loaded.can_instantiate(), "preloader returns actual instantiable PackedScene")
	_expect(float(report.get("progress", -1.0)) == 1.0 and not SceneTransition._scene_requests.has(path), "complete request consumed at real 100 percent")
	# Opening and closing the real screen must abandon its request safely.
	var loading = preload("res://scripts/scenes/loading_screen.gd").new()
	add_child(loading)
	loading.set_process(false)
	_expect(loading._master_label.text.contains("loading scene resources"), "loading screen reports actual resource phase")
	_expect(loading._milestone_bars.size() == 3, "only real resource milestones shown")
	loading.free()
	deadline = Time.get_ticks_msec() + 20000
	while SceneTransition._scene_requests.has(path) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_expect(not SceneTransition._scene_requests.has(path), "abandoned request drained by transition owner")
	_expect(int(SceneTransition.poll_scene_preload(path)["status"]) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "no stale request after cancellation")


func _test_starting_art_plan() -> void:
	var world: GDScript = preload("res://scripts/maps/map_world_builder.gd")
	var art: GDScript = preload("res://scripts/data/crown_art.gd")
	var map: Dictionary = {
		"players": [
			{"team": 1, "kind": "human", "faction": "verdant"},
			{"team": 2, "kind": "ai", "faction": "mirgath"},
		],
		"objects": [
			{"type": "unit", "team": 1, "id": "thornblade", "count": 8},
			{"type": "unit", "team": 1, "id": "thornblade", "count": 2},
			{"type": "unit", "team": 2, "id": "pit_reaver"},
			{"type": "building", "team": 1, "id": "keep"},
			{"type": "building", "team": 2, "id": "keep"},
		],
	}
	MapSession.select_factions(&"dardanor", &"mirgath")
	var players_before: int = GameState.players.size()
	var paths: Array[String] = world.starting_art_paths(map)
	_expect(paths.has(art.ROOT + "adventurers/characters/Knight.glb"), "selected faction resolves starting infantry")
	_expect(paths.has(art.ROOT + "adventurers/equipment/sword_1handed.gltf") and paths.has(art.ROOT + "adventurers/equipment/shield_badge.gltf"), "required starting equipment included")
	_expect(paths.has(art.ROOT + "adventurers/characters/Barbarian.glb"), "opposing faction model included")
	_expect(paths.has(art.building_path(&"dardanor", &"keep")) and paths.has(art.building_path(&"mirgath", &"keep")), "selected keep models included")
	_expect(not paths.has(art.ROOT + "adventurers/characters/Rogue_Hooded.glb") and not paths.has(art.building_path(&"verdant", &"keep")), "overridden faction not warmed")
	var unique: Dictionary = {}
	for path: String in paths:
		unique[path] = true
	_expect(unique.size() == paths.size(), "duplicate starting squads share a single resource request")
	_expect(GameState.players.size() == players_before and MapSession.selected_faction_gameplay == &"dardanor", "planning leaves match and map selection intact")
	MapSession.clear()


func _test_sustained_reinforcements() -> void:
	var arena := Arena.new()
	add_child(arena)
	if not arena.prepare(50, &"sustained"):
		_expect(false, "sustained arena prepared")
		arena.free()
		return
	while arena.spawned_count() < 50:
		if arena.spawn_batch() <= 0:
			break
	_expect(arena.spawned_count() == 50 and arena.counts().team1 == 25 and arena.counts().team2 == 25, "sustained mode starts balanced")
	_expect(arena.tick_reinforcements() == 0, "no reinforcements during preparation")
	_expect(arena.begin_warmup(), "sustained warmup")
	_expect(arena.tick_reinforcements() == 0, "no reinforcements during warmup")
	_expect(arena.issue_orders() == 50, "real initial attack orders")
	for actor: Unit in arena._units:
		actor.set_physics_process(false)
	# Real deaths exercise player bookkeeping and removal from the combat index.
	var existing_corpses: Array[Node] = get_tree().get_nodes_in_group("corpses")
	for i: int in range(5):
		arena._units[i].apply_damage(100000)
		arena._units[25 + i].apply_damage(100000)
	_expect(arena.counts().alive == 40, "ten casualties recorded")
	var blocker: Unit = arena._units[5]
	var original_position: Vector3 = blocker.global_position
	blocker.global_position = arena._entries[0]["start"]
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.match_time = arena._next_reinforcement_time - 0.01
	_expect(arena.tick_reinforcements() == 0, "replacement cadence respects simulation clock")
	GameState.match_time = arena._next_reinforcement_time
	_expect(arena.tick_reinforcements() == 8 and arena.counts().alive == 48, "first replacement batch bounded")
	_expect(arena.reinforcement_metrics().team1 > 0 and arena.reinforcement_metrics().team2 > 0, "both factions receive replacements")
	_expect(not is_instance_valid(arena._units[0]) and arena.reinforcement_metrics().blocked_attempts > 0, "occupied spawn is not forced")
	_expect(arena.tick_reinforcements() == 0, "no duplicate batch at same time")
	GameState.match_time = arena._next_reinforcement_time
	_expect(arena.tick_reinforcements() == 1 and arena.counts().alive == 49, "only available vacancy filled")
	blocker.global_position = original_position
	GameState.match_time = arena._next_reinforcement_time
	_expect(arena.tick_reinforcements() == 1 and arena.counts().alive == 50, "vacant slot filled after clearing")
	var replacement: Unit = arena._units[0]
	_expect(replacement.team == 1 and replacement.unit_id == arena._entries[0]["id"] and replacement.hp == replacement.max_hp and replacement.state == Unit.STATE_ATTACK_MOVE, "replacement is a new real unit with original roster and attack order")
	_expect(arena.reinforcement_metrics().replacements == 10 and arena.reinforcement_metrics().team1 == 5 and arena.reinforcement_metrics().team2 == 5, "replacement counters match casualties")
	_expect(arena.counts().team1 == 25 and arena.counts().team2 == 25, "target army sizes restored")
	_expect(arena._units.size() == 50, "slot array remains bounded")
	arena.freeze()
	GameState.match_time += 10.0
	_expect(arena.tick_reinforcements() == 0, "freeze stops reinforcements")
	arena.free()
	for corpse: Node in get_tree().get_nodes_in_group("corpses"):
		if not existing_corpses.has(corpse):
			corpse.free()
	_expect(GameState.players.is_empty(), "sustained arena cleans up players")


func _test_report_export() -> void:
	# Synthetic records only: never present fixture FPS as measured hardware.
	var baseline: Dictionary = {
		"version": "fixture", "mode": &"sustained", "initial": 200, "target_seconds": 60,
		"status": "COMPLETE", "headless": false, "viewport": Vector2i(1280, 720),
		"renderer": "fixture", "cpu": "fixture", "logical_cpus": 8, "gpu": "fixture",
		"vsync": 0, "fps_limit": 0, "simulation_seconds": 60.0,
		"settings": {"render_scale_percent": 100, "shadow_quality": 3, "antialiasing": 0, "adaptive_visuals": true},
		"metrics": {"seconds": 60.0, "fps": 40.0, "p95_ms": 40.0, "p99_ms": 60.0, "worst_ms": 100.0,
			"engine_average": {"alive": 190.0, "fighting": 150.0}, "checkpoints": [{"viewport": Vector2i(1280, 720)}]},
	}
	var current: Dictionary = baseline.duplicate(true)
	current["settings"]["render_scale_percent"] = 75
	current["metrics"]["fps"] = 50.0
	current["metrics"]["p95_ms"] = 30.0
	var comparison: Dictionary = ReportExport.compare(baseline, current)
	_expect(comparison.get("ok", false) and comparison.get("changes", []).size() == 1, "compatible graphics comparison")
	if comparison.get("ok", false):
		_expect(is_equal_approx(float(comparison["rows"][0]["delta_percent"]), 25.0) and is_equal_approx(float(comparison["rows"][1]["delta_percent"]), -25.0), "FPS and frame time percent differences")
	_expect(ReportExport.format_comparison(baseline, current).contains("render_scale_percent"), "comparison names changed settings")
	var incompatible: Dictionary = current.duplicate(true)
	incompatible["initial"] = 400
	_expect(not ReportExport.compare(baseline, incompatible).get("ok", false), "different army sizes rejected")
	incompatible = current.duplicate(true)
	incompatible["fps_limit"] = 60
	_expect(not ReportExport.compare(baseline, incompatible).get("ok", false), "different FPS caps rejected")
	incompatible = current.duplicate(true)
	incompatible["unit_timing_enabled"] = true
	_expect(not ReportExport.compare(baseline, incompatible).get("ok", false), "instrumented and ordinary runs cannot be compared")
	incompatible = current.duplicate(true)
	incompatible["status"] = "ABORTED"
	_expect(not ReportExport.eligible(incompatible), "aborted measurement cannot become baseline")
	incompatible = current.duplicate(true)
	incompatible["headless"] = true
	_expect(not ReportExport.eligible(incompatible), "headless baseline rejected")
	incompatible = current.duplicate(true)
	incompatible["metrics"]["seconds"] = 59.0
	_expect(not ReportExport.eligible(incompatible), "incomplete duration rejected")
	# Isolated temporary directory; do not touch any real user baseline.
	var directory: String = "user://benchmark_probe_" + str(Time.get_ticks_usec())
	var path: String = directory.path_join("baseline.json")
	_expect(ReportExport.save_baseline(baseline, path) == OK, "baseline persisted")
	var loaded: Dictionary = ReportExport.load_baseline(path)
	_expect(not loaded.is_empty() and loaded.get("viewport") == [1280.0, 720.0], "JSON preserves numeric viewport dimensions")
	_expect(ReportExport.compare(loaded, current).get("ok", false), "persisted baseline compares to native measurement")
	var exported: Dictionary = ReportExport.export_report(current, "Fixture report", directory)
	var second: Dictionary = ReportExport.export_report(current, "Second fixture", directory)
	_expect(exported.get("error") == OK and second.get("error") == OK and exported.get("json") != second.get("json"), "exports use unique files")
	if exported.get("error") == OK:
		var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(exported["json"]))
		_expect(decoded is Dictionary and decoded["schema"] == ReportExport.SCHEMA and decoded["report"]["metrics"]["checkpoints"][0]["viewport"] == [1280.0, 720.0], "export contains structured nested metrics")
		_expect(FileAccess.get_file_as_string(exported["text"]) == "Fixture report", "text export matches report")
	_expect(ReportExport.save_baseline(incompatible, path) == ERR_INVALID_DATA and not ReportExport.load_baseline(path).is_empty(), "invalid baseline does not overwrite valid one")
	for filename: String in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join(filename)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))


func _test_temporary_graphics() -> void:
	var original: Dictionary = SettingsState.to_dict()
	var saved_preview: Dictionary = {"render_scale_percent": 50, "shadow_quality": 0, "antialiasing": 2, "adaptive_visuals": false, "fullscreen": not original["fullscreen"], "master_volume": 0.01}
	_expect(SettingsState.begin_benchmark_graphics(saved_preview), "temporary override accepted")
	_expect(SettingsState.render_scale_percent == 50 and SettingsState.shadow_quality == 0 and SettingsState.antialiasing == 2 and not SettingsState.adaptive_visuals, "only requested graphics values applied")
	_expect(SettingsState.fullscreen == original["fullscreen"] and SettingsState.master_volume == original["master_volume"], "audio and window preferences unchanged")
	_expect(not SettingsState.begin_benchmark_graphics({"render_scale_percent": 100}), "nested override cannot replace original snapshot")
	var path: String = "user://crown_benchmark_graphics_probe_" + str(Time.get_ticks_usec()) + ".cfg"
	_expect(SettingsState.save_to_path(path) == OK, "settings save during preview")
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for key: String in original:
			_expect(cfg.get_value("settings", key) == original[key], "temporary value never persisted: " + key)
	else:
		_expect(false, "read saved settings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	SettingsState.end_benchmark_graphics()
	SettingsState.end_benchmark_graphics()
	_expect(SettingsState.to_dict() == original, "restore idempotent")
	var early := Screen.new()
	add_child(early)
	early.set_process(false)
	early._profile_picker.select(4)
	early._start()
	_expect(SettingsState.antialiasing == 3, "quality preview applied")
	early._abort()
	_expect(SettingsState.to_dict() == original, "abort before measurement restores settings")
	early.free()
	var interrupted := Screen.new()
	add_child(interrupted)
	interrupted.set_process(false)
	interrupted._profile_picker.select(3)
	interrupted._start()
	_expect(SettingsState.render_scale_percent == 80, "balanced preview applied")
	interrupted.free()
	_expect(SettingsState.to_dict() == original, "scene removal restores settings even before arena preparation")


func _test_graphics_suite() -> void:
	var original: Dictionary = SettingsState.to_dict()
	var screen := Screen.new()
	add_child(screen)
	screen.set_process(false)
	screen._count_picker.select(0)
	screen._mode_picker.select(2)
	screen._duration_picker.select(0)
	screen._adaptive_picker.set_pressed_no_signal(false)
	screen._suite_button.pressed.emit()
	_expect(screen._suite_running and screen._suite_button.disabled and screen._profile_picker.disabled, "suite locks controls")
	var expected_scales: Array[int] = [60, 80, 100]
	var expected_profiles: Array[String] = ["Performance", "Balanced", "Quality"]
	for index: int in range(3):
		await get_tree().process_frame
		await get_tree().process_frame
		var arena = screen._arena
		if not is_instance_valid(arena):
			_expect(false, "suite arena created for profile %d" % index)
			screen.free()
			return
		_expect(SettingsState.render_scale_percent == expected_scales[index] and not SettingsState.adaptive_visuals, "suite applies fixed profile and common adaptive toggle")
		for batch: int in range(3):
			screen._process(0.0)
		_expect(screen._phase == Screen.PHASE_WARMUP and arena.counts().alive == 50, "fresh balanced army for every profile")
		screen._begin_measurement()
		var unit: Unit = arena._units[0]
		_expect(unit._effect_parent() == arena, "benchmark effects owned by arena")
		unit._record_corpse()
		var corpses: Array[Node] = get_tree().get_nodes_in_group("corpses")
		var corpse: Node = corpses.back()
		_expect(corpse.get_parent() == arena, "corpse stays in disposable arena")
		# Advance the recorder's synthetic clock only to exercise orchestration.
		# This is not a measured graphical run or a duration simulation.
		screen._metrics.record(screen._metrics._start + 20000000)
		screen._finish("COMPLETE")
		_expect(not is_instance_valid(arena) and not is_instance_valid(corpse) and GameState.players.is_empty(), "prior arena, effects and players disposed")
		_expect(SettingsState.to_dict() == original, "settings restored after every profile")
		_expect(screen._suite_runs.size() == index + 1 and screen._suite_runs[index]["graphics_profile"] == expected_profiles[index] and screen._suite_runs[index]["metrics"]["fps"] == -1.0, "suite preserves each result without fabricated headless FPS")
		if index < 2:
			_expect(screen._phase == Screen.PHASE_BETWEEN and screen._suite_running, "inter-run settling phase")
			screen._suite_next_usec = 0
			screen._process(0.0)
	_expect(screen._phase == Screen.PHASE_DONE and screen._suite_status == "COMPLETE" and not screen._suite_running, "suite finishes after exactly three runs")
	_expect(not screen._export_button.disabled and screen._baseline_button.disabled and screen._output.text.contains("3/3 recorded runs"), "complete suite export enabled, individual baseline disabled")
	var report: Dictionary = ReportExport.suite_report(screen._suite_runs, screen._suite_status)
	_expect(report["kind"] == "graphics_suite" and report["runs"].size() == 3 and report["runs"][2]["settings"]["render_scale_percent"] == 100, "suite export retains all settings and results")
	screen.free()
	var aborted := Screen.new()
	add_child(aborted)
	aborted.set_process(false)
	aborted._start_suite()
	aborted._abort()
	_expect(aborted._phase == Screen.PHASE_DONE and aborted._suite_status == "ABORTED" and not aborted._suite_running and aborted._export_button.disabled, "abort before first measurement stops suite")
	_expect(SettingsState.to_dict() == original, "suite abort restores settings")
	aborted.free()


func _test_diagnosis() -> void:
	# These intentionally artificial counters verify screening rules only.
	var sample: Dictionary = {
		"status": "COMPLETE", "headless": false, "simulation_seconds": 14.0,
		"physics_ticks_per_second": 60, "fps_limit": 0,
		"metrics": {"seconds": 20.0, "fps": 30.0, "p99_ms": 100.0,
			"engine_average": {"physics_ms": 15.0},
			"navigation": {"queries": 1000, "astar_searches": 250, "timed_queries": 1000, "timed_usec": 3000000},
			"combat": {"candidates": 200, "full_scan": 1000}},
	}
	var result: Dictionary = Diagnosis.analyze(sample)
	var codes: Array[String] = []
	for hint: Dictionary in result["hints"]:
		codes.append(String(hint["code"]))
	_expect(result["sufficient"] and codes.has("simulation_slow") and codes.has("physics_pressure") and codes.has("navigation_pressure") and codes.has("frame_throughput_low") and codes.has("frame_spikes"), "screening recognizes measured pressure signals")
	_expect(is_equal_approx(result["evidence"]["path_wall_percent"], 15.0) and is_equal_approx(result["evidence"]["path_mean_ms"], 3.0) and is_equal_approx(result["evidence"]["combat_candidate_ratio"], 0.2), "diagnosis uses correct elapsed units")
	sample["headless"] = true
	result = Diagnosis.analyze(sample)
	codes.clear()
	for hint: Dictionary in result["hints"]:
		codes.append(String(hint["code"]))
	_expect(not codes.has("frame_throughput_low") and not codes.has("frame_spikes") and codes.has("navigation_pressure"), "headless excludes graphical claims but retains measured path evidence")
	sample["status"] = "ABORTED"
	_expect(not Diagnosis.analyze(sample)["sufficient"], "aborted measurement excluded")
	sample["status"] = "COMPLETE"
	sample["metrics"]["seconds"] = 2.0
	_expect(not Diagnosis.analyze(sample)["sufficient"], "short run excluded")
	sample["headless"] = false
	sample["metrics"]["seconds"] = 20.0
	sample["metrics"]["p99_ms"] = 40.0
	sample["metrics"]["engine_average"]["physics_ms"] = 1.0
	sample["metrics"]["navigation"] = {"queries": -1, "timed_queries": -1, "timed_usec": -1}
	sample["simulation_seconds"] = 20.0
	sample["fps_limit"] = 30
	result = Diagnosis.analyze(sample)
	_expect(result["hints"].is_empty() and not result["evidence"].has("path_calls"), "FPS cap and unavailable counters avoid false warnings")


func _test_unit_timing_counters() -> void:
	UnitTiming.begin()
	UnitTiming.record(UnitTiming.ACQUIRE, 100)
	UnitTiming.record(UnitTiming.ACQUIRE, 300)
	UnitTiming.record(UnitTiming.MOVEMENT_PLAN, 500)
	UnitTiming.record(-1, 1000)
	UnitTiming.record(UnitTiming.ACQUIRE, -10)
	var snapshot: Dictionary = UnitTiming.snapshot()
	_expect(snapshot["target_acquisition"]["calls"] == 2 and snapshot["target_acquisition"]["total_usec"] == 400 and snapshot["target_acquisition"]["mean_usec"] == 200.0 and snapshot["target_acquisition"]["peak_usec"] == 300, "timing counters aggregate measured values")
	_expect(snapshot["presentation_script"]["mean_usec"] == -1.0, "unsampled methods reported unavailable")
	UnitTiming.stop()
	UnitTiming.record(UnitTiming.ACQUIRE, 100)
	_expect(UnitTiming.snapshot() == snapshot, "disabled timer rejects samples")
	UnitTiming.begin()
	_expect(UnitTiming.snapshot()["target_acquisition"]["calls"] == 0, "new run resets counters")
	UnitTiming.stop()
