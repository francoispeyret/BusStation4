extends SceneTree

const SHOTS := preload("res://view/trailer_shots.gd").SHOTS
const FRAMES := 79 * 60

var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr("ÉCHEC — " + message)
		failed = true


func _press_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _check_garage(trailer: Node, cut: int, end: int) -> void:
	var garage = trailer._garage
	var workshop = garage._workshop
	var focus := root.gui_get_focus_owner()
	_check(trailer._garage_view.gui_disable_input and workshop.profile == garage
		and trailer._image.texture == trailer._garage_view.get_texture() and trailer._image.material == null,
		"Atelier de démonstration isolé et sans recadrage")
	trailer.seek_frame(cut + 34)
	_check(workshop._highlighted == 1 and not workshop._tree.visible, "Sélection du moteur")
	trailer.seek_frame(end - 1)
	_check(workshop._tree.visible and workshop._station == 1 and workshop._tree._branch[0] == "speed"
		and workshop._tree.modulate.a == 1.0, "Ouverture de la branche Vitesse de pointe")
	_check(root.gui_get_focus_owner() == focus, "Le garage ne capture pas le clavier")


func _check_action(trailer: Node, shot: Dictionary) -> void:
	var run = trailer._shot.run
	var road = trailer.road
	if shot.id == "coop":
		trailer.seek_frame(shot.at + 204)
		_check(road._partner != null and road._partner != run and road._partner_stage.coach_id == "lagon"
			and road._partner.jump_height > 0.0 and run.jump_height > 0.0
			and road._driver_label.visible and road._partner_label.visible, "Saut simultané de J1 et J2")
	else:
		_check(road._partner == null and road._stage.companion == null, "Retour à un seul bus après la coop")
	if shot.id == "ultra_fennec":
		trailer.seek_frame(shot.at + 60)
		_check(run.active_spell == shot.id and run.epic.get("kind") == shot.id, "Cyclone du Fennec")
	if shot.id == "ultra_eagle":
		trailer.seek_frame(shot.at + 60)
		var lead = run.attack_spell
		_check(run.active_spell == shot.id and lead != null and lead.left_wing != null
			and lead.right_wing != null, "Vol des trois aigles")


func _check_shots(trailer: Node) -> void:
	_check(SHOTS[0].at == 0 and SHOTS[-1].id == "logo" and SHOTS[-1].at == 4472,
		"Le montage démarre à zéro et révèle le logo sur le dernier accord")
	var ids := SHOTS.map(func(shot): return shot.id)
	for id in ["garage", "coop", "ultra_fennec", "ultra_eagle"]:
		_check(ids.count(id) == 1, "Présence du plan %s" % id)
	var camera: Camera3D = trailer.road._stage.camera
	for i in SHOTS.size():
		var shot: Dictionary = SHOTS[i]
		var end: int = SHOTS[i + 1].at if i + 1 < SHOTS.size() else FRAMES
		_check(shot.at < end, "Durée positive du plan %s" % shot.id)
		trailer._prepare_cuts(1.0 / 60.0)
		trailer.seek_frame(shot.at)
		_check(trailer.frame == shot.at and camera.transform.is_finite(), "Coupe vers %s" % shot.id)
		if shot.has("bus"):
			_check(trailer.road._stage.coach_id == shot.bus, "Bus du plan %s" % shot.id)
		if shot.id == "garage":
			_check_garage(trailer, shot.at, end)
		elif shot.id != "logo":
			_check(trailer._image.texture == trailer._viewport.get_texture()
				and trailer._image.material != null, "Rendu 3D du plan %s" % shot.id)
			var pose := camera.transform
			_check_action(trailer, shot)
			trailer.seek_frame(end - 1)
			_check(not pose.is_equal_approx(camera.transform), "Travelling du plan %s" % shot.id)
	trailer.seek_frame(FRAMES - 1)
	_check(trailer.frame == FRAMES - 1 and trailer._image.material.get_shader_parameter(&"fade") == 0.0,
		"La dernière image est noire après le fondu")
	trailer.seek_frame(FRAMES)


func _test() -> void:
	var temp := OS.get_temp_dir().path_join("bs4-trailer-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	var arcade = load("res://arcade.tscn").instantiate()
	arcade.storage_dir = temp
	root.add_child(arcade)
	arcade.set_physics_process(false)
	arcade.get_node("%Next").pressed.emit()
	var coach: String = arcade._preview_coach
	var button: Button = arcade.get_node("%TrailerButton")
	var credits: Control = arcade.get_node("%CreditsPanel")
	arcade.get_node("%More").pressed.emit()
	arcade.get_node("%Credits").pressed.emit()
	await process_frame
	_check(button.is_visible_in_tree() and not button.disabled and button.text.contains("🎥"),
		"La bande-annonce est accessible depuis les crédits")
	_check(credits.get_global_rect().grow(0.1).encloses(button.get_global_rect())
		and not button.get_global_rect().intersects(arcade.get_node("%CreditsAuthor").get_global_rect()),
		"Le bouton tient à côté de la signature")
	_press_key(KEY_DOWN)
	_check(root.gui_get_focus_owner() == button, "Accès au bouton depuis Retour avec la flèche bas")
	_press_key(KEY_ENTER)
	var trailer = arcade._trailer
	_check(trailer != null and not arcade.get_node("%Menu").visible, "Lecture en plein écran")
	if trailer != null:
		# Le test avance les plans à la main, indépendamment de la cadence de rendu.
		trailer.set_process(false)
		var player: AudioStreamPlayer = trailer.player
		await process_frame
		_check(is_equal_approx(trailer._image.size.aspect(), 16.0 / 9.0), "Cadrage 16:9")
		var music := player.stream as AudioStreamOggVorbis
		_check(player.playing and music != null and not music.loop
			and is_equal_approx(music.get_length(), 79.0), "Musique de 79 s sans boucle")
		_check(player.bus == &"BossMusic", "La musique suit le volume choisi")
		_check_shots(trailer)
		await process_frame
		_check(arcade._trailer == null and not is_instance_valid(player) and credits.is_visible_in_tree()
			and root.gui_get_focus_owner() == button, "Fin automatique et retour au bouton des crédits")
		_check(arcade.screen == arcade.Screen.HOME and arcade._preview_coach == coach, "Bus choisi conservé")

	arcade.get_node("%PanelBack").pressed.emit()
	arcade.get_node("%MoreBack").pressed.emit()
	arcade.get_node("%Primary").pressed.emit()
	arcade._physics_process(0.1)
	arcade._pause()
	var run = arcade.run
	var instant: float = run.time
	var camera: Camera3D = arcade.get_node("Road")._stage.camera
	var pose := camera.transform
	arcade._show_credits()
	button.pressed.emit()
	_check(arcade._trailer != null and arcade._trailer.frame == 0, "Relecture depuis la pause")
	if arcade._trailer != null:
		arcade._trailer.seek_frame(600)
		_check(arcade._trailer._garage._workshop._tree.visible, "Accès direct au moteur pendant la pause")
		arcade._trailer.seek_frame(4200)
		_press_key(KEY_ESCAPE)
		await process_frame
		_check(arcade._trailer == null and credits.is_visible_in_tree() and root.gui_get_focus_owner() == button,
			"Échap interrompt la bande-annonce et rend le focus aux crédits")
		_check(arcade.screen == arcade.Screen.PAUSED and arcade.run == run and run.time == instant
			and camera.transform == pose and arcade.get_node("Audio").motor.stream_paused,
			"La course, la caméra et le moteur restent en pause")
	arcade.queue_free()
	await create_timer(0.35).timeout
	for filename: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	if not failed:
		print("Bande-annonce vérifiée sur %d plans et le logo, depuis l’accueil et la pause." % (SHOTS.size() - 1))
	quit(int(failed))
