extends "controls.gd"

const Store := preload("res://ui/cabinet_store.gd")
const CoachStage := preload("res://view/coach_stage.gd")
const Run := preload("res://arcade/run.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const Spider := preload("res://arcade/bosses/spider.gd")


func _hit_alien_with_spring(run: Run, frame: float) -> void:
	run.boss.health = 1
	run.speed = Run.INITIAL_TARGET_SPEED
	run.objects.clear()
	run.bonuses.activate("spring")
	run.spawns.add_object(0.0, 0.35, "ramp")
	for tick in 120:
		if run.phase != "driving":
			break
		run.lane_x = 0.0
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)


func _check_alien_reward(arcade: Node, frame: float) -> void:
	var run: Run = arcade.run
	run.road_z = Run.Road.z_for_lap(Run.ALIEN_BOSS_LAP) - 0.1
	run.speed = Run.INITIAL_TARGET_SPEED
	arcade._physics_process(frame)
	if run.boss == null or run.boss.id != "alien":
		_check(false, "L’Alien arrive au trentième tour.")
		return
	for tick in ceili(run.boss.entrance_seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._continue_boss_dialogue()
	_hit_alien_with_spring(run, frame)
	var options := arcade.get_node("%CabinetOptions")
	_check(options.is_coach_unlocked(Store.ALIEN_LEGACY_REWARD_COACH) and options.is_coach_unlocked(Store.ALIEN_REWARD_COACH),
		"La victoire débloque les deux bus dans le garage de la partie en cours.")
	var reloaded := Store.new(arcade.storage_dir)
	_check(run.phase == "boss_outro" and reloaded.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.ALIEN_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.ALIEN_LEGACY_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.TAXI_REWARD_COACH),
		"Le saut décisif débloque Le Belvédère et le Tramway des Lilas avec leurs présentations.")
	_check(not reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH), "Le Bivouac reste verrouillé après l’Alien.")
	var notice: Label = arcade.get_node("%Notice")
	_check(notice._queue.any(func(entry: Dictionary): return entry.message.contains("Le Belvédère"))
		and notice._queue.any(func(entry: Dictionary): return entry.message.contains("Tramway des Lilas")),
		"La notification de victoire annonce les sixième et septième bus.")
	var road := arcade.get_node("Road")
	var saucers = road._alien_view
	road.render_run(run)
	_check(saucers._boss_ship.visible and not saucers._escape_trail.visible,
		"La soucoupe commence sa montée avant de laisser une traînée.")
	var trail_sample := Alien.ESCAPE_END + 0.6
	for tick in ceili((trail_sample - run._phase_time) / frame):
		run.step(frame, 0.0, false)
	road.render_run(run)
	_check(run.phase == "boss_outro" and not saucers._boss_ship.visible and saucers._escape_trail.visible,
		"La traînée reste visible après la disparition de la soucoupe.")
	for tick in ceili((Alien.OUTRO_SECONDS - trail_sample) / frame) + 1:
		if run.phase != "boss_outro":
			break
		run.step(frame, 0.0, false)
	road.render_run(run)
	_check(run.phase == "driving" and not saucers._escape_trail.visible,
		"La traînée s’éteint au retour à la conduite.")


func _hit_spider_with_boost(run: Run, frame: float) -> void:
	run.boss.health = 1
	run.boss.z = Spider.CONTACT_DISTANCE
	run.boost = 4.2
	run.objects.clear()
	for tick in 12:
		if run.phase != "driving":
			break
		run.lane_x = Spider.BOOST_LANE
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)


func _check_spider_reward(arcade: Node, frame: float) -> void:
	var run: Run = arcade.run
	run.road_z = Run.Road.z_for_lap(Run.SPIDER_BOSS_LAP) - 0.1
	run.speed = Run.INITIAL_TARGET_SPEED
	arcade._physics_process(frame)
	if run.toll == null:
		_check(false, "Le quarantième tour commence par le péage.")
		return
	run.road_z = run.toll.z + Run.Toll.FORK_FROM - 2.0
	run.objects.clear()
	run.traffic.clear()
	for _tick in 600:
		if run.boss != null:
			break
		run.world_heading = atan(Run.Road.road_slope(run.road_z))
		run.step(frame, -1.0 if not run.toll.sides.has(0) else 0.0, false)
	if not run.boss is Spider:
		_check(false, "L’Araignée mécanique arrive au quarantième tour après le péage.")
		return
	for tick in ceili(Spider.ENTRANCE_SECONDS / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._continue_boss_dialogue()
	_hit_spider_with_boost(run, frame)
	var reloaded := Store.new(arcade.storage_dir)
	_check(run.phase == "boss_outro" and reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.SPIDER_REWARD_COACH),
		"Le dernier choc de flanc débloque Le Bivouac et prépare sa présentation à l’accueil.")
	var notice: Label = arcade.get_node("%Notice")
	_check(notice._queue.any(func(entry: Dictionary): return entry.message.contains("Le Bivouac")),
		"La notification de victoire annonce le huitième bus.")
	for tick in ceili(Spider.OUTRO_SECONDS / frame) + 1:
		if run.phase != "boss_outro":
			break
		run.step(frame, 0.0, false)


func check_boss_dialogue(arcade: Node) -> void:
	var frame := 1.0 / 60.0
	var options := arcade.get_node("%CabinetOptions")
	_check(not options.is_coach_unlocked(Store.TAXI_REWARD_COACH), "Le cinquième bus attend une victoire contre le taxi.")
	_tree.root.size = Vector2i(660, 384)
	await _tree.process_frame
	arcade.get_node("%Primary").pressed.emit()
	var run: Run = arcade.run
	run.start(41)
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.1
	arcade._physics_process(frame)
	_check(run.boss != null, "Le taxi arrive à sa borne")
	if run.boss == null:
		return
	for tick in ceili(run.boss.entrance_seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	var dialogue: Control = arcade.get_node("%BossDialogue")
	var hud: Control = arcade.get_node("%HUD")
	_check(run.phase == "boss_dialogue" and dialogue.is_visible_in_tree()
		and dialogue.get_global_rect().end.is_equal_approx(hud.get_global_rect().end - Vector2(23, 75)),
		"Le dialogue apparaît directement en bas à droite")
	var message: Label = dialogue.get_node("Speech/Contents/Message")
	_key(KEY_F, false)
	_check(message.visible_characters < message.text.length(), "Le relâchement laisse le texte se dérouler.")
	_key(KEY_F, true)
	_check(message.visible_characters == message.text.length() and run.phase == "boss_dialogue",
		"Une touche sans action affiche tout le texte et attend un deuxième appui.")
	_key(KEY_F, true, true)
	_key(KEY_F, false)
	_check(run.phase == "boss_dialogue", "La répétition et le relâchement ne valident pas le dialogue.")
	var speech: Control = dialogue.get_node("Speech")
	var portrait: TextureRect = dialogue.get_node("PortraitCard/Portrait")
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 900)]:
		_tree.root.size = window_size
		await _tree.process_frame
		var bounds := hud.get_global_rect()
		var popup := dialogue.get_global_rect()
		_check(bounds.encloses(popup) and popup.end.is_equal_approx(bounds.end - Vector2(23, 75)),
			"Le dialogue reste ancré au coin inférieur droit à %s" % window_size)
		_check(portrait.flip_h and speech.get_global_rect().end.x < portrait.get_global_rect().position.x,
			"La bulle est à gauche du portrait en miroir à %s" % window_size)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(run.phase == "driving" and arcade.screen == arcade.Screen.DRIVING,
		"Échap valide le dialogue et commence le combat sans mettre le jeu en pause.")
	if run.phase == "driving":
		run.boss.health = 1
		run.objects.clear()
		run.spawns.add_object(run.lane_x, 0.8, "boss_bicycle")
		for tick in 50:
			arcade._physics_process(frame)
		_check(run.phase == "boss_outro" and options.is_coach_unlocked(Store.TAXI_REWARD_COACH),
			"Le vélo décisif débloque le cinquième bus.")
		var reloaded := Store.new(arcade.storage_dir)
		_check(reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH) and not reloaded.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
			and not reloaded.is_coach_unlocked(Store.ALIEN_LEGACY_REWARD_COACH)
			and not reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH)
			and reloaded.is_coach_reveal_pending(Store.TAXI_REWARD_COACH),
			"La récompense et sa présentation à l’accueil sont mémorisées dès la victoire.")
	for tick in 360:
		if run.phase != "boss_outro":
			break
		run.step(frame, 0.0, false)
	_check(run.phase == "driving" and arcade.screen == arcade.Screen.DRIVING,
		"La course reprend après le crash sans ouvrir le garage.")
	_check_alien_reward(arcade, frame)
	_check_spider_reward(arcade, frame)
	run.end_run()
	for tick in 272:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	_check(arcade.screen == arcade.Screen.RESULTS, "La fin de course propose le retour à l’accueil.")
	var home: Button = arcade.get_node("%Home")
	var primary: Button = arcade.get_node("%Primary")
	var stage: CoachStage = arcade.get_node("Road")._stage
	var padlock: Node3D = stage.get_node("GaragePadlock")
	var next_coach: Button = arcade.get_node("%Next")
	var previous_coach: Button = arcade.get_node("%Previous")
	var reduced_motion: CheckButton = options.get_node("%ReducedMotion")
	reduced_motion.button_pressed = true
	home.pressed.emit()
	next_coach.pressed.emit()
	primary.pressed.emit()
	_check(arcade.screen == arcade.Screen.HOME and arcade.garage.preview_coach == Store.TAXI_REWARD_COACH,
		"La sélection et le départ attendent la fin de l’animation.")
	var rewards := [Store.TAXI_REWARD_COACH, Store.ALIEN_LEGACY_REWARD_COACH,
		Store.ALIEN_REWARD_COACH, Store.SPIDER_REWARD_COACH]
	for coach_id: String in rewards:
		var body: MeshInstance3D = stage.coach.get_child(0)
		var reloaded := Store.new(arcade.storage_dir)
		_check(stage.coach_id == coach_id and padlock.visible and body.get_active_material(0) == stage._silhouette
			and primary.disabled and next_coach.disabled and reloaded.is_coach_reveal_pending(coach_id),
			"L’accueil présente dans l’ordre le bus %s derrière son cadenas." % coach_id)
		for tick in 150:
			if not arcade.garage.revealing or arcade.garage.preview_coach != coach_id:
				break
			arcade._physics_process(frame)
		_check(not Store.new(arcade.storage_dir).is_coach_reveal_pending(coach_id),
			"La fin de la présentation du bus %s est mémorisée." % coach_id)
	var revealed_body: MeshInstance3D = stage.coach.get_child(0)
	_check(not primary.disabled and not next_coach.disabled and not padlock.visible
		and revealed_body.get_active_material(0) is StandardMaterial3D and options.get_coach() == Store.SPIDER_REWARD_COACH,
		"Le Bivouac retrouve ses couleurs et devient jouable avec les animations réduites.")
	previous_coach.pressed.emit()
	for coach_id: String in [Store.ALIEN_REWARD_COACH, Store.SPIDER_REWARD_COACH]:
		_check(not padlock.visible and not primary.disabled and options.get_coach() == coach_id,
			"Le bus %s est sélectionnable sur l’accueil." % coach_id)
		primary.pressed.emit()
		_check(arcade.screen == arcade.Screen.DRIVING and stage.coach_id == coach_id,
			"Le départ utilise le bus %s." % coach_id)
		arcade.get_node("Audio").finish_run()
		arcade._home()
		_check(not arcade.garage.revealing and not padlock.visible and not primary.disabled,
			"Le retour affiche le bus %s sans relancer la présentation." % coach_id)
		if coach_id == Store.ALIEN_REWARD_COACH:
			next_coach.pressed.emit()


func _enter_debug_combat(arcade: Node, boss_lap: int, frame: float) -> bool:
	var run: Run = arcade.run
	var definition: Script = Run.debug_bosses()[boss_lap]
	var started: bool = arcade.screen == arcade.Screen.DRIVING and run.phase == "boss_intro" \
		and run.boss != null and run.boss.get_script() == definition
	_check(started, "Le boss choisi commence directement par son entrée.")
	if not started:
		return false
	_check(run.debug_boss_lap == boss_lap and run.lap == boss_lap and run.biome == definition.BIOME
		and run.distance == 0.0 and run.score == 0 and run.health == Run.MAX_HEALTH,
		"Le combat de debug commence avec le bon décor et un état neuf.")
	for tick in ceili(run.boss.entrance_seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	var dialogue: Control = arcade.get_node("%BossDialogue")
	_check(run.phase == "boss_dialogue" and dialogue.is_visible_in_tree(), "Le combat de debug présente le dialogue du boss.")
	var portrait_path: String = {
		Run.SPIDER_BOSS_LAP: "res://assets/spider-boss-portrait.png",
		Run.SNOWPLOW_BOSS_LAP: "res://assets/snowplow-boss-portrait.png",
		Run.JACKIE_BOSS_LAP: "res://assets/jackie-boss-portrait.png",
		Run.MICHU_DEBUG_LAP: "res://assets/michu-boss-portrait.png",
	}.get(boss_lap, "")
	if not portrait_path.is_empty():
		var portrait: TextureRect = dialogue.get_node("PortraitCard/Portrait")
		var speaker: Label = dialogue.get_node("Speech/Contents/Name")
		var message: Label = dialogue.get_node("Speech/Contents/Message")
		_check(portrait.texture != null and portrait.texture.resource_path == portrait_path
			and speaker.text == run.boss.speaker and message.text == run.boss.dialogue,
			"Le dialogue affiche le portrait et le monologue de %s." % run.boss.speaker)
	var next_dialogue: Button = dialogue.get_node("Speech/Contents/Continue")
	next_dialogue.pressed.emit()
	if run.phase == "boss_dialogue":
		next_dialogue.pressed.emit()
	_check(run.phase == "driving" and run.boss.active, "Le dialogue débouche sur le combat jouable.")
	return run.phase == "driving"


func _check_debug_result(arcade: Node, title: String, frame: float, seconds: float) -> void:
	var run: Run = arcade.run
	for tick in ceili(seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	_check(run.finished and arcade.screen == arcade.Screen.RESULTS and arcade.get_node("%Title").text == title,
		"Le combat de debug termine sur l’écran de %s." % title.to_lower())
	_check(not arcade.get_node("%Signing").visible, "Les résultats de debug masquent la signature.")
	arcade.get_node("%Initials").text = "DBG"
	arcade.get_node("%SaveScore").pressed.emit()
	var reloaded := Store.new(arcade.storage_dir)
	_check(reloaded.top_scores().is_empty() and reloaded.unlocked_powers.is_empty()
		and not reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and not reloaded.is_coach_unlocked(Store.ALIEN_LEGACY_REWARD_COACH)
		and not reloaded.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and not reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH), "Le mode debug préserve le classement et les récompenses.")


func check_debug_bosses(arcade: Node) -> void:
	var frame := 1.0 / 60.0
	var credits: Control = arcade.get_node("%CreditsPanel")
	var satellite: Button = arcade.get_node("%BossDebug")
	var panel: Control = arcade.get_node("%BossDebugPanel")
	var list: VBoxContainer = arcade.get_node("%BossDebugList")
	_check(not panel.visible and not satellite.is_visible_in_tree(), "L’entrée du mode debug reste dans les crédits.")
	_more_button(arcade, "Credits").pressed.emit()
	_check(satellite.is_visible_in_tree() and satellite.text == "🛰️" and not satellite.accessibility_name.is_empty(),
		"Le satellite est accessible dans les crédits.")
	satellite.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await _tree.process_frame
	_check(panel.is_visible_in_tree() and not credits.visible, "Le satellite ouvre le catalogue des boss au clavier.")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _tree.process_frame
	_check(credits.visible and not panel.visible and _tree.root.gui_get_focus_owner() == satellite,
		"Échap rouvre les crédits en redonnant le focus au satellite.")
	satellite.pressed.emit()
	await _tree.process_frame
	_check(_tree.root.get_visible_rect().encloses(panel.get_global_rect()), "La liste de boss tient dans la fenêtre.")
	var catalog := Run.debug_bosses()
	var laps := catalog.keys()
	_check(catalog.size() == Run.BOSS_SCHEDULE.size() + 1 and catalog.get(Run.MICHU_DEBUG_LAP) == Run.Michu,
		"Michu complète le catalogue sans occuper un tour du calendrier.")
	_check(list.get_child_count() == laps.size(), "Le catalogue contient tous les boss programmés.")
	if list.get_child_count() != laps.size():
		return
	for index in laps.size():
		var definition: Script = catalog[laps[index]]
		var entry: Button = list.get_child(index)
		_check(entry.is_visible_in_tree() and not entry.disabled and entry.text == definition.new().title,
			"Le boss du tour %d peut être sélectionné." % laps[index])
	list.get_child(laps.find(Run.TAXI_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.TAXI_BOSS_LAP, frame):
		return
	var run: Run = arcade.run
	var taxi_outro := run.boss.outro_seconds
	run.boss.health = 1
	run.objects.clear()
	run.spawns.add_object(0.0, 0.8, "boss_bicycle")
	for tick in 50:
		run.lane_x = 0.0
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue la sortie du taxi.")
	_check_debug_result(arcade, "Victoire", frame, taxi_outro)
	arcade.get_node("%Primary").pressed.emit()
	if not _enter_debug_combat(arcade, Run.TAXI_BOSS_LAP, frame):
		return
	run.health = 0.25
	run.damage.hit_boss_projectile()
	_check_debug_result(arcade, "Défaite", frame, Run.OUTRO_SECONDS)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	_check(panel.visible, "Les résultats donnent accès à un autre boss.")
	list.get_child(laps.find(Run.ALIEN_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.ALIEN_BOSS_LAP, frame):
		return
	arcade._physics_process(frame)
	var road := arcade.get_node("Road")
	var canopy := road._alien_view._boss_ship.get_node("Vehicle/Soucoupe_Mesa/Verriere/Canopy") as MeshInstance3D
	var box := canopy.get_aabb()
	var apex := canopy.to_global(box.get_center() + Vector3.UP * box.size.y * 0.5)
	var hud := arcade.get_node("%BossPanel") as Control
	_check(hud.is_visible_in_tree() and road._stage.camera.unproject_position(apex).y > hud.get_global_rect().end.y,
		"La jauge de vie laisse la verrière et le pilote visibles en vol rapproché.")
	var alien_outro := run.boss.outro_seconds
	_hit_alien_with_spring(run, frame)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue la sortie de l’Alien.")
	_check_debug_result(arcade, "Victoire", frame, alien_outro)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.SNOWPLOW_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.SNOWPLOW_BOSS_LAP, frame):
		return
	var snowplow_outro := run.boss.outro_seconds
	run.boss.health = 1
	run.shield_active = true
	run.speed = 40.0
	for tick in 4 * 60:
		if run.phase == "boss_outro":
			break
		run.lane_x = 1.75
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue l’ascension du Chasse-neige.")
	_check_debug_result(arcade, "Victoire", frame, snowplow_outro)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.SPIDER_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.SPIDER_BOSS_LAP, frame):
		return
	_check(run.boss.speaker == run.boss.title, "L’Araignée mécanique se présente elle-même.")
	_hit_spider_with_boost(run, frame)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue la sortie de l’Araignée.")
	_check_debug_result(arcade, "Victoire", frame, Spider.OUTRO_SECONDS)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.JACKIE_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.JACKIE_BOSS_LAP, frame):
		return
	run.health = 0.25
	run.damage.hit_boss_projectile()
	_check_debug_result(arcade, "Défaite", frame, Run.OUTRO_SECONDS)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.MICHU_DEBUG_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.MICHU_DEBUG_LAP, frame):
		return
	run.boss.pass_limiter(run)
	for tick in 90:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	_check(hud.get_node("Display/Header/Count").text.contains("Bouclier 5 s")
		and hud.get_node("Display/Instruction").text == "Évite le jet d’eau",
		"Le compte à rebours du bouclier laisse la consigne d’esquive visible.")
	run.boss.health = 1
	run.time += 6.0
	run.spawns.add_object(run.lane_x, 0.1, "radar", {"lane_count": 1, "speed_limit": 50})
	run.speed = 40.0
	run.step(frame, 0.0, false)
	_check_debug_result(arcade, "Victoire", frame, run.boss.outro_seconds + frame)
	arcade.get_node("%Home").pressed.emit()
	_check(arcade.screen == arcade.Screen.HOME and not panel.visible and run.debug_boss_lap == 0,
		"Le retour à l’accueil quitte le mode debug.")
