extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Road := Run.Road
const Patterns := Run.RoadPatterns

var failures := 0


func _initialize() -> void:
	_check(Patterns.CATALOG.size() == 50, "Le catalogue comporte 50 motifs.")
	for wide in [false, true]:
		var seen := {}
		for index in Patterns.CATALOG.size():
			var normal := Patterns.rows(index, wide, false)
			_check(not seen.has(normal), "Motif en double : " + Patterns.CATALOG[index].name)
			seen[normal] = true
			for mirror in [false, true]:
				var rows := Patterns.rows(index, wide, mirror)
				_check_layout(rows, wide, Patterns.CATALOG[index].name)
				_check_drive(rows, wide, 5, 216.0, index)
				_check_drive(rows, wide, 350, 4424.0, index)
		_check_borders(wide)
	_check_selection()
	_check_relay()
	if failures == 0:
		print("50 motifs vérifiés en solo, en coop et en miroir, sur 400 parcours.")
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 12:
			printerr(message)


func _check_layout(rows: PackedStringArray, wide: bool, label: String) -> void:
	var home := PackedInt32Array([1, 3]) if wide else PackedInt32Array([1])
	var previous := home
	var offsets := Patterns.offsets(rows, Run.RoadDensity.ITEM_MIN_GAP)
	for i in rows.size():
		var row := rows[i]
		var openings := Patterns.path(row)
		_check(row.length() == (5 if wide else 3) and openings.size() == home.size(), label + " / voies")
		var objects := 0
		for cell in row:
			_check(cell in ".-+^=X#o~*s", label + " / case inconnue")
			if cell not in ".-":
				objects += 1
		_check(objects > 0 and (objects == 1 or ("^" not in row and "=" not in row)), label + " / portique")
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
	var cones := Patterns.cone_rows(run._placement_rng, percent)
	run._place_pattern(rows, offsets, start, Road.lap_at_z(start_z), cones)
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
				if absf(dz) > Run.RoadHazards.CONTACT_RANGE or item.has("pickup_type") or item.type in ["ramp", "radar"]:
					continue
				# Reporter le marquage automatique des objets dépassés pendant la mesure.
				pilot._check_contact(item, x, dz, Run.MAX_DEPTH_OFFSET)
				if item.passed:
					_check(false, "%s / bus %d touche %s à %.1f m" % [Patterns.CATALOG[index].name, bus, item.type, s])
					return


func _check_borders(wide: bool) -> void:
	var run := Run.new(true, false, wide)
	run.start(9)
	run.objects.clear()
	var stop := Road.stop_z(1) - Road.STOP_CLEAR_BEFORE
	run.road_z = stop - 100.0
	run._next_road_item_z = stop - 6.0
	run._fill_road(110.0)
	_check(run.objects.is_empty() and run._next_road_item_z > Road.z_for_lap(2),
		"La route reporte tout le motif si sa dernière rangée atteint le quai.")
	var gate := Run.Toll.gate_z(8)
	run.road_z = gate - 140.0
	run._next_road_item_z = gate + Run.Toll.CLEAR_FROM - 6.0
	run._fill_road(400.0)
	_check(run.objects.is_empty() and run._next_road_item_z > gate + Run.Toll.CLEAR_TO,
		"Un motif ne peut ni chevaucher le péage ni anticiper le choix des pilotes.")


func _check_selection() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49
	var recent := PackedInt32Array()
	var seen := {}
	for percent in [5, 15, 30, 60, 100, 350]:
		for i in 300:
			var index := Patterns.pick(rng, percent, recent)
			var rank: int = Patterns.CATALOG[index].rank
			_check(index not in recent, "Cinq autres motifs doivent précéder une répétition.")
			_check((rank < 3 or percent >= 15) and (rank < 4 or percent >= 30), "Motif trop difficile pour le palier.")
			recent.append(index)
			if recent.size() > Patterns.HISTORY:
				recent.remove_at(0)
			seen[index] = true
	_check(seen.size() == Patterns.CATALOG.size(), "Les 50 motifs doivent pouvoir sortir.")


func _check_relay() -> void:
	var coop := Coop.new()
	coop.start(14)
	var first := coop.players[0]
	var second := coop.players[1]
	var reference := Run.new(true, true, true)
	reference.start(14)
	first._fill_road(450.0)
	second._take_shared_road(first)
	second._fill_road(790.0)
	reference._fill_road(790.0)
	_check(reference.objects == second.objects and reference._recent_patterns == second._recent_patterns,
		"La relève en coop conserve les tirages et la mémoire des motifs.")
