extends Camera3D
## Le cadrage suit le ou les bus. Seul le panoramique des géants dépend des
## images précédentes. Un redimensionnement recalcule le cadrage sans avancer le temps.

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Daylight := preload("res://view/daylight.gd")
const Whale := preload("res://view/giants/whale.gd")
const GaragePadlock := preload("res://view/garage_padlock.gd")
const Chase := preload("res://view/chase_framing.gd")
const BossOutro := preload("res://view/boss_outro_camera.gd")
# Fraction maximale du mouvement de caméra par seconde de conduite.
const GIANT_SHOT_RATE := 0.32

var _chase := Chase.new()
var giant_shot := 0.0
var _shot_sequence := -1
var _shot_time := 0.0
var _whale_phase := -1.0
var _moth_shot := false
var _hill_shot := false
var _butterfly_shot := false
var coach: Node3D
var daylight: Daylight
var _garage_padlock: GaragePadlock


func _init(bus: Node3D, sky: Daylight, padlock: GaragePadlock) -> void:
	coach = bus
	daylight = sky
	_garage_padlock = padlock
	near = 0.25
	far = 1200


func restore_pan(run: Run, pan: float) -> void:
	_shot_sequence = run.sequence
	_shot_time = run.time
	giant_shot = pan


func update_pan(run: Run, new_course: bool, showroom: bool, reduced_motion: bool) -> void:
	var target := 0.0
	# Un changement d’option pendant la pause ne doit pas relancer
	# le panoramique latéral à la reprise.
	if reduced_motion and (_whale_phase >= 0.0 or _moth_shot or _hill_shot or _butterfly_shot):
		giant_shot = 0.0
	_whale_phase = -1.0
	_moth_shot = false
	_hill_shot = false
	_butterfly_shot = false
	var marker := run.road_lap()
	var giant := run.giant_for_lap(marker)
	if not showroom and not reduced_motion and not giant.is_empty():
		var ahead := Run.Giants.center_metres(marker) - Road.metres_at_z(run.course_z())
		var approach := 1.0 - smoothstep(44.0, 204.0, ahead)
		_hill_shot = giant.id in ["rabbit", "hen", "salamander", "bat", "flamingo", "elephant", "octopus"]
		_butterfly_shot = giant.id == "butterfly"
		if giant.id == "whale":
			_whale_phase = clampf(Whale.phase(ahead), 0.0, 1.0)
		if _whale_phase >= 0.0 or _hill_shot:
			approach = 1.0 - smoothstep(85.0, 225.0, ahead)
		if giant.id == "moth":
			_moth_shot = true
			approach = 1.0 - smoothstep(45.0, 219.0, ahead)
		# La Baleine termine sa plongée après le passage du bus au centre.
		var departure := smoothstep(-110.0, -12.0 if _whale_phase >= 0.0 else 0.0, ahead)
		target = giant.side * approach * departure
	# Le jeu peut redessiner plusieurs fois le même instant. La vitesse du
	# turbo ou de la fusée ne raccourcit jamais la durée de la transition.
	if new_course or run.sequence != _shot_sequence or run.time < _shot_time:
		giant_shot = target
	else:
		giant_shot = move_toward(giant_shot, target, GIANT_SHOT_RATE * (run.time - _shot_time))
	_shot_sequence = run.sequence
	_shot_time = run.time


static func _anchor_z(run: Run, companion: Run, showroom: bool, surfing: bool) -> float:
	if not companion or showroom:
		return run.road_z
	if not surfing and run.health > 0.0 and companion.health > 0.0 \
			and not run.finished and not companion.finished \
			and not run.alien_transport_active() and not companion.alien_transport_active():
		var taxi_finale := run.phase == "boss_outro" and run.boss.id == "nyc_taxi" \
			and companion.phase in ["driving", "boss_outro"]
		if taxi_finale or (run.phase not in Run.CINEMATIC_PHASES and companion.phase not in Run.CINEMATIC_PHASES):
			# Le taxi garde le même repère des deux bus de part et d'autre du plan de fin.
			return minf(run.road_z, companion.road_z)
	return run.course_z()


func frame(run: Run, model: Dictionary, companion: Run, showroom: bool, reduced_motion: bool) -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var surfing := run.boss != null and run.boss.id == "surfer"
	var framing_z := _anchor_z(run, companion, showroom, surfing)
	var tangent := atan(Road.road_slope(framing_z))
	var center := Road.road_x(framing_z)
	var forward := Vector3(sin(tangent), 0, -cos(tangent))
	if showroom:
		_frame_showroom(model, tangent, forward, aspect)
		return
	if run.scenic:
		_frame_scenic(run, model, forward, center, aspect)
		return
	_chase.fit(run, companion, model, aspect, surfing)
	fov = rad_to_deg(2 * atan(_chase.field))
	var t: float = run.intro_progress
	var sweep := t * t * t * (t * (6 * t - 15) + 10)
	var angle := tangent + (PI - 0.39) * (1 - sweep)
	var minimum := 4.65 + maxf(0, model.height - 3.36) * 0.65
	var front := maxf(minimum, 1.38 + 2.9 / aspect)
	if _chase.wide:
		front = maxf(front, 12.0 * _chase.scale_factor)
	var radius := lerpf(front, _chase.back, sweep)
	var offset := lerpf(_chase.aim_lane * Road.LANE_WIDTH, _chase.dock_offset, sweep)
	var pivot := Vector3(center + offset, 0, run.road_z - framing_z)
	pivot += forward * float(model.headlamp[2]) * 0.51 * (1 - sweep)
	var pitch := lerpf(Chase.RIDGE - 0.06 + atan((front - minimum) / 32.0), _chase.chase_pitch, sweep)
	var aim := lerpf(1.52, _chase.height - tan(_chase.chase_pitch) * _chase.back, sweep * sweep)
	var facing := Vector3(sin(angle), 0, -cos(angle))
	position = pivot - facing * radius + Vector3.UP * (aim + tan(pitch) * radius)
	if daylight.sandstorm > 0.0 and not reduced_motion and not run.boss:
		# Entrer dans l’œil du cyclone en gardant le bus au même niveau dans le cadre.
		var drop := daylight.sandstorm * (1.0 - smoothstep(0.0, 6.0, _chase.air)) * (1.0 - absf(giant_shot))
		position.y -= 2.45 * drop
		pitch -= 0.105 * drop
	if giant_shot != 0.0:
		facing = _frame_giant(run, pivot, aspect, angle, pitch)
	else:
		look_at(position + facing - Vector3.UP * tan(pitch))
	if run.phase == "crashing" and not reduced_motion:
		_frame_crash(run, model, forward, _chase.scale_factor)
	elif run.phase == "boss_outro" and run.boss.outro_focus != Vector3.ZERO:
		BossOutro.apply(self, run, facing, reduced_motion)
	daylight.align_ground_horizon(self)


func frame_cockpit(run: Run) -> void:
	# Suivre la corde du virage plutôt que la tangente instantanée, sans
	# reporter les mouvements des suspensions dans le pare-brise.
	var center := Road.road_x(run.road_z)
	var ahead := Road.road_x(run.road_z + 20.0) - center
	# Le siège est à gauche. Le point de fuite reste légèrement à droite
	# du volant et l'horizon juste sous les 44 % de la hauteur.
	var angle := atan2(ahead, 20.0) - 0.125
	position = Vector3(center - 0.42, 2.58, 0.0)
	fov = 56.0
	rotation = Vector3(-0.13, -angle, 0.0)
	daylight.align_ground_horizon(self)


func _frame_showroom(model: Dictionary, tangent: float, forward: Vector3, aspect: float) -> void:
	var right := Vector3(cos(tangent), 0, sin(tangent))
	var pivot := coach.position + Vector3.UP * (float(model.height) * 0.4)
	position = pivot - forward * 8.6 + right * 5.75 + Vector3.UP * 3.8
	var sight := position.direction_to(pivot).rotated(Vector3.UP, 0.25)
	# Conserver au moins 90° de champ horizontal pour que le bus reste à côté du menu.
	fov = maxf(61.0, rad_to_deg(2 * atan2(1.0, aspect)))
	look_at(position + sight + Vector3.UP * 0.045)
	daylight.align_ground_horizon(self)
	if _garage_padlock.visible:
		_garage_padlock.frame(coach.global_position + Vector3.UP * (float(model.height) * 0.48), self)


func _frame_crash(run: Run, model: Dictionary, forward: Vector3, scale_factor: float) -> void:
	var blend := smoothstep(0, 0.28, run.crash_progress)
	var belly := coach.transform * (Vector3.UP * float(model.height) * 0.48)
	var right := forward.cross(Vector3.UP)
	var eye := belly - forward * (14.0 * scale_factor) - right * run.crash_side * 4.8
	eye.y = 8.8 * scale_factor + belly.y * 0.32
	position = position.lerp(eye, blend)
	var sight := Basis.looking_at(position.direction_to(belly))
	quaternion = quaternion.slerp(sight.get_rotation_quaternion(), blend)


func _frame_scenic(run: Run, model: Dictionary, forward: Vector3, center: float, aspect: float) -> void:
	var right := forward.cross(Vector3.UP)
	var portrait_scale := maxf(1.0, 1.04 / aspect)
	var bus_offset := lerpf(float(run.lanes.back()), run.lane_x, 0.4) * Road.LANE_WIDTH
	var back := (13.8 + maxf(0.0, float(model.length) - 6.0) * 0.35) * portrait_scale
	var height := 6.5 + float(model.height) * 0.25
	fov = 63.0
	position = Vector3(center + bus_offset, height, 0.0) - forward * back + right * 3.6
	look_at(position + forward - Vector3.UP * 0.14)
	daylight.align_ground_horizon(self)


func _frame_giant(run: Run, pivot: Vector3, aspect: float, angle: float, pitch: float) -> Vector3:
	var field := _chase.field
	# Stabiliser le panorama dans les virages. Le bus reste dans le tiers
	# opposé au géant et le cadrage conserve le débattement des deux bus.
	var amount := absf(giant_shot) * (1.0 - smoothstep(0.0, 7.0, _chase.high_jump))
	var side := signf(giant_shot)
	var panorama := pivot + Vector3(-side * 7.0, _chase.height + 5.2, _chase.back + 25.0)
	var pan := lerpf(0.39, 0.51, smoothstep(0.6, 1.5, aspect))
	var elevation := 0.13
	if _hill_shot:
		# Conserver la chaussée sous le talus et dégager le haut du ciel.
		pan = lerpf(0.55, 0.51 if _chase.wide else 0.45, smoothstep(1.35, 1.77, aspect))
		panorama.z += 4.5
		elevation = 0.065
		# La fusée peut arriver à hauteur du talus avant la fin du recul.
		field *= (1.0 + 0.75 * (1.0 - amount)) * maxf(1.0, 1.58 / maxf(aspect, 1.08))
	if _whale_phase >= 0.0:
		# Le bus avance sous le plan du saut. Prendre du recul à la descente
		# pour garder la queue et le point de plongée dans le cadre.
		var follow := smoothstep(0.32, 1.0, _whale_phase)
		var dive := smoothstep(0.44, 0.94, _whale_phase)
		var crest := pow(sin(PI * _whale_phase), 2.0)
		pan = lerpf(0.30, -0.39, follow)
		var back := _chase.back + 25.0 + 32.0 * dive
		if _chase.wide:
			# Compenser la moitié de l’avance commune des bus. Un recul complet
			# dévoilerait le bord du tronçon précédent sur les écrans larges.
			var advance := maxf(0.0, run.road_z - pivot.z - run.course_z())
			back += advance * dive * 0.5
		panorama = pivot + Vector3(6.0 + 6.0 * follow, _chase.height + 2.0, back)
		elevation = 0.16 * (1.0 - crest)
		field *= lerpf(0.82, 1.0, dive)
		# Si la fusée devance le recul, élargir le champ au sommet
		# plutôt que d’accélérer le déplacement de la caméra.
		field *= 1.0 + 1.5 * (1.0 - amount) * crest
		field *= maxf(1.0, (1.72 if _chase.wide else 1.45) / maxf(aspect, 1.08))
	if _butterfly_shot:
		# À l’entrée du cirque et au retour, le virage peut ramener la
		# falaise droite sur la trajectoire du panoramique.
		panorama.x = Road.road_x(run.road_z - panorama.z) + 5.5
		pan = atan2(panorama.x - pivot.x, panorama.z - pivot.z) + 0.36
		elevation = 0.18
	if _moth_shot:
		# En ville, suivre aussi le virage derrière les bus pour ne pas
		# reculer dans les immeubles du trottoir opposé.
		panorama.x = Road.road_x(run.road_z - panorama.z) - 5.5
		panorama.y = _chase.height + 2.3
		pan = atan2(pivot.x - panorama.x, panorama.z - pivot.z) + 0.29
		elevation = 0.02
		# Quand la fusée devance le recul, dégager les antennes du HUD.
		field *= 1.0 + 0.92 * (1.0 - amount)
	position = position.lerp(panorama, amount)
	fov = lerpf(fov, rad_to_deg(2 * atan(field * maxf(1.0, 1.08 / aspect))), amount)
	var bearing := lerpf(angle, side * pan, amount)
	var facing := Vector3(sin(bearing), 0.0, -cos(bearing))
	var lift := 1.0 - pow(1.0 - amount, 3.0) if (_whale_phase >= 0.0 or _hill_shot) else amount
	pitch = lerpf(pitch, elevation, lift)
	look_at(position + facing - Vector3.UP * tan(pitch))
	return facing
