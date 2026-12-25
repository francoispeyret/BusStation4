extends RefCounted
## Boulevards, îlots et vitrines. Les emprises de la finale du taxi sont réservées en premier.

const Plot := preload("res://view/biomes/scenery_plot.gd")
const Placement := Plot.Placement
const Road := Plot.Road
const Terrain := Plot.Terrain
const ROAD := Plot.ROAD
const Grid := Plot.Grid
const City := Plot.City
const CHUNK := Plot.CHUNK
const RoadsideLights := Plot.RoadsideLights
const CRASH_LOFT := Plot.CRASH_LOFT
const CITY_FRONT := Plot.CITY_FRONT
const CITY_BACK := Plot.CITY_BACK
const Lots := preload("res://view/biomes/city_lots.gd")
# Milieux de trajets entre deux éléments de mobilier (Z local, recul depuis la bordure).
# Chaque milieu est à trois mètres au moins de la rue transversale.
const CITY_NEAR_WALKS := [Vector2(3.65, 1.28), Vector2(17.95, 3.2), Vector2(22.65, 1.3)]
const CITY_FAR_WALKS := [Vector2(43.2, 1.35), Vector2(43.45, 3.2), Vector2(52.6, 1.7), Vector2(68.3, 1.35)]

static func populate(plot: Plot) -> void:
	var start := plot.start
	var from := 0.55
	var to := CHUNK - 0.55
	var first_lap := Terrain.lap_at(start)
	if Terrain.biome_at(start, plot.run) != "city":
		from = maxf(from, Road.z_for_lap(first_lap + 1) - start + 0.65)
	if Terrain.biome_at(start + CHUNK - 0.000001, plot.run) != "city":
		to = minf(to, Road.z_for_lap(first_lap + 1) - start - 0.65)
	var crossing := plot.grid.city_crossing
	var plaza_side := plot.grid.city_plaza
	var wide := City.widening(plot.run)
	var limits := Lots.limits(crossing)
	var crash_rows: Dictionary[int, int] = {}
	for lot in Lots.crash_lots(start, plot.run):
		var key := "%s%d" % [CRASH_LOFT, lot.row]
		var pose := lot.pose_at(start)
		var site := plot.layout.place(key, "city", Plot.mesh_for(key).get_aabb(), lot.z - start,
			pose.origin.x - Grid.center_at(lot.z), pose.basis, Placement.Support.DECK,
			pose.origin.y, Vector3.ZERO, false, 0.0, 0.0)
		if site:
			plot.add_pose(key, site.pose)
			crash_rows[lot.row] = lot.side
	for side: int in [-1, 1]:
		if plot.budget_spent():
			await plot.placement_resumed
		_furniture(plot, side, from, to, crossing, side == plaza_side)
		# Conserver les deux tirages avant les immeubles, puis choisir les trajets
		# une fois toutes les façades et leurs avancées réservées.
		var near_walkers := plot.rng.fork()
		var far_walkers := plot.rng.fork()
		for row in range(limits.size() - 1):
			if plot.budget_spent():
				await plot.placement_resumed
			if crossing and row == 2:
				continue
			var near := maxf(from, limits[row] + Lots.LOT_MARGIN)
			var far := minf(to, limits[row + 1] - Lots.LOT_MARGIN)
			if far - near < 5.2:
				continue
			var front := Lots.frontage(side, start + near, start + far, plot.run)
			if side == plaza_side and near < City.PLAZA_TO and far > City.PLAZA_FROM:
				front += City.PLAZA_FAR - City.BOULEVARD_SIDEWALK + 0.6
			var back := Lots.rear_edge(plot.run)
			var inner := Lots.inner_edge(front, back)
			if crash_rows.get(row) != side:
				_building(plot, side, near, far, front, inner, row, 0)
			if inner < back:
				_building(plot, side, near, far, inner + 0.88, back, row, 1)
			for i in City.AVENUES.size():
				var avenue: float = City.AVENUES[i] + wide
				var next: float = City.AVENUES[i + 1] + wide if i + 1 < City.AVENUES.size() else City.EDGE + wide
				var back_curb := City.AVENUE_HALF_WIDTH + City.SIDEWALK_WIDTH if i + 1 < City.AVENUES.size() else 0.0
				_building(plot, side, near, far, avenue + City.AVENUE_HALF_WIDTH + City.SIDEWALK_WIDTH + 0.60,
					next - back_curb - 0.65, row, i + 2)
		if plot.budget_spent():
			await plot.placement_resumed
		plot.add_walkers(side, CITY_NEAR_WALKS, near_walkers)
		plot.add_walkers(side, CITY_FAR_WALKS, far_walkers)

static func _building(plot: Plot, side: int, from: float, to: float, front: float, back: float, row: int, belt: int) -> void:
	var index := plot.index
	var start := plot.start
	if back - front < 5.8:
		return
	var z := 0.5 * (from + to)
	var x := side * 0.5 * (front + back)
	var palette := CITY_FRONT if belt == 0 else CITY_BACK
	var seed := hash(Vector3i(index, row + 13 * belt, side))
	var key: String = palette[posmod(seed, palette.size())]
	var face_boulevard := belt == 0
	if face_boulevard and key.begins_with("cityLoft") and posmod(row + index + side, 3) != 0:
		key = "cityCafe"
	elif key.begins_with("cityOffice") and posmod(row + 2 * index + belt, 3) == 1:
		key = "cityHotel"
	var yaw := side * PI * 0.5 if face_boulevard else (PI if belt % 2 == 0 else 0.0)
	var height := 0.91 + 0.20 * plot.rng.next()
	var dimensions := Vector3(to - from, height, back - front) if face_boulevard else Vector3(back - front, height, to - from)
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(dimensions)
	var model := Plot.mesh_for(key)
	var site := plot.layout.place(key, "city", model.get_aabb(), z, x - Grid.center_at(start + z), basis,
		Placement.Support.DECK, -0.07, Vector3.ZERO, false, 0.0, 0.0)
	if site:
		plot.add_pose(key, site.pose)
		var canopy := key.begins_with("cityShop") or key in ["cityCafe", "cityHotel"]
		if face_boulevard and (canopy or key.begins_with("cityLoft")):
			_shop_light(plot, side, z, to - from, front, canopy)

static func _shop_light(plot: Plot, side: int, z: float, width: float, front: float, awning: bool) -> void:
	var start := plot.start
	var center := start + z
	if plot.run.toll_clearway_at(center) or absf(center - Road.stop_z(Terrain.lap_at(center))) < 10.0:
		return
	# La source est placée devant la baie, y compris si le recul du bâtiment
	# empêche de poser le petit plan de lumière sur le trottoir.
	var kind := RoadsideLights.Kind.SHOP_RIGHT if side > 0 else RoadsideLights.Kind.SHOP_LEFT
	plot.light_mounts.append(Vector4(side * (front - 2.6), 1.73, -z, kind))
	# Une vitrine couvre au plus une maille. Même dans un virage, conserver
	# uniquement le sol commun aux deux extrémités et au sommet intermédiaire.
	var span := minf(0.18 * width, Grid.STEP * 0.5)
	var cut := floorf((center + span) / Grid.STEP) * Grid.STEP
	var curb := -INF
	var back := INF
	for at: float in [center - span, maxf(center - span, cut), center + span]:
		var edge: float = side * Grid.center_at(at) + plot.run.drivable_half_width
		curb = maxf(curb, edge + 0.48)
		back = minf(back, edge + City.BOULEVARD_SIDEWALK - 0.06)
	var reach := minf(back - curb, 2.45 if awning else 3.10)
	if reach < 1.0 or front - back > 1.9:
		return # Rue trop oblique ou vitrine en retrait derrière le parvis.
	var dimensions := Vector3(span, 1.0, reach * 0.5)
	var basis := Basis(Vector3.UP, side * PI * 0.5) * Basis.from_scale(dimensions)
	var origin := Vector3(side * (back - reach * 0.5), City.SIDEWALK_TOP + 0.028, -z)
	plot.add_pose("cityShopLight", Transform3D(basis, origin))

static func _furniture(plot: Plot, side: int, from: float, to: float, crossing: bool, plaza: bool) -> void:
	var index := plot.index
	var start := plot.start
	var curb: float = plot.run.drivable_half_width
	if crossing:
		add_prop(plot, "citySignal", 22.0 if side > 0 else 42.0, side * (curb + 1.28), PI if side > 0 else 0.0)
		add_prop(plot, "cityStreetBlade", 41.4 if side > 0 else 22.0, side * (curb + 3.26), side * PI * 0.5)
	for z in [7.6, 48.5, 64.0]:
		add_prop(plot, "cityStreetLamp", z, side * (curb + 0.66), PI if side > 0 else 0.0)
	for z in [12.4, 58.2]:
		var bloom := posmod(index + side + floori(z), 3) == 1
		add_prop(plot, "cityTreeBloom" if bloom else "cityTree", z, side * (curb + 2.45), side * PI * 0.5)
	if not crossing:
		add_prop(plot, "cityTreeBloom", 32.0, side * (curb + 2.45))
	add_prop(plot, "cityHydrant", 18.5, side * (curb + 0.56))
	add_prop(plot, "cityMailbox" if posmod(index + side, 2) else "cityNewspaper",
		15.7 if side < 0 else 65.8, side * (curb + 1.29), -side * PI * 0.5)
	add_prop(plot, "cityBench0", 5.0, side * (curb + 3.10), -side * PI * 0.5)
	if not plaza and posmod(index + side, 4) == 1:
		add_prop(plot, "metroEntrance0", 50.2, side * (curb + 2.7), side * PI * 0.5)
	if plaza:
		add_prop(plot, "cityFountain", 55.8, side * (curb + 9.0))
		add_prop(plot, "market_kiosk", 65.4, side * (curb + 10.7), side * PI * 0.5)
		add_prop(plot, "cityTreeBloom", 44.8, side * (curb + 6.7))
		add_prop(plot, "cityTree", 67.7, side * (curb + 6.7))
		for z in [45.4, 66.0]:
			add_prop(plot, "cityBollard", z, side * (curb + 4.65))
		plot.add_model("pigeon", 48.0, side * (ROAD + 11.0), 1.06, 0.0, Placement.Support.GROUND, "walk")
	var wide := City.widening(plot.run)
	for i in 2:
		var avenue: float = side * (City.AVENUES[i] + wide)
		for z in [8.4, 17.4, 47.4, 63.6]:
			if z < from + 2.5 or z > to - 2.5:
				continue
			var lane_side := 1 if posmod(index + floori(z) + i, 3) else -1
			var parked_x := avenue + lane_side * (City.AVENUE_HALF_WIDTH - 1.18)
			var curb_x := avenue + lane_side * (City.AVENUE_HALF_WIDTH + 0.38)
			var center := Grid.center_at(start + z)
			add_prop(plot, "cityParkedCar%d" % posmod(index + floori(z) + side, 2),
				z, parked_x - center, 0.0 if lane_side < 0 else PI, 0.0)
			if i == 0:
				add_prop(plot, "cityMeter", z, curb_x - center)
		for z in [19.9, 60.2]:
			var x := avenue + side * (City.AVENUE_HALF_WIDTH + 1.2) - Grid.center_at(start + z)
			add_prop(plot, "cityStreetLamp", z, x, PI if side > 0 else 0.0)
	if crossing:
		for i in City.AVENUES.size():
			var avenue: float = side * (City.AVENUES[i] + wide)
			var z := 40.1 if i % 2 == 0 else 23.8
			var center := Grid.center_at(start + z)
			add_prop(plot, "cityStreetBlade", z, avenue - center + side * (City.AVENUE_HALF_WIDTH + 0.9), PI * 0.5)

static func add_prop(plot: Plot, key: String, local_z: float, offset: float, yaw := 0.0, elevation := City.SIDEWALK_TOP) -> void:
	var model := Plot.mesh_for(key)
	var basis := Basis(Vector3.UP, yaw)
	var site := plot.layout.place(key, "city", model.get_aabb(), local_z, offset, basis,
		Placement.Support.DECK, elevation, Vector3.ZERO, false, 0.0, 0.0)
	if site:
		plot.add_pose(key, site.pose)
