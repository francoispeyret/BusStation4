extends "giants.gd"

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const Whale := preload("res://view/giants/whale.gd")
const Tower := preload("res://view/giants/moth_tower.gd")


func check_models() -> void:
	_check_ram_model()
	_check_cat_model()
	_check_stag_model()
	_check_whale_jump()
	_check_moth()
	_check_salamander()
	_check_bat()


func _check_bat() -> void:
	var model := preload("res://view/giants/bat.gd").new()
	var body := model._rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "La Roussette")
	var fixed := SkeletonCheck.poses(model._rig)
	for time: float in [1.0, 2.5, 6.1]:
		model.sample(time, false, 70.0 - 16.0 * time)
		var points := SkeletonCheck.vertices_at_pose(body, model._rig, model._body.transform)
		var left := INF
		var right := INF
		var low := INF
		for point in points:
			left = minf(left, point.distance_to(Vector3.LEFT * model.HOOK))
			right = minf(right, point.distance_to(Vector3.RIGHT * model.HOOK))
			low = minf(low, point.y)
		_check(left < 0.18 and right < 0.18 and low > -20.0,
			"Les deux crochets gardent leur appui et la tête reste au-dessus du lac")
		_check(SkeletonCheck.poses(model._rig) != fixed, "La Roussette suit le passage du bus")
		model.sample(time, true)
		_check(SkeletonCheck.poses(model._rig) == fixed, "La pose suspendue reste fixe en animations réduites")
	model.free()


func _check_salamander() -> void:
	var model := preload("res://view/giants/salamander.gd").new()
	var body := model._rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "La Salamandre")
	var rest := SkeletonCheck.poses(model._rig)
	model.sample(1.0 - 2.15, false)
	_check(model._thread.visible and model._ring.visible and model._thread.position.is_equal_approx(model.nostrils(1.0)),
		"Le filament part du museau relevé")
	var attached := model._ring.position
	model.sample(0.0, false)
	_check(not model._thread.visible and model._ring.visible and model._ring.position.y > attached.y,
		"L’anneau s’élève seul après l’expiration")
	var posed := SkeletonCheck.vertices_at_pose(body, model._rig, Transform3D.IDENTITY)
	var shelf: PackedVector3Array = model.get_node("Promontoire").mesh.get_faces()
	for foot: Vector3 in model.FEET:
		var support := -INF
		for i in range(0, shelf.size(), 3):
			var height := preload("res://view/biomes/terrain_grid.gd")._on_face(
				Vector2(foot.x, foot.z), shelf[i], shelf[i + 1], shelf[i + 2])
			if height != INF:
				support = maxf(support, height)
		_check(absf(support - foot.y) < 0.03, "Une marche de basalte rejoint les doigts à leur hauteur")
		var gap := INF
		for point in posed:
			gap = minf(gap, point.distance_to(foot))
		_check(gap < 0.10, "Chaque patte conserve son appui pendant le souffle")
	model.sample(2.8, false)
	_check(not model._ring.visible, "Dissipation du souffle avant le cycle suivant")
	model.sample(8.7, true)
	_check(SkeletonCheck.poses(model._rig) == rest and not model._ring.visible and not model._thread.visible,
		"Pose immobile en animations réduites")
	model.free()


func _check_cat_model() -> void:
	const Square := preload("res://view/giants/clock_square.gd")
	var cat := preload("res://view/giants/cat.gd").new()
	var rig := cat._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le chat")
	# La première patte touche le bord du cadran, les trois autres le rampant.
	var clock := Square.DIAL + Vector3.BACK * 0.30 - Vector3.UP * Square.RIDGE
	var nearest := INF
	var supports := [INF, INF, INF]
	var ears := [false, false]
	var tail := false
	for point: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if point.x < -18.0:
			var radius := Vector2(point.x - clock.x, point.y - clock.y).length()
			nearest = minf(nearest, Vector2(radius - 2.45, point.z - clock.z).length())
		elif point.y > 8.6 and point.x < 1.0:
			ears[int(point.x > -4.0)] = true
		elif point.y < -7.0 and point.z > 8.0:
			tail = true
		else:
			var foot := -1
			if point.x < 0.0 and point.z > 7.5:
				foot = 0
			elif point.x > 7.0 and point.x < 9.5 and point.z > 2.5:
				foot = 1
			elif point.x > 11.0 and point.x < 14.0 and point.z > 3.5:
				foot = 2
			if foot >= 0:
				var fall := (Square.RIDGE - Square.EAVES) * (point.z + 1.5) / 9.5
				supports[foot] = minf(supports[foot], point.y + fall)
	_check(nearest < 0.15 and ears[0] and ears[1] and tail,
		"Patte au cadran, deux oreilles dressées et queue pendante")
	for gap: float in supports:
		_check(gap > -0.3 and gap < 0.06, "Les trois autres pattes reposent sur les tuiles")
	var chest := rig.find_bone("Chest")
	var tip := rig.find_bone("Tail")
	var head := rig.find_bone("Head")
	var foreleg := rig.find_bone("Foreleg")
	var paw := rig.find_bone("Paw")
	cat.sample(0.0, false)
	var down := rig.get_bone_pose(head)
	var whiskers := cat.get_node("Moustaches") as MeshInstance3D
	var reach := rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)
	var rest := rig.get_bone_pose(chest)
	var still := rig.get_bone_pose(tip)
	cat.sample(2.0, false)
	_check(rig.get_bone_pose(chest) != rest and rig.get_bone_pose(tip) != still,
		"Le chat respire et remue la queue")
	var bent := rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)
	_check(rig.get_bone_parent(paw) == foreleg and bent.origin.x > reach.origin.x + 1.5
		and bent.origin.y > reach.origin.y + 1.0 and rig.get_bone_pose_rotation(paw).get_angle() > 0.65,
		"Le chat soulève l’avant-bras et replie le poignet vers le museau")
	cat.sample(4.5, false)
	_check((rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)).is_equal_approx(reach), "La patte revient au bord du cadran")
	cat.sample(3.1, false)
	var up := rig.get_bone_pose(head)
	var muzzle := up * down.affine_inverse()
	var nose := Vector3(-7.12, 0.17, 7.18)
	_check(absf(rig.get_bone_pose_rotation(head).get_angle() - 0.16) < 0.001,
		"La tête du chat s’incline de 0,16 radian au maximum")
	_check((muzzle * nose).y > nose.y + 1.7 and whiskers.transform.is_equal_approx(muzzle),
		"Le chat relève la tête et les moustaches suivent le museau")
	for t: float in [5.0, 5.9, 6.8, 7.2]:
		cat.sample(t, false)
		_check(rig.get_bone_pose(head).is_equal_approx(down) and whiskers.transform.is_equal_approx(Transform3D.IDENTITY)
			and (rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)).is_equal_approx(reach),
			"Le chat retrouve sa pose initiale et garde la patte tendue pendant la pause")
	cat.sample(10.3, false)
	_check(rig.get_bone_pose(head).is_equal_approx(up), "Le chat relève la tête au cycle suivant")
	cat.sample(3.1, true)
	_check(rig.get_bone_pose(head).is_equal_approx(down) and whiskers.transform.is_equal_approx(Transform3D.IDENTITY)
		and rig.get_bone_pose(chest) == rest and rig.get_bone_pose(tip) == still
		and (rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)).is_equal_approx(reach),
		"Les animations réduites immobilisent le chat")
	cat.free()


func _check_hooved_model(mesh: Mesh, title: String) -> void:
	_check_facets(mesh, title)
	# Sous le ventre, compter les composantes du maillage en réunissant
	# les sommets de même position séparés par les coutures de la texture.
	var faces := mesh.get_faces()
	var edges := {}
	for i in range(0, faces.size(), 3):
		for j in 3:
			var a := faces[i + j]
			var b := faces[i + (j + 1) % 3]
			if a.y < 4.0 and b.y < 4.0:
				if not edges.has(a):
					edges[a] = []
				if not edges.has(b):
					edges[b] = []
				edges[a].append(b)
				edges[b].append(a)
	var feet := 0
	while not edges.is_empty():
		var pending: Array[Vector3] = [edges.keys()[0]]
		var bottom := INF
		while not pending.is_empty():
			var point: Vector3 = pending.pop_back()
			if edges.has(point):
				bottom = minf(bottom, point.y)
				pending.append_array(edges[point])
				edges.erase(point)
		_check(absf(bottom) < 0.01, "Chaque sabot touche le sol")
		feet += 1
	_check(feet == 4, title + " possède exactement quatre pattes")


func _check_ram_model() -> void:
	var ram := preload("res://view/giants/ram.gd").new()
	var rig := ram._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_hooved_model(body.mesh, "Le bélier")
	var head := rig.find_bone("Head")
	var fleece := rig.find_bone("Fleece")
	var rest := rig.get_bone_pose(fleece)
	var wind := ram.get_node("Cou/Souffle") as MeshInstance3D
	ram.sample(4.0, false)
	_check(rig.get_bone_pose(head).is_equal_approx(ram.get_node("Cou").transform) and wind.visible,
		"Le souffle suit la tête du bélier")
	_check(not rig.get_bone_pose(fleece).is_equal_approx(rest), "La toison accompagne la respiration")
	ram.sample(4.0, true)
	_check(not wind.visible, "Les animations réduites masquent le souffle")
	ram.free()


func _check_stag_model() -> void:
	var stag := preload("res://view/giants/stag.gd").new()
	var rig := stag._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_hooved_model(body.mesh, "Le cerf")
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var ears := [false, false]
	var tips := [false, false]
	var tail_tip := false
	var nose := Vector3(19, 8, 3)
	var muzzle := false
	var rigid := true
	var planted := true
	for i in vertices.size():
		var point := vertices[i]
		if point.y > 27.0:
			tips[int(point.z > 0.0)] = true
		elif point.y > 13.0 and point.y < 17.0 and point.x > 7.0 and absf(point.z) > 4.5:
			ears[int(point.z > 0.0)] = true
		elif point.x < -17.8 and point.y > 14.0:
			tail_tip = true
		elif point.distance_squared_to(nose) < 1.0:
			muzzle = true
		# Aucun poids du cou ne doit déplacer les sabots, même à la levée.
		if point.y > 21.0 or point.y < 4.0:
			for j in range(4 * i, 4 * i + 4):
				if weights[j] > 0.0:
					if point.y > 21.0:
						rigid = rigid and body.skin.get_bind_name(joints[j]) == &"Head"
					else:
						planted = planted and body.skin.get_bind_name(joints[j]) == &"Root"
	_check(planted, "Les quatre sabots du Cerf restent fixes pendant toute l’animation")
	_check(ears[0] and ears[1] and tail_tip and muzzle, "Deux oreilles, une queue courte et le museau abaissé")
	_check(tips[0] and tips[1] and rigid, "Les deux bois sont solidaires de la tête")
	var trees := stag.get_node("Sapins") as MultiMeshInstance3D
	var lights := stag.get_node("Lucioles") as MultiMeshInstance3D
	var head := rig.find_bone("Head")
	var chest := rig.find_bone("Chest")
	var tail := rig.find_bone("Tail")
	stag.sample(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	stag.sample(4.0, false)
	var raised := SkeletonCheck.poses(rig)
	var pivot := raised[head] * rig.get_bone_rest(head).affine_inverse()
	_check((pivot * nose).y > nose.y + 1.5 and trees.multimesh.instance_count > 1 and trees.transform.is_equal_approx(pivot),
		"Les sapins suivent les bois quand le cerf relève le museau")
	_check(raised[chest].basis.y.length() > rest[chest].basis.y.length() and raised[tail] != rest[tail] and lights.visible,
		"Le cerf inspire et remue la queue parmi les lucioles")
	for t: float in [1.0, 8.0, 9.0, 10.0]:
		stag.sample(t, false)
		_check(SkeletonCheck.poses(rig) == rest and trees.transform.is_equal_approx(Transform3D.IDENTITY),
			"Le cerf retrouve sa pose initiale et marque un temps de repos")
	stag.sample(14.0, false)
	_check(SkeletonCheck.poses(rig) == raised, "Le mouvement du cerf se répète après dix secondes")
	stag.sample(4.0, true)
	_check(SkeletonCheck.poses(rig) == rest and trees.transform.is_equal_approx(Transform3D.IDENTITY) and not lights.visible,
		"Les animations réduites immobilisent le cerf et masquent les lucioles")
	stag.free()


func _check_whale_jump() -> void:
	var whale := Whale.new()
	var center := Run.Giants.center_z(65)
	whale.configure(center)
	var skin := whale._rig.get_node("Body") as MeshInstance3D
	_check_facets(skin.mesh, "La Baleine")
	_check(skin.material_override.shader == preload("res://view/giants/cat.gdshader"),
		"Les normales de la Baleine suivent les déformations du squelette")
	# Éprouver le maillage déformé, y compris les pectorales et les deux
	# lobes de la queue, sur toute la largeur du tablier à cinq voies.
	var clearance := INF
	var last_x := -INF
	for i in range(-1, 42):
		var phase := i / 40.0
		whale.sample(Whale.EMERGENCE - Whale.SPAN * phase, false)
		var pose := whale._body.transform
		_check(pose.origin.x > last_x and is_zero_approx(pose.origin.z) and pose.basis.z.is_equal_approx(Vector3.BACK),
			"La Baleine traverse le Pont de gauche à droite sans changer de cap ni de profondeur")
		last_x = pose.origin.x
		var points := SkeletonCheck.vertices_at_pose(skin, whale._rig, pose)
		var highest := -INF
		for p in points:
			highest = maxf(highest, p.y)
			if p.y < clearance and absf(p.x + Road.road_x(center) - Road.road_x(center - p.z)) < 14.5:
				clearance = p.y
		if i == -1 or i == 41:
			_check(highest < Whale.WATER_Y, "La Baleine commence et termine sa course sous l’eau")
		elif i == 5 or i == 35:
			var side := -1.0 if i == 5 else 1.0
			_check(side * pose.origin.x > 30.0 and side * pose.basis.x.y < -0.5
				and highest > Whale.WATER_Y, "Émergence à gauche puis plongée tête la première à droite")
			_check(whale._water.position.distance_to(pose.origin) < 1.0 and whale._water._drops.visible_instance_count > 0
				and whale._water._rings.visible_instance_count > 0, "Le corps traverse le centre des gerbes et des remous")
		elif i in [2, 11, 30, 39]:
			# Au passage du rostre puis des lobes, isoler la tranche du maillage à la surface.
			var contact := Vector3.ZERO
			var count := 0
			for p in points:
				if absf(p.y - Whale.WATER_Y) < 1.0:
					contact += p
					count += 1
			_check(count > 0 and (contact / count).distance_to(whale._water.position) < 2.5,
				"La tête puis la queue passent dans la gerbe à la phase %.3f" % phase)
		elif i == 20:
			_check(absf(pose.origin.x + Road.road_x(center) - Road.road_x(center - pose.origin.z)) < 0.01
				and pose.basis.x.x > 0.9, "La Baleine franchit l’axe du Pont vers la droite au sommet du saut")
	_check(is_finite(clearance) and clearance > 16.0, "La Baleine survole le tablier, les véhicules et leurs équipements")
	whale.sample(115.0, true)
	var rest := whale._body.transform
	var bones := SkeletonCheck.poses(whale._rig)
	whale.sample(10.0, true)
	_check(whale._body.visible and not whale._water.visible and whale._body.transform == rest
		and SkeletonCheck.poses(whale._rig) == bones and rest.origin.y > Whale.WATER_Y,
		"Les animations réduites gardent la Baleine émergée et immobile, sans gerbes")
	whale.free()


func _check_moth() -> void:
	var tower := Tower.Model.new()
	var moth := tower.moth
	var facade := tower.get_node("Façade") as MeshInstance3D
	var windows := facade.mesh.get_faces()
	for foot: Vector3 in moth.FEET:
		var point := moth.position + foot
		var touches := false
		for i in range(0, windows.size(), 3):
			if Geometry3D.segment_intersects_triangle(point + Vector3.FORWARD * 0.002, point + Vector3.BACK * 0.002,
					windows[i], windows[i + 1], windows[i + 2]) != null:
				touches = true
				break
		_check(touches, "Un appui manque sur la façade à " + str(point))
	var rig := moth._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Papillon")
	_check(body.material_override.shader == preload("res://view/giants/cat.gdshader"),
		"Les normales du Papillon suivent le mouvement des ailes")
	moth.sample(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	for t: float in [0.55, 2.5, 4.0, 5.0, 8.5]:
		moth.sample(t, false)
		var pose := SkeletonCheck.poses(rig)
		_check((pose == rest) == (t >= 4.6), "Frémissement, ouverture des ailes puis pause du Papillon")
		var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
		var contacts := {}
		var beyond := false
		for point in points:
			if point.z > 0.002:
				beyond = true
			if point.z > -0.003:
				for foot: Vector3 in moth.FEET:
					if point.distance_to(foot) < 0.01:
						contacts[foot] = true
		_check(not beyond and contacts.size() == 6, "Les six pattes touchent le verre sans traverser la façade")
		moth.sample(t, true)
		_check(SkeletonCheck.poses(rig) == rest, "Les animations réduites figent le Papillon au repos")
	tower.free()
