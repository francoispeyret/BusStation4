extends SceneTree

const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const FRAME := 1.0 / 60.0

var _failed := false


func _initialize() -> void:
	_test_invalid()
	_test_tricks()
	_test_driving()
	_test_stop()
	_test_bosses()
	_test_surfer_ball()
	_test_michu()
	if not _failed:
		print("Reprise des courses vérifiée en conduite, au quai, au péage et pendant les huit combats.")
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
	return [run.course_seed, run.time, run.distance, run.road_z, run.lane_x, run.world_heading,
		run.speed, run.target_speed, run.health, run.score, run._bonus, run.combo_hundredths,
		run.phase, run._phase_time, run.lap, run.difficulty_percent, run.lighting_time(),
		run.objects, run.traffic, run._traffic.pattern_queue, run.impacts, run.tire_tracks.marks, run.spell_queue, run.spell_progress,
		run.passengers.aboard, run.passengers.entering, run.passengers.boarded, run.alien_ride,
		run._loot_ready_z, run._dodge_progress, run._next_road_item_z, run._recent_patterns, run._random_state,
		run._scenery_state, run._placement_rng.state, run._loot_rng.state, run._traffic._rng.state,
		run._traffic._kind_rng.state, run._pending_bosses, run._infractions, run.michu_lap,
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
	data.erase("_infractions")
	data.erase("_michu_lap")
	data.erase("_dodge_forced")
	data.erase("_recent_patterns")
	data._traffic.erase("pattern_queue")
	var legacy := Snapshot.decode(var_to_bytes(data))
	_check(legacy != null and legacy._infractions == 0 and legacy.michu_lap == 0, "Reprise avant Michu")
	_check(legacy != null and legacy._recent_patterns.is_empty() and legacy._traffic.pattern_queue.is_empty()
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


func _test_tricks() -> void:
	var run := Run.new()
	run.start(23)
	run.speed = 90.0
	run._take_off()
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
	_check(run.spin_axis == Vector3.LEFT and run._queued_spin == Vector3.BACK, "Un tonneau doit suivre le salto")
	_resume(run, 90, "un enchaînement aérien")


func _test_driving() -> void:
	var run := Run.new()
	run.start(23)
	run.objects.clear()
	run._traffic.pattern_queue.clear()
	run._traffic.plan_pattern_vehicle(-1.0, 108.0, -1)
	_resume(run, 120, "la programmation d’un véhicule à contresens")
	run.start_level_test(34, 0xfedcba98)
	run._traffic.add_vehicle("delivery_van", 1, -1.0, 62.0)
	run._add_object(0.0, 1.0, "ticket")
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
	run._add_object(0.0, 1.0, "broken_car")
	run._add_object(0.0, 1.0, "duck")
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


func _test_stop() -> void:
	var run := Run.new()
	run.start(34)
	run.road_z = Run.Road.stop_z(1) - 62.0
	run.world_heading = atan(Run.road_slope(run.road_z))
	run.step(FRAME, 0.0, true)
	_drive(run, 30)
	_check(run.phase == "pulling_in", "Le bus doit être en approche.")
	_resume(run, ceili((run._service_duration - run._phase_time) / FRAME) + 32, "la manœuvre vers le quai")
	_check(run.phase == "boarding" and run.passengers.boarded > 0.0, "Un passager doit être en train de monter.")
	_resume(run, 420, "l’embarquement")
	_check(run.served_stop_lap == 1 and run.phase == "driving", "Le bus doit avoir repris la route.")


func _test_bosses() -> void:
	for lap: int in Run.BOSS_SCHEDULE:
		var run := Run.new()
		run.start_level_test(lap - 1, 41)
		if lap == Run.SPIDER_BOSS_LAP:
			run.road_z = run.toll.z + Run.Toll.OPEN_AT
			run.world_heading = atan(Run.road_slope(run.road_z))
			_drive(run, 6)
			_check(run._pending_bosses == [Run.Spider] and not run.toll.sides.is_empty(),
				"Le péage doit retenir le boss après le choix de voie.")
			_resume(run, 320, "l’ouverture de la barrière")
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
		if lap == Run.TAXI_BOSS_LAP:
			run.boss.health = 1
			run.boss.invulnerability = 0.0
			run.boss._take_hit(run, 0.0)
			_drive(run, 30)
			_check(run.phase == "boss_outro", "Le taxi doit être en train de quitter la route.")
			_resume(run, 300, "l’effondrement de la façade")


func _test_surfer_ball() -> void:
	var run := Run.new()
	run.start_level_test(Run.SURFER_BOSS_LAP - 1, 41)
	_drive(run, ceili(Run.Surfer.ENTRANCE_SECONDS / FRAME) + 1)
	run.continue_boss_dialogue()
	run.objects.clear()
	run._add_object(run.lane_x, 0.45, Run.Surfer.BALL)
	# Sauvegarde antérieure au renvoi manuel, avec un ballon déjà sur la route.
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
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


func _test_michu() -> void:
	var run := Run.new()
	run.start_level_test(6, 74)
	for i in Run.MICHU_INFRACTIONS + 2:
		run._record_infraction()
	run.objects.clear()
	run.traffic.clear()
	run.road_z = Run.Road.z_for_lap(8) - 0.05
	run.world_heading = atan(Run.Road.road_slope(run.road_z))
	_resume(run, 3, "la convocation de Michu")
	_check(run._pending_bosses == [Run.Michu] and run._infractions == 2, "Michu doit attendre le péage.")
	_resume(run, 900, "le péage avant Michu")
	_check(run.boss is Run.Michu, "Michu doit prendre le relais après la barrière.")
	if not run.boss is Run.Michu:
		return
	_drive(run, ceili(run.boss.entrance_seconds / FRAME) + 1)
	run.continue_boss_dialogue()
	_drive(run, 100)
	_check(not run.boss.attack.is_empty(), "Michu doit avoir commencé son attaque.")
	_resume(run, 300, "le combat contre Michu")
