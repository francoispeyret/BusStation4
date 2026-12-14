extends RefCounted
## La place occupe plusieurs parcelles. Seule celle du milieu instancie le décor.

const Road := preload("res://arcade/road.gd")
const Cat := preload("res://view/giants/cat.gd")
const Square := preload("res://view/giants/clock_square.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const APPROACH := 108.0
const EXIT := 76.0
const DISTANCE := 43.0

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
		cat.position.y = Square.RIDGE
		add_child(cat)


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	var weight := smoothstep(13.0, 22.0, -offset) * (1.0 - smoothstep(98.0, 120.0, -offset))
	return lerpf(y, -0.06, weight * (1.0 - smoothstep(46.0, 65.0, absf(z - center))))


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		place = Model.new()
		place.name = "PlaceHorloge"
		place.position = Vector3(Road.road_x(center) - DISTANCE - plot._road_expansion, 0.0, -local)
		place.rotation.y = 0.89
		plot.add_child(place)
		if plot._budget_spent():
			await plot._continue_placement
		_paving(plot)
		_furniture(plot, "villageFountain", Vector2(-15, 11), 1.45)
		for point: Vector2 in [Vector2(-25.5, 6), Vector2(-8, 10.5), Vector2(8, 10.5)]:
			_furniture(plot, "villageLamp", point, 1.28)
		for point: Vector2 in [Vector2(-25.6, 12), Vector2(-18.9, 8.3), Vector2(11.5, 13.2)]:
			_furniture(plot, "street_tree", point, 1.38)
		for x: float in [-6.0, -2.0, 5.6, 11.5]:
			_furniture(plot, "villagePlanter", Vector2(x, 10.8), 1.28)
		for x: float in [-8.5, 1.0, 7.5]:
			_furniture(plot, "cityBench0", Vector2(x, 13.5), 1.05)
		for x: float in [-22.0, -12.0, 0.0, 8.0]:
			_furniture(plot, "villageLamp", Vector2(x, 15.3), 1.14)
		if plot._budget_spent():
			await plot._continue_placement
		# La rue longe la place à gauche du clocher. De l’autre côté,
		# les façades en retrait laissent la queue et le chêne dégagés.
		_house(plot, "home-1_0", -24.8, -10.9, -PI / 2.0)
		_house(plot, "home-1_1", -32.1, -1.9)
		_house(plot, "shop-1_0", -32.8, 6.9)
		_house(plot, "home-1_2", -32.1, 15.8)
		_house(plot, "shop-1_1", -27.6, 25.9, 0.68)
		_house(plot, "home-1_0", -19.8, 32.2, -0.89)
		_house(plot, "shop-1_2", 20.6, -9.5, -PI / 2.0)
		_house(plot, "home-1_1", 29.1, -6.5, -PI / 2.0)
		_house(plot, "home-1_0", 25.3, -17.9, -PI / 2.0)
	# Suivre les virages par bandes pour garder les deux trottoirs, les piétons
	# et les façades d’en face. La réserve s’applique aussi aux tronçons voisins.
	for i in range(0, plot.CHUNK, plot.Grid.STEP):
		var mid: float = i + plot.Grid.STEP * 0.5
		if mid < local - 46.0 or mid > local + 40.0:
			continue
		var edge: float = Road.road_x(plot.start + mid) - plot.run.drivable_half_width - 3.6
		plot._layout.reserve_landform(AABB(Vector3(edge - 72.0, -1.0, -i - plot.Grid.STEP),
			Vector3(72.0, 25.0, plot.Grid.STEP)))
	await plot._village()


# Même repère pour les maisons et le beffroi, même si la place traverse une couture.
func _house(plot, key: String, x: float, z: float, yaw := 0.0) -> void:
	var pose := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, -0.08, z))
	plot._group_pose(key, place.transform * pose)


# Le mobilier suit la place, y compris au-delà de la couture des deux tronçons.
func _furniture(plot, key: String, point: Vector2, size: float) -> void:
	var pose := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3(point.x, 0.06, point.y))
	plot._group_pose(key, place.transform * pose)


func _paving(plot) -> void:
	# Raccorder le parvis oblique au trottoir courbe sans toucher aux voies.
	var paving := Shape.new()
	var last := PackedVector3Array()
	for i in 12:
		var outer := place.transform * Vector3(-28 + i * 4, 0.06, 16)
		var inner := outer
		inner.x = plot.Grid.center_at(plot.start - outer.z) - plot.run.drivable_half_width - plot.Village.WALK_WIDTH
		inner.y = plot.Village.WALK_TOP
		if i in [1, 4, 7]:
			var tree := outer.lerp(inner, 0.67)
			plot._group_pose("street_tree", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.4), tree))
			plot._group_pose("villagePlanter", Transform3D(Basis.IDENTITY, tree + Vector3.BACK * 2.2))
		var row := PackedVector3Array()
		for j in 11:
			row.append(outer.lerp(inner, j * 0.1))
			if i > 0 and j > 0:
				paving.quad(last[j - 1], row[j - 1], row[j], last[j], Color("#c7b499"))
		last = row
	plot._add_mesh(paving.mesh(), "Parvis")


func sample(time: float, reduced_motion: bool) -> void:
	if place:
		place.cat.sample(time, reduced_motion)
