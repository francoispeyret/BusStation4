extends SceneTree

const Run := preload("res://arcade/run.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const BOSS_LAP := Run.TAXI_BOSS_LAP
const FRAME := 1.0 / 60.0

var _run := Run.new()
var _events: Array[String] = []
var _failed := false


func _initialize() -> void:
	_run.event_happened.connect(func(kind: String, _points: int): _events.append(kind))
	_test_scheduled_arrival()
	_test_road_and_victory()
	_test_hotdogs()
	if not _failed:
		print("Boss vérifié : arrivée au tour %d, invulnérabilité, dix impacts, crash et fin de course." % BOSS_LAP)
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _begin() -> void:
	_run.start(41)
	var route: Array[String] = []
	route.resize(BOSS_LAP - 1)
	route.fill("hills")
	route.append_array(["city", "forest", "city"])
	_run.set_route(route)
	_events.clear()
	_run.road_z = Run.Road.z_for_lap(BOSS_LAP) - 0.10
	_run._traffic.add_vehicle("car", -1, 0.0, 40.0)
	_drive_for(FRAME, 0.0)


func _drive_for(seconds: float, lane: float) -> void:
	for i in ceili(seconds / FRAME):
		_run.lane_x = lane
		_run.world_heading = atan(Run.road_slope(_run.road_z))
		_run.step(FRAME, 0.0, false)


func _place_marker() -> void:
	_run._add_object(0.0, 0.8, "boss_bicycle")


func _test_scheduled_arrival() -> void:
	for seed_value in [19, 27, 41]:
		_run.start(seed_value)
		_check(_run.lap == 1 and _run.biome == "hills" and _run.boss == null,
			"Le premier tour de la partie se déroule dans les Collines sans boss.")
		_check(_run.biome_for_lap(BOSS_LAP) == "city", "La Grande ville est annoncée quels que soient les tirages.")
	_events.clear()
	var marker := Run.Road.z_for_lap(BOSS_LAP)
	var arrived_early := false
	for i in 7200 * (BOSS_LAP - 1):
		_run.traffic.clear()
		for object in _run.objects:
			object.passed = true
		_run.step(FRAME, 0.0, false)
		if _run.road_z >= marker:
			break
		arrived_early = arrived_early or _run.boss != null
	_check(not arrived_early, "Le taxi attend le franchissement de la borne du tour %d." % BOSS_LAP)
	_check(_run.lap == BOSS_LAP and _run.biome == "city" and _run.boss != null and _events.count("boss_started") == 1,
		"La course ordinaire déclenche le taxi au début du tour %d." % BOSS_LAP)


func _test_road_and_victory() -> void:
	_begin()
	_check(_run.boss != null and _run.boss.health == 10 and _events.count("boss_started") == 1,
		"L'entrée en Grande ville déclenche le combat avec dix points de vie.")
	if _run.boss == null:
		return
	_check(_run.boss.entrance_progress == 0.0 and _run.objects.is_empty(),
		"L'arrivée commence sur une chaussée libre.")
	_drive_for(Taxi.LAUGH_AT + FRAME, 0.0)
	_check(_events.count("boss_laugh") == 1 and _run.boss.entrance_progress < 1.0
		and _run.boss.projectiles.is_empty(), "Le rire accompagne le drift avant les premiers tirs.")
	_drive_for(Taxi.ENTRANCE_SECONDS - Taxi.LAUGH_AT, 0.0)
	_check(_run.traffic.is_empty() and _run.objects.any(func(object): return object.type == "boss_bicycle"),
		"Les premières marques apparaissent après avoir dégagé le trafic.")
	_check(_run.biome_for_lap(BOSS_LAP + 18) == "city", "Le rendu anticipe une ville continue.")
	_run.road_z = Run.Road.stop_z(BOSS_LAP) - 50.0
	_check(not _run.can_request_stop(), "La course ne quitte pas le combat pour un arrêt.")
	_run.road_z = Run.Road.z_for_lap(BOSS_LAP + 1) - 0.10
	_drive_for(FRAME, 0.0)
	_check(_run.lap == BOSS_LAP + 1 and _run.biome == "city" and _run.biome_for_lap(BOSS_LAP + 1) == "city",
		"Le tour suivant prolonge la ville.")
	_check(_run.objects.all(func(object): return object.type in ["boss_bicycle", "pothole", "ramp"]),
		"Seuls les vélos blancs, nids-de-poule et tremplins restent sur la route.")
	_run.boss._next_mark = INF
	_run.boss._next_attack = INF

	_run.objects.clear()
	_place_marker()
	_drive_for(0.15, 1.0)
	_check(not _events.has("boss_bicycle"), "La marque ne se déclenche pas quand le bus passe à côté.")
	_run.objects.clear()
	_place_marker()
	_drive_for(FRAME, 0.0)
	_check(_events.count("boss_bicycle") == 1 and _run.boss.projectiles.size() == 1
		and _run.boss.projectiles[0].kind == "bicycle" and _run.boss.health == 10,
		"Un passage sur la marque lance un seul vélo avant l'impact.")
	_drive_for(0.72, 0.0)
	_check(_run.boss.health == 9 and _run.boss.invulnerability > 9.9
		and _run.boss.invulnerability <= 10.0, "Le premier impact protège le taxi dix secondes.")
	_drive_for(8.5, 0.0)
	_place_marker()
	_drive_for(0.74, 0.0)
	_check(_run.boss.health == 9 and _events.count("boss_hit") == 1,
		"Un deuxième vélo lancé pendant la protection ne fait aucun dégât.")

	for strike in range(2, 11):
		_drive_for(_run.boss.invulnerability + FRAME, 1.0)
		_run.objects.clear()
		_place_marker()
		_drive_for(0.74, 0.0)
		_check(_run.boss.health == 10 - strike, "L'impact %d retire un point de vie." % strike)
	_check(_events.count("boss_defeated") == 1 and not _run.boss.active and _run.boss.projectiles.is_empty(),
		"Le dixième impact termine le combat et retire les projectiles.")
	_check(_run.phase == "boss_outro" and not _run.finished and _run.objects.is_empty()
		and _run.biome_for_lap(_run.lap + 1) == "city", "La caméra reste dans la ville pour filmer le crash.")
	var score := _run.score
	var outro_road_z := _run.road_z
	_run.end_run()
	_drive_for(1.05, 0.0)
	_check(not _run.finished and _run.boss.crash_progress == 0.0
		and _events.count("boss_scream") == 1 and not _events.has("boss_crash"),
		"Le taxi hurle pendant sa sortie de route, avant l'impact.")
	_drive_for(1.65, 0.0)
	_check(not _run.finished and _run.boss.crash_progress > 0.0 and _events.count("boss_crash") == 1
		and _events.count("boss_explosion") >= 2, "Le choc déclenche l'effondrement et les explosions successives.")
	_drive_for(2.3, 0.0)
	_check(_run.finished and _run.boss.exit_progress == 1.0 and _run.boss.crash_progress == 1.0
		and _events.count("boss_explosion") == 3 and _run.score == score and _run.road_z - outro_road_z <= 23.0,
		"La course se termine après la destruction avec le score et la caméra préservés.")
	_begin()
	_check(_run.boss != null and _run.boss.health == 10, "Une nouvelle partie réinitialise le combat.")


func _test_hotdogs() -> void:
	_begin()
	if _run.boss == null:
		return
	_drive_for(Taxi.ENTRANCE_SECONDS + FRAME, 0.0)
	_run.objects.clear()
	_run.boss._next_mark = INF
	_drive_for(2.3, 0.0)
	_check(is_zero_approx(_run.boss.lane), "Le taxi géant reste centré sur les trois voies.")
	_check(_run.boss.attack_warning > 0.0 and absf(_run.boss.target_lane) < 0.01,
		"L'annonce choisit la position actuelle du bus.")
	_drive_for(0.85, 1.0)
	_check(_run.boss.projectiles.any(func(shot): return shot.kind == "hotdog" and absf(shot.target_lane) < 0.01),
		"Le hot-dog conserve sa cible lorsque le bus change de voie.")
	_drive_for(1.3, 1.0)
	_check(_run.health == 3.0 and not _events.has("boss_player_hit"), "Un changement de voie permet d'esquiver.")
	_run.combo_tenths = Run.BASE_COMBO_TENTHS + 5
	_drive_for(5.2, 1.0)
	_check(_run.health == 2.75 and _events.count("boss_player_hit") == 1
		and _run.combo_tenths == Run.BASE_COMBO_TENTHS,
		"Un hot-dog retire un quart de cœur et réinitialise le combo.")
	_run.health = 0.25
	_drive_for(5.2, 1.0)
	_check(_run.phase == "stopping" and _run.boss.attack_warning == 0.0 and _run.boss.projectiles.is_empty(),
		"Le dernier quart de cœur déclenche l'arrêt du bus et termine les attaques.")
