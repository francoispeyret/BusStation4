extends SceneTree
## Vérifie les ombres rasantes et les recouvrements sur le moteur Compatibility.

const Daylight := preload("res://view/daylight.gd")

var _failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		printerr("Lancer ce test avec une fenêtre et le moteur Compatibility.")
		quit(2)
		return
	RenderingServer.render_loop_enabled = false
	await _check_long_shadow()
	await _check_cloud_overlap()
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
	for strength: float in [0.0, 0.5, 1.0]:
		clouds.set_strength(strength, direction)
		var image := await _capture(viewport)
		values.append(Vector2(_average_luminance(image, light_pixel), _average_luminance(image, shadow_pixel)))
	_check(values[0].x > values[1].x + 0.03 and values[1].x > values[2].x + 0.03,
		"La couverture des nuages atténue progressivement la lumière.")
	_check(absf(values[0].y - values[1].y) < 0.025 and absf(values[0].y - values[2].y) < 0.025,
		"Un nuage ne rajoute pas d’ombre là où un objet bloque déjà la lumière.")
	_check(absf(values[2].x - values[2].y) < 0.025, "Une couverture complète rejoint la teinte de l’ombre portée.")
	print("Nuages sur sol éclairé et sous une ombre, luminances %s." % [values])
	viewport.free()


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
