extends RefCounted
## Les commandes de pouvoir et les impacts sont ceux du jeu. Seules la grille
## de barrages et les caméras sont préparées spécialement pour le montage.

const Run := preload("res://arcade/run.gd")
const Road := Run.Road
const Ride := preload("res://arcade/alien_ride.gd")
const FPS := preload("res://view/trailer_shots.gd").FPS
const CRUISE := Ride.MAX_SPEED_KMH / 3.6 / Ride.ACCELERATION
const ROWS := [
	["barrier", "cone", "barrier"], ["cone", "barrier", "cone"],
	["barrier", "delivery_box", "cone"], ["stop_sign", "barrier", "cone"],
	["cone", "delivery_box", "barrier"], ["cone", "cone", "delivery_box"],
]

var run: Run
var _frame := 0
var _flight: bool


func start(shot: Dictionary) -> void:
	_flight = shot.spell == "alien"
	run = Run.new(true, false)
	run.start(27, false, 0.0, shot.get("light", Run.LIGHT_NOON_SECONDS))
	run.set_route([shot.biome])
	if _flight:
		run.spawns.reset(0.0, 0)
	else:
		_barricades()
	run.store_spell(shot.spell)
	run.release_spell()
	if _flight:
		# Entrer dans le plan après l'approche, le levage du bus et l'accélération.
		for seconds: float in [Ride.APPROACH_SECONDS, Ride.LIFT_SECONDS, CRUISE]:
			run.transport.advance_ride(seconds)
			run.time += seconds


func _barricades() -> void:
	run.distance = 320.0
	run.road_z = Road.z_at_distance(run.distance)
	run.world_heading = atan(Road.road_slope(run.road_z))
	run.guidance_enabled = true
	run.speed = 176.0
	run.boost = 1.8
	run.objects.clear()
	run.spawns._next_road_item_z = INF
	run._traffic.reset(27, run.road_z)
	run._traffic._next_spawn = INF
	for i in 12:
		var row: Array = ROWS[i % ROWS.size()]
		for lane in range(-1, 2):
			run.spawns.add_object(lane, 13.0 + 8.5 * i + lane * 1.4, row[lane + 1])


func render(road, frame: int, length: int) -> void:
	while _frame < frame:
		run.step(1.0 / FPS, 0.0, false)
		_frame += 1
	if _flight:
		run.set_lighting_hour(19.85)
	road.render_run(run)
	var camera: Camera3D = road._stage.camera
	var reduced: bool = road._stage.reduced_motion
	var u := 0.5 if reduced else float(frame) / (length - 1)
	if _flight:
		_frame_ship(road, camera, u, reduced)
	else:
		_frame_storm(camera, smoothstep(0.0, 1.0, u))
	road._stage.daylight.align_ground_horizon(camera)


func _frame_storm(camera: Camera3D, u: float) -> void:
	var angle := deg_to_rad(lerpf(9.0, -34.0, u))
	var bus := Vector3(Road.road_x(run.road_z), 0.0, 0.0)
	var axis := Basis(Vector3.UP, -run.world_heading)
	var radius := lerpf(12.5, 11.6, u)
	camera.position = bus + axis * Vector3(sin(angle) * radius, lerpf(9.2, 4.9, u), cos(angle) * radius)
	camera.look_at(bus + axis * Vector3(0.0, lerpf(1.7, 4.36, u), lerpf(-6.1, -0.5, u)))
	camera.fov = lerpf(63, 56, u)
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(-4.0, 5.0, u)))


func _frame_ship(road, camera: Camera3D, u: float, reduced: bool) -> void:
	var forward := Vector3(sin(run.world_heading), 0.0, -cos(run.world_heading))
	var right := forward.cross(Vector3.UP)
	var pivot := Vector3(Road.road_x(run.road_z), 0.0, 0.0)
	# De la verrière aux réacteurs, la caméra descend au ras du trafic.
	camera.position = pivot + right * lerpf(6.0, -4.0, u) - forward * lerpf(19.0, 24.0, u)
	camera.position.y = lerpf(15.0, 4.5, u)
	camera.fov = 58.0
	camera.look_at(pivot + Vector3.UP * 9.45)
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(7.0, -5.0, u)))

	# Recaler le vaisseau sur la route courbée depuis ce point de vue.
	road._alien_view.render_run(run, camera, false, Vector2.ZERO)
	var ship = road._alien_view._bonus_ship
	ship.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(-11.0, 9.0, u)))
	ship.sample(run.time, reduced, 0.0, 0.75)
