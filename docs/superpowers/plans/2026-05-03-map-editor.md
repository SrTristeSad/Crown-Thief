# Map Editor V1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an in-game map editor that creates, saves, loads, validates, and playtests custom flat skirmish maps.

**Architecture:** Introduce a map data layer first, then make both the runtime match and editor use that same data. Keep V1 conservative: flat square terrain, placed props, starting units, starting buildings, player starts, metadata, validation, save/load, and playtest. Defer height sculpting, texture painting, asset import, campaigns, and scripting until after editor output reliably drives actual matches.

**Tech Stack:** Godot 4.6.2, GDScript, code-built UI/scenes, JSON map files via `FileAccess` and `JSON`, headless Godot probes, no external dependencies.

---

## Product Definition

V1 map editor must support:

- Create a new flat skirmish map with map name, id, size, and starting gold.
- Place, select, move, rotate, duplicate, and delete objects.
- Object types:
  - player starts for Kingdom/human and Horde/AI,
  - starting buildings,
  - starting units,
  - blocking/decorative props: tree, rock, ground patch.
- Validate the map before save/playtest:
  - map id/name are valid,
  - size is within supported bounds,
  - exactly one human player and one AI player,
  - each playable team has a keep,
  - object ids exist in `FactionDB`,
  - positions are inside map bounds,
  - building footprints do not overlap,
  - keeps have a clear radius around them.
- Save custom maps to `user://maps/*.json`.
- Load custom maps from `user://maps/*.json`.
- Ship one built-in map equivalent to the current procedural map.
- Start a skirmish from a selected map.
- Playtest the current editor map without leaving the app permanently.

Out of V1:

- Heightmap terrain sculpting.
- Multiple terrain textures or path-cost painting.
- Custom imported art assets.
- Neutral creeps, scripted events, campaign objectives.
- Multiplayer map packaging.
- Undo history beyond a single delete/move safety checkpoint unless cheap.

## Current Project Context

Important existing files:

- `scripts/scenes/game_setup.gd` currently builds the whole match in code: terrain, navmesh, terrain scatter, camera, overlay, starting bases, and AI.
- `scripts/input/placement_ghost.gd` already knows building footprints and valid placement rules for live matches.
- `scripts/core/building.gd` and `scripts/core/unit.gd` instantiate all gameplay actors in code and already support team ids, HP, selection, and runtime behavior.
- `scripts/globals/faction_db.gd` is the authoritative source for valid unit/building/faction ids.
- `scripts/globals/game_state.gd` owns current players, human/AI teams, match lifecycle, and resources.
- `scripts/scenes/main_menu.gd` is code-built and currently has only Start/Quit.
- `scripts/camera/rts_camera.gd` can be reused in the editor with wider zoom bounds.
- `scripts/ui/minimap.gd` already projects map bounds and live units/buildings.

Current limitation:

- There is no map file format. The current map exists only as constants and spawn calls inside `game_setup.gd`.

Implementation strategy:

- Extract current world composition into JSON.
- Build a loader that can recreate current behavior from JSON.
- Add editor tools that manipulate the same data shape.
- Keep renderer/model code in existing `Unit` and `Building`; do not create special editor-only meshes except previews/gizmos.

## Map File Format

Use JSON for V1 because it is readable, easy to diff, and can be saved to `user://` without Godot resource import steps.

Built-in map:

- `res://maps/forest_crossing.json`

User maps:

- `user://maps/<map_id>.json`

Schema version:

```json
{
  "schema_version": 1,
  "id": "forest_crossing",
  "display_name": "Forest Crossing",
  "size": [140.0, 140.0],
  "seed": 1337,
  "ground": {
    "base_color": "#526b47",
    "patches": [
      {"color": "#435c38", "pos": [10.0, 0.02, -12.0], "size": [9.0, 9.0], "rot_y": 32.0}
    ]
  },
  "players": [
    {"team": 1, "kind": "human", "faction": "kingdom", "starting_gold": 500, "start": [-46.0, 0.0, 46.0]},
    {"team": 2, "kind": "ai", "faction": "horde", "starting_gold": 500, "start": [46.0, 0.0, -46.0]}
  ],
  "objects": [
    {"type": "building", "id": "keep", "team": 1, "pos": [-46.0, 0.0, 46.0], "rot_y": 0.0, "instant": true},
    {"type": "building", "id": "farm", "team": 1, "pos": [-38.0, 0.0, 44.0], "rot_y": 0.0, "instant": true},
    {"type": "unit", "id": "builder", "team": 1, "pos": [-42.0, 0.0, 42.0], "rot_y": 0.0},
    {"type": "prop", "id": "tree", "pos": [10.0, 0.0, -18.0], "rot_y": 0.0, "scale": 1.0, "blocking": true},
    {"type": "prop", "id": "rock", "pos": [15.0, 0.0, -20.0], "rot_y": 45.0, "scale": 1.0, "blocking": true}
  ]
}
```

Coordinate convention:

- JSON position arrays are `[x, y, z]`.
- V1 terrain is flat, so editor-created gameplay objects should save `y = 0.0`.
- Ground patches may use small positive `y` such as `0.02`.
- `size` is `[world_x, world_z]`.

Supported prop ids:

- `tree`
- `rock`
- `ground_patch`

## File Structure Plan

Create:

- `maps/forest_crossing.json` - built-in map matching current default skirmish layout.
- `scripts/maps/map_data.gd` - schema constants, default map dictionary factory, parsing helpers, validation helpers.
- `scripts/maps/map_registry.gd` - list built-in/user maps, read/write JSON, ensure `user://maps`, sanitize ids.
- `scripts/maps/map_world_builder.gd` - builds terrain, nav region, props, players, units, buildings from map data.
- `scripts/globals/map_session.gd` - autoload for selected map path/source and temporary playtest data.
- `scripts/editor/map_editor_state.gd` - pure data model for editor object list, selection id, dirty flag, and operations.
- `scripts/editor/map_editor.gd` - root `Node3D` for editor scene; owns camera, world preview, controller, UI.
- `scripts/editor/map_editor_ui.gd` - code-built editor panels: toolbar, palette, inspector, status bar.
- `scripts/editor/map_editor_controller.gd` - mouse picking, grid snap, placement preview, move/rotate/delete commands.
- `scripts/editor/map_editor_preview.gd` - non-gameplay preview factory for props/buildings/units while editing.
- `scenes/map_editor.tscn` - editor entry scene.
- `scripts/tests/map_data_probe.gd`
- `scenes/tests/map_data_probe.tscn`
- `scripts/tests/map_registry_probe.gd`
- `scenes/tests/map_registry_probe.tscn`
- `scripts/tests/map_world_builder_probe.gd`
- `scenes/tests/map_world_builder_probe.tscn`
- `scripts/tests/map_editor_state_probe.gd`
- `scenes/tests/map_editor_state_probe.tscn`
- `scripts/tests/map_editor_scene_probe.gd`
- `scenes/tests/map_editor_scene_probe.tscn`

Modify:

- `project.godot` - add `MapSession` autoload.
- `scripts/scenes/game_setup.gd` - replace hardcoded map/base scatter with `MapWorldBuilder`.
- `scripts/scenes/main_menu.gd` - add Start Skirmish, Map Editor, and eventually map selection.
- `scripts/ui/minimap.gd` - accept explicit map bounds when the loaded map size differs from camera defaults.
- `scripts/input/placement_ghost.gd` - read build radius from map/session later if needed; for V1 keep current behavior unless a custom map makes it wrong.
- `CONSTRUCT.md` - document map format, editor controls, and verification commands.

Do not modify:

- `scripts/core/unit.gd` except if editor preview exposes a real runtime bug.
- `scripts/core/building.gd` except if map loading reveals a construction/instant setup issue.
- `scripts/globals/faction_db.gd` except to add editor display metadata if absolutely needed.

## Global Verification

Run after every task:

```bash
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --scene res://scenes/game.tscn --quit-after 240
.bin/godot --headless --path . --scene res://scenes/main_menu.tscn --quit-after 60
```

Existing acceptable navmesh warnings:

- `Property agent_height is ceiled to cell_height voxel units and loses precision.`
- `Property agent_max_climb is floored to cell_height voxel units and loses precision.`

Commit identity rule:

- This workspace may not currently be a git repository. If `git status --short` fails, skip commit steps.
- If commits are used, author as `flakerimi`, never Codex.
- Do not add co-author trailers.

Before any commit:

```bash
git config user.name flakerimi
git status --short
```

Use commit commands only in a real git repository:

```bash
git -c user.name=flakerimi commit -m "message"
```

## Task 1: Map Data Schema and Validation

**Files:**
- Create: `scripts/maps/map_data.gd`
- Create: `scripts/tests/map_data_probe.gd`
- Create: `scenes/tests/map_data_probe.tscn`

- [ ] **Step 1: Write the failing map data probe**

Create `scripts/tests/map_data_probe.gd` as a node probe with `_ready()` running assertions and quitting.

Core assertions:

```gdscript
extends Node

var _failed := false

func _ready() -> void:
	var MapData := load("res://scripts/maps/map_data.gd")
	_expect(MapData.SCHEMA_VERSION == 1, "schema version is 1")

	var m: Dictionary = MapData.create_empty("test_map", "Test Map", Vector2(140, 140))
	_expect(m.id == "test_map", "map id saved")
	_expect(m.display_name == "Test Map", "display name saved")
	_expect(m.size == [140.0, 140.0], "size saved as x/z array")

	var result: Dictionary = MapData.validate(m)
	_expect(result.ok == false, "empty map fails validation")
	_expect(result.errors.size() > 0, "validation returns errors")

	m.players = [
		{"team": 1, "kind": "human", "faction": "kingdom", "starting_gold": 500, "start": [-46.0, 0.0, 46.0]},
		{"team": 2, "kind": "ai", "faction": "horde", "starting_gold": 500, "start": [46.0, 0.0, -46.0]}
	]
	m.objects = [
		{"type": "building", "id": "keep", "team": 1, "pos": [-46.0, 0.0, 46.0], "rot_y": 0.0, "instant": true},
		{"type": "building", "id": "keep", "team": 2, "pos": [46.0, 0.0, -46.0], "rot_y": 0.0, "instant": true}
	]
	result = MapData.validate(m)
	_expect(result.ok == true, "valid two-team map passes")

	print("[PASS] map data probe")
	get_tree().quit(0 if not _failed else 1)

func _expect(value: bool, message: String) -> void:
	if not value:
		_failed = true
		push_error("[FAIL] " + message)
```

- [ ] **Step 2: Add the runner scene**

Create `scenes/tests/map_data_probe.tscn`:

```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/tests/map_data_probe.gd" id="1"]

[node name="MapDataProbe" type="Node"]
script = ExtResource("1")
```

- [ ] **Step 3: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_data_probe.tscn
```

Expected: fail because `scripts/maps/map_data.gd` does not exist.

- [ ] **Step 4: Implement map data helpers**

Create `scripts/maps/map_data.gd`.

Minimal implementation shape:

```gdscript
extends RefCounted
class_name MapData

const SCHEMA_VERSION := 1
const MIN_MAP_SIZE := 80.0
const MAX_MAP_SIZE := 220.0
const KEEP_CLEAR_RADIUS := 18.0
const PROP_IDS := [&"tree", &"rock", &"ground_patch"]

static func create_empty(id: String, display_name: String, size: Vector2) -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"id": id,
		"display_name": display_name,
		"size": [float(size.x), float(size.y)],
		"seed": 0,
		"ground": {"base_color": "#526b47", "patches": []},
		"players": [],
		"objects": []
	}

static func validate(map: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	_validate_required(map, errors)
	_validate_size(map, errors)
	_validate_players(map, errors)
	_validate_objects(map, errors)
	_validate_keeps(map, errors)
	_validate_building_overlaps(map, errors)
	return {"ok": errors.is_empty(), "errors": errors}
```

Implement private static helpers in the same file:

- `_validate_required(map, errors)`
- `_validate_size(map, errors)`
- `_validate_players(map, errors)`
- `_validate_objects(map, errors)`
- `_validate_keeps(map, errors)`
- `_validate_building_overlaps(map, errors)`
- `_pos_inside_bounds(pos, size)`
- `_building_rect(object)`

Use `FactionDB.unit()` and `FactionDB.building()` to validate ids.

- [ ] **Step 5: Run it green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_data_probe.tscn
.bin/godot --headless --check-only --path . --quit
```

Expected: `[PASS] map data probe`, parse exits `0`.

- [ ] **Step 6: Optional commit**

Only if this is a git repository:

```bash
git add scripts/maps/map_data.gd scripts/tests/map_data_probe.gd scenes/tests/map_data_probe.tscn
git -c user.name=flakerimi commit -m "feat: add map data validation"
```

## Task 2: Map Registry and JSON Save/Load

**Files:**
- Create: `scripts/maps/map_registry.gd`
- Create: `scripts/tests/map_registry_probe.gd`
- Create: `scenes/tests/map_registry_probe.tscn`

- [ ] **Step 1: Write failing registry probe**

Assertions:

```gdscript
var MapData := load("res://scripts/maps/map_data.gd")
var MapRegistry := load("res://scripts/maps/map_registry.gd")

var map: Dictionary = MapData.create_empty("probe_map", "Probe Map", Vector2(120, 120))
map.players = [
	{"team": 1, "kind": "human", "faction": "kingdom", "starting_gold": 500, "start": [-35.0, 0.0, 35.0]},
	{"team": 2, "kind": "ai", "faction": "horde", "starting_gold": 500, "start": [35.0, 0.0, -35.0]}
]
map.objects = [
	{"type": "building", "id": "keep", "team": 1, "pos": [-35.0, 0.0, 35.0], "rot_y": 0.0, "instant": true},
	{"type": "building", "id": "keep", "team": 2, "pos": [35.0, 0.0, -35.0], "rot_y": 0.0, "instant": true}
]

var save_result: Dictionary = MapRegistry.save_user_map(map)
_expect(save_result.ok, "save succeeds")

var loaded_result: Dictionary = MapRegistry.load_user_map("probe_map")
_expect(loaded_result.ok, "load succeeds")
_expect(loaded_result.map.id == "probe_map", "loaded map id matches")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_registry_probe.tscn
```

Expected: fail because registry does not exist.

- [ ] **Step 3: Implement registry**

Create `scripts/maps/map_registry.gd`.

Required public API:

```gdscript
extends RefCounted
class_name MapRegistry

const USER_MAP_DIR := "user://maps"
const BUILTIN_MAP_DIR := "res://maps"

static func sanitize_id(raw: String) -> String
static func user_map_path(id: String) -> String
static func ensure_user_dir() -> void
static func save_user_map(map: Dictionary) -> Dictionary
static func load_user_map(id: String) -> Dictionary
static func load_map_path(path: String) -> Dictionary
static func list_user_maps() -> Array[Dictionary]
static func list_builtin_maps() -> Array[Dictionary]
```

Return shape:

```gdscript
{"ok": true, "map": map, "path": path, "errors": []}
{"ok": false, "map": {}, "path": path, "errors": ["message"]}
```

Implementation rules:

- Use `DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_MAP_DIR))` or `DirAccess.open("user://")` plus `make_dir_recursive`.
- Use `FileAccess.open(path, FileAccess.WRITE)` and `JSON.stringify(map, "\t")`.
- On load, parse with `JSON.parse_string(text)`.
- Validate with `MapData.validate(map)` before saving and after loading.
- `sanitize_id()` lowercases, replaces spaces with underscores, and removes characters except `a-z`, `0-9`, and `_`.

- [ ] **Step 4: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_registry_probe.tscn
.bin/godot --headless --check-only --path . --quit
```

Expected: registry probe passes and a test JSON is written under `user://maps`.

- [ ] **Step 5: Optional commit**

```bash
git add scripts/maps/map_registry.gd scripts/tests/map_registry_probe.gd scenes/tests/map_registry_probe.tscn
git -c user.name=flakerimi commit -m "feat: add map registry save load"
```

## Task 3: Built-In Default Map File

**Files:**
- Create: `maps/forest_crossing.json`
- Modify: `scripts/maps/map_data.gd`
- Modify: `scripts/tests/map_data_probe.gd`

- [ ] **Step 1: Add failing default map load assertion**

Extend `map_data_probe` or `map_registry_probe`:

```gdscript
var built_in: Dictionary = MapRegistry.load_map_path("res://maps/forest_crossing.json")
_expect(built_in.ok, "built-in map loads")
_expect(built_in.map.id == "forest_crossing", "built-in map id")
_expect(MapData.validate(built_in.map).ok, "built-in map validates")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_registry_probe.tscn
```

Expected: fail because the file does not exist.

- [ ] **Step 3: Create the built-in map**

Create `maps/forest_crossing.json` using the current map facts:

- size `140 x 140`,
- human start `[-46, 0, 46]`,
- AI start `[46, 0, -46]`,
- human keep plus two farms,
- AI keep plus two farms,
- human builder,
- AI laborer,
- forest belt/tree/rock objects approximating the current procedural scatter.

For V1, do not attempt to reproduce every random prop exactly. Use around 40 to 70 hand/listed props so the map has lanes and clear bases.

- [ ] **Step 4: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_registry_probe.tscn
.bin/godot --headless --check-only --path . --quit
```

Expected: built-in map validates.

- [ ] **Step 5: Optional commit**

```bash
git add maps/forest_crossing.json scripts/tests/map_registry_probe.gd scripts/maps/map_data.gd
git -c user.name=flakerimi commit -m "feat: add built in skirmish map"
```

## Task 4: Runtime Map World Builder

**Files:**
- Create: `scripts/maps/map_world_builder.gd`
- Create: `scripts/tests/map_world_builder_probe.gd`
- Create: `scenes/tests/map_world_builder_probe.tscn`
- Modify: `scripts/scenes/game_setup.gd`

- [ ] **Step 1: Write failing world builder probe**

The probe should create a root `Node3D`, load `forest_crossing`, call the builder, wait one frame, and assert:

```gdscript
_expect(root.get_node_or_null("NavigationRegion3D") != null, "nav region created")
_expect(get_tree().get_nodes_in_group("buildings").size() >= 4, "buildings spawned")
_expect(get_tree().get_nodes_in_group("units").size() >= 2, "starting units spawned")
_expect(get_tree().get_nodes_in_group("keep_team_1").size() == 1, "human keep exists")
_expect(get_tree().get_nodes_in_group("keep_team_2").size() == 1, "ai keep exists")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_world_builder_probe.tscn
```

Expected: fail because `MapWorldBuilder` does not exist.

- [ ] **Step 3: Implement `MapWorldBuilder`**

Create `scripts/maps/map_world_builder.gd`.

Public API:

```gdscript
extends RefCounted
class_name MapWorldBuilder

static func build_match_world(parent: Node3D, map: Dictionary) -> Dictionary
static func build_editor_preview_world(parent: Node3D, map: Dictionary) -> Dictionary
static func map_bounds(map: Dictionary) -> Dictionary
```

Returned build context:

```gdscript
{
	"ok": true,
	"nav_region": nav_region,
	"human_keep": human_keep,
	"ai_keep": ai_keep,
	"errors": []
}
```

Implementation responsibilities:

- Build sun, ambient, ground body, ground mesh, and nav region from `map.size`.
- Use the same navmesh setup values from current `game_setup.gd`.
- Spawn ground patches from `map.ground.patches`.
- Spawn props from `objects` where `type == "prop"`.
- Spawn buildings from `objects` where `type == "building"` using `Building.new()` and `setup(id, team, instant)`.
- Spawn units from `objects` where `type == "unit"` using `Unit.new()` and `setup(id, team)`.
- Register players from `map.players` in `GameState`.
- Return keep references so `game_setup.gd` can wire AI.

Keep prop factory private in this file for V1:

```gdscript
static func _spawn_tree(parent: Node3D, object: Dictionary) -> void
static func _spawn_rock(parent: Node3D, object: Dictionary) -> void
static func _spawn_ground_patch(parent: Node3D, object: Dictionary) -> void
```

- [ ] **Step 4: Move world creation out of `game_setup.gd`**

Modify `scripts/scenes/game_setup.gd`:

- Remove direct calls to `_build_environment()`, `_scatter_terrain()`, and `_build_starting_bases()`.
- Load selected map from `MapSession` if present; otherwise load `res://maps/forest_crossing.json`.
- Call `MapWorldBuilder.build_match_world(self, map)`.
- Keep `_build_camera()`, `_build_overlay()`, and `_build_ai()`.
- Set camera bounds from `MapWorldBuilder.map_bounds(map)`.
- Preserve `set_meta("ai_keep", ai_keep)` behavior for `AIController`.

Expected shape:

```gdscript
var MapRegistry := load("res://scripts/maps/map_registry.gd")
var MapWorldBuilder := load("res://scripts/maps/map_world_builder.gd")
var map_result: Dictionary = MapRegistry.load_map_path("res://maps/forest_crossing.json")
var context: Dictionary = MapWorldBuilder.build_match_world(self, map_result.map)
set_meta("ai_keep", context.ai_keep)
```

- [ ] **Step 5: Run green and compare runtime**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_world_builder_probe.tscn
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --scene res://scenes/game.tscn --quit-after 240
```

Expected:

- probe passes,
- game scene boots,
- existing navmesh precision warnings are acceptable,
- no missing keep/player errors.

- [ ] **Step 6: Optional commit**

```bash
git add scripts/maps/map_world_builder.gd scripts/scenes/game_setup.gd scripts/tests/map_world_builder_probe.gd scenes/tests/map_world_builder_probe.tscn
git -c user.name=flakerimi commit -m "feat: load skirmish world from map data"
```

## Task 5: Map Session Autoload and Menu Entry

**Files:**
- Create: `scripts/globals/map_session.gd`
- Modify: `project.godot`
- Modify: `scripts/scenes/main_menu.gd`
- Modify: `scripts/scenes/game_setup.gd`
- Create: `scripts/tests/map_session_probe.gd`
- Create: `scenes/tests/map_session_probe.tscn`

- [ ] **Step 1: Write failing session probe**

Assert:

```gdscript
MapSession.clear()
_expect(not MapSession.has_selected_map(), "starts empty")
MapSession.select_builtin("res://maps/forest_crossing.json")
_expect(MapSession.has_selected_map(), "selected built-in map")
_expect(MapSession.selected_map_path == "res://maps/forest_crossing.json", "path saved")
MapSession.clear()
_expect(not MapSession.has_selected_map(), "clear works")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_session_probe.tscn
```

Expected: fail because autoload does not exist.

- [ ] **Step 3: Implement `MapSession`**

Create `scripts/globals/map_session.gd`:

```gdscript
extends Node

var selected_map_path: String = ""
var selected_user_map_id: String = ""
var playtest_map: Dictionary = {}
var return_to_editor_after_playtest: bool = false

func clear() -> void:
	selected_map_path = ""
	selected_user_map_id = ""
	playtest_map = {}
	return_to_editor_after_playtest = false

func has_selected_map() -> bool:
	return selected_map_path != "" or not playtest_map.is_empty()

func select_builtin(path: String) -> void:
	selected_map_path = path
	selected_user_map_id = ""
	playtest_map = {}

func select_user_map(id: String) -> void:
	selected_user_map_id = id
	selected_map_path = ""
	playtest_map = {}

func set_playtest_map(map: Dictionary) -> void:
	playtest_map = map.duplicate(true)
	return_to_editor_after_playtest = true
	selected_map_path = ""
	selected_user_map_id = ""
```

Add to `project.godot` autoloads:

```ini
MapSession="*res://scripts/globals/map_session.gd"
```

- [ ] **Step 4: Wire game setup**

Modify `game_setup.gd` map selection:

- If `MapSession.playtest_map` is not empty, use it.
- Else if `MapSession.selected_user_map_id` is set, load from `MapRegistry.load_user_map`.
- Else if `MapSession.selected_map_path` is set, load from that path.
- Else default to `res://maps/forest_crossing.json`.

- [ ] **Step 5: Add main menu buttons**

Modify `scripts/scenes/main_menu.gd`:

- Rename Start to `Start Skirmish`.
- Add `Map Editor`.
- Add `Custom Maps` only if the list flow is implemented in Task 11; otherwise defer and use default map for Start.
- `Map Editor` changes scene to `res://scenes/map_editor.tscn` after Task 7 exists. Until then, keep the button disabled or add it in Task 7.

- [ ] **Step 6: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_session_probe.tscn
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --scene res://scenes/main_menu.tscn --quit-after 60
.bin/godot --headless --path . --scene res://scenes/game.tscn --quit-after 240
```

- [ ] **Step 7: Optional commit**

```bash
git add project.godot scripts/globals/map_session.gd scripts/scenes/main_menu.gd scripts/scenes/game_setup.gd scripts/tests/map_session_probe.gd scenes/tests/map_session_probe.tscn
git -c user.name=flakerimi commit -m "feat: add map session selection"
```

## Task 6: Pure Editor State Model

**Files:**
- Create: `scripts/editor/map_editor_state.gd`
- Create: `scripts/tests/map_editor_state_probe.gd`
- Create: `scenes/tests/map_editor_state_probe.tscn`

- [ ] **Step 1: Write failing editor state probe**

Core assertions:

```gdscript
var State := load("res://scripts/editor/map_editor_state.gd")
var state = State.new()
state.new_map("editor_probe", "Editor Probe", Vector2(120, 120))

var id: int = state.add_object({
	"type": "building",
	"id": "keep",
	"team": 1,
	"pos": [-35.0, 0.0, 35.0],
	"rot_y": 0.0,
	"instant": true
})

_expect(id > 0, "object gets editor id")
_expect(state.selected_object_id == id, "new object selected")

state.move_selected(Vector3(-30, 0, 30))
_expect(state.get_selected_object().pos == [-30.0, 0.0, 30.0], "move selected")

state.rotate_selected(90.0)
_expect(float(state.get_selected_object().rot_y) == 90.0, "rotate selected")

state.delete_selected()
_expect(state.objects().is_empty(), "delete selected")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_state_probe.tscn
```

Expected: fail because state model does not exist.

- [ ] **Step 3: Implement state model**

Create `scripts/editor/map_editor_state.gd`.

Public API:

```gdscript
extends RefCounted
class_name MapEditorState

signal changed
signal selection_changed
signal dirty_changed(dirty: bool)

var map: Dictionary = {}
var selected_object_id: int = -1
var dirty: bool = false

func new_map(id: String, display_name: String, size: Vector2) -> void
func load_map(p_map: Dictionary) -> void
func export_map() -> Dictionary
func add_object(object: Dictionary) -> int
func update_object(editor_id: int, patch: Dictionary) -> void
func delete_object(editor_id: int) -> void
func delete_selected() -> void
func select_object(editor_id: int) -> void
func clear_selection() -> void
func get_selected_object() -> Dictionary
func objects() -> Array
func move_selected(pos: Vector3) -> void
func rotate_selected(rot_y: float) -> void
func duplicate_selected(offset: Vector3 = Vector3(2, 0, 2)) -> int
func validate() -> Dictionary
```

Implementation detail:

- Store editor-only ids as `"_editor_id"` inside object dictionaries.
- Remove `"_editor_id"` in `export_map()`.
- Emit `changed` after mutations.
- Keep `dirty` false after `new_map()` and `load_map()`, true after object edits.

- [ ] **Step 4: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_state_probe.tscn
.bin/godot --headless --check-only --path . --quit
```

- [ ] **Step 5: Optional commit**

```bash
git add scripts/editor/map_editor_state.gd scripts/tests/map_editor_state_probe.gd scenes/tests/map_editor_state_probe.tscn
git -c user.name=flakerimi commit -m "feat: add map editor state model"
```

## Task 7: Editor Scene Shell

**Files:**
- Create: `scenes/map_editor.tscn`
- Create: `scripts/editor/map_editor.gd`
- Create: `scripts/editor/map_editor_ui.gd`
- Create: `scripts/tests/map_editor_scene_probe.gd`
- Create: `scenes/tests/map_editor_scene_probe.tscn`
- Modify: `scripts/scenes/main_menu.gd`

- [ ] **Step 1: Write failing editor scene probe**

Assert scene boot and node structure:

```gdscript
var scene := load("res://scenes/map_editor.tscn").instantiate()
add_child(scene)
await get_tree().process_frame

_expect(scene.get_node_or_null("CameraRig") != null, "camera rig exists")
_expect(scene.get_node_or_null("EditorUI") != null, "editor ui exists")
_expect(scene.has_method("new_map"), "new_map API exists")
_expect(scene.has_method("load_map"), "load_map API exists")
_expect(scene.has_method("save_current_map"), "save API exists")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_scene_probe.tscn
```

Expected: fail because editor scene does not exist.

- [ ] **Step 3: Create editor scene**

Create `scenes/map_editor.tscn`:

```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/editor/map_editor.gd" id="1"]

[node name="MapEditor" type="Node3D"]
script = ExtResource("1")
```

- [ ] **Step 4: Implement editor root**

`scripts/editor/map_editor.gd` responsibilities:

- create `MapEditorState`,
- load default empty map or existing `MapSession` map,
- build preview terrain using `MapWorldBuilder.build_editor_preview_world`,
- create `RTSCamera` with map bounds,
- create `MapEditorUI` in a `CanvasLayer`,
- expose:

```gdscript
func new_map(id: String, display_name: String, size: Vector2) -> void
func load_map(map: Dictionary) -> void
func save_current_map() -> Dictionary
func playtest_current_map() -> void
```

- [ ] **Step 5: Implement UI shell**

`scripts/editor/map_editor_ui.gd` should create:

- top toolbar,
- left palette,
- right inspector,
- bottom status bar.

V1 toolbar buttons:

- `New`
- `Open`
- `Save`
- `Playtest`
- `Back`

Signals:

```gdscript
signal new_pressed
signal open_pressed
signal save_pressed
signal playtest_pressed
signal back_pressed
signal palette_item_selected(kind: StringName, id: StringName)
signal delete_pressed
signal duplicate_pressed
signal rotate_pressed(amount: float)
```

For this task, buttons may call signals but palette actions can be placeholders.

- [ ] **Step 6: Wire main menu**

Add an enabled `Map Editor` button to `scripts/scenes/main_menu.gd`:

```gdscript
func _on_editor() -> void:
	get_tree().change_scene_to_file("res://scenes/map_editor.tscn")
```

- [ ] **Step 7: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_scene_probe.tscn
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --scene res://scenes/map_editor.tscn --quit-after 120
.bin/godot --headless --path . --scene res://scenes/main_menu.tscn --quit-after 60
```

- [ ] **Step 8: Optional commit**

```bash
git add scenes/map_editor.tscn scripts/editor/map_editor.gd scripts/editor/map_editor_ui.gd scripts/scenes/main_menu.gd scripts/tests/map_editor_scene_probe.gd scenes/tests/map_editor_scene_probe.tscn
git -c user.name=flakerimi commit -m "feat: add map editor scene shell"
```

## Task 8: Editor Preview Factory and Palette Placement

**Files:**
- Create: `scripts/editor/map_editor_preview.gd`
- Create: `scripts/editor/map_editor_controller.gd`
- Create: `scripts/tests/map_editor_controller_probe.gd`
- Create: `scenes/tests/map_editor_controller_probe.tscn`
- Modify: `scripts/editor/map_editor.gd`
- Modify: `scripts/editor/map_editor_ui.gd`

- [ ] **Step 1: Write failing controller probe**

Probe pure placement math without requiring mouse input:

```gdscript
var Controller := load("res://scripts/editor/map_editor_controller.gd")
var c = Controller.new()
c.grid_size = 1.0
_expect(c.snap_world_pos(Vector3(1.25, 0, -2.62)) == Vector3(1.0, 0.0, -3.0), "snap rounds to grid")
_expect(c.object_from_palette(&"building", &"farm", 1, Vector3(4, 0, 6)).type == "building", "building palette object")
_expect(c.object_from_palette(&"unit", &"footman", 1, Vector3(4, 0, 6)).type == "unit", "unit palette object")
_expect(c.object_from_palette(&"prop", &"tree", 0, Vector3(4, 0, 6)).id == "tree", "prop palette object")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_controller_probe.tscn
```

- [ ] **Step 3: Implement preview factory**

`scripts/editor/map_editor_preview.gd` should create editor-only nodes:

```gdscript
extends RefCounted
class_name MapEditorPreview

static func create_preview(object: Dictionary) -> Node3D
static func apply_selection_visual(node: Node3D, selected: bool) -> void
static func set_invalid_visual(node: Node3D, invalid: bool) -> void
```

Rules:

- For buildings, instantiate `Building` only in a non-gameplay preview mode if that is cheap. Prefer simple `MeshInstance3D` boxes with footprint labels for V1 editor responsiveness.
- For units, use small capsule/box preview matching team color.
- For props, use the same simple geometry as `MapWorldBuilder`.
- Add metadata to preview nodes:

```gdscript
node.set_meta("editor_id", editor_id)
node.set_meta("object_type", object.type)
```

- [ ] **Step 4: Implement controller helpers**

`scripts/editor/map_editor_controller.gd` should be a `Node` that can:

- raycast ground using editor camera,
- track current palette item,
- create a placement preview,
- add object to `MapEditorState` on click,
- select existing preview nodes on click,
- drag selected object on grid,
- rotate selected object with keyboard or UI,
- delete/duplicate selected object.

Public pure helpers:

```gdscript
func snap_world_pos(pos: Vector3) -> Vector3
func object_from_palette(kind: StringName, id: StringName, team: int, pos: Vector3) -> Dictionary
```

V1 keyboard shortcuts:

- `Delete` removes selection.
- `R` rotates selected object or preview by 90 degrees.
- `D` duplicates selected object.
- `Esc` clears palette placement or selection.

- [ ] **Step 5: Wire palette**

Update `map_editor_ui.gd` palette groups:

- Players:
  - Kingdom Start
  - Horde Start
- Buildings:
  - Keep, Farm, Mine, Barracks, Archery, Stable, Tower
- Units:
  - Kingdom Builder, Footman, Longbowman, Knight, Captain
  - Horde Laborer, Pikeman, Crossbow Goblin, Warg Rider, Warlord
- Props:
  - Tree, Rock, Ground Patch

Update inspector to show selected object:

- type,
- id,
- team,
- x/z position,
- rotation,
- delete/duplicate/rotate buttons.

- [ ] **Step 6: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_controller_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_scene_probe.tscn
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --scene res://scenes/map_editor.tscn --quit-after 120
```

- [ ] **Step 7: Optional commit**

```bash
git add scripts/editor/map_editor_preview.gd scripts/editor/map_editor_controller.gd scripts/editor/map_editor.gd scripts/editor/map_editor_ui.gd scripts/tests/map_editor_controller_probe.gd scenes/tests/map_editor_controller_probe.tscn
git -c user.name=flakerimi commit -m "feat: add editor placement tools"
```

## Task 9: Save, Open, Validation UI, and Dirty State

**Files:**
- Modify: `scripts/editor/map_editor.gd`
- Modify: `scripts/editor/map_editor_ui.gd`
- Modify: `scripts/editor/map_editor_state.gd`
- Modify: `scripts/maps/map_registry.gd`
- Create: `scripts/tests/map_editor_save_probe.gd`
- Create: `scenes/tests/map_editor_save_probe.tscn`

- [ ] **Step 1: Write failing save probe**

Instantiate editor state, save through registry, reload:

```gdscript
var state := MapEditorState.new()
state.new_map("save_probe", "Save Probe", Vector2(120, 120))
state.map.players = [
	{"team": 1, "kind": "human", "faction": "kingdom", "starting_gold": 500, "start": [-35.0, 0.0, 35.0]},
	{"team": 2, "kind": "ai", "faction": "horde", "starting_gold": 500, "start": [35.0, 0.0, -35.0]}
]
state.add_object({"type": "building", "id": "keep", "team": 1, "pos": [-35.0, 0.0, 35.0], "rot_y": 0.0, "instant": true})
state.add_object({"type": "building", "id": "keep", "team": 2, "pos": [35.0, 0.0, -35.0], "rot_y": 0.0, "instant": true})

var result: Dictionary = MapRegistry.save_user_map(state.export_map())
_expect(result.ok, "editor map saves")
var loaded: Dictionary = MapRegistry.load_user_map("save_probe")
_expect(loaded.ok, "saved map reloads")
```

- [ ] **Step 2: Run it red or confirm missing UI flow**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_save_probe.tscn
```

- [ ] **Step 3: Implement validation status**

`map_editor_ui.gd` should expose:

```gdscript
func set_validation(result: Dictionary) -> void
func set_dirty(value: bool) -> void
func set_map_title(display_name: String, id: String) -> void
func set_available_maps(maps: Array[Dictionary]) -> void
```

Status bar behavior:

- valid map: muted green status text,
- invalid map: red status text with first validation error,
- dirty map: add `*` to title.

- [ ] **Step 4: Implement save/open**

`map_editor.gd`:

- `save_current_map()` validates state export.
- If invalid, do not save; update UI with errors.
- If valid, call `MapRegistry.save_user_map`.
- After save, clear dirty flag.
- `open_user_map(id)` loads via `MapRegistry.load_user_map`, updates state and preview world.
- UI `Open` can initially load the first listed user map if no modal exists; add a simple list panel if time allows.

- [ ] **Step 5: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_save_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_scene_probe.tscn
.bin/godot --headless --check-only --path . --quit
```

- [ ] **Step 6: Optional commit**

```bash
git add scripts/editor/map_editor.gd scripts/editor/map_editor_ui.gd scripts/editor/map_editor_state.gd scripts/maps/map_registry.gd scripts/tests/map_editor_save_probe.gd scenes/tests/map_editor_save_probe.tscn
git -c user.name=flakerimi commit -m "feat: add editor save open validation"
```

## Task 10: Playtest Current Map

**Files:**
- Modify: `scripts/editor/map_editor.gd`
- Modify: `scripts/scenes/game_setup.gd`
- Modify: `scripts/globals/map_session.gd`
- Create: `scripts/tests/map_playtest_probe.gd`
- Create: `scenes/tests/map_playtest_probe.tscn`

- [ ] **Step 1: Write failing playtest probe**

Build a valid map dictionary, set it on `MapSession`, instantiate game scene, and assert the custom keep positions:

```gdscript
MapSession.set_playtest_map(custom_map)
var game := load("res://scenes/game.tscn").instantiate()
add_child(game)
await get_tree().process_frame
await get_tree().process_frame

var keeps := get_tree().get_nodes_in_group("keeps")
_expect(keeps.size() == 2, "playtest keeps spawned")
_expect(_has_keep_near(Vector3(-30, 0, 30)), "human custom keep position")
_expect(_has_keep_near(Vector3(30, 0, -30)), "ai custom keep position")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_playtest_probe.tscn
```

- [ ] **Step 3: Implement playtest**

`map_editor.gd`:

```gdscript
func playtest_current_map() -> void:
	var exported := _state.export_map()
	var validation: Dictionary = MapData.validate(exported)
	if not validation.ok:
		_ui.set_validation(validation)
		return
	MapSession.set_playtest_map(exported)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
```

`game_setup.gd`:

- Prefer `MapSession.playtest_map`.
- Do not save playtest map unless user clicked Save.

After match end:

- If `MapSession.return_to_editor_after_playtest` is true, the pause/end UI should offer `Back to Editor`. If end UI is not ready, `Esc` menu can handle this later.

- [ ] **Step 4: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/map_playtest_probe.tscn
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --scene res://scenes/game.tscn --quit-after 240
```

- [ ] **Step 5: Optional commit**

```bash
git add scripts/editor/map_editor.gd scripts/scenes/game_setup.gd scripts/globals/map_session.gd scripts/tests/map_playtest_probe.gd scenes/tests/map_playtest_probe.tscn
git -c user.name=flakerimi commit -m "feat: playtest editor maps"
```

## Task 11: Custom Map Selection From Menu

**Files:**
- Modify: `scripts/scenes/main_menu.gd`
- Modify: `scripts/globals/map_session.gd`
- Modify: `scripts/maps/map_registry.gd`
- Create: `scripts/tests/main_menu_maps_probe.gd`
- Create: `scenes/tests/main_menu_maps_probe.tscn`

- [ ] **Step 1: Write failing menu maps probe**

Instantiate main menu and assert map buttons/list methods exist:

```gdscript
var menu := load("res://scenes/main_menu.tscn").instantiate()
add_child(menu)
await get_tree().process_frame
_expect(menu.has_method("_refresh_map_list"), "menu can refresh maps")
_expect(menu.has_method("_start_selected_map"), "menu can start selected map")
```

- [ ] **Step 2: Run it red**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/main_menu_maps_probe.tscn
```

- [ ] **Step 3: Implement map list**

Main menu should show:

- selected map label,
- previous/next map buttons,
- `Start Skirmish`,
- `Map Editor`.

Map list source:

```gdscript
var maps: Array[Dictionary] = []
maps.append_array(MapRegistry.list_builtin_maps())
maps.append_array(MapRegistry.list_user_maps())
```

Each list item:

```gdscript
{
	"id": "forest_crossing",
	"display_name": "Forest Crossing",
	"path": "res://maps/forest_crossing.json",
	"source": "builtin"
}
```

When starting:

- source `builtin`: `MapSession.select_builtin(item.path)`,
- source `user`: `MapSession.select_user_map(item.id)`,
- then `change_scene_to_file("res://scenes/game.tscn")`.

- [ ] **Step 4: Run green**

Run:

```bash
.bin/godot --headless --path . --scene res://scenes/tests/main_menu_maps_probe.tscn
.bin/godot --headless --path . --scene res://scenes/main_menu.tscn --quit-after 60
.bin/godot --headless --path . --scene res://scenes/game.tscn --quit-after 240
```

- [ ] **Step 5: Optional commit**

```bash
git add scripts/scenes/main_menu.gd scripts/globals/map_session.gd scripts/maps/map_registry.gd scripts/tests/main_menu_maps_probe.gd scenes/tests/main_menu_maps_probe.tscn
git -c user.name=flakerimi commit -m "feat: select custom maps from menu"
```

## Task 12: Editor Polish and Guardrails

**Files:**
- Modify: `scripts/editor/map_editor.gd`
- Modify: `scripts/editor/map_editor_ui.gd`
- Modify: `scripts/editor/map_editor_controller.gd`
- Modify: `scripts/ui/minimap.gd`
- Modify: `CONSTRUCT.md`

- [ ] **Step 1: Add editor guardrails**

Required behavior:

- saving invalid map is blocked,
- playtest invalid map is blocked,
- selected object inspector updates after drag/rotate,
- delete clears selection,
- duplicate selects the duplicate,
- `Esc` cancels current placement before going back,
- `Back` warns or blocks if dirty until saved/discarded.

- [ ] **Step 2: Add grid and bounds visuals**

In editor root or preview:

- draw map border as a thin rectangle at ground level,
- draw a subtle grid every 5 world units,
- tint out-of-bounds preview red,
- tint overlapping building preview red.

Use simple `MeshInstance3D`/`ImmediateMesh` if available. Keep it cheap and static.

- [ ] **Step 3: Reuse minimap where useful**

Either:

- add editor minimap with static object markers, or
- keep minimap out of V1 editor if UI gets too crowded.

If added, modify `scripts/ui/minimap.gd`:

```gdscript
func setup_bounds(bounds_min: Vector2, bounds_max: Vector2) -> void
```

Keep existing runtime `setup(camera_rig)` behavior intact.

- [ ] **Step 4: Update docs**

Update `CONSTRUCT.md` with:

- map JSON schema,
- map editor controls,
- save location,
- built-in/user map distinction,
- validation rules,
- playtest flow,
- probe commands.

- [ ] **Step 5: Final verification**

Run:

```bash
.bin/godot --headless --check-only --path . --quit
.bin/godot --headless --path . --scene res://scenes/tests/map_data_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_registry_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_world_builder_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_state_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_editor_scene_probe.tscn
.bin/godot --headless --path . --scene res://scenes/tests/map_playtest_probe.tscn
.bin/godot --headless --path . --scene res://scenes/main_menu.tscn --quit-after 60
.bin/godot --headless --path . --scene res://scenes/map_editor.tscn --quit-after 120
.bin/godot --headless --path . --scene res://scenes/game.tscn --quit-after 240
```

- [ ] **Step 6: Optional commit**

```bash
git add CONSTRUCT.md scripts/editor scripts/ui/minimap.gd
git -c user.name=flakerimi commit -m "polish: finish map editor v1 guardrails"
```

## Execution Order

Implement in this order:

1. Map data validation.
2. Registry save/load.
3. Built-in default map.
4. Runtime map world builder.
5. Map session and menu entry.
6. Pure editor state.
7. Editor scene shell.
8. Placement tools and previews.
9. Save/open/validation UI.
10. Playtest.
11. Custom map selection from menu.
12. Polish and docs.

Do not build the editor UI first. If `game_setup.gd` still ignores map files, editor save output has no real value.

## Risks and Decisions

- JSON instead of `.tres`: chosen because user maps need to be saved under `user://` and inspected easily. Convert to resources later only if map data becomes complex.
- Flat maps only: chosen because current navigation and placement assume a flat `y = 0` ground plane.
- Props as map objects: chosen because current procedural scatter cannot be edited after generation.
- Built-in map as JSON: required so default skirmish and custom skirmishes use the same path.
- Editor previews separate from gameplay actors: reduces accidental `GameState` registration while editing.
- Validation before save/playtest: keeps invalid custom maps from crashing runtime setup.

## Done Criteria

Map editor V1 is done when:

- Main menu can open the editor.
- Editor can create a new map.
- Editor can place starts, buildings, units, trees, rocks, and ground patches.
- Editor can select/move/rotate/delete/duplicate placed objects.
- Editor can save to `user://maps`.
- Editor can load saved user maps.
- Main menu can start a skirmish from a custom map.
- Editor can playtest the current unsaved map.
- Invalid maps show clear validation errors and cannot be saved/playtested.
- Game scene boots from the built-in JSON map with behavior matching the current default skirmish.
- All map/editor probes pass.
