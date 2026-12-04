extends SceneTree
## Vérifie le grain du bus et la continuité des ombres du décor.

const Run := preload("res://arcade/run.gd")
const RoadView := preload("res://view/road_view.gd")
const Daylight := preload("res://view/daylight.gd")
const PATCH := 40
var failed := false

func _initialize() -> void:
	_test.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func _test() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Ce test nécessite un rendu graphique.")
		quit(1)
		return
	# Même étirement de canevas que le jeu, avec un facteur non entier.
	root.content_scale_size = Vector2i(480, 320)
	root.size = Vector2i(720, 480)
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	road.render_run(run)
	# Dégager la vue du bitume sans modifier la pose transmise à son matériau.
	var coach := road._stage.coach
	coach.hide()
	var camera := road._stage.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	camera.position = coach.position + Vector3(0, 10, 0)
	camera.look_at(coach.position, Vector3.FORWARD)
	var reference := await _check_scale(1)
	var supersampled := await _check_scale(2)
	_check(supersampled > reference * 0.75 and supersampled < reference * 1.3,
		"Le suréchantillonnage doit préserver le contraste du grain au pixel de sortie")
	road.free()
	await _check_trunk_edge()
	await _check_directional_shadow_continuity()
	if not failed:
		print("Grain du bus à 1× et 2×, contour du tronc et continuité des ombres longues vérifiés.")
	quit(1 if failed else 0)

func _check_scale(scale: int) -> float:
	root.scaling_3d_scale = scale
	for i in 3:
		await RenderingServer.frame_post_draw
	var previous := root.get_texture().get_image()
	await RenderingServer.frame_post_draw
	var current := root.get_texture().get_image()
	_check(current.get_size() != root.content_scale_size, "La fenêtre doit étirer le canevas logique")
	# Les différences temporelles isolent le grain de la forme de l’ombre.
	var center := (current.get_size() - Vector2i(PATCH, PATCH)) / 2
	var changes := PackedFloat32Array()
	for y in PATCH + 1:
		for x in PATCH + 1:
			var p := center + Vector2i(x, y)
			changes.append(current.get_pixelv(p).r - previous.get_pixelv(p).r)
	var amplitude := 0.0
	var energy := 0.0
	var adjacent := Vector2.ZERO
	for y in PATCH:
		for x in PATCH:
			var i := y * (PATCH + 1) + x
			var change := changes[i]
			amplitude += absf(change)
			energy += change * change
			adjacent += change * Vector2(changes[i + 1], changes[i + PATCH + 1])
	amplitude /= PATCH * PATCH
	_check(amplitude > 0.015, "Le grain doit évoluer entre deux images à %d×" % scale)
	_check(maxf(absf(adjacent.x), absf(adjacent.y)) < 0.15 * energy,
		"Le grain doit être décorrélé entre deux pixels adjacents de la fenêtre à %d×" % scale)
	var lit := Rect2i(center + Vector2i(roundi(current.get_height() * 0.40), 0), Vector2i(PATCH, PATCH))
	_check(current.get_region(lit).get_data() == previous.get_region(lit).get_data(),
		"Le bitume éclairé doit rester stable à %d×" % scale)
	return amplitude

func _box(viewport: SubViewport, size: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	node.material_override = material
	viewport.add_child(node)
	return node

func _capture(viewport: SubViewport) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func _check_directional_shadow_continuity() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(0, 12.9, 0)
	camera.look_at(Vector3(0, 0, -23.6))
	camera.fov = 65.7
	camera.near = 0.25
	camera.far = 1200.0
	var daylight := Daylight.new()
	viewport.add_child(daylight)
	daylight.environment.ambient_light_color = Color.WHITE
	daylight.environment.ambient_light_energy = 0.25
	daylight.environment.fog_enabled = false
	var sun := daylight.sun
	var elevation := deg_to_rad(3.5)
	var direction := Vector3(0.0, sin(elevation), -cos(elevation))
	sun.basis = Basis(Vector3.RIGHT, direction.cross(Vector3.RIGHT), direction)
	sun.light_energy = 4.0
	sun.shadow_opacity = 0.85
	var ground := _box(viewport, Vector3(130.0, 0.04, 130.0), Color.WHITE)
	ground.position = Vector3(0.0, -0.02, -59.0)
	(ground.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_box(viewport, Vector3(0.60, 6.0, 0.31), Color.WHITE).position = Vector3(0.0, 3.0, -55.0)
	var picture := await _capture(viewport)
	# Suivre le même poteau au premier plan et à mi-distance, sous la lumière rasante.
	var previous_contrast := 0.0
	var weakest_contrast := 1.0
	var largest_step := 0.0
	for i in 137:
		var z := -16.0 - 0.25 * i
		var shaded := Vector2i(camera.unproject_position(Vector3(0.0, 0.0, z)).round())
		var lit := Vector2i(camera.unproject_position(Vector3(1.5, 0.0, z)).round())
		var contrast := picture.get_pixelv(lit).r - picture.get_pixelv(shaded).r
		weakest_contrast = minf(weakest_contrast, contrast)
		if i > 0:
			largest_step = maxf(largest_step, absf(contrast - previous_contrast))
		previous_contrast = contrast
	_check(weakest_contrast > 0.08, "L’ombre rasante du poteau doit rester visible jusqu’à 50 m (contraste %.2f)" % weakest_contrast)
	_check(largest_step < 0.06, "L’intensité de l’ombre ne doit pas changer brutalement sur le sol (écart %.2f)" % largest_step)
	viewport.free()

func _check_trunk_edge() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(384, 256)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	# Figer le grain : chaque pixel de sol doit garder la même teinte avec ou sans tronc.
	RenderingServer.global_shader_parameter_set("shadow_grain_frame", Vector4i(384, 256, 0, 0))
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(3.9, 3.7, 7.2)
	camera.look_at(Vector3(0, 0.55, 0))
	camera.fov = 32
	_box(viewport, Vector3(100, 0.1, 100), Color.WHITE).position.y = -0.05
	var trunk := _box(viewport, Vector3(0.68, 2.4, 0.7), Color.RED)
	trunk.rotation.z = 0.19
	trunk.position = trunk.basis.y * 1.2 - Vector3.UP * 0.12
	var shadow := preload("res://view/scenery_shadows.gd").new()
	var poses: Array[Transform3D] = [Transform3D(Basis.from_scale(Vector3(10, 2.1, 10)), Vector3.ZERO)]
	shadow.build(poses)
	viewport.add_child(shadow)

	for aa in [Viewport.MSAA_DISABLED, Viewport.MSAA_2X]:
		viewport.msaa_3d = aa
		trunk.hide()
		shadow.show()
		var open_ground := await _capture(viewport)
		trunk.show()
		var shaded := await _capture(viewport)
		shadow.hide()
		var unshaded := await _capture(viewport)
		_check_trunk_pixels(open_ground, shaded, unshaded, aa == Viewport.MSAA_2X)
	viewport.free()

func _check_trunk_pixels(open_ground: Image, shaded: Image, unshaded: Image, msaa: bool) -> void:
	var ground_pixels := 0
	var mixed_pixels := 0
	var trunk_pixels := 0
	var halos := 0
	var mixed_halos := 0
	var stains := 0
	for y in shaded.get_height():
		for x in shaded.get_width():
			# Le canal vert vaut 1 sur le sol blanc et 0 sur le tronc rouge.
			var ground_fraction := unshaded.get_pixel(x, y).g
			var pixel := shaded.get_pixel(x, y)
			if ground_fraction == 0.0:
				trunk_pixels += 1
				if unshaded.get_pixel(x, y).r - pixel.r > 0.08:
					stains += 1
				continue
			var ground := open_ground.get_pixel(x, y).g
			if ground > 0.9:
				continue
			if ground_fraction < 1.0:
				mixed_pixels += 1
				if pixel.g - ground_fraction * ground > 0.06:
					mixed_halos += 1
			else:
				ground_pixels += 1
				if pixel.g - ground > 0.05:
					halos += 1
	_check(ground_pixels > 100 and trunk_pixels > 100, "Le sol ombré et le tronc doivent être visibles")
	_check(halos <= 5, "%d pixels de sol trop clairs près du tronc" % halos)
	_check(stains <= 3, "%d pixels du tronc reçoivent l'ombre du sol" % stains)
	if msaa:
		_check(mixed_pixels >= 20 and mixed_halos <= mixed_pixels * 0.1,
			"%d pixels mixtes trop clairs sur %d avec MSAA 2×" % [mixed_halos, mixed_pixels])
