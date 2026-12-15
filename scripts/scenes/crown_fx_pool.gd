extends RefCounted
## Scene-owned idle cache for purely cosmetic Node3D effects.
## Active budget groups contain only visible, in-use effects. The
## parent owns every cached node, so changing scenes frees the pool.
const Budget = preload("res://scripts/ui/crown_visual_budget.gd")
const IDLE_META := &"crown_fx_idle"
const ALLOCATIONS_META := &"crown_fx_allocations"
const REUSES_META := &"crown_fx_reuses"
const MAX_IDLE_PER_KIND := 32


static func idle_limit(kind: StringName) -> int:
	return mini(MAX_IDLE_PER_KIND, maxi(1, floori(float(Budget.cap_for(kind)) * 0.5)))


static func acquire(parent: Node, kind: StringName, factory: Callable, model_variant: StringName = &"") -> Node3D:
	var pools: Dictionary = parent.get_meta(IDLE_META, {})
	var idle: Array = pools.get(kind, [])
	var node: Node3D = null
	# Different wreck models can share one budget without exchanging
	# their geometry. Preserve unmatched idle entries and the common cap.
	for i: int in range(idle.size() - 1, -1, -1):
		var candidate: Variant = idle[i]
		if not is_instance_valid(candidate) or not candidate is Node3D or candidate.get_parent() != parent or candidate.is_queued_for_deletion():
			idle.remove_at(i)
			continue
		if candidate.get_meta(&"crown_fx_variant", &"") != model_variant:
			continue
		node = candidate
		idle.remove_at(i)
		break
	pools[kind] = idle
	parent.set_meta(IDLE_META, pools)
	if node == null:
		node = factory.call() as Node3D
		if node == null:
			return null
		node.set_meta(&"crown_fx_variant", model_variant)
		parent.add_child(node)
		parent.set_meta(ALLOCATIONS_META, int(parent.get_meta(ALLOCATIONS_META, 0)) + 1)
	else:
		parent.set_meta(REUSES_META, int(parent.get_meta(REUSES_META, 0)) + 1)
	node.transform = Transform3D.IDENTITY
	node.show()
	Budget.track_effect(node, kind)
	return node


static func release(node: Node3D, kind: StringName) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return
	var group := StringName(Budget.GROUP_PREFIX + String(kind))
	# Releasing an already idle node cannot add it to the cache twice.
	if not node.is_in_group(group):
		return
	node.remove_from_group(group)
	node.hide()
	var parent: Node = node.get_parent()
	if not is_instance_valid(parent) or parent.is_queued_for_deletion() or not parent.is_inside_tree():
		node.queue_free()
		return
	var pools: Dictionary = parent.get_meta(IDLE_META, {})
	var idle: Array = pools.get(kind, [])
	if idle.size() >= idle_limit(kind):
		node.queue_free()
		return
	idle.append(node)
	pools[kind] = idle
	parent.set_meta(IDLE_META, pools)
