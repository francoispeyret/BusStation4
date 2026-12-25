extends SceneTree
## Contrats des pouvoirs de route, indépendamment du rendu et des entrées physiques.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const FRAME := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_double_jump()
	_landing()
	_charges()
	_cancel_effects()
	_warp()
	_shared_warp()
	_magnets()
	_coop()
	if not _failed:
		print("Sauts, effets, charges, annulation, aimants, sauvegardes et partage vérifiés.")
	quit(1 if _failed else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		printerr(label)


func _quiet(run: Run) -> void:
	run.objects.clear()
	run.traffic.clear()
	run._traffic._next_spawn = INF
	run.spawns._next_road_item_z = INF


func _solo() -> Run:
	var run := Run.new(true, false)
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, {})
	_quiet(run)
	return run


func _drive(run: Run, frames: int) -> void:
	for i in frames:
		run.step(FRAME, 0.0, false)


func _double_jump() -> void:
	var run := _solo()
	run.spawns.add_object(0.0, 0.1, "double_jump")
	_drive(run, 1)
	_check(run.release_spell() and run.can_double_jump(), "Départ du double saut sans tremplin")
	_drive(run, 24)
	var height := run.jump_height
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null and copy.can_double_jump(), "La charge aérienne persiste à la reprise")
	if not copy:
		return
	for player in [run, copy]:
		_check(player.release_spell() and player.jump_height == height and not player.release_spell(),
			"Une seule relance et aucune discontinuité de hauteur")
		_drive(player, 8)
		_check(player.jump_height > height, "La seconde impulsion remonte à partir du premier saut")
		_drive(player, 120)
		_check(player.jump_height == 0.0 and player.spell_queue.is_empty() and player.spell_completed == 1,
			"Le double saut ne consomme qu’un emplacement")
	_check(Snapshot.encode(run) == Snapshot.encode(copy), "Rejeu du double saut à l’identique")
	run.store_spell("double_jump")
	run.release_spell()
	_drive(run, 90)
	_check(run.spell_queue == ["jump"] and run.release_spell(), "La deuxième impulsion reste disponible au sol")


func _landing() -> void:
	var race := Coop.new()
	race.start(42)
	_quiet(race.camera_run())
	for player in race.players:
		player.road_z = Run.Road.stop_z(1) - 25.0
		player.world_heading = atan(Run.road_slope(player.road_z))
		player.contacts.encounter({"type": "spring"})
		player.store_spell("double_jump")
		player.release_spell()
		player.jumps.advance(0.5 + 0.6 * player.player_index)
	var height := race.players[1].jump_height
	race.step(FRAME, [Vector4(0, 1, 0, 0), Vector4.ZERO])
	_check(race.camera_run().phase == "pulling_in" and absf(race.players[1].jump_height - height) < 0.5,
		"Le frein en plein vol engage l’arrêt sans téléporter le second bus")
	for frame in 300:
		if race.camera_run().phase == "boarding":
			break
		race.step(FRAME, IDLE)
	for player in race.players:
		_check(player.phase == "boarding" and player.jump_height == 0.0 and player.spell_queue == ["jump"],
			"Les deux bus sont au sol à l’ouverture des portes et conservent leur second saut")
	var run := _solo()
	run.contacts.encounter({"type": "spring"})
	run.jumps.take_off()
	run.end_run()
	_drive(run, 280)
	_check(run.finished and run.jump_height == 0.0, "Le bus se pose avant l’écran de résultats")
	run = _solo()
	run.road_z = Run.Road.stop_z(1) - 25.0
	run.store_spell("balloon")
	run.release_spell()
	run.step(FRAME, 0.0, true)
	_drive(run, 180)
	_check(run.phase == "pulling_in" and run.jump_height > 0.0, "Le ballon garde ses quatre secondes pendant l’approche")
	_drive(run, 72)
	_check(run.phase == "boarding" and run.jump_height == 0.0, "L’embarquement attend la fin du vol")


func _charges() -> void:
	var run := _solo()
	run.contacts.encounter({"type": "super_shield"})
	run.contacts.encounter({"type": "super_spring"})
	run.contacts.encounter({"type": "shock_absorber"})
	run.contacts.encounter({"type": "bumper"})
	for left in [2, 1, 0]:
		run.damage.hit_traffic("bus", 1.0)
		_check(run.health == Run.MAX_HEALTH and run.bumper_health == 1.0 and run.super_shield_charges == left
			and run.shield_active == (left > 0), "Priorité et décompte du SUPER shield")
		run.jumps.take_off()
		_check(run.jump_scale == Run.SPRING_JUMP_SCALE and run.super_spring_charges == left and run.spring_ready == (left > 0),
			"Le SUPER ressort renforce exactement trois sauts")
		run.jumps.reset()
		if left == 2:
			run.contacts.encounter({"type": "spring"})
			run.contacts.encounter({"type": "shield"})
			run = Snapshot.decode(Snapshot.encode(run))
			_check(run != null, "Reprise avec deux protections et deux sauts")
			if not run:
				return
	run.jumps.take_off()
	_check(run.jump_scale == 1.0, "Retour au saut normal après trois impulsions")
	run.jumps.reset()
	run.contacts.encounter({"type": "pothole"})
	_check(run.bumper_health == 0.75 and run.health == Run.MAX_HEALTH, "Le bouclier bonus perd un quart après le shield")
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.erase("super_spring_charges")
	data.erase("super_shield_charges")
	data.erase("_jump_start_height")
	_check(Snapshot.decode(var_to_bytes(data)) != null, "Les sauvegardes précédentes restent lisibles")
	data.super_spring_charges = 4
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refus des charges impossibles")


func _cancel_effects() -> void:
	var run := _solo()
	run.contacts.encounter({"type": "hypnosis"})
	run.contacts.encounter({"type": "spring"})
	run.contacts.encounter({"type": "shock_absorber"})
	run.store_spell("bike")
	_check(run.request_power(true) and run.hypnosis_distance_remaining == 0.0 and run.spring_ready,
		"L’hypnose se dissipe en priorité")
	_check(run.request_power(true) and run.active_bonus.is_empty(), "Désactivation de l’amortisseur")
	_check(run.request_power(true) and not run.spring_ready, "Désactivation du ressort")
	run.contacts.encounter({"type": "shield"})
	_check(run.request_power(true) and not run.shield_active and run.spell_queue == ["bike"] and not run.attack_spell,
		"Annuler un effet conserve la réserve")
	run.contacts.encounter({"type": "super_shield"})
	run.contacts.encounter({"type": "super_spring"})
	_check(run.request_power(true) and run.attack_spell != null and run.super_shield_charges == 3
		and run.super_spring_charges == 3, "Les variantes SUPER persistent")


func _warp() -> void:
	var run := _solo()
	var origin := Run.Road.metres_at_z(run.course_z())
	run.rocket_remaining = 50.0
	run.spawns.add_object(0, 0.1, "warp")
	run.spawns.add_object(0, 45.0, "ticket")
	run.spawns.add_object(0, 65.0, "barrier")
	run.spawns.add_object(0, 100.0, "pothole")
	run.spawns.add_object(0, 140.0, "jump")
	run._traffic.add_vehicle("car", -1, 0, 100.0)
	var far := run._traffic.add_vehicle("car", -1, 0, 150.0)
	far.speed = 0.0
	var start := run.road_z
	var copy := Snapshot.decode(Snapshot.encode(run))
	_drive(run, 2)
	_drive(copy, 2)
	var forward := Run.Road.metres_at_z(run.course_z()) - origin - run.distance
	_check(is_equal_approx(forward, 100.0) and absf(run.lane_x) < 0.01 and run.health == Run.MAX_HEALTH
		and Snapshot.encode(run) == Snapshot.encode(copy), "Warp reproductible de 100 m sur la même voie")
	_check(run.score == floori(run.distance) + 53 and is_equal_approx(run.rocket_remaining, 50.0 - run.distance),
		"Ni point de distance, ramassage, esquive ou consommation de fusée sur le trajet sauté")
	_check(run.objects.size() == 1 and is_equal_approx(run.road_z + run.objects[0].z, start + 140.0)
		and run.traffic == [far] and is_equal_approx(run.road_z + far.z, start + 150.0),
		"Le warp dégage l’arrivée et conserve les positions absolues des objets et du trafic en aval")
	run = _solo()
	run.road_z = Run.Road.z_at_distance(950.0)
	run.contacts.encounter({"type": "warp"})
	_check(run.lap == 2 and is_equal_approx(run.lap_progress, 0.05) and run.distance == 0.0,
		"Le warp franchit la borne de tour")
	run.start_level_test(7, 42)
	run.lane_x = 1.0
	run.road_z = run.toll.z - 85.0
	var difficulty := run.difficulty_percent
	run.contacts.encounter({"type": "warp"})
	_check(run.toll.paid and run.difficulty_percent == difficulty + Run.Toll.CHOICE_STEP,
		"Le warp au-dessus du péage tient compte de la voie choisie")
	run = Run.new()
	run.start_level_test(Run.TAXI_BOSS_LAP - 2, 42)
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 25.0
	run.contacts.encounter({"type": "warp"})
	_check(run.lap == Run.TAXI_BOSS_LAP and run.boss != null and run.phase == "boss_intro",
		"La téléportation au tour du taxi déclenche le combat")


func _shared_warp() -> void:
	for index in 2:
		var race := Coop.new()
		race.start(42)
		var driver := race.camera_run()
		_quiet(driver)
		var front := race.players[1]
		front.depth_offset = 12.0
		front.road_z = front._road_z_at_course(driver.course_z())
		front.world_heading = atan(Run.road_slope(front.road_z))
		var collector := race.players[index]
		driver.spawns.add_object(collector.lane_x, collector.road_z - driver.road_z, "warp")
		driver._traffic.add_vehicle("bus", -1, -1, 94.0)
		driver._traffic.add_vehicle("bus", -1, 1, 120.0)
		var origin := Run.Road.metres_at_z(driver.course_z())
		race.step(FRAME, IDLE)
		for player in race.players:
			var advanced := Run.Road.metres_at_z(player.course_z()) - origin - player.distance
			_check(is_equal_approx(advanced, 100.0) and player.depth_offset == 12.0 * player.player_index
				and absf(player.lane_x - (2 * player.player_index - 1)) < 0.01 and driver.traffic.is_empty(),
				"Le warp de J%d conserve les voies et l’écart, et sécurise les deux arrivées" % (index + 1))
			_check(player.impacts.any(func(hit): return hit.type == "spell_warp")
				and player.score == (53 if player == collector else 0), "Deux portails et un seul bonus de ramassage")


func _magnets() -> void:
	var magnet := _solo()
	magnet.store_spell("magnet")
	magnet.spawns.add_object(0.0, 3.0, "warp")
	magnet.spawns.add_object(1.0, 3.0, "jump")
	var start := Run.Road.metres_at_z(magnet.road_z)
	_check(magnet.release_spell() and is_equal_approx(Run.Road.metres_at_z(magnet.road_z) - start, 100.0)
		and magnet.spell_queue == ["jump"], "L’aimant distribue toute la collecte même après un warp")
	for charged in [false, true]:
		var run := _solo()
		run.store_spell("super_magnet" if charged else "magnet")
		run.spawns.add_object(0, 5.0, "jump")
		run.spawns.add_object(1, 3.0, "bike")
		run.spawns.add_object(1, -3.0, "bumper")
		run.spawns.add_object(-1, 4.0, "barrier")
		run.spawns.add_object(0, Run.MAGNET_RADIUS + 0.2, "super_saw")
		run._traffic.add_vehicle("car", -1, 1, 2.0)
		_check(run.release_spell() and run.spell_capacity() == 1 and run.spell_queue == ["jump"]
			and run.bumper_health == 1.0 and run.combo_hundredths == 110,
			"Le socle libéré reçoit le premier sort, le surplus disparaît et le bouclier est immédiat")
		var kinds := run.objects.map(func(item): return item.type)
		_check(kinds.has("super_saw") and not kinds.has("bike") and kinds.has("barrier") != charged
			and run.traffic.is_empty() == charged, "Seul le SUPER aimant retire les dangers dans le cercle")
		_check(run.impacts[0].items.size() == (5 if charged else 3), "L’aspiration ne dépasse pas un diamètre de cinq voies")
		_magnet_duration(charged)


func _magnet_duration(charged: bool) -> void:
	var run := _solo()
	var kind := "super_magnet" if charged else "magnet"
	var events := []
	run.event_happened.connect(func(event: String, _points: int): events.append(event))
	run.store_spell(kind)
	run.spawns.add_object(-1, 35.0, "ticket")
	_check(run.release_spell() and run.objects.size() == 1, "Le bonus est hors de portée au lancement")
	_drive(run, 120)
	_check(events == ["spell_" + kind, "ticket"], "Le cercle suit le bus sans rejouer le signal d’activation")
	run.lane_x = 1.0
	_drive(run, 59)
	run.spawns.add_object(2.0, 4.0, "bumper")
	run.spawns.add_object(0.0, 4.0, "barrier")
	run._traffic.add_vehicle("car", -1, 0.0, 6.0)
	_drive(run, 1)
	_check(run.bumper_health == 1.0 and run.objects.is_empty() == charged and run.traffic.is_empty() == charged,
		"La dernière image de %s attire encore les cibles autour du bus" % kind)
	run.spawns.add_object(2.0, 4.0, "ticket")
	run.spawns.add_object(2.0, 4.0, "cone")
	_drive(run, 1)
	_check(events.count("ticket") == 1 and run.objects.size() == (2 if charged else 3),
		"À trois secondes, %s cesse de ramasser les bonus et de dégager la route" % kind)


func _coop() -> void:
	var race := Coop.new()
	race.start(42)
	var host := race.players[0]
	var guest := race.players[1]
	_quiet(host)
	guest.depth_offset = 12.0
	guest.road_z = guest._road_z_at_course(host.course_z())
	host.store_spell("double_jump")
	host.store_spell("bike")
	guest.store_spell("magnet")
	for kind in ["super_eagle", "jump", "rocket", "snowflake"]:
		host.spawns.add_object(1, 13.0, kind)
	host.spawns.add_object(-1, -4.0, "super_bike")
	race.step(FRAME, IDLE, 2)
	_check(guest.spell_queue == ["super_eagle", "rocket", "snowflake"]
		and host.spell_queue == ["double_jump", "bike", "jump"] and host.objects.size() == 1,
		"J2 aspire depuis sa propre profondeur et distribue les sorts sur les deux toits")
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Reprise pendant le vortex")
	if not copy:
		return
	for replay in [race, copy]:
		replay.step(FRAME, IDLE, 3)
		for frame in 15:
			replay.step(FRAME, IDLE)
		replay.step(FRAME, IDLE, 1)
	_check(host.jump_height > 0.0 and not host.can_double_jump() and guest.attack_spell != null
		and Snapshot.encode_coop(race) == Snapshot.encode_coop(copy), "Rejeu simultané du double saut et du SUPER aigle")
	race.start(42)
	_quiet(host)
	guest.store_spell("magnet")
	host.spawns.add_object(1, 5.0, "ticket")
	race.step(FRAME, IDLE, 2)
	copy = Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null and guest.combo_hundredths == 105, "La première collecte revient au lanceur J2")
	if copy:
		for replay in [race, copy]:
			replay.camera_run().spawns.add_object(1, 35.0, "bumper")
			for frame in 110:
				replay.step(FRAME, IDLE)
		_check(host.bumper_health == 1.0 and guest.bumper_health == 0.0
			and Snapshot.encode_coop(race) == Snapshot.encode_coop(copy),
			"Après reprise, le bonus suivant revient à J1 même s’il arrive plus tard dans le vortex de J2")
