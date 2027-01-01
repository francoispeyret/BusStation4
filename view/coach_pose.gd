extends RefCounted
## Pose de la caisse avant la courbure du terrain et la mise au sol des roues.
## Les angles et la suspension sont recalculés à chaque dessin à partir de la course.

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")

var coach: Node3D
var model: Dictionary
var up: float
var pitch: float
var roll: float
var inside_lift: float
var height_scale: float
var on_road: bool


func _init(body: Node3D, spec: Dictionary) -> void:
	coach = body
	model = spec


## Renvoie vrai si la suspension doit ramener les pneus au niveau du sol.
func apply(run: Run, bonus: String, showroom: bool, reduced_motion: bool) -> bool:
	var spring_ready := not showroom and run.spring_ready
	var d: float = run.road_z
	var angle := atan(Road.road_slope(d))
	var x: float = Road.road_x(d) + run.lane_x * Road.LANE_WIDTH
	var bounce := minf(1, run.speed / 70.0)
	_road_motion(run, d, bounce, showroom, reduced_motion)
	var damped := bonus == "shock_absorber" and not spring_ready and run.jump_scale != Run.SPRING_JUMP_SCALE
	height_scale = 0.66 if damped else 1.0
	on_road = run.jump_height == 0.0 and run.phase != "crashing"
	var flight := run.balloon_elapsed
	if flight >= 0.0:
		_balloon(run, flight, reduced_motion)
	elif run.jump_height > 0:
		up += run.jump_height
		var jump_pitch := atan(0.9 / 5.2) * (1.0 - run.jump_progress) + 0.21 * sin(TAU * run.jump_progress)
		pitch -= jump_pitch * minf(run.jump_scale, 1.0)
	elif bonus != "ghost":
		_approach_ramp(run, x, damped)
	if spring_ready and not reduced_motion and run.phase == "driving" and run.jump_height == 0.0 and flight < 0.0:
		var cycle := fposmod(run.time * 1.8, 1.0)
		var hop := sin(PI * cycle)
		up += 0.24 * hop * hop * bounce
		height_scale += 0.07 * sin(TAU * cycle) * bounce
		on_road = on_road and hop * bounce == 0.0
	coach.position = Vector3(x, up, 0)
	coach.scale = Vector3.ONE
	coach.rotation = Vector3(-pitch, -(angle + run.heading), roll)
	if run.phase == "crashing":
		_pose_crash(run, reduced_motion)
	else:
		if run.spin_axis != Vector3.ZERO:
			var center := Vector3.UP * float(model.height) * 0.5
			var pivot := coach.transform * center
			coach.basis *= _spin_rotation(run, reduced_motion)
			# Le nez et le porte-à-faux doivent passer au-dessus de la chaussée,
			# même quand le bus est à la verticale en fin de saut.
			pivot.y = maxf(pivot.y, vertical_extent())
			coach.position = pivot - coach.basis * center
		coach.scale.y = height_scale
	return on_road

func _road_motion(run: Run, d: float, bounce: float, showroom: bool, reduced_motion: bool) -> void:
	up = sin(d * 1.05) * bounce * 0.018
	if not run.flat:
		up += cos(d * 0.73) * bounce * 0.008
	inside_lift = 0.0
	pitch = 0.032 * sin(run.stop_progress * PI * 1.28) * (1 - float(run.stop_progress))
	roll = 0.0 if run.phase == "driving" else run.steer * 0.072
	if run.phase == "driving" and not showroom and not reduced_motion and not run.alien_transport_active():
		var travel := run.suspension.deflection
		pitch += travel.x
		up += travel.y
		roll = travel.z
		inside_lift = run.suspension.inside_lift()
		up += 0.5 * absf(inside_lift)
	if run.dodging:
		roll = 0.0 if reduced_motion else run.steer * 0.11
	if run.flat:
		roll += 0.044 + sin(d * 1.6) * 0.013
	if run.hit > 0.0:
		roll += sin(run.time * 26) * 0.035 * bounce
	if not showroom and not reduced_motion and run.phase == "driving" and not run.finished \
			and run.jump_height == 0.0 and not run.alien_transport_active():
		var contact := run.shoulder_contact
		var partner: Run = run.teammate()
		if partner != null and partner.phase == "driving" and partner.health > 0.0 \
				and not partner.finished and not partner.alien_transport_active():
			contact = maxf(contact, partner.shoulder_contact * 0.55)
		var vibration := bounce * minf(1.0, sqrt(contact * 2.0))
		var t := run.time + 0.037 * run.player_index
		up += (0.5 + 0.5 * sin(TAU * 11.0 * t)) * 0.085 * vibration
		roll += sin(TAU * 8.0 * t) * 0.018 * vibration


func _balloon(run: Run, flight: float, reduced_motion: bool) -> void:
	up += run.jump_height
	if not reduced_motion:
		var lift := smoothstep(0.0, Run.BALLOON_TRANSITION_SECONDS, flight)
		var fall := smoothstep(Run.BALLOON_BURST_AT, Run.BALLOON_TOUCHDOWN, flight)
		var sway := lift * (1.0 - fall)
		pitch -= 0.11 * sin(PI * lift) + 0.035 * sway * sin(flight * 3.5)
		roll += 0.055 * sway * sin(flight * 4.1)
		pitch += 0.14 * sin(PI * fall)
		var impact := smoothstep(0.0, 0.10, absf(flight - Run.BALLOON_TOUCHDOWN))
		height_scale *= 0.78 + 0.22 * impact


func _approach_ramp(run: Run, x: float, damped: bool) -> void:
	for obj: Dictionary in run.objects:
		if obj.type != "ramp" or obj.passed or absf(obj.z) > 5.15:
			continue
		var z: float = run.road_z + obj.z
		var tangent := atan(Road.road_slope(z))
		var dx: float = x - Road.road_x(z) - obj.lane * Road.LANE_WIDTH
		var along: float = dx * sin(tangent) - obj.z * cos(tangent)
		var half_width := Run.ramp_half_width(int(obj.get("lane_count", 1)))
		if along > 0 or absf(dx * cos(tangent) + obj.z * sin(tangent)) > half_width:
			continue
		var slope := (Run.SHOCK_JUMP_SCALE if damped else 1.0) * 0.9 / 5.2
		var front := maxf(0, along + 1.55 + 2.6) * slope
		var rear := maxf(0, along - 1.55 + 2.6) * slope
		up += (front + rear) * 0.5
		pitch -= atan((front - rear) / 3.1)
		on_road = on_road and front == 0.0
		break


static func _spin_rotation(run: Run, reduced_motion: bool) -> Basis:
	var angle := 0.10 * sin(run.spin_angle * 0.5) if reduced_motion else run.spin_angle
	return Basis(run.spin_axis, angle)

func vertical_extent() -> float:
	var size := Vector3(model.width, model.height, model.length)
	return 0.5 * coach.basis.transposed().y.abs().dot(size)

func _pose_crash(run: Run, reduced_motion: bool) -> void:
	var t := run.crash_progress
	var launch := clampf((t - 0.04) / (Run.CRASH_TOUCHDOWN - 0.04), 0, 1)
	var hop := clampf((t - Run.CRASH_TOUCHDOWN) / 0.19, 0, 1)
	var skip := clampf((t - Run.CRASH_TOUCHDOWN - 0.19) / 0.105, 0, 1)
	var flight := 4.0 * launch * (1.0 - launch)
	var hop_arc := 4.0 * hop * (1.0 - hop)
	var skip_arc := 4.0 * skip * (1.0 - skip)
	var slide := 1.0 - pow(1.0 - launch, 1.45)
	var side := run.crash_side
	var road_frame := Basis(Vector3.UP, -atan(Road.road_slope(run.road_z)))
	var entry := run.crash_entry_height * (1.0 - launch)
	if reduced_motion:
		coach.position += road_frame * Vector3(side * slide * 0.65, entry + 0.50 * flight, slide)
		coach.rotate_object_local(Vector3.BACK, side * 0.08 * flight)
		if run.spin_axis != Vector3.ZERO:
			coach.basis *= _spin_rotation(run, reduced_motion)
		return

	# Le car décrit un tonneau autour du milieu de la caisse, puis ricoche sur ses roues.
	var travel := 12.0 * slide + 1.8 * hop + 0.55 * skip
	var lift := entry + 7.25 * flight + 1.45 * hop_arc + 0.42 * skip_arc
	var drift := side * (3.8 * slide + 0.65 * hop + 0.20 * skip)
	var belly := Vector3.UP * float(model.height) * 0.48
	var pivot := coach.transform * belly + road_frame * Vector3(drift, lift, -travel)
	var yaw := side * (0.55 * slide + 0.16 * hop)
	var nose := 0.46 * sin(TAU * launch) + 0.16 * sin(TAU * hop)
	var bank := side * (TAU * smoothstep(0, 1, launch) - 0.22 * hop_arc + 0.08 * skip_arc)
	if run.spin_axis != Vector3.ZERO:
		coach.basis *= _spin_rotation(run, reduced_motion)
	coach.basis *= Basis.from_euler(Vector3(nose, yaw, bank))
	if run.spin_axis != Vector3.ZERO:
		pivot.y = maxf(pivot.y, vertical_extent())
	coach.position = pivot - coach.basis * belly
	var squash := sin(PI * clampf(t / 0.045, 0, 1)) * 0.14
	squash += sin(PI * clampf((t - Run.CRASH_TOUCHDOWN) / 0.055, 0, 1)) * 0.19
	coach.scale_object_local(Vector3(1.0 + squash * 0.38, 1.0 - squash, 1.0 + squash * 0.38))
