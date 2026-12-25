extends RefCounted
## Le pâturage se prolonge sur les tronçons voisins, y compris si la borne
## des 500 m tombe exactement sur une couture du terrain.

const Road := preload("res://arcade/road.gd")
const Model := preload("res://view/giants/ram.gd")
const APPROACH := 108.0
const EXIT := 76.0
const RIDGE := 5.3
const DISTANCE := 43.0
const MILL_AHEAD := 38.0

var center: float
var ram: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	# La croupe herbeuse reste horizontale sous les quatre sabots, puis
	# rejoint les collines et la bande d’herbe au bord de la chaussée.
	var depth := absf(z - center)
	var weight := smoothstep(12.0, 30.0, -offset) * (1.0 - smoothstep(62.0, 83.0, -offset))
	return lerpf(y, RIDGE, weight * (1.0 - smoothstep(22.0, 64.0, depth)))


func populate(plot) -> void:
	var local: float = center - plot.start
	var length: float = plot.CHUNK
	if local >= 0.0 and local < length:
		ram = Model.new()
		ram.name = "Bélier"
		ram.position = Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, RIDGE - 0.14, -local)
		ram.rotation.y = 0.40
		plot.add_child(ram)
	# Garder le disque des ailes dans la parcelle, y compris dans les virages.
	var mill := local + MILL_AHEAD
	if mill >= 0.0 and mill < length:
		plot.add_model("windmill", clampf(mill, 11.0, length - 11.0), -22.5, 2.0, -0.34)
	# Murets, troupeau et foin donnent l’échelle. Le côté du bélier reste
	# dégagé sur toute l’approche et aucun animal ne traverse la route.
	for i in 3:
		if plot.budget_spent():
			await plot.placement_resumed
		var z := 4.0 + i * 23.0
		plot.add_field_wall(z, z + 19.0, -11.2)
		for j in 2:
			plot.add_model("ewe", z + 4.6 + j * 6.4, -14.1 - plot.rng.next() * 3.8,
				0.96 + plot.rng.next() * 0.39, plot.rng.next() * TAU, plot.Placement.Support.GROUND, "graze")
		var field: float = plot.rng.next()
		if field > 0.45:
			plot.add_model("hay_bales", z + 2.0 + 13.0 * field, 15.6 + 5.5 * plot.rng.next(), 1.14, 1.13 * i)
		plot.add_model("tree%d" % i, z + 5.0, 23.0 + plot.rng.next() * 13.0, 5.8, i * 1.6,
			plot.Placement.Support.GROUND, "", 0.0, 0.27)
		# Quelques bouquets sur la pente, sous la ligne des sabots.
		await plot.add_patch("meadow_bloom", Vector2(z + 9.0, -20.0), Vector2(8.0, 3.6), 13, 1.9)
		plot.add_model("wild_rose", z + 8.0, -19.0 - 4.0 * field, 1.6, 3.7 * i)
		for side: int in [-1, 1]:
			await plot.add_patch("meadow_bloom", Vector2(z + 9.0, 10.4 * side), Vector2(9.0, 0.86), 14, 1.4)
			plot.add_model("wild_rose", z + 1.5, 12.6 * side, 1.05, 2.4 * i)
			plot.add_model("road_reflector", z, side * (plot.ROAD + 0.99), 1.0, atan(Road.road_slope(plot.start + z)))
		await plot.add_patch("meadow_wheat", Vector2(z + 10.5, 14.0), Vector2(10.0, 2.4), 16, 1.5)
	plot.add_model("hay_bales", 35.5, -17.8, 1.2, 0.34)
	for i in 6:
		if plot.budget_spent():
			await plot.placement_resumed
		var z := 8.0 + 10.5 * i
		if absf(z - local) > 31.0:
			plot.add_model("tree%d" % (i % 4), z, -37.0 - 16.0 * plot.rng.next(), 4.5 + plot.rng.next() * 2.5,
				i * 2.13, plot.Placement.Support.GROUND, "", 0.0, 0.25)
	plot.add_model("swallow", 29.0, -16.5, 1.35, 0.0, plot.Placement.Support.AIR, "dart", 7.8)


func sample(time: float, reduced_motion: bool) -> void:
	if ram:
		ram.sample(time, reduced_motion)
