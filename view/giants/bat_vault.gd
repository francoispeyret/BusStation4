extends RefCounted
## Un seul surplomb porte les deux prises. Leur position est solidaire
## de l’origine du squelette et de la courbure visuelle de la chaussée.

const Road := preload("res://arcade/road.gd")
const Geode := preload("res://view/biomes/geode.gd")
const Model := preload("res://view/giants/bat.gd")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const APPROACH := 104.0
const EXIT := 104.0
const DISTANCE := 32.0
const HEIGHT := 24.0
const YAW := 0.55

static var _overhang: Mesh
var center: float
var bat: Model
var _plot


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, _offset: float, _z: float) -> float:
	return y


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		# La référence est faible car le terrain appartient au tronçon.
		_plot = weakref(plot)
		bat = Model.new()
		bat.position = Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, HEIGHT, -local)
		bat.rotation.y = YAW
		plot.add_child(bat)
		if not _overhang:
			_overhang = _build_overhang()
		var ledge := MeshInstance3D.new()
		ledge.name = "Prises"
		ledge.mesh = _overhang
		ledge.extra_cull_margin = 48.0
		bat.add_child(ledge)
	await Geode.populate(plot, center)


func sample(time: float, reduced_motion: bool) -> void:
	if bat:
		var plot = _plot.get_ref()
		bat.sample(time, reduced_motion, center - plot.run.road_z)


static func _build_overhang() -> Mesh:
	var paint := Paint.new()
	var lower := Paint.ring(Vector3(0, 0.85, 0), Vector2(4.0, 1.45), 7)
	paint.cap(lower, Vector3(0.15, 0.56, 0.09), Color("#634085"), false)
	for i in 4:
		var center_rock := Vector3(-1.5 * i, 2.45 + 5.2 * i, -0.97 * i)
		var upper := Paint.ring(center_rock, Vector2(6.7 + 4.1 * i, 3.9 + 2.4 * i), 7, 0.19 * i)
		paint.bands(lower, upper, Color("#553878").darkened(i * 0.14))
		lower = upper
	for x: float in [-Model.HOOK, Model.HOOK]:
		paint.tube(Vector3(x, -0.16, 0.0), Vector3(x, 1.2, -0.17), 0.48, 0.98, Color("#664884"), 6)
	var mesh := paint.mesh()
	mesh.surface_set_material(0, Geode.rock_material())
	return mesh
