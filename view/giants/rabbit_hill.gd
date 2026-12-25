extends RefCounted
## Le Lapin repose sur la neige à droite de la route. Le refuge au premier plan
## et les deux rangées de sapins à gauche donnent l’échelle de la rencontre.

const Road := preload("res://arcade/road.gd")
const Model := preload("res://view/giants/rabbit.gd")
const APPROACH := 168.0
const EXIT := 110.0
const DISTANCE := 47.0
const RIDGE := 5.5
const BASE := RIDGE - 0.12
const YAW := -1.06

var center: float
var rabbit: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	# La même assise se prolonge sur les tronçons voisins, jusque sous
	# les pattes avant et les grands pieds repliés. Seul le talus ondule.
	if offset <= 12.0:
		return y
	var along := z - center
	var bank := smoothstep(12.0, 26.0 + 1.7 * sin(along * 0.17), offset)
	var drift := (0.54 * sin(along * 0.13) + 0.35 * cos(offset * 0.38 + along * 0.22))
	drift *= 1.0 - smoothstep(22.0, 28.0, offset)
	var shelf := smoothstep(12.0, 20.0, offset) * (1.0 - smoothstep(93.0, 139.0, offset))
	var rise := smoothstep(-100.0, -46.0, along) * (1.0 - smoothstep(27.0, 86.0, along))
	return lerpf(y, (RIDGE + drift) * bank, shelf * rise)


func populate(plot) -> void:
	var local: float = center - plot.start
	var x: float = Road.road_x(center) + DISTANCE + plot.road_expansion
	var origin := Vector3(x, BASE, -local)
	# L’emprise existe aussi lorsque seul le tronçon voisin est chargé.
	plot.layout.reserve_landform(AABB(origin - Vector3(19, 1, 19), Vector3(38, 42, 38)))
	if local >= 0.0 and local < plot.CHUNK:
		rabbit = Model.new()
		rabbit.name = "Lapin"
		rabbit.position = origin
		rabbit.rotation.y = YAW
		plot.add_child(rabbit)
	if plot.budget_spent():
		await plot.placement_resumed
	# Décaler ensemble le chalet et ses skis si la façade tombe sur une couture.
	var cabin := local - 31.0
	if cabin >= 0.0 and cabin < plot.CHUNK:
		cabin = clampf(cabin, 5.5, plot.CHUNK - 5.5)
		var offset := Road.road_x(center) + DISTANCE - Road.road_x(plot.start + cabin)
		plot.add_model("snowChalet0", cabin, offset + 3.0, 1.11, 0.52, plot.Placement.Support.FOUNDATION)
		plot.add_model("snow_rack", cabin, offset + 9.5, 1.23, 0.67, plot.Placement.Support.FOUNDATION)
	await _peaks(plot)
	for side: int in [-1, 1]:
		for z: float in [7.0, 31.0, 55.0]:
			plot.add_model("snowPole0", z, side * (plot.ROAD + 1.49))
	plot.add_model("snow_hare", 22.0, -13.1, 1.12, 0.0, plot.Placement.Support.GROUND, "hop")
	if plot.index % 2 == 0:
		plot.add_model("skier%d" % plot.rng.variant(), 46.0, -15.6, 1.0, 0.0, plot.Placement.Support.GROUND, "ski")
	await _spruces(plot)
	for i in 5:
		var z := 7.0 + i * 14.0
		for side: int in [-1, 1]:
			var drift := Vector2(z, side * (14.0 + 3.0 * plot.rng.next()))
			await plot.add_patch("snow_grass", drift, Vector2(5.5, 3.1), 5, 1.05)
			await plot.add_patch("snow_rocks", drift + Vector2(2.2, side * 4.1), Vector2(4.5, 3.5), 2, 1.4)
		# Quelques blocs couverts de neige soulignent la crête au premier plan.
		await plot.add_patch("snow_rocks", Vector2(z, 26.0 + 2.0 * sin(z)), Vector2(4.0, 3.0), 2, 1.85)


func _peaks(plot) -> void:
	# Les aiguilles se dressent à gauche, le ciel reste libre derrière les oreilles.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([plot.index, "snow"])
	var extents: Array[AABB] = []
	for i in 2:
		if plot.budget_spent():
			await plot.placement_resumed
		var site := Vector2(rng.randf_range(-83.0, -58.0), 23.0 + 29.0 * i)
		var size := Vector3(22.0, rng.randf_range(31.0, 52.0), 19.0) * (1.0 - 0.27 * i)
		plot.Landforms._append_peak(plot.relief, plot.grid, plot.CHUNK, "snow", rng,
			plot.Landforms.PIGMENTS["snow"], 0.88, extents, site, size)
	for extent in extents:
		plot.layout.reserve_landform(extent)


func _spruces(plot) -> void:
	for row: float in [-19.0, -33.0, 19.0, 35.0, 83.0]:
		if plot.budget_spent():
			await plot.placement_resumed
		for i in 7:
			var z: float = (i + 0.32 + plot.rng.next() * 0.36) * plot.CHUNK / 7.0
			var along: float = plot.start + z - center
			if row > 0.0 and row < 70.0 and along > -138.0 and along < 54.0:
				continue
			var offset: float = row + 7.0 * (plot.rng.next() - 0.5)
			var size: float = (0.74 + 0.76 * plot.rng.next()) * (1.32 if row < -25.0 else 1.0)
			if row > 70.0:
				size *= 1.9
			plot.add_model("snowSpruce%d" % plot.rng.variant(), z, offset, size, plot.rng.next() * TAU,
				plot.Placement.Support.GROUND, "", 0.0, 0.28)


func sample(time: float, reduced_motion: bool) -> void:
	if rabbit:
		rabbit.sample(time, reduced_motion)
