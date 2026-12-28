extends SceneTree
## Contrats entre contrôleurs de simulation, sans scène, entrées réelles ni horloge murale.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Controller := preload("res://arcade/run/controller.gd")

var _failures := 0


func _initialize() -> void:
	_check_replay()
	_check_controls()
	_check_markers()
	_check_shared_propulsion()
	_check_storage()
	if _failures == 0:
		print("Rejeu, transitions, péage, propulsion coop et sauvegardes vérifiés.")
	quit(1 if _failures else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _check_replay() -> void:
	# Depuis le rééquilibrage des ressorts, cette graine donne un turbo après la figure.
	# Le second passage redémarre la même instance avec une fusée encore active.
	var expected := [
		["oil", 0], ["spell_double_jump", 110], ["double_jump_again", 120],
		["dodge", 12], ["spin", 63], ["boost", 130], ["spell_rocket", 0], ["dodge", 13],
	]
	var run := Run.new()
	var events := []
	run.event_happened.connect(func(kind: String, points: int): events.append([kind, points]))
	for attempt in 2:
		events.clear()
		run.start_level_test(0, 1234567)
		run.guidance_enabled = true
		for tick in 274:
			if tick == 150:
				run.store_spell("double_jump")
				run.store_spell("rocket")
			if tick in [153, 177, 260]:
				_check(run.release_spell(), "Lancement du sort au pas %d" % tick)
			if tick % 102 == 24:
				run.request_dodge(1 if tick % 204 < 100 else -1)
			run.step(0.025, 0.3 * sin(0.054 * tick), tick % 108 < 5, 1.0 if tick % 50 < 20 else 0.0)
		_check(events == expected, "Ordre des contacts et récompenses au passage %d" % (attempt + 1))
		_check(run.score == 606 and run.combo_hundredths == 130 and absf(run.distance - 158.020104) < 0.001,
			"Distance, score et combo indépendants de la partie précédente")


func _check_controls() -> void:
	var run := Run.new()
	run.start(81, true)
	_check(not run.accepts_controls() and run.can_end_run(), "Commandes bloquées pendant le départ")
	run.step(Run.INTRO_SECONDS, 0.0, false)
	_check(run.accepts_controls(), "Prise en main à la fin de l’introduction")
	var before := Snapshot.encode(run)
	for dt: float in [NAN, INF, -0.5, 0.0]:
		run.step(dt, 1.0, true, 1.0, true)
	_check(Snapshot.encode(run) == before, "Un pas invalide ne doit consommer aucune commande")
	run.health = 1.0
	run.damage.hit_traffic("bus", 1.0)
	_check(run.health == 1.0 and run.cinematic_protection == 50.0, "Protection dès la prise du volant")
	run.bonuses.apply("super_shield")
	run.bonuses.apply("bumper")
	run.combo_hundredths = 200
	run.objects.clear()
	run.spawns._next_road_item_z = 1000.0
	run._traffic._next_spawn = 1000.0
	run.transport.warp()
	# Un demi-mètre par pas, jusqu'au dernier qui précède le seuil.
	run.target_speed = 90.0
	run.speed = run.target_speed
	for frame in 99:
		run.step(0.02, 0.0, false)
	_check(run.distance == 49.5 and run.cinematic_protection == 0.5,
		"La téléportation ne consomme aucun des 50 mètres de protection")
	var saved := Snapshot.encode(run)
	var restored := Snapshot.decode(saved)
	_check(restored != null and restored.cinematic_protection == run.cinematic_protection,
		"La reprise garde la distance de protection restante")
	var state: Dictionary = bytes_to_var(saved)
	state.cinematic_protection = 51.0
	_check(Snapshot.decode(var_to_bytes(state)) == null, "Distance de protection invalide")
	state.erase("cinematic_protection")
	var legacy := Snapshot.decode(var_to_bytes(state))
	_check(legacy != null and legacy.cinematic_protection == 0.0, "Une ancienne sauvegarde reprend sans protection")
	run.contacts.encounter({"type": "pothole"})
	run.damage.hit_boss_projectile()
	run.damage.hit_traffic("bus", 1.0)
	_check(not run.flat and run.super_shield_charges == 3 and run.bumper_health == 1.0
		and run.health == 1.0 and run.combo_hundredths == 200, "La protection préserve les bonus et le combo")
	run.step(0.02, 0.0, false)
	_check(run.cinematic_protection == 0.0, "La protection expire au franchissement des 50 m")
	run.bonuses.reset()
	run.damage.hit_traffic("bus", 1.0)
	_check(run.phase == "crashing" and run.accepts_controls() and not run.can_end_run(),
		"Les figures restent possibles pendant le vol final")
	run.step(Run.CRASH_SECONDS * Run.CRASH_TOUCHDOWN, 0.0, false)
	_check(not run.accepts_controls(), "Désactivation des figures au contact du sol")
	run.step(Run.CRASH_SECONDS, 0.0, false)
	_check(run.finished and not run.can_end_run(), "Le crash ne peut se terminer deux fois")


func _check_markers() -> void:
	var run := Run.new()
	run.start_level_test(Run.Toll.LAP_INTERVAL - 1, 23)
	var gate := run.toll
	run.road_z = gate.z + Run.Toll.APPROACH - 0.01
	_check(not run.toll_choice_available(), "Choix du péage indisponible avant l’approche")
	run.road_z = gate.z + Run.Toll.APPROACH
	_check(run.toll_choice_available(), "Choix du péage dès le premier mètre de l’approche")
	gate.sides[run.player_index] = -1
	_check(not run.toll_choice_available(), "Le choix déjà effectué est définitif")
	run.start_level_test(Run.TAXI_BOSS_LAP - 1, 24)
	var marker := Run.TAXI_BOSS_LAP + 2
	run.road_z = Run.Road.z_for_lap(marker)
	run.route.update_lap()
	_check(run.road_lap() == marker and run.lap_for_road_marker(marker) == Run.TAXI_BOSS_LAP,
		"Le combat traverse deux sections sans changer de tour logique")
	run.encounters.finish_outro()
	_check(run.cinematic_protection == 50.0, "Une victoire donne 50 m de protection sur la route")
	_check(run.lap_for_road_marker(marker + 1) == Run.TAXI_BOSS_LAP + 1,
		"La prochaine borne redevient un changement de tour après le combat")


func _check_shared_propulsion() -> void:
	var race := Coop.new()
	race.start(42)
	var pilot := race.camera_run()
	var partner := race.players[1]
	partner.store_spell("rocket")
	partner.release_spell()
	_check(pilot.shared_rocket_active(), "Le second bus peut propulser les deux joueurs")
	partner.health = 0.0
	_check(not pilot.shared_rocket_active(), "Une fusée ne peut propulser le groupe après élimination")
	partner.health = 1.0
	pilot.contacts.encounter({"type": "stop_sign"})
	_check(not pilot.shared_rocket_active() and partner.rocket_remaining == 0.0,
		"Le STOP imposé neutralise la propulsion commune")


func _check_storage() -> void:
	var run := Run.new()
	run.start(43)
	var state: Dictionary = bytes_to_var(Snapshot.encode(run))
	# Les champs des contrôleurs partagent le même espace de noms sur disque.
	var names := {}
	for field in Snapshot._fields(run):
		var value = run.get(field.name)
		if value is Controller:
			_check(not state.has(field.name), "Aucun objet contrôleur dans la sauvegarde")
			for member in Snapshot._fields(value):
				_check(not names.has(member.name) and state.has(member.name),
					"Clé de contrôleur absente ou en double · " + member.name)
				names[member.name] = true
		else:
			_check(not names.has(field.name), "Collision de clé avec Run · " + field.name)
			names[field.name] = true
	_check(names.size() == state.size() and state.has("_jump_rate") and state.has("_placement_rng")
		and state.has("_pending_bosses") and not state.has("_owner"), "Format historique à plat")
	var controller := run.spells
	run = null
	_check(controller.current_run() == null, "Un contrôleur ne prolonge pas la vie de la partie")
