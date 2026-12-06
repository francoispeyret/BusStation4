extends Node3D

const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const APPROACH_START_Z := 260.0
const DRIFT_START_Z := 51.0

var lamp_level := 0.0


func render_boss(_run, _boss, _camera: Camera3D, _reduced_motion: bool) -> void:
	pass


static func road_pose(road_z: float, lane: float, z: float, height: float, camera: Camera3D) -> Transform3D:
	var absolute_z := road_z + z
	var origin := Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, 0.0, -z)
	origin.y = height + Biomes.ground_bend(origin, camera)
	var forward := Vector3(Road.road_slope(absolute_z), 0.0, -1.0)
	var gradient := Biomes.ground_bend_gradient(origin, camera)
	forward.y = gradient.dot(forward)
	return Transform3D(Basis.looking_at(forward, Vector3.UP - gradient), origin)


static func turning_approach(road_z: float, boss_z: float, elapsed: float, drift_at: float,
		duration: float, camera: Camera3D, reduced_motion: bool, trail_z := 0.0) -> Transform3D:
	var approach := minf(elapsed / drift_at, 1.0)
	var drift := clampf((elapsed - drift_at) / (duration - drift_at), 0.0, 1.0)
	var coasting := 1.0 - pow(1.0 - drift, 2.6)
	var swing := sin(PI * smoothstep(0.0, 1.0, drift))
	var lane := -0.74 * swing * swing
	# Le toit reste sous la crête de la chaussée au début de l'approche.
	var z := lerpf(APPROACH_START_Z, DRIFT_START_Z, approach) + (boss_z - DRIFT_START_Z) * coasting + trail_z
	var pose := road_pose(road_z, lane, z, 0.0, camera)
	var movement := 0.48 if reduced_motion else 1.0
	# Le boss vient de face avant de se remettre dans le sens du bus.
	var yaw := PI * (1.0 - smoothstep(0.0, 0.89, drift))
	yaw -= 0.19 * sin(PI * smoothstep(0.68, 1.0, drift)) * movement
	return Transform3D(pose.basis * Basis.from_euler(Vector3(0.0, yaw, -0.10 * swing * movement)), pose.origin)
