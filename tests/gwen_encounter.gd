extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Gwen := preload("res://arcade/bosses/gwen.gd")
const GwenModel := preload("res://view/gwen_model.gd")
const GwenView := preload("res://view/gwen_view.gd")
const ArcadeAudio := preload("res://audio/arcade_audio.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false
var _events: Array[String] = []


func _initialize() -> void:
	await process_frame
	_test_truck_width()
	_test_animation()
	_test_lap_transition()
	_test_arrival_and_trees()
	_test_supply_mix()
	_test_saw(false)
	_test_saw(true)
	_test_saw_with_full_queue()
	_test_coop()
	_test_victory()
	_test_forest_exit(false)
	_test_forest_exit(true)
	await _test_audio()
	if not _failed:
		print("Gwen vérifiée au tour 70 : trois voies, coupe, balayages, chute de la scie, bonus et crash.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _at_boss() -> Run:
	_events.clear()
	var run := Run.new()
	run.event_happened.connect(func(kind: String, _points: int): _events.append(kind))
	run.start_level_test(69, 39)
	return run


func _step(run: Run, duration: float, lane := 0.0) -> void:
	for index in ceili(duration / FRAME):
		run.lane_x = lane
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(FRAME, 0.0, false)


func _start_combat(run: Run) -> void:
	_step(run, run.boss.entrance_seconds + FRAME)
	run.continue_boss_dialogue()


func _objects_of(run: Run, kind: String) -> Array[Dictionary]:
	return run.objects.filter(func(object): return object.type == kind)


func _test_truck_width() -> void:
	var truck := GwenModel.new()
	root.add_child(truck)
	var boss := _at_boss().boss as Gwen
	truck.animate(boss, Vector3.ZERO, 0.0, 0.0, 0.0, false)
	for chassis: Node3D in [truck._front, truck._trailer]:
		var tracks := chassis.find_children("Train_*", "Node3D")
		_check(tracks.size() == 2, "Deux trains par châssis.")
		for train: Node3D in tracks:
			var width := truck._tracks.mesh.get_aabb().size.x
			_check(is_equal_approx(2.0 * absf(train.position.x) + width, 3.0 * Run.LANE_WIDTH),
				"Chaque châssis couvre exactement trois voies.")
	_check(truck._tracks.instance_count == 36 and truck._rollers.size() == 20,
		"Chaque chenille conserve 36 patins et cinq galets.")
	for i in Gwen.LOG_SLOTS.size():
		var log := truck.stowed_log(i)
		_check(log.get_parent().position.is_equal_approx(Gwen.LOG_SLOTS[i]) and log.visible
			and absf(log.mesh.get_aabb().size.z - Gwen.LOG_SIZE.z * Gwen.STOWED_LOG_SCALE.z) < 0.02,
			"Chaque billon est attaché au bon emplacement de la remorque.")
	truck.free()


func _test_animation() -> void:
	var run := _at_boss()
	var boss := run.boss as Gwen
	var actor := GwenView.new()
	var camera := Camera3D.new()
	root.add_child(actor)
	root.add_child(camera)
	var truck := actor._machine
	var arm := truck._arm
	var blade := arm._blade
	_start_combat(run)
	actor.render_boss(run, boss, camera, false)
	var guard := blade.global_transform
	var wheel := truck._rollers[0].basis
	actor.render_boss(run, boss, camera, false)
	_check(guard.is_equal_approx(blade.global_transform) and wheel.is_equal_approx(truck._rollers[0].basis),
		"Une image rejouée en pause ne déplace ni la scie ni les galets.")
	_step(run, FRAME)
	actor.render_boss(run, boss, camera, false)
	_check(not wheel.is_equal_approx(truck._rollers[0].basis) and not guard.basis.is_equal_approx(blade.global_basis),
		"La rotation des galets et de la lame suit la course.")
	var cut := false
	var sweep := false
	for i in 420:
		_step(run, FRAME)
		actor.render_boss(run, boss, camera, false)
		var center := truck.to_local(blade.global_position)
		_check(center.distance_to(truck.saw_point) < 0.001, "Le moyeu reste solidaire du bras télescopique.")
		var ram := arm._cylinder.global_position.direction_to(arm._rod.global_position)
		_check(arm._cylinder.global_basis.y.normalized().dot(ram) > 0.999
			and arm._rod.global_basis.y.normalized().dot(ram) < -0.999,
			"Les deux parties du vérin restent alignées sur leurs attaches.")
		if boss.arm == Gwen.Arm.CUT:
			cut = true
			_check(absf(blade.global_basis.x.normalized().y) > 0.98, "La scie coupe à plat.")
		elif boss.arm == Gwen.Arm.SWEEP:
			sweep = true
			var target := boss.saw_target
			var contact := actor.road_pose(run.road_z, target.x, target.z - run.road_z, target.y, camera)
			var radius := blade.global_basis.y.length() * blade.mesh.get_aabb().size.y * 0.5
			_check(blade.global_position.distance_to(contact.origin) < 0.001 and absf(radius - Gwen.SAW_RADIUS) < 0.001,
				"Le disque coïncide avec le contact de la simulation.")
		if actor._loose_saw.visible:
			break
	_check(cut and sweep and not blade.visible and actor._loose_saw.visible,
		"Après la coupe et le balayage, la lame passe du poignet à la trajectoire de chute.")
	_step(run, Gwen.STUN_SECONDS)
	actor.render_boss(run, boss, camera, true)
	var still := blade.basis
	_step(run, FRAME)
	actor.render_boss(run, boss, camera, true)
	_check(blade.visible and not actor._loose_saw.visible and still.is_equal_approx(blade.basis),
		"La lame revient en garde sans rotation en animations réduites.")
	boss.receive_attack_spell(run, run, Gwen.EAGLE, 0)
	actor.render_boss(run, boss, camera, false)
	var top := truck.stowed_log(boss.max_health - 1)
	_check(not top.visible and actor._logs.size() == 1 and actor._logs[0].mesh == top.mesh
		and actor._logs[0].global_transform.is_equal_approx(top.global_transform),
		"Le premier billon part du sommet de la pile, même en virage.")
	_step(run, Gwen.LOG_DROP_SECONDS)
	actor.render_boss(run, boss, camera, false)
	var log := actor._logs[0]
	_check((log.scale * log.mesh.get_aabb().size).is_equal_approx(Gwen.LOG_SIZE)
		and not truck._straps[0].visible and not truck._straps[1].visible,
		"Les sangles sont libérées et le billon au sol a le gabarit de l’obstacle.")
	actor.free()
	camera.free()


func _test_lap_transition() -> void:
	var run := Run.new()
	run.start_level_test(68, 41)
	run.road_z = Run.Road.z_for_lap(70) - 0.05
	_step(run, FRAME)
	_check(run.boss is Gwen and run.phase == "boss_intro" and run.objects.is_empty(),
		"Franchir la borne 70 ne génère pas de ravitaillement depuis le départ.")
	if not run.boss is Gwen:
		return
	_start_combat(run)
	_check(not run.objects.is_empty() and run.objects.all(func(item): return item.z > 0 and item.z <= Gwen.ROAD_LOOKAHEAD),
		"Les objets de Gwen apparaissent devant le bus après le dialogue.")


func _test_arrival_and_trees() -> void:
	var run := _at_boss()
	var boss := run.boss as Gwen
	_check(run.lap == 70 and run.biome == Gwen.BIOME and boss != null and _events.count("boss_started") == 1,
		"Le départ normal au tour 70 lance Gwen en Forêt.")
	if boss == null:
		return
	var initial_z := boss.z
	_step(run, boss.entrance_seconds + FRAME)
	_check(run.phase == "boss_dialogue" and initial_z > 100.0 and is_equal_approx(boss.z, Gwen.FOLLOW_DISTANCE)
		and boss.dialogue == "Hey ! Reste pas là ! Je suis en pleine intervention !", "L'approche se termine sur le dialogue prévu.")
	var paused_at := run.time
	_step(run, 0.25)
	_check(run.time == paused_at and _events.count("gwen_cutting") == 0, "Le dialogue suspend les attaques.")
	run.continue_boss_dialogue()
	var kinds: Array[String] = []
	for index in 330:
		_step(run, FRAME, 1.0)
		for object in run.objects:
			if object.type not in kinds:
				kinds.append(object.type)
	var firs := _objects_of(run, "fallen_fir")
	var eagles := _objects_of(run, Gwen.EAGLE)
	_check(_events.count("gwen_cutting") == 1 and _events.count("gwen_tree_fall") == 1 and firs.size() == 1,
		"Le bras coupe un sapin du décor et le fait tomber sur la chaussée.")
	if not firs.is_empty():
		var fir := firs.front() as Dictionary
		_check(is_equal_approx(fir.footprint.y * 2.0, 2.0 * Run.LANE_WIDTH) and is_equal_approx(absf(fir.yaw), PI * 0.5),
			"Le sapin couché couvre exactement deux voies.")
		_check(eagles.size() == 1 and absf(eagles[0].z - fir.z) <= 12.5,
			"Un aigle apparaît à proximité de chaque sapin abattu.")
	_step(run, 4.0, -1.0)
	for object in run.objects:
		if object.type not in kinds:
			kinds.append(object.type)
	_check("ramp" in kinds and kinds.all(func(kind): return kind in Gwen.SUPPLIES or kind in [Gwen.EAGLE, "ramp", "fallen_fir"]),
		"Les secours, les tremplins et les objets de Gwen sont les seuls objets générés.")


func _test_supply_mix() -> void:
	var run := _at_boss()
	_start_combat(run)
	var counts := {}
	var total := 0
	for index in 250:
		run.objects.clear()
		run.road_z += Gwen.ROAD_LOOKAHEAD
		run.boss.fill_road(run)
		for object in run.objects:
			if object.type in Gwen.SUPPLIES:
				counts[object.type] = int(counts.get(object.type, 0)) + 1
				total += 1
	_check(total > 700, "Le tirage est vérifié sur plusieurs centaines de bonus.")
	for kind in Gwen.SUPPLIES:
		var share := float(counts.get(kind, 0)) / maxf(total, 1)
		_check(absf(share - float(Gwen.SUPPLIES[kind]) / 100.0) < 0.045,
			"La fréquence de %s correspond au tirage pondéré." % kind)


func _test_saw(wait_for_guard: bool) -> void:
	var run := _at_boss()
	_start_combat(run)
	run.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	var boss := run.boss as Gwen
	boss._tree_next = false
	_step(run, 1.13)
	_check(boss.arm == Gwen.Arm.AIM and boss.attack_target_lanes.size() == 2,
		"Le balayage solo annonce deux voies adjacentes.")
	for index in ceili((Gwen.AIM_SECONDS + Gwen.SWEEP_SECONDS) / FRAME):
		_step(run, FRAME)
		if boss.arm == Gwen.Arm.STUNNED:
			break
	_check(boss.arm == Gwen.Arm.STUNNED and run.health == 2.5 and _events.count("gwen_saw_hit") == 1,
		"Au premier contact la scie retire un demi-cœur et interrompt le balayage.")
	_check(not run.release_spell() and not boss.loose_saw.has("origin"),
		"Le joueur attend la chute avant de recevoir la scie.")
	_step(run, Gwen.SAW_RELEASE_SECONDS + FRAME)
	_check(boss.loose_saw.has("origin"), "La scie se détache à la fin du mouvement vers l'avant du camion.")
	if boss.loose_saw.has("origin"):
		var drop := boss.loose_saw.duplicate()
		var origin: Vector3 = drop.origin
		_check(origin.z > run.road_z + boss.z + 4.0, "La trajectoire part du nez du camion.")
		drop.age = Gwen.SAW_RELEASE_SECONDS + Gwen.SAW_FALL_SECONDS * 0.40
		var raised := Gwen.saw_drop_pose(drop)
		drop.age = Gwen.SAW_RELEASE_SECONDS + Gwen.SAW_FALL_SECONDS
		var landed := Gwen.saw_drop_pose(drop)
		_check(raised.y > origin.y + 2.0 and landed.y < 0.2 and landed.z < raised.z,
			"La scie monte en cloche avant de retomber à plat devant le joueur.")
	_step(run, Gwen.SAW_FALL_SECONDS)
	_check(boss.loose_saw.is_empty() and _events.count(Gwen.SAW) == 1 and run.spell_queue == [Gwen.SAW],
		"La fin de la chute ajoute la scie à la file du joueur touché.")
	if wait_for_guard:
		_step(run, boss._arm_remaining - 0.12)
		_check(boss.arm == Gwen.Arm.STUNNED, "Le bras reste replié jusqu'à la fin des quatre secondes.")
		_step(run, boss._arm_remaining + FRAME)
		_check(boss.arm == Gwen.Arm.READY, "Le bras regagne sa position de garde après quatre secondes.")
		boss._arm_remaining = 3.0
	_check(run.release_spell() and not run.release_spell(), "La commande Pouvoir lance exactement la scie gagnée.")
	for index in ceili(Run.AttackSpell.SAW_SECONDS / FRAME) + 1:
		_step(run, FRAME)
		if run.attack_spell == null:
			break
	if wait_for_guard:
		_check(boss.health == boss.max_health and _events.count("gwen_saw_blocked") == 1 and boss.drops.is_empty(),
			"En garde, le bras dévie la scie et protège la cabine.")
	else:
		_check(boss.health == boss.max_health - 1 and boss.drops.size() == 1, "La scie atteint la cabine exposée et déloge un tronc.")
		if not boss.drops.is_empty():
			var drop := boss.drops[0]
			var landing := drop.duplicate()
			landing.age = Gwen.LOG_DROP_SECONDS + 0.09
			_check(Gwen.log_pose(landing).y > 0.0, "Le tronc rebondit après son premier contact avec la route.")
		_step(run, Gwen.LOG_SECONDS)
		var logs := _objects_of(run, "tree_trunk")
		_check(logs.size() == 1 and logs[0].get("footprint") == Vector2(Gwen.LOG_SIZE.x, Gwen.LOG_SIZE.z) * 0.5
			and is_equal_approx(logs[0].get("contact_height", 0.0), Gwen.LOG_SIZE.y),
			"Le tronc déposé conserve son gabarit et reste un obstacle après le rebond.")


func _test_saw_with_full_queue() -> void:
	var run := _at_boss()
	_start_combat(run)
	var boss := run.boss as Gwen
	run.spell_queue.assign(["snowflake", "balloon", Gwen.EAGLE])
	boss.loose_saw = {"age": Gwen.SAW_RELEASE_SECONDS + Gwen.SAW_FALL_SECONDS - FRAME * 0.5,
		"origin": Vector3(0, 7, run.road_z + 20), "to_lane": run.lane_x,
		"to_z": run.road_z + 1.0, "player": run.player_index}
	_step(run, FRAME)
	var saws := _objects_of(run, Gwen.SAW)
	_check(saws.size() == 1 and run.spell_queue == ["snowflake", "balloon", Gwen.EAGLE],
		"Une file pleine laisse la scie à ramasser sur la route et préserve son ordre.")
	if not saws.is_empty():
		run.spell_queue.pop_back()
		saws[0].z = 0.4
		_step(run, FRAME)
		_check(run.spell_queue == ["snowflake", "balloon", Gwen.SAW],
			"Une place libre permet de ramasser la scie tombée.")


func _test_coop() -> void:
	var race := Coop.new()
	race.start(39)
	var first := race.players[0]
	var second := race.players[1]
	first.start_level_test(69, 39)
	var boss := first.boss as Gwen
	for index in ceili(boss.entrance_seconds / FRAME) + 1:
		race.step(FRAME, NEUTRAL)
	race.continue_boss_dialogue()
	for player in race.players:
		player.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	boss._tree_next = false
	for index in 70:
		race.step(FRAME, NEUTRAL)
	_check(boss.attack_target_lanes.size() == 3 and boss.attack_warning > 0.0,
		"Le balayage en coop couvre trois voies.")
	first.spell_queue.append("balloon")
	first.release_spell()
	for index in 135:
		var lane := boss.target_lane
		if boss.arm == Gwen.Arm.AIM or boss.arm == Gwen.Arm.SWEEP:
			second.lane_x = lane
			first.lane_x = lane
		race.step(FRAME, NEUTRAL)
		if boss.arm == Gwen.Arm.STUNNED:
			break
	_check(is_equal_approx(first.health, Run.MAX_HEALTH) and is_equal_approx(second.health, Run.MAX_HEALTH - 0.50),
		"Le balayage ignore le bus en saut et touche uniquement le bus au sol.")
	for index in ceili((Gwen.SAW_RELEASE_SECONDS + Gwen.SAW_FALL_SECONDS) / FRAME) + 1:
		race.step(FRAME, NEUTRAL)
	_check(Gwen.SAW not in first.spell_queue and second.spell_queue == [Gwen.SAW]
		and second.release_spell() and second.attack_spell != null,
		"Seul le joueur touché ajoute la scie à sa file et la lance dans le monde partagé.")


func _test_victory() -> void:
	var run := _at_boss()
	_start_combat(run)
	var boss := run.boss as Gwen
	var health := boss.health
	run.target_speed = 0.0
	boss._arm_remaining = 45.0
	for index in health:
		run.spawns.add_object(0.0, 0.7, Gwen.EAGLE)
		_step(run, FRAME)
		_check(run.spell_queue == [Gwen.EAGLE] and run.attack_spell == null and run.release_spell(),
			"L’aigle ramassé attend la commande Pouvoir.")
		_step(run, 1.16)
		_check(boss.health == health - index - 1, "Chaque aigle atteint la cabine même quand le bras la garde.")
		if boss.active:
			_step(run, Gwen.LOG_SECONDS)
	_check(_events.count(Gwen.EAGLE) == health and _events.count("gwen_eagle_hit") == health
		and run.phase == "boss_outro" and boss.drops.size() == 1,
		"Le dernier aigle déclenche la victoire et fait tomber le dernier tronc.")
	_step(run, Gwen.CRASH_AT + 0.15)
	_check(_events.count("gwen_crash") == 1 and boss.crash_progress > 0.0
		and absf(boss.lane) * Run.LANE_WIDTH > run.drivable_half_width, "Gwen quitte la route et s'écrase en Forêt.")
	_step(run, boss.outro_seconds)
	_check(_events.count("gwen_crash") == 1 and run.phase == "driving" and run.boss == null,
		"La course reprend après l'unique crash.")


func _test_forest_exit(coop: bool) -> void:
	var race := Coop.new()
	var run: Run
	var side := -1.0 if coop else 1.0
	if coop:
		race.start(39)
		run = race.players[0]
		run.start_level_test(69, 39)
		for index in ceili(run.boss.entrance_seconds / FRAME) + 1:
			race.step(FRAME, NEUTRAL)
		race.continue_boss_dialogue()
	else:
		run = _at_boss()
		_start_combat(run)
	var boss := run.boss as Gwen
	for tree in boss.trees:
		if signf(tree.lane) == side:
			boss._target_tree = tree
			break
	# Victoire alors que le sapin de la dernière attaque penche vers le bus.
	boss._target_tree.fall = 0.35
	boss.health = 1
	boss.receive_attack_spell(run, run, Gwen.EAGLE, 0)
	var actor := GwenView.new()
	var camera := Camera3D.new()
	root.add_child(actor)
	root.add_child(camera)
	var previous := 0.0
	var rolling := true
	var clear := true
	var fallen := 0
	for i in ceili(boss.outro_seconds / FRAME) + 2:
		if coop:
			race.step(FRAME, NEUTRAL)
		else:
			_step(run, FRAME)
		actor.render_boss(run, boss, camera, coop)
		var offset := boss.lane * side * Run.LANE_WIDTH
		if boss.exit_progress * boss.outro_seconds > Gwen.CRASH_AT and boss.exit_progress < 1.0:
			rolling = rolling and offset > previous
		previous = offset
		fallen = 0
		for id in actor._falls:
			var trunk: MeshInstance3D = actor._forest[id].get_node("Fir")
			var up := trunk.global_basis.y.normalized()
			if up.x * side > 0.5:
				fallen += 1
			var bounds := trunk.mesh.get_aabb()
			for corner in 8:
				var p := trunk.global_transform * bounds.get_endpoint(corner)
				var edge := (p.x - Run.road_x(run.road_z - p.z)) * side
				clear = clear and edge > run.road_half_width
	_check(rolling and previous > 60.0 and not actor._machine.visible,
		"L'abatteuse poursuit sa course en forêt jusqu'à sortir du cadre.")
	_check(fallen >= Gwen.EXIT_TREES.size() and clear and boss._target_tree.landed,
		"Tous les sapins de la sortie basculent vers le sous-bois sans toucher la chaussée.")
	# Un motif de forêt peut déjà placer un sapin plus loin. Les arbres
	# abattus par Gwen ont une empreinte propre et doivent tous disparaître.
	for fir in _objects_of(run, "fallen_fir"):
		_check(not fir.has("footprint") and fir.z > 40.0, "Aucun sapin du combat ne subsiste à la reprise")
	_check(run.boss == null and run.phase == "driving", "La course reprend en solo et en coop.")
	actor.free()
	camera.free()


func _test_audio() -> void:
	var audio := ArcadeAudio.new()
	root.add_child(audio)
	audio.start_run()
	audio.effect("boss_started", Gwen.ID)
	var music := audio.boss_music.stream as AudioStreamWAV
	_check(music != null and music.loop_mode == AudioStreamWAV.LOOP_FORWARD and music.get_length() > 25.0,
		"La musique de Gwen boucle pendant le combat.")
	_check(audio._samples[Gwen.EAGLE] == audio._samples["spell_stored"]
		and audio._samples["spell_gwen_eagle"] != audio._samples["gwen_eagle_hit"],
		"L’aigle est stocké avec le signal de la file et le son de vol se distingue du cri à l’impact.")
	audio.effect("gwen_crash", Gwen.ID)
	_check(not audio.boss_music.playing and audio.cue.stream == audio._samples["gwen_crash"],
		"La musique laisse place au bruit du crash.")
	audio.finish_run()
	audio.cue.stop()
	audio.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
