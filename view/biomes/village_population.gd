extends RefCounted
## Rues, maisons et fermes selon le quartier traversé et le plan des chemins.

const Plot := preload("res://view/biomes/scenery_plot.gd")
const Placement := Plot.Placement
const Road := Plot.Road
const Terrain := Plot.Terrain
const ROAD := Plot.ROAD
const Grid := Plot.Grid
const Village := Plot.Village
const VILLAGE_WALKS := [Vector2(3.15, 1.25), Vector2(13.7, 1.35), Vector2(23.4, 1.25),
	Vector2(33.0, 1.5), Vector2(39.1, 1.3), Vector2(48.5, 1.5), Vector2(55.2, 1.25), Vector2(61.7, 1.25)]

static func populate(plot: Plot) -> void:
	var start := plot.start
	var rng := plot.rng
	var plan := plot.grid.village
	for side: int in [-1, 1]:
		if plot.budget_spent():
			await plot.placement_resumed
		if plan.has_path(side):
			var z := start + Village.CROSS
			var edge: float = Grid.center_at(z) + side * plot.run.road_half_width
			var tip: float = Grid.center_at(z) + side * (plot.run.drivable_half_width + plan.path_depth(side))
			plot.layout.reserve_landform(AABB(Vector3(minf(edge, tip) - 1.4, -1.0, -Village.CROSS - Village.CROSS_HALF),
				Vector3(absf(tip - edge) + 2.8, 8.0, 2.0 * Village.CROSS_HALF)))
			plot.add_model("villageSign", Village.CROSS - Village.CROSS_HALF - 1.0, side * (ROAD + 1.25), 0.84, -side * 0.20)
		if plan.built_up(side):
			await _streets(plot, side, plan)
		else:
			_farm(plot, side, plan)
		var hedge := plan.field_band(side).y + 3.2
		for span in plan.spans(side, 4.5, 3.4):
			for i in maxi(0, floori((span.y - span.x) / 8.0)):
				var z := span.x + 3.4 + i * 8.0 + rng.next() * 2.1
				plot.add_model("tree%d" % (1 + rng.variant() % 2), z, side * (ROAD + hedge + 3.0 * rng.next()),
					5.2 + 3.0 * rng.next(), rng.next() * TAU)
		# La silhouette des cyprès revient sur les coteaux en bordure des champs.
		for z: float in [14.0, 51.0]:
			plot.add_model("cypresses", z, side * (ROAD + hedge + 8.0), 1.12, side * 0.27)
		await _wheat(plot, side, plan)

static func _streets(plot: Plot, side: int, plan: Village) -> void:
	var index := plot.index
	var square := plan.square(side)
	var town_hall := plan.quarter == 7 and side < 0
	var school := plan.quarter == 8 and side > 0
	if square:
		var church := plan.quarter == 5
		plot.add_model("villageChurch" if church else "villageMarket", 54.0, side * (ROAD + (23.0 if church else 18.2)),
			1.0, side * PI * 0.50, Placement.Support.FOUNDATION)
		plot.add_model("villageFountain", 54.0, side * (ROAD + 8.5))
		for z: float in [42.4, 65.2]:
			plot.add_model("street_tree", z, side * (ROAD + 10.8), 1.48)
			plot.add_model("cityBench0", z, side * (ROAD + 7.1), 0.96, side * PI * 0.53)
			plot.add_model("villagePlanter", z, side * (ROAD + 4.5), 1.0, side * PI * 0.50)
	elif town_hall or school:
		var kind := "mairie" if town_hall else "ecole"
		plot.add_model("%s%d_1" % [kind, side], 43.5, side * (ROAD + 9.4), 1.10, 0.0, Placement.Support.FOUNDATION)
	elif plan.quarter == 4 and side > 0:
		plot.add_model("villageLavoir", 52.0, side * (ROAD + 22.2), 1.0, side * PI * 0.50, Placement.Support.FOUNDATION)
	for span in plan.spans(side, 1.10, 0.8):
		var main := span
		if square:
			main.y = minf(main.y, Village.SQUARE_FROM - 0.2)
		if town_hall or school:
			await _houses(plot, side, Vector2(main.x, minf(main.y, 35.0)), 0, plan.quarter)
			main.x = maxf(main.x, 52.0)
		await _houses(plot, side, main, 0, plan.quarter)
		await _houses(plot, side, span, 1, plan.quarter)
		await _houses(plot, side, span, 2, plan.quarter)
	for z: float in [6.8, 19.0, 43.1, 65.8]:
		if not plan.in_path(side, z, 2.0):
			plot.add_model("villageLamp", z, side * (ROAD + 0.88))
	# Laisser une traversée libre sur le trottoir avant de planter les arbres.
	if posmod(index + side, 3) == 0:
		for z: float in [23.0, 55.0, 10.2]:
			if plot.add_model("village_cat", z, side * (ROAD + 2.15), 1.14, 0.0, Placement.Support.GROUND, "prowl"):
				break
	for z: float in [14.2, 55.8]:
		if not plan.in_path(side, z, 2.1):
			plot.add_model("street_tree", z, side * (ROAD + 2.15), 1.14)
	for z: float in [11.1, 25.5, 49.1, 60.2]:
		if not plan.in_path(side, z, 3.25) and (not square or z < Village.SQUARE_FROM):
			var key := "villagePlanter" if posmod(floori(z) + side, 3) == 0 else "villageWall"
			plot.add_model(key, z, side * (ROAD + 2.85), 1.0, PI * 0.5 if key == "villagePlanter" else 0.0)
	plot.add_walkers(side, VILLAGE_WALKS, plot.rng.fork())

static func _houses(plot: Plot, side: int, span: Vector2, row: int, quarter: int) -> void:
	var index := plot.index
	var start := plot.start
	var rng := plot.rng
	var length_ := span.y - span.x
	if length_ < 7.65:
		return
	var count := maxi(1, floori(length_ / (9.5 if row == 0 else 10.8)))
	var interval := length_ / count
	for i in count:
		if plot.budget_spent():
			await plot.placement_resumed
		var z := span.x + (i + 0.5) * interval
		var variation := posmod(index * 9 + i * 5 + side * 4 + row, 12)
		var road_gap := 7.0 + float(row) * 11.6 + 0.9 * rng.next()
		var yaw := atan(Road.road_slope(start + z))
		var key := "home%d_%d" % [side, rng.variant()]
		var size := 0.95 + 0.10 * rng.next()
		if row == 0 and quarter >= 3 and quarter <= 8 and variation % 3 == 1:
			key = "villageArcadeEast" if side > 0 else "villageArcadeWest"
		elif row == 0 and quarter >= 3 and quarter <= 8 and posmod(variation + side, 5) == 0 and interval >= 10.0:
			key = "shop%d_%d" % [side, rng.variant()]
		elif row != 0 and variation % 3 != 0:
			key = "village_cottage"
			yaw += side * PI * 0.5
			size *= 1.17
		elif row != 0:
			# Les deuxièmes étages dépassent de la ligne des auvents.
			key = "home%d_1" % side
			size *= 1.32
		var available := interval - 0.55
		var rotated := Transform3D(Basis(Vector3.UP, -yaw), Vector3.ZERO) * Plot.mesh_for(key).get_aabb()
		size = minf(size, available / rotated.size.z)
		plot.add_model(key, z, side * (ROAD + road_gap), size, yaw, Placement.Support.FOUNDATION)
		if row > 0:
			plot.add_model("street_tree" if variation % 2 == 0 else "village_garden",
				z + interval * 0.31, side * (ROAD + road_gap - 4.4), 1.28, yaw)

static func _farm(plot: Plot, side: int, plan: Village) -> void:
	var index := plot.index
	if plan.farmyard(side):
		plot.add_model("villageBarn", 48.5, side * (ROAD + 15.1), 1.0, side * PI * 0.50, Placement.Support.FOUNDATION)
		plot.add_model("village_cottage", 62.0, side * (ROAD + 10.8), 1.34, side * PI * 0.48, Placement.Support.FOUNDATION)
		plot.add_model("village_well", 51.8, side * (ROAD + 7.6), 0.88)
		plot.add_model("hay_bales", 58.2, side * (ROAD + 16.4), 1.0, side * 0.63)
		var tractor := "villageTractorBlue" if plan.quarter == 10 else "villageTractor"
		plot.add_model(tractor, 39.9, side * (ROAD + 5.8), 1.0, -side * PI * 0.33)
	elif (plan.quarter in [0, 12] and side < 0) or (plan.quarter == 2 and side > 0):
		plot.add_model("villageTractorBlue", 22.0, side * (ROAD + 6.6), 1.0, side * PI * 0.26)
	var wall_offset := side * (ROAD + 4.5)
	# L'interruption entre les deux parcelles laisse le chemin transversal et l'accès à la ferme dégagés.
	plot.add_field_wall(maxf(2.8, plan.first + 1.0), minf(24.8, plan.last - 1.0), wall_offset)
	plot.add_field_wall(maxf(43.2, plan.first + 1.0), minf(67.6, plan.last - 1.0), wall_offset)
	for z: float in [5.0, 9.4, 13.8, 18.2, 22.6, 43.4, 47.8, 52.2, 56.6, 61.0, 65.4]:
		if not plan.in_path(side, z, 3.1) and posmod(floori(z) + index, 5) == 0:
			plot.add_model("street_tree", z, side * (ROAD + 2.05), 1.62)

static func _wheat(plot: Plot, side: int, plan: Village) -> void:
	var start := plot.start
	var range_ := plan.field_band(side)
	var offset_base: float = plot.run.drivable_half_width
	var bounds := Plot.mesh_for("villageWheat").get_aabb()
	for span in plan.spans(side, 1.7, 1.8):
		var length_ := span.y - span.x
		if length_ < 4.0:
			continue
		var count := maxi(1, roundi(length_ / 9.4))
		var step := length_ / count
		# Les sillons restent rectilignes quand la chaussée tourne dans la parcelle.
		var edge := side * Grid.center_at(start + span.x)
		for z in range(ceili(span.x), ceili(span.y), Grid.STEP):
			edge = maxf(edge, side * Grid.center_at(start + z))
		edge = maxf(edge, side * Grid.center_at(start + span.y))
		var inside := edge + offset_base + range_.x
		var outside := side * Grid.center_at(start + 0.5 * (span.x + span.y)) + offset_base + range_.y
		var rows := floori((outside - inside) / 1.72)
		for row in rows:
			if plot.budget_spent():
				await plot.placement_resumed
			# Classer les sillons à la construction pour éviter une bascule visible en roulant.
			var across := (row + 0.5) * 1.72
			var key := "villageWheatFar" if range_.x + across >= 24.0 else "villageWheat"
			var x := side * (inside + across)
			for i in count:
				var z := start + span.x + (i + 0.5) * step
				var front_z := z - step * 0.47
				var back_z := z + step * 0.47
				var front_y := Terrain.height_at(x - Grid.center_at(front_z), front_z, plot.run)
				var back_y := Terrain.height_at(x - Grid.center_at(back_z), back_z, plot.run)
				var axis := Vector3(0, back_y - front_y, front_z - back_z)
				var size := Vector3(1.0, 0.92 + 0.13 * plot.rng.next(), axis.length() / bounds.size.z)
				var basis := Basis.looking_at(axis) * Basis.from_scale(size)
				var origin := Vector3(x, plot.grid.height(x, z, false) - 0.028, start - z) - basis * (bounds.get_center() * Vector3(1, 0, 1))
				var pose := Transform3D(basis, origin)
				if plot.layout.is_clear((pose * bounds).grow(0.10)):
					plot.add_pose(key, pose)
