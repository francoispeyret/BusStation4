extends RefCounted
## Matin au premier arrêt. Le point de vue reste attaché au quai, y compris
## pendant le freinage du bus qui déplace les tronçons sous la caméra.
const Run := preload("res://arcade/run.gd")
const FPS := preload("res://view/trailer_shots.gd").FPS
const Road := Run.Road
const Stop := preload("res://view/bus_stop.gd")
const Section := preload("res://view/biomes/road_section.gd")


func render(road, run: Run, shot: Dictionary, frame: int, length: int) -> void:
	var u := float(frame) / (length - 1)
	var time := float(int(shot.at) + frame) / FPS
	var braking: bool = shot.id == "arrivee"
	var boarding: bool = shot.id == "embarquement"
	var travel := u * (2.0 - u) if braking else u
	run.time = 8.0 + time
	run.lighting_time_override = shot.light + 0.75 * frame / FPS
	run.distance = lerpf(shot.start, shot.end, travel)
	run.road_z = Road.z_at_distance(run.distance)
	run.world_heading = atan(Road.road_slope(run.road_z))
	run.speed = (shot.end - shot.start) * FPS * 3.6 / (length - 1) * (2.0 - 2.0 * u if braking else 1.0)
	var park := clampf((run.distance - 888.0) / 68.0, 0.0, 1.0)
	run.lane_x = -run.stop_lane * smoothstep(0.0, 1.0, park)
	run.heading = atan(-run.stop_lane * Road.LANE_WIDTH * 6.0 * park * (1.0 - park) / 68.0)
	run.steer = run.heading * 3.0
	if boarding:
		if run.passengers.marker == 0:
			run.passengers.arrive(run.course_seed, 1, run.stop_passengers(1))
		run.phase = "boarding"
		run.passengers.advance(clampf(u * 1.1, 0.0, 1.0))
	road.render_run(run)
	var stop: Stop = road._chunks[floori(Road.stop_z(1) / Section.CHUNK)].bus_stop
	var camera: Camera3D = road._stage.camera
	if not boarding and not road._stage.reduced_motion:
		_greet(stop, time)
	var v := lerpf(u, smoothstep(0.0, 1.0, u), 0.43)
	match shot.id:
		"abribus":
			_frame(camera, stop, Vector3(3.0, 0.47, 6.25).lerp(Vector3(1.0, 1.23, 4.90), v),
				Vector3(-2.2, 1.61, -1.05), lerpf(36.0, 43.0, v))
		"salut":
			_frame(camera, stop, Vector3(1.68, 0.96, -1.42).lerp(Vector3(1.1, 1.32, 0.45), v),
				Vector3(-2.69, 1.09, lerpf(-1.04, -0.9, v)), lerpf(31.0, 35.5, v))
		"arrivee":
			_frame(camera, stop, Vector3(-1.6, 1.3, -4.35).lerp(Vector3(-2.6, 1.08, -6.8), v),
				Vector3(-1.0, 1.21, 0.1).lerp(Vector3(-1.5, 1.56, -1.7), v), lerpf(54.0, 49.0, v))
		"embarquement":
			# Déboucher les visages dans l’ombre du véhicule.
			road._stage.daylight.environment.ambient_light_energy *= 1.95
			_frame(camera, stop, Vector3(-2.32, 1.17, 4.0).lerp(Vector3(-1.85, 1.38, 2.45), v),
				Vector3(lerpf(-1.79, -1.5, v), 1.23, -0.43), 51.0)
	road._stage.daylight.align_ground_horizon(camera)


static func _frame(camera: Camera3D, stop: Stop, eye: Vector3, target: Vector3, fov: float) -> void:
	camera.position = stop.to_global(eye)
	camera.look_at(stop.to_global(target))
	camera.fov = fov


static func _greet(stop: Stop, time: float) -> void:
	# La file du quai, avec la graine 27, commence par Omar et Coast.
	var rider := stop.passengers[0]
	var rig := rider.skeleton
	var turn := smoothstep(2.95, 3.8, time) * (1.0 - smoothstep(5.8, 7.72, time))
	var lift := smoothstep(3.75, 4.48, time) * (1.0 - smoothstep(5.12, 5.95, time))
	# L’épaule guide le salut. Le coude ne fléchit que sur son axe, jusqu’à 45°.
	var salute := 0.10 * cos((time - 4.58) * 7.0)
	rig.set_bone_pose_rotation(rig.find_bone("Spine"), Quaternion.from_euler(Vector3(-0.048, -0.46 * turn, 0.0)))
	rig.set_bone_pose_rotation(rig.find_bone("Head"), Quaternion.from_euler(Vector3(0.04, -0.12 - 0.46 * turn + 0.13 * cos(time * 2.5), 0.09 * turn)))
	rig.set_bone_pose_rotation(rig.find_bone("ArmR"), Quaternion.from_euler(Vector3(-0.12 + (1.17 + salute) * lift, 0.0, 0.045 + 0.42 * lift)))
	rig.set_bone_pose_rotation(rig.find_bone("ElbowR"), Quaternion(Vector3.RIGHT, 0.2 + 0.58 * lift))

	if stop.passengers.size() > 1:
		# Son voisin suit son regard un instant plus tard.
		var glance := smoothstep(4.1, 4.86, time) * (1.0 - smoothstep(6.48, 7.87, time))
		var other := stop.passengers[1].skeleton
		var head := other.find_bone("Head")
		other.set_bone_pose_rotation(head, Quaternion(Vector3.UP, -0.72 * glance) * other.get_bone_pose_rotation(head))
