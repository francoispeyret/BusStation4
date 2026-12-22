extends RefCounted
## Deux invocations jouées par le moteur de course, une étape par image du montage.

const Run := preload("res://arcade/run.gd")
const Road := Run.Road
const FPS := preload("res://view/trailer_shots.gd").FPS
const CAST_FRAME := 10

var run: Run
var _fennec: bool
var _frame: int


func start(id: String) -> void:
	_fennec = id == "ultra_fennec"
	_frame = 0
	run = Run.new(true, false)
	run.start(27)
	run.biome = "desert" if _fennec else "bridge"
	run.set_route([run.biome, run.biome, run.biome])
	run.distance = 354.0 if _fennec else 221.0
	run.road_z = Road.z_at_distance(run.distance)
	run.world_heading = atan(Road.road_slope(run.road_z))
	run.speed = 108.0 if _fennec else 120.0
	run.target_speed = run.speed
	run.objects.clear()
	run._traffic.reset(27, run.road_z)
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	if _fennec:
		run._add_object(-1, 21, "barrier")
		run._add_object(0, 21, "barrier")
		run._add_object(1, 58, "barrier")
		run._traffic.add_vehicle("car", -1, 1, 39)
		run._traffic.add_vehicle("convertible", -1, -1, 60)
	else:
		for lane in [-1, 0, 1]:
			run._add_object(lane, 31.0, "barrier")
			var car := run._traffic.add_vehicle("car" if lane == 0 else "convertible", -1, lane, 58.0)
			car.swerve_at = -1.0
			car.speed = 10.0
	run.store_spell(id)


func _point(z: float, height: float, side := 0.0) -> Vector3:
	return Vector3(Road.road_x(run.road_z + z) + side, height, -z)


func _frame_flock(camera: Camera3D, frame: int, reduced_motion: bool) -> void:
	var u := frame / 134.0
	var lead := run.attack_spell
	var z := lead.absolute_z() - run.road_z if lead != null else Run.BUS_HALF_LENGTH + 0.40
	camera.position = _point(z - 9.7, 5.4 + 5.5 * u, lerpf(-4.3, 3.2, u))
	camera.fov = lerpf(49.0, 46.0, u)
	camera.look_at(_point(z + 0.5, 1.7))
	if not reduced_motion:
		camera.rotate_object_local(Vector3.BACK, deg_to_rad(-6.0 + 11.0 * u))


func render(road, frame: int) -> void:
	var stage = road._stage
	var camera: Camera3D = stage.camera
	while _frame < frame:
		_frame += 1
		if _frame == CAST_FRAME:
			run.release_spell()
		run.world_heading = atan(Road.road_slope(run.road_z))
		run.step((1.0 if _fennec else 0.34) / FPS, 0.0, false)
		# Les traînées appartiennent à la vue. En cas de saut, échantillonner
		# les derniers mètres du vol sans redessiner toute la course.
		var gap := frame - _frame
		if run.attack_spell != null and not stage.reduced_motion and gap > 0 and gap <= 32 and gap % 4 == 0:
			_frame_flock(camera, _frame, false)
			road._attack_spells.render_run(run, camera, false, false)
	run.set_lighting_hour(17.2 if _fennec else 19.7)
	road.render_run(run)
	if _fennec:
		var u := frame / 135.0
		var rise := smoothstep(0.03, 0.38, u)
		var azimuth := deg_to_rad(-84.0 + 124.0 * u)
		var radius := 10.0 + 9.0 * rise - 2.8 * smoothstep(0.6, 1.0, u)
		camera.position = _point(-radius * cos(azimuth), 2.2 + 8.5 * u, radius * sin(azimuth))
		camera.fov = 45.0 + 4.0 * rise
		camera.look_at(_point(1.0, 1.9 + 3.0 * rise))
		if not stage.reduced_motion:
			camera.rotate_object_local(Vector3.BACK, deg_to_rad(5.0 - 10.0 * u))
	else:
		_frame_flock(camera, frame, stage.reduced_motion)
		# La courbure du pont dépend de la caméra, désormais au milieu du vol.
		road._traffic.render_run(run, camera, stage.night, stage.reduced_motion, stage.daylight)
		road._attack_spells.render_run(run, camera, false, stage.reduced_motion)
	stage.daylight.align_ground_horizon(camera)
