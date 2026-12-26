extends Node3D

const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Model := preload("res://view/snowplow_boss_model.gd")
const THROW_SECONDS := 0.66
const BLADE_LEAD := 5.65
const REAR_BUMPER_Z := 4.48
const SPELL_WIDTH_SCALE := Run.SNOWPLOW_HALF_LANES * Road.LANE_WIDTH / Road.ROAD_HALF_WIDTH
const REAR_DETAIL_SCALE := 0.85
const FLIGHT_CLIMB := 135.0
const FLIGHT_DRIFT := 18.0

var lamp_level := 0.0
var _truck := Model.new()


func _ready() -> void:
	name = "Snowplow"
	add_child(_truck)
	_fit_details()
	hide()


func _fit_details() -> void:
	# Réduire les projecteurs autour de leur appui sur le toit.
	var rack := _truck.find_child("Rampe • longue portée", true, false) as MeshInstance3D
	var bounds := rack.get_aabb()
	rack.scale = Vector3(1.0, SPELL_WIDTH_SCALE, SPELL_WIDTH_SCALE)
	rack.position = Vector3(0, bounds.position.y, bounds.get_center().z) * (1.0 - SPELL_WIDTH_SCALE)
	# Le médaillon et les turbines restent ronds une fois la benne rétrécie.
	var compensation := Vector3(1.0 / SPELL_WIDTH_SCALE, 1.0, 1.0) * REAR_DETAIL_SCALE
	var badge := _truck.find_child("Insigne • flocon du Valhalla", true, false) as Node3D
	badge.scale = Vector3(compensation.x, compensation.y, 1.0)
	for mount: Node3D in _truck.find_children("Azimut_*", "Node3D", true, false):
		mount.basis = mount.basis.scaled(compensation)
		# Le socle se trouve 70 cm sous le pivot du canon.
		mount.position.y -= 0.70 * (1.0 - REAR_DETAIL_SCALE)


func render_run(run: Run, sweep: Dictionary, camera: Camera3D, showroom: bool, reduced_motion: bool) -> void:
	if showroom or sweep.is_empty():
		hide()
		return
	var elapsed := float(run.time) - float(sweep.start)
	var duration: float = sweep.duration
	var airtime := elapsed - duration
	visible = elapsed >= 0.0 and airtime < Run.SNOWPLOW_FLIGHT_SECONDS
	if not visible:
		return
	var start := Road.metres_at_z(sweep.z)
	var end := Road.metres_at_z(sweep.end_z)
	var speed := (end - start) / duration
	var z := Road.z_at_distance(start + speed * minf(elapsed, duration) - BLADE_LEAD)
	position = Vector3(Road.road_x(z) + sweep.get("lane", 0.0) * Road.LANE_WIDTH, 0.0, run.road_z - z)
	position.y = Biomes.ground_bend(position, camera)
	var forward := Vector3(Road.road_slope(z), 0, -1)
	var gradient := Biomes.ground_bend_gradient(position, camera)
	forward.y = gradient.dot(forward)
	basis = Basis.looking_at(forward, Vector3.UP - gradient)
	# Le camion apparaît à mesure que son pare-chocs arrière libère le bus.
	var opacity := smoothstep(-1.4, 5.3, -position.z - REAR_BUMPER_Z)
	if airtime > 0.0:
		opacity = 1.0
		var flight := airtime / Run.SNOWPLOW_FLIGHT_SECONDS
		# Prolonger la tangente au point de décollage pendant la montée.
		position += forward.normalized() * speed * airtime
		transform = flight_pose(transform, flight, reduced_motion)
	# La charnière et le pare-chocs du boss sont déjà aux cotes du Flocon.
	# Seule la largeur du camion passe de trois voies à deux, après la rotation.
	basis.x *= SPELL_WIDTH_SCALE
	_truck.animate(elapsed, speed * elapsed, elapsed, lamp_level, reduced_motion, opacity, 0.0)


static func flight_pose(pose: Transform3D, progress: float, reduced_motion: bool) -> Transform3D:
	var climb := progress * progress * lerpf(0.45, 1.0, progress)
	pose.origin += Vector3.UP * FLIGHT_CLIMB * climb
	if not reduced_motion:
		pose.origin += pose.basis.x * FLIGHT_DRIFT * progress * progress
		var tilt := smoothstep(0.0, 0.65, progress)
		pose.basis = pose.basis.rotated(pose.basis.x, 0.79 * tilt)
		pose.basis = pose.basis.rotated(-pose.basis.z, 0.27 * tilt)
	return pose


static func displaced(run: Run, group: String, reduced_motion: bool) -> Array[Dictionary]:
	var poses: Array[Dictionary] = []
	for owner: Run in [run, run.teammate()]:
		if owner == null or owner.snowplow.is_empty():
			continue
		var sweep := owner.snowplow
		var start := Road.metres_at_z(sweep.z)
		var end := Road.metres_at_z(sweep.end_z)
		for record: Dictionary in sweep[group]:
			var reach := inverse_lerp(start, end, Road.metres_at_z(record.z))
			var swept_at := float(sweep.start) + reach * float(sweep.duration)
			var elapsed := run.time - maxf(swept_at, record.cleared_at)
			var p := elapsed / THROW_SECONDS
			if p >= 1.0:
				continue
			var pose := record.duplicate()
			pose.z -= run.road_z
			if p > 0.0:
				var side := signf(record.lane - sweep.get("lane", 0.0))
				if side == 0.0:
					side = -1.0 if int(record.id) % 2 == 0 else 1.0
				var slide := p * (2.0 - p)
				pose.lane += side * slide * 3.5
				pose.z += 9.0 * slide
				pose.height = float(record.get("height", 0.0)) + (5.4 if reduced_motion else 20.0) * p * (1.0 - p)
				if not reduced_motion:
					pose.yaw = float(record.get("yaw", 0.0)) + side * slide * 2.8
					pose.roll = float(record.get("roll", 0.0)) + side * slide * 3.9
					pose.pitch = float(record.get("pitch", 0.0)) + slide * 2.1
			poses.append(pose)
	return poses
