extends SceneTree
## Contrôle la bibliothèque embarquée dans la scène de conduite, sans ouvrir de sauvegarde.
const Run := preload("res://arcade/run.gd")
const Stage := preload("res://view/coach_stage.gd")
const Catalogue := preload("res://ui/hangar/catalogue.gd")
const Display := preload("res://view/hangar/display_coach.gd")
const Hangar := preload("res://view/hangar/hangar.gd")
const Store := preload("res://ui/cabinet_store.gd")

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		_failed = true


func _test() -> void:
	_check_paint_batch()
	var stage := Stage.new()
	root.add_child(stage)
	var run := Run.new(false, false)
	var count := 0
	var fleet: Array = Stage.MODELS.get_meta("fleet")
	_check(fleet.size() == 19 and fleet.size() == Store.COACHES.size(), "Les 19 bus du garage sont présents.")
	for id: String in Store.COACHES:
		run.start(27)
		run.time = 0.4
		run.speed = 72.0
		stage.set_coach(id)
		stage.reduced_motion = false
		_check(stage.coach_id == id and stage._coach_parts[0].mesh.resource_name == id, id + " — caisse")
		_check(stage.wheels.size() == stage.model.wheels.size(), id + " — nombre de roues")
		for caster in stage._shadow_casters:
			var part := caster.get_parent() as MeshInstance3D
			_check(caster.mesh.get_surface_count() == 1 and caster.mesh.get_faces() == part.mesh.get_faces(),
				id + " — une surface d’ombre avec les mêmes triangles pour " + part.mesh.resource_name)
		count += stage.wheels.size()
		_check_spell_slots(stage.model)
		for direction: float in [-1.0, 1.0]:
			run.steer = direction
			run.road_z += 0.42
			stage.render_run(run)
			_check_wheels(stage, run)
		_check_lights(stage, run)
		_check_motion(stage, run)
		_check_maneuver(stage.model)
		_check_styles(stage, run)
		await process_frame
	_check(count == 82, "82 roues attendues, %d montées." % count)
	stage.free()
	_check_hangar_entry(fleet)
	if not _failed:
		print("Flotte validée — %d bus, %d roues, 570 peintures, 190 jeux de roues et 190 livrées." % [fleet.size(), count])
	quit(1 if _failed else 0)


func _check_paint_batch() -> void:
	# Les calculs parallèles ne doivent modifier ni les pigments ni les UV.
	var source := Stage.MODELS.get_item_mesh(Stage.MODELS.find_item_by_name("alpin"))
	var reference := Stage.PaintedMesh.standard(source.duplicate())
	var batch := Stage.PaintedMesh.new()
	batch.add_standard(source)
	batch.add_standard(source)
	batch.start()
	batch.finish()
	_check(source.has_meta(&"oil_standard"), "La peinture est déjà disponible après le calcul du lot")
	var prepared := Stage.PaintedMesh.standard(source)
	_check(prepared.get_surface_count() == reference.get_surface_count(), "Surfaces du bus conservées")
	for i in reference.get_surface_count():
		_check(prepared.surface_get_arrays(i) == reference.surface_get_arrays(i),
			"Peinture parallèle identique sur la surface %d" % i)


func _check_maneuver(model: Dictionary) -> void:
	var bus := Display.new()
	bus.mount(model, Vector3i.ZERO)
	root.add_child(bus)
	var parked := bus.transform
	for departing in [true, false]:
		var sign := 1.0 if departing else -1.0
		bus.drive(3.0, departing)
		var previous: Array[Transform3D] = []
		for wheel in bus._wheels:
			previous.append(wheel.global_transform)
		bus.drive(3.0 + sign * .1, departing)
		for i in model.wheels.size():
			var wheel := bus._wheels[i]
			var axle: Dictionary = model.wheels[i]
			var label := "%s — roue %d en %s" % [model.id, i, "sortie" if departing else "marche arrière"]
			var delta := wheel.global_position - previous[i].origin
			delta.y = 0.0
			# Le moyeu avance perpendiculairement à l'axe du pneu braqué.
			if axle.front:
				_check(wheel.basis.x.z * sign < -.15 and absf(delta.normalized().dot(wheel.global_basis.x)) < .025,
					label + " suit le virage")
			else:
				_check(is_zero_approx(wheel.basis.x.z), label + " reste droite sur son essieu arrière")
			var rotation := previous[i].basis.inverse() * wheel.global_basis
			var roll := atan2(rotation.y.z, rotation.y.y)
			_check(absf(roll * axle.radius * bus.scale.x + sign * delta.length()) < .001,
				label + " roule dans le bon sens sur la distance parcourue")
		if bus._hinge:
			_check(bus._hinge.rotation.y * sign < -.1, "La remorque de La Mue suit le tracteur")
		bus.drive(0.0, departing)
		_check(bus.transform.is_equal_approx(parked) and bus._wheels[0].basis.is_equal_approx(Basis.IDENTITY),
			model.id + " s’arrête dans l’axe avec les roues droites")
	bus.free()


func _check_hangar_entry(fleet: Array) -> void:
	var hangar := Hangar.new()
	root.add_child(hangar)
	var stations := hangar.stations.groups
	var obstacles := stations[0].get_children() + stations[2].get_children()
	# Le premier bus est déjà garé. On le fait donc entrer en dernier.
	for i in range(1, fleet.size() + 1):
		hangar.display(fleet[i % fleet.size()], Vector3i.ZERO, false)
		var bus := hangar._pending
		var parts := bus.find_children("*", "MeshInstance3D", true, false)
		for frame in roundi(Hangar.SWAP_SECONDS * 120):
			hangar._process(1.0 / 120)
			if not bus.visible:
				continue
			for part: MeshInstance3D in parts:
				if part.mesh is PlaneMesh: # Ombre au sol
					continue
				var local := part.global_transform.affine_inverse()
				for obstacle: MeshInstance3D in obstacles:
					var bounds := local * obstacle.global_transform * obstacle.get_aabb()
					if part.get_aabb().intersects(bounds):
						_check(false, "%s touche %s à l’entrée du hangar (image %d)" % [bus.coach_id, obstacle.name, frame])
						hangar.free()
						return
	hangar.free()


func _check_styles(stage: Stage, run: Run) -> void:
	var id := stage.coach_id
	var counts := Store.STYLE_COUNTS
	var paints := Catalogue.options(id, 0)
	var colors := {}
	var names := {}
	for category in 3:
		var options := Catalogue.options(id, category)
		_check(options.size() == counts[category], id + " — taille du catalogue %d" % category)
		if category == 0:
			continue
		var tiles := {}
		for i in options.size():
			var tile := Catalogue.preview(id, category, i) as AtlasTexture
			_check(not options[i].is_empty() and tile.region.has_area()
				and Rect2(Vector2.ZERO, tile.atlas.get_size()).encloses(tile.region), id + " — vignette")
			tiles[tile.region] = true
		_check(tiles.size() == counts[category], id + " — vignettes distinctes")
	var wheels := {}
	var stickers := {}
	var original := stage._coach_parts[0].mesh
	stage.reduced_motion = false
	for i in counts.x:
		var swatch: Dictionary = paints[i]
		colors[swatch.color] = true
		names[swatch.name] = true
		# La première combinaison essaie aussi une illustration avec la peinture de série.
		var style := Vector3i(i, (i + 1) % counts.y, (i + 1) % counts.z)
		stage.set_coach_styles({id: style})
		var body := stage._coach_parts[0]
		var mesh := body.mesh as ArrayMesh
		if i != 0:
			var surface := mesh.surface_find_by_name("Base")
			_check(surface >= 0, id + " — tôle personnalisable")
			if surface >= 0:
				var paint := body.get_active_material(surface) as StandardMaterial3D
				var finish: Vector3 = Catalogue.Paints.FINISHES[swatch.finish]
				_check(paint.albedo_color.is_equal_approx(swatch.color)
					and is_equal_approx(paint.roughness, finish.x) and is_equal_approx(paint.metallic, finish.y),
					"%s — %s en course" % [id, swatch.name])
		if i >= counts.y:
			continue
		run.start(27)
		run.time = .4
		run.steer = 1.
		run.speed = 72.
		run.road_z += .42
		stage.render_run(run)
		_check_wheels(stage, run)
		_check_lights(stage, run)
		if style.z != 0:
			var flank := (stage.trailer_body.mesh if stage.trailer_body else mesh) as ArrayMesh
			var index := flank.surface_find_by_name("Vinyl%d" % style.z)
			_check(index >= 0, id + " — présence du motif")
			if index >= 0:
				var points: PackedVector3Array = flank.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
				var left := 0
				var right := 0
				for point in points:
					if point.x < -stage.model.width * .45:
						left += 1
					if point.x > stage.model.width * .45:
						right += 1
				_check(left > 0 and left == right, id + " — motif sur les deux flancs")
				stickers[hash(points)] = true
		var wheel := stage.wheels[0] as MeshInstance3D
		wheels[hash(wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])] = true
		if i == 1:
			_check_motion(stage, run)
			stage.reduced_motion = false
	_check(colors.size() == counts.x and names.size() == counts.x, id + " — nuancier complet")
	_check(wheels.size() == counts.y and stickers.size() == counts.z - 1, id + " — géométries distinctes")
	stage.set_coach_styles({})
	_check(stage._coach_parts[0].mesh == original, id + " — retour à la carrosserie d’origine")


func _check_spell_slots(model: Dictionary) -> void:
	var slots: Array = model.get("spellSlots", [])
	_check(slots.size() == Run.MAX_SPELL_CAPACITY, model.id + " — trois socles de toit")
	for i in slots.size():
		var slot: Dictionary = slots[i]
		_check((slot.x > 0.0 if i == 1 else slot.x < 0.0) and absf(slot.x) < model.width * 0.5
			and absf(slot.z) < model.length * 0.5 and slot.y > model.taillamp[1] and slot.radius > 0.0,
			model.id + " — zigzag sur le toit")
		for j in i:
			var front: Dictionary = slots[j]
			var gap := Vector2(slot.x - front.x, slot.z - front.z)
			_check(front.z > slot.z and gap.length() >= front.radius + slot.radius,
				model.id + " — socles espacés de l’avant à l’arrière")


func _check_wheels(stage: Stage, run: Run) -> void:
	for i in stage.wheels.size():
		var wheel := stage.wheels[i] as MeshInstance3D
		var axle: Dictionary = stage.model.wheels[i]
		var label := "%s — roue %d" % [stage.coach_id, i]
		var key: String = axle.key
		if stage._style.y > 0:
			key = "Wheel%d%s%d" % [roundi(axle.radius * 100), "L" if axle.x < 0 else "R", stage._style.y]
		_check(wheel.mesh.resource_name == key and stage._treads[i].size() >= 32, label + " et bande de roulement")
		_check(Vector2(wheel.position.x, wheel.position.z).is_equal_approx(Vector2(axle.x, -axle.z)), label + " et pivot")
		# À 72 km/h, le braquage maximal vaut la moitié des 0,28 rad à l’arrêt.
		var yaw := -0.14 * run.steer if axle.front else 0.0
		var expected := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -run.road_z / float(axle.radius))
		_check(wheel.basis.is_equal_approx(expected), label + " et rotation")


func _check_lights(stage: Stage, run: Run) -> void:
	var id := stage.coach_id
	var lenses := {}
	for source: StandardMaterial3D in stage.paints:
		var lens: int = source.get_meta("lens")
		if lens > 0:
			lenses[lens] = stage.paints[source]
	_check(lenses.has(1) and lenses.has(2) and stage.lamps.size() == 2, id + " — montage des feux")
	if not lenses.has(1) or not lenses.has(2):
		return
	_check(is_zero_approx(lenses[1].emission_energy_multiplier), id + " — phares éteints à midi")
	run.set_lighting_hour(0.0)
	stage.render_run(run)
	var rear: float = lenses[2].emission_energy_multiplier
	_check(lenses[1].emission_energy_multiplier > 0.0 and rear > 0.0 and stage._rear_light.visible, id + " — éclairage de nuit")
	for lamp in stage.lamps:
		_check(lamp.light_energy > 0.0 and lamp.position.z < 0.0, id + " — faisceau avant")
	run.braking = true
	stage.render_run(run)
	_check(lenses[2].emission_energy_multiplier > rear, id + " — freinage")


func _check_motion(stage: Stage, run: Run) -> void:
	var id := stage.coach_id
	var joints := stage._joints
	if id in ["nocturne", "belvedere"]:
		Stage.CoachMotion.pose(id, joints, run, false, 1.0)
		_check(joints.has("wiper_left") and joints.has("wiper_right") and not joints.wiper_left.rotation.is_zero_approx()
			and not joints.wiper_right.rotation.is_zero_approx(), id + " — balayage sous la pluie")
		Stage.CoachMotion.pose(id, joints, run, false, 0.0)
		_check(joints.wiper_left.rotation.is_zero_approx() and joints.wiper_right.rotation.is_zero_approx(), id + " — fin de pluie")
	match id:
		"lilas", "licorne", "neon":
			var names: Array = {"lilas": ["bell"], "licorne": ["mane", "tail"], "neon": ["disco"]}[id]
			for key: String in names:
				_check(joints.has(key) and not joints[key].rotation.is_zero_approx(), id + " — mouvement de " + key)
			stage.reduced_motion = true
			stage.render_run(run)
			for key: String in names:
				_check(joints.has(key) and joints[key].rotation.is_zero_approx(), id + " — repos de " + key)
		"ecolier", "bloc", "belvedere":
			# La première desserte de cette graine est à droite.
			run.start(28)
			run.phase = "boarding"
			run.speed = 0.0
			run.passengers.door_open = 1.0
			stage.render_run(run)
			var left := "sign_left" if id == "ecolier" else "door_back"
			var right := "sign_right" if id == "ecolier" else "door_front"
			_check(joints.has(left) and joints.has(right) and joints[left].rotation.y < 0.0
				and joints[right].rotation.y > 0.0, id + " — ouverture au quai droit")
			run.passengers.door_open = 0.0
			stage.render_run(run)
			_check(joints.has(left) and joints.has(right) and joints[left].rotation.is_zero_approx()
				and joints[right].rotation.is_zero_approx(), id + " — fermeture")
		"crs", "pompier":
			var paint := stage._decorative_paint
			_check(paint != null and not is_zero_approx(paint.get_shader_parameter("beacon")), id + " — gyrophare")
