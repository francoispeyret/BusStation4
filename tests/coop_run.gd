extends SceneTree

const CoopRun := preload("res://arcade/coop_run.gd")
const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failures := 0


func _initialize() -> void:
	_check_shared_road()
	_check_depth_placement()
	_check_shared_controls()
	_check_shared_boss()
	_check_reproducibility()
	if _failures == 0:
		print("Coop arcade : chaussée, placement en profondeur, allure, contacts et boss partagés.")
	quit(_failures)


func _check_shared_road() -> void:
	var coop := CoopRun.new()
	coop.start(47)
	var first := coop.players[0]
	var second := coop.players[1]
	_check(first.lanes == [-2, -1, 0, 1, 2] and Run.new().lanes == [-1, 0, 1],
		"Le nombre de voies dépend du mode de jeu.")
	_check(first.lane_x == -1.0 and second.lane_x == 1.0, "Les deux bus démarrent côte à côte.")
	first.objects.clear()
	first._traffic.vehicles.clear()
	first._next_wave = 410.0
	first._traffic._next_spawn = 410.0
	_place(first, 1.0, 2.0)
	_place(second, 1.0, 2.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.health == 3.0 and second.health == 3.0 and is_equal_approx(first.road_z, second.road_z),
		"Les bus joueurs peuvent se superposer sans collision.")
	_check(second.shoulder_contact == 0.0, "La cinquième voie fait partie de la chaussée.")
	_place(first, 10.0, 2.0)
	_place(second, 10.0, -2.0)
	first._add_object(-2.0, 1.0, "ticket")
	_check(is_equal_approx(second.objects[0].z, 1.0), "Le même objet a une position commune aux joueurs.")
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.score < 100 and second.score >= 120 and first.objects.is_empty(),
		"Le passager ramasse le bonus une seule fois dans le monde partagé.")
	first._add_object(-2.0, 3.0, "pothole")
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.health == 2.75 and first.health == 3.0, "Les dégâts du nid-de-poule touchent le bon joueur.")
	_place(first, second.road_z, -2.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.health == 2.75, "Un obstacle persistant peut atteindre les deux joueurs.")
	_place(first, 10.0, -2.0)
	_place(second, 10.0, 2.0, Run.MAX_DEPTH_OFFSET)
	first._traffic.add_vehicle("car", -1, 2.0, second.road_z - first.road_z + 3.0)
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.health == 2.25 and first.health == 2.75 and first.traffic[0].has("impact"),
		"Le trafic partagé percute le second bus placé en profondeur.")
	first._add_object(0.0, 100.0, "cone")
	var last_object: Dictionary = first.objects.back()
	var absolute_z: float = first.road_z + last_object.z
	first.health = 0.0
	first.end_run()
	coop.step(1.0 / 60.0, NEUTRAL)
	_check(second.world_driver() == second and not second.finished and not coop.is_finished(),
		"Le survivant poursuit une partie après l’arrêt du premier bus.")
	_check(is_equal_approx(second.road_z + last_object.z, absolute_z),
		"Le changement de pilote du monde conserve la position absolue des obstacles.")


func _check_depth_placement() -> void:
	var coop := CoopRun.new()
	coop.start(121)
	var first := coop.players[0]
	var second := coop.players[1]
	first.objects.clear()
	first._next_wave = 550.0
	first._traffic._next_spawn = 550.0
	_place(first, 10.0, 0.0, 2.0)
	_place(second, 10.0, 0.0, 4.0)
	const STEP := 1.0 / 60.0
	for frame in 16:
		coop.step(STEP, [Vector4(0.0, 0.0, 1.0, 0.0), Vector4(0.0, 0.0, -1.0, 0.0)])
	_check(first.depth_offset > second.depth_offset and first.road_z > second.road_z
		and first.health == 3.0 and second.health == 3.0, "Les bus se traversent en profondeur sur la même voie.")
	_check(first.target_speed == Run.INITIAL_TARGET_SPEED and first.speed == second.speed
		and is_equal_approx(first.course_z(), second.course_z()),
		"Le placement en profondeur reste indépendant de l’allure et de l’avancement communs.")

	_place(first, 10.0, -1.0, Run.MAX_DEPTH_OFFSET)
	_place(second, 10.0, 1.0)
	coop.step(STEP, [Vector4(0.0, 0.0, 1.0, 0.0), Vector4(0.0, 0.0, -1.0, 0.0)])
	_check(first.target_speed == Run.INITIAL_TARGET_SPEED and first.target_speed == second.target_speed,
		"Les commandes opposées aux deux butées s’annulent.")


func _check_shared_controls() -> void:
	var coop := CoopRun.new()
	coop.start(118)
	var first := coop.players[0]
	var second := coop.players[1]
	const STEP := 1.0 / 60.0
	_place(first, 0.0, -1.0, Run.MAX_DEPTH_OFFSET)
	_place(second, 0.0, 1.0, Run.MAX_DEPTH_OFFSET)
	coop.step(STEP, [Vector4(-1.0, 0.0, 1.0, 0.0), Vector4(1.0, 0.0, 1.0, 0.0)])
	_check(is_equal_approx(first.target_speed, Run.INITIAL_TARGET_SPEED + STEP * Run.TARGET_SPEED_RATE)
		and first.target_speed == second.target_speed and first.steer < 0 and second.steer > 0,
		"Accélération commune non cumulative et braquages indépendants.")
	var speed_now := first.speed
	coop.step(STEP, [Vector4.ZERO, Vector4(0.0, 1.0, 0.0, 0.0)])
	_check(first.speed < speed_now and first.speed == second.speed and is_equal_approx(first.course_z(), second.course_z()),
		"Le frein du joueur 2 ralentit les deux bus.")
	second.rocket_remaining = 100.0
	speed_now = first.speed
	coop.step(STEP, NEUTRAL)
	_check(first.speed > speed_now and first.speed == second.speed and is_equal_approx(first.course_z(), second.course_z())
		and first.rocket_remaining == 0.0 and second.rocket_remaining < 100.0,
		"La fusée du joueur 2 propulse les deux bus et ne protège que le joueur qui l'a ramassée.")
	second.rocket_remaining = 0.0
	var approach := Road.stop_z(1) - 70.0
	_place(first, approach, -1.0)
	_place(second, approach, 1.0, 6.0)
	first.health = 2.0
	second.health = 1.0
	coop.step(STEP, [Vector4.ZERO, Vector4(0.0, 0.0, 0.0, 1.0)])
	_check(first.phase == "pulling_in" and second.phase == "pulling_in",
		"Le joueur 2 peut desservir un arrêt avec les deux bus.")
	for _frame in 600:
		coop.step(STEP, NEUTRAL)
	_check(first.health == 3.0 and second.health == 3.0 and first.served_stop_lap == 1
		and second.served_stop_lap == 1 and is_equal_approx(first.course_z(), second.course_z()),
		"Les deux joueurs embarquent et reprennent la conduite au même rythme.")


func _check_shared_boss() -> void:
	var coop := CoopRun.new()
	coop.start(531)
	var first := coop.players[0]
	var second := coop.players[1]
	_place(first, Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.5, -1.0)
	_place(second, first.road_z, 1.0)
	for _frame in 5:
		coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.boss != null and first.boss == second.boss and second.phase == "boss_intro",
		"Les deux joueurs entrent dans le même combat.")
	if first.boss == null:
		return
	for _frame in 750:
		coop.step(1.0 / 60.0, NEUTRAL)
	_check(first.phase == "boss_dialogue" and second.phase == "boss_dialogue",
		"Le dialogue du boss attend les deux joueurs.")
	coop.continue_boss_dialogue()
	var boss := first.boss
	first.objects.clear()
	_place(second, first.road_z, 0.0)
	_place(first, first.road_z, -1.0)
	first._add_object(0.0, 1.0, "boss_bicycle")
	for _frame in 60:
		coop.step(1.0 / 60.0, NEUTRAL)
	_check(boss.health < boss.max_health, "Le deuxième joueur peut toucher le boss avec un objet du solo.")


func _check_reproducibility() -> void:
	var local := CoopRun.new()
	var peer := CoopRun.new()
	for game in [local, peer]:
		game.start(449, true)
	for frame in 600:
		var commands: Array[Vector4] = [
			Vector4(-1.0, 0.0, 0.0, 0.0) if frame % 80 < 22 else Vector4.ZERO,
			Vector4(1.0 if frame % 60 < 19 else -0.5, 0.0, -1.0 if frame % 80 < 25 else 1.0, 0.0)]
		local.step(1.0 / 60.0, commands)
		peer.step(1.0 / 60.0, commands)
	for i in 2:
		var player := local.players[i]
		var replica := peer.players[i]
		_check(player.road_z == replica.road_z and player.lane_x == replica.lane_x
			and player.depth_offset == replica.depth_offset and player.speed == replica.speed and player.score == replica.score,
			"Une partie coop est reproductible à graine et commandes égales.")


func _place(player: Run, course_z: float, lane: float, depth := 0.0) -> void:
	player.depth_offset = depth
	player.road_z = course_z if depth == 0.0 else Road.z_at_distance(Road.metres_at_z(course_z) + depth)
	player.lane_x = lane
	player.world_heading = atan(Road.road_slope(player.road_z))
	player.heading = 0.0
	player._update_wheel_contact()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
