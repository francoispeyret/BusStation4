extends "controls.gd"

const Store := preload("res://ui/cabinet_store.gd")
const CoachStage := preload("res://view/coach_stage.gd")
const Run := preload("res://arcade/run.gd")


func _check_articulation(stage: CoachStage, body: MeshInstance3D) -> void:
	var trailer := stage.trailer_body
	if trailer == null or trailer.mesh == null:
		_check(false, "La Mue assemble une caisse avant et une remorque")
		return
	var run := Run.new()
	run.start(17)
	stage.render_run(run)
	var relative := stage.coach.global_transform.affine_inverse() * trailer.global_transform
	var extent := body.get_aabb().merge(relative * trailer.get_aabb())
	_check(absf(extent.size.z - stage.model.length) < 0.01, "La Mue attelée respecte sa longueur de référence")
	var trailer_wheels := 0
	for i in stage.wheels.size():
		var rear: bool = stage.model.wheels[i].z < stage.model.jointZ
		if trailer.is_ancestor_of(stage.wheels[i]):
			trailer_wheels += 1
		_check(trailer.is_ancestor_of(stage.wheels[i]) == rear, "Chaque roue suit sa caisse")
	_check(trailer_wheels == 2, "La remorque porte son essieu arrière")
	for i in 20:
		run.step(1.0 / 60, 1.0, false)
		stage.render_run(run)
	relative = stage.coach.global_transform.affine_inverse() * trailer.global_transform
	_check(relative.basis.get_euler().y > 0.01, "La remorque suit le virage avec un retard sur la caisse avant")
	run.start(19)
	stage.render_run(run)
	relative = stage.coach.global_transform.affine_inverse() * trailer.global_transform
	_check(relative.is_equal_approx(Transform3D.IDENTITY), "Les deux caisses se réalignent au nouveau départ")


func _check_neon(stage: CoachStage) -> void:
	var paint := stage._decorative_paint
	_check(paint != null, "Les bandes du Néon Disco ont leur éclairage")
	if paint == null:
		return
	var run := Run.new()
	run.start(27)
	run.time = 2.0
	stage.reduced_motion = false
	stage.render_run(run)
	var first: float = paint.get_shader_parameter("hue_shift")
	run.time += 1.0
	stage.render_run(run)
	_check(first > 0.0 and float(paint.get_shader_parameter("hue_shift")) > first,
		"L'arc-en-ciel suit le temps de course")
	stage.reduced_motion = true
	stage.render_run(run)
	_check(is_zero_approx(float(paint.get_shader_parameter("hue_shift"))),
		"Les animations réduites figent l'arc-en-ciel")


func check_fleet(arcade: Node) -> void:
	var fleet: Array = arcade.fleet
	var coach: Label = arcade.get_node("%Coach")
	var counter: Label = arcade.get_node("%CoachIndex")
	var stage = arcade.get_node("Road")._stage
	var primary: Button = arcade.get_node("%Primary")
	var options := arcade.get_node("%CabinetOptions")
	var reduced_motion: CheckButton = arcade.get_node("%CabinetOptions").get_node("%ReducedMotion")
	reduced_motion.button_pressed = true
	var framing: Transform3D = stage.camera.transform
	_check(fleet.size() == Store.COACHES.size(), "Chaque bus du garage est visible dans le sélecteur")
	_check("mue" in Store.COACHES and "bloc" in Store.COACHES, "Les deux bus de récupération figurent au garage")
	for id in ["dragon", "licorne", "neon", "dragster", "militaire", "crs", "pompier"]:
		_check(id in Store.COACHES, "La variante %s figure au garage" % id)
	var current := 0
	var last_available: String = fleet[0].id
	for direction in [1, -1]:
		var step_button: Button = arcade.get_node("%Next" if direction == 1 else "%Previous")
		for step in fleet.size():
			var spec: Dictionary = fleet[current]
			var locked := current >= Store.STARTER_COACH_COUNT
			_check(coach.text == spec.name and counter.text == "%02d / %d" % [current + 1, fleet.size()],
				"Nom et numéro du bus %d dans le sens %d" % [current + 1, direction])
			_check(primary.disabled == locked and options.is_coach_unlocked(spec.id) != locked,
				"Disponibilité du bus %d dans le sens %d" % [current + 1, direction])
			_check(arcade.get_node("%Cockpit").is_visible_in_tree() and stage.camera.transform.is_equal_approx(framing)
				and not stage.coach.visible and not stage._garage_padlock.visible,
				"Le sélecteur conserve la vue conducteur sans cadenas pour " + spec.name)
			if spec.id in [Store.ALIEN_LEGACY_REWARD_COACH, Store.ALIEN_REWARD_COACH]:
				var expected_index := 6 if spec.id == Store.ALIEN_REWARD_COACH else 5
				_check(current == expected_index and primary.tooltip_text == "Vaincs l’Alien pour débloquer ce bus.",
					"Le bus %d indique la victoire requise contre l’Alien." % (expected_index + 1))
			if spec.id == Store.SPIDER_REWARD_COACH:
				_check(current == 7 and primary.tooltip_text == "Vaincs l’Araignée mécanique pour débloquer ce bus.",
					"Le huitième bus indique la victoire requise contre l’Araignée.")
			if direction == 1:
				if not locked:
					last_available = spec.id
				_check(Store.new(arcade.storage_dir).values.coach == last_available, "Dernier bus jouable mémorisé")
				var body: MeshInstance3D = stage.coach.get_child(0)
				_check(body.mesh != null and body.mesh.resource_name == spec.id, "Carrosserie de " + spec.name)
				var coat := body.get_active_material(0) as ShaderMaterial
				var masked := coat != null and coat.shader == CoachStage.GARAGE_SILHOUETTE
				_check(not masked, "Le masque noir est réservé à la présentation extérieure de " + spec.name)
				if current == Store.STARTER_COACH_COUNT:
					var sequence: int = arcade.run.sequence
					primary.pressed.emit()
					_check(arcade.screen == arcade.Screen.HOME and arcade.run.sequence == sequence,
						"Un bus verrouillé interdit le départ même si le signal est émis directement.")
				_check(stage.wheels.size() == spec.wheels.size() and stage.lamps.size() == 2,
					"Roues et phares de " + spec.name)
				var rear_mount: Node3D = stage.trailer_body if spec.has("trailer") else stage.coach
				_check(stage._rear_light.get_parent() == rear_mount and stage._rear_light.position.z > 0.0
					and stage.lamps[1].spot_range > stage.lamps[0].spot_range, "Montage des feux de " + spec.name)
				for wheel: MeshInstance3D in stage.wheels:
					_check(wheel.mesh != null, "Maillage des roues de " + spec.name)
					if spec.id in ["bloc", "mue"] and wheel.mesh != null:
						for surface in wheel.mesh.get_surface_count():
							var source := wheel.mesh.surface_get_material(surface)
							var steel := stage.paints.get(source) as StandardMaterial3D
							_check(steel != null and steel.metallic > 0 and not steel.emission_enabled,
								"Roues en acier de " + spec.name)
				if spec.id == "mue":
					_check_articulation(stage, body)
				elif spec.id == "neon":
					_check_neon(stage)
				elif spec.id == "dragster":
					var wheels: Array = spec.wheels
					_check(wheels[0].radius > wheels[1].radius and wheels[1].front,
						"Le dragster a de grands pneus arrière et un essieu avant directeur")
			step_button.pressed.emit()
			current = posmod(current + direction, fleet.size())
	_check(coach.text == fleet[0].name and counter.text == "01 / %d" % fleet.size(), "Retour au premier bus")
	reduced_motion.button_pressed = false


func check_workshop(arcade: Node) -> void:
	var button: Button = arcade.get_node("%WorkshopButton")
	var badge: Label = arcade.get_node("%TalentBadge")
	var road: Node3D = arcade.get_node("Road")
	var menu: Control = arcade.get_node("%Menu")
	var prepared: Control = arcade._workshop
	_check(button.text == "Garage" and not badge.visible and prepared != null
		and not prepared.visible and not prepared.can_process(),
		"Le garage est prêt mais inactif et le badge reste masqué à zéro")
	var options := arcade.get_node("%CabinetOptions")
	var original_rect := button.get_global_rect()
	options.talent_points = 12
	_check(Store.new(arcade.storage_dir).values.talent_points == 12, "Le solde de talents persiste entre deux lancements")
	await _tree.process_frame
	var bubble := badge.get_global_rect()
	_check(badge.is_visible_in_tree() and badge.text == "12" and original_rect == button.get_global_rect()
		and bubble.has_point(Vector2(original_rect.end.x, original_rect.position.y))
		and not bubble.intersects(arcade.get_node("%HangarTab").get_global_rect())
		and menu.get_global_rect().encloses(bubble) and badge.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Le compteur flotte sur le coin supérieur droit du Garage sans décaler le bandeau ni intercepter les clics")

	# Un aperçu verrouillé diffère du bus jouable enregistré. Le retour doit conserver les deux.
	var selected: String = arcade.get_node("%CabinetOptions").get_coach()
	arcade.get_node("%Previous").pressed.emit()
	var preview: String = arcade.garage.preview_coach
	var distance: float = arcade.run.road_z
	var original := _tree.root.size
	var motion: CheckButton = options.get_node("%ReducedMotion")
	var was_reduced := motion.button_pressed
	for keyboard in [true, false]:
		motion.button_pressed = keyboard
		if keyboard:
			button.grab_focus()
			_key(KEY_ENTER, true)
			_key(KEY_ENTER, false)
		else:
			_tree.root.size = Vector2i(1100, 640)
			await _tree.process_frame
			_click(button)
		await _tree.process_frame
		if arcade._travel and arcade._travel.moving:
			arcade._travel.seek(1.0)
		var workshop: Control = arcade._workshop
		_check(arcade.screen == arcade.Screen.WORKSHOP and workshop != null and workshop == prepared and workshop.can_process()
			and menu.visible and not road.visible and not button.is_visible_in_tree()
			and not arcade.get_node("%ProfileMenu").is_visible_in_tree() and not workshop.has_node("Objectives")
			and arcade.menu_layout.previous_station.is_visible_in_tree() and arcade.menu_layout.next_station.is_visible_in_tree(),
			"Les flèches remplacent le bandeau, l’avatar et le bouton Objectifs dans le garage")
		if workshop == null:
			break
		var garage := workshop.get_node("Scene/Garage")
		workshop._clear()
		workshop._refresh_pose()
		var mask := workshop.get_node("Mask") as SubViewport
		_check(mask.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"Une pose sans survol laisse le masque du garage inactif.")
		workshop._highlight(1)
		_check(mask.render_target_update_mode == SubViewport.UPDATE_ONCE,
			"Une sélection réactive le contour même quand le garage est immobile.")
		workshop._clear()
		_check(garage.is_processing() != motion.button_pressed, "Le garage respecte l’option Animations réduites")
		if garage.is_processing():
			garage.animate(0.0)
			var rest: Dictionary[Node3D, Transform3D] = {}
			for path in ["Compresseur/Aiguille", "Moteur/Charge", "Cabine/Pan0", "Cabine/Pan1"]:
				var part := garage.get_node(path) as Node3D
				rest[part] = part.transform
			for mount in garage._lamps.mounts:
				rest[mount] = mount.transform
			garage._process(2.15)
			for part in rest:
				_check(not rest[part].is_equal_approx(part.transform), "La pièce %s est animée" % part.name)
			for part in workshop._copies:
				_check(part.transform.is_equal_approx(workshop._copies[part].transform),
					"Le masque de survol suit la pièce %s" % part.name)
			motion.button_pressed = true
			for part in rest:
				_check(rest[part].is_equal_approx(part.transform), "La pièce %s revient au repos" % part.name)
		var picture: TextureRect = workshop.get_node("Picture")
		var output := _tree.root.get_stretch_transform() * picture.get_global_rect()
		_check(picture.is_visible_in_tree() and output.is_equal_approx(Rect2(Vector2.ZERO, _tree.root.size))
			and workshop.get_node("Scene/Garage").stations.size() == 6, "Les six postes occupent tout l’écran à %s" % _tree.root.size)
		arcade._physics_process(1.0 / 60.0)
		if keyboard:
			for key in [KEY_DOWN, KEY_RIGHT, KEY_RIGHT, KEY_ENTER]:
				_key(key, true)
				_key(key, false)
			var tree := workshop.get_node("Talents")
			_check(tree.visible and tree._branch == ["speed", "rocket", "jump_height"]
				and not workshop._travel and options.talent_points == 12
				and not arcade.menu_layout.previous_station.visible and not arcade.menu_layout.next_station.visible,
				"Une validation ouvre directement les talents du moteur sans dépenser de point")
			for key in [KEY_DOWN, KEY_ENTER]:
				_key(key, true)
				_key(key, false)
			_check(options.talent_ranks.get("speed") == 1 and badge.text == "11"
				and Store.new(arcade.storage_dir).values.talent_points == 11,
				"Un achat au clavier actualise le badge et la sauvegarde")
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
			_check(not tree.visible and workshop.exit_arrow.is_visible_in_tree() and arcade._workshop == workshop,
				"Échap revient directement à la vue d’ensemble du garage")
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
		else:
			_click(arcade.menu_layout.next_station)
			_check(arcade.screen == arcade.Screen.HANGAR and arcade.menu_layout.previous_station.is_visible_in_tree()
				and not arcade.menu_layout.next_station.is_visible_in_tree(), "Le hangar ne propose que la flèche de gauche")
			_click(arcade.menu_layout.previous_station)
			_check(arcade.screen == arcade.Screen.WORKSHOP, "Le hangar rejoint directement le garage")
			_click(arcade.menu_layout.previous_station)
		await _tree.process_frame
		_check(not workshop.visible and not workshop.can_process() and arcade.screen == arcade.Screen.HOME
			and menu.visible and road.visible and menu.get_node("%Next").has_focus(), "Échap et la flèche gauche suspendent le garage et rendent le focus sur le sélecteur")
		_check(arcade.run.road_z == distance and preview != selected and arcade.garage.preview_coach == preview
			and arcade.get_node("%CabinetOptions").get_coach() == selected, "La route, l’aperçu et le bus sélectionné sont conservés")
	# Un trajet de deux travées traverse le garage, sans deuxième minuterie.
	motion.button_pressed = false
	for target in [2, 0]:
		arcade._visit(target)
		var trip := arcade._travel as Control
		trip.seek(0.25)
		_check(trip.moving and not is_zero_approx(trip._cameras[1].h_offset), "Le travelling déplace la caméra 3D")
		trip.seek(0.5)
		_check(is_equal_approx(trip.cursor, 1.0) and not arcade._workshop.visible, "Passage devant le garage à 500 ms")
		trip.seek(0.999)
		_check(trip.moving, "Le trajet dure au moins 999 ms")
		trip.seek(1.0)
		var expected := SubViewport.UPDATE_ALWAYS if target == 2 else SubViewport.UPDATE_DISABLED
		_check(trip._hangar.render_target_update_mode == expected, "La poussière ne bouge que dans le hangar")
		var destination: Control = arcade._hangar_menu if target == 2 else menu.get_node("%Cockpit")
		_check(not trip.moving and trip.cursor == target and destination.is_visible_in_tree(),
			"Le trajet restitue les clés du hangar ou le poste de conduite")
	arcade._visit(1)
	arcade._travel.seek(0.3)
	var before: float = arcade._travel.cursor
	arcade._visit(2)
	_check(arcade._travel.cursor == before, "Un changement de cible conserve la position en cours")
	arcade._travel.seek(1.0)
	motion.button_pressed = true
	_check(arcade._travel._hangar.render_target_update_mode != SubViewport.UPDATE_ALWAYS,
		"Les animations réduites figent la poussière")
	motion.button_pressed = false
	_check(arcade._travel._hangar.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"Réactiver les animations relance la poussière sur place")
	arcade._visit(0)
	arcade._travel.seek(1.0)
	motion.button_pressed = was_reduced
	options.talent_points = 1
	_check(badge.text == "1" and button.accessibility_name.contains("1 point de talent disponible"),
		"Le compteur se met à jour quand il ne reste qu’un point")
	options.talent_points = 0
	_check(not badge.visible, "Le badge disparaît au dernier point dépensé")
	_tree.root.size = original
	arcade.get_node("%Next").pressed.emit()


func check_home_panels(arcade: Node) -> void:
	var garage: Button = arcade.get_node("%Garage")
	var catalogue: Control = arcade.get_node("%HomeFleet")
	var back: Button = arcade.get_node("%PanelBack")
	await _tree.process_frame
	_click(arcade.get_node("%Coach"))
	await _tree.process_frame
	_check(catalogue.is_visible_in_tree(), "Le nom du bus ouvre le catalogue à la souris")
	if not catalogue.is_visible_in_tree():
		return
	var grid: GridContainer = catalogue.find_child("Grid", true, false)
	var choose: Button = catalogue.find_child("Choose", true, false)
	var next: Button = catalogue.find_child("NextPage", true, false)
	_check(catalogue.is_visible_in_tree() and grid.get_child_count() == 8, "Le catalogue présente huit vignettes")
	grid.get_child(4).pressed.emit()
	_check(choose.text == "Bus actuel" and not arcade.get_node("%Primary").disabled, "La prévisualisation d’un bus verrouillé ne change pas le départ")
	choose.pressed.emit()
	_check(grid.get_child(0).button_pressed, "Bus actuel revient au véhicule de départ")
	next.pressed.emit()
	next.pressed.emit()
	await _tree.process_frame
	_check(grid.get_child(2).is_visible_in_tree() and not grid.get_child(3).is_visible_in_tree(), "La dernière page contient les trois derniers bus")
	back.pressed.emit()
	_check(_tree.root.gui_get_focus_owner() == garage, "Retour du catalogue au choix du bus")
	garage.pressed.emit()
	grid.get_child(2).pressed.emit()
	choose.pressed.emit()
	_check(not catalogue.visible and arcade.get_node("%CoachIndex").text == "03 / 19", "Choix direct du troisième bus")
	garage.pressed.emit()
	grid.get_child(0).pressed.emit()
	choose.pressed.emit()
	var guide := _more_button(arcade, "HelpKeys")
	guide.pressed.emit()
	var keys: Button = arcade.get_node("%SeeKeys")
	_check(keys.is_visible_in_tree() and _tree.root.gui_get_focus_owner() == keys, "Accès au guide depuis Plus")
	await _tree.create_timer(.45).timeout
	_check(arcade.get_node("%MenuPanel").get_global_rect().grow(.01).encloses(keys.get_global_rect()),
		"Le guide du pilotage laisse la commande suivante visible")
	keys.pressed.emit()
	_check(arcade.get_node("%CabinetOptions/%Clavier").is_visible_in_tree(), "Le guide mène aux commandes personnalisées")
	var benchmark: Button = arcade.get_node("%Benchmark")
	_check(benchmark.is_visible_in_tree(), "Performances est aussi disponible via les réglages ouverts depuis l’aide")
	benchmark.pressed.emit()
	back.pressed.emit()
	_check(benchmark.has_focus(), "Retour du test aux réglages sans perdre le chemin vers l’aide")
	back.pressed.emit()
	_check(_tree.root.gui_get_focus_owner() == keys, "Retour des commandes au guide")
	back.pressed.emit()
	_check(_tree.root.gui_get_focus_owner() == guide, "Retour du guide dans Plus")
	arcade.get_node("%MoreBack").pressed.emit()


func check_credits(arcade: Node) -> void:
	var back: Button = arcade.get_node("%PanelBack")
	var credits_button := _more_button(arcade, "Credits")
	credits_button.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	var credits_panel: Control = arcade.get_node("%CreditsPanel")
	_check(credits_panel.visible and _tree.root.gui_get_focus_owner() == back, "Accès clavier aux crédits et au bouton Retour")
	await _tree.process_frame
	await _tree.process_frame
	var credits: String = arcade.get_node("%CreditsText").text
	var author: Label = arcade.get_node("%CreditsAuthor")
	var notices: Control = arcade.get_node("%CreditsText")
	_check(author.is_visible_in_tree() and author.text == "François Peyret" and
		author.get_global_rect().end.x <= notices.get_global_rect().position.x and
		author.get_theme_font_size("font_size") > notices.get_theme_font_size("font_size"),
		"François Peyret figure en premier et en grand dans les crédits")
	_check(credits.contains("InspectorJ") and credits.contains("Font License") and credits.contains("Godot"), "Crédits embarqués")
	back.pressed.emit()
	await _tree.process_frame
	_check(not credits_panel.visible and _tree.root.gui_get_focus_owner() == credits_button, "Retour du focus à Crédits")


func _drag(from: Vector2, to: Vector2, touch := false) -> void:
	for down in [true, false]:
		var press: InputEvent = InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
		if not touch:
			press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		press.position = from if down else to
		_tree.root.push_input(press, true)
		if down and from != to:
			var move: InputEvent = InputEventScreenDrag.new() if touch else InputEventMouseMotion.new()
			if not touch:
				move.button_mask = MOUSE_BUTTON_MASK_LEFT
			move.position = to
			move.relative = to - from
			_tree.root.push_input(move, true)


func _flick(panel: Control, point: Vector2, distance: float, duration_ms: int, pause_ms := 0) -> void:
	panel._press(point, panel.MOUSE)
	var end_ms: int = panel._last_move_ms + duration_ms
	panel._drag(point.x + distance, panel.MOUSE, end_ms)
	panel._release(true, end_ms + pause_ms)


func _check_inertia(panel: Control, scene: Node3D, center: Vector2, motion: CheckButton) -> void:
	var deck: MeshInstance3D = scene.turntable
	var point := panel.get_global_transform().affine_inverse() * center
	_flick(panel, point, 12, 40)
	var released := deck.rotation.y
	scene._process(1.0)
	var halfway := deck.rotation.y - released
	scene._process(1.0)
	var travel := deck.rotation.y - released
	_check(travel > 0.0 and is_equal_approx(halfway, travel * .75) and not scene.is_processing(),
		"Le plateau ralentit régulièrement pendant deux secondes")
	_flick(panel, point, -12, 80)
	released = deck.rotation.y
	scene._process(2.1)
	_check(is_equal_approx(released - deck.rotation.y, travel * .5),
		"À mi-vitesse dans l’autre sens, le plateau parcourt la moitié de l’angle")
	_flick(panel, point, 16, 40, 150)
	_check(not scene.is_processing(), "Immobiliser la souris avant de lâcher supprime l’élan")
	# Simuler un geste à cinq tours par seconde dans les deux sens.
	for direction in [-1, 1]:
		_flick(panel, point, 164 * direction, 40)
		var total := 0.0
		var peak := 0.0
		for frame in 120:
			var previous := deck.rotation.y
			scene._process(1.0 / 60)
			var step := angle_difference(previous, deck.rotation.y)
			total += step
			peak = maxf(peak, absf(step) * 60.0)
			if frame == 118:
				_check(scene.is_processing(), "Le plateau tourne encore juste avant les deux secondes")
		_check(peak <= TAU and is_equal_approx(total, direction * TAU) and not scene.is_processing(),
			"Dans chaque sens, le plateau freine de 360°/s à zéro en un tour")
	var offset := Vector2(100 * panel.scale.x, 0)
	_drag(center, center + offset)
	released = deck.rotation.y
	scene._process(.05)
	var caught := deck.rotation.y
	_drag(center, center)
	scene._process(.3)
	_check(angle_difference(released, caught) > 0.0 and is_equal_approx(deck.rotation.y, caught),
		"Un nouveau clic immobilise le plateau sans saut")
	motion.button_pressed = true
	_drag(center, center - offset)
	_check(angle_difference(caught, deck.rotation.y) < 0.0 and not scene.is_processing(),
		"En animations réduites, seule la souris entraîne le plateau")
	motion.button_pressed = false
	scene.reset_view()


func _dust_positions(scene: Node3D) -> PackedVector3Array:
	var positions := PackedVector3Array()
	for cloud: MultiMeshInstance3D in scene.find_children("*", "MultiMeshInstance3D", true, false):
		var paint := cloud.material_override as ShaderMaterial
		if paint and paint.shader == preload("res://view/hangar/poussiere.gdshader"):
			for i in cloud.multimesh.instance_count:
				positions.append(cloud.to_global(cloud.multimesh.get_instance_transform(i).origin))
	return positions


func _check_turntable(panel: Control, scene: Node3D, motion: CheckButton) -> void:
	var deck: MeshInstance3D = scene.turntable
	var pivot: Vector3 = scene.coach.position
	var rest: Basis = scene.coach.basis
	var bounds := panel.get_global_rect()
	var pixels := Vector2(scene.get_viewport().size)
	var center: Vector2 = bounds.position + bounds.size * scene.camera.unproject_position(pivot + Vector3.UP) / pixels
	var offset := Vector2(192 * panel.scale.x, 0)
	_check_inertia(panel, scene, center, motion)
	_drag(center, center + offset)
	var angle := deck.rotation.y
	_check(Vector2(deck.position.x, deck.position.z).is_equal_approx(Vector2(pivot.x, pivot.z))
		and angle > 1.0 and scene.coach.position.is_equal_approx(pivot)
		and scene.coach.basis.is_equal_approx(deck.basis * rest), "La souris entraîne le bus et les rails autour du même pivot")
	_click(panel.actions[0])
	_click(panel.samples[4])
	_check(is_equal_approx(deck.rotation.y, angle) and scene.coach.basis.is_equal_approx(deck.basis * rest),
		"La teinte change sans perdre l’angle choisi")
	_click(panel.back)
	_drag(center, center - offset * 2.0, true)
	_check(is_equal_approx(deck.rotation.y, -angle), "Le doigt tourne le plateau dans l’autre sens")
	var dust := _dust_positions(scene)
	_check(not dust.is_empty(), "Des grains de poussière flottent dans le hangar")
	for i in scene.LIGHTS.size():
		var lamp: Vector3 = scene.lamp_center(i)
		var pin: Vector3 = scene.lamp_anchor(i)
		var point: Vector2 = bounds.position + bounds.size * scene.camera.unproject_position(lamp) / pixels
		_drag(point, point)
		for frame in 15:
			scene._lamps._process(1.0 / 30)
		_check(absf(scene.lamp_center(i).x - lamp.x) > .3 and pin == scene.lamp_anchor(i)
			and is_equal_approx(deck.rotation.y, -angle), "La suspension %d oscille indépendamment du plateau" % i)
		_check(_dust_positions(scene) == dust, "La suspension %d n’entraîne pas la poussière" % i)
		scene.reset_lamps()
	_click(panel.rack.hooks[1])
	_check(is_equal_approx(deck.rotation.y, -angle), "Aucun saut à la sélection d’une autre clé")
	scene._process(.1)
	_check(deck.rotation.y > -angle and deck.rotation.y < 0 and scene.coach.position.is_equal_approx(pivot)
		and scene.coach.basis.is_equal_approx(deck.basis * rest), "Le tablier se réaligne avant le départ")
	scene._process(.4)
	_check(is_zero_approx(deck.rotation.y) and not scene.coach.position.is_equal_approx(pivot),
		"Le bus ne quitte le pont que lorsque les deux rails sont raccordés")
	scene._process(1.0)
	_check(scene.coach.coach_id == "lagon" and scene._pending == null and scene.coach.position.is_equal_approx(pivot)
		and is_zero_approx(deck.rotation.y), "Les 1,5 s de la manœuvre incluent le réalignement")


func _check_power_book(arcade: Node, panel: Control) -> void:
	var book: Control = panel.book
	var catalogue := preload("res://ui/hangar/power_catalogue.gd")
	var total := 0
	for tier in 4:
		for id: String in catalogue.group(tier):
			total += 1
			_check(catalogue.CARDS.has(id) and book.Page.ICONS.has(id), "Illustration et fiche de " + id)
			_check(catalogue.Unlocks.known(id) == (catalogue.requirement(id) != ""), "Condition de " + id)
	_check(total == catalogue.CARDS.size(), "Les pouvoirs suivent le catalogue AIRSTYLE")
	var cart: BaseButton = panel.actions[2]
	for uv: Vector2 in [Vector2(.16, .64), Vector2(.64, .5)]:
		var motion := InputEventMouseMotion.new()
		motion.position = cart.get_global_rect().position + cart.get_global_rect().size * uv
		_tree.root.push_input(motion, true)
		_check(panel.outline.active == cart and cart.pieces.size() == 2,
			"Le pot et le meuble allument ensemble les autocollants")
	_click(panel.powers)
	_check(book.is_visible_in_tree() and arcade.menu_layout.station_modal and not panel.rack.visible,
		"Le tableau ouvre le dossier et masque les commandes du hangar")
	_click(book.tabs[3])
	_check(book._shown.size() == 8 and book.arrows[0].disabled and not book.arrows[1].disabled,
		"Huit pouvoirs épiques sur la première double page")
	_key(KEY_RIGHT, true)
	_key(KEY_RIGHT, false)
	_check(book._shown.size() == 3 and book._shown[1] == "mega_hen" and book.arrows[1].disabled and not book.arrows[0].disabled,
		"La flèche droite affiche les trois dernières fiches, dont la MÉGA poule")
	_click(book.slots[2])
	_check(book.hint.visible and book.detail == "" and book.slots[2].accessibility_description.contains("150"),
		"Le GIGA aigle indique son palier sans ouvrir la fiche")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(not book.hint.visible and book.is_visible_in_tree(), "Échap referme seulement l’infobulle")
	_click(book.arrows[0])
	_click(book.tabs[0])
	_check(not book.hint.visible and not book.arrows[0].visible, "Pas de pagination pour huit pouvoirs")
	_click(book.slots[0])
	_check(book.detail == "spring" and not book._turn, "La fiche s’ouvre immédiatement en animations réduites")
	_click(book.back)
	_check(book.detail == "" and book.slots[0].has_focus(), "Retour sur la fiche consultée")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(not book.is_visible_in_tree() and panel.powers.has_focus() and not arcade.menu_layout.station_modal,
		"Échap referme le dossier et rend la main au hangar")
	await _tree.process_frame


func check_hangar(arcade: Node) -> void:
	var options := arcade.get_node("%CabinetOptions")
	var motion: CheckButton = options.get_node("%ReducedMotion")
	var reduced := motion.button_pressed
	motion.button_pressed = true
	_click(arcade.get_node("%HangarTab"))
	await _tree.process_frame
	var panel: Control = arcade._hangar_menu
	var scene: Node3D = arcade._travel.building
	_check(panel.is_visible_in_tree() and panel.actions.size() == 3 and panel.actions[0].has_focus()
		and not arcade.get_node("%Garage").is_visible_in_tree() and not arcade.get_node("%PlayTab").visible,
		"Le hangar donne accès à trois actions et aux clés sur le mur")
	if not panel.is_visible_in_tree():
		return
	var cart: MeshInstance3D = scene.stations.groups[2].get_node("Servante")
	var sheet := preload("res://view/hangar/stickers.svg")
	_check(cart.mesh.get_surface_count() == 2 and cart.get_active_material(1).albedo_texture == sheet
		and cart.mesh.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV] != null,
		"Les autocollants sont imprimés sur la feuille de la servante")
	await _check_power_book(arcade, panel)
	var style := Vector3i(27, 8, 6)
	for i in 3:
		_click(panel.actions[i])
		await _tree.process_frame
		_check(panel.category == i and panel.samples.size() == Store.STYLE_COUNTS[i], "Catalogue de la catégorie %d" % i)
		_click(panel.samples[style[i]])
		_check(options.coach_style("alpin")[i] == style[i] and panel.samples[style[i]].chosen,
			"La pièce choisie est appliquée immédiatement")
		_key(KEY_ESCAPE, true)
		_key(KEY_ESCAPE, false)
		_check(panel.category == -1 and panel.actions[i].has_focus(), "Échap referme le catalogue")
	_check(scene.coach._style == style and arcade.get_node("%Road")._stage._style == style,
		"Le bus exposé et le bus de course partagent la personnalisation")
	_click(panel.rack.arrows[0])
	_check(panel.rack.page == 2 and scene.keys[2].visible and not scene.keys[3].visible,
		"La dernière page laisse les crochets inutilisés vides")
	_click(panel.rack.hooks[2])
	_check(scene.coach.coach_id == "pompier" and panel._hints.visible and options.get_coach() == "alpin",
		"L’aperçu d’une clé verrouillée conserve le dernier bus jouable")
	_click(panel.actions[2])
	await _tree.process_frame
	_click(panel.samples[7])
	_click(panel.back)
	_check(scene.coach._style == Vector3i(0, 0, 7) and options.coach_style("pompier") == scene.coach._style
		and not options.is_coach_unlocked("pompier") and options.get_coach() == "alpin"
		and arcade.garage.preview_coach == "alpin", "Décorer le bus pompier ne débloque pas sa conduite")
	_click(panel.rack.arrows[1])
	_click(panel.rack.hooks[1])
	_check(options.get_coach() == "lagon" and scene.coach.coach_id == "lagon"
		and not panel.actions[1].disabled and panel.category == -1, "La clé du Combi ouvre son atelier")
	var combi := Vector3i(3, 5, 9)
	for i in 3:
		_click(panel.actions[i])
		await _tree.process_frame
		_check(panel.samples.size() == Store.STYLE_COUNTS[i] and panel.samples[0].chosen,
			"Le Combi a son propre catalogue")
		_click(panel.samples[combi[i]])
		_click(panel.back)
	_check(scene.coach._style == combi and options.coach_style("lagon") == combi
		and options.coach_style("alpin") == style, "Chaque clé conserve ses trois choix")
	_click(panel.rack.hooks[0])
	motion.button_pressed = false
	_check_turntable(panel, scene, motion)
	options.set_coach_style("alpin", style)
	var parked: Transform3D = scene.coach.transform
	var eye: Transform3D = scene.camera.transform
	_click(panel.rack.hooks[0])
	scene._process(.105)
	_check(scene.coach._body.basis.y.y < .8 and scene.coach.position.is_equal_approx(parked.origin),
		"Le Combi s’aplatit avant de bondir")
	scene._process(.145)
	_check((scene.coach.position - parked.origin).dot(-parked.basis.z) > 1.0
		and scene.coach._body.basis.y.y > 1.1
		and not scene._pending.visible and not panel.actions[0].is_visible_in_tree(),
		"Le Combi avance dans l’axe de la fosse, seul dans le cadre")
	scene._process(.325)
	_check(scene.coach.position.x > parked.origin.x + 2.0 and -scene.coach.basis.z.x > .8
		and scene.camera.position.z > eye.origin.z and is_zero_approx(panel.rack.modulate.a),
		"La caméra recule et le nez du Combi vire vers la droite")
	scene._process(.37)
	var before: Transform3D = scene._pending.transform
	_check(scene._pending.visible and before.origin.x < parked.origin.x - 2.0 and panel.rack.modulate.a == 1.0,
		"L’Alpin arrive par la gauche")
	scene._process(.08)
	_check((scene._pending.position - before.origin).dot(before.basis.z) > .5,
		"L’Alpin recule vers la fosse")
	scene._process(.205)
	_check(scene._pending.position.is_equal_approx(parked.origin) and scene._pending._body.basis.y.y < .8,
		"À 1,23 s les roues sont arrêtées, la caisse s’écrase au freinage")
	scene._process(.09)
	_check(scene._pending._body.basis.y.y > 1.12 and scene._accents.visible, "La suspension rebondit")
	scene._process(.179)
	_check(scene._pending != null, "La transition n’est pas finie à 1 499 ms")
	scene._process(.001)
	_check(scene.coach.coach_id == "alpin" and scene.coach.transform.is_equal_approx(parked)
		and scene.coach._style == style and scene.camera.transform.is_equal_approx(eye)
		and scene.coach._body.transform == Transform3D.IDENTITY and not scene._accents.visible and not scene.is_processing()
		and panel.actions[0].is_visible_in_tree(), "À 1,5 s le bus est garé et les commandes reviennent")
	_click(panel.actions[1])
	scene._process(.3)
	_check(scene._inspection == 1.0, "Les roues présentent le bus de profil")
	_click(panel.rack.hooks[1])
	scene._process(.25)
	var moving: Transform3D = scene.coach.transform
	_click(panel.rack.hooks[2])
	_check(scene.coach.transform == moving and scene._pending.coach_id == "ecolier"
		and scene._pending._style == Vector3i.ZERO,
		"Changer de clé en cours de départ laisse le bus continuer sa manœuvre")
	scene._process(1.25)
	_check(scene._pending == null and scene.coach.coach_id == "ecolier",
		"La transition depuis la vue de profil tient aussi en 1,5 s")
	_click(panel.rack.hooks[1])
	scene._process(.9)
	_check(scene._pending._style == combi, "Le Combi revient avec ses trois pièces")
	_click(panel.rack.hooks[0])
	motion.button_pressed = true
	_check(scene._pending == null and scene.coach.coach_id == "alpin" and scene.camera.transform.is_equal_approx(eye)
		and panel.back.visible and not scene._accents.visible, "Les animations réduites terminent la dernière sélection")
	_click(panel.back)
	_check(arcade.screen == arcade.Screen.HOME and arcade.garage.preview_coach == "alpin"
		and not panel.is_visible_in_tree(), "Retour au cockpit avec la sélection du hangar")
	options.set_coach_style("alpin", Vector3i.ZERO)
	options.set_coach_style("lagon", Vector3i.ZERO)
	options.set_coach_style("pompier", Vector3i.ZERO)
	motion.button_pressed = reduced
