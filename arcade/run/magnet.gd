extends "res://arcade/run/controller.gd"
## Capture dans le rayon de l’aimant et distribution aux pilotes.


func attract(kind: String) -> void:
	var run := current_run()
	var effect := run.bonuses.record_impact("spell_" + kind, MAGNET_SECONDS)
	effect.items = []
	# La répartition et les départs des objets persistent avec le vortex en sauvegarde.
	effect.magnet_next = 0
	sweep(effect)


func sweep(effect: Dictionary) -> void:
	var run := current_run()
	var driver = run.world_driver()
	var charged: bool = effect.type == "spell_super_magnet"
	var before: int = effect.items.size()
	var pickups: Array[Dictionary] = []
	# Figer le cercle et les positions avant de distribuer les bonus. Un warp
	# aspiré peut déplacer le lanceur pendant cette même activation.
	effect.x = road_x(run.road_z) + run.lane_x * LANE_WIDTH
	effect.z = run.road_z
	for item: Dictionary in driver._objects:
		if item.get("collected", false) or item.has("impact") or item.has("flight"):
			continue
		var pickup := is_pickup(item.type)
		if not pickup and (not charged or (run.boss != null and run.boss.pickup_footprints.has(item.type))):
			continue
		if not _magnet_capture(effect, item, driver.road_z + item.z):
			continue
		item.collected = true
		if pickup:
			pickups.append({"object": item, "motion": effect.items.back()})
	if charged:
		var vehicles: Array[Dictionary] = driver._traffic.vehicles
		for i in range(vehicles.size() - 1, -1, -1):
			var car := vehicles[i]
			if not car.has("impact") and _magnet_capture(effect, car, driver.road_z + car.z):
				vehicles.remove_at(i)
	if effect.items.size() == before:
		return
	driver.contacts.prune()
	# Alterner les joueurs en commençant par le lanceur, sans écraser un sort,
	# ni détourner une scie réservée. Les effets automatiques restent immédiats.
	var players := run.contact_drivers()
	for capture in pickups:
		var item: Dictionary = capture.object
		for offset in players.size():
			var index: int = (effect.magnet_next + offset) % players.size()
			var recipient = players[index]
			if item.get("spell_owner", recipient.player_index) != recipient.player_index:
				continue
			if item.get("egg_reward", item.type) in SPELLS and recipient.spell_queue.size() >= recipient.spell_capacity():
				continue
			capture.motion.recipient = recipient.player_index
			recipient.contacts.encounter(item)
			effect.magnet_next = (index + 1) % players.size()
			break


func _magnet_capture(effect: Dictionary, item: Dictionary, z: float) -> bool:
	var run := current_run()
	if absf(z - effect.z) > MAGNET_RADIUS:
		return false
	var x: float = road_x(z) + item.lane * LANE_WIDTH
	if Vector2(x - effect.x, z - effect.z).length_squared() > MAGNET_RADIUS * MAGNET_RADIUS:
		return false
	effect.items.append({"type": item.type, "x": x, "z": z, "height": item.get("height", 0.0), "start": run.time})
	return true
