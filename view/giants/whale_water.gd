extends Node3D
## Deux impacts indépendants du maillage, rejoués depuis la phase du saut.
## Le temps de chaque trajectoire est ramené à la durée du passage à 70 km/h.

const Ripples := preload("res://view/giants/turtle_water.gd")
const DURATION := 9.26
const GRAVITY := 9.81
const CRESTS := 7
const STREAMS := 36
const BEADS := 9
const FOAM := Color("#d6ffff")

static var _paint: ShaderMaterial
static var _bead: SphereMesh
static var _ring: ArrayMesh

var _takeoff: Vector3
var _landing: Vector3
var _drops: MultiMesh
var _rings: MultiMesh
var _spray := ShaderMaterial.new()
var _first_release := INF
var _last_impact := 0.0


func _init() -> void:
	name = "Remous"
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/giants/turtle_water.gdshader")
		_ring = Ripples._make_ring()
		_bead = SphereMesh.new()
		_bead.radial_segments = 5
		_bead.rings = 2
	_spray.shader = preload("res://view/giants/whale_spray.gdshader")
	_spray.set_shader_parameter(&"gravity", GRAVITY)
	_drops = _batch(_bead, STREAMS * BEADS, _spray)
	_rings = _batch(_ring, CRESTS, _paint)
	_prepare_spray()


func _batch(mesh: Mesh, count: int, paint: ShaderMaterial) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.use_colors = mesh == _ring
	batch.use_custom_data = mesh == _bead
	batch.instance_count = count
	batch.visible_instance_count = 0
	var layer := MultiMeshInstance3D.new()
	layer.multimesh = batch
	layer.material_override = paint
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.extra_cull_margin = 48.0
	add_child(layer)
	return batch


func _prepare_spray() -> void:
	# La tête puis la queue soulèvent des éventails de filets qui se fragmentent.
	var rng := RandomNumberGenerator.new()
	rng.seed = 713
	# Portée maximale de 31 m et hauteur de 23 m, hors étirement des gouttes.
	_drops.custom_aabb = AABB(Vector3(-38, -7, -38), Vector3(76, 38, 76))
	for i in STREAMS:
		var angle := i * 2.4
		var delay := rng.randf_range(0.0, 0.9) + (1.95 if i % 3 == 0 else 0.0)
		var lift := rng.randf_range(12.0, 20.0)
		var speed := rng.randf_range(3.2, 6.0)
		for j in BEADS:
			var a := angle + rng.randf_range(-0.15, 0.15)
			var radial := Vector3(cos(a), 0.0, sin(a))
			var release := delay + j * 0.035
			var origin := radial * rng.randf_range(2.7, 5.0)
			var v := radial * speed + Vector3.UP * lift * (1.05 - 0.083 * j)
			var width := rng.randf_range(0.24, 0.53) + 0.016 * j * j
			var index := i * BEADS + j
			_drops.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * width), origin))
			_drops.set_instance_custom_data(index, Color(v.x, v.y, v.z, release))
			_first_release = minf(_first_release, release)
			_last_impact = maxf(_last_impact, release + 2.0 * v.y / GRAVITY)


func configure(takeoff: Vector3, landing: Vector3) -> void:
	_takeoff = takeoff
	_landing = landing


func sample(t: float) -> void:
	# Une même paire de MultiMesh suffit, la première gerbe est retombée à la plongée.
	var dive := t >= 0.65
	position = _landing if dive else _takeoff
	var seconds := (t - (0.72 if dive else 0.0)) * DURATION
	var fade := 1.0 - smoothstep(1.05, 1.15, t)
	var rings := 0
	var drops := 0
	if seconds > -0.9 and seconds < 6.5 and fade > 0.0:
		for i in CRESTS:
			var age := seconds - 0.56 * i + (0.0 if dive else 0.84)
			if age <= 0.0 or age >= 3.1:
				continue
			var radius := 3.0 + 5.6 * age
			var pose := Basis(Vector3.UP, 2.4 * i).scaled(Vector3(radius, 1.0, 0.88 * radius))
			var opacity := smoothstep(0.0, 0.21, age) * (1.0 - smoothstep(1.0, 3.1, age))
			_rings.set_instance_transform(rings, Transform3D(pose, Vector3.UP * 0.09))
			_rings.set_instance_color(rings, Color(FOAM, 0.83 * opacity * fade))
			rings += 1
		# Pendant la gerbe, le shader sélectionne les gouttes en vol.
		if seconds > _first_release and seconds < _last_impact:
			_spray.set_shader_parameter(&"spray_time", Vector2(seconds, fade))
			drops = _drops.instance_count
	_rings.visible_instance_count = rings
	_drops.visible_instance_count = drops
