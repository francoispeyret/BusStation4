extends RefCounted
## Les plans de combat rejouent la simulation à 60 Hz, sans dessiner les images sautées.

const Run := preload("res://arcade/run.gd")
const Road := Run.Road
const FPS := preload("res://view/trailer_shots.gd").FPS
# Le travelling couvre la prise entière. Le montage commence à l’image « offset ».
const SHOTS := {
	"taxi": {"lap": Run.TAXI_BOSS_LAP, "seed": 45, "hour": 19.2, "start": 8.17, "frames": 150, "offset": 10},
	"spider": {"lap": Run.SPIDER_BOSS_LAP, "seed": 41, "hour": 18.8, "start": 1.94, "frames": 138, "offset": 11},
	"alien": {"lap": Run.ALIEN_BOSS_LAP, "seed": 27, "hour": 21.1, "start": 1.80, "frames": 120, "offset": 13},
	"michu": {"lap": Run.MICHU_DEBUG_LAP, "seed": 45, "hour": 20.3, "start": 2.30, "frames": 150, "offset": 7},
}

var run: Run
var _id: String
var _shot: Dictionary
var _frame: int


func start(id: String) -> void:
	_id = id
	_shot = SHOTS[id]
	_frame = 0
	run = Run.new()
	run.start_boss_debug(_shot.lap, _shot.seed)
	if id != "taxi":
		_advance(ceili(run.boss.entrance_seconds * FPS) + 1)
		run.continue_boss_dialogue()
		run.speed = 70.0
		run.target_speed = 70.0
	match id:
		"michu":
			_advance(100)
			run.boss.health = 1
			run.boss._take_hit(run, 0.0)
		"alien":
			run.objects.clear()
			run.spring_ready = true
			run.spawns.add_object(0.0, 2.8 * run.speed / 3.6, "ramp")
	_advance(roundi(_shot.start * FPS) + _shot.offset)


func _advance(steps: int) -> void:
	for i in steps:
		run.world_heading = atan(Road.road_slope(run.road_z))
		run.step(1.0 / FPS, 0.0, false)


func _point(z: float, height: float, side := 0.0) -> Vector3:
	return Vector3(Road.road_x(run.road_z + z) + side, height, -z)


func render(road, frame: int) -> void:
	_advance(frame - _frame)
	_frame = frame
	run.set_lighting_hour(_shot.hour)
	road.render_run(run)
	var camera: Camera3D = road._stage.camera
	var u: float = float(frame + _shot.offset) / (_shot.frames - 1)
	var aim: Vector3
	var roll := 0.0
	match _id:
		"taxi":
			var taxi: Node3D = road._boss_view._actor._taxi
			camera.position = _point(lerpf(22.0, 14.0, u), 2.3 + u * 2.5, lerpf(-3.2, 3.8, u))
			camera.fov = 38.5
			camera.look_at(taxi.position + Vector3.UP * 2.7)
			# Recaler les roues et les traces sur le sol courbé depuis cette caméra.
			road._boss_view.render_run(run, camera, false, road._stage.night)
			aim = taxi.position + Vector3.UP * 2.7
			roll = lerpf(5.0, -4.0, u)
		"spider":
			aim = _point(23.0, 3.45)
			camera.position = _point(lerpf(-11.0, -2.0, u), lerpf(4.5, 2.55, u), lerpf(6.0, 11.0, u))
			camera.fov = lerpf(33.0, 28.0, u)
			roll = lerpf(-5.0, 3.0, u)
		"alien":
			aim = _point(4.0, 3.95 + run.jump_height * 0.90)
			camera.position = _point(lerpf(-14.0, -10.0, u), lerpf(5.5, 3.8, u), lerpf(-7.0, -4.8, u))
			camera.fov = 46.0
			roll = lerpf(-5.0, 5.0, u)
		"michu":
			var z := run.boss.outro_focus.z - run.road_z
			aim = run.boss.outro_focus
			aim.z = -z
			aim.y += 1.2 * (1.0 - smoothstep(0.55, 0.75, u))
			camera.position = _point(z - lerpf(29.0, 21.0, u), lerpf(3.0, 7.0, u), lerpf(7.0, -5.0, u))
			camera.fov = 44.0
			camera.look_at(aim)
			road._boss_view.render_run(run, camera, false, road._stage.night)
			roll = lerpf(-4.0, 5.0, u)
	camera.look_at(aim)
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(roll))
	road._stage.daylight.align_ground_horizon(camera)
