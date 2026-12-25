extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Road := Run.Road
const Patterns := Run.RoadPatterns

var failures := 0


func _initialize() -> void:
	_check(Patterns.CATALOG.size() == 80, "Le catalogue comporte 80 motifs.")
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
		_check_opening(wide)
		_check_bumpers(wide)
		_check_jump(wide)
		_check_shoulders(wide)
		_check_borders(wide)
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
	var offsets := Patterns.offsets(rows, Run.RoadDensity.ITEM_MIN_GAP)
	for i in rows.size():
		var row := rows[i]
		var openings := Patterns.path(row)
		_check(row.length() == (5 if wide else 3) and openings.size() == home.size(), label + " / voies")
		var objects := 0
		var shoulders := 0
		for j in row.length():
			var cell := row[j]
			_check(cell in ".-+^=XFAVv" or cell in Patterns.FIXED or cell in Patterns.SHOULDER, label + " / case inconnue")
			if cell in Patterns.SHOULDER:
				shoulders += 1
				_check(j == 0 or j == row.length() - 1, label + " / accotement intérieur")
			if pattern.rank == 1:
				_check(cell in ".-+^ocA~dsw", label + " / dégât au premier rang")
			if cell not in ".-":
				objects += 1
		_check(objects > 0 and (objects - shoulders == 1 or ("^" not in row and "=" not in row)), label + " / portique")
		for bus in home.size():
			_check(absi(previous[bus] - openings[bus]) <= 1, label + " / décalage trop grand")
			if i == rows.size() - 1:
				_check(absi(home[bus] - openings[bus]) <= 1, label + " / sortie trop éloignée")
		if i > 0 and openings != previous:
			_check(offsets[i] - offsets[i - 1] >= Patterns.MIN_TURN_METRES, label + " / virage trop court")
		previous = openings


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
	run.objects.clear()
	var gate := Run.Toll.gate_z(8)
	run.road_z = gate - 140.0
	run.spawns._next_road_item_z = gate + Run.Toll.CLEAR_FROM - 6.0
	run.spawns.fill(400.0)
	_check(run.objects.is_empty() and run.spawns._next_road_item_z > gate + Run.Toll.CLEAR_TO,
		"Un motif ne peut ni chevaucher le péage ni anticiper le choix des pilotes.")


func _check_selection() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49
	var recent := PackedInt32Array()
	var seen := {}
	for percent in [5, 10, 20, 35, 60, 100, 200, 350]:
		var ranks := {}
		for i in 300:
			var index := Patterns.pick(rng, percent, recent)
			var rank: int = Patterns.CATALOG[index].rank
			_check(index not in recent, "Huit autres motifs doivent précéder une répétition.")
			ranks[rank] = true
			recent.append(index)
			if recent.size() > Patterns.HISTORY:
				recent.remove_at(0)
			seen[index] = true
		var first := 4 if percent >= 200 else (3 if percent >= 100 else (2 if percent >= 60 else 1))
		var last := 5 if percent >= 35 else (4 if percent >= 20 else 3)
		for rank in range(1, 6):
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
