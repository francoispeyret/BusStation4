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
var pit: ArrayMesh
var _load: MeshInstance3D
var _needle: MeshInstance3D
var _gauge: Transform3D
var _flaps: Array[MeshInstance3D] = []
var _seams: Array[Transform3D]
var _pendants: Array[Node3D] = []
var _floor_material := ShaderMaterial.new()
var _dust := ShaderMaterial.new()
var _elapsed := 0.0


func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.55
	var depot := Depot.new()
	depot.build()
	pit = depot.pit_mask()
	_piece("Atelier", depot.finish(), paint)
	var light: StandardMaterial3D = paint.duplicate()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_piece("Verrière", depot.luminous.finish(), light).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_material.shader = preload("res://view/garage/concrete.gdshader")
	_piece("Sol", depot.pavement.finish(), _floor_material)
	_build_stations(paint)
	var pendant := Depot.new()
	pendant.build_pendant()
	var shade := pendant.finish()
	var bulb_mesh := pendant.luminous.finish()
	for x: float in Depot.AISLES:
		var mount := Node3D.new()
		mount.name = "Lampe%d" % _pendants.size()
		mount.position = Vector3(x, Depot.CEILING, -1.0)
		add_child(mount)
		_pendants.append(mount)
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
		_elapsed = 0.0
		animate(0.0)


func _process(delta: float) -> void:
	# La souris reste à la cadence de l’interface, les ombres et le masque à 30 Hz.
	var previous := roundi(_elapsed * MOTION_FPS)
	_elapsed += delta
	var current := roundi(_elapsed * MOTION_FPS)
	if current != previous:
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
		_pendants[i].rotation.z = breeze * strength * sin(phase)
	for i in _flaps.size():
		var gust := pow(0.5 + 0.5 * sin(1.58 * t - 1.95 - i * 0.28), 3)
		var lift := breeze * gust * (0.062 + 0.019 * sin(8.7 * t - i * 1.4))
		_flaps[i].transform = _seams[i].rotated_local(Vector3.RIGHT, -lift)
	pose_changed.emit()
