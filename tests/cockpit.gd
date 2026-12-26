extends SceneTree
## Interaction avec les pièces du poste de conduite dans la scène réelle.

var failed := false
var game
var cabin


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr("ÉCHEC — " + message)


func _click(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = down
		root.push_input(event, true)


func _check_travel() -> void:
	var trip = game._travel
	var wheel: MeshInstance3D = cabin._parts.Wheel
	var rest := wheel.position
	var horn: Button = cabin.get_node("Horn")
	for target in [1, 2, 1, 0, 2, 0]:
		game._visit(target)
		for moment in [0.0, .25, .5, .82, .999]:
			trip.seek(moment)
			_check(trip.moving and cabin.is_visible_in_tree() and wheel.is_visible_in_tree()
				and cabin._view.render_target_update_mode != SubViewport.UPDATE_DISABLED,
				"Le cockpit reste rendu pendant le trajet vers %d à %.3f s" % [target, moment])
			_check(horn.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE
				and horn.get_focus_mode_with_override() == Control.FOCUS_NONE,
				"Les commandes du cockpit sont neutralisées pendant le trajet")
			if moment == .5:
				_check(wheel.position.y < rest.y and wheel.position.y + 3.14 > -4.7 - cabin._extra * .01,
					"La jante reste dans le champ à mi-parcours")
		trip.seek(1.0)
		_check(cabin.visible == (target == 0) and not trip.moving,
			"La cabine libère les bâtiments à l’arrivée")
	_check(wheel.position.is_equal_approx(rest) and horn.get_focus_mode_with_override() == Control.FOCUS_ALL,
		"Le volant et ses commandes reviennent en place")
	game._visit(1)
	trip.seek(.36)
	var before := wheel.position
	game._visit(0)
	_check(wheel.position.is_equal_approx(before), "Le volant ne saute pas lors du demi-tour")
	trip.seek(1.0)
	game._visit(2)
	trip.seek(.5)
	before = wheel.position
	game._visit(1)
	_check(trip.moving and wheel.position.is_equal_approx(before), "Le garage peut devenir la cible à mi-trajet")
	trip.seek(1.0)
	game._visit(0)
	trip.seek(1.0)


# En fenêtre, vérifier les pixels produits par les deux moteurs de rendu.
func _sample_light(hour: float, sky: Color) -> Vector4:
	var road = game.get_node("%Road")
	game.run.lighting_time_override = hour
	road.render_run(game.run, true)
	var noise := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	noise.fill(sky)
	noise.generate_mipmaps()
	var texture := ImageTexture.create_from_image(noise)
	for piece in [cabin._parts.Settings, cabin._parts.Play, cabin._parts.Glass, road._stage.daylight.cloud_shadows]:
		piece.material_override.set_shader_parameter(&"cloud_noise", texture)
	await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = cabin._view.get_texture().get_image()
	var pixels: Vector2 = Vector2(frame.get_size()) / cabin.size
	var key := frame.get_pixelv(Vector2i(pixels * Vector2(cabin._inset + 1550, cabin._extra + 699)))
	var play := frame.get_pixelv(Vector2i(pixels * Vector2(cabin._inset + 850, cabin._extra + 699)))
	var mirror := frame.get_pixelv(Vector2i(pixels * Vector2(cabin._inset + 1400, 100)))
	var middle := frame.get_pixelv(frame.get_size() / 2)
	await process_frame
	return Vector4(key.get_luminance(), mirror.get_luminance(), middle.a, play.get_luminance())


# Comparer les mêmes pixels à soleil constant en retirant seulement la coque.
func _check_shadows() -> void:
	var body: MeshInstance3D = cabin._body_shadow.get_node("Coachwork")
	var losses: Array[Vector2] = []
	for hour in [30, 89, 125]:
		var shaded := await _sample_light(hour, Color.BLACK)
		body.hide()
		cabin._body_shadow.suspend()
		var bare := await _sample_light(hour, Color.BLACK)
		body.show()
		cabin._body_shadow.suspend()
		losses.append(Vector2(bare.x - shaded.x, bare.w - shaded.w))
	print("Ombres de carrosserie sur Réglages et Jouer, matin, midi, après-midi ", losses)
	_check(losses[0].x > .04 and absf(losses[0].y) < .02,
		"Le montant droit masque Réglages et le pare-brise laisse passer la lumière vers Jouer")
	_check(losses[1].x > .04 and losses[1].y > .04, "Le pavillon protège les deux touches à midi")
	_check(losses[2].length() < .02, "Le soleil passe à nouveau par le pare-brise l’après-midi")


func _check_light() -> void:
	var day := await _sample_light(89, Color.BLACK)
	var shade := await _sample_light(89, Color.WHITE)
	var night := await _sample_light(238, Color.BLACK)
	print("Réglages, miroir, opacité du verre et Jouer, jour %s, ombre %s, nuit %s" % [day, shade, night])
	_check(day.x > shade.x + .04 and day.y > shade.y + .025,
		"Le même nuage atténue les boutons et le reflet")
	_check(day.x > night.x + .1 and night.x > .34 and day.y > night.y + .05,
		"Le cockpit s’assombrit de nuit et les touches restent éclairées")
	_check(maxf(day.z, night.z) < .06, "Le pare-brise reste transparent devant la route")
	var road = game.get_node("%Road")
	for piece in [cabin._parts.Settings, cabin._parts.Play, cabin._parts.Glass, road._stage.daylight.cloud_shadows]:
		piece.material_override.set_shader_parameter(&"cloud_noise", preload("res://view/cloud_noise.tres"))
	game.run.lighting_time_override = -1.0
	road.render_run(game.run, true)


func _run() -> void:
	var folder := DirAccess.create_temp("bs4-cockpit-")
	game = load("res://arcade.tscn").instantiate()
	game.storage_dir = folder.get_current_dir()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	cabin = game.get_node("%Cockpit")
	var parts: Dictionary = cabin._parts
	_check(cabin.is_visible_in_tree() and parts.Glass.material_override != null, "Vue conducteur")
	_check(not parts.RankingSheet.visible and not parts.ObjectiveSheet.visible, "Fiches initialement repliées")
	var body: MeshInstance3D = cabin._body_shadow.get_node("Coachwork")
	_check(body.get_world_3d() != parts.Play.get_world_3d() and body.mesh.get_surface_count() == 1
		and body.mesh.get_faces().size() < 3000, "Coque isolée, un maillage de moins de 1 000 triangles")
	if DisplayServer.get_name() != "headless":
		await _check_shadows()
		await _check_light()
	_check_travel()
	_click(cabin.get_node("Horn"))
	cabin._process(.05)
	_check(parts.Horn.scale.x < 1 and game.get_node("%Audio").cue.stream == game.get_node("%Audio").HORN,
		"Le centre du volant s’enfonce et déclenche le klaxon")
	_click(cabin.get_node("Pine"))
	for i in 4:
		cabin._process(.05)
	_check(absf(parts.Pine.rotation.z) > .05, "Le sapin oscille autour de sa fixation")
	for key in ["Speed", "Fuel"]:
		var initial: float = parts[key].rotation.z
		_click(cabin.get_node(key))
		for i in 5:
			cabin._process(.05)
		_check(absf(parts[key].rotation.z - initial) > .4, "Réaction de l’aiguille " + key)
	_click(cabin.get_node("Objectives"))
	await create_timer(.48).timeout
	_check(parts.ObjectiveSheet.visible and cabin.visor.visible and is_equal_approx(cabin._progress, 1.0),
		"Les objectifs se déplient")
	_click(cabin.get_node("Ranking"))
	await create_timer(.48).timeout
	_check(not parts.ObjectiveSheet.visible and parts.RankingSheet.visible, "Passage au classement")
	_click(cabin.visor.get_node("Close"))
	await create_timer(.33).timeout
	_check(not cabin.visor.visible and cabin.get_node("Ranking").has_focus(), "Repli et retour du focus")
	var reduced: CheckButton = game.get_node("%CabinetOptions/%ReducedMotion")
	reduced.button_pressed = true
	cabin._process(.05)
	_check(is_zero_approx(parts.Pine.rotation.z) and is_zero_approx(parts.Wheel.rotation.z), "Animations réduites")
	_click(cabin.get_node("Objectives"))
	_check(is_equal_approx(cabin._progress, 1.0), "Ouverture immédiate")
	_click(cabin.visor.get_node("Close"))
	_check(not cabin.visor.visible, "Fermeture immédiate")
	_click(game.get_node("%Previous"))
	_check(cabin.visible and game.get_node("%Primary").disabled, "Les flèches restent en place sur un bus verrouillé")
	_click(game.get_node("%Next"))
	_click(game.get_node("%Primary"))
	_check(game.screen == game.Screen.DRIVING and not cabin.is_visible_in_tree()
		and cabin._view.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and cabin._body_shadow.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"Le départ libère la vue et coupe le rendu de la cabine")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Commandes du cockpit, aiguilles, sapin, klaxon, fiches et départ vérifiés.")
	quit(1 if failed else 0)
