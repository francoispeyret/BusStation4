extends RefCounted
## Sorts de durée limitée. Chaque lanceur possède son horloge, même en coop.

const Road := preload("res://arcade/road.gd")
const Attack := preload("res://arcade/attack_spell.gd")
const Hen := preload("res://arcade/hen_spell.gd")
const GIGA := "giga_eagle"
const ULTRAS := ["ultra_ram", "ultra_moth", "ultra_butterfly", "ultra_turtle",
	"ultra_cat", "ultra_rabbit", "ultra_fennec", "ultra_whale"]
const KINDS := ULTRAS + [Hen.MEGA, GIGA]
const SECONDS := {"ultra_ram": 4.0, "ultra_moth": 10.0, "ultra_butterfly": 10.0,
	"ultra_turtle": 6.0, "ultra_cat": 6.0, "ultra_rabbit": 10.0, "ultra_fennec": 5.0,
	"ultra_whale": 3.0, Hen.MEGA: Hen.SECONDS, GIGA: 5.0}
const CAT_FLIGHT := 0.30
const CAT_INTERVAL := 0.38
const THUNDER_INTERVAL := 0.55
const WHALE_METRES := 150.0


static func begin(player, kind: String) -> Dictionary:
	var effect := {"kind": kind, "age": 0.0, "duration": SECONDS[kind]}
	match kind:
		Hen.MEGA:
			Hen.launch(player, kind)
		"ultra_ram":
			effect.lane = ram_lane(0.0, player.lanes.back())
			effect.z = player.road_z + 6.0
			effect.yaw = 0.0
		"ultra_whale":
			effect.origin = Road.metres_at_z(player.road_z)
			effect.z = player.road_z
		"ultra_cat", GIGA:
			effect.shots = []
			effect.next = 0.0 if kind == "ultra_cat" else 0.25
	return effect


static func valid(player) -> bool:
	for kind: String in player.epics:
		if not _valid_effect(kind, player.epics[kind]):
			return false
	return true


static func _valid_effect(kind: String, effect: Dictionary) -> bool:
	if kind not in KINDS or effect.get("kind") != kind:
		return false
	if not _finite(effect, ["age", "duration"]) or effect.duration != SECONDS[kind] \
			or effect.age < 0.0 or effect.age >= effect.duration:
		return false
	if kind == "ultra_ram":
		return _finite(effect, ["lane", "z", "yaw"])
	if kind == "ultra_whale":
		return _finite(effect, ["origin", "z"])
	if kind in ["ultra_cat", GIGA]:
		if not effect.get("shots") is Array or not _finite(effect, ["next"]):
			return false
		for shot in effect.shots:
			if not shot is Dictionary or not _finite(shot, ["start", "lane", "z", "height"]) \
					or not shot.get("id") is int or not shot.get("hit") is bool \
					or shot.get("group") not in ["objects", "traffic", "boss"]:
				return false
	return true


static func _finite(data: Dictionary, keys: Array) -> bool:
	for key in keys:
		if not data.get(key) is float or not is_finite(data[key]):
			return false
	return true


static func advance(world, player, effect: Dictionary, dt: float) -> void:
	var before: float = effect.age
	effect.age = minf(effect.duration, before + dt)
	if effect.age + 1e-8 >= effect.duration:
		effect.age = effect.duration
	match effect.kind:
		Hen.MEGA:
			# Le premier œuf part au lancement. Le vingtième part à 9,5 s.
			var shot := floori((effect.age + 1e-8) / Hen.INTERVAL)
			if shot < Hen.COUNT and shot > floori((before + 1e-8) / Hen.INTERVAL):
				Hen.launch(player, Hen.MEGA)
		"ultra_turtle":
			# Les cœurs se réparent par quarts, à raison d’un demi-cœur par seconde.
			if floori(effect.age * 2.0 + 1e-8) > floori(before * 2.0 + 1e-8):
				for bus in world.contact_drivers():
					if bus.health > 0.0:
						bus.health = minf(bus.MAX_HEALTH, bus.health + 0.25)
						bus.flat = false
		"ultra_cat", GIGA:
			_volley(world, player, effect)
		"ultra_rabbit":
			pass # Chaque impulsion est demandée par le pilote.
		_:
			_sweep(world, player, effect, dt)


static func ram_lane(age: float, half_lanes: float) -> float:
	# Franchir l’accotement en diagonale puis changer deux fois de bord.
	if age < 0.65:
		return lerpf(-half_lanes - 2.2, half_lanes, 1.0 - (1.0 - age / 0.65) ** 2)
	if age < 3.35:
		return half_lanes * cos(TAU * (age - 0.65) / 2.70)
	return half_lanes + 2.2 * ((age - 3.35) / 0.65) ** 2


static func is_obstacle(world, item: Dictionary) -> bool:
	var type: String = item.type
	return type in Attack.DAMAGING_OBSTACLES or type in Attack.LIGHT_OBSTACLES or type == "radar" \
		or world.RoadHazards.DEFINITIONS.has(type)


static func rebase(effect: Dictionary, metres: float) -> void:
	# Les compagnons gardent leur avance quand le bus est téléporté ou porté par l’OVNI.
	if effect.get("kind") in ["ultra_ram", "ultra_whale"]:
		effect.z = Road.z_at_distance(Road.metres_at_z(effect.z) + metres)
		if effect.kind == "ultra_whale":
			effect.origin += metres


static func _sweep(world, player, effect: Dictionary, dt: float) -> void:
	var kind: String = effect.kind
	var centre: float = player.road_z
	var front := centre + 150.0
	if kind == "ultra_ram":
		var old_lane: float = effect.lane
		effect.lane = ram_lane(effect.age, player.lanes.back())
		var travel: float = (30.0 + player.speed / 3.6) * dt
		effect.z = Road.z_at_distance(Road.metres_at_z(effect.z) + travel)
		effect.yaw = atan2((effect.lane - old_lane) * Road.LANE_WIDTH, travel)
	elif kind == "ultra_whale":
		# La vague doit toucher le centre d’un poids lourd avant que son nez ne
		# croise le nôtre, même avec une fusée et un véhicule à contresens.
		var swept := maxf(effect.age * WHALE_METRES / effect.duration,
			Road.metres_at_z(centre) - effect.origin + player.RoadHazards.CONTACT_RANGE + 1.0)
		effect.z = Road.z_at_distance(effect.origin + minf(WHALE_METRES, swept))
		front = effect.z
	for group: String in ["objects", "traffic"]:
		var traffic := group == "traffic"
		if (traffic and kind in ["ultra_butterfly", "ultra_ram"]) or (not traffic and kind == "ultra_moth"):
			continue
		var items: Array = world._traffic.vehicles if traffic else world._objects
		for i in range(items.size() - 1, -1, -1):
			var item: Dictionary = items[i]
			if item.has("impact") or item.get("collected", false) or (not traffic and not is_obstacle(world, item)):
				continue
			var z: float = world.road_z + item.z
			match kind:
				"ultra_ram":
					if absf(z - effect.z) > 3.0 or absf(item.lane - effect.lane) > 1.0:
						continue
				"ultra_whale":
					if z > front or Road.metres_at_z(z) < effect.origin or item.get("whale_pool", false):
						continue
				"ultra_fennec":
					if absf(z - centre) > 10.0:
						continue
				_:
					if z < world.course_z() - 10.0 or z > front:
						continue
			player.impacts.append({"type": "epic_displace", "kind": kind, "group": group,
				"item": item.duplicate(), "z": z, "x": Road.road_x(z) + item.lane * Road.LANE_WIDTH,
				"height": 0.0, "yaw": atan(Road.road_slope(z)), "start": player.time, "duration": 0.90})
			if traffic:
				items.remove_at(i)
			else:
				item.collected = true
				if kind == "ultra_whale":
					world.spawns.add_object(item.lane, item.z, "oil", {"whale_pool": true}, true)


static func _volley(world, player, effect: Dictionary) -> void:
	var shots: Array = effect.shots
	var cat: bool = effect.kind == "ultra_cat"
	for i in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[i]
		if cat and not shot.hit:
			_follow_ball(world, player, shot, effect.age)
		if effect.age - shot.start > 0.6:
			shots.remove_at(i)
	if effect.age < effect.next:
		return
	effect.next += CAT_INTERVAL if cat else THUNDER_INTERVAL
	if cat and effect.age + CAT_FLIGHT > effect.duration:
		return
	var nearest := INF
	var chosen := {}
	for group: String in ["objects", "traffic"]:
		var items: Array = world._traffic.vehicles if group == "traffic" else world._objects
		for item: Dictionary in items:
			if item.has("impact") or item.get("collected", false) or (group == "objects" and not is_obstacle(world, item)):
				continue
			var gap: float = player.boss_relative_z(item.z)
			if gap < -3.0 or gap > 150.0:
				continue
			var height := 1.1 if group == "traffic" else 0.55
			if cat:
				# Privilégier les cibles menaçantes que la balle peut encore atteindre.
				var cost := gap + absf(item.lane - player.lane_x) * 5.0
				if gap < player.speed / 3.6 * CAT_FLIGHT + 3.0:
					cost += 150.0
				if cost < nearest:
					nearest = cost
					chosen = _shot(world, item, group, effect.age, height)
			else:
				shots.append(_shot(world, item, group, effect.age, height))
				_hit(world, item, group)
	if cat:
		if not chosen.is_empty():
			shots.append(chosen)
			player.scoring.record("epic_paw")
		return
	var boss = world.boss
	if boss != null and boss.active and boss.invulnerability <= 0.0:
		for target in boss.attack_spell_targets(world, Attack.EAGLE):
			if boss.receive_attack_spell(world, player, Attack.EAGLE, target.id):
				shots.append(_shot(world, target, "boss", effect.age, target.height))
			if not boss.active:
				break
	if not shots.is_empty() and shots.back().start == effect.age:
		player.scoring.record("epic_thunder")


static func _shot(world, item: Dictionary, group: String, age: float, height: float) -> Dictionary:
	return {"start": age, "id": item.id, "group": group, "lane": item.lane,
		"z": world.road_z + item.z, "height": height, "hit": false}


static func _follow_ball(world, player, shot: Dictionary, age: float) -> void:
	# Une référence par identifiant survit à la sauvegarde et au changement de pilote.
	var items: Array = world._traffic.vehicles if shot.group == "traffic" else world._objects
	shot.hit = age - shot.start + 1e-8 >= CAT_FLIGHT
	for item: Dictionary in items:
		if item.id != shot.id or item.has("impact") or item.get("collected", false):
			continue
		shot.z = world.road_z + item.z
		shot.lane = item.lane
		if shot.hit:
			_hit(world, item, shot.group)
			player.scoring.record("bike_hit")
		break


static func _hit(world, item: Dictionary, group: String) -> void:
	if group == "traffic":
		world._traffic.destroy_car(item, -1.0 if item.lane < 0.0 else 1.0)
	else:
		item.collected = true
