extends RefCounted
## La route longe la grève. Le phare et sa maison appartiennent à la
## coquille, le poste de secours à la bande de sable au-delà du géant.

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Model := preload("res://view/giants/hermit_crab.gd")
const APPROACH := 144.0
const EXIT := 110.0
const DISTANCE := 49.0
const YAW := -1.37
const WATER_Y: float = Terrain.WATER_LEVELS["beach"] + Terrain.GROUND_Y

var center: float
var crab: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	# Garder la laisse de mer et les premières facettes de sable. Le fond
	# atteint sa pleine profondeur plus tôt sous les pattes côté plage.
	if y >= WATER_Y:
		return y
	var depth := smoothstep(1.5, 6.0, Terrain.shore_distance("beach", offset, z))
	return lerpf(y, WATER_Y - Model.WATERLINE, depth * (1.0 - smoothstep(32.0, 68.0, absf(z - center))))


func populate(plot) -> void:
	var local: float = center - plot.start
	var origin := Vector3(Road.road_x(center) + DISTANCE + plot.road_expansion, WATER_Y - Model.WATERLINE, -local)
	# Les pinces et la pointe de la coquille peuvent déborder sur les tronçons voisins.
	plot.layout.reserve_landform(AABB(origin - Vector3(21, 0, 26), Vector3(42, 32, 52)))
	if local >= 0.0 and local < plot.CHUNK:
		crab = Model.new()
		crab.name = &"Bernard-l’ermite"
		crab.position = origin
		crab.rotation.y = YAW
		plot.add_child(crab)
	if plot.budget_spent():
		await plot.placement_resumed
	await _headlands(plot)

	# Décaler ensemble le poste et son palmier si la cible tombe sur une couture.
	var station := local + 24.0
	if station >= 0.0 and station < plot.CHUNK:
		station = clampf(station, 7.0, plot.CHUNK - 13.0)
		if not plot.add_model("lifeguard_station", station, 12.7, 0.96, 0.12, plot.Placement.Support.FOUNDATION):
			plot.add_model("lifeguard_station", station, 12.6, 0.77, 0.0, plot.Placement.Support.FOUNDATION)
		_palm(plot, station + 8.0)
		plot.add_model("gull", station, 20.0, 1.32, 0.0, plot.Placement.Support.AIR, "glide", 9.5)
		plot.add_model("gull", station + 9.0, 24.0, 1.09, 0.0, plot.Placement.Support.AIR, "glide", 12.5)

	plot.add_model("shore_crab", 28.0, 15.8, 1.17, 0.18, plot.Placement.Support.GROUND, "scuttle")
	for i in 4:
		if plot.budget_spent():
			await plot.placement_resumed
		var z: float = 7.0 + 18.0 * i + plot.rng.next() * 3.0
		var along := z - local
		plot.add_model("seaCliff%d" % plot.rng.variant(), z, -21.0 - plot.rng.next() * 10.0,
			0.96 + plot.rng.next() * 0.5, plot.rng.next() * TAU)
		await plot.add_patch("beach_stones", Vector2(z, -14.5), Vector2(5.2, 2.8), 5, 1.02)
		# La bande ouverte à l'approche laisse voir les pinces jusqu'à l'eau.
		if i % 2 == 0 and (along < -115.0 or along > 53.0):
			_palm(plot, z)
		plot.add_model("seaFoam0", z, Terrain.tide(plot.start + z) + 2.1, 0.94, 0.09, plot.Placement.Support.WATER)
		plot.add_model("driftwood", z + 3.0, 15.6, 0.87, -0.55)
		await plot.add_patch("sea_pink", Vector2(z, 13.5), Vector2(5.5, 2.5), 6, 1.08)


func _palm(plot, z: float) -> void:
	if not plot.add_model("beach_palm", z, 13.15, 1.0, PI * 0.5, plot.Placement.Support.GROUND, "", 0.0, 0.30):
		plot.add_model("beach_palm", z, 12.9, 0.82, PI * 0.5, plot.Placement.Support.GROUND, "", 0.0, 0.30)


func _headlands(plot) -> void:
	# Même roche que sur la Plage. Au large, les aiguilles sont plus basses
	# et plus espacées pour dégager la silhouette de la coquille.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([plot.index, "beach"])
	var extents: Array[AABB] = []
	var pigments: Array = plot.Landforms.PIGMENTS["beach"]
	var taper: float = plot.Landforms.RIDGE_TAPER["beach"]
	plot.Landforms._append_peak(plot.relief, plot.grid, plot.CHUNK, "beach", rng, pigments, taper, extents,
		Vector2(rng.randf_range(-66.0, -55.0), rng.randf_range(26.0, 46.0)), Vector3(22, rng.randf_range(26.0, 39.0), 22))
	if plot.budget_spent():
		await plot.placement_resumed
	var island := Vector2(rng.randf_range(98.0, 126.0), rng.randf_range(16.0, 45.0))
	# Depuis le virage, l’horizon reste libre entre les deux pinces.
	if absf(plot.start + island.y - center) > 54.0:
		plot.Landforms._append_peak(plot.relief, plot.grid, plot.CHUNK, "beach", rng, pigments, taper, extents,
			island, Vector3(9, rng.randf_range(7.0, 13.0), 11))
		if posmod(plot.index, 2):
			plot.Landforms._append_peak(plot.relief, plot.grid, plot.CHUNK, "beach", rng, pigments, taper, extents,
				island + Vector2(10, 17), Vector3(5, 7, 5))
	for extent in extents:
		plot.layout.reserve_landform(extent)


func sample(time: float, reduced_motion: bool) -> void:
	if crab:
		crab.sample(time, reduced_motion)
