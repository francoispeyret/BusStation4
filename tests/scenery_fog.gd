extends SceneTree
## Même brume sur la route et les décors, éclairage adapté aux personnages avant l’aube.

const Run := preload("res://arcade/run.gd")
const Daylight := preload("res://view/daylight.gd")
const Scenery := preload("res://view/giants/scenery.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const RoadProps := preload("res://view/road_props.gd")
const Passenger := preload("res://view/passenger.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")
const SIZE := Vector2i(480, 120)
const WIDTH := 16.0
const ROAD := [&"obstacle", &"branche"]
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Lancer ce contrôle de brume avec un GPU.")
		quit(2)
		return
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = WIDTH
	var run := Run.new(false, false)
	run.start_giant_debug("ram", 41)
	run.road_z = Run.Giants.center_z(run.road_lap())
	var light := Daylight.new()
	view.add_child(light)
	var panels := _panels()
	view.add_child(panels)
	RenderingServer.render_loop_enabled = false

	# Comparer tous les pigments sous le même ciel des Collines, au premier plan.
	panels.position = Vector3(0.0, 18.0, -12.0)
	camera.position.y = panels.position.y
	run.set_lighting_hour(12.0)
	light.sample(run)
	var noon := await _capture(view, panels, camera)
	run.set_lighting_hour(3.0)
	light.sample(run)
	var night := await _capture(view, panels, camera)
	for key in night:
		if key == &"toit" or key in ROAD:
			continue
		var value: float = night[key].get_luminance()
		_check(value > 0.09 and value < 0.67 * noon[key].get_luminance() and night[key].b > night[key].r,
			"À 3 h, %s doit suivre la pénombre bleue du décor." % key)
	for key in ROAD:
		_check(night[key].get_luminance() > night.ewe.get_luminance() + 0.05,
			"Le matériau de route %s doit rester lisible à 3 h." % key)
	print("%d modèles. Bélier blanc à midi %s et à 3 h %s." % [night.size() - ROAD.size() - 1, noon.ram, night.ram])

	# Isoler la brume des matériaux, sans lumière directe ni brouillard natif.
	light.environment.background_mode = Environment.BG_COLOR
	light.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	light.environment.tonemap_exposure = 1.0
	light.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	light.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	light.sun.hide()
	light.sunset_rays.hide()
	await _check_fog(view, panels, camera, light, [12.0, 45.0, 120.0])
	run.start_level_test(14, 27)
	run.road_z = Run.Road.z_at_distance(14400.0)
	light.sample(run)
	await _check_fog(view, panels, camera, light, [30.0, 70.0, 120.0, 150.0])
	# Dans le sous-bois, le Cerf, les sapins et la chaussée partagent le même voile.
	run.start_giant_debug("stag", 41)
	run.road_z = Run.Giants.center_z(run.road_lap())
	run.set_lighting_hour(3.0)
	light.sample(run)
	await _check_fog(view, panels, camera, light, [30.0, 70.0, 120.0])
	RenderingServer.render_loop_enabled = true
	view.queue_free()
	await process_frame
	await process_frame
	quit(1 if _failed else 0)


func _check_fog(view: SubViewport, panels: Node3D, camera: Camera3D, light: Daylight,
		distances: Array) -> void:
	var start := light.environment.fog_depth_begin
	var end := light.environment.fog_depth_end
	light.environment.fog_depth_end = 750.0
	light.environment.fog_depth_begin = 500.0
	for distance: float in distances:
		# Suivre la courbure à hauteur de toit.
		panels.position.z = -distance
		camera.position.y = panels.position.y - Terrain.GROUND_CURVATURE * pow(maxf(0.0, distance - 24.0), 2.0)
		RenderingServer.global_shader_parameter_set(&"landscape_haze", Vector4(0, 0, 0, 0.07))
		var dark := await _capture(view, panels, camera)
		if distance == 12.0:
			for key in dark:
				if key == &"voyageur" or String(key).begins_with("walker"):
					_check(dark[key].get_luminance() < 0.01, "%s émet de la lumière sans éclairage." % key)
		RenderingServer.global_shader_parameter_set(&"landscape_haze", Vector4(1, 1, 1, 0.07))
		var bright := await _capture(view, panels, camera)
		var delta := {}
		for key in dark:
			var response: float = (bright[key].srgb_to_linear() - dark[key].srgb_to_linear()).get_luminance()
			delta[key] = snappedf(response, 0.001)
		var depth := smoothstep(start, end, distance)
		var expected := light.environment.fog_density * pow(depth, light.environment.fog_depth_curve)
		if distance < start:
			_check(delta.toit < 0.01, "Le premier plan doit rester net.")
		elif distance == 45.0:
			_check(delta.toit > 0.02, "La brume de l’avant-jour doit atteindre les géants à 45 m.")
		elif distance == 70.0:
			_check(delta.toit > 0.05 and delta.toit < 0.10, "La route et les toits se voilent ensemble à mi-distance.")
		else:
			_check(delta.toit > 0.10, "Brume du décor insuffisante à %.0f m." % distance)
		for key in delta:
			_check(absf(delta[key] - delta.toit) < 0.012 and absf(delta[key] - expected) < 0.012,
				"Brume incohérente sur %s à %.0f m." % [key, distance])
		print("Brume à %.0f m, décor %.3f, bélier %.3f, cerf %.3f, brebis %.3f, obstacle %.3f." % [
			distance, delta.toit, delta.ram, delta.stag, delta.ewe, delta.obstacle])


func _panels() -> Node3D:
	# Comparer les vrais matériaux à profondeur égale sur des surfaces blanches.
	var materials := {"toit": PAINT}
	for giant: Dictionary in Run.Giants.ALL:
		var model: Node3D = Scenery.BY_ID[giant.id].Model.new()
		var body := model.find_child("Body", true, false) as MeshInstance3D
		var paint := body.get_active_material(0).duplicate() as ShaderMaterial
		paint.set_shader_parameter(&"albedo_texture", null)
		materials[giant.id] = paint
		model.free()
	var kinds := Wildlife.SCENES.keys()
	for i in Wildlife.WALKERS.size():
		kinds.append("walker%d" % i)
	for kind: String in kinds:
		var inhabitant := Wildlife.instantiate(kind)
		# Le Cerf et le Fennec existent aussi en taille ordinaire.
		var key := "small_" + kind if materials.has(kind) else kind
		var paint := Wildlife.body_of(inhabitant).material_override as ShaderMaterial
		if paint.get_shader_parameter(&"albedo_texture") != null:
			paint = paint.duplicate() as ShaderMaterial
			paint.set_shader_parameter(&"albedo_texture", null)
		materials[key] = paint
		inhabitant.free()
	var props := RoadProps.new()
	var obstacle := props.make_prop("red_fox")
	var branch := props.make_prop("branch")
	var passenger := Passenger.new(0)
	materials.obstacle = obstacle.material_override
	materials.branche = branch.material_override
	var passenger_paint := passenger.body.material_override.duplicate() as ShaderMaterial
	passenger_paint.set_shader_parameter(&"albedo_texture", null)
	materials.voyageur = passenger_paint
	obstacle.free()
	branch.free()
	passenger.free()
	var panels := Node3D.new()
	var width := WIDTH / (materials.size() + 1)
	var quad := QuadMesh.new()
	quad.size = Vector2(width, 1.0)
	for key in materials:
		var panel := MeshInstance3D.new()
		panel.name = key
		panel.mesh = quad
		panel.extra_cull_margin = 24.0
		panel.material_override = materials[key]
		panel.position.x = width * (panels.get_child_count() - 0.5 * (materials.size() - 1))
		panels.add_child(panel)
	return panels


func _capture(view: SubViewport, panels: Node3D, camera: Camera3D) -> Dictionary:
	for frame in 3:
		await process_frame
		RenderingServer.force_draw(false, 1.0 / 60.0)
	var image := view.get_texture().get_image()
	var colors := {}
	for panel: MeshInstance3D in panels.get_children():
		var x := roundi(camera.unproject_position(panel.global_position).x)
		colors[panel.name] = image.get_pixel(x, SIZE.y >> 1)
	return colors


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)
