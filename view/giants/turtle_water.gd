extends Node3D
## Chaque goutte part de la pose au moment du lâcher. Sa trajectoire et les
## cercles à l'impact se rejouent à l'identique, même après un saut de temps.

const GRAVITY := 9.81
const ICE := Color("#ceffff")

static var _foam: ShaderMaterial
static var _bead: SphereMesh
static var _ring: ArrayMesh

var _drops: MultiMesh
var _rings: MultiMesh
var _sources := PackedVector3Array()
var _release := PackedFloat32Array()
var _impact := PackedByteArray()
var spread := 5.1


func _init() -> void:
	name = "Remous"
	if not _foam:
		_foam = ShaderMaterial.new()
		_foam.shader = preload("res://view/giants/turtle_water.gdshader")
		_bead = SphereMesh.new()
		_bead.radial_segments = 5
		_bead.rings = 2
		_ring = _make_ring()
	_drops = _instances(_bead)
	_rings = _instances(_ring)


func _instances(mesh: Mesh) -> MultiMesh:
	var layer := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.use_colors = true
	layer.multimesh = batch
	layer.material_override = _foam
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.extra_cull_margin = 48.0
	add_child(layer)
	return batch


func add_drop(time: float, point: Vector3, impact := true) -> void:
	_impact.append(int(impact))
	_sources.append(point)
	_release.append(time)


func prepare() -> void:
	_drops.instance_count = _sources.size()
	_rings.instance_count = _sources.size()


func sample(t: float, level: float) -> void:
	var drops := 0
	var rings := 0
	for i in _sources.size():
		var age := t - _release[i]
		if age < 0.0:
			continue
		var point := _sources[i]
		var fall := sqrt(2.0 * maxf(0.0, point.y - level) / GRAVITY)
		if age < fall:
			point.y -= 0.5 * GRAVITY * age * age
			var width := 0.24 * smoothstep(0.0, 0.12, age)
			var size := Vector3(width, width * (1.55 + age * 1.65), width)
			_drops.set_instance_transform(drops, Transform3D(Basis.from_scale(size), point))
			_drops.set_instance_color(drops, ICE)
			drops += 1
		elif _impact[i] and age - fall < 2.45:
			var progress := (age - fall) / 2.45
			var radius := 0.3 + spread * progress
			point.y = level + 0.06
			var basis := Basis(Vector3.UP, 2.4 * i).scaled(Vector3(radius, 1.0, radius))
			_rings.set_instance_transform(rings, Transform3D(basis, point))
			_rings.set_instance_color(rings, Color(ICE, 0.93 * (1.0 - smoothstep(0.16, 1.0, progress))))
			rings += 1
	_drops.visible_instance_count = drops
	_rings.visible_instance_count = rings


static func _make_ring() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		var left := Vector3(cos(a), 0.0, sin(a))
		var right := Vector3(cos(b), 0.0, sin(b))
		var width := 0.075 + 0.029 * sin(3.0 * a) + 0.012 * cos(7.0 * a)
		var inner := 1.0 - width
		for point: Vector3 in [left, right, left * inner, right, right * inner, left * inner]:
			surface.add_vertex(point)
	return surface.commit()
