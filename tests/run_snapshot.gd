extends SceneTree

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_test_invalid()
	_test_tricks()
	_test_driving()
	_test_stop()
	_test_bosses()
	_test_legacy_boss_order()
	_test_legacy_giant()
	_test_giant_cycle()
	_test_records()
	_test_surfer_ball()
	_test_michu()
	_test_coop()
	if not _failed:
		print("Reprise solo et coop vérifiée en conduite, au quai, au péage et pendant les combats.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _drive(run: Run, frames: int) -> void:
	for i in frames:
		run.step(FRAME, 0.0, false)


# Contrôle indépendant du format, y compris les tirages qui décideront du prochain tronçon.
func _state(run: Run) -> Array:
	return [run.course_seed, run.time, run.distance, run.road_z, run.lane_x, run.world_heading, run.guidance_enabled,
		run.speed, run.target_speed, run.health, run.score, run.scoring._bonus, run.combo_hundredths,
		run.phase, run._phase_time, run.lap, run.difficulty_percent, run.peak_difficulty, run.speedrun_ms, run.lighting_time(),
		run.objects, run.traffic, run._traffic.pattern_queue, run.impacts, run.tire_tracks.marks, run.spell_queue, run.balloon_elapsed, run.epics,
		run.passengers.aboard, run.passengers.entering, run.passengers.boarded, run.alien_ride,
		run.spawns._loot_ready_z, run.powers.inherited, run.powers.victories, run.motion._dodge_progress,
		run.spawns._next_road_item_z, run.spawns._recent_patterns, run.contacts._random_state,
		run.route._scenery_state, run.spawns._placement_rng.state, run.spawns._loot_rng.state, run._traffic._rng.state,
		run._traffic._kind_rng.state, run.encounters._pending_bosses, run.encounters._infractions, run.michu_lap,
		run.boss.id if run.boss else ""]


func _resume(run: Run, frames: int, label: String) -> void:
	var bytes := Snapshot.encode(run)
	var copy := Snapshot.decode(bytes)
	_check(copy != null, "Chargement impossible pendant " + label)
	if copy == null:
		return
	_check(_state(run) == _state(copy) and bytes == Snapshot.encode(copy), "État altéré pendant " + label)
	var original: Array[String] = []
	var restored: Array[String] = []
	run.event_happened.connect(func(kind: String, _points: int): original.append(kind))
	copy.event_happened.connect(func(kind: String, _points: int): restored.append(kind))
	for i in frames:
		var steer := sin(i * 0.03) * 0.2
		run.step(FRAME, steer, false, 0.1)
		copy.step(FRAME, steer, false, 0.1)
		if i % 30 == 0 and _state(run) != _state(copy):
			_check(false, "Divergence après %d pas pendant %s" % [i + 1, label])
			return
	_check(original == restored and Snapshot.encode(run) == Snapshot.encode(copy),
		"La suite de la course diffère après " + label)


func _test_invalid() -> void:
	var run := Run.new()
	run.start(23)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.deflection = Vector3(0.0, 0.0, NAN)
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un roulis invalide.")
	for key in ["deflection", "_spring_velocity", "_yaw_rate"]:
		data.erase(key)
	for wheel in data.rear_wheels:
		wheel.erase("edge_overlap")
	data._speedrun_ms = 1
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un chrono sans les huit victoires.")
	data._speedrun_ms = 0
	data._peak_difficulty = 0
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un maximum inférieur au niveau en cours.")
	data.erase("_infractions")
	data.erase("_michu_lap")
	data.erase("guidance_enabled")
	data.erase("_dodge_forced")
	data.erase("powers")
	data.erase("_recent_patterns")
	for key in ["_peak_difficulty", "_boss_wins", "_speedrun_start", "_speedrun_ms"]:
		data.erase(key)
	data._difficulty_percent = 15
	data._traffic.erase("pattern_queue")
	var legacy := Snapshot.decode(var_to_bytes(data))
	_check(legacy != null and legacy.suspension.deflection == Vector3.ZERO and legacy.motion._yaw_rate == 0.0,
		"Une ancienne course reprend avec une suspension au repos.")
	_check(legacy != null and not legacy.guidance_enabled, "Une ancienne course solo reprend en conduite manuelle.")
	_check(legacy != null and legacy.powers.victories.is_empty(), "Aucune victoire au premier tour.")
	_check(legacy != null and legacy.peak_difficulty == 15 and legacy.speedrun_ms == 0,
		"Une ancienne course conserve la difficulté connue sans inventer de chrono.")
	_check(legacy != null and legacy.encounters._infractions == 0 and legacy.michu_lap == 0, "Reprise avant Michu")
	_check(legacy != null and legacy.spawns._recent_patterns.is_empty() and legacy._traffic.pattern_queue.is_empty()
		and legacy.objects == run.objects,
		"Une sauvegarde antérieure au catalogue reprend avec ses objets et un historique vierge")
	data._pending_bosses = PackedInt32Array([999])
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un boss inconnu")
	data._pending_bosses = PackedInt32Array()
	data._traffic.erase("_rng")
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser une simulation incomplète")
	run._traffic.plan_pattern_vehicle(1.0, 330.0, 1)
	data = bytes_to_var(Snapshot.encode(run))
	data._traffic.pattern_queue[-1].erase("direction")
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un véhicule planifié sans sens de circulation")
	run.start_scenic(23)
	_check(Snapshot.encode(run).is_empty(), "La cinématique reste hors des sauvegardes")


func _resume_coop(race: CoopRun, frames: int, label: String) -> void:
	var bytes := Snapshot.encode_coop(race)
	var copy := Snapshot.decode_coop(bytes)
	_check(copy != null, "Reprise coop impossible pendant " + label)
	if copy == null:
		return
	var driver := copy.camera_run()
	var partner := copy.players[1 - driver.player_index]
	_check(driver.teammate() == partner and partner.teammate() == driver and partner.world_driver() == driver
		and driver.passengers == partner.passengers and driver.boss == partner.boss and driver.shared_route != null
		and Snapshot.encode_coop(copy) == bytes, "État partagé altéré pendant " + label)
	for i in frames:
		race.step(FRAME, NEUTRAL)
		copy.step(FRAME, NEUTRAL)
	for i in 2:
		_check(_state(race.players[i]) == _state(copy.players[i]), "Divergence de J%d après %s" % [i + 1, label])
	_check(Snapshot.encode_coop(race) == Snapshot.encode_coop(copy), "Simulation coop altérée après " + label)


func _test_coop() -> void:
	var race := CoopRun.new()
	var ranks := {"capacity": 1, "jump_height": 2, "airstyle_ultra": 1, "dodge": 3}
	race.start(118, false, [], ranks)
	for pilot in race.players:
		_check(pilot.spell_capacity() == 2 and pilot.talent_ranks == ranks and not pilot.career, "Talents coop")
		pilot.jumps.take_off()
	_resume_coop(race, 60, "le saut amélioré des deux pilotes")
	var mismatch: Dictionary = bytes_to_var(Snapshot.encode_coop(race))
	mismatch.players[1].talent_ranks.capacity = 2
	_check(Snapshot.decode_coop(var_to_bytes(mismatch)) == null, "Refuser des talents différents entre pilotes")
	race.start(118, false, [], {})
	_check(race.players[1].spell_capacity() == 1, "Un emplacement au rang zéro")
	race.start(118)
	var old: Dictionary = bytes_to_var(Snapshot.encode_coop(race))
	for pilot in old.players:
		pilot.erase("coop_talents")
	var old_race := Snapshot.decode_coop(var_to_bytes(old))
	_check(old_race != null and old_race.players[0].spell_capacity() == 3, "Ancienne capacité coop conservée")
	race.start(118)
	var first := race.players[0]
	var second := race.players[1]
	first.store_spell("balloon")
	second.store_spell(Run.AttackSpell.SAW)
	race.step(FRAME, [Vector4.ZERO, Vector4(0, 0, 1, 0)], 2, Vector2i(-1, 0))
	first._traffic.plan_pattern_vehicle(2.0, 170.0, -1)
	_resume_coop(race, 240, "l’esquive de J1 et le sort de J2")
	var data: Dictionary = bytes_to_var(Snapshot.encode_coop(race))
	data.driver = 2
	_check(Snapshot.decode_coop(var_to_bytes(data)) == null, "Refuser un pilote de caméra inexistant")
	data.driver = 0
	data.players[1].course_seed += 1
	_check(Snapshot.decode_coop(var_to_bytes(data)) == null, "Refuser deux parcours différents")
	data.players[1].course_seed -= 1
	data.players[1].player_index = 0
	_check(Snapshot.decode_coop(var_to_bytes(data)) == null, "Refuser deux fois le même pilote")
	data.players[1].player_index = 1
	data.players[0].phase = "boarding"
	_check(Snapshot.decode_coop(var_to_bytes(data)) == null, "Refuser un arrêt sans durée de desserte")

	race.start(118)
	for player in race.players:
		player.road_z = Run.Road.stop_z(1) - 62.0
		player.world_heading = atan(Run.road_slope(player.road_z))
	race.step(FRAME, [Vector4.ZERO, Vector4(0, 0, 0, 1)])
	_check(first.phase == "pulling_in" and second.phase == first.phase, "Les deux bus rejoignent le quai")
	_resume_coop(race, 380, "la manœuvre des deux bus au quai")

	race.start(118)
	first.objects.clear()
	first.traffic.clear()
	first.spawns._next_road_item_z = INF
	first._traffic._next_spawn = INF
	for player in race.players:
		player.road_z = Run.Road.stop_z(1) - 105.0
		player.world_heading = atan(Run.road_slope(player.road_z))
	first.health = 0.75
	second.guidance_enabled = true
	first.damage.hit_traffic("bus", 1.0)
	_resume_coop(race, 190, "le relais vers J2")
	_check(first.finished and race.camera_run() == second, "J2 doit pouvoir continuer seul")
	_resume_coop(race, 1, "l’attente du bus détruit")
	# Ancienne sauvegarde après Brice, avec J1 éliminé avant la victoire de J2.
	data = bytes_to_var(Snapshot.encode_coop(race))
	data.players[1].lap = 60
	for player_state: Dictionary in data.players:
		player_state.erase("powers")
		player_state.erase("guidance_enabled")
	var legacy := Snapshot.decode_coop(var_to_bytes(data))
	_check(legacy != null and not legacy.players[0].guidance_enabled and not legacy.players[1].guidance_enabled,
		"Une ancienne course en coop reprend en conduite manuelle pour les deux bus.")
	_check(legacy != null and "surfer" in legacy.players[0].powers.victories and legacy.players[0].powers == legacy.players[1].powers,
		"La victoire du pilote de la route débloque le ballon pour les deux bus à la reprise.")
	race.step(FRAME, [Vector4.ZERO, Vector4(0, 0, 0, 1)])
	for frame in 600:
		if first.phase == "respawning":
			break
		race.step(FRAME, NEUTRAL)
	_check(first.phase == "respawning", "J1 revient au quai de J2")
	_resume_coop(race, 480, "le retour de J1 au quai")
	_check(first.health == Run.MAX_HEALTH and second.phase == "driving", "Les deux bus ont quitté le quai")
	second.encounters.begin(Run.Surfer)
	second.encounters.finish_intro()
	race.step(FRAME, NEUTRAL)
	_resume_coop(race, 1, "le dialogue à deux")
	second.store_spell("alien")
	race.continue_boss_dialogue()
	_check(second.boss.reserved_aliens.y == 1, "Brice conserve le pouvoir de J2")
	_resume_coop(race, 150, "le combat partagé avec Brice")
	first.finished = true
	second.finished = true
	_check(Snapshot.encode_coop(race).is_empty(), "La fin des deux courses interdit la sauvegarde")


func _test_tricks() -> void:
	var run := Run.new()
	run.start(23)
	run.jumps.take_off()
	var slow_jump: Dictionary = bytes_to_var(Snapshot.encode(run))
	slow_jump._jump_long = false
	var resumed := Snapshot.decode(var_to_bytes(slow_jump))
	_check(resumed != null and resumed.can_spin, "Une ancienne sauvegarde en vol à 70 km/h permet une figure")
	slow_jump._jump_rate = 0.0
	_check(Snapshot.decode(var_to_bytes(slow_jump)) == null, "Refuser un saut qui ne peut plus avancer")

	run.start(23)
	run.speed = 90.0
	run.jumps.take_off()
	run.step(0.18, 0.0, false, 1.0)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	for key in ["spin_axis", "spin_points", "_held_axes", "_queued_spin"]:
		data.erase(key)
	data._spin_direction = -1.0
	data.spin_angle = -run.spin_angle
	var legacy := Snapshot.decode(var_to_bytes(data))
	_check(legacy != null and legacy.spin_axis == Vector3.UP and legacy.spin_angle == run.spin_angle,
		"Un ancien 360° vers la gauche reprend sur son axe d’origine")
	run.step(0.18, 1.0, false)
	run.step(FRAME, -1.0, false)
	_check(run.spin_axis == Vector3.LEFT and run.jumps._queued_spin == Vector3.BACK, "Un tonneau doit suivre le salto")
	_resume(run, 90, "un enchaînement aérien")


func _test_giant_cycle() -> void:
	var run := Run.new()
	run.start_level_test(104, 23)
	_check(run.biome == "canyon" and run.giant_for_lap(105).id == "butterfly", "Au tour 105, le Papillon du Canyon")
	_resume(run, 30, "la traversée du Canyon")
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.erase("_catalogue_size")
	for i in data._lap_biomes.size():
		if data._lap_biomes[i] not in Run.BIOMES.slice(0, 11):
			data._lap_biomes[i] = "hills"
	data.erase("_legacy_giants_until")
	data.biome = "hills"
	var restored := Snapshot.decode(var_to_bytes(data))
	_check(restored != null and restored.biome_for_lap(105) == restored.biome and restored.giant_for_lap(105).id == "ram"
		and restored.giant_for_lap(215).id == "butterfly", "Le Bélier en cours reste dans les Collines avant le nouveau cycle")
	if restored:
		restored.start(23)
		_check(restored.giant_for_lap(115).id == "salamander", "Une nouvelle course utilise le cycle complet")
	run.start(23)
	run.route._catalogue_size = 11
	run.road_z = Run.Giants.center_z(115)
	run.lap = 115
	run.biome = run.biome_for_lap(115)
	data = bytes_to_var(Snapshot.encode(run))
	data.erase("_catalogue_size")
	restored = Snapshot.decode(var_to_bytes(data))
	_check(restored != null and restored.biome == "hills" and restored.giant_for_lap(115).id == "ram",
		"Le catalogue à onze géants préserve le Bélier au tour 115")
	if restored:
		for i in range(116, 240):
			_check(restored.biome_for_lap(i) == run.biome_for_lap(i), "Les tirages futurs restent identiques")
	data._catalogue_size = 999
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refus d’un catalogue inconnu")
	for count in range(11, Run.Giants.ALL.size() + 1):
		run.start(23)
		run.route._catalogue_size = count
		restored = Snapshot.decode(Snapshot.encode(run))
		_check(restored != null and restored.giant_for_lap(5 + count * 10).id == "ram",
			"Une reprise respecte le cycle publié à %d géants" % count)
	for level in range(115, Run.Giants.ALL.size() * Run.Giants.INTERVAL, Run.Giants.INTERVAL):
		run.start_level_test(level - 1, 23)
		var giant := Run.Giants.for_level(level)
		_check(run.biome == giant.biome, "Paysage de la rencontre du tour %d" % level)
		_resume(run, 30, "la traversée de " + giant.biome)
	var pair := CoopRun.new()
	pair.start(23)
	var states: Dictionary = bytes_to_var(Snapshot.encode_coop(pair))
	states.players[1]._catalogue_size -= 1
	_check(Snapshot.decode_coop(var_to_bytes(states)) == null, "Refus de cycles coop incompatibles")
	for state: Dictionary in states.players:
		state.erase("_catalogue_size")
	var old := Snapshot.decode_coop(var_to_bytes(states))
	_check(old != null and old.camera_run().giant_for_lap(115).id == "ram",
		"Une course coop du Canyon conserve son cycle de rencontres")


func _test_driving() -> void:
	var run := Run.new()
	run.start(27)
	for tick in 18:
		run.step(FRAME, 1.0, false)
	_resume(run, 45, "un virage sur les roues extérieures")
	run.start(23)
	var old_bonus: Dictionary = bytes_to_var(Snapshot.encode(run))
	old_bonus.active_bonus = "shock_absorber"
	old_bonus.bonus_remaining = 278.5
	var restored := Snapshot.decode(var_to_bytes(old_bonus))
	_check(restored != null and restored.active_bonus == "shock_absorber" and restored.bonus_remaining == 120.0,
		"Un amortisseur ancien ne dépasse pas la nouvelle portée")
	run.objects.clear()
	run._traffic.pattern_queue.clear()
	run._traffic.plan_pattern_vehicle(-1.0, 108.0, -1)
	_resume(run, 120, "la programmation d’un véhicule à contresens")
	run.start_level_test(34, 0xfedcba98)
	run._traffic.add_vehicle("delivery_van", 1, -1.0, 62.0)
	run.spawns.add_object(0.0, 1.0, "ticket")
	run.tire_tracks.soil(run.rear_wheels)
	run.store_spell(Run.AttackSpell.SAW)
	run.store_spell("balloon")
	run.release_spell()
	run.request_dodge(1)
	_drive(run, 8)
	_check(run.dodging and run.attack_spell != null and not run.impacts.is_empty()
		and not run.tire_tracks.marks.is_empty(), "La scène doit contenir une esquive, un sort, un impact et des traces.")
	_resume(run, 600, "le vol de la scie")
	run.start(42)
	run.spawns.add_object(0.0, 1.0, "broken_car")
	run.spawns.add_object(0.0, 1.0, "duck")
	_drive(run, 6)
	_check(run.dodging and run.objects.any(func(item: Dictionary): return item.has("impact")),
		"L’esquive imposée et la projection doivent être en cours.")
	_resume(run, 60, "le rebond et la projection de la voiture en panne")
	run = Run.new()
	run.start(42)
	run.store_spell("alien")
	run.release_spell()
	_drive(run, 180)
	_check(run.alien_transport_active(), "Le bus doit être en vol.")
	_resume(run, 1200, "le transport extraterrestre")
	run.start(23)
	run.guidance_enabled = true
	run.step(0.2, 0.5, false)
	_resume(run, 90, "un déplacement guidé")


func _test_stop() -> void:
	var run := Run.new()
	run.start(34)
	run.road_z = Run.Road.stop_z(1) - 62.0
	run.world_heading = atan(Run.road_slope(run.road_z))
	run.step(FRAME, 0.0, true)
	_drive(run, 30)
	_check(run.phase == "pulling_in", "Le bus doit être en approche.")
	_resume(run, ceili((run.stops._service_duration - run._phase_time) / FRAME) + 32, "la manœuvre vers le quai")
	_check(run.phase == "boarding" and run.passengers.boarded > 0.0, "Un passager doit être en train de monter.")
	_resume(run, 420, "l’embarquement")
	_check(run.served_stop_lap == 1 and run.phase == "driving", "Le bus doit avoir repris la route.")


func _test_bosses() -> void:
	for lap: int in Run.BOSS_SCHEDULE:
		var run := Run.new()
		run.start_level_test(lap - 1, 41)
		if lap == Run.SURFER_BOSS_LAP:
			run.road_z = run.toll.z + Run.Toll.OPEN_AT
			run.world_heading = atan(Run.road_slope(run.road_z))
			_drive(run, 6)
			_check(run.encounters._pending_bosses == [Run.Surfer] and not run.toll.sides.is_empty(),
				"Le péage doit retenir le boss après le choix de voie.")
			_resume(run, 320, "l’ouverture de la barrière")
		if lap == Run.SPIDER_BOSS_LAP:
			run.set_lighting_hour(14.0)
		_check(run.boss != null, "Boss absent au tour %d" % lap)
		if run.boss == null:
			continue
		_drive(run, ceili(run.boss.entrance_seconds / FRAME) + 1)
		run.continue_boss_dialogue()
		# Au milieu de la coupe, Gwen doit encore pointer vers l’arbre de sa forêt.
		_drive(run, 100 if lap == Run.GWEN_BOSS_LAP else 192)
		if run.boss is Run.Gwen:
			_check(run.boss.arm == Run.Gwen.Arm.CUT, "La coupe doit être en cours.")
		_resume(run, 280, run.boss.title)
		if lap == Run.GWEN_BOSS_LAP:
			run.boss.health = 1
			run.boss.invulnerability = 0.0
			run.boss._take_hit(run, 0.0)
			_drive(run, 166)
			_check(run.phase == "boss_outro", "L’abatteuse traverse la lisière.")
			_resume(run, 220, "la chute des sapins hors de la route")
		if lap == Run.TAXI_BOSS_LAP:
			run.boss.health = 1
			run.boss.invulnerability = 0.0
			run.boss._take_hit(run, 0.0)
			_drive(run, 30)
			_check(run.phase == "boss_outro", "Le taxi doit être en train de quitter la route.")
			_resume(run, 300, "l’effondrement de la façade")


func _test_legacy_giant() -> void:
	var run := Run.new()
	run.start_level_test(94, 17)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.biome = "hills"
	var copy := Snapshot.decode(var_to_bytes(data))
	_check(copy != null and copy.biome == "flowers" and copy.giant_for_lap(95).id == "hen",
		"La reprise d’une ancienne rencontre au tour 95 indique le paysage de la Poule")
	data.depth_offset = NAN
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser une position invalide avant de rechercher la rencontre")


func _test_legacy_boss_order() -> void:
	var run := Run.new()
	run.start_level_test(38, 42)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.powers.erase("legacy_boss_order")
	var before := Snapshot.decode(var_to_bytes(data))
	_check(before != null and before.encounters.for_lap(40) == Run.Surfer,
		"Une sauvegarde avant le tour 40 adopte le nouveau calendrier.")
	run.start_level_test(39, 42)
	data = bytes_to_var(Snapshot.encode(run))
	data.powers.erase("legacy_boss_order")
	data._pending_bosses = PackedInt32Array([40])
	var pending := Snapshot.decode(var_to_bytes(data))
	_check(pending != null and pending.encounters._pending_bosses == [Run.Spider],
		"Une Araignée déjà attendue au péage du tour 40 garde sa place.")
	if pending == null:
		return
	pending.road_z = pending.toll.z + Run.Toll.OPEN_AT
	_drive(pending, 320)
	data = bytes_to_var(Snapshot.encode(pending))
	data.powers.erase("legacy_boss_order")
	var active := Snapshot.decode(var_to_bytes(data))
	_check(active != null and active.boss is Run.Spider and active.encounters.for_lap(60) == Run.Surfer,
		"L’ancien duel de l’Araignée reprend et Brice reste programmé au tour 60.")
	run.start_level_test(45, 42)
	var current := Snapshot.decode(Snapshot.encode(run))
	_check(current != null and "surfer" in current.powers.victories and current.encounters.for_lap(60) == Run.Spider,
		"La reprise d’une course récente conserve le duel de l’Araignée au tour 60.")


func _defeat(run: Run, definition: Script) -> void:
	var driver: Run = run.world_driver()
	driver.boss = definition.new()
	driver.boss.health = 1
	driver.boss._take_hit(run, 0.0)
	driver.boss = null


func _test_records() -> void:
	var run := Run.new()
	for cinematic in [true, false]:
		run.start(23, cinematic)
		if cinematic:
			run.step(Run.INTRO_SECONDS, 0.0, false)
		run.route._difficulty_percent = 105
		run.route._difficulty_percent = 95
		run.time += 1200.0
		for definition: Script in Run.BOSS_SCHEDULE.values():
			_defeat(run, definition)
		_defeat(run, Run.Gwen)
		_check(run.speedrun_ms == 0, "Les sept boss programmés et un doublon ne remplacent pas Michu.")
		var restored := Snapshot.decode(Snapshot.encode(run))
		_check(restored != null and restored.peak_difficulty == 105, "Le maximum déjà atteint survit à la reprise.")
		if not restored:
			return
		restored.time += 4.321
		_defeat(restored, Run.Michu)
		_check(restored.speedrun_ms == 1204321 and restored.powers.victories.size() == 8,
			"Le dernier coup arrête le chrono hors cinématique et valide les huit victoires pour les pouvoirs.")
		restored.time += 240.0
		_defeat(restored, Run.Michu)
		var copy := Snapshot.decode(Snapshot.encode(restored))
		_check(copy != null and copy.speedrun_ms == 1204321, "Une autre victoire ne retarde pas le chrono.")
	run.start_boss_debug(Run.GWEN_BOSS_LAP, 11)
	run.boss.health = 1
	run.boss._take_hit(run, 0.0)
	_check(run.speedrun_ms == 0 and run.scoring._boss_wins.is_empty(), "Un test de boss ne compte pas comme un speedrun.")

	var race := CoopRun.new()
	race.start(12)
	var first := race.players[0]
	var second := race.players[1]
	first.time = 1500.0
	second.time = 1490.0
	_defeat(second, Run.Michu)
	first.health = 0.0
	first.end_run()
	race.step(FRAME, NEUTRAL)
	for definition: Script in Run.BOSS_SCHEDULE.values():
		_defeat(second, definition)
	_check(first.speedrun_ms == 1500017 and second.speedrun_ms == first.speedrun_ms,
		"Le relais conserve les victoires et le chrono commun, quel que soit le bus auteur du dernier coup.")


func _test_surfer_ball() -> void:
	var run := Run.new()
	run.start_level_test(58, 41)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.erase("powers")
	data._oil_spills_unlocked = true
	run = Snapshot.decode(var_to_bytes(data))
	_check(run != null and "mechanical_spider" in run.powers.victories and "surfer" not in run.powers.victories,
		"La reprise entre les deux anciens combats conserve la victoire de l’Araignée.")
	if run == null:
		return
	run.road_z = Run.Road.z_for_lap(60) + 0.1
	run.route.update_lap()
	_check(run.boss is Run.Surfer, "L’ancienne partie rencontre Brice au tour 60.")
	if not run.boss is Run.Surfer:
		return
	_drive(run, ceili(Run.Surfer.ENTRANCE_SECONDS / FRAME) + 1)
	run.continue_boss_dialogue()
	run.objects.clear()
	run.spawns.add_object(run.lane_x, 0.45, Run.Surfer.BALL)
	# Sauvegarde antérieure au renvoi manuel, avec un ballon déjà sur la route.
	data = bytes_to_var(Snapshot.encode(run))
	data.erase("powers")
	data._boss.pickup_footprints[Run.Surfer.BALL] = Vector2.ONE * Run.Surfer.BALL_RADIUS
	data._boss.erase("reserved_aliens")
	data._boss.instruction = "Ramasse le ballon"
	data._objects[0].erase("pickup_type")
	data.spell_queue.append("alien")
	data.player_index = 2
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un indice de pilote invalide avant la reprise.")
	data.player_index = 0
	var restored := Snapshot.decode(var_to_bytes(data))
	_check(restored != null, "Reprise du duel avant l’ajout du sort de Brice")
	if restored == null:
		return
	_check("surfer" not in restored.powers.victories, "Le ballon de route reste verrouillé pendant le duel.")
	_drive(restored, 1)
	_check(restored.boss.instruction == Run.Surfer.INSTRUCTION and restored.spell_queue == [Run.Surfer.BALL]
		and restored.boss.projectiles.is_empty(), "Le ballon d’une ancienne partie attend lui aussi le lancer.")
	_resume(restored, 15, "la mise en réserve du ballon de plage")
	restored.boss.health = 1
	restored.lane_x = -1.5
	restored.target_speed = 0.0
	restored.speed = 0.0
	_check(restored.release_spell(), "Le ballon repris peut être lancé.")
	_drive(restored, 12)
	var copy := Snapshot.decode(Snapshot.encode(restored))
	_resume(restored, 80, "le renvoi du ballon de plage")
	if copy == null:
		_check(false, "Chargement impossible pendant le renvoi")
		return
	_drive(copy, ceili((Run.Surfer.RETURN_SECONDS + Run.Surfer.OUTRO_SECONDS) / FRAME))
	_check(copy.boss == null and copy.spell_queue == ["alien"], "Une reprise en plein tir préserve l’OVNI après la victoire.")
	_check("surfer" in copy.powers.victories and not copy._road_loot_unlocked(Run.Surfer.BALL, 60)
		and copy._road_loot_unlocked(Run.Surfer.BALL, 61), "L’ancienne partie conserve le ballon au tour 61.")
	data = bytes_to_var(Snapshot.encode(copy))
	data.erase("powers")
	var road := Snapshot.decode(var_to_bytes(data))
	_check(road != null and "surfer" in road.powers.victories, "Une ancienne sauvegarde juste après Brice débloque le ballon.")
	if road == null:
		return
	road.spells.clear()
	road.objects.clear()
	road.traffic.clear()
	_check(road.store_spell(Run.Surfer.BALL) and road.release_spell(), "Le ballon est utilisable sur la route.")
	_drive(road, 12)
	_check(road.attack_spell != null and road.attack_spell.kind == Run.Surfer.BALL, "Le ballon doit être en vol.")
	_resume(road, 150, "le tir du ballon sur la route")
	_check(road.attack_spell == null and road.spell_queue.is_empty(), "Le tir repris libère sa place.")


func _test_michu() -> void:
	var run := Run.new()
	run.start_level_test(6, 74)
	for i in Run.MICHU_INFRACTIONS + 2:
		run.encounters.record_infraction()
	run.objects.clear()
	run.traffic.clear()
	run.road_z = Run.Road.z_for_lap(8) - 0.05
	run.world_heading = atan(Run.Road.road_slope(run.road_z))
	_resume(run, 3, "la convocation de Michu")
	_check(run.encounters._pending_bosses == [Run.Michu] and run.encounters._infractions == 2, "Michu doit attendre le péage.")
	_resume(run, 900, "le péage avant Michu")
	_check(run.boss is Run.Michu, "Michu doit prendre le relais après la barrière.")
	if not run.boss is Run.Michu:
		return
	_drive(run, ceili(run.boss.entrance_seconds / FRAME) + 1)
	run.continue_boss_dialogue()
	_drive(run, 100)
	_check(not run.boss.attack.is_empty(), "Michu doit avoir commencé son attaque.")
	_resume(run, 300, "le combat contre Michu")
