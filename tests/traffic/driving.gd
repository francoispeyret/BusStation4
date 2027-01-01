extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const FRAME := 1.0 / 60.0


func check_driving() -> void:
	_test_placement()
	_test_manual_steering()
	_test_weight_transfer()
	_test_suspension()
	_test_guidance()
	_test_dodge()
	_test_cruise_speed()
	_test_shoulder_speed()
	_test_powered_speed()


func _test_placement() -> void:
	for input: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2(1.0, 1.0)]:
		var run := Run.new()
		run.start(27)
		var start_heading := run.world_heading
		run.step(0.2, input.x, false, input.y)
		var expected_depth := minf(input.limit_length().y * Run.PLACEMENT_SPEED * 0.2, Run.SOLO_DEPTH_OFFSET)
		var actual_depth := Run.Road.metres_at_z(run.road_z) - run.distance
		_check(is_equal_approx(actual_depth, expected_depth) and is_equal_approx(run.depth_offset, expected_depth),
			"Le placement en profondeur respecte la commande %s" % input)
		_check(is_equal_approx(Run.Road.metres_at_z(run.course_z()), run.distance),
			"La progression suit la distance de conduite après un déplacement dans la zone")
		if input.x != 0.0:
			_check((run.world_heading - start_heading) * input.x > 0.0 and run.lane_x * input.x > 0.0,
				"Le braquage %s change le cap et la trajectoire dans le sens demandé" % input)

	var stopped := Run.new()
	stopped.start(27)
	stopped.speed = 0.0
	stopped.target_speed = 0.0
	var stopped_heading := stopped.world_heading
	stopped.step(0.2, 1.0, false)
	_check(stopped.steer > 0.0 and stopped.lane_x == 0.0 and stopped.road_z == 0.0
		and stopped.world_heading == stopped_heading and stopped.suspension.deflection == Vector3.ZERO,
		"Le bus immobile braque ses roues sans pencher")
	var cone := {"id": -1, "type": "cone", "lane": 0.0, "z": 6.0, "passed": false}
	stopped.objects.append(cone)
	var car := stopped._traffic.add_vehicle("car", 1, 1.0, 12.0)
	car.speed = 0.0
	var placement_seconds := Run.SOLO_DEPTH_OFFSET / Run.PLACEMENT_SPEED
	stopped.step(placement_seconds, 0.0, false, 1.0)
	_check(stopped.road_z > 0.0 and stopped.speed == 0.0 and stopped.target_speed == 0.0
		and stopped.distance == 0.0 and stopped.score == 0,
		"Le placement du bus arrêté déplace sa position physique sans ajouter de mètres ni de points")
	_check(is_equal_approx(stopped.road_z + cone.z, 6.0) and is_equal_approx(stopped.road_z + car.z, 12.0)
		and not cone.passed, "Les objets et les véhicules gardent leur position absolue pendant le placement")
	var hazard := {"id": -2, "type": "barrier", "lane": 0.0,
		"z": Run.Road.z_at_distance(-2.85) - stopped.road_z, "passed": false}
	stopped.objects.append(hazard)
	stopped.step(FRAME, 0.0, false)
	_check(not hazard.passed, "La barrière est hors de portée à la butée avant")
	stopped.step(placement_seconds, 0.0, false, -1.0)
	_check(is_zero_approx(stopped.road_z) and stopped.depth_offset == 0.0 and stopped.target_speed == 0.0,
		"Le bus arrêté peut revenir à sa position de départ")
	_check(hazard.passed and stopped.health == 2.75, "Le recul solo détecte le contact à la position réelle du bus")


func _test_manual_steering() -> void:
	var run := Run.new()
	run.start(27)
	var initial_heading := run.world_heading
	var initial_x := Run.road_x(run.road_z)
	_step_on_clear_road(run, 120)
	var straight_x := initial_x + run.road_z * tan(initial_heading)
	var actual_x := Run.road_x(run.road_z) + run.lane_x * Run.LANE_WIDTH
	_check(is_equal_approx(run.world_heading, initial_heading) and is_equal_approx(actual_x, straight_x)
		and run.lane_x > 0.3, "Sans commande le bus garde sa trajectoire et quitte le centre dans le virage")

	run.start(27)
	for frame in 18:
		run.step(FRAME, 0.4, false)
	_step_on_clear_road(run, 60)
	var turned_heading := run.world_heading
	_step_on_clear_road(run, 12)
	_check(turned_heading > initial_heading + 0.02 and run.steer == 0.0
		and is_equal_approx(run.world_heading, turned_heading),
		"Relâcher la direction recentre les roues et conserve le cap acquis par le braquage")


func _test_weight_transfer() -> void:
	var run := Run.new()
	for direction: int in [-1, 1]:
		for hz: int in [40, 60, 120]:
			run.start(27)
			var heading := run.world_heading
			for tick in roundi(0.30 * hz):
				run.step(1.0 / hz, direction, false)
			var turn := (run.world_heading - heading) * direction
			var lean := run.suspension.deflection.z * direction
			_check(turn > 0.14 and turn < 0.17 and lean > 0.17 and lean < 0.21
				and run.suspension.inside_lift() * direction > 0.0,
				"À 70 km/h, l’appui soulève les roues intérieures à %d Hz." % hz)
			run.step(1.0 / hz, -direction, false)
			_check(run.suspension.deflection.z * direction > 0.0,
				"La caisse ne change pas de côté au premier pas du contre-braquage.")
			for tick in roundi(0.30 * hz) - 1:
				run.step(1.0 / hz, -direction, false)
			_check(run.suspension.deflection.z * direction < -0.15
				and (run.world_heading - heading) * direction < turn, "Le contre-braquage inverse l’appui et corrige le cap.")
	run.start(27)
	run.target_speed = 34.0
	run.speed = run.target_speed
	for tick in 18:
		run.step(FRAME, 1.0, false)
	_check(run.suspension.deflection.z < 0.10 and run.suspension.inside_lift() == 0.0,
		"À faible vitesse les roues restent au sol pour le même braquage.")
	run.transport.warp()
	_check(run.suspension.deflection == Vector3.ZERO and run.motion._yaw_rate == 0.0,
		"Une téléportation laisse le bus à plat, sans rotation résiduelle.")
	var damped := Run.new()
	run.start(27)
	damped.start(27)
	damped.bonuses.apply("shock_absorber")
	for tick in 24:
		run.step(FRAME, 1.0, false)
		damped.step(FRAME, 1.0, false)
	_check(run.suspension.deflection.z > damped.suspension.deflection.z
		and run.world_heading < damped.world_heading and run.lane_x < damped.lane_x
		and run.speed == damped.speed, "À vitesse et braquage identiques, le roulis élargit la trajectoire.")


func _test_suspension() -> void:
	var run := Run.new()
	run.start(27)
	run.step(0.2, 0.0, true)
	_check(run.suspension.deflection.x > 0.03, "Le nez plonge au freinage.")
	run.step(0.2, 0.0, false)
	_check(run.suspension.deflection.x < 0.0, "La reprise de vitesse relève le nez.")
	run.start(27)
	run.jumps.take_off()
	var compression := 0.0
	var rebound := 0.0
	for tick in 90:
		run.step(FRAME, 0.0, false)
		var height := run.suspension.deflection.y
		if run.jump_height > 0.0:
			_check(is_zero_approx(height), "Pas d’impulsion du sol en vol.")
		compression = minf(compression, height)
		if compression < -0.04:
			rebound = maxf(rebound, height)
	_check(compression < -0.04 and rebound > 0.01 and rebound < -compression
		and absf(run.suspension.deflection.y) < 0.005, "La réception comprime puis détend la suspension.")

	# Franchir une seule fois la bordure des deux essieux, puis rester au même endroit.
	run.start(27)
	run.speed = 90.0
	run.lane_x = 1.55
	var lift := 0.0
	for tick in 120:
		run.motion.update_wheel_contact(true)
		run.suspension.advance(FRAME, run.speed, run.world_heading)
		lift = maxf(lift, run.suspension.inside_lift())
	_check(lift > 0.0 and run.shoulder_contact == 0.5 and run.suspension.deflection.length() < 0.001,
		"Retomber sur le même accotement ne réamorce pas le rebond.")


func _test_guidance() -> void:
	var run := Run.new()
	run.guidance_enabled = true
	for direction in [-1, 1]:
		run.start(27)
		run.step(0.2, direction * 0.5, false)
		var lane := run.lane_x
		_check(is_equal_approx(lane * Run.LANE_WIDTH, direction * 0.1 * Run.PLACEMENT_SPEED)
			and run.heading * direction > 0.0, "Le guidage respecte l’intensité du braquage.")
		_step_on_clear_road(run, 120)
		_check(is_equal_approx(run.lane_x, lane) and is_equal_approx(run.world_heading, atan(Run.road_slope(run.road_z))),
			"Après relâchement, le bus suit la courbe au décalage choisi.")
		run.start(27)
		for frame in 60:
			run.step(FRAME, direction, false)
		_check(is_equal_approx(run.lane_x, direction) and run.shoulder_contact == 0.0,
			"Un appui prolongé s’arrête sur la voie extérieure.")
		run.request_dodge(-direction)
		_step_on_clear_road(run, 40)
		_check(not run.dodging and is_zero_approx(run.lane_x), "Le guidage reprend après une esquive.")
	run.start(27)
	run.spawns.add_object(0.0, 7.0, "barrier")
	for frame in 30:
		run.step(FRAME, 0.0, false)
	_check(run.health == Run.MAX_HEALTH - 0.25, "Le guidage laisse au pilote le soin d’éviter les obstacles.")
	run.contacts.encounter({"type": "oil"})
	run.step(0.2, 0.0, false)
	_check(run.slip > 0.0 and absf(run.heading) > 0.001, "La flaque fait déraper le bus guidé.")
	_step_on_clear_road(run, 210)
	_check(is_zero_approx(run.heading) and absf(run.lane_x) <= 1.001, "Le bus retrouve la route après la glissade.")


func _test_dodge() -> void:
	var run := Run.new(false, false)
	for direction in [-1, 1]:
		for steps in [2, 18, 36]:
			run.start(27)
			run.request_dodge(direction)
			for tick in steps:
				run.step(Run.DODGE_SECONDS / steps, 0.0, false)
				if tick + 1 == steps / 2:
					_check(is_equal_approx(run.lane_x, direction * 0.5) and direction * run.heading > 0.15,
						"Le bus se présente en travers à mi-esquive.")
					run.release_controls()
					run.request_dodge(-direction)
			_check(not run.dodging and is_equal_approx(run.lane_x, float(direction))
				and is_zero_approx(run.heading) and is_zero_approx(run.steer),
				"Le bus se redresse sur la voie voisine, même après une pause ou un double appui.")
			_check(is_equal_approx(run.distance, Run.INITIAL_TARGET_SPEED / 3.6 * Run.DODGE_SECONDS)
				and run.score == floori(run.distance), "L’esquive seule ne donne ni mètres ni points supplémentaires.")
			run.request_dodge(direction)
			_check(not run.dodging, "La voie extérieure ne mène pas sur l’accotement.")
	run.start(27, false, 0.6)
	run.request_dodge(1)
	run.step(0.15, 0.0, false)
	run.step(0.15, 0.0, false)
	_check(is_equal_approx(run.lane_x, 1.0), "Une esquive partielle s’arrête au centre de la voie extérieure.")
	run.start(27)
	run.spawns.add_object(0.5, 3.0, "barrier")
	run.request_dodge(1)
	run.step(0.2, 0.0, false)
	_check(run.health == Run.MAX_HEALTH - 0.25, "Le bus touche une barrière pendant le dérapage.")
	run.start(27)
	_check(not run.dodging, "Un nouveau départ efface l’esquive.")
	run.contacts.encounter({"type": "hypnosis"})
	run.request_dodge(1)
	run.step(0.15, 0.0, false)
	_check(run.lane_x < -0.49, "L’hypnose inverse aussi l’esquive.")
	run.contacts.encounter({"type": "oil"})
	run.request_dodge(-1)
	_check(not run.dodging, "L’huile interrompt le dérapage et empêche d’en relancer un pendant la glissade.")
	run.start(27)
	run.jumps.take_off()
	run.request_dodge(1)
	_check(not run.dodging, "Impossible d’esquiver en vol.")
	run.start(27)
	run.speed = 0.0
	run.request_dodge(1)
	_check(not run.dodging, "Impossible d’esquiver à l’arrêt.")


func _test_cruise_speed() -> void:
	var run := Run.new()
	run.start(27)
	_check(run.target_speed == 70.0 and run.speed == 70.0, "Une partie démarre à 70 km/h")
	var travel_seconds := Run.SOLO_DEPTH_OFFSET / Run.PLACEMENT_SPEED
	var time_at_limit := FRAME - travel_seconds
	_check(time_at_limit > 0.0, "En solo, une pression à fond atteint la butée en moins d’une image à 60 Hz")
	_step_on_centerline(run, 1, 1.0)
	_check(run.depth_offset == Run.SOLO_DEPTH_OFFSET
		and is_equal_approx(run.target_speed, 70.0 + Run.TARGET_SPEED_RATE * time_at_limit),
		"La consigne augmente dès la première image à la butée avant solo")
	_step_on_centerline(run, 120, 1.0)
	_check(run.target_speed == 90.0 and run.speed == 90.0, "La consigne et la vitesse plafonnent à 90 km/h")
	for hearts in [3.0, 2.75, 2.0, 1.0, 0.25]:
		run.distance = 3000.0
		run.health = hearts
		run.flat = true
		run.speed = 89.9
		_step_on_centerline(run, 1)
		_check(run.speed == 90.0, "Consigne tenue sur la chaussée avec %.2f cœurs et un pneu crevé" % hearts)
	_step_on_centerline(run, 1, -1.0)
	_check(run.depth_offset == 0.0 and is_equal_approx(run.target_speed, 90.0 - Run.TARGET_SPEED_RATE * time_at_limit),
		"La consigne diminue dès la première image à la butée arrière solo")
	_step_on_centerline(run, 29, -1.0)
	var target := run.target_speed
	_check(target < 71.0 and is_equal_approx(run.speed, target), "Un appui prolongé à la butée proche ralentit le bus")
	_step_on_centerline(run, 60, 0.0, true)
	_check(is_equal_approx(run.target_speed, target) and run.speed == 34.0,
		"Le frein agit sur la vitesse et conserve la consigne")
	_step_on_centerline(run, 240, -1.0)
	_check(run.target_speed == 0.0 and run.speed == 0.0, "La consigne minimale permet de s’immobiliser")
	_step_on_centerline(run, 1, 1.0)
	_check(run.target_speed > 0.0 and run.speed > 0.0 and run.depth_offset == Run.SOLO_DEPTH_OFFSET,
		"Une pression vers l’avant fait repartir le bus arrêté dès la première image")
	run.start(27, true)
	_check(run.target_speed == 70.0 and run.speed == 0.0 and run.depth_offset == 0.0,
		"Le départ cinématique réinitialise le placement et la consigne")
	_step_on_centerline(run, 193)
	_check(run.phase == "driving" and run.speed == 70.0, "Le départ cinématique amène le bus à 70 km/h")


func _test_shoulder_speed() -> void:
	var run := Run.new()
	run.start(27, false, 1.1)
	run.world_heading += 0.22
	_step_on_clear_road(run, 1)
	var before := run.speed
	_check(run.shoulder_contact > 0.0 and run.shoulder_contact < 0.25
		and run.rear_wheels.all(func(wheel: Dictionary) -> bool: return wheel.contact == 0.0),
		"Un seul pneu avant est en contact avec l’accotement.")
	_step_on_clear_road(run, 1)
	_check(run.speed < before and run.target_speed == 70.0, "Un seul pneu sur l’accotement déclenche le ralentissement.")

	run.start(27, false, 1.7)
	var on_road := Run.new()
	on_road.start(27)
	for coach: Run in [run, on_road]:
		coach.target_speed = 80.0
		coach.speed = 80.0
		coach.boost = 1.25
		_step_on_clear_road(coach, 60)
	_check(run.shoulder_contact > 0.0 and on_road.shoulder_contact == 0.0
		and run.speed > 110.0 and is_equal_approx(run.speed, on_road.speed)
		and is_equal_approx(run.distance, on_road.distance) and run.boost > 0.0,
		"Le turbo accélère à l’identique sur la chaussée et l’accotement")
	_step_on_clear_road(run, 120)
	_check(run.shoulder_contact > 0.0 and run.boost == 0.0
		and is_equal_approx(run.speed, 56.0) and run.target_speed == 80.0,
		"L’allure revient à 70 % de la consigne quand le turbo s’épuise sur l’accotement")

	run.start(27, false, 1.7)
	on_road.start(27)
	for coach: Run in [run, on_road]:
		coach.target_speed = 80.0
		coach.speed = 56.0
		coach.rocket_remaining = 50.0
		_step_on_clear_road(coach, 60)
	_check(run.shoulder_contact > 0.0 and on_road.shoulder_contact == 0.0
		and run.speed > 100.0 and is_equal_approx(run.speed, on_road.speed)
		and is_equal_approx(run.distance, on_road.distance)
		and is_equal_approx(run.rocket_remaining, on_road.rocket_remaining),
		"La fusée accélère et se consomme à l’identique sur la chaussée et l’accotement")
	_step_on_clear_road(run, 180)
	_check(run.shoulder_contact > 0.0 and run.rocket_remaining == 0.0
		and is_equal_approx(run.speed, 56.0) and run.target_speed == 80.0,
		"L’allure revient à 70 % de la consigne quand la fusée s’épuise sur l’accotement")

	run.start(27, false, 1.7)
	_step_on_clear_road(run, 60, 0.0, true)
	_check(run.shoulder_contact > 0.0 and run.speed <= 34.0 and run.target_speed == 70.0,
		"Le frein peut ralentir davantage sans modifier la consigne.")
	run.rocket_remaining = 100.0
	run.contacts.encounter({"type": "stop_sign"})
	_step_on_clear_road(run, 120)
	_check(run.shoulder_contact > 0.0 and is_zero_approx(run.speed)
		and run.rocket_remaining == 0.0 and run.target_speed == 70.0,
		"Le STOP annule la fusée et immobilise le bus sur l’accotement.")


func _test_powered_speed() -> void:
	var run := Run.new()
	for power: String in ["boost", "rocket_remaining"]:
		run.start(27)
		run.set(power, 1.25 if power == "boost" else 400.0)
		_step_on_centerline(run, 60, -1.0, true)
		_check(run.speed > 90.0 and is_equal_approx(run.target_speed, 30.0),
			"Le bonus %s accélère pendant que le joueur réduit sa consigne" % power)
		_step_on_centerline(run, 600)
		_check(run.get(power) == 0.0 and is_equal_approx(run.speed, 30.0),
			"Le bus retrouve sa consigne après le bonus %s" % power)


func _step_on_clear_road(run: Run, frames: int, depth_input := 0.0, brake := false) -> void:
	for frame in frames:
		run.traffic.clear()
		for object in run.objects:
			object.passed = true
		run.step(FRAME, 0.0, brake, depth_input)


func _step_on_centerline(run: Run, frames: int, depth_input := 0.0, brake := false) -> void:
	for frame in frames:
		run.lane_x = 0.0
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.motion.update_wheel_contact()
		_step_on_clear_road(run, 1, depth_input, brake)
