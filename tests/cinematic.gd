extends SceneTree

const Run := preload("res://arcade/run.gd")
const Road := Run.Road
const Section := preload("res://view/biomes/road_section.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Toll := preload("res://arcade/toll.gd")
const Traffic := preload("res://arcade/traffic.gd")

var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr("ÉCHEC — " + message)
		failed = true


func _press_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _check_launcher(menu: Control, launcher: Button) -> void:
	var board: Control = menu.get_node("%Cockpit")
	var rect := launcher.get_global_rect()
	_check(board.is_visible_in_tree() and launcher.is_visible_in_tree() and not launcher.disabled and rect.has_area()
		and menu.get_global_rect().encloses(rect) and board.get_global_rect().encloses(rect),
		"Le mode cinématique est accessible dans le menu Plus de l’accueil")
	_check(not menu.get_node("%Benchmark").is_visible_in_tree(), "Performances reste réservé aux réglages")
	for name_: String in ["Guidance", "Garage", "Credits", "Updates", "HelpKeys", "MoreBack", "Quit"]:
		var button: Button = menu.get_node("%" + name_)
		_check(button.is_visible_in_tree() and not rect.intersects(button.get_global_rect()),
			"Le bouton cinématique laisse le bouton %s accessible" % name_)
	menu.get_node("%MoreBack").grab_focus()
	var visited: Array[Control] = []
	var focus := root.gui_get_focus_owner()
	while focus != null and focus not in visited:
		visited.append(focus)
		_press_key(KEY_TAB)
		focus = root.gui_get_focus_owner()
	_check(launcher in visited, "Le bouton cinématique est accessible au clavier")


func _horizon_y(camera: Camera3D) -> float:
	var slope := Terrain.ground_horizon(camera)
	var horizontal := Vector3(slope.x, 0.0, slope.y).normalized()
	var horizon := -horizontal + Vector3.DOWN * slope.length()
	return camera.unproject_position(camera.global_position + horizon * 100.0).y


func _check_view(road_view: Node, run: Run) -> void:
	var camera: Camera3D = road_view._stage.camera
	var scenic_position := camera.position
	var scenic_horizon := _horizon_y(camera)
	var normal := Run.new(false, false)
	normal.start(27, false, 1.0, 0.0)
	normal.road_z = run.road_z
	road_view.render_run(normal)
	var tangent := atan(Road.road_slope(run.road_z))
	var right := Vector3(cos(tangent), 0.0, sin(tangent))
	_check((scenic_position - camera.position).dot(right) > 0.1 and scenic_horizon > _horizon_y(camera),
		"La caméra est décalée à droite et laisse davantage de place au ciel")

	var marker := Road.z_for_lap(2)
	normal.road_z = marker - 36.0
	run.road_z = normal.road_z
	var section := floori(marker / Section.CHUNK)
	var stop_section := floori(Road.stop_z(1) / Section.CHUNK)
	road_view.render_run(normal)
	_check(road_view._chunks[section].sign != null, "Le panneau de niveau est présent en course")
	road_view.render_run(run)
	_check(road_view._chunks[section].sign == null and road_view._chunks[stop_section].bus_stop != null,
		"Le tronçon cinématique conserve l’arrêt de bus sans le panneau de niveau")


func _check_cycle() -> void:
	var run := Run.new()
	run.start_scenic(41)
	var biome_count := Run.BIOMES.size()
	var visited: Array[String] = [run.biome]
	var docked: Array[int] = []
	var aboard: Array[int] = []
	var directions := {}
	var behind := {}
	var passed_player := false
	var clear_road := true
	var safe_traffic := true
	var stays_right := true
	var station_poses := true
	var reaches_night := false
	var previous_phase := ""
	var start_phase := run.lighting_phase()
	var previous_light := start_phase
	var resets := 0
	var reset_lap := 0
	for tick in 8000:
		run.step(0.2, 0.0, false)
		if run.lap > visited.size():
			visited.append(run.biome)
		if run.phase == "driving":
			stays_right = stays_right and is_equal_approx(run.lane_x, 1.0)
		elif run.phase == "boarding" and previous_phase != "boarding":
			docked.append(run.lap)
			station_poses = station_poses and is_zero_approx(run.speed) \
				and is_equal_approx(run.road_z, Road.stop_z(run.lap)) \
				and is_equal_approx(run.lane_x, Road.STOP_LANE)
			var leaving: int = run.passengers.leaving.size()
			_check(leaving >= mini(1, aboard.size()) and leaving <= mini(3, aboard.size())
				and run.passengers.leaving == aboard.slice(0, leaving),
				"Au quai %d, seuls les premiers voyageurs montés peuvent descendre" % run.lap)
			aboard = aboard.slice(leaving)
			_check(run.passengers.entering.size() == run.stop_passengers(run.road_lap()),
				"Le groupe du quai %d correspond aux voyageurs attendus" % run.lap)
			for rider in run.passengers.entering:
				_check(rider not in aboard and rider not in run.passengers.leaving,
					"Chaque voyageur est unique au quai %d" % run.lap)
				aboard.append(rider)
		elif run.phase == "pulling_out" and previous_phase == "boarding":
			_check(run.passengers.aboard == aboard and aboard.size() <= 5,
				"Le départ du quai %d conserve les voyageurs restants et les nouveaux arrivés" % run.lap)
		previous_phase = run.phase
		clear_road = clear_road and run.objects.is_empty() and run.boss == null and run.toll == null
		var traffic := run.traffic
		for index in traffic.size():
			var vehicle := traffic[index]
			directions[vehicle.direction] = true
			safe_traffic = safe_traffic and not vehicle.has("impact") \
				and not run._traffic._touches_player(run, vehicle, vehicle.z)
			if vehicle.direction == 1:
				if vehicle.z < -1.0:
					behind[vehicle.id] = true
				elif vehicle.z > 1.0 and behind.has(vehicle.id):
					passed_player = true
			for other_index in range(index + 1, traffic.size()):
				var other := traffic[other_index]
				if other.direction != vehicle.direction:
					continue
				var lengths: float = Traffic.SIZES[vehicle.type].z + Traffic.SIZES[other.type].z
				var metres := Road.metres_at_z(run.road_z + vehicle.z) - Road.metres_at_z(run.road_z + other.z)
				safe_traffic = safe_traffic and absf(metres) >= lengths
		var light := run.lighting_phase()
		reaches_night = reaches_night or light >= 3.2
		if light < previous_light - 1.0:
			resets += 1
			reset_lap = run.lap
		previous_light = light
		if run.lap > biome_count:
			break
	var route: Array = Run.BIOMES.duplicate()
	route.append(Run.BIOMES[0])
	_check(visited == route, "Tous les biomes sont traversés dans l’ordre avant de retrouver les Collines")
	_check(docked == range(1, biome_count + 1) and station_poses and stays_right,
		"Le bus s’arrête à tous les quais et rejoint la voie de droite")
	_check(clear_road and is_inf(run.toll_z_at(Toll.gate_z(Toll.LAP_INTERVAL))) and not run.finished
		and run.health == Run.MAX_HEALTH and run.score == 0, "La promenade continue sans aléas de course ni score")
	_check(directions.has(-1) and directions.has(1) and safe_traffic and passed_player,
		"Le trafic circule dans les deux sens et dépasse le bus sans collision")
	_check(is_zero_approx(start_phase) and reaches_night and resets == 1 and reset_lap == biome_count + 1,
		"Le cycle passe par la nuit et revient à l’aube au premier biome")
	run.road_z = Road.z_for_lap(biome_count + 1)
	_check(is_zero_approx(run.lighting_phase()), "L’aube coïncide avec la borne du premier biome")
	run.start_scenic(41)
	_check(run.passengers.aboard.is_empty() and run.passengers.entering.is_empty()
		and run.passengers.leaving.is_empty(), "Une nouvelle promenade commence à vide")


func _test() -> void:
	var temp := OS.get_temp_dir().path_join("bs4-cinematic-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	var arcade = load("res://arcade.tscn").instantiate()
	arcade.storage_dir = temp
	root.add_child(arcade)
	arcade.set_physics_process(false)
	root.mode = Window.MODE_WINDOWED
	var menu: Control = arcade.get_node("%Menu")
	var launcher: Button = arcade.get_node("%CinematicButton")
	var exit: Button = arcade.get_node("%CinematicExit")
	var more: Button = arcade.get_node("%More")
	_check(not launcher.is_visible_in_tree() and more.is_visible_in_tree(), "Le mode cinématique attend l’ouverture de Plus")
	more.grab_focus()
	_press_key(KEY_ENTER)
	for size_: Vector2i in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(660, 720)]:
		root.size = size_
		await process_frame
		_check_launcher(menu, launcher)
	arcade.get_node("%Next").pressed.emit()
	var selected: String = arcade.garage.preview_coach
	var road_view: Node = arcade.get_node("Road")
	launcher.pressed.emit()
	var run: Run = arcade.cinematic_run
	_check(arcade.screen == arcade.Screen.CINEMATIC and run != null and run.scenic, "Le bouton lance la promenade")
	_check(not menu.visible and not arcade.get_node("%HUD").visible and exit.is_visible_in_tree()
		and road_view._stage.coach_id == selected, "La promenade montre le bus choisi et un bouton de retour")
	if run != null:
		var position := run.road_z
		arcade._physics_process(0.2)
		_check(run.road_z > position, "La scène fait rouler le bus sans intervention")
		_check_view(road_view, run)
	_press_key(KEY_ESCAPE)
	_check(arcade.screen == arcade.Screen.HOME and launcher.is_visible_in_tree() and not exit.visible
		and root.gui_get_focus_owner() == launcher and arcade.garage.preview_coach == selected,
		"Échap revient au mode cinématique dans Plus avec le même bus")
	launcher.pressed.emit()
	exit.pressed.emit()
	_check(arcade.screen == arcade.Screen.HOME and not exit.visible and root.gui_get_focus_owner() == launcher,
		"Le bouton de retour ferme le mode cinématique et rétablit le focus dans Plus")
	_press_key(KEY_ESCAPE)
	_check(root.gui_get_focus_owner() == more and arcade.get_node("%Primary").is_visible_in_tree(),
		"Échap ferme Plus et restitue le départ")
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.screen == arcade.Screen.DRIVING and not arcade.run.scenic and arcade.get_node("%HUD").visible,
		"Le départ normal reste disponible après la promenade")
	arcade.queue_free()
	await process_frame
	_check_cycle()
	for filename: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	if not failed:
		print("Mode cinématique vérifié depuis l’accueil et sur une boucle de tous les biomes.")
	quit(int(failed))
