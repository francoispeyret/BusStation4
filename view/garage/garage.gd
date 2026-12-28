@tool
extends Node3D
## Décor autonome. Les postes partagent le même point de vue pour le rendu et le survol.

signal pose_changed

const Depot := preload("res://view/garage/depot.gd")
const Wheels := preload("res://view/garage/wheels.gd")
const Powertrain := preload("res://view/garage/powertrain.gd")
const Cabin := preload("res://view/garage/cabin.gd")
const Compressor := preload("res://view/garage/compressor.gd")
const Board := preload("res://view/garage/board.gd")
const RoadItems := preload("res://view/road_item_models.gd")
const Pendants := preload("res://view/pendants.gd")
const MOTION_FPS := Pendants.MOTION_FPS

var stations: Array[Node3D] = []
var _load: MeshInstance3D
var _needle: MeshInstance3D
var _gauge: Transform3D
var _flaps: Array[MeshInstance3D] = []
var _seams: Array[Transform3D]
var _lamps := Pendants.new()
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
	_piece("Atelier", depot.finish(), paint)
	var light: StandardMaterial3D = paint.duplicate()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_piece("Verrière", depot.luminous.finish(), light).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_material.shader = preload("res://view/garage/concrete.gdshader")
	_piece("Sol", depot.pavement.finish(), _floor_material)
	_build_stations(paint, depot.pit)
	add_child(_lamps)
	_lamps.build(Depot.SHADES, Depot.CEILING)
	for mount in _lamps.mounts:
		_work_light(mount)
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


func _build_stations(paint: Material, pit: Depot.Geometry) -> void:
	var wheels := Wheels.new()
	var engine := Powertrain.new()
	var cabin := Cabin.new()
	var compressor := Compressor.new()
	var board := Board.new()
	for model in [wheels, engine, cabin, compressor, board]:
		model.build()
	for model in [wheels, engine, cabin, compressor, board, pit]:
		var station := Node3D.new()
		station.name = ["Pneus", "Moteur", "Cabine", "Compresseur", "Tableau", "Fosse"][stations.size()]
		add_child(station)
		stations.append(station)
		_piece("Fixe", model.finish(), paint, station)

	# Le ressort est le véritable objet de la route, posé sur sa semelle.
	var spring := _piece("Ressort", RoadItems.model("spring"), null, stations[3])
	spring.scale = Vector3.ONE * 0.60
	spring.position = Vector3(-2.85, -spring.mesh.get_aabb().position.y * spring.scale.y, -2.02)
	_gauge = compressor.gauge
	_needle = _piece("Aiguille", compressor.needle.finish(), paint, stations[3])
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


func lamp_anchor(index: int) -> Vector3:
	return _lamps.anchor(index)


func lamp_center(index: int) -> Vector3:
	return _lamps.mounts[index].global_position


func lamp_at(origin: Vector3, direction: Vector3) -> int:
	return _lamps.pick(origin, direction)


func kick_lamp(index: int, direction: float) -> void:
	if is_processing():
		_lamps.kick(index, direction)


func _work_light(mount: Node3D) -> void:
	var center := mount.position
	var rear := center.z < -2.0
	var lamp := SpotLight3D.new()
	lamp.light_color = Color("ffbc6a")
	lamp.light_energy = 4.8 if rear else 7.2
	lamp.position = Vector3(-center.x * 0.18, -0.17, 2.25)
	lamp.rotation_degrees.x = -65.0 if rear else -90.0
	lamp.spot_range = 6.0 if rear else 7.0
	lamp.spot_angle = 38.0 if rear else 42.0
	lamp.spot_angle_attenuation = 1.38
	lamp.spot_attenuation = 0.90
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.035
	lamp.shadow_normal_bias = 0.55
	lamp.shadow_blur = 0.68
	mount.add_child(lamp)
	if not rear:
		var overhead: SpotLight3D = lamp.duplicate()
		overhead.position = Vector3(0, -0.30, 0.32)
		overhead.light_color = Color("ffd2a0")
		overhead.light_energy = 4.0
		overhead.spot_angle = 57.0
		overhead.spot_angle_attenuation = 0.82
		overhead.rotation_degrees.x = -68
		mount.add_child(overhead)
		var bounce := OmniLight3D.new()
		bounce.light_color = Color("ff9f69")
		bounce.light_energy = 1.08
		bounce.omni_range = 4.0
		bounce.position = Vector3(center.x * 1.53, 2.48, -7.3)
		add_child(bounce)
	# Diffusion chaude sous l’abat-jour, occultée par le décor au premier plan.
	var cone := QuadMesh.new()
	cone.size = Vector2(2.4, 3.9)
	var haze := ShaderMaterial.new()
	haze.shader = preload("res://view/garage/lamplight.gdshader")
	var light := _piece("Lueur", cone, haze, mount)
	light.position = Vector3(-center.x * 0.03, -1.30, 0.28)
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Un seul lot de particules pour les cinq faisceaux, sans modifier l’aléatoire du jeu.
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
	cloud.instance_count = 22 * Depot.SHADES.size()
	for i in cloud.instance_count:
		var center: Vector3 = Depot.SHADES[i % Depot.SHADES.size()]
		var drop := rng.randf_range(0.38, 2.25)
		var width := 0.16 + 0.29 * drop
		var point := center + Vector3(rng.randf_range(-width, width), -Pendants.RIM_DROP - drop, rng.randf_range(-0.6, 0.5))
		cloud.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
	var dust := MultiMeshInstance3D.new()
	dust.multimesh = cloud
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)


func set_reduced_motion(reduced: bool, reset := false) -> void:
	set_process(not reduced)
	if reduced or reset:
		_lamps.reset()
		_elapsed = 0.0
		animate(0.0)


func _process(delta: float) -> void:
	# La souris reste à la cadence de l’interface, les ombres et le masque à 30 Hz.
	var previous := roundi(_elapsed * MOTION_FPS)
	_elapsed += delta
	var current := roundi(_elapsed * MOTION_FPS)
	if current != previous:
		animate(current / MOTION_FPS, mini(4, current - previous))


func animate(t: float, lamp_frames := 0) -> void:
	if lamp_frames > 0:
		_lamps.advance(lamp_frames)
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
	for i in _lamps.mounts.size():
		var phase := 1.81 * t - i * 0.86
		var strength := 0.016 + 0.007 * sin(0.73 * t - i)
		_lamps.pose(i, breeze * strength * sin(phase))
	for i in _flaps.size():
		var gust := pow(0.5 + 0.5 * sin(1.58 * t - 1.95 - i * 0.28), 3)
		var lift := breeze * gust * (0.062 + 0.019 * sin(8.7 * t - i * 1.4))
		_flaps[i].transform = _seams[i].rotated_local(Vector3.RIGHT, -lift)
	pose_changed.emit()
