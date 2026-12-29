extends SubViewport
## Monde indépendant de la course, utilisé uniquement sous l'affiche de démarrage.

const Daylight := preload("res://view/daylight.gd")
const Alien := preload("res://view/alien_view.gd")
const Boss := preload("res://view/boss_view.gd")
const Run := preload("res://arcade/run.gd")
const Section := preload("res://view/biomes/road_section.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")

var models := Node3D.new()
var camera := Camera3D.new()


func _init(daylight: Daylight, msaa: Viewport.MSAA) -> void:
	name = "StartPreview"
	size = Vector2i(128, 80)
	msaa_3d = msaa
	world_3d = World3D.new()
	render_target_update_mode = UPDATE_DISABLED
	add_child(models)
	camera.environment = daylight.environment
	camera.fov = 70.0
	camera.position = Vector3(0, 12, 16)
	camera.basis = Basis.looking_at(-camera.position)
	models.add_child(camera)
	models.add_child(daylight.sun.duplicate())
	models.add_child(Daylight.SunsetRays.new())
	models.add_child(Daylight.CloudShadows.new())
	models.add_child(Daylight.make_sand_bank())


func add_bosses(tree: SceneTree) -> void:
	# La fabrique de la course connaît aussi Michu, dont le tour est variable.
	var encounter := Boss.new()
	models.add_child(encounter)
	var budget := preload("res://view/loading_budget.gd").new(tree)
	for definition: Script in Run.debug_bosses().values():
		var id: String = definition.new().id
		await budget.checkpoint()
		if id == "alien":
			var saucer := Alien.Saucer.new()
			saucer.is_boss = true
			models.add_child(saucer)
			saucer.position.y = 5.0
			var beam := Alien.Beam.new()
			models.add_child(beam)
			beam.show_beam(Vector3.UP * 4.0, Transform3D.IDENTITY, 1.0, 0.0, true, true, false)
			var trail := Alien.EscapeTrail.new()
			models.add_child(trail)
			trail.show_trail(Vector3.ZERO, Vector3.UP * 4.0, 0.4, 0.7, false)
			continue
		var actor := encounter._make_actor(id)
		encounter.add_child(actor)
		if actor is Boss.TaxiActor:
			actor._add_reticle()
		elif actor is Boss.SnowplowActor:
			actor.prepare_preview()
		elif actor is Boss.MichuActor:
			actor._build(Run.Road.ROAD_HALF_WIDTH)
		elif actor is Boss.JackieActor:
			actor.add_child(Boss.JackieActor.DiscoDrop.new())
	models.add_child(Boss.Models.bicycle_mark())
	models.add_child(Boss.CrashSet.new())
	models.add_child(Boss.ball_landing_marker())
	for kind in ["hotdog", "bicycle", "michu_stop", "surfer_ball"]:
		models.add_child(encounter._make_projectile(kind))


func add_road_furniture() -> void:
	var sample := Run.new(false, false)
	sample.start(27)
	var stop := Section.BusStop.new()
	stop.build(sample, 1, 0)
	stop.position = Vector3.ZERO
	models.add_child(stop)
	var grid := Section.TerrainGrid.new(sample, 0)
	models.add_child(Section.LapSign.new(2, grid, Vector3.ZERO))
	# Les éboulis ont le même format de sommets que la Géode et le Volcan.
	# Préparer leurs shaders sans construire les deux paysages au démarrage.
	var lava := ShaderMaterial.new()
	lava.shader = preload("res://view/biomes/volcano.gdshader")
	for paint in [Section.Population.Geode.rock_material(), lava]:
		var rock := MeshInstance3D.new()
		rock.mesh = Section.Population.mesh_for("sandstone_scree")
		rock.material_override = paint
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		models.add_child(rock)


func retain_paints(paints: Array[Material]) -> void:
	# Les programmes des matériaux standard peuvent disparaître avec la
	# dernière référence. Conserver les peintures seules, jamais les acteurs.
	var seen := {}
	for part: GeometryInstance3D in models.find_children("*", "GeometryInstance3D", true, false):
		if part.material_override is StandardMaterial3D:
			seen[part.material_override] = true
		elif part is MeshInstance3D and part.mesh:
			for i in part.mesh.get_surface_count():
				var material := part.get_active_material(i) as StandardMaterial3D
				if material:
					seen[material] = true
	paints.append_array(seen.keys())


func _geometry() -> Array[GeometryInstance3D]:
	# Activer les effets normalement masqués jusqu'au premier tir, même si
	# leur parent est lui-même caché. Ne jamais modifier un lot partagé.
	var geometry: Array[GeometryInstance3D] = []
	for node: Node3D in models.find_children("*", "Node3D", true, false):
		if node is Light3D:
			if not node is DirectionalLight3D:
				node.hide()
			continue
		node.show()
		if not node is GeometryInstance3D:
			continue
		if node is MultiMeshInstance3D:
			var source: MultiMesh = node.multimesh
			if not source or not source.mesh:
				continue
			# Les aperçus déjà réduits à une particule conservent leur couleur
			# et les paramètres de leur shader, dont le rayon de la traînée.
			if source.instance_count != 1 or source.visible_instance_count == 0:
				node.multimesh = PaintedMesh.preview_batch(source)
		elif node is MeshInstance3D and not node.mesh:
			continue
		# Certains accessoires et débris sont initialement hors champ.
		node.extra_cull_margin = maxf(node.extra_cull_margin, 48.0)
		node.layers = 0
		geometry.append(node)
	return geometry


func draw(progress: Callable) -> void:
	var geometry := _geometry()
	# Les variantes GL distinguent phares, lampadaires et leur combinaison.
	# Éclairer tous les objets de la même façon, quelle que soit leur position.
	var spot := SpotLight3D.new()
	spot.transform = camera.transform
	spot.spot_range = 120.0
	spot.spot_angle = 80.0
	models.add_child(spot)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 100.0
	models.add_child(lamp)
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var lights := [3, 1, 2, 0] if compatibility else [3, 0]
	render_target_update_mode = UPDATE_ALWAYS
	for phase in lights.size():
		spot.visible = (lights[phase] & 1) != 0
		lamp.visible = (lights[phase] & 2) != 0
		var count := 4 if progress.is_valid() else geometry.size()
		var shown := 0
		while shown < geometry.size():
			var before := Time.get_ticks_msec()
			var end := mini(shown + count, geometry.size())
			# Les calques permettent de dessiner une roue même quand la caisse
			# est déjà passée, sans redessiner toute la flotte à chaque image.
			for i in range(shown, end):
				geometry[i].layers = 1
			await RenderingServer.frame_post_draw
			for i in range(shown, end):
				geometry[i].layers = 0
			shown = end
			if progress.is_valid():
				count = maxi(4, count >> 1) if Time.get_ticks_msec() - before > 45 else mini(256, count * 2)
				var fraction := (phase + float(shown) / geometry.size()) / lights.size()
				progress.call(lerpf(0.50, 0.97, fraction))
	queue_free()
