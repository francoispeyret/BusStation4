extends Node3D

const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")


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
