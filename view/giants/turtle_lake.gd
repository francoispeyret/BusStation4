extends RefCounted
## Le bras d’eau suit la route mais la Tortue garde un seul repère sur le fond plat.

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Model := preload("res://view/giants/turtle.gd")
const APPROACH := 128.0
const EXIT := 92.0
const DISTANCE := 49.0
const YAW := 0.46
const DEPTH := Model.WATERLINE
const WATER_Y: float = Terrain.WATER_LEVELS["mesa"] + Terrain.GROUND_Y

var center: float
var turtle: Model


func _init(center_z: float) -> void:
	center = center_z


# Distance positive dans l’eau. La découpe du sol, l’écume et les emprises
# des plantes partagent ce contour, même à la jonction de deux tronçons.
func shore_distance(offset: float, z: float) -> float:
	var x := -offset
	if x < 2.0 or x > 125.0:
		return -20.0
	var along := z - center
	var bank := x - 16.2 - 1.05 * sin(along * 0.108) - 0.62 * cos(along * 0.19)
	# La rangée à 88 m, décalée de ±7,2 m, reste au fond sous les pattes arrière.
	var cliff := 107.0 + 5.2 * sin(along * 0.072) + 2.5 * cos(along * 0.14) - x
	var ends := 80.0 - absf(along + 9.0) - 0.012 * (x - DISTANCE) * (x - DISTANCE) + 3.0 * sin(0.17 * x)
	return minf(minf(bank, cliff), ends)


func height(y: float, offset: float, z: float) -> float:
	var distance := shore_distance(offset, z)
	# Le lac ordinaire peut déboucher dans celui de la Tortue.
	var edge := minf(y, WATER_Y)
	if distance >= 0.0:
		return lerpf(edge, WATER_Y - DEPTH, smoothstep(0.0, 2.0, distance))
	# Laisser intacte la première rangée au-delà de l’accotement roulable.
	var slope := smoothstep(-10.0, 0.0, distance) * smoothstep(12.5, 14.5, -offset)
	return lerpf(y, edge, slope)


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		turtle = Model.new()
		turtle.name = "Tortue"
		turtle.position = Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, WATER_Y - DEPTH, -local)
		turtle.rotation.y = YAW
		plot.add_child(turtle)
		# Deux condors au-dessus du bras d’eau donnent l’échelle de la tête.
		var flight := clampf(local + 24.0, 12.0, plot.CHUNK - 24.0)
		plot.add_model("condor", flight, -22.0, 1.45, 0.0, plot.Placement.Support.AIR, "soar", 24.5)
		plot.add_model("condor", flight + 10.0, -30.0, 1.08, 0.0, plot.Placement.Support.AIR, "soar", 21.0)
	if plot.budget_spent():
		await plot.placement_resumed
	# Repousser les tables de grès sur la rive lointaine. Du côté droit, on
	# conserve les buttes, cheminées et cactus de la Mésa jusqu’à la route.
	plot.add_model("sandstoneButte%d" % plot.rng.variant(), 30.0 + plot.rng.next() * 14.0, -137.0,
		0.72 + 0.27 * plot.rng.next(), 0.35)
	plot.add_model("sandstoneButte%d" % plot.rng.variant(), 29.0 + plot.rng.next() * 11.0, 62.0, 1.05)
	plot.add_model("rock_lizard", 26.0, plot.ROAD + 2.8, 1.18, 0.49, plot.Placement.Support.GROUND, "crawl")
	for i in 3:
		if plot.budget_spent():
			await plot.placement_resumed
		var z: float = 10.0 + i * 23.0 + plot.rng.next() * 3.0
		var hoodoo := "mesa_hoodoo" if posmod(plot.index + i, 2) else "mesa_hoodoo_alt"
		plot.add_model(hoodoo, z, 22.0 + plot.rng.next() * 9.0, 0.88 + 0.42 * plot.rng.next(), 1.6 * i)
		plot.add_model("cactus%d" % plot.rng.variant(), z - 4.0, 14.6, 1.04, 0.7 * i)
		plot.add_model("cactus%d" % plot.rng.variant(), z + 6.0, 19.0, 0.88, 1.2 * i)
		await plot.add_patch("mesa_scrub", Vector2(z, 14.9), Vector2(6.7, 3.0), 6, 1.18)
		await plot.add_patch("sandstone_scree", Vector2(z + 4.0, 24.5), Vector2(4.0, 2.9), 4, 1.25)
		# Petites pierres et rosettes près de l’eau, sans masquer les pattes.
		await plot.add_patch("sandstone_scree", Vector2(z, -12.9), Vector2(4.5, 0.95), 3, 0.78)
		await plot.add_patch("mesa_scrub", Vector2(z + 6.2, -11.9), Vector2(3.0, 0.9), 4, 0.83)
		if absf(z - local) > 48.0:
			plot.add_model("cactus%d" % plot.rng.variant(), z - 4.0, -12.0, 0.78, 1.2 * i)
			plot.add_model(hoodoo, z, -119.0, 1.3, 0.9 * i)
	for side: int in [-1, 1]:
		for z: float in [12.0, 48.0]:
			plot.add_model("road_reflector", z, side * (plot.ROAD + 1.10), 1.0, atan(Road.road_slope(plot.start + z)))


func sample(time: float, reduced_motion: bool) -> void:
	if turtle:
		turtle.sample(time, reduced_motion)
