extends RefCounted
## Read-only, local-team economy report. Never issues a simulation command.
const SAMPLE_WINDOW := 10.0
const SAMPLE_INTERVAL := 1.0


static func record_sample(samples: Array[Dictionary], seconds: float, received: int) -> void:
	if not is_finite(seconds) or seconds < 0.0 or received < 0:
		return
	if not samples.is_empty():
		var last: Dictionary = samples[-1]
		if seconds < float(last.time) or received < int(last.received):
			samples.clear()
		elif seconds - float(last.time) < SAMPLE_INTERVAL:
			return
	samples.append({"time": seconds, "received": received})
	# Retain the closest sample to the start of the sliding window.
	while samples.size() > 2 and float(samples[1].time) <= seconds - SAMPLE_WINDOW:
		samples.pop_front()


static func received_rate(samples: Array[Dictionary]) -> float:
	if samples.size() < 2:
		return -1.0
	var elapsed: float = float(samples[-1].time) - float(samples[0].time)
	if elapsed < SAMPLE_INTERVAL:
		return -1.0
	return maxf(0.0, float(int(samples[-1].received) - int(samples[0].received)) / elapsed)


static func worker_task(worker: Unit) -> String:
	match worker.state:
		Unit.STATE_IDLE:
			return "Idle"
		Unit.STATE_HARVEST:
			return "Assigned to collection" if worker.is_harvesting() else "Awaiting source"
		Unit.STATE_BUILD:
			return "Constructing"
		Unit.STATE_REPAIR:
			return "Repairing"
		Unit.STATE_MOVE:
			return "Moving"
		Unit.STATE_ATTACK, Unit.STATE_ATTACK_MOVE:
			return "Combat"
		_:
			return "Other"


static func idle_workers(player: Player) -> Array[Unit]:
	var result: Array[Unit] = []
	if player == null:
		return result
	for node in player.units:
		if is_instance_valid(node) and node is Unit and not node.dead and node.team == player.team and node.can_build() and node.state == Unit.STATE_IDLE:
			result.append(node)
	return result


static func queue_description(ids: Array[StringName]) -> String:
	if ids.is_empty():
		return "No units queued"
	var parts: Array[String] = []
	var previous: StringName = &""
	var count: int = 0
	for id: StringName in ids:
		if id == previous:
			count += 1
			continue
		if count > 0:
			parts.append(_unit_name(previous) + (" x%d" % count if count > 1 else ""))
		previous = id
		count = 1
	if count > 0:
		parts.append(_unit_name(previous) + (" x%d" % count if count > 1 else ""))
	return ", ".join(parts)


static func _unit_name(id: StringName) -> String:
	return String(FactionDB.unit(id).get("display_name", String(id)))


static func snapshot(player: Player) -> Dictionary:
	var report: Dictionary = {
		"gold": 0, "received": 0, "workers": 0, "idle": 0,
		"harvesting": 0, "building": 0, "repairing": 0, "other": 0, "cargo": 0,
		"capacity": 0, "occupied": 0, "potential": 0.0, "queued": 0,
		"active_queues": 0, "sources": [], "producers": [],
	}
	if player == null:
		return report
	report.gold = player.gold
	report.received = int(GameState.match_stats_for_team(player.team).get("resources_gathered", 0))
	for node in player.units:
		if not is_instance_valid(node) or not node is Unit or node.dead or node.team != player.team or not node.can_build():
			continue
		var worker: Unit = node
		report.workers += 1
		report.cargo += worker.harvest_cargo()
		if worker.is_harvesting():
			report.harvesting += 1
		else:
			match worker.state:
				Unit.STATE_IDLE:
					report.idle += 1
				Unit.STATE_BUILD:
					report.building += 1
				Unit.STATE_REPAIR:
					report.repairing += 1
				_:
					report.other += 1
	for node in player.buildings:
		if not is_instance_valid(node) or not node is Building or node.dead or node.team != player.team:
			continue
		var building: Building = node
		var title: String = String(building.data.get("display_name", building.get_building_id()))
		if building.is_economy():
			var capacity: int = building.harvest_worker_capacity()
			var active: int = building.active_harvester_count() if building.is_harvest_source() else 0
			var rate: float = building.harvest_gold_per_second()
			var detail: String
			if building.under_construction:
				detail = "Under construction | %.1fs of build work left" % maxf(0.0, building.build_time_left)
			else:
				report.capacity += capacity
				report.occupied += active
				report.potential += rate * active
				detail = "%d/%d assigned | %.1f gold/s per worker while collecting" % [active, capacity, rate]
			report.sources.append({"building": building, "title": title, "detail": detail})
		elif building.is_keep() or building.is_producer():
			var detail: String
			var size: int = building.queue.size()
			report.queued += size
			if building.under_construction:
				detail = "Under construction | %.1fs of build work left" % maxf(0.0, building.build_time_left)
			elif building.upgrading_producer:
				detail = "Upgrading | %.1fs of upgrade work left" % maxf(0.0, building.producer_upgrade_left)
			elif building.researching_tech:
				detail = "Researching | %.1fs of research work left" % maxf(0.0, building.tech_research_left)
			elif size > 0:
				report.active_queues += 1
				detail = "%d/8 queued | Next: %s (%.1fs of training work)" % [size, _unit_name(building.queue[0]), maxf(0.0, building.current_train_left)]
			else:
				detail = "Idle | 0/8 queued"
			report.producers.append({"building": building, "title": title, "detail": detail, "queue": queue_description(building.queue)})
	return report
