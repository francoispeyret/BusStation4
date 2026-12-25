extends RefCounted
## Le Fennec et ses deux bassins gardent le même repère, même dans un virage.

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Model := preload("res://view/giants/fennec.gd")
const APPROACH := 144.0
const EXIT := 104.0
const DISTANCE := 49.0
const YAW := 0.78
const WATER_Y: float = Terrain.WATER_LEVELS["desert"] + Terrain.GROUND_Y
const INNER := Vector2(0.0, 4.6)
const MIRROR := Vector2(-10.0, 34.0)

var center: float
var fennec: Model
var _origin_x: float


func _init(center_z: float) -> void:
	center = center_z
	_origin_x = Road.road_x(center) - DISTANCE


func _margin(offset: float, z: float) -> float:
	return minf(minf(-offset - 12.5, 92.0 + offset), 68.0 - absf(z - center))


func shore_distance(offset: float, z: float) -> float:
	var margin := _margin(offset, z)
	var natural := (1.05 - Terrain.oasis(offset, z)) * 8.0
	if margin <= 0.0:
		return natural
	# La queue abrite la petite source. Une seconde nappe reste visible
	# depuis la chaussée, à travers les deux bouquets de palmes.
	var point := Vector2(Road.road_x(z) + offset - _origin_x, center - z).rotated(YAW)
	var spring := (1.0 - ((point - INNER) / Vector2(6.0, 5.5)).length()) * 5.5
	var lake := (1.0 - ((point - MIRROR) / Vector2(24.0, 8.3)).length()) * 8.3
	lake += 0.72 * sin(point.x * 0.33) + 0.44 * cos(point.y * 0.57)
	# Refermer une éventuelle oasis ordinaire avant le plateau des appuis.
	return maxf(minf(natural, 4.0 - margin), minf(maxf(spring, lake), margin - 4.0))


func height(y: float, offset: float, z: float) -> float:
	var along := z - center
	var across := absf(offset)
	# Les dunes lointaines descendent derrière les oreilles. Le relief
	# ordinaire reprend avant la première et la dernière couture du site.
	var far := smoothstep(82.0, 112.0, across) * (1.0 - smoothstep(141.0, 220.0, across))
	var ridge := smoothstep(-136.0, -72.0, along) * (1.0 - smoothstep(56.0, 96.0, along))
	y = lerpf(y, 15.0 + 5.0 * cos(along * 0.063 + offset * 0.049), far * ridge)
	var margin := _margin(offset, z)
	if margin <= 0.0:
		return y
	var distance := shore_distance(offset, z)
	var bank := lerpf(Terrain.GROUND_Y, WATER_Y, smoothstep(-0.7, 0.0, distance))
	var bed := bank - clampf(distance * 0.25, 0.0, 1.65)
	return lerpf(y, bed, smoothstep(0.0, 4.0, margin))


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		fennec = Model.new()
		fennec.name = "Fennec"
		fennec.position = Vector3(_origin_x - plot.road_expansion, Terrain.GROUND_Y - 0.08, -local)
		fennec.rotation.y = YAW
		plot.add_child(fennec)
		# La pyramide s'inscrit au-dessus de la croupe, à gauche du visage.
		plot.add_model("pyramid0", clampf(local, 21.0, 51.0), -114.0, 1.09, -0.78)
	if plot.budget_spent():
		await plot.placement_resumed
	var trail := local - 30.0
	if trail >= 0.0 and trail < plot.CHUNK:
		var step := clampf(trail, 9.0, 52.0)
		for i in 2:
			var z := step + 9.0 * i
			var offset := _origin_x - 31.0 - 4.0 * i - Road.road_x(plot.start + z)
			plot.add_model("dromedary", z, offset, 1.28 - 0.19 * i, 0.16, plot.Placement.Support.GROUND, "desert_walk")
	# Ces palmes surplombent l’eau. Vérifier la terre ferme au pied du
	# tronc et réserver la couronne avant de planter les roseaux.
	for palm: Vector3 in [Vector3(-6.3, -1.2, 0.64), Vector3(-3.8, -3.6, 0.46),
			Vector3(-0.2, -4.4, 0.65), Vector3(7.5, 2.7, 0.57), Vector3(7.4, 6.7, 0.42),
			Vector3(-7.3, 8.3, 0.53), Vector3(-4.4, 10.1, 0.33), Vector3(3.2, 11.4, 0.33)]:
		_plant_palm(plot, palm)
	for i in 18:
		var angle := i * TAU / 18.0
		var point := INNER + Vector2(cos(angle) * 7.6, sin(angle) * 7.2)
		var site := _site(plot, point)
		if site.x >= 0.0 and site.x < plot.CHUNK:
			await plot.add_patch("oasis_reeds", site, Vector2(1.3, 1.0), 5, 0.55)
			await plot.add_patch("sandstone_scree", site, Vector2(1.7, 1.2), 2, 0.46)
	# Palmes sur les flancs, papyrus bas au premier plan. Chaque touffe
	# appartient au tronçon de son pied et suit sa facette de terrain.
	for palm: Vector3 in [Vector3(-36, 31, 1.12), Vector3(-32, 25, 0.81), Vector3(-31, 18, 1.14),
			Vector3(-38, 42, 0.89), Vector3(-26, 49, 0.72), Vector3(18, 30, 0.70), Vector3(22, 23, 1.08),
			Vector3(-23, 21, 0.77), Vector3(-16, 20, 0.66), Vector3(12, 21, 0.57),
			Vector3(-33, 47, 1.1), Vector3(-5, 48, 0.70), Vector3(-17, 47, 0.87)]:
		var site := _site(plot, Vector2(palm.x, palm.y))
		if site.x < 0.0 or site.x >= plot.CHUNK or site.y > -13.0:
			continue
		plot.add_model("oasis_palm", site.x, site.y, palm.z, palm.x, plot.Placement.Support.GROUND, "", 0.0, 0.31)
		await plot.add_patch("oasis_reeds", site, Vector2(4.3, 3.4), 8, 1.13)
		await plot.add_patch("sandstone_scree", site, Vector2(4.8, 4.3), 4, 1.08)
	for i in 13:
		var angle := i * TAU / 13.0
		var point := MIRROR + Vector2(cos(angle) * 28.0, sin(angle) * 11.5)
		var site := _site(plot, point)
		if site.x >= 0.0 and site.x < plot.CHUNK and site.y < -13.0:
			await plot.add_patch("oasis_reeds", site, Vector2(3.1, 2.4), 6, 0.86)
	# L'autre côté retrouve les ruines et les bouquets de graminées du Désert.
	plot.add_model("desert_ruin", 35.0, 16.2, 1.1, 0.42, plot.Placement.Support.FOUNDATION)
	plot.add_model("desert_jars", 29.0, 12.5, 1.04, 0.59)
	for side: int in [-1, 1]:
		for z: float in [12.0, 48.0]:
			plot.add_model("road_reflector", z, side * (plot.ROAD + 1.10), 1.0, atan(Road.road_slope(plot.start + z)))
		for i in 4:
			var verge := Vector2(8.0 + 18.0 * i, side * 12.6)
			await plot.add_patch("dune_grass", verge, Vector2(6.5, 1.7), 6, 1.03)
			await plot.add_patch("sandstone_scree", verge + Vector2(3.0, side * 3.5), Vector2(3.4, 2.3), 3, 0.85)


func _plant_palm(plot, palm: Vector3) -> void:
	var site := _site(plot, Vector2(palm.x, palm.y))
	if site.x < 0.0 or site.x >= plot.CHUNK:
		return
	var z: float = plot.start + site.x
	var x: float = Road.road_x(z) + site.y - plot.road_expansion
	if plot.grid.is_wet("desert", x, z):
		return
	var foot := Vector3(x, plot.grid.height(x, z) - 0.10, -site.x)
	var pose := Transform3D(Basis(Vector3.UP, palm.x).scaled(Vector3.ONE * palm.z), foot)
	var crown: AABB = pose * plot.mesh_for("oasis_palm").get_aabb()
	if crown.end.z > 0.0 or crown.position.z < -plot.CHUNK or not plot.layout.is_clear(crown):
		return
	plot.layout.reserve_landform(crown)
	plot.add_pose("oasis_palm", pose)


func _site(plot, point: Vector2) -> Vector2:
	# _add applique déjà l'élargissement de la route à cinq voies.
	var delta := point.rotated(-YAW)
	var z := center - delta.y
	return Vector2(z - plot.start, _origin_x + delta.x - Road.road_x(z))


func sample(time: float, reduced_motion: bool) -> void:
	if fennec:
		fennec.sample(time, reduced_motion)
