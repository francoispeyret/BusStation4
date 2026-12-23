extends Node3D
## Le GLB donne les deux gabarits et les pivots. Seul le temps de course pilote le combat.

const Michu := preload("res://arcade/bosses/michu.gd")
const Road := preload("res://arcade/road.gd")
const Lights := preload("res://view/vehicle_lights.gd")
const SCENE := preload("res://assets/michu-boss.glb")
const PAINT := preload("res://view/michu_paint.gdshader")
const WHEEL_RADIUS := 1.15
const SCAN_TIME := 1.65
const WIDE_POSE := 40.0 / 24.0

var rig := SCENE.instantiate() as Node3D
var chassis := rig.get_node("SergeantMichu/Caisse/Chassis") as Node3D
var turret := chassis.get_node("Toit/Tourelle") as Node3D
var cannon := turret.get_node("Canon") as MeshInstance3D
var mouth := cannon.get_node("Buse") as Node3D
var arm := chassis.get_node("Baie/Bras") as Node3D
var collar := arm.get_node("Collier") as MeshInstance3D
var club := collar.get_node("Matraque") as MeshInstance3D
var wheels: Array[MeshInstance3D] = []
var doors: Array[MeshInstance3D] = []
var lights: Array[MeshInstance3D] = []
var _first := arm.get_node("Verin_01") as MeshInstance3D
var _second := arm.get_node("Verin_02") as MeshInstance3D
var _joint := arm.get_node("Rotule") as MeshInstance3D
var _shell := ShaderMaterial.new()
var _barrel := ShaderMaterial.new()
var _flashers: Array[ShaderMaterial] = []
var _halos: Array[OmniLight3D] = []
var _flares: Array[ShaderMaterial] = []
var _spots: Array[SpotLight3D] = []
var _beams := ShaderMaterial.new()
var _front := Lights.traffic_beam(Vector3(0, 2.4, -7.3))


func _init() -> void:
	name = "Fourgon"
	add_child(rig)
	add_child(_front)
	_shell.shader = PAINT
	_barrel.shader = PAINT
	_beams.shader = preload("res://view/michu_beam.gdshader")
	for piece: MeshInstance3D in chassis.find_children("*", "MeshInstance3D", true, false):
		piece.material_override = _shell
	cannon.material_override = _barrel
	for side: String in ["G", "D"]:
		doors.append(chassis.get_node("Baie/Porte_" + side))
		var flank := chassis.get_node("Flanc_" + side)
		var axle := flank.get_node("Pont_" + side)
		for index: String in ["AV", "M", "AR"]:
			wheels.append(axle.get_node("Roue_" + side + "_" + index))
		_add_lights(side, axle.get_node("Gyrophare_" + side),
			flank.get_node("Support_optique_" + side + "/Projecteur_" + side))


func fit_road(half: float) -> void:
	# La pose cinq voies est atteinte avant l’ouverture des portes dans la planche Blender.
	var player := rig.get_node("AnimationPlayer") as AnimationPlayer
	if half > Road.ROAD_HALF_WIDTH:
		player.play(player.get_animation_list()[0])
		player.seek(WIDE_POSE, true)
		player.stop(true)
	player.free()


func _add_lights(side: String, dome: MeshInstance3D, lens: MeshInstance3D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = PAINT
	_flashers.append(paint)
	dome.material_override = paint
	var bar := chassis.get_node("Bloc_central/Rampe_" + side) as MeshInstance3D
	bar.material_override = paint
	var halo := OmniLight3D.new()
	halo.light_color = Color("#218cff") if side == "G" else Color("#ff2442")
	halo.position = Vector3(0, 0.86, 0.58)
	halo.omni_range = 7.8
	halo.omni_attenuation = 0.78
	halo.light_specular = 0.55
	dome.add_child(halo)
	_halos.append(halo)
	var flare := ShaderMaterial.new()
	flare.shader = _beams.shader
	flare.set_shader_parameter("halo", halo.light_color)
	_flares.append(flare)
	_flare(dome, Vector3(0, 0.72, 0.68), flare)
	_flare(bar, Vector3(0, 0.38, -0.51), flare)
	lights.append(lens)
	# Le projecteur du GLB regarde +Z, le SpotLight Godot regarde −Z.
	var spot := Lights.headlight(Vector3.BACK * 0.57, 39.0, 12.5, 0.0)
	spot.rotation.y = PI
	lens.add_child(spot)
	_spots.append(spot)
	var cone := CylinderMesh.new()
	cone.radial_segments = 16
	cone.top_radius = 0.44
	cone.bottom_radius = 4.0
	cone.height = 21.0
	cone.cap_bottom = false
	cone.cap_top = false
	var shaft := MeshInstance3D.new()
	shaft.mesh = cone
	shaft.rotation.x = PI * 0.5
	shaft.position.z = -10.5
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.material_override = _beams
	spot.add_child(shaft)


func _flare(parent: Node3D, at: Vector3, paint: ShaderMaterial) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(4.5, 4.5)
	var sprite := MeshInstance3D.new()
	sprite.mesh = quad
	sprite.position = at
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.material_override = paint
	parent.add_child(sprite)


func animate(run, boss: Michu, local_target: Vector3, skid: float, night: float, reduced: bool) -> void:
	var time: float = run.time
	var exit := boss.exit_progress * Michu.OUTRO_SECONDS
	var power := 1.0 - smoothstep(Michu.ROLL_AT, Michu.ROLL_AT + 0.38, exit)
	var hit := (1.0 - smoothstep(0.0, 0.24, time - boss.last_hit_at)) * (0.28 if reduced else 1.0)
	var heat := smoothstep(Michu.EXPLODE_AT - 0.36, Michu.EXPLODE_AT, exit)
	var roll := -fmod(Road.metres_at_z(run.road_z + run.boss_relative_z(boss.z)) / WHEEL_RADIUS, TAU)
	for i in wheels.size():
		var steer := -0.22 * skid if i % 3 == 0 else 0.0
		wheels[i].basis = Basis.IDENTITY if reduced else Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, roll)
	_shell.set_shader_parameter("damage", hit)
	_shell.set_shader_parameter("heat", heat * (0.24 if reduced else 1.35))
	_shell.set_shader_parameter("night", night)
	_shell.set_shader_parameter("lamps", power * (0.65 + 0.65 * night))
	_front.light_energy = power * night * 4.2
	_front.visible = _front.light_energy > 0.01
	_scan(time, run.course_seed, night, power, reduced)
	_aim(boss, local_target, night, reduced)
	_swing(boss, local_target, reduced)


func _scan(time: float, key: int, night: float, power: float, reduced: bool) -> void:
	_beams.set_shader_parameter("strength", power * (0.12 + 0.20 * night))
	for i in 2:
		var side := 2.0 * i - 1.0
		var phase := time / SCAN_TIME + 0.42 * i
		var tick := floori(phase)
		var aim := Vector3(side * 7.0, 0, 22)
		if not reduced:
			aim = _scan_point(tick, key, i).lerp(_scan_point(tick + 1, key, i), smoothstep(0, 1, phase - tick))
		var base := (lights[i].get_parent() as Node3D).position + lights[i].position
		lights[i].basis = Basis.looking_at(aim - base, Vector3.UP, true)
		_spots[i].light_energy = lerpf(6.7, 3.4, night) * power
		_spots[i].visible = power > 0.01
		var pulse := 0.34 if reduced else pow(maxf(0.0, side * sin(time * 10.0)), 2.0)
		_flashers[i].set_shader_parameter("lamps", power * (0.42 + 3.25 * pulse))
		_flares[i].set_shader_parameter("strength", power * (0.09 + 0.69 * pulse) * (0.58 + 0.42 * night))
		_halos[i].light_energy = power * (0.24 + 1.9 * night) * (0.12 + pulse)
		_halos[i].visible = power > 0.01


static func _scan_point(tick: int, key: int, i: int) -> Vector3:
	var seed := float(hash([key, tick, i]) & 0xffff) / 65535.0
	if (tick + i) % 2 == 0:
		return Vector3(10.0 * seed - 5.0, 0, 17.0 + 14.0 * seed)
	return Vector3((2 * i - 1) * (12.0 + 9.0 * seed), 2.0 + seed * 6.0, 19.0)


func _aim(boss: Michu, target: Vector3, night: float, reduced: bool) -> void:
	var time := boss.attack_elapsed
	var aim := Vector3.BACK
	var charge := 0.0
	var recoil := 0.0
	if boss.attack == "jet":
		var dt := time - Michu.JET_WARNING
		charge = smoothstep(0.0, Michu.JET_WARNING, time)
		var track := smoothstep(0.0, 0.44, time) * (1.0 - smoothstep(Michu.JET_SECONDS - 0.14, Michu.JET_SECONDS, dt))
		aim = aim.slerp((target - turret.position + Vector3.UP * (Michu.JET_HEIGHT + 2.0)).normalized(), track)
		if dt > 0:
			recoil = 0.19 * sin(PI * clampf(dt / 0.21, 0, 1)) + 0.03 * sin(dt * 33.0)
	elif boss.attack == "grenade":
		var arc := target - turret.position + Vector3.UP * 17.66
		aim = aim.slerp(arc.normalized(), 1.0 - smoothstep(0.0, 0.49, time))
		recoil = 0.36 * sin(PI * clampf(time / 0.26, 0, 1))
	turret.rotation.y = atan2(aim.x, aim.z)
	cannon.rotation.x = -asin(clampf(aim.y, -1.0, 1.0))
	cannon.position = Vector3.ZERO if reduced else -cannon.basis.z * recoil
	_barrel.set_shader_parameter("night", night)
	_barrel.set_shader_parameter("lamps", 0.65 + 2.8 * charge)


func _swing(boss: Michu, target: Vector3, reduced: bool) -> void:
	var active := boss.attack == "baton"
	var left := Michu.STRIKE_COUNT + 2.0 * Michu.BATON_OPEN - boss.attack_elapsed
	var opening := minf(boss.attack_elapsed, left) / Michu.BATON_OPEN if active else 0.0
	var hinges := smoothstep(0.0, 0.62, opening)
	if boss.attack == "stops" and not reduced:
		var t := boss.attack_elapsed
		hinges = smoothstep(0.0, 0.23, t) * (1.0 - smoothstep(0.89, 1.27, t))
	for door in doors:
		door.rotation.y = signf(door.position.x) * hinges * 1.98
	arm.visible = opening > 0.0
	if not arm.visible:
		return
	# Le chariot ne franchit le seuil qu’après le passage des deux battants.
	var reach := smoothstep(0.46, 1.0, opening)
	arm.position.z = lerpf(3.04, 5.86, reach)
	var t := boss.strike_progress
	var recover := 1.0 - smoothstep(Michu.STRIKE_AT, 1.0, t)
	var sweep := smoothstep(0.0, 0.43, t) * recover
	var drop := smoothstep(0.46, Michu.STRIKE_AT, t) * recover
	var side := 1.0 if boss.strike_index % 2 == 0 else -1.0
	var guard := Vector3(0, 0, 1.778).lerp(Vector3(0.0, 1.12, 4.91), reach)
	var strike := target - arm.position + Vector3(side * 1.2 * (1.0 - drop), 6.3 - 2.50 * drop, 0.0)
	var end := guard.lerp(strike, sweep)
	var hinge := end * 0.46 + Vector3(side * 2.3 * sweep, 0.3 + 2.35 * sweep, 0) * reach
	_link(_first, Vector3.ZERO, hinge)
	_link(_second, hinge, end)
	_joint.position = hinge
	collar.position = end
	# La tige décrit son arc dans le plan transversal, sans traverser la caméra.
	var windup := 0.0 if reduced else 0.34 * sweep * (1.0 - drop)
	collar.rotation.z = -side * (windup + PI * drop)
	club.scale.y = lerpf(0.41, 1.0, smoothstep(0.58, 1.0, reach))


static func _link(part: Node3D, a: Vector3, b: Vector3) -> void:
	# Les vérins du GLB sont ancrés à leur base et mesurent un mètre sur +Z.
	var delta := b - a
	var basis := Basis.looking_at(delta, Vector3.UP, true)
	part.transform = Transform3D(basis.scaled_local(Vector3(1.0, 1.0, delta.length())), a)
