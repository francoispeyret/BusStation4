extends SceneTree

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const SnowCourse := preload("res://arcade/bosses/snow_course.gd")
const Snowplow := preload("res://arcade/bosses/snowplow.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const BossView := preload("res://view/boss_view.gd")
const BOSS_LAP := Run.SNOWPLOW_BOSS_LAP
const FRAME := 1.0 / 60.0
const COOP_IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
const MONOLOGUE := "Tu es arrivé sur mon domaine et les pistes ne sont pas encore ouvertes !\nTon bus n'est pas le bienvenu ! Que le plus valeureux de nous deux s'envole pour le valhalla !"

var _run := Run.new()
var _events: Array[String] = []
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	_run.event_happened.connect(func(kind: String, _points: int): _events.append(kind))
	_test_entrance()
	_test_model_and_powder()
	_test_snow()
	_test_water()
	_test_combat(70.0)
	_test_combat(90.0)
	_test_coop_jets()
	_test_four_player_width()
	if not _failed:
		print("Chasse-neige vérifié du dialogue en montagne jusqu'à la victoire et à l'envol.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _test_coop_jets() -> void:
	var coop := CoopRun.new()
	coop.start(41)
	var driver := coop.camera_run()
	driver.encounters.begin(Snowplow)
	var boss := driver.boss as Snowplow
	for _frame in ceili((boss.entrance_seconds + FRAME) / FRAME):
		coop.step(FRAME, COOP_IDLE)
	coop.continue_boss_dialogue()
	if boss.course == null:
		_check(false, "Le Chasse-neige démarre ses jets en coop.")
		return
	var first_middle := boss.course.start_z + Snowplow.COOP_FIRST_JET_ATTACK_DISTANCE \
		+ 0.5 * SnowCourse.JET_ATTACK_LENGTH
	var first_puddle_z := driver.road_z + Snowplow.FIRST_PUDDLE_DISTANCE
	var road_edge := driver.road_half_width / Road.LANE_WIDTH
	for attack in 3:
		var middle := first_middle + attack * Snowplow.COOP_JET_ATTACK_SPACING
		for _frame in 10 * 60:
			if boss.course.end_z >= middle:
				break
			for player in coop.players:
				player.lane_x = -0.75 if player.player_index == 0 else 0.75
				player.world_heading = atan(Road.road_slope(player.road_z))
			coop.step(FRAME, COOP_IDLE)
		var side := -1 if attack % 2 == 0 else 1
		var left := boss.course.bounds(middle, -1).y
		var right := boss.course.bounds(middle, 1).x
		_check(boss.course.bank_side(side * 0.75, middle) == side
			and boss.course.bank_side(-side * 0.75, middle) == 0
			and is_equal_approx(right - left, 2.5)
			and left >= -road_edge and right <= road_edge,
			"Le jet %d menace le Joueur %d et laisse deux voies et demie praticables." % [attack + 1, attack % 2 + 1])
		if attack == 0:
			var puddle_lane := boss.course.bounds(first_puddle_z, 1).x - Snowplow.PUDDLE_BANK_INSET
			_check(driver.objects.any(func(object):
				return object.type == "oil" and is_equal_approx(driver.road_z + object.z, first_puddle_z) \
					and is_equal_approx(object.lane, puddle_lane)
			), "La flaque reste au bord du banc déposé par le jet.")


func _test_four_player_width() -> void:
	var layout := Run.new(true, true, true)
	layout.player_count = 4
	var boss := Snowplow.new()
	boss.begin_combat(layout)
	layout.road_z += Snowplow.COOP_FIRST_JET_ATTACK_DISTANCE
	boss.advance(layout, FRAME)
	var jet_middle := boss.course.end_z + 0.5 * SnowCourse.JET_ATTACK_LENGTH
	_check(boss.course.center_lane(jet_middle) > 0.0, "Le premier jet déporte le couloir dans la configuration à quatre bus.")
	var road_edge := layout.road_half_width / Road.LANE_WIDTH
	for offset in ceili(2.0 * SnowCourse.WEAVE_LENGTH):
		var absolute_z := boss.course.start_z + offset
		var left := boss.course.bounds(absolute_z, -1).y
		var right := boss.course.bounds(absolute_z, 1).x
		if not is_equal_approx(right - left, 4.5) or left < -road_edge or right > road_edge:
			_check(false, "À quatre joueurs, les virages et les jets gardent 4,5 voies libres sur la chaussée de cinq voies.")
			return


func _drive(seconds: float, lane := 0.0) -> void:
	for _frame in ceili(seconds / FRAME):
		_run.lane_x = lane
		_run.world_heading = atan(Road.road_slope(_run.road_z))
		_run.step(FRAME, 0.0, false)


func _begin_intro() -> Snowplow:
	_run.start(41)
	var route: Array[String] = []
	route.resize(BOSS_LAP - 1)
	route.fill("hills")
	route.append_array(["desert", "forest", "bridge"])
	_run.set_route(route)
	_events.clear()
	_run.road_z = Road.z_for_lap(BOSS_LAP) - 0.60
	_drive(FRAME)
	_check(_run.boss == null and _run.biome_for_lap(BOSS_LAP) == "snow",
		"Le panneau annonce la montagne avant que le bus franchisse la borne.")
	_drive(2.0 * FRAME)
	return _run.boss as Snowplow


func _begin_combat() -> Snowplow:
	var boss := _begin_intro()
	if boss != null:
		_drive(boss.entrance_seconds + FRAME)
		_run.continue_boss_dialogue()
	return boss


func _test_entrance() -> void:
	var boss := _begin_intro()
	_check(boss != null and _run.lap == 20 and _run.phase == "boss_intro" and _run.biome == "snow"
		and boss.health == 10 and _events.count("snowplow_intro") == 1,
		"Le chasse-neige arrive au tour 20 en montagne avec dix points de vie.")
	if boss == null:
		return
	_check(boss.dialogue == MONOLOGUE and is_equal_approx(boss.entrance_seconds, Taxi.ENTRANCE_SECONDS),
		"La pilote a son monologue et l'approche dure aussi longtemps que celle du taxi.")
	_drive(boss.entrance_seconds + FRAME)
	var paused_at := _run.time
	var paused_z := _run.road_z
	_drive(0.6)
	_check(_run.phase == "boss_dialogue" and _run.time == paused_at and _run.road_z == paused_z
		and not boss.jets_active and _run.objects.is_empty(),
		"Le dialogue suspend la conduite avant le démarrage des flots de neige.")
	_run.continue_boss_dialogue()
	_check(_run.phase == "driving" and boss.jets_active and boss.course != null
		and is_equal_approx(boss.course.start_z, paused_z + boss.z - Snowplow.DEPOSIT_OFFSET)
		and boss.course.start_z == boss.course.end_z
		and _run.biome_for_lap(BOSS_LAP + 3) == "snow" and _run.traffic.is_empty(),
		"La confirmation démarre les flots sans banc déjà tracé et prolonge la montagne.")


func _test_model_and_powder() -> void:
	var boss := _begin_combat()
	var view := BossView.new()
	var camera := Camera3D.new()
	root.add_child(view)
	root.add_child(camera)
	_drive(1.3)
	view.render_run(_run, camera, false)
	var actor := view._actor as BossView.SnowplowActor
	var truck := actor._truck
	_check(truck._wheels.size() == 6 and truck._domes.size() == 4 and truck._rotors.size() == 2,
		"Le camion du tour 20 utilise les roues, balises et turbines du modèle Blender.")
	for side: int in [-1, 1]:
		var nozzle := truck.global_transform.affine_inverse() * truck.outlet(side)
		_check(nozzle.origin.distance_to(Vector3(2.83 * side, 4.54, 2.88)) < 0.001
			and nozzle.basis.y.dot(Vector3(0.45 * side, 0.28, 0.85).normalized()) > 0.999,
			"Le jet part du bord de la turbine, vers l’extérieur et le haut.")
	var powder := actor._snow.visible_instance_count
	var wheel := truck._wheels.front() as Node3D
	var rotation_before := wheel.basis
	var fan_before := truck._rotors[0].basis
	view.render_run(_run, camera, false)
	_check(wheel.basis == rotation_before and truck._rotors[0].basis == fan_before,
		"Sans pas de simulation, roues et turbines gardent la même pose.")
	_drive(0.12)
	view.render_run(_run, camera, false)
	_check(wheel.basis != rotation_before and truck._rotors[0].basis != fan_before
		and powder > 2 * actor.JET_PUFFS, "Les roues roulent et les turbines projettent des volutes et des éclats.")
	view.reduced_motion = true
	view.render_run(_run, camera, false)
	_check(truck._rotors[0].basis.is_equal_approx(Basis.IDENTITY)
		and actor._snow.visible_instance_count > 0 and actor._snow.visible_instance_count < powder,
		"Les animations réduites conservent les deux jets et immobilisent les pales.")
	boss.stop_attacks()
	view.render_run(_run, camera, false)
	_check(actor._snow.visible_instance_count == 0, "Couper les canons enlève les jets et leur poudre en suspension.")
	view.free()
	camera.free()


func _test_snow() -> void:
	var boss := _begin_combat()
	if boss == null:
		return
	_run.objects.clear()
	_run.speed = 70.0
	_drive(0.55)
	var start := boss.course.start_z
	var end := boss.course.end_z
	_check(end > _run.road_z and end > start and end < _run.road_z + boss.z,
		"Les deux bancs s'allongent derrière le chasse-neige quand il avance.")
	for offset in range(0, floori(end - start)):
		var absolute_z := start + offset
		var left := boss.course.bounds(absolute_z, -1)
		var right := boss.course.bounds(absolute_z, 1)
		_check(is_equal_approx(right.x - left.y, 1.5) and left.y >= -1.5 and right.x <= 1.5,
			"Les rives laissent une voie et demie dégagée sur la chaussée en solo.")
	_check(_run.health == Run.MAX_HEALTH, "Rouler au milieu des rives ne touche pas la neige.")
	_drive(1.3)
	_drive(FRAME, -1.70)
	_check(_run.health == Run.MAX_HEALTH and boss.projectiles.is_empty(),
		"La protection initiale absorbe le contact sans créer de boule de neige.")
	_drive(Snowplow.BANK_HIT_COOLDOWN)
	_drive(FRAME, -1.70)
	_check(_run.health == Run.MAX_HEALTH - 0.25 and boss.health == 10 and _events.count("snowplow_bank_hit") == 1,
		"Un contact sans bouclier enlève un quart de cœur au bus.")
	_drive(0.45)
	_run.shield_active = true
	_drive(FRAME, 1.7)
	var cleared_z := _run.road_z
	_check(not _run.shield_active and _events.count("shield_used") == 1
		and _events.count("snowplow_snowball") == 1 and boss.projectiles.size() == 1
		and boss.projectiles.front().kind == "snowball" and boss.health == 10,
		"Le bouclier absorbe le contact et transforme la neige en un projectile.")
	_check(boss.course.is_cleared(cleared_z - 4.0, 1) and boss.course.is_cleared(cleared_z + 20.0, 1)
		and not boss.course.is_cleared(cleared_z - 4.1, 1) and not boss.course.is_cleared(cleared_z + 20.1, 1)
		and not boss.course.is_cleared(cleared_z, -1),
		"Le bouclier dégage le banc sur 20 m devant le bus et 4 m derrière.")
	_drive(0.5)
	_check(boss.health == 10, "La boule est d'abord visible en vol.")
	_drive(0.34)
	_check(boss.health == 9 and boss.invulnerability > Taxi.RECOVERY_SECONDS - 0.10
		and boss.invulnerability <= Taxi.RECOVERY_SECONDS and _events.count("boss_hit") == 1,
		"La boule retire un point de vie et rend le chasse-neige invulnérable pendant six secondes.")
	_run.shield_active = true
	_drive(FRAME, -1.7)
	_drive(0.85)
	_check(boss.health == 9 and _events.count("snowplow_snowball") == 2 and _events.count("boss_hit") == 1,
		"La période d'invulnérabilité empêche un deuxième impact de retirer des points de vie.")


func _test_water() -> void:
	var boss := _begin_combat()
	if boss == null:
		return
	var puddles := _run.objects.filter(func(object: Dictionary) -> bool: return object.type == "oil")
	_check(puddles.size() == 1, "Une première flaque d’eau apparaît après le premier bouclier.")
	if puddles.size() != 1:
		return
	var first: Dictionary = puddles.front()
	var first_z := _run.road_z + float(first.z)
	_check(is_equal_approx(first_z - _run.road_z, Snowplow.FIRST_PUDDLE_DISTANCE)
		and first.lane > boss.course.center_lane(first_z) and first.lane < boss.course.bounds(first_z, 1).x,
		"La première flaque longe le banc droit à mi-chemin entre deux boucliers.")
	for _frame in 12 * 60:
		if _run.slip > 0.0:
			break
		var lane := float(first.lane) if first.z < 5.0 else boss.course.center_lane(_run.road_z)
		_drive(FRAME, lane)
	_check(_events.count("oil") == 1 and _run.slip > 0.0 and _run.health == Run.MAX_HEALTH,
		"Toucher la flaque fait déraper le bus sans lui retirer de vie.")
	var second := _run.objects.filter(func(object: Dictionary) -> bool: return object.type == "oil")
	_check(second.size() == 1, "La flaque suivante entre dans le parcours en avançant.")
	if second.size() == 1:
		var second_z := _run.road_z + float(second.front().z)
		_check(is_equal_approx(second_z - first_z, Snowplow.SHIELD_SPACING)
			and second.front().lane < boss.course.center_lane(second_z)
			and second.front().lane > boss.course.bounds(second_z, -1).y,
			"Les flaques alternent entre les deux bancs de neige.")


func _test_combat(speed: float) -> void:
	const LOOKAHEAD := 8.0
	var boss := _begin_combat()
	if boss == null:
		return
	_run.target_speed = speed
	var saw_next_mountain_lap := false
	for _frame in 120 * 60:
		if not boss.active or _run.health <= 0.0:
			break
		var ahead := _run.road_z + LOOKAHEAD
		var lane := boss.course.center_lane(ahead)
		if _run.shield_active and boss.invulnerability == 0.0 and boss.projectiles.is_empty():
			var side := 1 if boss.health % 2 == 0 else -1
			var bank := boss.course.bounds(ahead, side)
			lane = bank.x + 0.16 if side > 0 else bank.y - 0.16
		elif not _run.shield_active:
			for object in _run.objects:
				if object.type == "shield" and not object.passed and object.z >= 0.0 and object.z < 16.0:
					lane = object.lane
					break
		for object in _run.objects:
			if object.type == "oil" and object.z > -5.0 and object.z < 23.0:
				var side := signf(object.lane - boss.course.center_lane(_run.road_z + object.z))
				lane = boss.course.center_lane(ahead) - 0.24 * side
				break
		var target_x := Road.road_x(ahead) + lane * Run.LANE_WIDTH
		var bus_x := Road.road_x(_run.road_z) + _run.lane_x * Run.LANE_WIDTH
		var target_heading := atan2(target_x - bus_x, LOOKAHEAD)
		var steer := clampf(5.0 * (target_heading - _run.world_heading), -1.0, 1.0)
		_run.step(FRAME, steer, false)
		if _run.road_lap() > BOSS_LAP and _run.lap == BOSS_LAP and _run.biome == "snow":
			saw_next_mountain_lap = true
	_check(_events.count("oil") == 0, "Les flaques peuvent être évitées à %.0f km/h." % speed)
	_check(_run.health == Run.MAX_HEALTH and _events.count("shield") == 10 and _events.count("shield_used") == 10
		and _events.count("snowplow_snowball") == 10 and _events.count("boss_hit") == 10 and boss.health == 0,
		"Le parcours fournit les dix boucliers nécessaires pour gagner sans perdre de vie à %.0f km/h." % speed)
	_check(saw_next_mountain_lap and _run.biome_for_lap(_run.road_lap() + 1) == "snow",
		"La montagne continue après la borne suivante et jusqu'à la fin de l'envol.")
	_check(_run.phase == "boss_outro" and not boss.jets_active and boss.projectiles.is_empty()
		and _events.count("boss_defeated") == 1, "Le dixième impact déclenche la victoire et arrête les flots.")
	if _run.phase == "boss_outro":
		_test_outro(boss)


func _test_outro(boss: Snowplow) -> void:
	var view := BossView.new()
	var camera := Camera3D.new()
	root.add_child(view)
	root.add_child(camera)
	view.render_run(_run, camera, false)
	var actor = view._actor
	_check(actor != null, "Le Chasse-neige reste visible au début de la victoire.")
	if actor == null:
		view.free()
		camera.free()
		return
	var bridge: MeshInstance3D = actor._bridge
	var truck: Node3D = actor._truck
	var banks = actor._banks
	var chunk_index := floori(_run.road_z / banks.CHUNK)
	var chunk: MeshInstance3D = banks._chunks.get(chunk_index)
	_check(banks.is_visible_in_tree() and is_zero_approx(banks.position.y) and chunk != null and chunk.mesh != null,
		"Les bancs restent à la surface au début de la victoire.")
	var initial_mesh: Mesh = chunk.mesh if chunk != null else null
	_drive(0.44)
	view.render_run(_run, camera, false)
	var bridge_mesh := bridge.mesh
	var bridge_ground := Vector2(bridge.position.x, _run.road_z - bridge.position.z)
	_check(bridge.is_visible_in_tree() and bridge_mesh != null,
		"Le pont arc-en-ciel apparaît devant le Chasse-neige avant le décollage.")
	_check(_events.count("snowplow_ascension") == 0 and boss.ascent_progress == 0.0,
		"Le Chasse-neige attend l'ouverture du pont avant de s'élancer.")
	_drive(0.25)
	view.render_run(_run, camera, false)
	var takeoff := bridge.to_local(truck.global_position)
	_check(_events.count("snowplow_ascension") == 1 and boss.ascent_progress > 0.0,
		"Le son d'envol est déclenché au décollage.")
	_drive(1.55)
	view.render_run(_run, camera, false)
	var climb := bridge.to_local(truck.global_position)
	var expected_pose: Transform3D = actor.bridge_pose(bridge.transform, boss.ascent_progress)
	_check(bridge.is_visible_in_tree() and bridge.mesh == bridge_mesh
		and Vector2(bridge.position.x, _run.road_z - bridge.position.z).is_equal_approx(bridge_ground),
		"Le pont garde son ancrage et son maillage pendant la montée.")
	_check(truck.visible and truck.transform.is_equal_approx(expected_pose) and climb.y > takeoff.y and climb.z < takeoff.z,
		"Le Chasse-neige avance et s'incline en suivant la pente du pont.")
	view.reduced_motion = true
	view.render_run(_run, camera, false)
	_check(bridge.is_visible_in_tree() and truck.visible and truck.transform.is_equal_approx(expected_pose),
		"L'option Animations réduites conserve le pont et la trajectoire du Chasse-neige.")
	_check(banks.is_visible_in_tree() and banks.position.y < 0.0 and initial_mesh != null
		and banks.position.y + initial_mesh.get_aabb().end.y > 0.0 and chunk.mesh == initial_mesh,
		"Les bancs s'enfoncent progressivement pendant l'envol sans remplacer leur maillage.")
	_drive(boss.outro_seconds - _run._phase_time - 4.0 * FRAME)
	view.render_run(_run, camera, false)
	_check(not bridge.is_visible_in_tree() and not truck.is_visible_in_tree(),
		"Le pont et le Chasse-neige s'effacent avant le retour à la conduite.")
	_check(_run.phase == "boss_outro" and not banks.is_visible_in_tree(),
		"Les bancs disparaissent avant que la route reprenne.")
	_drive(0.15)
	view.render_run(_run, camera, false)
	_check(view._actor == null, "La route libère la vue du Chasse-neige à la fin de l'envol.")
	view.free()
	camera.free()
	_check(_events.count("snowplow_ascension") == 1 and _events.count("boss_outro_finished") == 1
		and boss.ascent_progress == 1.0 and _run.phase == "driving" and _run.boss == null and not _run.finished
		and _run.lap == BOSS_LAP and _run.biome_for_lap(_run.road_lap() + 1) == "forest",
		"La route et le parcours reprennent après l'envol.")
