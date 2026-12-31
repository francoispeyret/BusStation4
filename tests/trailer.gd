extends SceneTree

const Edit := preload("res://view/trailer_shots.gd")
const Road := preload("res://arcade/road.gd")
const SHOTS := Edit.SHOTS
const FRAMES := Edit.FRAMES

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


func _check_driving(trailer: Node, shot: Dictionary, end: int) -> void:
	var run = trailer._shot.run
	var drifts := 0
	var dodging := false
	var left := false
	var right := false
	_check(not run.guidance_enabled, "Direction manuelle sur %s" % shot.id)
	# Échantillonner aussi les trajectoires lorsque le lecteur saute des images.
	for frame in range(shot.at, end, 5):
		trailer.seek_frame(frame)
		if run.dodging and not dodging:
			drifts += 1
		dodging = run.dodging
		if not dodging and run.jump_height == 0.0:
			left = left or run.steer < -0.15
			right = right or run.steer > 0.15
		if shot.id == "airstyle" and frame == shot.at + 200:
			_check(run.airstyle_count == 3, "Les trois figures se suivent sur la neige")
	_check(left and right and drifts == int(shot.id == "slalom"), "Virages au volant sur %s" % shot.id)


func _check_shots(trailer: Node) -> void:
	_check(SHOTS.size() == 25 and SHOTS[0].at == 0 and SHOTS[-2].id == "whale"
		and SHOTS[-1].id == "logo" and SHOTS[-1].at == 2952,
		"Le montage démarre à zéro et révèle le logo après la baleine")
	var camera: Camera3D = trailer.road._stage.camera
	for i in SHOTS.size():
		var shot: Dictionary = SHOTS[i]
		var end: int = SHOTS[i + 1].at if i + 1 < SHOTS.size() else FRAMES
		_check(shot.at < end, "Durée positive du plan %s" % shot.id)
		trailer._prepare_cuts(1.0 / 60.0)
		trailer.seek_frame(shot.at)
		_check(trailer.frame == shot.at and camera.transform.is_finite(), "Coupe vers %s" % shot.id)
		var hud: Control = trailer.road.get_node_or_null("TrailerHUD")
		var playing: bool = shot.get("mode") == "play"
		_check((hud != null and hud.visible) == playing, "Compteurs en course seulement sur %s" % shot.id)
		if shot.has("bus"):
			_check(trailer.road._stage.coach_id == shot.bus, "Bus du plan %s" % shot.id)
		if shot.id != "logo":
			var pose := camera.transform
			var start: float = trailer._shot.run.distance
			var start_z: float = trailer._shot.run.road_z
			if shot.id in ["slalom", "airstyle"]:
				_check_driving(trailer, shot, end)
			trailer.seek_frame(end - 1)
			var run = trailer._shot.run
			if shot.id == "tempete":
				var debris := 0
				for hit: Dictionary in run.impacts:
					if hit.type == "epic_displace" and hit.kind == "ultra_fennec":
						debris += 1
				_check(run.biome == "desert" and debris >= 10, "Le fennec projette les barrages du désert")
			if shot.id == "soucoupe":
				var travel := Road.metres_at_z(run.road_z) - Road.metres_at_z(start_z)
				_check(run.alien_ride.get("phase") == "carry" and travel > 110.0
					and is_equal_approx(run.speed, 400.0), "Traversée de la ville à pleine vitesse sous la soucoupe")
			if playing:
				_check(trailer._shot.run.distance > start + 75.0, "Course simulée sur %s" % shot.id)
				if hud:
					_check_hud(hud, trailer._shot.run, shot.id)
			if shot.id == "phares":
				_check(trailer._shot.run.passengers.aboard.size() == 2, "Les voyageurs sont montés")
			_check(not pose.is_equal_approx(camera.transform), "Travelling du plan %s" % shot.id)
	trailer.seek_frame(FRAMES - 1)
	_check(trailer.frame == FRAMES - 1 and trailer._image.material.get_shader_parameter(&"fade") == 0.0,
		"La dernière image est noire après le fondu")
	trailer.seek_frame(FRAMES)


func _check_hud(hud: Control, run, shot: String) -> void:
	_check(hud.speed.speed == roundi(run.speed) and hud.lap == run.lap and hud.difficulty == run.difficulty_percent
		and hud.unit == "m" and hud.distance == str(floori(run.distance)), "Compteurs synchronisés sur %s" % shot)
	var hearts := preload("res://ui/lives.gd").new()
	hearts.refresh(run)
	_check(hud.life.accessibility_name == hearts.accessibility_name, "Cœurs et protection du bus sur %s" % shot)
	hearts.free()
	var frame := hud.get_global_rect()
	for meter: Control in [hud.speed, hud.life, hud.combo]:
		_check(meter.is_visible_in_tree() and frame.encloses(meter.get_global_rect()), "Indicateurs cadrés sur %s" % shot)
	_check(hud.speed.get_rect().end.x <= hud.life.position.x and hud.life.get_rect().end.x <= hud.combo.position.x
		and hud.combo.position.y > hud.size.y * 0.5, "Cadran, cœurs et combo distincts au bas de %s" % shot)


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
	_check(button.is_visible_in_tree() and not button.disabled and button.text.contains("🎥") and button.text.contains("54 s"),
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
			and is_equal_approx(music.get_length(), 54.36082)
			and ceili(music.get_length() * Edit.FPS) == FRAMES, "Piste intégrale sans boucle, à une image près")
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
		arcade.showcase.trailer.seek_frame(SHOTS[-2].at + 90)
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
