extends RefCounted
## Les deux pilotes se séparent dans le trafic et reprennent leur formation
## sur les tremplins. Le monde partagé avance au pas du montage.

const CoopRun := preload("res://arcade/coop_run.gd")
const Run := CoopRun.Run
const Road := Run.Road
const FPS := preload("res://view/trailer_shots.gd").FPS
const CUT := 136
const SEED := 27

var run: Run
var _coop := CoopRun.new()
var _frame := 0


func start() -> void:
	_coop.start(SEED)
	_frame = 0
	run = _coop.camera_run()
	for player in _coop.players:
		player.set_route(["mesa", "mesa", "mesa"])
		player.set_lighting_hour(7.5)
		player.distance = 208.0
		player.road_z = Road.z_at_distance(player.distance)
		player.world_heading = atan(Road.road_slope(player.road_z))
		player.speed = 90.0
		player.target_speed = player.speed
	run.objects.clear()
	run._traffic.reset(SEED, run.road_z)
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	run._traffic.add_vehicle("motorcycle", -1, 0.0, 29.0)
	run._traffic.add_vehicle("convertible", 1, -1.0, 18.0)
	run._traffic.add_vehicle("work_van", 1, 1.0, 21.0)
	run._traffic.add_vehicle("tractor", 1, 0.0, 45.0)
	for lane in [-1, 1]:
		run._add_object(lane, 73.0, "ramp")
		run._add_object(lane, 85.0, "barrier")


func render(road, frame: int) -> void:
	if road._partner == null:
		road.set_partner(_coop.players[1], "lagon")
	while _frame < frame:
		var dodges := Vector2i.ZERO
		if _frame == 24:
			dodges = Vector2i(-1, 1)
		elif _frame == 108:
			dodges = Vector2i(1, -1)
		_coop.step(1.0 / FPS, [Vector4.ZERO, Vector4.ZERO], 0, dodges)
		_frame += 1
	road.render_run(run)
	var stage = road._stage
	var camera: Camera3D = stage.camera
	var heading := atan(Road.road_slope(run.road_z))
	var forward := Vector3(sin(heading), 0.0, -cos(heading))
	var right := forward.cross(Vector3.UP)
	var center := Vector3(Road.road_x(run.road_z), run.jump_height * 0.7, 0.0)
	center.x += (run.lane_x + _coop.players[1].lane_x) * Road.LANE_WIDTH * 0.5
	var roll: float
	if frame < CUT:
		var u := float(frame) / CUT
		roll = lerpf(-3.0, 2.0, u)
		camera.fov = 58.0
		camera.position = center - forward * (12.0 + u * 2.0)
		camera.position += right * lerpf(-2.0, 2.0, u) + Vector3.UP * lerpf(6.0, 9.0, u)
		camera.look_at(center + forward * 3.0 + Vector3.UP * 1.75)
	else:
		var u := inverse_lerp(CUT, 270, frame)
		roll = lerpf(2.0, -4.0, u)
		camera.fov = 50.0
		camera.position = center + forward * lerpf(14.0, 9.7, u)
		camera.position += right * lerpf(-2.5, 2.2, u) + Vector3.UP * lerpf(5.5, 2.1, u)
		camera.look_at(center + Vector3.UP * 2.0)
		# La chaussée se courbe depuis la caméra. Recaler les voitures
		# maintenant que la prise regarde vers l'arrière.
		road._traffic.render_run(run, camera, stage.night, stage.reduced_motion, stage.daylight)
		road._update_props(run)
	for label: Label3D in [road._driver_label, road._partner_label]:
		label.scale = Vector3.ONE * 1.5
		label.position.y += 0.3 if frame < CUT else 0.0
	if not stage.reduced_motion:
		camera.rotate_object_local(Vector3.BACK, deg_to_rad(roll))
	stage.daylight.align_ground_horizon(camera)
