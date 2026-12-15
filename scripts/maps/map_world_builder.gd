extends RefCounted
class_name MapWorldBuilder
## Builds the runtime world from a validated map dictionary.
##
## Two entry points:
##   build_match_world(parent, map)   — full skirmish: registers players in
##                                      GameState, spawns Buildings/Units,
##                                      bakes navmesh.
##   build_editor_preview_world(...)  — same terrain/props/preview meshes,
##                                      but does NOT register players or
##                                      spawn live Buildings/Units. Editor
##                                      uses simple meshes via
##                                      `map_editor_preview.gd` instead.

# Navmesh bake parameters. agent_radius shrinks the walkable surface
# by this much from every collider edge — set it just above the unit's
# physical capsule radius (0.4) so gaps narrower than ~0.85m are still
# traversable (otherwise paths between adjacent buildings disappear
# entirely and units freeze against the walls). cell_size sets edge
# precision; tighter = better gap detection at higher bake cost.
const NAVMESH_CELL_SIZE := 0.18
const NAVMESH_AGENT_RADIUS := 0.42
const NAVMESH_AGENT_HEIGHT := 1.6
const NAVMESH_AGENT_MAX_CLIMB := 0.4
const TREE_BLOCKER_COLLISION_LAYER := 0b1000000

const MapCatalogScript := preload("res://scripts/data/map_catalog.gd")
const CrownArtScript := preload("res://scripts/data/crown_art.gd")
const CrownLandscapeScript := preload("res://scripts/maps/crown_landscape.gd")
const CrownNatureVisualBudget := preload("res://scripts/maps/crown_nature_visual_budget.gd")


const MATCH_SPAWN_BATCH := 12


static func _prepare_match_world(parent: Node3D, map: Dictionary) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var ctx: Dictionary = _build_environment(parent, map, false)
	if not ctx.ok:
		return ctx
	var size: Vector2 = _map_size_from(map)
	NavSystem.build_grid(size.x * 0.5, size.y * 0.5)
	_register_players(map)
	ctx["build_started_us"] = started
	ctx["spawn_started_us"] = Time.get_ticks_usec()
	return ctx


static func build_match_world(parent: Node3D, map: Dictionary) -> Dictionary:
	var ctx: Dictionary = _prepare_match_world(parent, map)
	if not ctx.ok:
		return ctx
	_spawn_objects(parent, map, ctx, true)
	return _finish_match_world(parent, ctx)


# Only the interactive single-player loading path uses this coroutine.
# Keep the synchronous API for benchmarks, saves and LAN startup.
static func build_match_world_incremental(parent: Node3D, map: Dictionary, batch_size: int = MATCH_SPAWN_BATCH) -> Dictionary:
	var ctx: Dictionary = _prepare_match_world(parent, map)
	if not ctx.ok:
		return ctx
	var cursor: Dictionary = _spawn_cursor(map, true)
	ctx["boot_frozen"] = []
	ctx["spawn_batches"] = 0
	while int(cursor["object_index"]) < cursor["objects"].size():
		_spawn_batch(parent, ctx, cursor, maxi(1, batch_size), true)
		ctx["spawn_batches"] = int(ctx["spawn_batches"]) + 1
		parent.set_meta("match_boot_status", "Preparing battlefield · %d/%d objects" % [int(cursor["done"]), int(cursor["total"])])
		await parent.get_tree().process_frame
		if not is_instance_valid(parent) or not parent.is_inside_tree():
			return {"ok": false, "errors": ["world preparation interrupted"]}
	parent.set_meta("match_boot_status", "Preparing navigation")
	_batch_bone_piles(parent)
	_batch_bush_lobes(parent)
	_batch_grass(parent)
	return _finish_match_world(parent, ctx)


static func resume_initial_actors(ctx: Dictionary) -> void:
	for record: Dictionary in ctx.get("boot_frozen", []):
		var actor: Variant = record["actor"]
		if is_instance_valid(actor):
			actor.set_process(bool(record["process"]))
			actor.set_physics_process(bool(record["physics"]))
	ctx.erase("boot_frozen")


static func _freeze_initial_actor(ctx: Dictionary, actor: Node) -> void:
	ctx["boot_frozen"].append({"actor": actor, "process": actor.is_processing(), "physics": actor.is_physics_processing()})
	actor.set_process(false)
	actor.set_physics_process(false)


static func _finish_match_world(parent: Node3D, ctx: Dictionary) -> Dictionary:
	var started: int = int(ctx["build_started_us"])
	var spawn_started: int = int(ctx["spawn_started_us"])
	_attach_nature_budget(parent)
	var navigation_started: int = Time.get_ticks_usec()
	# Bake once, with all keeps / farms / props present. Remain
	# synchronous so the final mesh exists before the first move order.
	var nav_region: NavigationRegion3D = ctx.get("nav_region")
	if nav_region != null:
		var src_group_size: int = parent.get_tree().get_nodes_in_group(&"navmesh_source").size()
		nav_region.bake_navigation_mesh(false)
		ctx["navigation_bakes"] = int(ctx.get("navigation_bakes", 0)) + 1
		var verts: PackedVector3Array = nav_region.navigation_mesh.get_vertices()
		var polys: int = nav_region.navigation_mesh.get_polygon_count()
		print("[nav] post-spawn bake: verts=%d polygons=%d (group_size=%d)" % [
			verts.size(), polys, src_group_size,
		])
	var finished: int = Time.get_ticks_usec()
	ctx["build_metrics"] = {
		"prepare_ms": float(spawn_started - started) / 1000.0,
		"spawn_ms": float(navigation_started - spawn_started) / 1000.0,
		"navigation_ms": float(finished - navigation_started) / 1000.0,
		"total_ms": float(finished - started) / 1000.0,
	}
	print("[Crown World Build] ", ctx["build_metrics"], " | nav bakes=", ctx["navigation_bakes"])
	return ctx


static func build_match_environment(parent: Node3D, map: Dictionary) -> Dictionary:
	var ctx: Dictionary = _build_environment(parent, map)
	if bool(ctx.get("ok", false)):
		_spawn_objects(parent, map, ctx, false)
		_attach_nature_budget(parent)
	return ctx


static func _attach_nature_budget(parent: Node3D) -> void:
	if parent.get_node_or_null("NatureVisualBudget") == null:
		parent.add_child(CrownNatureVisualBudget.new())


static func build_editor_preview_world(parent: Node3D, map: Dictionary) -> Dictionary:
	var ctx: Dictionary = _build_environment(parent, map)
	# Editor doesn't spawn live actors. The editor scene populates previews
	# via `MapEditorPreview` from its own state model.
	_build_editor_overlay(parent, map)
	return ctx


static func _build_editor_overlay(parent: Node3D, map: Dictionary) -> void:
	# Bounds rectangle + sparse grid so designers can see map extents.
	var size: Array = map.get("size", [140.0, 140.0])
	var sx: float = float(size[0])
	var sz: float = float(size[1])
	var hx: float = sx * 0.5
	var hz: float = sz * 0.5

	var bounds := MeshInstance3D.new()
	bounds.name = "MapBoundsRect"
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var y := 0.05
	im.surface_add_vertex(Vector3(-hx, y, -hz))
	im.surface_add_vertex(Vector3(hx, y, -hz))
	im.surface_add_vertex(Vector3(hx, y, -hz))
	im.surface_add_vertex(Vector3(hx, y, hz))
	im.surface_add_vertex(Vector3(hx, y, hz))
	im.surface_add_vertex(Vector3(-hx, y, hz))
	im.surface_add_vertex(Vector3(-hx, y, hz))
	im.surface_add_vertex(Vector3(-hx, y, -hz))
	# Grid every 10 units.
	var step := 10.0
	var x := -hx + step
	while x < hx:
		im.surface_add_vertex(Vector3(x, y, -hz))
		im.surface_add_vertex(Vector3(x, y, hz))
		x += step
	var zz := -hz + step
	while zz < hz:
		im.surface_add_vertex(Vector3(-hx, y, zz))
		im.surface_add_vertex(Vector3(hx, y, zz))
		zz += step
	im.surface_end()
	bounds.mesh = im
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.78, 0.34, 0.7)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = false
	bounds.material_override = mat
	parent.add_child(bounds)


static func map_bounds(map: Dictionary) -> Dictionary:
	var size: Array = map.get("size", [140.0, 140.0])
	var sx: float = float(size[0])
	var sz: float = float(size[1])
	return {
		"min": Vector2(-sx * 0.5 + 4.0, -sz * 0.5 + 4.0),
		"max": Vector2(sx * 0.5 - 4.0, sz * 0.5 - 4.0),
		"size": Vector2(sx, sz)
	}


# --- Internals ---


static func _build_environment(parent: Node3D, map: Dictionary, bake_initial: bool = true) -> Dictionary:
	var size: Array = map.get("size", [140.0, 140.0])
	var sx: float = float(size[0])
	var sz: float = float(size[1])
	var catalog_entry: Dictionary = MapCatalogScript.builtin_map(String(map.get("id", "")))
	var asset_set: Dictionary = catalog_entry.get("asset_set", {}) as Dictionary
	var climate: String = String(catalog_entry.get("climate", "forest"))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	parent.add_child(sun)

	var env_holder := WorldEnvironment.new()
	var env := Environment.new()
	# Try HDRI sky for this climate; fall back to colored background.
	var hdri_path: String = _hdri_path_for_climate(climate)
	if hdri_path != "" and ResourceLoader.exists(hdri_path):
		var hdri: Texture2D = load(hdri_path)
		if hdri != null:
			var sky := Sky.new()
			var pano := PanoramaSkyMaterial.new()
			pano.panorama = hdri
			sky.sky_material = pano
			env.sky = sky
			env.background_mode = Environment.BG_SKY
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		else:
			env.background_mode = Environment.BG_COLOR
			env.background_color = _color_from_hex(String(asset_set.get("sky_color", "#8caed1")))
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = _color_from_hex(String(asset_set.get("sky_color", "#8caed1")))
	env.ambient_light_energy = 0.5
	env.ambient_light_color = _color_from_hex(String(asset_set.get("ambient_color", "#a7aaa8")))
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	CrownLandscapeScript.apply_lighting(sun, env, climate)
	SettingsState.register_world_sun(sun)
	env_holder.environment = env
	parent.add_child(env_holder)

	var nav_region := NavigationRegion3D.new()
	parent.add_child(nav_region)

	var ground_body := StaticBody3D.new()
	ground_body.collision_layer = 0b1
	ground_body.collision_mask = 0
	nav_region.add_child(ground_body)

	var ground_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(sx, 1.0, sz)
	ground_shape.shape = box
	ground_shape.position.y = -0.5
	ground_body.add_child(ground_shape)

	var ground_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(sx, sz)
	ground_mesh.mesh = pm
	var ground: Dictionary = map.get("ground", {})
	var ground_fallback: String = String(asset_set.get("ground_color", "#526b47"))
	var ground_tint: Color = _color_from_hex(String(ground.get("base_color", ground_fallback)))
	var ground_tex_path: String = _ground_texture_for_climate(climate)
	var ground_tex: Texture2D = null
	if not ground_tex_path.is_empty() and ResourceLoader.exists(ground_tex_path, "Texture2D"):
		ground_tex = load(ground_tex_path) as Texture2D
	ground_mesh.material_override = CrownLandscapeScript.ground_material(ground_tint, Vector2(sx, sz), climate, ground_tex)
	ground_body.add_child(ground_mesh)

	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_size = NAVMESH_CELL_SIZE
	nav_mesh.agent_radius = NAVMESH_AGENT_RADIUS
	nav_mesh.agent_height = NAVMESH_AGENT_HEIGHT
	nav_mesh.agent_max_climb = NAVMESH_AGENT_MAX_CLIMB
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 0b1
	# Scan an *explicit* group of nodes for source geometry. The default
	# ROOT_NODE_CHILDREN mode only sees children of the NavigationRegion3D
	# (we'd miss every building, which sits under the world parent). The
	# WITH_CHILDREN variant was supposed to walk a group's subtree but
	# returned 0 polygons in practice, so we add every navmesh-relevant
	# node (ground + buildings) to the group ourselves on spawn and use
	# GROUPS_EXPLICIT for a deterministic walk.
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nav_mesh.geometry_source_group_name = &"navmesh_source"
	# Ground gets tagged here; buildings tag themselves in _ready.
	if not ground_body.is_in_group(&"navmesh_source"):
		ground_body.add_to_group(&"navmesh_source")
	nav_mesh.filter_baking_aabb = AABB(Vector3(-sx * 0.5, -2, -sz * 0.5), Vector3(sx, 4, sz))
	nav_region.navigation_mesh = nav_mesh
	# Preview and standalone environment callers retain their initial
	# navigation mesh. Complete matches defer it until objects exist.
	if bake_initial:
		nav_region.bake_navigation_mesh(false)

	# Authored surface patches retain their positions, sizes and rotations.
	for patch in ground.get("patches", []):
		_spawn_ground_patch(parent, patch, climate)

	return {
		"ok": true,
		"nav_region": nav_region,
		"navigation_bakes": 1 if bake_initial else 0,
		"asset_set": asset_set.duplicate(true),
		"climate": climate,
		"map_asset_status": String(asset_set.get("source", "code_built_map_world_builder")),
		"human_keep": null,
		"ai_keep": null,
		"errors": []
	}


static func _register_players(map: Dictionary) -> void:
	GameState.reset_match()
	var multiplayer_active: bool = MultiplayerState.has_multiplayer_match()
	if multiplayer_active:
		MultiplayerState.apply_match_to_game_state()
	var human_team: int = 0
	var ai_team: int = 0
	for p in map.get("players", []):
		var team: int = int(p.get("team", 0))
		var kind_name: StringName = StringName(String(p.get("kind", "human")))
		var kind: int = GameState.HUMAN if kind_name == &"human" else GameState.AI
		var faction: StringName = _map_player_faction(p)
		if multiplayer_active:
			kind = MultiplayerState.player_kind_for_team(team)
		var gold: int = int(p.get("starting_gold", 500))
		GameState.register_player(team, kind, faction, gold)
		if multiplayer_active:
			if team == MultiplayerState.local_team:
				human_team = team
			elif team == MultiplayerState.remote_team:
				ai_team = team
		elif kind_name == &"human":
			human_team = team
		else:
			ai_team = team
	if human_team > 0:
		GameState.human_team = human_team
	if ai_team > 0:
		GameState.ai_team = ai_team


static func _spawn_cursor(map: Dictionary, gameplay: bool) -> Dictionary:
	var objects: Array = map.get("objects", [])
	var total: int = 0
	for obj: Dictionary in objects:
		var kind: String = String(obj.get("type", ""))
		if gameplay or kind not in ["building", "unit"]:
			total += maxi(1, int(obj.get("count", 1))) if kind == "unit" else 1
	return {
		"objects": objects, "gameplay": gameplay, "object_index": 0,
		"unit_index": 0, "squad_counter": 0, "squad_id": &"", "spawned": [],
		"done": 0, "total": total,
		"building_script": load("res://scripts/core/building.gd"),
		"unit_script": load("res://scripts/core/unit.gd"),
		"objective_script": load("res://scripts/maps/map_objective.gd"),
	}


static func _spawn_objects(parent: Node3D, map: Dictionary, ctx: Dictionary, gameplay: bool) -> void:
	var cursor: Dictionary = _spawn_cursor(map, gameplay)
	while int(cursor["object_index"]) < cursor["objects"].size():
		_spawn_batch(parent, ctx, cursor, 128, false)
	_batch_bone_piles(parent)
	_batch_bush_lobes(parent)
	_batch_grass(parent)


static func _spawn_batch(parent: Node3D, ctx: Dictionary, cursor: Dictionary, budget: int, freeze: bool) -> void:
	var objects: Array = cursor["objects"]
	var gameplay: bool = bool(cursor["gameplay"])
	var building_script: GDScript = cursor["building_script"]
	var unit_script: GDScript = cursor["unit_script"]
	var objective_script: GDScript = cursor["objective_script"]
	var remaining: int = budget
	while remaining > 0 and int(cursor["object_index"]) < objects.size():
		var obj: Dictionary = objects[int(cursor["object_index"])]
		var kind: String = String(obj.get("type", ""))
		if not gameplay and kind in ["building", "unit"]:
			cursor["object_index"] = int(cursor["object_index"]) + 1
			continue
		match kind:
			"building":
				var b: Node3D = building_script.new()
				b.setup(StringName(String(obj.get("id", ""))), int(obj.get("team", 0)), bool(obj.get("instant", false)))
				parent.add_child(b)
				b.global_position = _v3(obj.get("pos", [0, 0, 0]))
				b.rotation.y = deg_to_rad(float(obj.get("rot_y", 0.0)))
				if freeze:
					_freeze_initial_actor(ctx, b)
				if String(obj.get("id", "")) == "keep":
					if int(obj.get("team", 0)) == GameState.human_team:
						ctx.human_keep = b
					elif int(obj.get("team", 0)) == GameState.ai_team:
						ctx.ai_keep = b
			"unit":
				var team: int = int(obj.get("team", 0))
				var unit_id: StringName = _resolve_unit_id_for_team(StringName(String(obj.get("id", ""))), team)
				var base_pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
				var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
				var count: int = maxi(1, int(obj.get("count", 1)))
				var group_idx: int = int(obj.get("group", 0))
				var i: int = int(cursor["unit_index"])
				if i == 0:
					cursor["spawned"] = []
					cursor["squad_id"] = &""
					if bool(obj.get("squad", false)) and count > 1:
						cursor["squad_id"] = StringName("squad_t%d_%s_%d" % [team, String(unit_id), int(cursor["squad_counter"])])
						cursor["squad_counter"] = int(cursor["squad_counter"]) + 1
				var u: Node3D = unit_script.new()
				u.setup(unit_id, team)
				parent.add_child(u)
				u.global_position = _formation_offset(base_pos, i, count)
				u.rotation.y = rot_y
				if cursor["squad_id"] != &"":
					u.squad_id = cursor["squad_id"]
				if freeze:
					_freeze_initial_actor(ctx, u)
				cursor["spawned"].append(u)
				cursor["unit_index"] = i + 1
				if i + 1 < count:
					cursor["done"] = int(cursor["done"]) + 1
					remaining -= 1
					continue
				if group_idx >= 1 and group_idx <= 9 and team == GameState.human_team:
					Selection.groups[group_idx] = cursor["spawned"]
				cursor["unit_index"] = 0
				cursor["spawned"] = []
			"prop":
				_spawn_prop(parent, obj, String(ctx.get("climate", "forest")))
			"objective":
				var objective: Node3D = _spawn_objective(parent, obj, objective_script)
				if freeze:
					_freeze_initial_actor(ctx, objective)
		cursor["object_index"] = int(cursor["object_index"]) + 1
		cursor["done"] = int(cursor["done"]) + 1
		remaining -= 1


static func _spawn_objective(parent: Node3D, obj: Dictionary, objective_script: GDScript) -> Node3D:
	var objective: Node3D = objective_script.new()
	objective.setup(obj)
	parent.add_child(objective)
	return objective


static func _formation_offset(center: Vector3, idx: int, total: int) -> Vector3:
	if total <= 1:
		return center
	var ring: int = int(ceil(sqrt(float(total))))
	var step: float = 2.0
	var col: int = idx % ring
	@warning_ignore("integer_division")
	var row: int = idx / ring
	return center + Vector3(float(col) * step - float(ring - 1) * step * 0.5, 0.0, float(row) * step)


static func _resolve_unit_id_for_team(unit_id: StringName, team: int) -> StringName:
	var p = GameState.get_player(team)
	if p == null:
		return FactionDB.normalize_unit_id(unit_id)
	return _resolve_unit_id_for_faction(unit_id, FactionDB.normalize_faction_id(p.faction_id))


static func _resolve_unit_id_for_faction(unit_id: StringName, player_faction: StringName) -> StringName:
	var normalized: StringName = FactionDB.normalize_unit_id(unit_id)
	var unit_data: Dictionary = FactionDB.unit(normalized)
	if unit_data.is_empty() or player_faction == &"":
		return normalized
	if unit_data.get("faction", &"") == player_faction:
		return normalized
	var replacement: StringName = _unit_for_archetype(player_faction, unit_data.get("archetype", &""))
	return replacement if replacement != &"" else normalized


static func _map_player_faction(player_data: Dictionary) -> StringName:
	var faction: StringName = FactionDB.normalize_faction_id(StringName(String(player_data.get("faction", "dardanor"))))
	if MultiplayerState.has_multiplayer_match():
		var multiplayer_faction: StringName = MultiplayerState.faction_for_team(int(player_data.get("team", 0)))
		if multiplayer_faction != &"":
			return FactionDB.normalize_faction_id(multiplayer_faction)
		return faction
	if String(player_data.get("kind", "human")) == "human":
		if MapSession.selected_faction_gameplay != &"":
			return FactionDB.normalize_faction_id(MapSession.selected_faction_gameplay)
	elif MapSession.selected_ai_faction_gameplay != &"":
		return FactionDB.normalize_faction_id(MapSession.selected_ai_faction_gameplay)
	return faction


static func starting_art_paths(map: Dictionary) -> Array[String]:
	# Plan only art used by the initial roster and structures. Never
	# register players, consume map state, instantiate nodes or alter RNG.
	var factions: Dictionary = {}
	for player_data: Dictionary in map.get("players", []):
		factions[int(player_data.get("team", 0))] = _map_player_faction(player_data)
	var paths: Dictionary = {}
	for obj: Dictionary in map.get("objects", []):
		var faction: StringName = factions.get(int(obj.get("team", 0)), &"")
		var id := StringName(String(obj.get("id", "")))
		match String(obj.get("type", "")):
			"unit":
				var uid: StringName = _resolve_unit_id_for_faction(id, faction)
				var data: Dictionary = FactionDB.unit(uid)
				if data.is_empty() or data.get("archetype", &"") == FactionDB.ARCH_SIEGE:
					continue
				var mounted: bool = data.get("archetype", &"") == FactionDB.ARCH_CAVALRY or bool(data.get("mounted_visual", false))
				var profile: Dictionary = CrownArtScript.unit_profile(uid, mounted)
				if not profile.is_empty():
					paths[CrownArtScript.ROOT + String(profile["model"])] = true
					for gear: Dictionary in profile.get("gear", []):
						paths[CrownArtScript.ROOT + String(gear["path"])] = true
				var visual_faction: StringName = FactionDB.normalize_faction_id(data.get("faction", &""))
				if visual_faction != &"":
					paths["res://assets/factions/%s/units/%s.blend" % [visual_faction, uid]] = true
			"building":
				if faction == &"" or FactionDB.building(id).is_empty():
					continue
				var visual_id: StringName = FactionDB.base_producer_for(id)
				var art_path: String = CrownArtScript.building_path(faction, visual_id)
				if not art_path.is_empty():
					paths[art_path] = true
				paths["res://assets/factions/%s/buildings/%s.blend" % [faction, visual_id]] = true
	var result: Array[String] = []
	for path: String in paths:
		result.append(path)
	return result


static func _unit_for_archetype(faction_id: StringName, archetype: StringName) -> StringName:
	for building_id: StringName in [&"keep", &"barracks", &"archery", &"stable"]:
		for candidate: StringName in FactionDB.producer_units(faction_id, building_id):
			var data: Dictionary = FactionDB.unit(candidate)
			if data.get("archetype", &"") == archetype:
				return candidate
	return &""


static func _spawn_prop(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	var id: StringName = StringName(String(obj.get("id", "")))
	match id:
		&"tree":
			_spawn_tree(parent, obj, climate)
		&"rock":
			_spawn_rock(parent, obj, climate)
		&"ground_patch":
			_spawn_ground_patch(parent, obj, climate)
		&"ulpian_castle":
			_spawn_glb_landmark(parent, obj, "res://assets/factions/dardanor/landmarks/ulpian_castle.blend", "UlpianCastle")
		&"daorson_keep":
			_spawn_glb_landmark(parent, obj, "res://assets/factions/mirgath/landmarks/daorson_keep.blend", "DaorsonKeep")
		&"palm_tree":
			_spawn_palm_tree(parent, obj)
		&"pine_tree":
			_spawn_pine_tree(parent, obj, climate)
		&"dead_tree":
			_spawn_dead_tree(parent, obj)
		&"lava_pool":
			_spawn_lava_pool(parent, obj, climate)
		&"water_pool":
			_spawn_water_pool(parent, obj, climate)
		&"snow_patch":
			_spawn_snow_patch(parent, obj, climate)
		&"bone_pile":
			_spawn_bone_pile(parent, obj)
		&"ruins_column":
			_spawn_ruins_column(parent, obj)
		&"brass_pipe":
			_spawn_brass_pipe(parent, obj)
		&"bush":
			_spawn_bush(parent, obj, climate)
		&"cactus":
			_spawn_cactus(parent, obj)
		&"dune":
			_spawn_dune(parent, obj)
		&"totem_post":
			_spawn_totem_post(parent, obj)


static func _hdri_path_for_climate(climate: String) -> String:
	match climate:
		"desert": return "res://assets/textures/skies/desert.hdr"
		"snow", "glacial", "glacier": return "res://assets/textures/skies/snow.hdr"
		"oceanic", "temperate", "coastal": return "res://assets/textures/skies/oceanic.hdr"
		"forest": return "res://assets/textures/skies/forest.hdr"
		"marsh": return "res://assets/textures/skies/marsh.hdr"
		"ash", "volcanic": return "res://assets/textures/skies/ash.hdr"
		"alpine", "mountain": return "res://assets/textures/skies/alpine.hdr"
		"interior_wild", "lowland": return "res://assets/textures/skies/interior.hdr"
	return ""


static func _ground_texture_for_climate(climate: String) -> String:
	match climate:
		"desert": return "res://assets/textures/ground/sand.jpg"
		"snow", "glacial", "glacier": return "res://assets/textures/ground/snow.jpg"
		"oceanic", "temperate", "coastal": return "res://assets/textures/ground/grass.jpg"
		"forest": return "res://assets/textures/ground/forest.jpg"
		"marsh": return "res://assets/textures/ground/marsh.jpg"
		"ash", "volcanic": return "res://assets/textures/ground/ash.jpg"
		"alpine", "mountain": return "res://assets/textures/ground/alpine.jpg"
		"interior_wild", "lowland": return "res://assets/textures/ground/dirt.jpg"
	return "res://assets/textures/ground/grass.jpg"


static func _set_albedo(mat_target: MeshInstance3D, color: Color, roughness: float = 1.0, metallic: float = 0.0, emission: Color = Color(0, 0, 0, 0)) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission.a > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = 1.5
	mat_target.material_override = mat


static func _spawn_palm_tree(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "PalmTree"
	parent.add_child(body)
	body.add_to_group(CrownNatureVisualBudget.GROUP)
	body.global_position = pos
	body.rotation.y = rot_y
	var trunk_h: float = 4.2 * s
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.16 * s
	tm.bottom_radius = 0.26 * s
	tm.height = trunk_h
	trunk.mesh = tm
	trunk.position.y = trunk_h * 0.5
	_set_albedo(trunk, Color(0.42, 0.30, 0.18))
	body.add_child(trunk)
	# 5 fronds — flat green discs angled outward
	for i in range(5):
		var frond := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4 * s, 0.06 * s, 0.32 * s)
		frond.mesh = bm
		frond.position.y = trunk_h + 0.05
		frond.rotation.y = (TAU / 5.0) * i
		frond.rotation.z = deg_to_rad(-18.0)
		_set_albedo(frond, Color(0.30, 0.46, 0.18))
		body.add_child(frond)
	var nav := NavigationObstacle3D.new()
	nav.radius = 0.55 * s
	nav.height = trunk_h
	nav.position.y = trunk_h * 0.5
	body.add_child(nav)


static func _spawn_pine_tree(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "PineTree"
	parent.add_child(body)
	body.add_to_group(CrownNatureVisualBudget.GROUP)
	body.global_position = pos
	body.rotation.y = rot_y
	var trunk_h: float = 2.0 * s
	var art_model: Node3D = CrownArtScript.nature_model(&"pine_tree", climate, pos, s)
	if art_model != null:
		body.add_child(art_model)
	else:
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.22 * s
		tm.bottom_radius = 0.32 * s
		tm.height = trunk_h
		trunk.mesh = tm
		trunk.position.y = trunk_h * 0.5
		_set_albedo(trunk, Color(0.30, 0.20, 0.12))
		body.add_child(trunk)
		# Three stacked cones for layered pine canopy
		for i in range(3):
			var cone_layer := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05 * s
			cm.bottom_radius = (1.4 - 0.32 * i) * s
			cm.height = 1.4 * s
			cone_layer.mesh = cm
			cone_layer.position.y = trunk_h + 0.7 * s + 1.1 * s * i
			_set_albedo(cone_layer, Color(0.16, 0.30, 0.18))
			body.add_child(cone_layer)

	var nav := NavigationObstacle3D.new()
	nav.radius = 0.7 * s
	nav.height = trunk_h + 3.0 * s
	nav.position.y = (trunk_h + 3.0 * s) * 0.5
	body.add_child(nav)


static func _spawn_dead_tree(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "DeadTree"
	parent.add_child(body)
	body.add_to_group(CrownNatureVisualBudget.GROUP)
	body.global_position = pos
	body.rotation.y = rot_y
	var trunk_h: float = 3.0 * s
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.18 * s
	tm.bottom_radius = 0.32 * s
	tm.height = trunk_h
	trunk.mesh = tm
	trunk.position.y = trunk_h * 0.5
	_set_albedo(trunk, Color(0.34, 0.28, 0.22))
	body.add_child(trunk)
	# 3 bare branches as small angled cylinders
	for i in range(3):
		var branch := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.04 * s
		bm.bottom_radius = 0.10 * s
		bm.height = 1.4 * s
		branch.mesh = bm
		branch.position.y = trunk_h * 0.75
		branch.rotation.y = (TAU / 3.0) * i
		branch.rotation.z = deg_to_rad(55.0)
		_set_albedo(branch, Color(0.32, 0.26, 0.20))
		body.add_child(branch)
	var nav := NavigationObstacle3D.new()
	nav.radius = 0.5 * s
	nav.height = trunk_h
	nav.position.y = trunk_h * 0.5
	body.add_child(nav)


static func _spawn_lava_pool(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	_spawn_liquid_surface(parent, obj, climate, "LavaPool", "lava", 1.8, Color(1.0, 0.45, 0.10))


static func _spawn_water_pool(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	_spawn_liquid_surface(parent, obj, climate, "WaterPool", "water", 2.2, Color(0.20, 0.42, 0.58))


static func _spawn_liquid_surface(parent: Node3D, obj: Dictionary, climate: String, node_name: String, surface: String, radius: float, tint: Color) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0.03, 0]))
	pos.y = maxf(pos.y, 0.03)
	var s: float = float(obj.get("scale", 1.0))
	if not is_finite(s) or s <= 0.0:
		return
	var body := Node3D.new()
	body.name = node_name
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var size: Vector2 = Vector2.ONE * radius * 2.0 * s
	var pool := MeshInstance3D.new()
	pool.name = "LiquidSurface"
	var plane := PlaneMesh.new()
	plane.size = size
	pool.mesh = plane
	pool.position.y = 0.025
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.material_override = CrownLandscapeScript.surface_material(surface, tint, size, climate, true)
	body.add_child(pool)


static func _spawn_snow_patch(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0.025, 0]))
	pos.y = maxf(pos.y, 0.025)
	var s: float = float(obj.get("scale", 1.0))
	if not is_finite(s) or s <= 0.0:
		return
	var body := Node3D.new()
	body.name = "SnowPatch"
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8.0 * s, 6.0 * s)
	patch.mesh = plane
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.material_override = CrownLandscapeScript.surface_material("snow", Color(0.92, 0.95, 0.98), plane.size, climate)
	body.add_child(patch)


static func _spawn_bone_pile(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "BonePile"
	body.set_meta("static_bone_pile", true)
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = rot_y
	for i in range(5):
		var bone := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18 * s, 0.10 * s, 0.55 * s)
		bone.mesh = bm
		bone.position.x = (float(i) - 2.0) * 0.18 * s + randf_range(-0.06, 0.06) * s
		bone.position.y = 0.06 * s + randf_range(0.0, 0.08) * s
		bone.position.z = randf_range(-0.10, 0.10) * s
		bone.rotation.y = randf_range(-0.6, 0.6)
		_set_albedo(bone, Color(0.85, 0.82, 0.72))
		body.add_child(bone)


static func _spawn_ruins_column(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "RuinsColumn"
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = rot_y
	# Tall weathered cylinder, broken at top
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55 * s
	cm.bottom_radius = 0.62 * s
	cm.height = 3.6 * s
	col.mesh = cm
	col.position.y = 1.8 * s
	col.rotation.z = deg_to_rad(2.5)  # slight lean
	_set_albedo(col, Color(0.66, 0.62, 0.55))
	body.add_child(col)
	# Broken top fragment lying beside it
	var frag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.9 * s, 0.4 * s, 0.7 * s)
	frag.mesh = fm
	frag.position = Vector3(0.9 * s, 0.2 * s, 0.4 * s)
	frag.rotation.z = deg_to_rad(35.0)
	_set_albedo(frag, Color(0.62, 0.58, 0.51))
	body.add_child(frag)
	var nav := NavigationObstacle3D.new()
	nav.radius = 0.7 * s
	nav.height = 3.6 * s
	nav.position.y = 1.8 * s
	body.add_child(nav)


static func _spawn_brass_pipe(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "BrassPipe"
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = rot_y
	# Two upright supports
	for sx in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.10 * s
		pm.bottom_radius = 0.10 * s
		pm.height = 1.4 * s
		post.mesh = pm
		post.position = Vector3(sx * 1.8 * s, 0.7 * s, 0.0)
		_set_albedo(post, Color(0.36, 0.36, 0.38), 0.55, 0.6)
		body.add_child(post)
	# Horizontal brass pipe
	var pipe := MeshInstance3D.new()
	var pmm := CylinderMesh.new()
	pmm.top_radius = 0.16 * s
	pmm.bottom_radius = 0.16 * s
	pmm.height = 4.0 * s
	pipe.mesh = pmm
	pipe.position = Vector3(0.0, 1.4 * s, 0.0)
	pipe.rotation.z = deg_to_rad(90.0)
	_set_albedo(pipe, Color(0.72, 0.58, 0.28), 0.4, 0.85)
	body.add_child(pipe)
	# Steam pressure valve in the middle
	var valve := MeshInstance3D.new()
	var vm := SphereMesh.new()
	vm.radius = 0.22 * s
	vm.height = 0.44 * s
	valve.mesh = vm
	valve.position = Vector3(0.0, 1.6 * s, 0.0)
	_set_albedo(valve, Color(0.84, 0.65, 0.30), 0.35, 0.9)
	body.add_child(valve)


static func _spawn_bush(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "Bush"
	parent.add_child(body)
	body.add_to_group(CrownNatureVisualBudget.GROUP)
	body.global_position = pos
	body.rotation.y = rot_y
	for i in range(3):
		var lobe := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = (0.55 - 0.07 * i) * s
		sm.height = (0.95 - 0.10 * i) * s
		lobe.mesh = sm
		lobe.set_meta("static_bush_lobe", i)
		lobe.position = Vector3(randf_range(-0.20, 0.20) * s, (0.45 - 0.05 * i) * s, randf_range(-0.20, 0.20) * s)
		_set_albedo(lobe, Color(0.24, 0.40, 0.22))
		body.add_child(lobe)
	# Keep the original bush silhouette; an optional tuft breaks up the
	# bare ground beside it without changing object count or navigation.
	if climate in ["forest", "oceanic", "marsh", "lowland"]:
		var tuft: Node3D = CrownArtScript.nature_model(&"grass", climate, pos, s)
		if tuft != null:
			tuft.position += Vector3(0.62 * s, 0.01, 0.32 * s)
			tuft.set_meta("static_grass", true)
			body.add_child(tuft)


static func _spawn_cactus(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "Cactus"
	parent.add_child(body)
	body.add_to_group(CrownNatureVisualBudget.GROUP)
	body.global_position = pos
	body.rotation.y = rot_y
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.32 * s
	tm.bottom_radius = 0.34 * s
	tm.height = 2.4 * s
	trunk.mesh = tm
	trunk.position.y = 1.2 * s
	_set_albedo(trunk, Color(0.30, 0.46, 0.30))
	body.add_child(trunk)
	# 2 raised arms
	for off in [-1, 1]:
		var arm := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = 0.22 * s
		am.bottom_radius = 0.22 * s
		am.height = 1.0 * s
		arm.mesh = am
		arm.position = Vector3(off * 0.45 * s, 1.5 * s, 0)
		arm.rotation.z = deg_to_rad(-30.0 * off)
		_set_albedo(arm, Color(0.30, 0.46, 0.30))
		body.add_child(arm)


static func _spawn_dune(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "Dune"
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = rot_y
	var hump := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 4.0 * s
	sm.height = 1.4 * s
	hump.mesh = sm
	hump.scale = Vector3(1.2, 0.3, 0.7)
	hump.position.y = -0.5 * s
	_set_albedo(hump, Color(0.78, 0.66, 0.42))
	body.add_child(hump)


static func _spawn_totem_post(parent: Node3D, obj: Dictionary) -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	var body := Node3D.new()
	body.name = "TotemPost"
	parent.add_child(body)
	body.global_position = pos
	body.rotation.y = rot_y
	# Tall wooden post
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.16 * s
	pm.bottom_radius = 0.20 * s
	pm.height = 2.6 * s
	post.mesh = pm
	post.position.y = 1.3 * s
	_set_albedo(post, Color(0.42, 0.28, 0.16))
	body.add_child(post)
	# Three stacked totem heads (different colors)
	var head_colors := [Color(0.6, 0.3, 0.2), Color(0.78, 0.61, 0.29), Color(0.85, 0.82, 0.72)]
	for i in range(3):
		var head := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55 * s, 0.45 * s, 0.55 * s)
		head.mesh = bm
		head.position.y = 0.45 * s + 0.55 * s * i
		_set_albedo(head, head_colors[i])
		body.add_child(head)


static func _spawn_glb_landmark(parent: Node3D, obj: Dictionary, glb_path: String, node_name: String) -> void:
	var packed: PackedScene = load(glb_path)
	if packed == null:
		push_warning("%s not importable yet — open editor once to trigger import." % glb_path)
		return
	var landmark: Node3D = packed.instantiate()
	parent.add_child(landmark)
	landmark.name = node_name
	landmark.global_position = _v3(obj.get("pos", [0, 0, 0]))
	landmark.rotation.y = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var s: float = float(obj.get("scale", 1.0))
	if s != 1.0:
		landmark.scale = Vector3.ONE * s


static func _spawn_tree(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var scale: float = float(obj.get("scale", 1.0))
	spawn_tree_prop(parent, pos, rot_y, scale, false, GameState.TEAM_NEUTRAL, climate)


static func spawn_tree_prop(parent: Node3D, pos: Vector3, rot_y: float = 0.0,
		scale: float = 1.0, regrown: bool = false, team: int = 0, climate: String = "forest") -> Node3D:
	var trunk_h: float = 2.6 * scale
	var foliage_radius: float = 1.4 * scale

	var body := Node3D.new()
	body.name = "RegrownTree" if regrown else "Tree"
	parent.add_child(body)
	body.add_to_group(CrownNatureVisualBudget.GROUP)
	body.add_to_group("trees")
	if regrown:
		body.add_to_group("regrown_trees")
		body.add_to_group("tree_team_%d" % team)
		body.set_meta("id", "regrown_tree")
		body.set_meta("regrown_tree", true)
		body.set_meta("team", team)
		body.set_meta("scale", scale)
	body.global_position = pos
	body.rotation.y = rot_y

	var art_model: Node3D = CrownArtScript.nature_model(&"tree", climate, pos, scale)
	if art_model != null:
		body.add_child(art_model)
	else:
		var trunk_mesh := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.30
		tm.bottom_radius = 0.42
		tm.height = trunk_h
		trunk_mesh.mesh = tm
		trunk_mesh.position.y = trunk_h * 0.5
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.30, 0.21, 0.13)
		tmat.roughness = 1.0
		var bark_tex: Texture2D = load("res://assets/textures/props/bark.jpg") if ResourceLoader.exists("res://assets/textures/props/bark.jpg") else null
		if bark_tex != null:
			tmat.albedo_texture = bark_tex
			tmat.uv1_scale = Vector3(1.5, 1.5, 1.0)
		trunk_mesh.material_override = tmat
		body.add_child(trunk_mesh)

		var foliage := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = foliage_radius
		fm.height = foliage_radius * 1.85
		foliage.mesh = fm
		foliage.position.y = trunk_h + foliage_radius * 0.55
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(0.5, 0.7, 0.4)  # tints the leaves texture
		fmat.roughness = 1.0
		var leaves_tex: Texture2D = load("res://assets/textures/props/leaves.jpg") if ResourceLoader.exists("res://assets/textures/props/leaves.jpg") else null
		if leaves_tex != null:
			fmat.albedo_texture = leaves_tex
			fmat.uv1_scale = Vector3(2.0, 2.0, 1.0)
		else:
			fmat.albedo_color = Color(0.18, 0.42, 0.20)
		foliage.material_override = fmat
		body.add_child(foliage)

	var nav := NavigationObstacle3D.new()
	nav.radius = 0.65 * scale
	nav.height = trunk_h + foliage_radius
	nav.position.y = (trunk_h + foliage_radius) * 0.5
	nav.affect_navigation_mesh = true
	nav.avoidance_enabled = regrown
	body.add_child(nav)

	if regrown:
		var blocker := StaticBody3D.new()
		blocker.name = "TreeBlocker"
		blocker.collision_layer = TREE_BLOCKER_COLLISION_LAYER
		blocker.collision_mask = 0
		var blocker_shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = max(0.75, 0.70 * scale)
		cylinder.height = max(1.0, trunk_h)
		blocker_shape.shape = cylinder
		blocker_shape.position.y = cylinder.height * 0.5
		blocker.add_child(blocker_shape)
		body.add_child(blocker)
	return body


static func _spawn_rock(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0, 0]))
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var scale: float = float(obj.get("scale", 1.0))
	var size_xy: float = 1.2 * scale
	var size_y: float = 0.8 * scale

	var body := Node3D.new()
	body.name = "Rock"
	parent.add_child(body)
	body.add_to_group(CrownNatureVisualBudget.GROUP)
	body.global_position = pos
	body.rotation.y = rot_y

	var art_model: Node3D = CrownArtScript.nature_model(&"rock", climate, pos, scale)
	if art_model != null:
		body.add_child(art_model)
	else:
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(size_xy, size_y, size_xy * 0.85)
		mesh.mesh = bm
		mesh.position.y = size_y * 0.5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.54, 0.52)
		mat.roughness = 1.0
		var rock_tex: Texture2D = load("res://assets/textures/props/rock.jpg") if ResourceLoader.exists("res://assets/textures/props/rock.jpg") else null
		if rock_tex != null:
			mat.albedo_texture = rock_tex
			mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
		mesh.material_override = mat
		body.add_child(mesh)

	var nav := NavigationObstacle3D.new()
	nav.radius = max(size_xy * 0.55, 0.6)
	nav.height = max(size_y, 0.8)
	nav.position.y = size_y * 0.5
	nav.affect_navigation_mesh = true
	nav.avoidance_enabled = false
	body.add_child(nav)


static func _spawn_ground_patch(parent: Node3D, obj: Dictionary, climate: String = "forest") -> void:
	var pos: Vector3 = _v3(obj.get("pos", [0, 0.02, 0]))
	pos.y = maxf(pos.y, 0.02)
	var size_value: Variant = obj.get("size", [8.0, 8.0])
	if not size_value is Array or size_value.size() < 2:
		return
	var size := Vector2(float(size_value[0]), float(size_value[1]))
	if not size.is_finite() or minf(size.x, size.y) <= 0.0:
		return
	var rot_y: float = deg_to_rad(float(obj.get("rot_y", 0.0)))
	var color: Color = _color_from_hex(String(obj.get("color", "#5b6f48")))
	var surface: String = String(obj.get("surface", "ground"))
	var patch := MeshInstance3D.new()
	patch.name = "GroundPatch"
	var plane := PlaneMesh.new()
	plane.size = size
	patch.mesh = plane
	patch.rotation.y = rot_y
	patch.position = pos
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.material_override = CrownLandscapeScript.surface_material(surface, color, size, climate)
	patch.set_meta("surface", surface)
	parent.add_child(patch)


static func _map_size_from(map: Dictionary) -> Vector2:
	var size: Array = map.get("size", [140.0, 140.0])
	return Vector2(float(size[0]) if size.size() > 0 else 140.0,
		float(size[1]) if size.size() > 1 else 140.0)


static func _all_descendants(root: Node) -> Array:
	var out: Array = []
	if root == null:
		return out
	for c in root.get_children():
		out.append(c)
		out.append_array(_all_descendants(c))
	return out


static func _v3(arr: Variant) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


static func _color_from_hex(hex: String) -> Color:
	if hex.is_empty():
		return Color(0.32, 0.42, 0.28)
	return Color.html(hex) if Color.html_is_valid(hex) else Color(0.32, 0.42, 0.28)


# Only static, visual-only bone piles are eligible. Keep the authored
# roots and RNG-generated transforms; leave trees, rocks and shaders alone.
static func _batch_bone_piles(parent: Node3D) -> void:
	var buckets: Dictionary = {}
	for child: Node in parent.get_children():
		if not child is Node3D or not child.has_meta("static_bone_pile"):
			continue
		for part: Node in child.get_children():
			if not part is MeshInstance3D or not part.mesh is BoxMesh or not part.visible:
				continue
			var point: Vector3 = parent.to_local(part.global_position)
			var cell := Vector2i(floori(point.x / 24.0), floori(point.z / 24.0))
			if not buckets.has(cell):
				buckets[cell] = []
			buckets[cell].append(part)
	for cell: Vector2i in buckets:
		var parts: Array = buckets[cell]
		if parts.size() < 5:
			continue
		var batch := MultiMeshInstance3D.new()
		batch.name = "BoneBatch"
		batch.position = Vector3(float(cell.x) * 24.0, 0.0, float(cell.y) * 24.0)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		multimesh.mesh = mesh
		multimesh.instance_count = parts.size()
		batch.multimesh = multimesh
		batch.material_override = parts[0].material_override
		batch.cast_shadow = parts[0].cast_shadow
		parent.add_child(batch)
		for i: int in range(parts.size()):
			var part: MeshInstance3D = parts[i]
			var local: Transform3D = batch.global_transform.affine_inverse() * part.global_transform
			local.basis = local.basis * Basis.from_scale((part.mesh as BoxMesh).size)
			multimesh.set_instance_transform(i, local)
			part.free()


# Each lobe profile retains its original radius/height ratio and sphere
# tessellation. Imported grass remains independent until its materials
# and shadow behaviour can be verified.
static func _batch_bush_lobes(parent: Node3D) -> void:
	var buckets: Dictionary = {}
	for child: Node in parent.get_children():
		if not child is Node3D or not child.is_in_group(CrownNatureVisualBudget.GROUP):
			continue
		for part: Node in child.get_children():
			if not part is MeshInstance3D or not part.has_meta("static_bush_lobe") or not part.mesh is SphereMesh or not part.visible:
				continue
			var point: Vector3 = parent.to_local(part.global_position)
			var cell := Vector2i(floori(point.x / 24.0), floori(point.z / 24.0))
			var key := Vector3i(cell.x, cell.y, int(part.get_meta("static_bush_lobe")))
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(part)
	for key: Vector3i in buckets:
		var parts: Array = buckets[key]
		if parts.size() < 3:
			continue
		var first: MeshInstance3D = parts[0]
		var source := first.mesh as SphereMesh
		var radius: float = source.radius
		var height: float = source.height
		if radius <= 0.0 or height <= 0.0:
			continue
		var batch := MultiMeshInstance3D.new()
		batch.name = "BushBatch"
		batch.position = Vector3(float(key.x) * 24.0 + 12.0, 0.0, float(key.y) * 24.0 + 12.0)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = source
		multimesh.instance_count = parts.size()
		batch.multimesh = multimesh
		batch.material_override = first.material_override
		batch.cast_shadow = first.cast_shadow
		parent.add_child(batch)
		batch.add_to_group(CrownNatureVisualBudget.GROUP)
		for i: int in range(parts.size()):
			var part: MeshInstance3D = parts[i]
			var sphere := part.mesh as SphereMesh
			var local: Transform3D = batch.global_transform.affine_inverse() * part.global_transform
			local.basis = local.basis * Basis.from_scale(Vector3(sphere.radius / radius, sphere.height / height, sphere.radius / radius))
			multimesh.set_instance_transform(i, local)
			part.free()


# Imported grass is eligible only when its actual mesh and material
# resources match. Never batch animated, skinned or overridden surfaces.
static func _batch_grass(parent: Node3D) -> void:
	var buckets: Dictionary = {}
	for bush: Node in parent.get_children():
		if not bush is Node3D or not bush.is_in_group(CrownNatureVisualBudget.GROUP):
			continue
		for tuft: Node in bush.get_children():
			if not tuft.has_meta("static_grass") or not tuft is Node3D:
				continue
			for part: Node in _all_descendants(tuft):
				if not part is MeshInstance3D or not part.is_visible_in_tree():
					continue
				var mesh_node := part as MeshInstance3D
				if mesh_node.mesh == null or mesh_node.skin != null or mesh_node.get_blend_shape_count() > 0 or mesh_node.material_overlay != null:
					continue
				if mesh_node.get_child_count() > 0 or mesh_node.transparency != 0.0:
					continue
				var compatible: bool = true
				for surface: int in range(mesh_node.mesh.get_surface_count()):
					if mesh_node.get_surface_override_material(surface) != null:
						compatible = false
					var material: Material = mesh_node.material_override if mesh_node.material_override != null else mesh_node.mesh.surface_get_material(surface)
					if not material is StandardMaterial3D or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						compatible = false
				if not compatible:
					continue
				var point: Vector3 = parent.to_local(mesh_node.global_position)
				var cell := Vector2i(floori(point.x / 24.0), floori(point.z / 24.0))
				var key: Array = [cell, mesh_node.mesh.get_instance_id(), mesh_node.material_override.get_instance_id() if mesh_node.material_override != null else 0, mesh_node.cast_shadow, mesh_node.layers, mesh_node.gi_mode]
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(mesh_node)
	for key: Array in buckets:
		var parts: Array = buckets[key]
		if parts.size() < 3:
			continue
		var first: MeshInstance3D = parts[0]
		var cell: Vector2i = key[0]
		var batch := MultiMeshInstance3D.new()
		batch.name = "GrassBatch"
		batch.position = Vector3(float(cell.x) * 24.0 + 12.0, 0.0, float(cell.y) * 24.0 + 12.0)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = first.mesh
		multi.instance_count = parts.size()
		batch.multimesh = multi
		batch.material_override = first.material_override
		batch.cast_shadow = first.cast_shadow
		batch.layers = first.layers
		batch.gi_mode = first.gi_mode
		parent.add_child(batch)
		batch.add_to_group(CrownNatureVisualBudget.GROUP)
		for i: int in range(parts.size()):
			var part: MeshInstance3D = parts[i]
			multi.set_instance_transform(i, batch.global_transform.affine_inverse() * part.global_transform)
			part.free()
