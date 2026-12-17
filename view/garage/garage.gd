@tool
extends Node3D
## Décor autonome. Les trois postes partagent le même point de vue pour le rendu et le survol.

signal pose_changed

const Depot := preload("res://view/garage/depot.gd")
const Wheels := preload("res://view/garage/wheels.gd")
const Powertrain := preload("res://view/garage/powertrain.gd")
const Cabin := preload("res://view/garage/cabin.gd")
const MOTION_FPS := 30.0

var stations: Array[Node3D] = []
var _load: MeshInstance3D
var _needle: MeshInstance3D
var _gauge: Transform3D
var _flaps: Array[MeshInstance3D] = []
var _seams: Array[Transform3D]
var _pendants: Array[Node3D] = []
var _cables: Array[Cable] = []
var _links := MultiMesh.new()
var _floor_material := ShaderMaterial.new()
var _dust := ShaderMaterial.new()
var _elapsed := 0.0


# Câble de masse répartie. Point 0 fixé au plafond, six tronçons souples, puis
# la douille et le centre de masse de la lampe reliés par une tige rigide.
class Cable:
	const LINKS := 6
	const CENTER := LINKS + 1
	const LENGTH := (3.0 - Depot.SOCKET_HEIGHT) / LINKS
	const NECK := Depot.SOCKET_HEIGHT - Depot.SHADE_CENTER
	const DROP := 3.0 - Depot.SHADE_CENTER
	const STEPS := 4
	const DT := 1.0 / (MOTION_FPS * STEPS)
	const GRAVITY := 9.81
	const INV_MASS := [0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.4, 0.12]

	var points := PackedVector3Array()
	var _previous := PackedVector3Array()
	var _remaining := 0

	func _init() -> void:
		points.resize(CENTER + 1)
		reset()

	func reset() -> void:
		for i in LINKS + 1:
			points[i] = Vector3.DOWN * i * LENGTH
		points[CENTER] = Vector3.DOWN * DROP
		_previous = points.duplicate()
		_remaining = 0

	func kick(direction: float) -> void:
		# Pousser l’abat-jour et sa douille. Borner l’énergie cinétique disponible
		# en fonction de la hauteur déjà gagnée, même après des clics rapprochés.
		var height := DROP + points[CENTER].y
		var limit := sqrt(maxf(0.0, 2.45 * 2.45 - 2.0 * GRAVITY * height))
		var impulse := Vector3(direction, 0.0, -0.13) * 1.95
		for i in [LINKS, CENTER]:
			var velocity := (points[i] - _previous[i]) / DT + impulse
			_previous[i] = points[i] - velocity.limit_length(limit) * DT
		_remaining = roundi(14.0 / DT)

	func advance(frames: int) -> void:
		if _remaining <= 0:
			return
		var steps := mini(frames * STEPS, _remaining)
		_remaining -= steps
		if _remaining == 0:
			reset()
			return
		for step in steps:
			# Intégration de Verlet à 120 Hz, amortissement et projection des longueurs.
			for i in range(1, CENTER + 1):
				var point := points[i]
				points[i] += (point - _previous[i]) * 0.993 + Vector3.DOWN * (GRAVITY * DT * DT)
				_previous[i] = point
			for iteration in 12:
				for i in range(1, CENTER + 1):
					var delta := points[i] - points[i - 1]
					var length := NECK if i == CENTER else LENGTH
					var correction := delta - delta.normalized() * length
					var share: float = INV_MASS[i] / (INV_MASS[i] + INV_MASS[i - 1])
					points[i] -= correction * share
					points[i - 1] += correction * (1.0 - share)


func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.55
	var depot := Depot.new()
	depot.build()
	_piece("Atelier", depot.finish(), paint)
	var light: StandardMaterial3D = paint.duplicate()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_piece("Verrière", depot.luminous.finish(), light).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_material.shader = preload("res://view/garage/concrete.gdshader")
	_piece("Sol", depot.pavement.finish(), _floor_material)
	_build_stations(paint)
	_build_cables(paint)
	var pendant := Depot.new()
	pendant.build_pendant()
	var shade := pendant.finish()
	var bulb_mesh := pendant.luminous.finish()
	for x: float in Depot.AISLES:
		var mount := Node3D.new()
		var index := _pendants.size()
		mount.name = "Lampe%d" % index
		add_child(mount)
		_pendants.append(mount)
		_cables.append(Cable.new())
		_pose_lamp(index, 0.0)
		_piece("Suspension", shade, paint, mount)
		_piece("Ampoule", bulb_mesh, light, mount).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_work_light(x, mount)
		var bounce := OmniLight3D.new()
		bounce.light_color = Color("ff9f69")
		bounce.light_energy = 1.08
		bounce.omni_range = 4.0
		bounce.position = Vector3(x * 1.53, 2.48, -7.3)
		add_child(bounce)
	_build_dust()
	# Reflet du métal sur la flèche et les poulies.
	var glint := OmniLight3D.new()
	glint.position = Vector3(0.65, 3.7, -0.3)
	glint.light_color = Color("ffe6bf")
	glint.light_energy = 1.9
	glint.omni_range = 2.2
	glint.light_cull_mask = 2
	add_child(glint)
	for x in [Depot.LEFT, Depot.RIGHT]:
		var bulb := OmniLight3D.new()
		bulb.position = Vector3(x, -0.31, 1.65)
		bulb.light_color = Color("ff9c43")
		bulb.light_energy = 0.72
		bulb.omni_range = 1.3
		add_child(bulb)
	set_process(not Engine.is_editor_hint())


func _build_stations(paint: Material) -> void:
	var wheels := Wheels.new()
	var engine := Powertrain.new()
	var cabin := Cabin.new()
	for model in [wheels, engine, cabin]:
		model.build()
		var station := Node3D.new()
		station.name = ["Pneus", "Moteur", "Cabine"][stations.size()]
		add_child(station)
		stations.append(station)
		_piece("Fixe", model.finish(), paint, station)

	_gauge = wheels.gauge
	_needle = _piece("Aiguille", wheels.needle.finish(), paint, stations[0])
	_needle.transform = _gauge
	var suspended := Powertrain.new()
	suspended.build_load()
	_load = _piece("Charge", suspended.finish(), paint, stations[1])
	_load.position = Powertrain.PIVOT
	_seams = cabin.seams
	for i in cabin.flaps.size():
		var panel := _piece("Pan%d" % i, cabin.flaps[i].finish(), paint, stations[2])
		panel.transform = _seams[i]
		_flaps.append(panel)


func _piece(title: String, mesh: Mesh, surface: Material, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = surface
	if parent in stations:
		part.layers = 2
	parent.add_child(part)
	return part


func _build_cables(paint: Material) -> void:
	# Les trois câbles réutilisent le même cylindre, sans reconstruire de maillage.
	var wire := Depot.Geometry.new()
	wire.cylinder(Vector3.DOWN * 0.5, Vector3.UP * 0.5, 0.036, Depot.IRON)
	_links.transform_format = MultiMesh.TRANSFORM_3D
	_links.mesh = wire.finish()
	_links.instance_count = Depot.AISLES.size() * Cable.LINKS
	var bundle := MultiMeshInstance3D.new()
	bundle.multimesh = _links
	bundle.material_override = paint
	add_child(bundle)


func _ceiling(index: int) -> Vector3:
	return Vector3(Depot.AISLES[index], Depot.CEILING, -1.0)


func lamp_anchor(index: int) -> Vector3:
	return to_global(_ceiling(index))


func lamp_center(index: int) -> Vector3:
	return _pendants[index].global_position


func lamp_at(origin: Vector3, direction: Vector3) -> int:
	# Le rayon dans le repère mobile de la lampe suit aussi son inclinaison.
	const SHADE := AABB(Vector3(-0.56, -0.22, -0.56), Vector3(1.12, 0.44, 1.12))
	const SOCKET := AABB(Vector3(-0.24, -0.29, -0.24), Vector3(0.48, 0.69, 0.48))
	for i in _pendants.size():
		var inverse := _pendants[i].global_transform.affine_inverse()
		var start := inverse * origin
		var ray := inverse.basis * direction
		if SHADE.intersects_ray(start, ray) != null or SOCKET.intersects_ray(start, ray) != null:
			return i
	return -1


func kick_lamp(index: int, direction: float) -> void:
	if not is_processing() or index < 0 or index >= _cables.size():
		return
	var side := signf(direction)
	if side == 0.0:
		side = -1.0 if index == 2 else 1.0
	_cables[index].kick(side)


func _pose_lamp(index: int, angle: float) -> void:
	var wind := Transform3D(Basis(Vector3.BACK, angle), _ceiling(index))
	var points := _cables[index].points
	var top := wind.origin
	for i in Cable.LINKS:
		var end := wind * points[i + 1]
		var basis := Basis(Quaternion(Vector3.UP, (top - end).normalized()))
		# Léger recouvrement pour éviter les fentes aux articulations.
		basis.y *= top.distance_to(end) + 0.012
		_links.set_instance_transform(index * Cable.LINKS + i, Transform3D(basis, (top + end) * 0.5))
		top = end
	var center := wind * points[Cable.CENTER]
	var tilt := Basis(Quaternion(Vector3.UP, (top - center).normalized()))
	_pendants[index].transform = Transform3D(tilt, center)


func _work_light(x: float, mount: Node3D) -> void:
	var lamp := SpotLight3D.new()
	lamp.light_color = Color("ffbc6a")
	lamp.light_energy = 7.2
	lamp.position = Vector3(x * 0.82, 3.59, 1.25) - mount.position
	lamp.rotation_degrees.x = -90.0
	lamp.spot_range = 7.0
	lamp.spot_angle = 42.0
	lamp.spot_angle_attenuation = 1.38
	lamp.spot_attenuation = 0.90
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.035
	lamp.shadow_normal_bias = 0.55
	lamp.shadow_blur = 0.68
	mount.add_child(lamp)
	var overhead: SpotLight3D = lamp.duplicate()
	overhead.position = Vector3(x, 3.46, -0.68) - mount.position
	overhead.light_color = Color("ffd2a0")
	overhead.light_energy = 4.0
	overhead.spot_angle = 57.0
	overhead.spot_angle_attenuation = 0.82
	overhead.rotation_degrees.x = -68
	mount.add_child(overhead)
	# Diffusion chaude sous l’abat-jour, occultée par le décor au premier plan.
	var cone := QuadMesh.new()
	cone.size = Vector2(2.4, 3.9)
	var haze := ShaderMaterial.new()
	haze.shader = preload("res://view/garage/lamplight.gdshader")
	var light := _piece("Lueur", cone, haze, mount)
	light.position = Vector3(x * 0.97, 2.46, -0.72) - mount.position
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Un seul lot de particules pour les trois faisceaux, sans modifier l’aléatoire du jeu.
func _build_dust() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 896
	var grain := QuadMesh.new()
	grain.size = Vector2.ONE * 0.032
	_dust.shader = preload("res://view/garage/dust.gdshader")
	grain.material = _dust
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.mesh = grain
	cloud.instance_count = 22 * Depot.AISLES.size()
	for i in cloud.instance_count:
		var x: float = Depot.AISLES[i % Depot.AISLES.size()]
		var drop := rng.randf_range(0.38, 2.25)
		var width := 0.16 + 0.29 * drop
		var point := Vector3(x + rng.randf_range(-width, width), 3.58 - drop, rng.randf_range(-1.6, -0.5))
		cloud.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
	var dust := MultiMeshInstance3D.new()
	dust.multimesh = cloud
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)


func set_reduced_motion(reduced: bool) -> void:
	set_process(not reduced)
	if reduced:
		for cable in _cables:
			cable.reset()
		_elapsed = 0.0
		animate(0.0)


func _process(delta: float) -> void:
	# La souris reste à la cadence de l’interface, les ombres et le masque à 30 Hz.
	var previous := roundi(_elapsed * MOTION_FPS)
	_elapsed += delta
	var current := roundi(_elapsed * MOTION_FPS)
	if current != previous:
		for cable in _cables:
			cable.advance(mini(4, current - previous))
		animate(current / MOTION_FPS)


func animate(t: float) -> void:
	# Le poids du moteur donne une période de pendule d’environ 2,6 secondes.
	# Les chaînes sont solidaires de la charge, leur point haut reste au crochet.
	var swing := sin(2.42 * t) * (0.037 + 0.009 * cos(0.61 * t))
	_load.rotation = Vector3(0.009 * sin(2.31 * t), 0.026 * sin(1.34 * t), swing)
	var arm := Powertrain.CENTER - Powertrain.PIVOT
	var shift := _load.basis * arm - arm
	_floor_material.set_shader_parameter("load_offset", Vector2(shift.x, shift.z))

	# Une montée en pression courte, puis un retour plus lent.
	var cycle := fmod(t, 6.8)
	var pressure := smoothstep(0.0, 1.65, cycle) - smoothstep(2.1, 6.8, cycle)
	var tremor := 0.035 * sin(TAU * 5.5 * cycle) * (1.0 - smoothstep(1.35, 1.85, cycle))
	_needle.transform = _gauge.rotated_local(Vector3.BACK, -0.63 * pressure + tremor)

	# Un même courant d’air, décalé dans la largeur de l’atelier.
	_dust.set_shader_parameter("seconds", t)
	var breeze := smoothstep(0.0, 0.8, t)
	for i in _pendants.size():
		var phase := 1.81 * t - i * 0.86
		var strength := 0.016 + 0.007 * sin(0.73 * t - i)
		_pose_lamp(i, breeze * strength * sin(phase))
	for i in _flaps.size():
		var gust := pow(0.5 + 0.5 * sin(1.58 * t - 1.95 - i * 0.28), 3)
		var lift := breeze * gust * (0.062 + 0.019 * sin(8.7 * t - i * 1.4))
		_flaps[i].transform = _seams[i].rotated_local(Vector3.RIGHT, -lift)
	pose_changed.emit()
