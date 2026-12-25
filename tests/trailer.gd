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


func _check_shots(trailer: Node) -> void:
	_check(SHOTS.size() == 48 and SHOTS[0].at == 0 and SHOTS[-1].id == "logo" and SHOTS[-1].at == 4472,
		"Le montage démarre à zéro et révèle le logo sur le dernier accord")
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
		if shot.id != "logo":
			var pose := camera.transform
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
	var coach: String = arcade.garage.preview_coach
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
	var trailer = arcade.showcase.trailer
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
		_check(arcade.showcase.trailer == null and not is_instance_valid(player) and credits.is_visible_in_tree()
			and root.gui_get_focus_owner() == button, "Fin automatique et retour au bouton des crédits")
		_check(arcade.screen == arcade.Screen.HOME and arcade.garage.preview_coach == coach, "Bus choisi conservé")

	arcade.get_node("%PanelBack").pressed.emit()
	arcade.get_node("%MoreBack").pressed.emit()
	arcade.get_node("%Primary").pressed.emit()
	arcade._physics_process(0.1)
	arcade._pause()
	var run = arcade.run
	var instant: float = run.time
	var camera: Camera3D = arcade.get_node("Road")._stage.camera
	var pose := camera.transform
	arcade.menu.show_credits()
	button.pressed.emit()
	_check(arcade.showcase.trailer != null and arcade.showcase.trailer.frame == 0, "Relecture depuis la pause")
	if arcade.showcase.trailer != null:
		arcade.showcase.trailer.seek_frame(4200)
		_press_key(KEY_ESCAPE)
		await process_frame
		_check(arcade.showcase.trailer == null and credits.is_visible_in_tree() and root.gui_get_focus_owner() == button,
			"Échap interrompt la bande-annonce et rend le focus aux crédits")
		_check(arcade.screen == arcade.Screen.PAUSED and arcade.run == run and run.time == instant
			and camera.transform == pose and arcade.get_node("Audio").motor.stream_paused,
			"La course, la caméra et le moteur restent en pause")
	arcade.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	for filename: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	if not failed:
		print("Bande-annonce vérifiée sur %d plans et le logo, depuis l’accueil et la pause." % (SHOTS.size() - 1))
	quit(int(failed))
