extends RefCounted
## Fixed, reproducible workloads. Counts always refer to TOTAL initial units.
const COUNTS: Array[int] = [50, 100, 200, 400]
const MODES: Array[StringName] = [&"march", &"battle", &"sustained"]
const HALF_X := 72.0
const HALF_Z := 48.0
const COLUMNS := 20
const SPACING := 2.6
const SPAWN_BATCH := 20
const WARMUP_SECONDS := 3.0
const MEASURE_SECONDS := 20.0
const MEASURE_DURATIONS: Array[int] = [20, 60, 120]
const CHECKPOINT_SECONDS := 10.0
const REINFORCEMENT_INTERVAL := 0.25 # simulation seconds
const REINFORCEMENT_BATCH := 8
const REINFORCEMENT_CLEARANCE := 1.6
const CAMERA_POSITION := Vector3(0, 86, 70)
const BLUE: Array[StringName] = [&"footguard", &"footguard", &"footguard", &"longbow_marshal", &"lance_knight"]
const RED: Array[StringName] = [&"pit_reaver", &"pit_reaver", &"pit_reaver", &"bone_slinger", &"tusker_rider"]


static func valid(count: int, mode: StringName) -> bool:
	return COUNTS.has(count) and MODES.has(mode)


static func entries(count: int, mode: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not valid(count, mode):
		return result
	@warning_ignore("integer_division")
	var half: int = count / 2
	for side: int in range(2):
		var direction: float = -1.0 if side == 0 else 1.0
		var team: int = 2 if side == 1 and mode != &"march" else 1
		var roster: Array[StringName] = RED if team == 2 else BLUE
		for i: int in range(half):
			@warning_ignore("integer_division")
			var row: int = i / COLUMNS
			var width: int = mini(COLUMNS, half - row * COLUMNS)
			var z: float = (float(i % COLUMNS) - float(width - 1) * 0.5) * SPACING
			var x: float = direction * (18.0 + float(row) * SPACING)
			result.append({
				"id": roster[i % roster.size()],
				"team": team,
				"start": Vector3(x, 0, z),
				"goal": Vector3(-direction * 12.0 if mode == &"sustained" else -x, 0, z),
				"yaw": PI * 0.5 if side == 0 else -PI * 0.5,
			})
	return result


static func world_data() -> Dictionary:
	# A small central grove forces some routes around physical tree
	# blockers. The same world is used for every count and both modes.
	var objects: Array[Dictionary] = []
	for z: float in [-34.0, -31.0, -28.0, 28.0, 31.0, 34.0]:
		objects.append({"type": "prop", "id": "tree", "pos": [0.0, 0.0, z], "scale": 1.2})
	for z: float in [-8.0, -5.0, 5.0, 8.0]:
		objects.append({"type": "prop", "id": "tree", "pos": [0.0, 0.0, z], "scale": 1.0})
	for x: float in [-50.0, -25.0, 25.0, 50.0]:
		for z: float in [-39.0, 39.0]:
			objects.append({"type": "prop", "id": "rock", "pos": [x, 0.0, z], "scale": 1.5})
	return {"id": "crown_benchmark", "size": [HALF_X * 2.0, HALF_Z * 2.0],
		"ground": {"base_color": "#647c4e"}, "objects": objects}
