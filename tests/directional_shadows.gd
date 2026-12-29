extends SceneTree
## Vérifie les ombres rasantes, les recouvrements et la carrosserie sur Forward+ et Compatibility.

const Daylight := preload("res://view/daylight.gd")
const RoadView := preload("res://view/road_view.gd")
const Run := preload("res://arcade/run.gd")
const Whale := preload("res://view/giants/whale.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")

var _failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() not in ["gl_compatibility", "forward_plus"]:
		printerr("Lancer ce test avec une fenêtre en Forward+ ou en Compatibility.")
		quit(2)
		return
	RenderingServer.render_loop_enabled = false
	await _check_long_shadow()
	await _check_cloud_overlap()
	await _check_cloud_feather()
	await _check_forest_projection()
	await _check_coach_shadow()
	await _check_cloud_panorama()
	await _check_whale_reflections()
	await _check_walker_shadows()
	RenderingServer.render_loop_enabled = true
	quit(0 if _failures == 0 else 1)


func _check_long_shadow() -> void:
	var viewport := _viewport(Vector2i(1280, 720))
	viewport.msaa_3d = Viewport.MSAA_2X
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(0, 13, 0)
	camera.look_at(Vector3(0, 0, -25))
	camera.fov = 65.7
	camera.near = 0.25
	camera.far = 1200.0
	var daylight := Daylight.new()
	viewport.add_child(daylight)
	daylight.environment.ambient_light_color = Color.WHITE
	daylight.environment.ambient_light_energy = 0.23
	daylight.environment.fog_enabled = false
	var sun := daylight.sun
	var elevation := deg_to_rad(3.5)
	var horizontal := Vector3(-0.2, 0.0, -sqrt(1.0 - 0.2 * 0.2))
	var direction := horizontal * cos(elevation) + Vector3.UP * sin(elevation)
	var right := Vector3.UP.cross(direction).normalized()
	sun.basis = Basis(right, direction.cross(right), direction)
	sun.light_energy = 4.0
	sun.shadow_opacity = 0.85
	var asphalt := _box(viewport, Vector3(45, 0.03, 130), Vector3(-22.5, -0.015, -59), Color("#84818b"))
	var shoulder := _box(viewport, Vector3(45, 0.03, 130), Vector3(22.5, -0.015, -59), Color("#bc855c"))
	asphalt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shoulder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var post := _box(viewport, Vector3(1.05, 6, 0.65), Vector3(-5.5, 3.0, -58), Color.WHITE)
	var shaded := await _capture(viewport)
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lit := await _capture(viewport)
	var weakest := 1.0
	var largest_step := 0.0
	var previous := 0.0
	# Suivre l’ombre sur les deux sols, de 16 à 52,6 m, et normaliser par leur couleur éclairée.
	for sample in 123:
		var z := -16.0 - 0.3 * sample
		var x := post.position.x + (z - post.position.z) * horizontal.x / horizontal.z
		var pixel := Vector2i(camera.unproject_position(Vector3(x, 0.0, z)).round())
		var contrast := 1.0 - shaded.get_pixelv(pixel).get_luminance() / lit.get_pixelv(pixel).get_luminance()
		weakest = minf(weakest, contrast)
		if sample > 0:
			largest_step = maxf(largest_step, absf(contrast - previous))
		previous = contrast
	_check(weakest > 0.20, "L’ombre doit rester visible sur les deux sols.")
	_check(largest_step < 0.030, "L’ombre ne doit pas présenter de coupure entre deux profondeurs voisines.")
	print("Ombre rasante sur chaussée et accotement, contraste min %.3f et saut max %.3f." % [weakest, largest_step])
	# Suivre un même point de l’ombre pendant que la caméra franchit la jonction.
	var target := Vector3(0, 0, -26)
	target.x = post.position.x + (target.z - post.position.z) * horizontal.x / horizontal.z
	var split := sun.directional_shadow_max_distance * sun.directional_shadow_split_1
	var forward := -camera.basis.z
	var origin := camera.position
	var travel := forward.dot(target - origin) - split
	var jump := 0.0
	for step in range(-6, 7):
		camera.position = origin + forward * (travel + step * 0.5)
		var pixel := Vector2i(camera.unproject_position(target).round())
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		shaded = await _capture(viewport)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lit = await _capture(viewport)
		var contrast := 1.0 - shaded.get_pixelv(pixel).get_luminance() / lit.get_pixelv(pixel).get_luminance()
		if step > -6:
			jump = maxf(jump, absf(contrast - previous))
		previous = contrast
		_check(contrast > 0.20, "L’ombre reste visible au passage de la caméra entre les cascades.")
	_check(jump < 0.030, "La jonction des cascades reste continue en mouvement.")
	print("Transition à %.2f m en mouvement, saut max %.3f." % [split, jump])
	viewport.free()


func _check_cloud_panorama() -> void:
	var viewport := _viewport(Vector2i(384, 256))
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position.y = 4.0
	var daylight := Daylight.new()
	viewport.add_child(daylight)
	var run := Run.new(false, false)
	run.start(27)
	daylight.sample(run)
	_box(viewport, Vector3(40, 0.03, 40), Vector3(0, -0.015, -15), Color.GRAY)

	# À midi, faire varier uniquement le masque commun aux ombres et aux rayons.
	var coverage := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	var paints := [daylight.sky_paint, daylight.cloud_shadows.material_override, daylight.sunset_rays.material_override]
	var shots: Array[Image] = []
	for color: Color in [Color.BLACK, Color.WHITE]:
		coverage.fill(color)
		coverage.generate_mipmaps()
		var noise := ImageTexture.create_from_image(coverage)
		for paint: ShaderMaterial in paints:
			paint.set_shader_parameter(&"cloud_noise", noise)
		shots.append(await _capture(viewport))
	var sky := Rect2i(0, 0, 384, 128)
	var panorama := shots[0].get_region(sky).get_data()
	_check(panorama == shots[1].get_region(sky).get_data(),
		"Le masque des ombres ne doit pas se dessiner sur le panorama.")
	var ground := Vector2i(192, 192)
	var contrast := _average_luminance(shots[0], ground) - _average_luminance(shots[1], ground)
	_check(contrast > 0.20, "Le même masque doit toujours assombrir le sol.")
	var night := Daylight._choose_panorama(run.course_seed, Daylight.SkyProfile.NIGHT, 0)
	daylight.sky_paint.set_shader_parameter(&"panorama", night)
	daylight.sky_paint.set_shader_parameter(&"panorama_night", true)
	var other := await _capture(viewport)
	_check(panorama != other.get_region(sky).get_data(),
		"Le panorama choisi reste visible dans le ciel.")
	print("Ciel et ombres des nuages, contraste au sol %.3f." % contrast)

	# Deux bandes de même hauteur doivent garder la même épaisseur en plan large.
	var bands := Image.create_empty(400, 200, false, Image.FORMAT_RGBA8)
	bands.fill(Color.BLACK)
	bands.fill_rect(Rect2i(0, 9, 400, 8), Color.RED)
	bands.fill_rect(Rect2i(0, 21, 400, 8), Color.GREEN)
	bands.generate_mipmaps()
	daylight.sky_paint.set_shader_parameter(&"panorama_night", false)
	daylight.sky_paint.set_shader_parameter(&"panorama", ImageTexture.create_from_image(bands))
	camera.rotation_degrees.x = 26.0
	var wide := await _capture(viewport)
	var upper := 0
	var lower := 0
	for y in wide.get_height():
		var pixel := wide.get_pixel(192, y)
		if pixel.r - pixel.g > 0.4:
			upper += 1
		elif pixel.g - pixel.r > 0.4:
			lower += 1
	print("Projection des nuages en plan large, bandes de %d et %d px." % [upper, lower])
	_check(lower > 8 and absi(upper - lower) <= 3, "Les nuages ne doivent pas s’étirer en hauteur en plan large.")
	viewport.free()


func _check_cloud_overlap() -> void:
	var viewport := _viewport(Vector2i(640, 480))
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(0, 20, 11)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 17.0
	camera.far = 190.0
	camera.look_at(Vector3.ZERO)
	var daylight := Daylight.new()
	viewport.add_child(daylight)
	daylight.environment.ambient_light_color = Color.WHITE
	daylight.environment.ambient_light_energy = 0.30
	daylight.environment.fog_enabled = false
	var sun := daylight.sun
	var direction := Vector3(0.74, 0.53, -0.41).normalized()
	sun.look_at(-direction)
	sun.light_energy = 1.2
	sun.shadow_opacity = 0.85
	var ground := _box(viewport, Vector3(26, 0.03, 26), Vector3(0, -0.015, 0), Color(0.65, 0.65, 0.65))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(viewport, Vector3(2.5, 3.2, 2.5), Vector3(-2, 1.6, 0), Color.WHITE)
	# Une couverture uniforme permet de mesurer le même point avec et sans nuage.
	var coverage := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	coverage.fill(Color.WHITE)
	coverage.generate_mipmaps()
	var clouds := daylight.cloud_shadows
	(clouds.material_override as ShaderMaterial).set_shader_parameter(&"cloud_noise", ImageTexture.create_from_image(coverage))
	var light_pixel := Vector2i(camera.unproject_position(Vector3(3.0, 0.0, 2.0)).round())
	var shadow_pixel := Vector2i(camera.unproject_position(Vector3(-5.3, 0.0, 2.0)).round())
	var values: Array[Vector2] = []
	for strength: float in [0.0, 0.23, 0.5, 0.77, 1.0]:
		clouds.set_strength(strength, direction)
		var image := await _capture(viewport)
		if strength > 0.0 and strength < 1.0:
			_check(_luminance_spread(image, light_pixel) < 0.02,
				"La couverture uniforme de %.0f %% ne doit pas produire de blocs de lumière." % (100.0 * strength))
		if strength in [0.0, 0.5, 1.0]:
			values.append(Vector2(_average_luminance(image, light_pixel), _average_luminance(image, shadow_pixel)))
	_check(values[0].x > values[1].x + 0.03 and values[1].x > values[2].x + 0.03,
		"La couverture des nuages atténue progressivement la lumière.")
	_check(absf(values[0].y - values[1].y) < 0.025 and absf(values[0].y - values[2].y) < 0.025,
		"Un nuage ne rajoute pas d’ombre là où un objet bloque déjà la lumière.")
	_check(absf(values[2].x - values[2].y) < 0.025, "Une couverture complète rejoint la teinte de l’ombre portée.")
	# Un gris au milieu du seuil de couverture doit projeter une ombre plus dense.
	coverage.fill(Color(0.485, 0.485, 0.485))
	coverage.generate_mipmaps()
	(clouds.material_override as ShaderMaterial).set_shader_parameter(&"cloud_noise", ImageTexture.create_from_image(coverage))
	var dense := await _capture(viewport)
	var dense_luminance := _average_luminance(dense, light_pixel)
	_check(dense_luminance < values[1].x - 0.025 and dense_luminance > values[2].x + 0.025,
		"La couverture intermédiaire assombrit davantage le sol tout en gardant un dégradé.")
	print("Nuages sur sol éclairé et sous une ombre, luminances %s et couverture intermédiaire %.3f." % [values, dense_luminance])
	viewport.free()


func _check_cloud_feather() -> void:
	var viewport := _viewport(Vector2i(896, 560))
	var camera := Camera3D.new()
	var edge_x := 246.5 # Le milieu du masque à z = 0.
	viewport.add_child(camera)
	camera.position = Vector3(edge_x, 75.0, 0.0)
	camera.rotation_degrees.x = -90.0
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 80.0
	camera.far = 190.0
	var daylight := Daylight.new()
	viewport.add_child(daylight)
	daylight.environment.ambient_light_color = Color.WHITE
	daylight.environment.ambient_light_energy = 0.30
	daylight.environment.fog_enabled = false
	daylight.sun.rotation_degrees.x = -90.0
	daylight.sun.light_energy = 1.2
	daylight.sun.shadow_opacity = 0.85
	var ground := _box(viewport, Vector3(150.0, 0.03, 85.0), Vector3(edge_x, -0.015, 0.0),
		Color(0.65, 0.65, 0.65))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Une marche franche dans le bruit isole la pénombre du filtre de nuages.
	var coverage := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	coverage.fill(Color.BLACK)
	coverage.fill_rect(Rect2i(128, 0, 128, 256), Color.WHITE)
	coverage.generate_mipmaps()
	var clouds := daylight.cloud_shadows
	(clouds.material_override as ShaderMaterial).set_shader_parameter(&"cloud_noise", ImageTexture.create_from_image(coverage))
	clouds.set_strength(1.0, Vector3.UP)
	var image := await _capture(viewport)
	var lit_pixel := Vector2i(camera.unproject_position(Vector3(edge_x - 55.0, 0.0, 0.0)).round())
	var shaded_pixel := Vector2i(camera.unproject_position(Vector3(edge_x + 55.0, 0.0, 0.0)).round())
	var lit := _average_luminance(image, lit_pixel)
	var shaded := _average_luminance(image, shaded_pixel)
	var darkest_edge := lerpf(shaded, lit, 0.10)
	var lightest_edge := lerpf(shaded, lit, 0.90)
	var penumbra_start := INF
	var penumbra_end := -INF
	for offset in range(-50, 51):
		var pixel := Vector2i(camera.unproject_position(Vector3(edge_x + offset, 0.0, 0.0)).round())
		var value := _average_luminance(image, pixel)
		if value > darkest_edge and value < lightest_edge:
			penumbra_start = minf(penumbra_start, offset)
			penumbra_end = maxf(penumbra_end, offset)
	_check(lit - shaded > 0.20, "Le nuage diffus doit garder une ombre visible.")
	var penumbra_width := penumbra_end - penumbra_start
	_check(penumbra_width >= 2.0 and penumbra_width <= 5.0,
		"Le bord d’un nuage garde un fondu court et visible.")
	print("Pénombre d’un nuage au zénith, transition %.1f m et écart %.3f." % [penumbra_width, lit - shaded])
	viewport.free()


func _check_forest_projection() -> void:
	# Isoler le dégradé au sol de la lumière diffusée dans l’air.
	var viewport := _viewport(Vector2i(320, 560))
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position.y = 18.0
	camera.rotation_degrees.x = -90.0
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 28.0
	var ground := _box(viewport, Vector3(20, 0.1, 30), Vector3(0, -0.05, 0), Color.WHITE)
	ground.material_override = preload("res://view/biomes/course_paint.tres")
	var daylight := Daylight.new()
	viewport.add_child(daylight)
	var run := Run.new(false, false)
	run.start(27, false, 0.0, 0.0)
	run.set_route(["forest"])
	# Comparer la même trouée au soleil montant et descendant, sans éclairage direct.
	run.time = 30.0
	daylight.sample(run)
	daylight.sun.hide()
	daylight.sunset_rays.hide()
	daylight.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	const OPENING := Vector4(0, 0, 5, 1)
	RenderingServer.global_shader_parameter_set(&"light_gap_a", OPENING)
	var lit := await _capture(viewport)
	run.time = 140.0
	daylight.sample(run)
	RenderingServer.global_shader_parameter_set(&"light_gap_a", OPENING)
	var shade := await _capture(viewport)
	RenderingServer.global_shader_parameter_set(&"light_gap_a", Vector4.ZERO)
	var reference := await _capture(viewport)
	var center := viewport.size / 2
	_check(absf(_average_luminance(shade, center) - _average_luminance(reference, center)) < 0.001,
		"Le soleil descendant ne laisse pas de lumière résiduelle au sol.")
	var gains: Array[float] = []
	for distance: float in [0, 4, 7, 9, 12]:
		var pixel := Vector2i(camera.unproject_position(Vector3(0, 0, distance)).round())
		gains.append(_average_luminance(lit, pixel) - _average_luminance(shade, pixel))
	_check(gains[0] > 0.05 and gains[2] > 0.20 * gains[0] and absf(gains[4]) < 0.01,
		"La lumière d’une trouée de 5 m de rayon dépasse 7 m au sol et s’éteint avant 12 m.")
	for i in range(1, gains.size()):
		_check(gains[i - 1] > gains[i] + 0.01, "La lumière de la clairière décroît progressivement vers le bord.")
	print("Clairière, gains de luminance %s à 0, 4, 7, 9 et 12 m." % [gains])
	viewport.free()


func _check_coach_shadow() -> void:
	var viewport := _viewport(Vector2i(848, 639))
	viewport.msaa_3d = Viewport.MSAA_2X
	var road := RoadView.new()
	viewport.add_child(road)
	var run := Run.new(false, false)
	run.start(27)
	run.road_z = 37.0
	run.speed = 55.0
	run.world_heading = atan(Run.road_slope(run.road_z))
	run.objects.clear()
	run.traffic.clear()
	var stage := road._stage
	var coach := stage.coach
	var camera := stage.camera
	var shots := [
		["alpin", 0.60, 33.2],
		["alpin", 0.85, 65.7],
		["alpin", Run.LIGHT_NOON_PHASE, 33.2],
		["imperiale", 2.77, 33.2],
	]
	for shot: Array in shots:
		var phase: float = shot[1]
		road.set_coach(shot[0])
		run.lighting_time_override = phase * Run.LIGHT_CYCLE_SECONDS / Run.LIGHT_PHASES
		road.render_run(run)
		camera.fov = shot[2]
		var distance := maxf(1.0, float(stage.model.length) / 5.2)
		camera.look_at_from_position(coach.to_global(Vector3(6.6, 4.7, 7.8) * distance),
			coach.to_global(Vector3(0, 1.9, 0)))
		stage.daylight.cloud_shadows.hide()
		# L’empreinte au sol absorbe aussi la lumière de la référence. Mesurer les deux effets séparément.
		var complete := await _capture(viewport)
		stage._contact.hide()
		var shaded := await _capture(viewport)
		var casters: Dictionary[MeshInstance3D, int] = {}
		for node: MeshInstance3D in coach.find_children("*", "MeshInstance3D", true, false):
			if not node.is_visible_in_tree() or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				continue
			casters[node] = node.cast_shadow
			if node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				node.hide()
			else:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var reference := await _capture(viewport)
		for node: MeshInstance3D in casters:
			node.cast_shadow = casters[node] as GeometryInstance3D.ShadowCastingSetting
			node.show()
		if phase == Run.LIGHT_NOON_PHASE:
			# À midi, l’ombre reste pleine sous le pare-chocs arrière.
			var ground_pixel := Vector2i(282, 586)
			var contrast := _average_luminance(reference, ground_pixel) - _average_luminance(shaded, ground_pixel)
			var contact := _average_luminance(shaded, ground_pixel) - _average_luminance(complete, ground_pixel)
			_check(contact > 0.015 and contact < 0.18, "L’empreinte renforce l’ombre sous la caisse sans la boucher.")
			_check(contrast > 0.10, "L’Alpin projette toujours une ombre pleine au sol à midi.")
			print("L’Alpin à midi, contraste sous la caisse %.3f." % contrast)
		elif phase == 2.77:
			var roof_pixel := Vector2i(472, 120)
			var darkened := 0
			for y in range(-10, 11):
				for x in range(-10, 11):
					var pixel := roof_pixel + Vector2i(x, y)
					if reference.get_pixelv(pixel).get_luminance() - shaded.get_pixelv(pixel).get_luminance() > 0.025:
						darkened += 1
			var ground_pixel := Vector2i(270, 580)
			var contrast := _average_luminance(reference, ground_pixel) - _average_luminance(shaded, ground_pixel)
			_check(_average_luminance(complete, ground_pixel) < _average_luminance(shaded, ground_pixel),
				"Le contact renforce aussi l’ombre au crépuscule")
			_check(darkened <= 22 and contrast > 0.075, "Le toit de l’Impériale reste régulier au soleil rasant.")
			print("Impériale au crépuscule, %d pixels assombris sur le toit et contraste au sol %.3f." % [darkened, contrast])
		else:
			_check_coach_panel(camera, coach, shaded, reference, phase == 0.60)
	viewport.free()


func _check_coach_panel(camera: Camera3D, coach: Node3D, shaded: Image, reference: Image, close_view: bool) -> void:
	# Comparer la bande claire sous les vitres, à distance des joints et du porte-bagages.
	var error := 0.0
	for y: float in [1.41, 1.46, 1.51]:
		for i in 41:
			var point := coach.to_global(Vector3(1.184, y, -1.65 + 0.08 * i))
			var pixel := Vector2i(camera.unproject_position(point).round())
			error += absf(shaded.get_pixelv(pixel).get_luminance() - reference.get_pixelv(pixel).get_luminance())
	error /= 123.0
	_check(error < 0.075, "La carrosserie éclairée de L’Alpin doit rester régulière à %.1f°." % camera.fov)
	print("L’Alpin à %.1f°, écart moyen sur la carrosserie %.3f." % [camera.fov, error])
	if not close_view:
		return
	# À ce cadrage, l’ombre portée traverse l’asphalte à gauche du pare-chocs.
	var ground_pixel := Vector2i(105, 542)
	var ground_shadow := _average_luminance(reference, ground_pixel) - _average_luminance(shaded, ground_pixel)
	_check(ground_shadow > 0.045, "L’Alpin projette toujours une ombre visible sur la route.")
	print("L’Alpin de près, contraste au sol %.3f." % ground_shadow)


func _check_whale_reflections() -> void:
	# Isoler les reflets sur une facette uniforme vue de dessous, à vagues fixes.
	var viewport := _viewport(Vector2i(256, 256))
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.0
	camera.position.z = 2.0
	camera.look_at(Vector3.UP * 10.0)
	var whale := Whale.new()
	var body := whale._rig.get_node("Body") as MeshInstance3D
	var paint := body.material_override.duplicate() as ShaderMaterial
	whale.free()
	paint.set_shader_parameter(&"albedo_texture", null)
	var panel := _box(viewport, Vector3(30, 0.1, 30), Vector3.UP * 10.0, Color.WHITE)
	panel.material_override = paint
	var scroll := Run.Giants.center_z(65)
	RenderingServer.global_shader_parameter_set(&"course_paint_scroll", scroll)
	var base := await _capture(viewport)
	panel.position += Vector3(2.75, 0.0, -1.75)
	panel.rotation.y = 0.67
	var turned := await _capture(viewport)
	# Décaler ensemble le tronçon et la caméra, puis compenser comme dans RoadView.
	panel.position.z += 11.5
	camera.position.z += 11.5
	var moved := await _capture(viewport)
	RenderingServer.global_shader_parameter_set(&"course_paint_scroll", scroll + 11.5)
	var same_water := await _capture(viewport)
	_check(_reflection_difference(base, turned) < 0.005, "Les reflets restent fixes quand la Baleine se déplace et pivote.")
	_check(_reflection_difference(base, moved) > 0.01, "Un autre point de l’océan doit produire d’autres reflets.")
	_check(_reflection_difference(base, same_water) < 0.005, "Le défilement du Pont ne déplace pas les reflets.")
	viewport.free()


func _check_walker_shadows() -> void:
	var viewport := _viewport(Vector2i(640, 480))
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(0, 3.8, 2.0)
	camera.look_at(Vector3(0, 0, 0.55))
	camera.fov = 33.2
	var daylight := Daylight.new()
	viewport.add_child(daylight)
	var run := Run.new(false, false)
	run.start(29)
	run.lighting_time_override = 54.0
	daylight.sample(run, true)
	daylight.cloud_shadows.hide()
	# Projeter les deux jambes vers +Z, sans superposer leurs ombres.
	daylight.sun.look_at(Vector3(0, -0.74, 0.67))
	var ground := _box(viewport, Vector3(8, 0.03, 8), Vector3(0, -0.015, 0), Color.GRAY)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lit := await _capture(viewport)
	var weakest := 1.0
	for i in Wildlife.WALKERS.size():
		var model := Wildlife.instantiate("walker%d" % i)
		# La chaussure ne doit pas masquer les pixels du sol mesurés sous la semelle.
		Wildlife.body_of(model).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		viewport.add_child(model)
		var rig := model.get_node("Rig/Skeleton3D") as Skeleton3D
		var shaded := await _capture(viewport)
		for foot: String in ["FootL", "FootR"]:
			var ankle := rig.get_bone_global_rest(rig.find_bone(foot)).origin
			for dz: float in [0.0, 0.06, 0.12, 0.18]:
				var point := Vector3(ankle.x, 0, ankle.z + dz)
				var pixel := Vector2i(camera.unproject_position(point).round())
				var contrast := 1.0 - shaded.get_pixelv(pixel).get_luminance() / lit.get_pixelv(pixel).get_luminance()
				weakest = minf(weakest, contrast)
				_check(contrast > 0.15, "Ombre coupée pour %s, %s à %.2f m." % [model.scene_file_path, foot, dz])
		model.free()
	print("Ombres au pied des %d piétons, contraste min %.3f." % [Wildlife.WALKERS.size(), weakest])
	viewport.free()


func _reflection_difference(a: Image, b: Image) -> float:
	var total := 0.0
	for y in a.get_height():
		for x in a.get_width():
			total += absf(a.get_pixel(x, y).g - b.get_pixel(x, y).g)
	return total / (a.get_width() * a.get_height())


func _luminance_spread(image: Image, center: Vector2i) -> float:
	var darkest := 1.0
	var lightest := 0.0
	for y in range(-20, 21):
		for x in range(-20, 21):
			var luma := image.get_pixelv(center + Vector2i(x, y)).get_luminance()
			darkest = minf(darkest, luma)
			lightest = maxf(lightest, luma)
	return lightest - darkest


func _average_luminance(image: Image, center: Vector2i) -> float:
	var sum := 0.0
	for y in range(-10, 11):
		for x in range(-10, 11):
			sum += image.get_pixelv(center + Vector2i(x, y)).get_luminance()
	return sum / 441.0


func _viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport


func _capture(viewport: SubViewport) -> Image:
	for frame in 3:
		await process_frame
		RenderingServer.force_draw(false, 1.0 / 60.0)
	return viewport.get_texture().get_image()


func _box(viewport: SubViewport, size: Vector3, position: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = position
	node.material_override = paint
	viewport.add_child(node)
	return node


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
