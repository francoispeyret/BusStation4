extends "res://arcade/run/controller.gd"
## Mouvement de la caisse autour des essieux. X = tangage (nez vers le bas),
## Y = débattement vertical en mètres, Z = roulis vers l’extérieur du virage.

const LIMIT := Vector3(0.055, 0.105, 0.235)
const DECAY := 6.5
const FREQUENCY := 14.0 # Pulsation amortie en rad/s, un retour en 0,22 s.
const LIFT_ANGLE := 0.155

var deflection := Vector3.ZERO
var _spring_velocity := Vector3.ZERO


func reset() -> void:
	deflection = Vector3.ZERO
	_spring_velocity = Vector3.ZERO


func advance(dt: float, previous_speed: float, previous_heading: float) -> void:
	var run := current_run()
	var target := Vector3.ZERO
	if run.jump_height == 0.0 and run.balloon_elapsed < 0.0:
		var acceleration := (run.speed - previous_speed) / (3.6 * dt)
		target.x = -0.045 * tanh(acceleration / 9.0)
		# Le cap monde inclut les courbes suivies en guidage. Le braquage
		# à l’arrêt ne produit aucune accélération latérale.
		var speed := (run.speed + previous_speed) / 7.2
		var lateral := speed * angle_difference(previous_heading, run.world_heading) / dt
		if not run.dodging:
			target.z = 0.195 * tanh(lateral / 12.0)
		if run.active_bonus == "shock_absorber":
			target *= 0.55

	# Solution du ressort amorti à charge constante pendant ce sous-pas.
	# La vitesse se conserve d’un appui au suivant, même au contre-braquage.
	var offset := deflection - target
	var decay := exp(-DECAY * dt)
	var cosine := cos(FREQUENCY * dt) * decay
	var sine := sin(FREQUENCY * dt) * decay / FREQUENCY
	var stiffness := FREQUENCY * FREQUENCY + DECAY * DECAY
	deflection = target + offset * cosine + (_spring_velocity + offset * DECAY) * sine
	_spring_velocity = _spring_velocity * cosine - (offset * stiffness + _spring_velocity * DECAY) * sine
	deflection = deflection.clamp(-LIMIT, LIMIT)


## Les deux essieux passent sur la bordure à des instants différents.
func cross_edge(side: float, front: float, rear: float) -> void:
	var run := current_run()
	var strength := clampf(run.speed / 70.0, 0.0, 1.25)
	if run.active_bonus == "shock_absorber":
		strength *= 0.35
	_spring_velocity += Vector3(0.66 * (rear - front), 0.95 * (front + rear),
		1.8 * side * (front + rear)) * strength


func land(fall_speed: float) -> void:
	var impact := clampf(fall_speed / 14.0, 0.0, 1.0)
	if current_run().active_bonus == "shock_absorber":
		impact *= 0.35
	_spring_velocity += Vector3(0.55, -2.35, 0.0) * impact


## En butée, la caisse pivote sur les pneus extérieurs. Le signe indique
## le côté soulevé, à droite pour un roulis positif.
func inside_lift() -> float:
	var run := current_run()
	if run.dodging or run.jump_height > 0.0 or run.phase != "driving":
		return 0.0
	return 2.0 * BUS_HALF_WIDTH * signf(deflection.z) * maxf(0.0, absf(deflection.z) - LIFT_ANGLE)


func valid() -> bool:
	return deflection.is_finite() and deflection == deflection.clamp(-LIMIT, LIMIT) \
		and _spring_velocity.is_finite() and _spring_velocity.length() < 32.0
