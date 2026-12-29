extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Road := Run.Road
const Patterns := Run.RoadPatterns

var failures := 0


func _initialize() -> void:
	_check(Patterns.CATALOG.size() == 100, "Le catalogue comporte 100 motifs.")
	for wide in [false, true]:
		var seen := {}
		for index in Patterns.CATALOG.size():
			var normal := Patterns.rows(index, wide, false)
			_check(not seen.has(normal), "Motif en double : " + Patterns.CATALOG[index].name)
			seen[normal] = true
			for mirror in [false, true]:
				var rows := Patterns.rows(index, wide, mirror)
				_check_layout(rows, wide, Patterns.CATALOG[index])
				_check_drive(rows, wide, 5, 216.0, index)
				_check_drive(rows, wide, 350, 4424.0, index)
				if Patterns.CATALOG[index].rank >= 6:
					_check_blockades(rows, wide, index)
		_check_opening(wide)
		_check_bumpers(wide)
		_check_jump(wide)
		_check_shoulders(wide)
		_check_borders(wide)
		_check_late_game(wide)
	_check_sacrifice()
	_check_spring_slot()
	_check_shared_convoy()
	_check_selection()
	_check_relay()
	if failures == 0:
		print("%d motifs vérifiés en solo, en coop et en miroir, sur %d parcours." % [Patterns.CATALOG.size(), Patterns.CATALOG.size() * 8])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 12:
			printerr(message)


func _check_layout(rows: PackedStringArray, wide: bool, pattern: Dictionary) -> void:
	var label: String = pattern.name
	_check(rows.size() >= 5 and rows.size() <= 10, label + " / longueur")
	_check(pattern.rank != 5 or rows.size() == 10, label + " / dix rangées pour le rang extrême")
	var home := PackedInt32Array([1, 3]) if wide else PackedInt32Array([1])
	var previous := home
	var closed := 0
	var offsets := Patterns.offsets(rows, Run.RoadDensity.ITEM_MIN_GAP)
	for i in rows.size():
		var row := rows[i]
		var openings := Patterns.path(row)
		_check(row.length() == (5 if wide else 3), label + " / voies")
		if openings.is_empty():
			closed += 1
			_check(pattern.rank >= 6 and i > 0 and i < rows.size() - 1 and "^" not in rows[i - 1],
				label + " / barrage hors palier, en bord de motif ou sur une réception")
			for cell in row:
				_check(cell in "BPp*#", label + " / obstacle sans dégâts dans un barrage")
			previous = openings
			continue
		_check(openings.size() == home.size(), label + " / passages")
		var objects := 0
		var shoulders := 0
		for j in row.length():
			var cell := row[j]
			_check(cell in ".-+^=XFAVvJHSR" or cell in Patterns.FIXED or cell in Patterns.SHOULDER, label + " / case inconnue")
			if cell in Patterns.SHOULDER:
				shoulders += 1
				_check(j == 0 or j == row.length() - 1, label + " / accotement intérieur")
			if pattern.rank == 1:
				_check(cell in ".-+^ocA~dsw", label + " / dégât au premier rang")
			if cell not in ".-":
				objects += 1
		_check(objects > 0 and (objects - shoulders == 1 or ("^" not in row and "=" not in row)), label + " / portique")
		for bus in home.size():
			if not previous.is_empty():
				_check(absi(previous[bus] - openings[bus]) <= 1, label + " / décalage trop grand")
			if i == rows.size() - 1:
				_check(absi(home[bus] - openings[bus]) <= 1, label + " / sortie trop éloignée")
		if i > 0 and openings != previous:
			_check(offsets[i] - offsets[i - 1] >= Patterns.MIN_TURN_METRES, label + " / virage trop court")
		previous = openings
	_check((closed > 0) == (pattern.rank >= 6), label + " / barrage manquant ou inattendu")


# Vérifier le gabarit au sol sans compter sur un saut, un pouvoir ni le bas-côté.
# Échantillonner une esquive centrée entre les rangées, à la vitesse maximale du garage.
func _check_drive(rows: PackedStringArray, wide: bool, percent: int, start_z: float, index: int) -> void:
	var run := Run.new(true, false, wide)
	run.start(index + 1)
	run.objects.clear()
	run.set_route(["forest", "beach", "city", "desert", "forest"])
	var start := Road.metres_at_z(start_z)
	var offsets := Patterns.offsets(rows, Run.RoadDensity.gaps(percent).x)
	var paths: Array[PackedInt32Array] = []
	var cones := Patterns.cone_rows(run.spawns._placement_rng, percent)
	run.spawns.place_pattern(rows, offsets, start, Road.lap_at_z(start_z), cones, Patterns.CATALOG[index].rank == 1)
	var ramps := 0
	for ramp in run.objects:
		if ramp.type != "ramp":
			continue
		ramps += 1
		var target := false
		for item in run.objects:
			var ahead := Road.metres_at_z(item.z) - Road.metres_at_z(ramp.z)
			if ahead <= 0.0 or ahead > 36.01:
				continue
			_check(not item.has("pickup_type"), "Bonus inaccessible derrière le tremplin")
			if absf(item.lane - ramp.lane) < ramp.lane_count * 0.5 and is_equal_approx(ahead, 10.0):
				target = item.type in ["oil", "barrier", "pothole"]
		_check(target, "Obstacle manquant dans l’axe du saut de " + Patterns.CATALOG[index].name)
	_check(ramps == " ".join(rows).count("^"), "Tous les tremplins du motif restent disponibles")
	if Patterns.CATALOG[index].rank >= 5:
		var label: String = Patterns.CATALOG[index].name
		var layout := "".join(rows)
		var radars := run.objects.filter(func(item): return item.type == "radar")
		_check(ramps >= 1 and not radars.is_empty() and radars.size() == layout.count("R") + layout.count("="),
			label + " / tremplin ou radar manquant dans le motif difficile")
		if "R" in layout:
			_check(radars.all(func(item): return item.lane_count == 1 and item.speed_limit in Run.RADAR_LIMITS),
				label + " / le radar entre les obstacles doit rester sur sa voie")
		_check("S" in layout and run.objects.any(func(item): return item.type in ["spring", "super_spring"]),
			label + " / aucun ressort dans le motif sans recharge préalable")
	for line in rows:
		paths.append(Patterns.path(line))
	var pilot := Run.new(true, false, wide)
	var span := Run.DODGE_SECONDS * 140.0 / 3.6
	var row := 0
	for tick in range(-26, ceili(offsets[-1] * 2.0) + 27):
		var s := tick * 0.5
		while row < rows.size() - 1 and s >= offsets[row + 1]:
			row += 1
		var next := mini(row + 1, rows.size() - 1)
		if paths[row].is_empty() or paths[next].is_empty():
			continue # Les barrages sont éprouvés avec et sans sort ci-dessous.
		var t := clampf(0.5 + (s - (offsets[row] + offsets[next]) * 0.5) / span, 0.0, 1.0)
		pilot.road_z = Road.z_at_distance(start + s)
		for bus in paths[row].size():
			var from_lane := paths[row][bus]
			var shift := paths[next][bus] - from_lane
			pilot.lane_x = run.lanes[from_lane] + shift * smoothstep(0.0, 1.0, t)
			pilot.world_heading = atan(Road.road_slope(pilot.road_z)) + shift * Run.DODGE_YAW * sin(PI * t)
			var x := Road.road_x(pilot.road_z) + pilot.lane_x * Run.LANE_WIDTH
			for item in run.objects:
				var dz: float = item.z - pilot.road_z
				if absf(dz) > Run.RoadHazards.CONTACT_RANGE or item.has("pickup_type") \
						or item.type in ["ramp", "radar", "cone", "delivery_box", "cow_pat"]:
					continue
				# Reporter le marquage automatique des objets dépassés pendant la mesure.
				pilot.contacts.check_contact(item, x, dz, Run.MAX_DEPTH_OFFSET)
				if item.passed:
					_check(false, "%s / bus %d touche %s à %.1f m" % [Patterns.CATALOG[index].name, bus, item.type, s])
					return


# Vérifier le barrage réellement placé, après les variations, sur la chaussée
# et les accotements. Puis jouer le tronçon à 70 km/h, sort activé ou non.
func _check_blockades(rows: PackedStringArray, wide: bool, index: int) -> void:
	var layout: Dictionary = Patterns.CATALOG[index]
	var run := Run.new(true, false, wide)
	run._reset_start(index, false, 0.0, Run.LIGHT_NOON_SECONDS, 0)
	var offsets := Patterns.offsets(rows, Run.RoadDensity.gaps(200).x)
	run.spawns.place_pattern(rows, offsets, 150.0, 1, 2)
	var supply := -1
	for i in rows.size():
		var row := rows[i]
		if "J" in row or "H" in row:
			supply = i
		if not Patterns.path(row).is_empty():
			continue
		var actual := {}
		for item in run.objects:
			if is_equal_approx(Road.metres_at_z(item.z), 150.0 + offsets[i]):
				actual[item.lane] = item.type
		for lane in row.length():
			_check(actual.get(float(run.lanes[lane])) == Patterns.FIXED[row[lane]], layout.name + " / barrage modifié")
		for side in [-1, 1]:
			var edge: float = side * (run.lanes.back() + 1.0)
			_check(actual.get(edge) in ["rockfall", "broken_bus"], layout.name + " / contournement possible")
	if layout.rank == 6:
		return
	_check(supply >= 0, layout.name + " / sort manquant")
	for i in supply:
		if offsets[supply] - offsets[i] <= Patterns.SUPPLY_WARNING_METRES:
			_check("+" not in rows[i], layout.name + " / un bonus peut remplir le toit après l’alerte")
	var end := supply + 1
	while end < rows.size() and Patterns.path(rows[end]).is_empty():
		end += 1
	var segment := rows.slice(supply, end)
	_check(segment.size() >= 2, layout.name + " / le sort doit précéder le barrage")
	for column in Patterns.path(segment[0]):
		for activate in [false, true]:
			_drive_blockade(segment, wide, column, activate, layout.name)


func _drive_blockade(rows: PackedStringArray, wide: bool, column: int, activate: bool, label: String) -> void:
	var run := Run.new(true, false, wide)
	run._reset_start(47, false, run.lanes[column], Run.LIGHT_NOON_SECONDS, 0, 150.0)
	run.guidance_enabled = true
	run._traffic._next_spawn = INF
	run.spawns._next_road_item_z = INF
	var offsets := Patterns.offsets(rows, Run.RoadDensity.gaps(200).x)
	var kind: String = Patterns.SUPPLIES[rows[0][column]]
	var events: Array[String] = []
	run.event_happened.connect(func(event: String, _points: int): events.append(event))
	run.spawns.place_pattern(rows, offsets, 210.0, 1, 2)
	var armed := false
	for frame in 600:
		var metres := Road.metres_at_z(run.road_z)
		if metres > 210.0 + offsets[-1] + 9.0 or run.health <= 0.0:
			break
		if activate and not armed and metres >= 210.0 + offsets[1] - (9.0 if kind == "jump" else 14.0):
			armed = run.release_spell()
		run.step(1.0 / 60.0, 0.0, false)
	_check(events.count("blockade_" + kind) == 1, label + " / une seule alerte avant le barrage")
	if activate:
		_check(armed and run.health == Run.MAX_HEALTH and Road.metres_at_z(run.road_z) > 210.0 + offsets[-1],
			label + " / le sort fourni doit franchir le barrage sans dégâts")
	else:
		var remaining := Run.MAX_HEALTH - 0.5 if kind == "jump" else 0.0
		var pickup := "jump_stored" if kind == "jump" else "balloon"
		_check(run.health == remaining and pickup in events, label + " / dégâts sans activation")


func _check_shared_convoy() -> void:
	var race := Coop.new()
	race.start(91)
	var run := race.camera_run()
	run.spawns.clear_objects()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	var warnings: Array[String] = []
	for player in race.players:
		player.guidance_enabled = true
		player.event_happened.connect(func(event: String, _points: int):
			if event.begins_with("blockade_"):
				warnings.append(event))
	# Le fantôme de J1 prend fin entre la rangée de sorts et le premier mur.
	run.active_bonus = "ghost"
	run.bonus_remaining = 85.0
	var rows := PackedStringArray([".H.H.", "*****", "BBBBB", "BBBBB", "*****"])
	var offsets := Patterns.offsets(rows, Run.RoadDensity.gaps(200).x)
	run.spawns.place_pattern(rows, offsets, 60.0, 1, 2)
	var activate := false
	for frame in 600:
		var metres := Road.metres_at_z(run.road_z)
		if metres > 60.0 + offsets[-1] + 8.0:
			break
		var fire := not activate and metres >= 60.0 + offsets[1] - 14.0
		activate = activate or fire
		race.step(1.0 / 60.0, [Vector4.ZERO, Vector4.ZERO], 3 if fire else 0)
	_check(warnings == ["blockade_balloon"], "Une seule alerte est émise pour le convoi commun")
	for player in race.players:
		_check(player.health == Run.MAX_HEALTH and Road.metres_at_z(player.road_z) > 60.0 + offsets[-1],
			"Chaque bus dispose de son ballon pour franchir les quatre murs")


func _check_sacrifice() -> void:
	for column in 3:
		var run := Run.new(true, false)
		run._reset_start(1, false, run.lanes[column], Run.LIGHT_NOON_SECONDS, 0)
		run.spawns.add_pattern_row("B#P", 1.0, 1)
		run.step(1.0 / 60.0, 0.0, false)
		_check(run.health == [2.0, 2.75, 2.5][column], "La voie choisie détermine le sacrifice")


func _check_opening(wide: bool) -> void:
	var run := Run.new(true, false, wide)
	for seed_value in range(1, 49):
		run.start(seed_value)
		_check(Patterns.CATALOG[run.spawns._recent_patterns[0]].rank == 1, "La première séquence doit être permissive.")
		var count := 0
		for item in run.objects:
			if item.z > run._traffic._next_spawn or item.has("pickup_type") or item.type == "ramp":
				continue
			count += 1
			var definition: Dictionary = Run.RoadHazards.DEFINITIONS.get(item.type, {})
			_check(item.type in ["cone", "oil", "delivery_box"] or definition.get("bumper", false),
				"Le premier motif ne doit jamais coûter de cœur.")
		_check(count >= 5, "Le premier motif doit contenir au moins cinq obstacles sans dégâts.")
		for plan in run._traffic.pattern_queue:
			_check(plan.z > run._traffic._next_spawn, "Rencontre mobile avant la fin du premier motif.")


func _check_jump(wide: bool) -> void:
	var layout := PackedStringArray([".^.-.", "#+#+#"] if wide else [".^.", "#+#"])
	var run := Run.new(true, false, wide)
	run._reset_start(41, false, 0.0, Run.LIGHT_NOON_SECONDS, 0)
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	run.road_z = 242.0
	run.world_heading = atan(Road.road_slope(run.road_z))
	var start := Road.metres_at_z(run.road_z) + 1.0
	run.spawns.place_pattern(layout, Patterns.offsets(layout, Run.RoadDensity.ITEM_MIN_GAP), start, 1, 2)
	var obstacle := run.objects[1]
	run.lane_x = obstacle.lane
	for frame in 60:
		run.step(1.0 / 60.0, 0.0, false)
		if frame == 30:
			_check(run.jump_height > 1.0, "Le bus franchit l’obstacle en vol à 70 km/h")
	_check(run.health == Run.MAX_HEALTH and run.jump_height == 0.0 and not run.flat,
		"Le saut sans ressort préserve tous les cœurs jusqu’à la réception")


func _check_bumpers(wide: bool) -> void:
	var run := Run.new(true, false, wide)
	run.start(57)
	var counts := [0, 0, 0]
	for i in 2000:
		run.objects.clear()
		run.spawns.add_pattern_row("-.A.-" if wide else "-A#", 300.0, 1)
		var sides := 0
		var animal := false
		for item in run.objects:
			if item.lane == 0.0:
				animal = Run.RoadHazards.DEFINITIONS.get(item.type, {}).get("bumper", false)
			elif absf(item.lane) == 1.0:
				sides += 1
		_check(animal, "L’animal du paysage occupe la voie prévue")
		counts[sides] += 1
	for sides in 3:
		var expected := 0.10 if sides == 2 else 0.45
		_check(absf(counts[sides] / 2000.0 - expected) < 0.035, "Répartition des voisins du bumper %s" % [counts])


func _check_shoulders(wide: bool) -> void:
	var run := Run.new(true, false, wide)
	run.start(11)
	var layout := PackedStringArray(["-###-", "b-#-w"] if wide else ["-##", "b-w"])
	var offsets := Patterns.offsets(layout, Run.RoadDensity.ITEM_MIN_GAP)
	for cones in 3:
		run.objects.clear()
		run.spawns.place_pattern(layout, offsets, 300.0, 1, cones)
		var edges: Array[String] = []
		for item in run.objects:
			if item.get("shoulder", false):
				var offset: float = absf(item.lane) * Run.LANE_WIDTH
				_check(offset > run.road_half_width and offset < run.drivable_half_width, "Objet hors de l’accotement")
				edges.append(item.type)
		var extra := 0 if cones == 0 else (2 if wide else 1)
		_check(edges.size() == 2 + extra and edges.slice(extra) == ["barrier", "oil"],
			"Les renforts conservent les objets de bordure prévus.")
		for i in extra:
			_check(edges[i] == ("barrier" if cones == 1 else "rockfall"), "Renfort du mauvais palier.")


func _check_borders(wide: bool) -> void:
	var run := Run.new(true, false, wide)
	run.start(9)
	run.objects.clear()
	var stop := Road.stop_z(1) - Road.STOP_CLEAR_BEFORE
	run.road_z = stop - 100.0
	run.spawns._next_road_item_z = stop - 6.0
	run.spawns.fill(110.0)
	_check(run.objects.is_empty() and run.spawns._next_road_item_z > Road.z_for_lap(2),
		"La route reporte tout le motif si sa dernière rangée atteint le quai.")
	run.road_z = stop - 290.0
	run.spawns._next_road_item_z = stop - 80.0
	run.spawns.fill(300.0)
	_check(not run.objects.is_empty() and run.objects.back().z + run.road_z > stop - 48.0,
		"Les objets isolés occupent le dernier intervalle trop court pour un motif")
	for item in run.objects:
		_check(item.z + run.road_z < stop, "L’approche du quai reste libre")
	run.route._difficulty_percent = 200
	for remaining in [70.0, 100.0]:
		run.objects.clear()
		run.spawns._next_road_item_z = Road.z_at_distance(Road.metres_at_z(stop) - remaining)
		run.spawns.fill(300.0)
		var ramps := run.objects.filter(func(item): return item.type == "ramp")
		_check(ramps.size() == (1 if remaining == 100.0 else 0),
			"Le saut court doit tenir en entier avant la zone réservée au quai")
		for item in run.objects:
			_check(item.z + run.road_z < stop, "Le saut court laisse le quai libre")
	run.objects.clear()
	var gate := Run.Toll.gate_z(8)
	run.road_z = gate - 140.0
	run.spawns._next_road_item_z = gate + Run.Toll.CLEAR_FROM - 6.0
	run.spawns.fill(400.0)
	_check(run.objects.is_empty() and run.spawns._next_road_item_z > gate + Run.Toll.CLEAR_TO,
		"Un motif ne peut ni chevaucher le péage ni anticiper le choix des pilotes.")


func _check_spring_slot() -> void:
	var run := Run.new()
	run._reset_start(86, false, 0.0, Run.LIGHT_NOON_SECONDS, 0)
	run.spawns.add_pattern_row("#S#", 100.0, 1)
	run.spawns.add_pattern_row("#S#", 130.0, 1)
	var loot := run.objects.filter(func(item): return item.has("pickup_type"))
	_check(loot.size() == 1 and loot[0].type == "spring", "Le SUPER ressort verrouillé ne remplace pas un ressort en recharge")
	run.powers.inherited.append("super_spring")
	run.spawns.add_pattern_row("#S#", 160.0, 1)
	run.spawns.add_pattern_row("#S#", 190.0, 1)
	loot = run.objects.filter(func(item): return item.has("pickup_type"))
	_check(loot.size() == 2 and loot[1].type == "super_spring" and loot[1].pickup_type == "effect",
		"Le SUPER ressort débloqué garde sa propre recharge et ne remplit pas le toit")


func _check_late_game(wide: bool) -> void:
	# Trois kilomètres consécutifs sans péage, avec tous les pouvoirs en concurrence.
	const SAMPLES := 48
	const LAPS := 3
	const KM := SAMPLES * LAPS
	var run := Run.new(true, false, wide)
	for percent in [60, 100, 150, 200]:
		var counts := {"ramp": 0, "radar": 0, "spring": 0, "super_spring": 0}
		for i in range(1, SAMPLES + 1):
			run._reset_start(i, false, 0.0, Run.LIGHT_NOON_SECONDS, 100)
			run.route._difficulty_percent = percent
			run.spawns.fill(Road.z_for_lap(run.lap + LAPS) - run.road_z)
			for item in run.objects:
				if item.type in counts:
					counts[item.type] += 1
		var label := "%d voies à %d %% sur %d km : %s" % [run.lanes.size(), percent, KM, counts]
		_check(counts.ramp >= 2.5 * KM, "Trop peu de tremplins en fin de partie · " + label)
		_check(counts.radar >= 1.3 * KM, "Trop peu de radars en fin de partie · " + label)
		_check(counts.spring + counts.super_spring >= (3.0 if wide else 2.3) * KM,
			"Trop peu de ressorts en fin de partie · " + label)


func _check_selection() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49
	var recent := PackedInt32Array()
	var seen := {}
	var since_convoy := Patterns.CONVOY_BREAK
	for percent in [5, 10, 20, 35, 55, 60, 95, 100, 145, 150, 200, 350]:
		var ranks := {}
		for i in 300:
			var index := Patterns.pick(rng, percent, recent)
			var rank: int = Patterns.CATALOG[index].rank
			_check(index not in recent, "Huit autres motifs doivent précéder une répétition.")
			ranks[rank] = true
			if rank == Patterns.CONVOY_RANK:
				_check(since_convoy >= Patterns.CONVOY_BREAK, "Deux convois trop rapprochés")
				since_convoy = 0
			else:
				since_convoy += 1
			recent.append(index)
			if recent.size() > Patterns.HISTORY:
				recent.remove_at(0)
			seen[index] = true
		var first := 4 if percent >= 200 else (3 if percent >= 100 else (2 if percent >= 60 else 1))
		var last := 3
		for threshold in [20, 35, 60, 100, 150]:
			if percent >= threshold:
				last += 1
		for rank in range(1, 9):
			_check(ranks.has(rank) == (rank >= first and rank <= last), "Rang %d à %d %%" % [rank, percent])
	_check(seen.size() == Patterns.CATALOG.size(), "Tous les motifs doivent pouvoir sortir.")


func _check_relay() -> void:
	var coop := Coop.new()
	coop.start(14)
	var first := coop.players[0]
	var second := coop.players[1]
	var reference := Run.new(true, true, true)
	reference.start(14)
	first.spawns.fill(450.0)
	second._take_shared_road(first)
	second.spawns.fill(790.0)
	reference.spawns.fill(790.0)
	_check(reference.objects == second.objects and reference.spawns._recent_patterns == second.spawns._recent_patterns
		and reference._traffic.pattern_queue == second._traffic.pattern_queue,
		"La relève en coop conserve les tirages et la mémoire des motifs.")
