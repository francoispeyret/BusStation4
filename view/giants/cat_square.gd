extends RefCounted
## La place occupe plusieurs parcelles. Seule celle du milieu instancie le décor.

const Road := preload("res://arcade/road.gd")
const Cat := preload("res://view/giants/seated_cat.gd")
const Square := preload("res://view/giants/clock_square.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const APPROACH := 108.0
const EXIT := 76.0
const DISTANCE := 43.0

# Trois groupes sur le coteau. Modèle, distance à gauche de l’axe au
# centre de la rencontre, recul vers la caméra, orientation et échelle.
const HILLSIDE := [
	["home-1_2", 98.0, 27.0, 0.02, 0.99],
	["village_cottage", 101.0, 16.0, 1.08, 1.32],
	["home-1_0", 109.0, 22.0, -0.44, 1.02],
	["tree2", 94.0, 20.0, -0.8, 7.3],
	["tree1", 109.0, 9.0, 1.2, 5.9],

	["home-1_1", 123.0, 11.0, -0.24, 1.04],
	["home-1_0", 126.0, 1.0, 0.06, 0.98],
	["home-1_2", 134.0, 17.0, -0.2, 1.06],
	["tree2", 143.0, 16.0, 0.2, 6.6],

	["home-1_0", 153.0, -1.0, -0.25, 1.06],
	["village_cottage", 151.0, -15.0, 1.27, 1.32],
	["home-1_1", 163.0, -12.0, 0.14, 0.95],
	["village_cottage", 175.0, 6.0, 1.03, 1.5],
	["tree2", 156.0, 7.0, 2.1, 8.2],
]

var center: float
var place: Model


# Le même assemblage sert à préchauffer les matériaux au garage.
class Model extends Node3D:
	static var buildings: Mesh
	var cat := Cat.new()

	func _init() -> void:
		if not buildings:
			buildings = Square.new().build()
		var houses := MeshInstance3D.new()
		houses.mesh = buildings
		houses.extra_cull_margin = 48.0
		houses.name = "Beffroi"
		add_child(houses)
		cat.name = "Chat"
		cat.add_contact_shadow()
		cat.position = Vector3(-1.5, Square.PAVEMENT, 1.2)
		cat.rotation.y = 0.25
		add_child(cat)


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	# La crête se raccorde au terrain courant avant la fin des tronçons dédiés.
	if offset < -98.0:
		var rise := smoothstep(98.0, 161.0, -offset) * (1.0 - smoothstep(172.0, 235.0, -offset))
		var ridge := 10.3 + 2.25 * sin((z - center) * 0.1)
		y += rise * ridge * (1.0 - smoothstep(26.0, 67.0, absf(z - center)))
	var weight := smoothstep(13.0, 22.0, -offset) * (1.0 - smoothstep(98.0, 120.0, -offset))
	return lerpf(y, -0.06, weight * (1.0 - smoothstep(46.0, 65.0, absf(z - center))))


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		place = Model.new()
		place.name = "PlaceHorloge"
		place.position = Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, 0.0, -local)
		place.rotation.y = 0.89
		# La longueur du cycle peut ramener le village dans un virage serré.
		# Reculer tout le parvis du seul dépassement, queue comprise.
		var cat := place.cat
		var body := cat.find_child("Body", true, false) as MeshInstance3D
		var footprint := (place.transform * cat.transform) * body.mesh.get_aabb().grow(1.2)
		for surface in Model.buildings.get_surface_count():
			for point: Vector3 in Model.buildings.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				footprint = footprint.expand(place.transform * point)
		var clearance := 0.0
		for depth in range(floori(footprint.position.z), ceili(footprint.end.z) + 1):
			var limit: float = Road.road_x(plot.start - depth) - plot.run.drivable_half_width - 0.4
			clearance = maxf(clearance, footprint.end.x - limit)
		place.position.x -= clearance
		plot.add_child(place)
		if plot.budget_spent():
			await plot.placement_resumed
		_paving(plot)
		_furniture(plot, "villageFountain", Vector2(-16, 10), 1.45)
		for point: Vector2 in [Vector2(-25.5, 6), Vector2(-14, 3.5), Vector2(12, 6)]:
			_furniture(plot, "villageLamp", point, 1.28)
		for point: Vector2 in [Vector2(-25.6, 12), Vector2(-19.8, 6.3), Vector2(15.5, 10.5)]:
			_furniture(plot, "street_tree", point, 1.38)
		for x: float in [-12.0, 9.0, 13.5]:
			_furniture(plot, "villagePlanter", Vector2(x, 10.8), 1.28)
		for x: float in [-11.5, 9.0, 13.5]:
			_furniture(plot, "cityBench0", Vector2(x, 13.5), 1.05)
		for x: float in [-22.0, -9.0, 11.5]:
			_furniture(plot, "villageLamp", Vector2(x, 15.3), 1.14)
		if plot.budget_spent():
			await plot.placement_resumed
		# La rue longe la place à gauche du clocher. De l’autre côté,
		# les façades en retrait laissent le chêne dégagé.
		_house(plot, "home-1_0", -24.8, -10.9, -PI / 2.0)
		_house(plot, "home-1_1", -32.1, -1.9)
		_house(plot, "shop-1_0", -32.8, 6.9)
		_house(plot, "home-1_2", -32.1, 15.8)
		_house(plot, "shop-1_1", -27.6, 25.9, 0.68)
		_house(plot, "home-1_0", -19.8, 32.2, -0.89)
		_house(plot, "home-1_0", -41.2, 1.3, -0.25)
		_house(plot, "home-1_1", -42.1, 10.1, 0.06)
		_house(plot, "home-1_2", -34.6, -11.7, -1.37)
		_house(plot, "shop-1_2", 20.6, -9.5, -PI / 2.0)
		_house(plot, "home-1_1", 29.1, -6.5, -PI / 2.0)
		_house(plot, "home-1_0", 25.3, -17.9, -PI / 2.0)
		await _hillside(plot)
	# Suivre les virages par bandes pour garder les deux trottoirs, les piétons
	# et les façades d’en face. La réserve s’applique aussi aux tronçons voisins.
	for i in range(0, plot.CHUNK, plot.Grid.STEP):
		var mid: float = i + plot.Grid.STEP * 0.5
		if mid < local - 49.0 or mid > local + 40.0:
			continue
		var edge: float = Road.road_x(plot.start + mid) - plot.run.drivable_half_width - 3.6
		plot.layout.reserve_landform(AABB(Vector3(edge - 72.0, -1.0, -i - plot.Grid.STEP),
			Vector3(72.0, 25.0, plot.Grid.STEP)))
	await plot.VillagePopulation.populate(plot)


func _hillside(plot) -> void:
	# Comme la place, les hameaux peuvent chevaucher deux tronçons.
	# Les soubassements épousent les triangles du relief jusque dans les virages.
	for item: Array in HILLSIDE:
		if plot.budget_spent():
			await plot.placement_resumed
		var key: String = item[0]
		var point := place.position + Vector3(DISTANCE - item[1], 0.0, item[2])
		var pose := Transform3D(Basis(Vector3.UP, item[3]).scaled(Vector3.ONE * item[4]), point)
		if key.begins_with("tree"):
			pose.origin.y = plot.grid.height(point.x, plot.start - point.z, false) - 0.25
		else:
			var bounds: AABB = plot.mesh_for(key).get_aabb()
			var footprint: Rect2 = plot.Placement._xz(pose * bounds)
			var contact: Vector2 = plot.grid.height_range(footprint)
			pose.origin.y = contact.y + 0.018 - bounds.position.y * pose.basis.y.length()
			plot.layout._append_footing(pose, bounds, "village")
		plot.add_pose(key, pose)


# Même repère pour les maisons et le beffroi, même si la place traverse une couture.
func _house(plot, key: String, x: float, z: float, yaw := 0.0) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, -0.08, z))
	plot.add_pose(key, place.transform * pose)


# Le mobilier suit la place, y compris au-delà de la couture des deux tronçons.
func _furniture(plot, key: String, point: Vector2, size: float) -> void:
	var pose := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3(point.x, Square.PAVEMENT, point.y))
	plot.add_pose(key, place.transform * pose)


func _paving(plot) -> void:
	# Raccorder le parvis oblique au trottoir courbe sans toucher aux voies.
	var paving := Shape.new()
	var last := PackedVector3Array()
	for i in 12:
		var outer := place.transform * Vector3(-28 + i * 4, Square.PAVEMENT, 16)
		var inner := outer
		inner.x = plot.Grid.center_at(plot.start - outer.z) - plot.run.drivable_half_width - plot.Village.WALK_WIDTH
		inner.y = plot.Village.WALK_TOP
		if i in [1, 7]:
			var tree := outer.lerp(inner, 0.67)
			plot.add_pose("street_tree", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.4), tree))
			plot.add_pose("villagePlanter", Transform3D(Basis.IDENTITY, tree + Vector3.BACK * 2.2))
		var row := PackedVector3Array()
		for j in 11:
			row.append(outer.lerp(inner, j * 0.1))
			if i > 0 and j > 0:
				paving.quad(last[j - 1], row[j - 1], row[j], last[j], Color("#c7b499"))
		last = row
	plot.add_mesh(paving.mesh(), "Parvis")


func sample(time: float, reduced_motion: bool) -> void:
	if place:
		var plot = place.get_parent()
		var z: float = plot.run.road_z
		var x: float = Road.road_x(z) + plot.run.lane_x * Road.LANE_WIDTH
		var bus := Vector3(x, 1.8 + plot.run.jump_height, plot.start - z)
		var local := (place.transform * place.cat.transform).affine_inverse() * bus
		place.cat.sample(time, reduced_motion, local)
