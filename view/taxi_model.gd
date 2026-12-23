extends Node3D
## Le temps de course pilote aussi les charnières, y compris à la reprise d’une sauvegarde.

const Taxi := preload("res://arcade/bosses/taxi.gd")
const Models := preload("res://view/boss_models.gd")
const Lights := preload("res://view/vehicle_lights.gd")
const SCENE := preload("res://assets/taxi-boss.glb")
const SIZE := Vector3(4.65, 3.55, 3.06)
const OUTLET := Vector3(0, 1.01, 2.80) * SIZE
const RADIUS := 0.40 * SIZE.y
const OPEN_ANGLE := -PI * 0.254
const SLOT := 1.62
const FEED_ANGLE := 0.39
const RELEASE_PROGRESS := 0.24
const FLECK_COUNT := 18

var _car := SCENE.instantiate() as Node3D
var _lid := _car.get_node("Taxi/Coffre") as Node3D
var _wheels: Array[Node3D] = []
var _body_paint := ShaderMaterial.new()
var _rear_lamps: StandardMaterial3D
var _headlight := Lights.traffic_beam(Vector3(0, 1.007, -2.80) * SIZE)
var _launcher := Node3D.new()
var _charge := StandardMaterial3D.new()
var _loaded: Array[Node3D] = []
var _targets: Array[float] = []
var _burst := MultiMeshInstance3D.new()


func _init() -> void:
	name = "TaxiRig"
	add_child(_car)
	add_child(_headlight)
	# Ne jamais teinter le matériau partagé du GLB pour les dégâts ou l’annonce.
	_body_paint.shader = preload("res://view/taxi_paint.gdshader")
	for piece: MeshInstance3D in _car.find_children("*", "MeshInstance3D", true, false):
		for index in piece.mesh.get_surface_count():
			var paint := piece.mesh.surface_get_material(index) as StandardMaterial3D
			var tags: Dictionary = paint.get_meta("extras", {})
			if tags.get("lens", 0) == 2:
				if not _rear_lamps:
					_rear_lamps = paint.duplicate()
				piece.set_surface_override_material(index, _rear_lamps)
			elif tags.get("car_paint", false):
				piece.set_surface_override_material(index, _body_paint)
	# La suspension agit sur la caisse, les pneus restent en contact avec la route.
	for wheel_name in ["Roue-AV-G", "Roue-AV-D", "Roue-AR-G", "Roue-AR-D"]:
		var wheel := _car.get_node("Taxi/" + wheel_name) as Node3D
		wheel.owner = null
		wheel.reparent(self, false)
		wheel.position *= SIZE
		_wheels.append(wheel)
	_car.scale = SIZE
	_make_launcher()


func animate(run, boss: Taxi, drift: float, night: float, reduced_motion: bool) -> void:
	var time: float = run.time
	var phase := boss.hotdog_time(time)
	var opening := smoothstep(-Taxi.TRUNK_LEAD, -1.14, phase) * (1.0 - smoothstep(0.20, Taxi.TRUNK_CLOSED, phase))
	var charge := smoothstep(-1.28, 0.0, phase) * (1.0 - smoothstep(0.0, 0.28, phase))
	var hit := 1.0 - smoothstep(0.0, 0.23, time - boss.last_hit_at)
	var kick := 0.0
	if not reduced_motion and phase >= 0.0 and phase < 0.50:
		kick = sin(phase * 16.0) * (1.0 - smoothstep(0.0, 0.50, phase))
	_lid.rotation.x = OPEN_ANGLE * opening - kick * 0.11
	var steer := 0.0 if reduced_motion else -0.32 * drift
	var roll := 0.0 if reduced_motion else -fmod(run.road_z / RADIUS, TAU)
	for i in _wheels.size():
		var wheel := _wheels[i]
		wheel.basis = Basis(Vector3.UP, steer if i < 2 else 0.0) * Basis.from_scale(SIZE) * Basis(Vector3.RIGHT, roll)
	var bob := 0.0 if reduced_motion else 0.038 * sin(run.road_z * 0.61) - 0.09 * charge
	_car.position.y = bob
	_car.rotation.x = 0.027 * kick
	_launcher.transform = Transform3D(Basis(Vector3.RIGHT, _car.rotation.x), _car.position).translated_local(OUTLET)
	_launcher.visible = opening > 0.16
	_stage_shots(boss, phase, opening)
	_render_burst(phase, reduced_motion)
	_headlight.light_energy = 4.1 * night
	_headlight.visible = night > 0.01
	_rear_lamps.emission_energy_multiplier = 1.0 + 1.7 * night + 5.0 * charge
	_charge.albedo_color = Color("#e75819").lerp(Color("#ffe892"), charge)
	var damage := hit * (0.32 if reduced_motion else 1.0)
	_body_paint.set_shader_parameter("damage", damage)
	_body_paint.set_shader_parameter("fill_light", lerpf(0.23, 0.06, night))


func _make_launcher() -> void:
	_launcher.name = "HotdogLauncher"
	add_child(_launcher)
	# La bouche du lanceur est encastrée dans la traverse sous la malle.
	var shell := Models._surface(Models._material(true))
	var light := Models._surface(_charge)
	_charge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var outer := _bezel(2.68, 0.85, -0.23)
	var rim := _bezel(2.55, 0.74, -0.03)
	var lip := _bezel(2.47, 0.65, -0.03)
	var inner := _bezel(2.36, 0.56, -0.21)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		var chrome := Color("#a6aac1") if outer[i].y > 0 else Color("#4c516b")
		Models._quad(shell, outer[i], outer[j], rim[j], rim[i], chrome)
		Models._quad(light, rim[i], rim[j], lip[j], lip[i], Color.WHITE)
		Models._quad(shell, lip[i], lip[j], inner[j], inner[i], Color("#2d3952"))
		Models._triangle(shell, inner[i], inner[j], Vector3(0, 0, -0.21), Color("#10192b"))
	var mesh := Models._commit(shell)
	Models._commit(light, mesh)
	_launcher.add_child(Models._instance(mesh))
	for i in 3:
		var dog := Models.hotdog()
		dog.rotation.x = FEED_ANGLE
		_launcher.add_child(dog)
		_loaded.append(dog)
	var fleck := SphereMesh.new()
	fleck.radial_segments = 5
	fleck.rings = 2
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	_burst.name = "LaunchSparks"
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst.material_override = paint
	_burst.multimesh = MultiMesh.new()
	_burst.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_burst.multimesh.use_colors = true
	_burst.multimesh.mesh = fleck
	_burst.multimesh.instance_count = FLECK_COUNT
	_burst.hide()
	_launcher.add_child(_burst)


static func _bezel(x: float, y: float, z: float) -> PackedVector3Array:
	var cut := 0.21
	return PackedVector3Array([
		Vector3(x, y - cut, z), Vector3(x - cut, y, z), Vector3(-x + cut, y, z), Vector3(-x, y - cut, z),
		Vector3(-x, -y + cut, z), Vector3(-x + cut, -y, z), Vector3(x - cut, -y, z), Vector3(x, -y + cut, z),
	])


func _stage_shots(boss: Taxi, phase: float, opening: float) -> void:
	_targets.clear()
	if phase < 0.0:
		_targets.assign(boss.attack_target_lanes)
	else:
		for shot in boss.projectiles:
			if shot.kind == "hotdog" and shot.progress < RELEASE_PROGRESS:
				_targets.append(shot.target_lane)
	# Deux cibles du même côté du centre doivent sortir de deux emplacements distincts.
	_targets.sort()
	var feed := smoothstep(-Taxi.WARNING_SECONDS, -0.36, phase)
	_launcher.scale.y = maxf(0.01, smoothstep(0.16, 0.68, opening))
	for i in _loaded.size():
		var dog := _loaded[i]
		dog.visible = phase < 0.0 and i < _targets.size() and feed > 0.0
		if dog.visible:
			dog.position = Vector3(_slot_x(i), 0.0, lerpf(-0.49, 0.0, feed))
			dog.scale = Vector3.ONE * _loaded_size() * feed


func _slot_x(index: int) -> float:
	return (index - 0.5 * (_targets.size() - 1)) * (2.36 if _targets.size() == 2 else SLOT)


func _loaded_size() -> float:
	match _targets.size():
		3: return 0.73
		2: return 1.03
		_: return 1.25


# Prolonger la sortie du chargeur jusqu’à l’arc simulé, avant toute zone de contact.
func launch_projectile(prop: Node3D, shot: Dictionary) -> void:
	var blend := smoothstep(0.0, RELEASE_PROGRESS, shot.progress)
	if blend < 1.0:
		var slot := _targets.find(shot.target_lane)
		var offset := Vector3(_slot_x(slot), 0.0, shot.from_z - shot.z)
		var start := _launcher.global_transform * Transform3D(Basis(Vector3.RIGHT, FEED_ANGLE), offset)
		prop.global_transform = start.interpolate_with(prop.global_transform, blend)
	prop.scale = Vector3.ONE * lerpf(_loaded_size(), 1.35, blend)


func _render_burst(phase: float, reduced_motion: bool) -> void:
	_burst.visible = not reduced_motion and phase >= 0.0 and phase < 0.36
	if not _burst.visible:
		return
	var t := phase / 0.36
	for i in FLECK_COUNT:
		var a := TAU * float(i) / FLECK_COUNT
		var ray := Vector3(cos(a), sin(a), 0.0)
		var spread := t * (1.7 + 0.46 * sin(i * 8.3))
		var at := ray * Vector3(2.0 + spread, 0.44 + spread, 0.0)
		at += Vector3(0.0, -0.66 * t * t, 0.12 + t * (3.4 + sin(i * 2.4)))
		var basis := Basis(Vector3.BACK, a) * Basis.from_scale(Vector3(0.88, 0.16, 0.17) * (1.0 - t))
		_burst.multimesh.set_instance_transform(i, Transform3D(basis, at))
		_burst.multimesh.set_instance_color(i, Color("#ff9d29") if i % 2 else Color("#fff3ac"))
