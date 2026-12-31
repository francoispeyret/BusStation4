extends RefCounted
## Chaque prise possède une course privée. Hors simulations, les positions dépendent
## uniquement de l'image du montage, quelle que soit la fréquence de rendu.

const Run := preload("res://arcade/run.gd")
const Road := Run.Road
const Boss := preload("res://view/trailer_boss.gd")
const Edit := preload("res://view/trailer_shots.gd")
const Gameplay := preload("res://view/trailer_gameplay.gd")
const Village := preload("res://view/trailer_village.gd")
const Whale := preload("res://view/giants/whale.gd")
const SEED := 27

var run: Run
var shot: Dictionary
var _gameplay: Gameplay
var _village: Village
var _boss: Boss
var _giant: bool
var _length: int


func _init(index: int) -> void:
	shot = Edit.SHOTS[index]
	_length = Edit.SHOTS[index + 1].at - shot.at
	if shot.get("mode") == "play":
		_gameplay = Gameplay.new()
		_gameplay.start(shot)
		run = _gameplay.run
		return
	if shot.get("mode") == "boss":
		_boss = Boss.new()
		_boss.start(shot.id)
		run = _boss.run
		return

	run = Run.new(true, false)
	_giant = shot.get("mode") == "giant"
	if _giant:
		run.start_giant_debug(shot.id, SEED)
	else:
		run.start(SEED)
		run.set_route([shot.biome, shot.biome, shot.biome])
		run.biome = shot.biome
	if shot.get("mode") == "village":
		_village = Village.new()
	elif shot.id == "phares":
		# Garder le quai vide à la reprise de la route.
		run.passengers.arrive(SEED, 1, run.stop_passengers(1))
		run.passengers.advance(1.0)
	# Le décor du prochain plan se prépare à sa position d'entrée.
	run.road_z = Road.z_at_distance(_distance(shot.start))


func _distance(metres: float) -> float:
	return Run.Giants.center_metres(run.lap) - metres if _giant else metres


func render(road, frame: int) -> void:
	if _gameplay:
		_gameplay.render(road, frame)
		return
	if _village:
		_village.render(road, run, shot, frame, _length)
		return
	if _boss:
		_boss.render(road, frame)
		return
	var u := float(frame) / (_length - 1)
	var seconds := float(frame) / Edit.FPS
	var ramp: float = shot.get("ramp", 0.0)
	var travel := u + ramp * sin(u * TAU) / TAU
	var metres := _curve(shot.tempo, u) if shot.has("tempo") else lerpf(shot.start, shot.end, travel)
	run.time = _curve(shot.motion, u) if shot.has("motion") else 6.0 + seconds * shot.get("rate", 1.0)
	run.distance = _distance(metres)
	run.road_z = Road.z_at_distance(run.distance)
	run.world_heading = atan(Road.road_slope(run.road_z))
	run.speed = absf(shot.start - shot.end) * Edit.FPS / _length * 3.6 * (1.0 + ramp * cos(u * TAU))
	run.gear = mini(6, 1 + floori(run.speed / 21))
	run.rpm = roundi(1500 + run.speed * 89 / (1.0 + (run.gear - 1) * 0.64))
	run.lap_progress = fposmod(run.distance / 1000.0, 1.0)
	run.lighting_time_override = shot.light + seconds * shot.get("clock", 1.0)
	_animate_bus(u, seconds)
	_place_traffic(seconds)
	road.render_run(run)
	var camera: Camera3D = road._stage.camera
	if _giant and road._stage.reduced_motion:
		_frame_still_giant(camera)
	elif shot.id == "whale":
		_frame_whale(camera, u, metres)
	elif _giant:
		camera.fov *= lerpf(shot.f0, shot.f1, smoothstep(0.0, 1.0, u))
		camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(travel * shot.get("pitch1", 0.0)))
		camera.rotate_object_local(Vector3.UP, deg_to_rad(travel * shot.get("yaw1", 0.0)))
		camera.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(shot.roll0, shot.roll1, travel)))
	elif shot.id == "pilote":
		_frame_pilot(road._alien_view._boss_ship, camera, u)
	else:
		_frame_coach(camera, u)
	road._stage.daylight.align_ground_horizon(camera)


func _animate_bus(u: float, seconds: float) -> void:
	if shot.has("lane"):
		run.lane_x = _curve(shot.lane, u)
		var drift := _curve(shot.lane, minf(1, u + 0.002)) - _curve(shot.lane, maxf(0, u - 0.002))
		var forward := 0.004 * maxf(0.1, shot.end - shot.start)
		run.heading = clampf(atan(drift * Road.LANE_WIDTH / forward), -0.255, 0.255)
		run.steer = run.heading * 3.0
	if shot.has("rocket"):
		run.rocket_remaining = 400.0 - seconds * 75.0
	if shot.has("jump"):
		var jump: Array = shot.jump
		var t := inverse_lerp(jump[0], jump[1], run.distance)
		var airborne := t > 0.0 and t < 1.0
		run.jumps._jump_progress = t if airborne else 0.0
		run.jump_height = (0.45 + 4.0 * jump[2] * t) * (1.0 - t) if airborne else 0.0
		if jump[3] == "roll":
			run.spin_axis = Vector3.FORWARD if airborne else Vector3.ZERO
			run.spin_angle = TAU * smoothstep(0.08, 0.94, t) if airborne else 0.0


func _place_traffic(seconds: float) -> void:
	run.objects.clear()
	var id := 0
	for prop: Array in shot.get("props", []):
		id += 1
		var z := Road.z_at_distance(prop[2]) - run.road_z
		if z >= -14 and z < 200:
			run.objects.append({"id": id, "lane": prop[1], "type": prop[0], "z": z, "passed": z < 0})
	run._traffic.reset(SEED, run.road_z)
	for car: Array in shot.get("vehicles", []):
		var z := Road.z_at_distance(shot.start + car[2] + seconds * car[3]) - run.road_z
		if z > -120:
			run._traffic.add_vehicle(car[0], signi(car[3]), car[1], z)


func _frame_coach(camera: Camera3D, u: float) -> void:
	var forward := Vector3(sin(run.world_heading), 0.0, -cos(run.world_heading))
	var right := forward.cross(Vector3.UP)
	var pivot := Vector3(Road.road_x(run.road_z), 0.0, 0.0)
	pivot.x += run.lane_x * Road.LANE_WIDTH * shot.get("follow", 1.0)
	pivot.y += run.jump_height * shot.get("lift", 1.0)
	var weight := lerpf(u, smoothstep(0.0, 1.0, u), shot.get("ease", 0.3))
	var pose := PackedFloat64Array()
	for i in shot.camera[0].size():
		pose.append(lerpf(shot.camera[0][i], shot.camera[1][i], weight))
	var angle := deg_to_rad(pose[0])
	camera.position = pivot + (right * sin(angle) - forward * cos(angle)) * pose[1] + Vector3.UP * pose[2]
	camera.fov = pose[4]
	camera.look_at(pivot + Vector3.UP * pose[3] + forward * pose[6] + right * pose[7])
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(pose[8]))
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(pose[5]))


# Reculer à la plongée pour garder la gerbe à droite et le phare à gauche.
func _frame_whale(camera: Camera3D, u: float, ahead: float) -> void:
	var bridge := Road.z_at_distance(run.distance + ahead)
	var bus := Vector3(Road.road_x(run.road_z), 0.0, 0.0)
	var lift := smoothstep(0.02, 0.4, u)
	var sweep := smoothstep(0.24, 0.74, u)
	var dive := smoothstep(0.60, 0.993, u)
	var dolly := smoothstep(0.0, 0.62, u)
	var x := Whale.HALF_WIDTH * (2.0 * Whale.phase(ahead) - 1.0)
	var focus := lerpf(0.52, 0.9, lift) + 0.1 * dive
	camera.position = bus + Vector3(8.5 - 12.5 * sweep + 13.0 * dive,
		10.5 - 4.1 * lift + 5.0 * dive, 25.0 + 2.5 * dolly + 51.0 * dive)
	camera.look_at(Vector3(Road.road_x(bridge) + x * focus,
		lerpf(4.0, 15.0, lift) - 12.0 * dive, run.road_z - bridge))
	camera.fov = 52.0 - 10.0 * dolly + 16.0 * dive
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(-4.0 + 6.0 * smoothstep(0.0, 1.0, u)))


# Avec les animations réduites, les géants restent sur le bas-côté. Adopter
# un angle large et constant qui montre à la fois le bus et la créature.
func _frame_still_giant(camera: Camera3D) -> void:
	var side: float = run.giant_for_lap(run.lap).side
	var pan := side * 0.51
	var pitch := 0.22 if shot.id == "whale" else 0.10
	camera.position = Vector3(Road.road_x(run.road_z) - side * 7.0, 15.0, 38.0)
	if shot.id == "moth":
		camera.position.x = Road.road_x(run.road_z - camera.position.z) - 5.5
		pan = atan2(Road.road_x(run.road_z) - camera.position.x, camera.position.z) + 0.29
		pitch = 0.02
	camera.fov = 56.0
	camera.look_at(camera.position + Vector3(sin(pan), -tan(pitch), -cos(pan)))


func _frame_pilot(ship, camera: Camera3D, u: float) -> void:
	ship.show()
	ship.position = Vector3(Road.road_x(run.road_z), 7.0, 0.0)
	ship.rotation = Vector3(0, -0.18 + 0.32 * u, 0.05 - 0.14 * u)
	ship.sample(8.0 + u * 1.25, false, 0.0)
	camera.position = ship.position + Vector3(2.0 - u * 3, 4.7 - u * 0.8, 11.0 - u * 4.4)
	camera.look_at(ship.position + Vector3.UP * (3.28 + u * 0.44))
	camera.fov = lerpf(37, 31, u)
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(5, -3, u)))


# Interpolation cubique de Hermite, avec tangente nulle par défaut.
static func _curve(keys: Array, u: float) -> float:
	for i in range(1, keys.size()):
		var b: Array = keys[i]
		if u > b[0]:
			continue
		var a: Array = keys[i - 1]
		var span: float = b[0] - a[0]
		var t := clampf((u - a[0]) / span, 0, 1)
		var value := lerpf(a[1], b[1], smoothstep(0, 1, t))
		if a.size() > 2:
			value += span * t * (1 - t) * ((1 - t) * a[2] - t * b[2])
		return value
	return keys[-1][1]
