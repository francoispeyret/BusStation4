extends SceneTree
## Même masse d’air devant les toits et les géants, visibilité de jeu sur la chaussée.

const Run := preload("res://arcade/run.gd")
const Daylight := preload("res://view/daylight.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Prop := preload("res://view/road_creature.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")
const SIZE := Vector2i(480, 120)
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
	camera.size = 16.0
	var run := Run.new(false, false)
	run.start_level_test(14, 27)
	run.road_z = Run.Road.z_at_distance(14400.0)
	var light := Daylight.new()
	view.add_child(light)
	light.sample(run)
	# Isoler la brume des matériaux, sans lumière directe ni brouillard natif.
	light.environment.background_mode = Environment.BG_COLOR
	light.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	light.environment.tonemap_exposure = 1.0
	light.environment.fog_depth_end = 750.0
	light.environment.fog_depth_begin = 500.0
	light.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	light.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	light.sun.hide()
	light.sunset_rays.hide()
	var cat := preload("res://view/giants/cat.gd").new()
	var ram := preload("res://view/giants/ram.gd").new()
	var walker := Wildlife.instantiate("walker0")
	var obstacle := Prop.new("red_fox")
	var materials: Array[Material] = [
		PAINT, cat.find_child("Body", true, false).material_override,
		ram.find_child("Body", true, false).material_override,
		Wildlife.body_of(walker).material_override, obstacle.material_override,
	]
	var panels := Node3D.new()
	view.add_child(panels)
	# Présenter les vrais matériaux à profondeur égale sur des surfaces planes.
	for i in materials.size():
		var panel := MeshInstance3D.new()
		panel.mesh = QuadMesh.new()
		panel.extra_cull_margin = 24.0
		panel.material_override = materials[i]
		panel.position.x = (i - 2) * 3.0
		panels.add_child(panel)
	for model in [cat, ram, walker, obstacle]:
		model.free()
	RenderingServer.render_loop_enabled = false
	for distance: float in [12.0, 70.0, 150.0]:
		# Suivre la courbure du tracé sans rejoindre la nappe basse.
		panels.position = Vector3(0.0, 18.0, -distance)
		camera.position.y = panels.position.y - Terrain.GROUND_CURVATURE * pow(maxf(0.0, distance - 24.0), 2.0)
		var dark := await _capture(view, 0.0)
		var bright := await _capture(view, 1.0)
		var delta: Array[float] = []
		for child: MeshInstance3D in panels.get_children():
			var x := roundi(camera.unproject_position(child.global_position).x)
			delta.append(bright.get_pixel(x, SIZE.y >> 1).get_luminance() - dark.get_pixel(x, SIZE.y >> 1).get_luminance())
		print("Brume à %.0f m (toit, chat, bélier, passant, obstacle) %s" % [distance, delta])
		if distance < 30.0:
			_check(delta.max() < 0.01, "Le premier plan doit rester net.")
		else:
			_check(delta[0] > 0.12, "Le décor du Village doit recevoir la brume.")
			for i in [1, 2, 3]:
				_check(delta[i] > 0.10, "Un modèle du décor reste hors de la brume.")
			if distance < 80.0:
				_check(delta[4] < 0.01, "Les obstacles gardent la visibilité de la route.")
	RenderingServer.render_loop_enabled = true
	view.queue_free()
	await process_frame
	await process_frame
	quit(1 if _failed else 0)


func _capture(view: SubViewport, value: float) -> Image:
	# Mesurer la réponse de chaque matériau à un changement de couleur de la brume.
	RenderingServer.global_shader_parameter_set(&"landscape_haze", Vector4(value, value, value, 0.07))
	for frame in 3:
		await process_frame
		RenderingServer.force_draw(false, 1.0 / 60.0)
	return view.get_texture().get_image()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)
