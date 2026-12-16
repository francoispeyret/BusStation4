extends SceneTree
## À distance égale, le bitume, le décor et les objets de jeu suivent la brume native du trafic.
const Run := preload("res://arcade/run.gd")
const Daylight := preload("res://view/daylight.gd")
const RoadProps := preload("res://view/road_props.gd")
const TrafficView := preload("res://view/traffic_view.gd")
const TrafficModels := preload("res://view/traffic_models.gd")
const Section := preload("res://view/biomes/road_section.gd")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const SIZE := Vector2i(640, 96)
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Lancer ce contrôle de chaussée avec un GPU.")
		quit(2)
		return
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 16.0
	view.add_child(camera)
	var run := Run.new(false, false)
	run.start(27)
	run.road_z = Run.Road.z_at_distance(450.0)
	var light := Daylight.new()
	view.add_child(light)
	light.sample(run)
	var env := light.environment
	env.background_mode = Environment.BG_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	light.sun.hide()
	light.sunset_rays.hide()

	var asphalt := ShaderMaterial.new()
	asphalt.shader = preload("res://view/biomes/road_paint.gdshader")
	var props := RoadProps.new()
	var traffic := TrafficView.new()
	var car := traffic._make_car(0, 0)
	var materials: Dictionary[String, Material] = {
		"voiture": car.get_active_material(TrafficView.Car.BODY),
		"bitume": asphalt, "ligne": asphalt,
		"fourgon": TrafficModels.model("work_van").surface_get_material(0),
	}
	for kind in ["cone", "ramp", "oil", "boost", "radar", "tree_trunk", "fallen_fir", "boulder", "red_fox"]:
		var prop := props.make_prop(kind)
		materials[kind] = prop.get_active_material(0)
		prop.free()
	car.free()
	traffic.free()
	var panels := Node3D.new()
	view.add_child(panels)
	materials["sol"] = asphalt
	materials["sapin"] = Conifers.make("forest", 0).surface_get_material(0)
	# Même pigment neutre pour isoler la contribution de la brume, sans écrêtage.
	for key: String in materials:
		var panel := MeshInstance3D.new()
		panel.name = key
		var finish := Section.Finish.PLAIN
		if key == "bitume":
			finish = Section.Finish.ASPHALT
		elif key == "ligne":
			finish = Section.Finish.MARKING
		var arrays := QuadMesh.new().get_mesh_arrays()
		var colors := PackedColorArray()
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			arrays[Mesh.ARRAY_TEX_UV][i] = Vector2(0, finish)
			colors.append(Color(0.06, 0.06, 0.06))
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		panel.mesh = mesh
		panel.material_override = materials[key]
		assert(panel.material_override != null)
		panel.extra_cull_margin = 64.0
		panel.position.x = panels.get_child_count() - 0.5 * (materials.size() - 1)
		panels.add_child(panel)
	RenderingServer.render_loop_enabled = false
	for biome: String in Run.BIOMES:
		run.set_route([biome, biome])
		for clock: float in [45.0, 266.0, 239.0, 947.1]:
			run.lighting_time_override = clock
			light.sample(run)
			light.sun.hide()
			light.sunset_rays.hide()
			if clock == 947.1 and light.storm < 0.99:
				push_error("La prise sous la pluie est restée sèche en " + biome)
				_failed = true
			await _probe(view, camera, env, panels, biome, clock)
	RenderingServer.render_loop_enabled = true
	if not _failed:
		print("Brume des %d paysages, %d matériaux, matin, avant l’aube, nuit et orage vérifiés." % [Run.BIOMES.size(), materials.size()])
	view.queue_free()
	await process_frame
	await process_frame
	quit(1 if _failed else 0)


func _probe(view: SubViewport, camera: Camera3D, env: Environment, panels: Node3D, biome: String, clock: float) -> void:
	for distance: float in [25.0, 40.0, 70.0, 90.0, 120.0, 150.0, 190.0]:
		# Suivre le sol avec la caméra pour conserver les pigments à altitude nulle
		# avant la courbure. Les modèles rigides suivent la courbe sur le CPU.
		camera.position.y = -Terrain.GROUND_CURVATURE * pow(distance - 24.0, 2.0)
		for panel: MeshInstance3D in panels.get_children():
			var bent := panel.name in [&"bitume", &"ligne", &"tree_trunk", &"fallen_fir", &"boulder", &"red_fox", &"sol", &"sapin"]
			panel.position.y = 0.0 if bent else camera.position.y
			panel.position.z = -distance
		var dark := await _capture(view, env, 0.0)
		var bright := await _capture(view, env, 1.0)
		var response := {}
		for panel: MeshInstance3D in panels.get_children():
			var x := roundi(camera.unproject_position(panel.position).x)
			var delta := bright.get_pixel(x, SIZE.y / 2).srgb_to_linear() - dark.get_pixel(x, SIZE.y / 2).srgb_to_linear()
			response[panel.name] = snappedf(delta.get_luminance(), 0.001)
		var label := "%s à %.1f s, %.0f m" % [biome, clock, distance]
		var depth := smoothstep(env.fog_depth_begin, env.fog_depth_end, distance)
		var expected := env.fog_density * pow(depth, env.fog_depth_curve)
		if absf(response.voiture - expected) > 0.012:
			push_error("La voiture témoin ne suit pas le brouillard natif en " + label)
			_failed = true
		if biome in ["forest", "village"] and distance == 70.0 and not (response.voiture > 0.05 and response.voiture < 0.10):
			push_error("La brume doit être visible sans masquer le trafic en " + label)
			_failed = true
		if distance >= 120.0 and response.voiture < 0.025:
			push_error("La voiture témoin doit prendre la brume en " + label)
			_failed = true
		for key: StringName in response:
			if absf(response[key] - response.voiture) > 0.012 or (distance < env.fog_depth_begin and response[key] > 0.005):
				push_error("Brume incohérente sur %s en %s (%s)" % [key, label, response])
				_failed = true


func _capture(view: SubViewport, env: Environment, value: float) -> Image:
	env.fog_light_color = Color(value, value, value)
	RenderingServer.global_shader_parameter_set(&"landscape_haze", Vector4(value, value, value, env.fog_density))
	for frame in 3:
		await process_frame
		RenderingServer.force_draw(false, 1.0 / 60.0)
	return view.get_texture().get_image()
