extends RefCounted
## Live local military roster. Selection and control-group operations
## affect only the local player's existing units.

const CATEGORIES: Array[StringName] = [&"all", &"idle", &"melee", &"ranged", &"cavalry", &"hero", &"siege"]
const LABELS: Array[String] = ["All combat units", "Idle combat units", "Infantry", "Archers", "Cavalry", "Heroes", "Siege machines"]


static func roster(player: Player, category: StringName) -> Array[Unit]:
	var result: Array[Unit] = []
	if player == null or not CATEGORIES.has(category):
		return result
	for node in player.units:
		if not is_instance_valid(node) or not node is Unit or node.dead or node.team != player.team or node.can_build() or not node.can_attack():
			continue
		var unit: Unit = node
		if category == &"all" or (category == &"idle" and unit.state == Unit.STATE_IDLE) or unit.get_archetype() == category:
			result.append(unit)
	return result


static func selected_local() -> Array[Unit]:
	var result: Array[Unit] = []
	for node in Selection.units:
		if is_instance_valid(node) and node is Unit and not node.dead and node.team == GameState.human_team:
			result.append(node)
	return result
