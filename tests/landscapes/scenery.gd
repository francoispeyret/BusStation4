extends "giants.gd"

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Section := preload("res://view/biomes/road_section.gd")
const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const SeatedCat := preload("res://view/giants/seated_cat.gd")
const Square := preload("res://view/giants/clock_square.gd")
const Fennec := preload("res://view/giants/fennec.gd")
const Turtle := preload("res://view/giants/turtle.gd")
const HermitCrab := preload("res://view/giants/hermit_crab.gd")
const Hen := preload("res://view/giants/hen.gd")
const FlamingoPond := preload("res://view/giants/flamingo_pond.gd")
const ButterflyGorge := preload("res://view/giants/butterfly_gorge.gd")
const RabbitHill := preload("res://view/giants/rabbit_hill.gd")


func check_giant_scenery() -> void:
	var paint := StandardMaterial3D.new()
	for wide: bool in [false, true]:
		var run := Run.new(true, true, wide)
		run.start(27)
		# Deux cycles complets pour vérifier les mêmes décors sur des courbes différentes.
		var cycle := Run.Giants.INTERVAL * GIANT_NODES.size()
		for marker in range(Run.Giants.FIRST_LAP, 2 * cycle, Run.Giants.INTERVAL):
			var giant := run.giant_for_lap(marker)
			var expected: String = GIANT_NODES[marker % cycle]
			var center := Run.Giants.center_z(marker)
			var chunk := floori(center / Section.CHUNK)
			var actors := 0
			var mills := 0
			for index in range(chunk - 1, chunk + 2):
				var section := Section.new()
				section.begin_build(run, index, paint)
				# Épuiser le budget, puis finir sans échéance comme lors d’un saut de position.
				for step in 40:
					if section.advance_build(1, 1) or (section.population and section.population._placing):
						break
				var plot := section.population
				_check(plot != null and plot._placing, "Le placement du décor peut être suspendu")
				for step in 25:
					if section.advance_build():
						break
				_check(section._course == null and not plot._placing, "Le placement du décor reprend et s’achève")
				actors += plot.find_children(expected, "Node3D", true, false).size()
				if index == chunk:
					if giant.id == "cat":
						_check_cat_square(plot, center)
					elif giant.id == "stag":
						_check_stag_clearing(plot, center)
					elif giant.id == "turtle":
						_check_turtle_lake(plot, center)
					elif giant.id == "fennec":
						_check_fennec_oasis(plot, center)
					elif giant.id == "hermit_crab":
						_check_hermit_shore(plot, center)
					elif giant.id == "whale":
						var whale := plot.get_node_or_null("Baleine") as Node3D
						_check(whale != null and absf(plot.start - whale.position.z - center) < 0.001
							and absf(whale.position.x - Road.road_x(center)) < 0.001,
							"Le saut de la Baleine est centré sur le Pont à mi-parcours")
					elif giant.id == "moth":
						var tower := plot.get_node("TourPapillon") as Node3D
						_check(absf(plot.start - tower.position.z - center) < 0.001
							and tower.position.x > Road.road_x(center) + run.drivable_half_width
							and tower.basis.z.z < 0.0, "La façade regarde l’arrivée des bus, à droite à mi-parcours")
					elif giant.id == "rabbit":
						_check_rabbit(plot, center)
					elif giant.id == "hen":
						_check_hen(plot, center)
					elif giant.id == "flamingo":
						_check_flamingo(plot, center)
					elif giant.id == "octopus":
						_check_octopus(plot, center)
					elif giant.id == "elephant":
						_check_elephant(plot, center)
					elif giant.id == "butterfly":
						_check_butterfly(plot, center)
				var ram := plot.get_node_or_null("Bélier") as Node3D
				if ram:
					_check(absf(plot.start - ram.position.z - center) < 0.001
						and ram.position.x < Road.road_x(center) - run.drivable_half_width, "Bélier au milieu et hors chaussée")
					var neck := ram.get_node("Cou") as Node3D
					run.road_z = center
					plot.animate(0.0, false)
					var idle := neck.transform
					plot.animate(4.0, false)
					_check(neck.transform != idle, "Le bélier lève la tête")
					plot.animate(0.0, false)
					_check(neck.transform == idle, "Le temps de course suffit pour rejouer la pose")
				mills += plot._sails.size()
				section.free()
			_check(actors == 1, "Une seule instance de %s entre les tronçons du tour %d" % [expected, marker])
			if giant.id == "ram":
				_check(mills == 1, "Un seul moulin auprès du Bélier au tour %d" % marker)


func _check_hen(plot: Section.Population, center: float) -> void:
	var hen := plot.get_node("Poule") as Hen
	_check(absf(plot.start - hen.position.z - center) < 0.001 and hen.position.x < Road.road_x(center),
		"La Poule se tient à gauche de la route à mi-parcours")
	var rig := hen._rig
	var skin := rig.get_node("Body") as MeshInstance3D
	_check_facets(skin.mesh, "La Poule")
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(skin, rig, Transform3D.IDENTITY)
	plot.animate(2.1, false)
	var raised := SkeletonCheck.poses(rig)
	for bone in ["WingLeft", "WingRight", "Chest", "Head", "LowerBeak"]:
		var joint := rig.find_bone(bone)
		_check(joint >= 0 and raised[joint] != rest[joint], "Articulation de la Poule en mouvement " + bone)
	var moved := SkeletonCheck.vertices_at_pose(skin, rig, Transform3D.IDENTITY)
	var drift := 0.0
	for i in points.size():
		if points[i].y < 0.2:
			drift = maxf(drift, points[i].distance_to(moved[i]))
	_check(drift < 0.001, "La Poule reste assise quand elle déploie les ailes")
	plot.animate(2.5, true)
	_check(SkeletonCheck.poses(rig) == rest, "Les animations réduites figent la Poule")
	plot.animate(2.1, false)
	_check(SkeletonCheck.poses(rig) == raised, "Le battement d’ailes suit le temps de course")


func _check_butterfly(plot: Section.Population, center: float) -> void:
	var gorge := plot.grid.giant_site as ButterflyGorge
	var butterfly := gorge.butterfly
	_check(butterfly != null and absf(plot.start - butterfly.position.z - center) < 0.001,
		"Le Papillon se pose à mi-parcours dans le Canyon")
	if not butterfly:
		return
	var rig := butterfly._rig
	var skin := rig.get_node("Body") as MeshInstance3D
	_check(skin.mesh.get_surface_count() == 2 and skin.get_surface_override_material(1).get_shader_parameter("underside"),
		"Le revers à ocelles et le dessus irisé utilisent deux textures distinctes")
	plot.animate(0.0, false)
	var open := SkeletonCheck.poses(rig)
	var pose := butterfly.transform * butterfly.THORAX
	var spread := SkeletonCheck.bounds(skin, rig, butterfly.THORAX)
	plot.animate(butterfly.PERIOD * 0.5, false)
	var raised := SkeletonCheck.bounds(skin, rig, butterfly.THORAX)
	_check(spread.size.x > 39.0 and raised.size.x < 9.0 and raised.end.y > 27.1 and raised.end.y < 32.0,
		"À la fermeture, les ailes dépassent légèrement la crête")
	for instant: float in [0.0, 1.3, 2.6]:
		plot.animate(instant, false)
		var margin := INF
		for point in SkeletonCheck.vertices_at_pose(skin, rig, pose):
			margin = minf(margin, Road.road_x(plot.start - point.z) - plot.run.drivable_half_width - point.x)
		_check(margin > 0.0, "Les ailes ne survolent jamais les voies")
	plot.animate(1.3, true)
	_check(SkeletonCheck.poses(rig) == open, "Les animations réduites gardent les ailes déployées")


func _check_rabbit(plot: Section.Population, center: float) -> void:
	var hill := plot.grid.giant_site as RabbitHill
	var rabbit := hill.rabbit
	_check(rabbit != null and absf(plot.start - rabbit.position.z - center) < 0.001,
		"Le Lapin est au milieu de la section Neige")
	if not rabbit:
		return
	var rig := rabbit._rig
	var skin := rig.get_node("Body") as MeshInstance3D
	_check_facets(skin.mesh, "Le Lapin")
	_check(skin.material_override.shader == preload("res://view/giants/cat.gdshader"),
		"Le pelage du Lapin conserve ses facettes après déformation")
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(skin, rig, Transform3D.IDENTITY)
	plot.animate(2.7, false)
	var raised := SkeletonCheck.poses(rig)
	for bone in ["EarLeft", "EarRight", "Chest", "Head", "Muzzle"]:
		var joint := rig.find_bone(bone)
		_check(joint >= 0 and raised[joint] != rest[joint], "Articulation du Lapin en mouvement " + bone)
	var moved := SkeletonCheck.vertices_at_pose(skin, rig, Transform3D.IDENTITY)
	var feet := [false, false, false, false]
	var drift := 0.0
	var margin := INF
	for i in points.size():
		var vertex := points[i]
		var point := rabbit.transform * vertex
		var z := plot.start - point.z
		margin = minf(margin, point.x - Road.road_x(z) - plot.run.drivable_half_width)
		if vertex.y < 0.10:
			drift = maxf(drift, vertex.distance_to(moved[i]))
			var gap := point.y - plot.grid.height(point.x, z)
			if gap > -0.16 and gap < 0.02:
				feet[int(vertex.x > 4.0) * 2 + int(vertex.z > 0.0)] = true
	_check(not feet.has(false) and drift < 0.001 and margin > 0.0,
		"Quatre appuis dans la neige à droite de la route, même pendant le mouvement")
	for instant: float in [5.5, 7.0, 9.0]:
		plot.animate(instant, false)
		_check(SkeletonCheck.poses(rig) == rest, "Le Lapin se repose plusieurs secondes")
	plot.animate(2.7, true)
	var energy := rabbit._glow.light_energy
	plot.animate(6.5, true)
	_check(energy > 0.0 and energy == rabbit._glow.light_energy and SkeletonCheck.poses(rig) == rest,
		"Les animations réduites figent la lumière des oreilles et la pose du Lapin")


func _check_stag_clearing(plot: Section.Population, center: float) -> void:
	var stag := plot.get_node_or_null("Cerf") as Node3D
	_check(stag != null and plot.grid.giant_site != null and plot.grid.giant_site.stag == stag
		and absf(plot.start - stag.position.z - center) < 0.001, "Le Cerf occupe la clairière à mi-parcours")
	if not stag:
		return
	var body := stag.find_child("Body", true, false) as MeshInstance3D
	var clearance := Road.road_x(center) - stag.position.x
	# Les sabots peuvent se trouver de part et d’autre de la limite du tronçon.
	for vertex: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var point := stag.transform * vertex
		var z := plot.start - point.z
		if point.y < 4.2:
			clearance = minf(clearance, Road.road_x(z) - point.x)
		if vertex.y < 0.01:
			var gap := point.y - plot.grid.height(point.x, z)
			_check(gap > -0.3 and gap < 0.06, "Les sabots du Cerf reposent sur le relief de la clairière")
	_check(clearance > plot.run.drivable_half_width, "Le Cerf laisse la chaussée et l’accotement dégagés")


func _check_cat_square(plot: Section.Population, center: float) -> void:
	_check(plot.grid.giant_site != null and plot.grid.village.quarter >= 0
		and plot.find_child("Chat", true, false) != null, "Le tronçon central accueille le Chat au Village")
	var place := plot.get_node("PlaceHorloge") as Node3D
	_check(absf(plot.start - place.position.z - center) < 0.001, "Place à mi-parcours")
	# Inclure le débattement de la queue et contrôler la chaussée dans les virages.
	var cat := place.get_node("Chat") as SeatedCat
	var body := cat._rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Chat du Village")
	var tower := place.get_node("Beffroi") as MeshInstance3D
	var footprint := (place.transform * cat.transform) * body.mesh.get_aabb().grow(1.2)
	for surface in tower.mesh.get_surface_count():
		for point: Vector3 in tower.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			footprint = footprint.expand(place.transform * point)
	_check(cat.position.y + body.mesh.get_aabb().end.y > tower.mesh.get_aabb().end.y,
		"Les oreilles du Chat dépassent le beffroi")
	for depth in range(floori(footprint.position.z), ceili(footprint.end.z) + 1):
		_check(footprint.end.x < Road.road_x(plot.start - depth) - plot.run.drivable_half_width,
			"La place et le chat restent à gauche de la chaussée")
	plot.run.road_z = center - 50.0
	plot.animate(0.0, true)
	var rest := SkeletonCheck.poses(cat._rig)
	plot.animate(1.4, false)
	var head := cat._rig.get_bone_pose(cat._head)
	_check(cat._rig.get_bone_pose(cat._chest) != rest[cat._chest]
		and cat._rig.get_bone_pose(cat._tail) != rest[cat._tail], "Le Chat respire et remue la queue")
	_check_cat_feet(cat, body)
	plot.run.road_z = center
	plot.animate(1.4, false)
	_check(cat._rig.get_bone_pose(cat._head) != head, "Le Chat tourne la tête au passage du bus")
	_check(_cat_eyes_follow_head(cat), "Les deux yeux du Chat restent solidaires de la tête au passage du bus")
	plot.animate(4.0, true)
	_check(SkeletonCheck.poses(cat._rig) == rest, "Les animations réduites figent le Chat sur la place")
	plot.animate(5.8, false)
	_check_cat_feet(cat, body)
	var walkers := 0
	for actor in plot._animated:
		if actor.motion == "stroll":
			walkers += 1
			var z := plot.start - actor.position.z
			_check(absf(actor.position.x - Road.road_x(z)) > plot.run.drivable_half_width,
				"Les piétons restent sur le trottoir devant le Chat")
	_check(walkers > 0, "La place du Chat conserve ses piétons")


func _cat_eyes_follow_head(cat: SeatedCat) -> bool:
	var eyes := cat._rig.get_node_or_null("Eyes") as MeshInstance3D
	if not eyes or not eyes.skin or eyes.get_node_or_null(eyes.skeleton) != cat._rig:
		return false
	var vertices: PackedVector3Array = eyes.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var posed := SkeletonCheck.vertices_at_pose(eyes, cat._rig, Transform3D.IDENTITY)
	var head := cat._rig.get_bone_pose(cat._head) * cat._rig.get_bone_rest(cat._head).affine_inverse()
	for i in vertices.size():
		if posed[i].distance_to(head * vertices[i]) > 0.001:
			return false
	return not vertices.is_empty()


func _check_cat_feet(cat: SeatedCat, body: MeshInstance3D) -> void:
	var points := SkeletonCheck.vertices_at_pose(body, cat._rig, Transform3D.IDENTITY)
	var supports := [false, false, false, false]
	var on_square := true
	for point in points:
		var local := cat.transform * point
		if local.y < Square.PAVEMENT - 0.01 or local.z < Square.FACADE + 1.25 or local.z > 16.0:
			on_square = false
		if local.y > Square.PAVEMENT + 0.03:
			continue
		if point.z < -4.0:
			supports[0] = true
		elif point.z > 9.0:
			supports[1] = true
		elif point.z > 3.5 and point.x > 0.5:
			supports[2 if point.x < 4.0 else 3] = true
	_check(on_square and not supports.has(false),
		"Le bassin, la queue et les deux pattes avant restent sur les dalles, à l’écart des façades")


func _check_turtle_lake(plot: Section.Population, center: float) -> void:
	var turtle := plot.get_node_or_null("Tortue") as Turtle
	_check(turtle != null and absf(plot.start - turtle.position.z - center) < 0.001,
		"La Tortue apparaît à mi-parcours sur le tronçon central")
	if not turtle:
		return
	var rig := turtle._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "La Tortue")
	plot.run.road_z = center
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	plot.animate(4.0, false)
	var raised := SkeletonCheck.poses(rig)
	_check(turtle._water.visible and turtle._water._drops.visible_instance_count > 0
		and turtle._water._rings.visible_instance_count > 0, "Les gouttes forment des cercles sur le lac")
	var moved := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	var feet := [-1, -1, -1, -1]
	var beak := 0
	var rigid := true
	var margin := INF
	for i in points.size():
		var point := points[i]
		if point.x > points[beak].x:
			beak = i
		if point.x < 5.0 and point.y > 12.0 and point.distance_to(moved[i]) > 0.001:
			rigid = false
		# Le point le plus bas de chaque quadrant donne le dessous d’une patte.
		var foot := int(point.x > 0.0) + 2 * int(point.z > 0.0)
		var lowest: int = feet[foot]
		if lowest < 0 or point.y < points[lowest].y:
			feet[foot] = i
		for vertex: Vector3 in [point, moved[i]]:
			var world := turtle.transform * vertex
			margin = minf(margin, Road.road_x(plot.start - world.z) - plot.run.drivable_half_width - world.x)
	_check(margin > 0.0, "La Tortue reste à gauche de l’accotement pendant le mouvement")
	_check(rigid and moved[beak].y > points[beak].y + 0.1, "La Tortue lève le bec sans déformer sa carapace")
	_check(not feet.has(-1), "Quatre pattes distinctes sous la carapace")
	for foot in feet.size():
		var i: int = feet[foot]
		if i < 0:
			continue
		var sole := turtle.transform * points[i]
		var z := plot.start - sole.z
		var floor_y := plot.grid._facet_height(sole.x, z)
		var water := plot.grid.water_height("mesa", z)
		_check(water > floor_y + 1.0, "Le bassin s’étend sous les quatre pattes")
		if foot == 3:
			_check(sole.y > water and moved[i].distance_to(points[i]) > 0.1,
				"La patte avant proche du bus se déplace au-dessus du lac")
		else:
			_check(absf(sole.y - floor_y) < 0.06 and moved[i].distance_to(points[i]) < 0.001,
				"Les trois appuis restent fixes sur le fond du lac")
	for time: float in [11.0, 12.0]:
		plot.animate(time, false)
		_check(SkeletonCheck.poses(rig) == rest, "La Tortue revient au repos avant le cycle suivant")
	plot.animate(16.0, false)
	_check(SkeletonCheck.poses(rig) == raised, "Le mouvement de la Tortue est reproductible")
	plot.animate(4.0, true)
	_check(SkeletonCheck.poses(rig) == rest and not turtle._water.visible,
		"Les animations réduites immobilisent la Tortue et masquent ses remous")


func _check_fennec_oasis(plot: Section.Population, center: float) -> void:
	var fox := plot.get_node_or_null("Fennec") as Fennec
	_check(fox != null and absf(plot.start - fox.position.z - center) < 0.001,
		"Le Fennec arrive au centre du tour")
	if not fox:
		return
	var rig := fox._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Fennec")
	var material := body.material_override as ShaderMaterial
	_check(material and material.shader == preload("res://view/giants/cat.gdshader"),
		"Les facettes du Fennec suivent le squelette comme celles du Chat")
	plot.run.road_z = center
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	plot.animate(3.0, false)
	var pose := SkeletonCheck.poses(rig)
	for bone: String in ["Head", "EarLeft", "EarRight"]:
		var joint := rig.find_bone(bone)
		_check(joint >= 0 and pose[joint] != rest[joint], "Articulation du Fennec en mouvement : " + bone)
	var moved := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	# Repères locaux du dessous des quatre pattes, loin du ventre et de la queue.
	var toes := [Vector2(-12.0, 3.3), Vector2(-10.1, 0.4), Vector2(5.7, -3.6), Vector2(8.1, -2.7)]
	var contacts := [0, 0, 0, 0]
	var margin := INF
	var drift := 0.0
	for i in points.size():
		var vertex := points[i]
		var point := fox.transform * vertex
		var z := plot.start - point.z
		margin = minf(margin, Road.road_x(z) - plot.run.drivable_half_width - point.x)
		if vertex.y > 0.03:
			continue
		drift = maxf(drift, vertex.distance_to(moved[i]))
		for foot in toes.size():
			if Vector2(vertex.x, vertex.z).distance_squared_to(toes[foot]) < 0.64:
				var gap := point.y - plot.grid._facet_height(point.x, z)
				if gap > -0.16 and gap < 0.05:
					contacts[foot] += 1
	_check(margin > 0.0 and drift < 0.001, "Le Fennec reste hors de la route, pattes et queue immobiles")
	_check(not contacts.has(0), "Les quatre pattes du Fennec reposent sur le sable : %s" % [contacts])
	for t: float in [5.8, 8.0, 10.0]:
		plot.animate(t, false)
		_check(SkeletonCheck.poses(rig) == rest, "Le Fennec se rendort plusieurs secondes")
	plot.animate(Fennec.CYCLE + 3.0, false)
	_check(SkeletonCheck.poses(rig) == pose, "Le cycle du Fennec se répète à l’identique")
	plot.animate(3.0, true)
	_check(SkeletonCheck.poses(rig) == rest, "Les animations réduites immobilisent le Fennec")


func _check_hermit_shore(plot: Section.Population, center: float) -> void:
	var crab := plot.get_node_or_null("Bernard-l’ermite") as HermitCrab
	_check(crab != null and absf(plot.start - crab.position.z - center) < 0.001,
		"Le Bernard-l’ermite se trouve à mi-parcours sur la Plage")
	if not crab:
		return
	var rig := crab._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Bernard-l’ermite")
	plot.run.road_z = center
	plot.animate(0.0, false)
	var lantern := crab._beacon.transform
	for turn in 4:
		plot.animate((turn + 1) * HermitCrab.BEACON_PERIOD / 4.0, false)
		var expected := lantern.basis.rotated(Vector3.UP, (turn + 1) * PI / 2.0)
		_check(crab._beacon.position == lantern.origin and crab._beacon.basis.is_equal_approx(expected),
			"Le faisceau balaie les quatre directions sans déplacer la lanterne")
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	plot.animate(5.0, false)
	var lifted := SkeletonCheck.poses(rig)
	var moved := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	var rigid := true
	var margin := INF
	var tip := 0
	var feet := [-1, -1, -1, -1, -1, -1]
	for i in points.size():
		var p := points[i]
		if p.x > points[tip].x:
			tip = i
		if p.x < 6.0 or p.y > 19.0:
			rigid = rigid and moved[i].distance_to(p) < 0.001
		if p.y < 0.15 and p.x < 9.0:
			# Les trois appuis de chaque côté, hors de la grande pince.
			var leg := int(p.x > -6.0) + int(p.x > 2.0) + 3 * int(p.z > 0.0)
			if feet[leg] < 0 or p.y < points[feet[leg]].y:
				feet[leg] = i
		for point: Vector3 in [p, moved[i]]:
			var world := crab.transform * point
			margin = minf(margin, world.x - Road.road_x(plot.start - world.z) - plot.run.drivable_half_width)
	_check(margin > 0.0, "Les deux pinces restent à droite de la chaussée")
	_check(rigid and moved[tip].y > points[tip].y + 2.0, "La pince se lève sans déformer la coquille ni le phare")
	_check(crab._water.visible and crab._water._drops.visible_instance_count > 0
		and crab._water._rings.visible_instance_count > 0, "L’eau qui s’égoutte de la pince forme des cercles")
	_check(not feet.has(-1), "Six appuis distincts sous la coquille")
	for i: int in feet:
		if i < 0:
			continue
		var sole := crab.transform * points[i]
		var z := plot.start - sole.z
		var seabed := plot.grid._facet_height(sole.x, z)
		_check(absf(sole.y - seabed) < 0.06 and plot.grid.water_height("beach", z) > seabed + 1.0
			and moved[i].distance_to(points[i]) < 0.001, "Chaque patte reste posée sur le sable sous l’eau")
	for bone: String in ["EyeNear", "EyeFar", "FeelerNear", "FeelerFar"]:
		var joint := rig.find_bone(bone)
		_check(joint >= 0 and lifted[joint] != rest[joint], "Les pédoncules et antennes s’animent")
	plot.animate(HermitCrab.CYCLE - 0.5, false)
	_check(SkeletonCheck.poses(rig) == rest, "Le Bernard-l’ermite revient au repos avant la fin du cycle")
	plot.animate(HermitCrab.CYCLE + 5.0, false)
	_check(SkeletonCheck.poses(rig) == lifted, "Le mouvement du Bernard-l’ermite est reproductible")
	plot.animate(5.0, true)
	_check(SkeletonCheck.poses(rig) == rest and not crab._water.visible
		and crab._beacon.transform.is_equal_approx(lantern),
		"Le mode réduit immobilise le Bernard-l’ermite et le faisceau et masque les gouttes")


func _check_flamingo(plot: Section.Population, center: float) -> void:
	var site := plot.grid.giant_site as FlamingoPond
	var bird := site.flamingo
	_check(bird != null and absf(plot.start - bird.position.z - center) < 0.001,
		"Un seul Flamant au centre du tour des Salines")
	if not bird:
		return
	var body := bird._rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Flamant")
	bird.sample(0.0, false)
	var lifted := bird.beak
	_check(lifted.y > bird.WATERLINE + 8.0 and bird._waves._rings.visible_instance_count == 0,
		"Le bec levé ne déclenche pas les cercles")
	bird.sample(3.4, false)
	var contact := bird.beak
	var pose := SkeletonCheck.poses(bird._rig)
	var points := SkeletonCheck.vertices_at_pose(body, bird._rig, Transform3D.IDENTITY)
	var low := Vector3(0, INF, 0)
	var planted := INF
	var folded := INF
	for p in points:
		if p.z > 15.0 and p.y < low.y:
			low = p
		if p.x < 0.0:
			planted = minf(planted, p.y)
		elif p.z < 10.0:
			folded = minf(folded, p.y)
	_check(absf(planted) < 0.002 and folded > bird.WATERLINE + 2.0, "Une palme fixe sur le fond, l'autre repliée")
	_check(low.distance_to(bird.impact) < 0.004 and contact.distance_to(low) < 0.004
		and absf((bird.transform * low).y - site.WATER_Y) < 0.004, "Le bord noir du bec atteint la saumure")
	_check(bird._waves._rings.visible_instance_count >= 2 and bird._foot._rings.visible_instance_count > 0,
		"Les cercles du bec se distinguent du remous de la cheville")
	bird.sample(0.0, true)
	var rest := SkeletonCheck.poses(bird._rig)
	bird.sample(6.7, true)
	_check(SkeletonCheck.poses(bird._rig) == rest, "Le Flamant conserve sa pose en animations réduites")
	bird.sample(3.4, false)
	_check(SkeletonCheck.poses(bird._rig) == pose, "La pose du Flamant se reconstruit au temps de la course")


func _check_elephant(plot: Section.Population, center: float) -> void:
	const Plain := preload("res://view/giants/elephant_plain.gd")
	var site := plot.grid.giant_site as Plain
	var elephant := site.elephant
	_check(elephant != null and absf(plot.start - elephant.position.z - center) < 0.001,
		"L’Éléphant arrive au milieu de la Savane")
	if not elephant:
		return
	var rig := elephant._rig
	var skin := rig.get_node("Body") as MeshInstance3D
	_check_facets(skin.mesh, "L’Éléphant")
	_check(elephant.get_node("JeuneBaobab").position == elephant.PLANT, "La trompe vise le plant")
	var first := elephant._spout_at(0.0).origin
	var shower := elephant.get_node("Averse") as MultiMeshInstance3D
	var rain_material := shower.material_override as ShaderMaterial
	_check(shower.multimesh.instance_count == 256 and shower.multimesh.use_custom_data,
		"Les huit filets d’arrosage conservent chacun 32 gouttes")
	for t: float in [0.0, 1.3, 1.316, 3.4, 1.3]:
		plot.animate(t, false)
		var spouts: PackedVector4Array = rain_material.get_shader_parameter(&"spouts")
		var period := elephant.FALL + elephant.SPLASH
		for i in elephant.STEPS:
			var age := fposmod(t + period * i / elephant.STEPS, period)
			var source := elephant._spout_at(t - age)
			var p := source.origin
			var x := source.basis.x
			var z := source.basis.z
			_check(spouts[3 * i].is_equal_approx(Vector4(p.x, p.y, p.z, age))
				and spouts[3 * i + 1].is_equal_approx(Vector4(x.x, x.y, x.z, 0.0))
				and spouts[3 * i + 2].is_equal_approx(Vector4(z.x, z.y, z.z, 0.0)),
				"Chaque filet retrouve les narines au lâcher, même en marche arrière")
		var nozzle := Transform3D.IDENTITY
		for bone in elephant._chain:
			nozzle = nozzle * rig.get_bone_pose(bone)
		var spout := elephant._spout_at(t)
		_check(spout.is_equal_approx(nozzle) and (t == 0.0 or first.distance_to(nozzle.origin) > 0.5),
			"La pluie part du repère animé WaterOrigin")
		var leaves := elephant._flight(nozzle.origin, elephant.PLANT, 0.83) - elephant.PLANT
		_check(leaves.y > 5.2 and leaves.y < 6.0 and Vector2(leaves.x, leaves.z).length() < 1.0
			and elephant._flight(nozzle.origin, elephant.PLANT, elephant.FALL).is_equal_approx(elephant.PLANT),
			"Le jet traverse les feuilles avant de toucher la terre")
		var feet := {}
		for point in SkeletonCheck.vertices_at_pose(skin, rig, Transform3D.IDENTITY):
			if point.y < 0.08:
				var p := elephant.transform * point
				var z := plot.start - p.z
				var offset := Section.Terrain.base_offset(p.x - Road.road_x(z), plot.run)
				if absf(site.height(0.0, offset, z) - p.y) < 0.06:
					feet[Vector2(signf(point.x + 8.0), signf(point.z))] = true
		_check(feet.size() == 4, "Les quatre pieds conservent leur appui sur la plaine")
	plot.animate(0.0, false)
	var pose := SkeletonCheck.poses(rig)
	var rain: PackedVector4Array = rain_material.get_shader_parameter(&"spouts")
	plot.animate(3.4, false)
	plot.animate(3.0, true)
	_check(pose == SkeletonCheck.poses(rig), "Les animations réduites figent la pose d’arrosage")
	_check(rain == rain_material.get_shader_parameter(&"spouts"),
		"Les animations réduites ramènent la pluie à sa pose initiale")


func _check_octopus(plot: Section.Population, center: float) -> void:
	const Harbor := preload("res://view/giants/octopus_harbor.gd")
	var site := plot.grid.giant_site as Harbor
	var animal := site.octopus
	_check(animal != null and absf(plot.start - animal.position.z - center) < 0.001,
		"La Pieuvre est placée au milieu du Port")
	if not animal:
		return
	var tug := animal.tug
	var arm := animal._body
	_check_facets((arm._rig.get_node("Body") as MeshInstance3D).mesh, "La Pieuvre")
	_check(plot.find_children("Remorqueur", "MeshInstance3D", true, false).size() == 1,
		"Un seul bateau appartient au bras porteur")
	_check(arm.cradle_at(0.0).distance_to(arm.PICKUP) < 0.005, "Le bras attend au niveau de la quille")
	var last := Vector3.ZERO
	for t: float in [0.2, 1.1, 3.199, 3.2, 3.201, 4.4, 5.2, 6.1]:
		animal.sample(t, false, animal.APPROACH - t * animal.PACE)
		_check(tug == animal.tug and tug.basis.is_equal_approx(Basis.IDENTITY),
			"La même coque reste horizontale de la traversée au levage")
		if t < animal.SAIL:
			_check(animal._wake.visible and absf(tug.position.y + 0.40) < 0.005
				and (t < 1.0 or tug.position.x > last.x), "Le sillage suit le remorqueur à flot")
		else:
			_check(not animal._wake.visible and tug.position.is_equal_approx(arm.cradle()),
				"Le berceau vient sous la quille et interrompt le sillage")
			if t < 3.21:
				_check(last.distance_to(tug.position) < 0.003, "La prise ne crée aucun saut")
		var point := animal.transform * tug.position
		_check(point.x - plot.Grid.center_at(plot.start - point.z) > plot.run.drivable_half_width + 10.0,
			"La coque reste dans le bassin")
		last = tug.position
	_check(tug.position.is_equal_approx(arm.RAISED) and animal._drips._rings.visible_instance_count > 0
		and animal._drips._drops.visible_instance_count > 0, "Les filets atteignent l’eau pendant le levage")
	var water := animal._drips
	var impact := water._release[0] + sqrt(2.0 * water._sources[0].y / water.GRAVITY)
	water.sample(impact - 0.01, 0.0)
	_check(water._rings.visible_instance_count == 0, "Aucun cercle avant le premier impact")
	water.sample(impact + 0.01, 0.0)
	_check(water._rings.visible_instance_count == 1, "Le premier cercle apparaît au contact de l’eau")
	animal.sample(1.0, true, 153.0)
	var still := arm._rig.get_bone_pose(arm._head)
	animal.sample(22.0, true, -12.0)
	_check(still == arm._rig.get_bone_pose(arm._head) and tug.position.is_equal_approx(last),
		"En mouvement réduit, le bateau reste levé et le regard stable")
	var section := plot.get_parent() as Section
	var first: Run = plot.run
	var partner := Run.new(true, true, first.lanes.size() == 5)
	partner.start(27)
	partner.road_z = partner._road_z_at_course(Road.z_at_distance(Road.metres_at_z(center) - 96.0))
	section.resume_build(partner)
	plot.animate(1.2, false)
	_check(animal._wake.visible, "Le sillage suit le nouveau pilote après le relais")
	partner.road_z = partner._road_z_at_course(center)
	plot.animate(5.8, false)
	_check(tug == animal.tug and tug.position.is_equal_approx(arm.RAISED), "Le même bateau termine le levage après le relais")
	section.resume_build(first)
