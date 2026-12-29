extends Node3D
## La position du bus suffit à reconstruire la prise et la chute de chaque
## filet. Le temps de course anime la respiration et les remous des bras.

const Body := preload("res://view/giants/octopus_body.gd")
const Tug := preload("res://view/giants/tugboat.gd")
const Water := preload("res://view/giants/turtle_water.gd")
const SAIL := 3.2
const HOIST := 6.1
const APPROACH := 128.0
const PACE := 70.0 / 3.6
const DRAINS := [Vector3(-2.41, 0.41, 1.37), Vector3(-0.77, 0.38, 1.41), Vector3(1.74, 0.41, 1.39)]

static var _hull_mesh: ArrayMesh
static var _wake_mesh: ArrayMesh
var _body := Body.new()
var tug := MeshInstance3D.new()
var _wake := MeshInstance3D.new()
var _drips := Water.new()
var _surf := Water.new()


func _init() -> void:
	add_child(_body)
	if not _hull_mesh:
		_hull_mesh = Tug.hull()
		# La timonerie reste lisible à contre-jour au-dessus du bras.
		var paint := Tug.Paint.PAINT.duplicate() as ShaderMaterial
		paint.set_shader_parameter("pigment_fill", 0.74)
		_hull_mesh.surface_set_material(0, paint)
		_wake_mesh = Tug.wake()
	tug.name = "Remorqueur"
	tug.mesh = _hull_mesh
	tug.extra_cull_margin = 42.0
	add_child(tug)
	_wake.name = "Sillage"
	_wake.mesh = _wake_mesh
	_wake.material_override = Water._foam
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.extra_cull_margin = 42.0
	add_child(_wake)
	add_child(_drips)
	_surf.name = "Ressac"
	add_child(_surf)
	for point in _body.ripples():
		for i in 3:
			_surf.add_drop(0.82 * i, point)
			_surf.add_drop(0.82 * i - 2.46, point)
	_surf.prepare()
	# Les trois égouttements commencent et se tarissent à des instants
	# différents. L'origine mémorisée reste fixe une fois la goutte lâchée.
	_drips.spread = 1.95
	for stream in DRAINS.size():
		for i in range(107 - 4 * stream):
			var release := SAIL + 0.39 + 0.13 * stream + 0.045 * i
			if i > 91 and i % 3:
				continue
			var point: Vector3 = _body.cradle_at(_lift(release)) + DRAINS[stream]
			# Un filet forme plusieurs gouttes, une seule onde par train.
			_drips.add_drop(release, point, i % 12 == 0)
	_drips.prepare()
	sample(0.0, true, 0.0)


static func _lift(t: float) -> float:
	return smoothstep(SAIL, HOIST, t)


func sample(time: float, reduced_motion: bool, ahead: float) -> void:
	var t := HOIST if reduced_motion else (APPROACH - ahead) / PACE
	_body.sample(time, _lift(t), reduced_motion)
	tug.position = _body.cradle()
	if t < SAIL:
		var progress := clampf(t / SAIL, 0.0, 1.0)
		tug.position.x -= 14.0 * (1.0 - progress) * (1.0 - progress)
	_wake.visible = t > 0.0 and t < SAIL
	_wake.position = Vector3(tug.position.x, 0.078, tug.position.z)
	_wake.scale.x = 1.0 - 0.82 * smoothstep(1.3, SAIL, t)
	_drips.sample(t, 0.0)
	_surf.sample(0.41 if reduced_motion else fposmod(time, 2.46), 0.0)
