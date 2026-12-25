extends RefCounted
## La clairière suit plusieurs tronçons. Le Cerf et le rond de sorcière
## n'appartiennent qu'à celui qui contient le milieu de la rencontre.

const Road := preload("res://arcade/road.gd")
const Model := preload("res://view/giants/stag.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Flora := preload("res://view/biomes/ground_flora.gd")
const APPROACH := 156.0
const EXIT := 96.0
const DISTANCE := 41.0
const RIDGE := 3.2
const YAW := 0.10

var center: float
var stag: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	var depth := absf(z - center)
	var across := absf(offset)
	# Le fond du vallon remonte derrière les sapins, de part et d'autre.
	var rise := smoothstep(80.0, 145.0, across) * (1.0 - smoothstep(154.0, 221.0, across))
	y += rise * (16.0 + 5.0 * sin(z * 0.073)) * (1.0 - smoothstep(42.0, 88.0, depth))
	# Les quatre sabots reposent à la même hauteur de chaque côté d'une
	# couture. Le talus découvert descend doucement vers l'accotement.
	var weight := smoothstep(12.0, 21.0, -offset) * (1.0 - smoothstep(96.0, 124.0, -offset))
	var bank := RIDGE * smoothstep(13.0, 29.0, -offset)
	return lerpf(y, bank, weight * (1.0 - smoothstep(23.0, 70.0, depth)))


func populate(plot) -> void:
	var local: float = center - plot.start
	# Réserver aussi le cercle de champignons dans le tronçon voisin.
	var ring_x: float = Road.road_x(center - 14.0) - 25.0 - plot.road_expansion
	plot.layout.reserve_landform(AABB(Vector3(ring_x - 4.7, -1.0, 9.3 - local), Vector3(9.4, 8.0, 9.4)))
	if local >= 0.0 and local < plot.CHUNK:
		stag = Model.new()
		stag.name = "Cerf"
		stag.position = Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, RIDGE - 0.12, -local)
		stag.rotation.y = YAW
		plot.add_child(stag)
		await _fairy_ring(plot, ring_x)
	for side: int in [-1, 1]:
		for z: float in [12.0, 48.0]:
			plot.add_model("road_reflector", z, side * (plot.ROAD + 1.10), 1.0, atan(Road.road_slope(plot.start + z)))
		await _woods(plot, side)
		await _undergrowth(plot, side)


func _woods(plot, side: int) -> void:
	# La lisière gauche s'écarte pendant l'approche. Les grands sapins
	# passent derrière le Cerf, puis reviennent à la route après les bois.
	for row: float in [16.0, 25.0, 35.0, 46.0, 58.0, 72.0, 86.0, 100.0, 117.0, 136.0]:
		if plot.budget_spent():
			await plot.placement_resumed
		for i in 7:
			var z: float = (i + 0.30 + 0.4 * plot.rng.next()) * plot.CHUNK / 7.0
			var x: float = row + 4.0 * (plot.rng.next() - 0.5)
			var along: float = plot.start + z - center
			if side < 0:
				var opening := smoothstep(-149.0, -104.0, along) * (1.0 - smoothstep(26.0, 57.0, along))
				var edge := lerpf(34.0, DISTANCE + 26.0, smoothstep(-57.0, -17.0, along))
				if x < opening * edge:
					continue
			# Les arbres les plus proches restent sous la caméra en virage.
			var size: float = (10.0 + 0.18 * x) * (0.67 + 0.58 * plot.rng.next())
			if side < 0 and x > 67.0:
				size += 8.0 * (1.0 - smoothstep(25.0, 60.0, absf(along)))
			plot.add_model("fir%d" % plot.rng.variant(), z, side * x, size, TAU * plot.rng.next(),
				plot.Placement.Support.GROUND, "", 0.0, 0.24)


func _undergrowth(plot, side: int) -> void:
	# De jeunes sapins relient les fûts de la lisière au tapis de fougères.
	if side < 0:
		for i in 12:
			if plot.budget_spent():
				await plot.placement_resumed
			var z: float = (i + 0.5) * 6.0
			var depth: float = absf(plot.start + z - center)
			var edge := lerpf(62.0, 25.0, smoothstep(13.0, 52.0, depth))
			for j in 3:
				plot.add_model("fir%d" % plot.rng.variant(), z, -edge - 10.0 * j, 6.5 + 6.0 * plot.rng.next(),
					2.4 * i, plot.Placement.Support.GROUND, "", 0.0, 0.24)
	plot.add_model("forest_log", 34.0, side * 14.5, 1.32, side * 0.93, plot.Placement.Support.GROUND, "", 0.0, 0.78)
	for i in 5:
		var z: float = 6.0 + i * 13.8 + plot.rng.next() * 4.0
		var clump := Vector2(z, side * (12.5 + 4.0 * plot.rng.next()))
		plot.add_model("bilberry", z - 3.4, side * 12.2, 1.18, 1.7 * i)
		await plot.add_patch("fern_bank", clump, Vector2(5.8, 3.5), 7, 1.6)
		await plot.add_patch("mushroom_ring" if i % 2 == 0 else "heather",
			clump + Vector2(2.4, side * 1.3), Vector2(3.2, 2.8), 4, 1.4)
		if side < 0:
			await plot.add_patch("fern_bank", Vector2(z, -33.0), Vector2(6.4, 6.0), 9, 2.7)
			await plot.add_patch("heather", Vector2(z, -22.0), Vector2(5.5, 3.1), 6, 2.2)


func _fairy_ring(plot, x: float) -> void:
	# Un pied par échantillon de terrain pour épouser la pente, même si
	# le cercle déborde sur le tronçon précédent.
	var ring := Shape.new()
	for i in 17:
		if plot.budget_spent():
			await plot.placement_resumed
		var angle := TAU * i / 17.0
		var z := center - 14.0 + sin(angle) * 4.0
		var foot := Vector3(x + cos(angle) * 4.0, 0.0, plot.start - z)
		foot.y = plot.grid.height(foot.x, z, false) - 0.055
		Flora.cap(ring, foot, 0.70 + 0.32 * sin(i * 2.37), angle)
	plot.add_mesh(ring.mesh(), "RondDeSorcière")


func sample(time: float, reduced_motion: bool) -> void:
	if stag:
		stag.sample(time, reduced_motion)
