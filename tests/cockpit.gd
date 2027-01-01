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


func _key_layout() -> Dictionary:
	var layout := {}
	for id in [&"Play", &"Load", &"Workshop", &"Settings", &"Coop", &"LoadCoop", &"Hangar", &"More", &"Quit", &"Keybeds"]:
		layout[id] = cabin._parts[id].global_transform
	for path in ["%Primary", "%LoadRun", "%WorkshopButton", "%Settings", "%Coop", "%LoadCoopRun", "%HangarTab", "%More", "%Quit"]:
		layout[path] = game.get_node(path).get_global_rect()
	return layout


func _check_fixed_keys(rest: Dictionary, phase: String) -> void:
	# Contrôler aussi le mouvement intermédiaire, avant la fin du dépliage ou du repli.
	for delay in [.10, .38]:
		await create_timer(delay).timeout
		_check(_key_layout() == rest, "Touches, socle et zones de clic fixes pendant " + phase)


func _check_dashboard() -> void:
	var parts: Dictionary = cabin._parts
	var solo: Button = game.get_node("%LoadRun")
	var coop: Button = game.get_node("%LoadCoopRun")
	_check(parts.Load.material_override.get_shader_parameter("locked")
		and parts.LoadCoop.material_override.get_shader_parameter("locked"), "Les deux dossiers vides sont grisés")
	game.garage.set_checkpoints(30, 0)
	game.garage.update_action()
	_check(not parts.Load.material_override.get_shader_parameter("locked") and not solo.disabled
		and "Tour 30" in solo.tooltip_text and solo.accessibility_name == solo.tooltip_text
		and coop.disabled and "coop locale" in coop.accessibility_name, "La reprise solo annonce le tour de la course")
	game.garage.set_checkpoints(0, 0)
	game.garage.update_action()
	var guidance := game.get_node("%Guidance") as Button
	var more := game.get_node("%More") as Button
	var back := game.get_node("%MoreBack") as Button
	_check(not parts.GuideLamp.visible and parts.Rocker.rotation.y < 0, "Interrupteur au repos")
	_click(guidance)
	await create_timer(.24).timeout
	_check(parts.GuideLamp.visible and parts.Rocker.rotation.y > 0 and game.run.guidance_enabled,
		"Le guidage bascule sur I et allume son voyant")
	_click(guidance)
	await create_timer(.24).timeout
	_check(not parts.GuideLamp.visible and parts.Rocker.rotation.y < 0 and not game.run.guidance_enabled,
		"Le guidage revient sur O et éteint son voyant")
	var fixed: Transform3D = parts.Quit.transform
	var start: float = parts.Play.position.x
	_click(more)
	cabin._slide.custom_step(.18)
	_check(parts.Play.visible and parts.Cinematic.visible and parts.Play.position.x < start
		and parts.Cinematic.position.x > cabin._rest.Cinematic.x and parts.Quit.transform == fixed,
		"Les deux séries de touches coulissent à mi-course sans déplacer Quitter")
	var halfway: Vector3 = parts.Cinematic.position
	_click(back)
	_check(parts.Cinematic.position.is_equal_approx(halfway), "Le retour inverse le mouvement sans saut")
	await create_timer(.45).timeout
	_check(parts.Play.visible and not parts.Cinematic.visible and is_equal_approx(parts.Play.position.x, start),
		"Après inversion, les touches initiales retrouvent leur place")
	_click(more)
	await create_timer(.45).timeout
	_check(not parts.Play.visible and parts.Cinematic.visible and parts.Back.visible and parts.Quit.transform == fixed,
		"Les rubriques de Plus remplacent le départ sur les glissières")
	_check(not parts.has(&"Benchmark") and game.get_node("%CinematicButton").text == "Cinématique"
		and game.get_node("%HelpKeys").text == "Aide" and game.get_node("%Credits").text == "Crédits",
		"Les touches de Plus correspondent aux nouvelles gravures")
	_click(game.get_node("%HelpKeys"))
	var page: Control = game.get_node("%MenuPanel")
	cabin._fold.custom_step(.08)
	_check(parts.RankingSheet.visible and cabin._progress > 0 and cabin._progress < 1
		and page.scale.is_equal_approx(cabin.visor.scale) and page.modulate.a < 1.0,
		"Le contenu suit la charnière de la pochette pendant l’ouverture")
	_check(page.oversampling_with_scale == CanvasItem.OVERSAMPLING_WITH_SCALE_DISABLED
		and cabin.visor.oversampling_with_scale == CanvasItem.OVERSAMPLING_WITH_SCALE_DISABLED,
		"Le texte garde la résolution de la fenêtre dès le début du dépliage")
	await create_timer(.45).timeout
	_check(game.get_node("%Guide").is_visible_in_tree() and page.material == cabin.visor.material
		and page.scale == Vector2.ONE and cabin.visor.get_global_rect().encloses(page.get_global_rect()),
		"Le bouton 3D ouvre Aide sur la feuille du classement")
	_click(game.get_node("%PanelBack"))
	_check(cabin.visible and parts.Help.visible and game.get_node("%HelpKeys").has_focus(),
		"Le retour du guide restitue les commandes de Plus et le focus")
	_click(back)
	await create_timer(.45).timeout
	_check(not parts.RankingSheet.visible, "Retour replie la pochette")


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
		if hour == 89:
			# À la verticale, le rétroviseur est aussi dans l’axe de Réglages.
			# Mesurer son ombre séparément pour garder le contrôle du pavillon.
			var mirror: MeshInstance3D = cabin._body_shadow.get_node("Mirror")
			var layers := mirror.layers
			var with_mirror := bare
			mirror.layers = cabin._body_shadow.BOUNCE
			cabin._body_shadow.suspend()
			bare = await _sample_light(hour, Color.BLACK)
			mirror.layers = layers
			_check(bare.x > with_mirror.x + .04, "Le miroir masque Réglages quand le toit est retiré")
		body.show()
		cabin._body_shadow.suspend()
		losses.append(Vector2(bare.x - shaded.x, bare.w - shaded.w))
	print("Ombres de carrosserie sur Réglages et Jouer, matin, midi, après-midi ", losses)
	_check(losses[0].x > .04 and absf(losses[0].y) < .02,
		"Le montant droit masque Réglages et le pare-brise laisse passer la lumière vers Jouer")
	_check(losses[1].x > .04 and losses[1].y > .04, "Le pavillon protège les deux touches à midi")
	_check(losses[2].length() < .02, "Le soleil passe à nouveau par le pare-brise l’après-midi")


# Éteindre seulement la projection de la pièce, en conservant la pièce visible
# et le même soleil, permet d’isoler son ombre de celle du toit et des nuages.
func _piece_shadow(part: String, hour: float, point: Vector2) -> float:
	var road = game.get_node("%Road")
	game.run.lighting_time_override = hour
	road.render_run(game.run, true)
	var caster: MeshInstance3D = cabin._body_shadow.get_node(part)
	var layers := caster.layers
	var loss := 0.0
	for mask in [layers, 0]:
		caster.layers = mask
		cabin._body_shadow.suspend()
		await process_frame
		await RenderingServer.frame_post_draw
		var frame: Image = cabin._view.get_texture().get_image()
		var pixel := Vector2i((point + Vector2(cabin._inset, 0)) * Vector2(frame.get_size()) / cabin.size)
		for y in range(-2, 3):
			for x in range(-2, 3):
				var value := frame.get_pixelv(pixel + Vector2i(x, y)).get_luminance()
				loss += value if mask == 0 else -value
		await process_frame
	caster.layers = layers
	cabin._body_shadow.suspend()
	return loss / 25.0


func _check_piece_shadows() -> void:
	var fuel := Vector2(640, 695 + cabin._extra)
	var speed := Vector2(463, 660 + cabin._extra)
	var morning := await _piece_shadow("Wheel", 30, fuel)
	var afternoon := await _piece_shadow("Wheel", 125, fuel)
	_check(morning > .014 and absf(afternoon) < .012, "La jante ombre la jauge le matin")
	morning = await _piece_shadow("Wheel", 30, speed)
	afternoon = await _piece_shadow("Wheel", 125, speed)
	_check(afternoon > .014 and absf(morning) < .012, "L’ombre se déplace vers le compteur l’après-midi")
	for ranking in [false, true]:
		cabin._unfold(ranking)
		cabin._fold.kill()
		cabin._pose_sheet(1.0)
		var point := Vector2(443 if ranking else 106, cabin.visor.position.y + 21)
		var noon := await _piece_shadow("Visor", 89, point)
		var evening := await _piece_shadow("Visor", 163, point)
		_check(noon > .08 and absf(evening) < .025,
			"L’ombre du pare-soleil se retire de la fiche " + str(cabin._sheet.name))
		cabin._reset_sheet()
	await process_frame
	await RenderingServer.frame_post_draw
	_check(not cabin._body_shadow.get_node("RankingSheet").visible
		and cabin._body_shadow.get_node("Ranking").visible, "Une fiche repliée cesse de projeter son ombre")
	await process_frame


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
	_check(cabin._body_shadow.size == Vector2i(1024, 1024), "Carte d’ombres de carrosserie de 1 024 × 1 024 pixels")
	var body: MeshInstance3D = cabin._body_shadow.get_node("Coachwork")
	_check(body.get_world_3d() != parts.Play.get_world_3d() and body.mesh.get_surface_count() == 1
		and body.mesh.get_faces().size() < 3000, "Coque isolée, un maillage de moins de 1 000 triangles")
	if DisplayServer.get_name() != "headless":
		await _check_shadows()
		await _check_piece_shadows()
		await _check_light()
	_check_travel()
	await _check_dashboard()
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
	var keys := _key_layout()
	_click(cabin.get_node("Objectives"))
	await _check_fixed_keys(keys, "l’ouverture des objectifs")
	_check(parts.ObjectiveSheet.visible and cabin.visor.visible and is_equal_approx(cabin._progress, 1.0),
		"Les objectifs se déplient")
	_click(cabin.get_node("Ranking"))
	await _check_fixed_keys(keys, "l’ouverture du classement")
	_check(not parts.ObjectiveSheet.visible and parts.RankingSheet.visible, "Passage au classement")
	_check(cabin.visor.get_global_rect().end.y < game.get_node("%Guidance").get_global_rect().position.y,
		"Le classement se déplie au-dessus des commandes du tableau de bord")
	_click(cabin.visor.get_node("Close"))
	await _check_fixed_keys(keys, "le repli du classement")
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
	_check(cabin.visible and game.get_node("%Primary").disabled and parts.Lock.visible
		and cabin._preview._coach == game.garage.preview_coach and cabin._preview._coach != "alpin",
		"Le sélecteur montre la miniature verrouillée, distincte du bus jouable")
	_click(game.get_node("%More"))
	_check(parts.Cinematic.visible and not parts.Play.visible and game.get_node("%CinematicButton").disabled
		and game.get_node("%HelpKeys").has_focus(), "Plus sans animation ignore la cinématique verrouillée")
	_click(game.get_node("%MoreBack"))
	_click(game.get_node("%Next"))
	_check(parts.Play.visible and not parts.Lock.visible and cabin._preview._coach == "alpin",
		"Retour immédiat au premier bus jouable")
	_click(game.get_node("%Primary"))
	_check(game.screen == game.Screen.DRIVING and not cabin.is_visible_in_tree()
		and cabin._view.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and cabin._body_shadow.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and cabin._body_shadow.interior.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"Le départ libère la vue et coupe le rendu de la cabine")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Commandes du cockpit, aiguilles, sapin, klaxon, fiches et départ vérifiés.")
	quit(1 if failed else 0)
