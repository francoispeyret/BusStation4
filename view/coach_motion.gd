extends RefCounted
## Les gestes sont fonction du temps de course. Pause et reprise conservent la pose.
const Run := preload("res://arcade/run.gd")
const Dragon := preload("res://view/dragon_motion.gd")
const WIPER_AXIS := Vector3(0, 0.237053, -0.971496)


static func pose(id: String, joints: Dictionary[String, Node3D], run: Run, still: bool, rain: float) -> void:
	var time := run.time
	var drive := 0.0 if still else clampf(absf(run.speed) / 45.0, 0.0, 1.0)
	var opening := run.passengers.door_open if run.phase == "boarding" else 0.0
	if still and opening > 0.0:
		opening = 1.0
	match id:
		"dragon":
			Dragon.pose(joints, run, still)
		"licorne":
			joints.mane.rotation.y = 0.045 * drive * sin(time * 4.0)
			joints.tail.rotation.z = 0.14 * drive * sin(time * 4.0 - 0.8)
		"neon":
			joints.disco.rotation.y = 0.0 if still else fmod(time * 1.32, TAU)
		"lilas":
			joints.bell.rotation.x = deg_to_rad(5.0) * drive * sin(time * 5.0)
		"ecolier":
			joints.sign_left.rotation.y = -1.46 * opening
			joints.sign_right.rotation.y = 1.46 * opening
	if joints.has("door_front"):
		# Les vantaux du GLB sont sur le flanc droit. Le quai gauche garde sa porte de service.
		var angle := 1.52 * opening if run.stop_side(run.road_lap()) > 0 else 0.0
		joints.door_front.rotation.y = angle
		joints.door_back.rotation.y = -angle
	if joints.has("wiper_left"):
		var sweep := 0.0 if still else smoothstep(0.03, 0.45, rain) * (0.5 - 0.5 * cos(time * 6.4))
		if id == "nocturne":
			# Le pare-brise de Nuit Express est incliné. Les balais convergent en bas.
			joints.wiper_left.basis = Basis(WIPER_AXIS, -sweep)
			joints.wiper_right.basis = Basis(WIPER_AXIS, sweep)
		else:
			joints.wiper_left.rotation.z = 0.90 * sweep
			joints.wiper_right.rotation.z = 0.90 * sweep


static func lights(paint: ShaderMaterial, id: String, run: Run, still: bool) -> void:
	var beacon := 0.0
	var boost := 0.0
	if id in ["crs", "pompier"]:
		beacon = 0.0 if still else sin(TAU * run.time * 1.15)
		boost = 0.35
	elif id == "ecolier" and run.phase == "boarding":
		beacon = 0.0 if still else sin(TAU * run.time)
		boost = 0.4
	paint.set_shader_parameter("beacon", beacon)
	paint.set_shader_parameter("boost", boost)
	paint.set_shader_parameter("equalizer", run.time if id == "neon" and not still else 0.0)
