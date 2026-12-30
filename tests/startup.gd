extends SceneTree
## Suit la vraie entrée du jeu avec un répertoire de préférences temporaire.
## Le chargement de la scène arcade doit rester entièrement sous l’affiche.

const Store := preload("res://ui/cabinet_store.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
# Ces matériaux restent des dépendances des bibliothèques communes.
# Ils doivent être chargés, mais ils ne sont jamais dessinés dans la démo.
const UNUSED_SHADERS := [
	"gwen_warning", "jackie_disco_ray", "michu_beam", "michu_burst", "michu_jet", "michu_paint", "michu_wave",
	"spider_beam", "spider_fire", "spider_flare", "spider_ground", "spider_light", "spider_steel", "steam"
]
var failed := false
var _shaders := {}
var _samples: Array[Node] = []
var _lights: Array[Node] = []
var _lighting := {}
var _excluded := PackedStringArray()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func _enter() -> void:
	for pressed in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = pressed
		root.push_input(enter, true)


func _exported(path: String) -> bool:
	for pattern in _excluded:
		if path.trim_prefix("res://").match(pattern):
			return false
	return true


func _check_race_assets() -> void:
	# En projet, vérifier les mêmes ressources que dans le paquet de la démo.
	if FileAccess.file_exists("res://export_presets.cfg"):
		var presets := ConfigFile.new()
		_check(presets.load("res://export_presets.cfg") == OK, "Lecture des préréglages")
		var exclusions: String = presets.get_value("preset.0", "exclude_filter")
		for index in [1, 2]:
			_check(presets.get_value("preset.%d" % index, "exclude_filter") == exclusions, "Contenu identique des trois exports")
		_excluded = exclusions.split(",")
	# Ne pas précharger ces fichiers depuis le test, qui masquerait alors un oubli du jeu.
	for folder: String in ["assets", "assets/bosses", "assets/giants", "assets/inhabitants", "assets/pickups",
			"assets/road_creatures", "assets/skies", "view", "view/biomes"]:
		var directory := "res://" + folder + "/"
		for file in ResourceLoader.list_directory(directory):
			if not _exported(directory + file):
				continue
			if file.get_extension() in ["glb", "res", "gdshader", "gdshaderinc"] or file.ends_with("-boss-portrait.png") \
					or (folder == "assets/skies" and file.ends_with(".png")) \
					or (folder == "assets/pickups" and file.ends_with(".webp")):
				_check(ResourceLoader.has_cached(directory + file), "Ressource absente du cache · " + file)
	_check(ResourceLoader.has_cached("res://audio/boss/snowplow-battle.ogg"), "Musique du Chasse-neige prête")


func _material(paint: Material) -> void:
	while paint:
		if paint is ShaderMaterial and paint.shader:
			_shaders[paint.shader.resource_path] = true
		paint = paint.next_pass


func _inspect_part(part: GeometryInstance3D) -> void:
	if part.material_override:
		_material(part.material_override)
		return
	if part is MeshInstance3D and part.mesh:
		for i in part.mesh.get_surface_count():
			_material(part.get_active_material(i))
	elif part is MultiMeshInstance3D and part.multimesh and part.multimesh.mesh:
		for i in part.multimesh.mesh.get_surface_count():
			_material(part.multimesh.mesh.surface_get_material(i))


func _observe_preview() -> void:
	var preview = root.get_node_or_null("Arcade/Road/StartPreview")
	if not preview or preview.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if _samples.is_empty():
		_material(preview.camera.environment.sky.sky_material)
		for item in preview.find_children("*", "CanvasItem", true, false):
			_material(item.material)
		_samples = preview.find_children("*", "GeometryInstance3D", true, false)
		_lights = preview.find_children("*", "Light3D", true, false)
	var mask := 0
	for light in _lights:
		if light.is_visible_in_tree():
			mask |= 1 if light is SpotLight3D else (2 if light is OmniLight3D else 0)
	if not _lighting.has(mask):
		_lighting[mask] = {}
	for part in _samples:
		if part.layers and part.is_visible_in_tree():
			_lighting[mask][part.get_instance_id()] = true
			_inspect_part(part)


func _check_shaders(game) -> void:
	# Comparer les matériaux soumis aux vues de chargement aux fichiers livrés.
	# Une référence conservée par ResourceLoader ne garantit pas un dessin.
	for view: SubViewport in [game._travel._hangar, game._workshop.get_node("Scene"),
			game.get_node("%Cockpit")._view, game.menu_layout._folder._view]:
		for part in view.find_children("*", "GeometryInstance3D", true, false):
			if part.is_visible_in_tree():
				_inspect_part(part)
	var expected := 0
	var pending := ["res://ui/", "res://view/"]
	while not pending.is_empty():
		var folder: String = pending.pop_back()
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with("/"):
				pending.append(folder + file)
			elif file.ends_with(".gdshader") and _exported(folder + file) and file.get_basename() not in UNUSED_SHADERS:
				expected += 1
				_check(_shaders.has(folder + file), "Shader absent des dessins de chargement · " + folder + file)
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for mask in ([3, 1, 2, 0] if gl else [3, 0]):
		_check(_lighting.has(mask) and _lighting.has(3) and not _lighting[mask].is_empty()
			and _lighting[mask] == _lighting[3], "Tous les modèles sont présentés sous l’éclairage %d" % mask)
	print("Shaders au chargement ", _shaders.size(), "/", expected, ", éclairages ", _lighting.keys())


func _check_start_models(road, reduced: bool) -> void:
	# Lire les caches avant la sélection du profil et les premières images du garage.
	_check(road._opening_chunks.has(road.INTRO_REAR_CHUNK) == (not reduced),
		"Seul le départ cinématique a besoin du décor arrière")
	var library: MeshLibrary = road.TrafficView.FLEET
	var fleet: Array = library.get_meta("fleet")
	for spec: Dictionary in fleet:
		_check(ResourceLoader.has_cached("res://view/styles/%s.res" % spec.id), "Style du bus prêt · " + spec.id)
		var body := library.get_item_mesh(library.find_item_by_name(spec.id))
		_check(body.has_meta(&"oil_standard"), "La carrosserie est déjà peinte · " + spec.id)
	for lanes in range(1, road.Run.COOP_LANES.size() + 1):
		for limit: int in road.Run.RADAR_LIMITS:
			var radar: Mesh = road._props.model("radar", {"lane_count": lanes, "speed_limit": limit})
			_check(radar.has_meta(&"oil_standard"), "Portique prêt · %d voies, %d km/h" % [lanes, limit])
	for kind in ["spring", "shock_absorber", "bike", "super_spring"]:
		_check(road._props.model(kind).has_meta(&"oil_standard"), "Le bonus est déjà peint · " + kind)
	var snowplow = road.BossView.SnowplowActor
	_check(snowplow._bridge_mesh != null and snowplow._snowball_mesh != null and road._boss_view._actor == null,
		"Le chargement prépare les effets du Chasse-neige sans lancer de combat")


func _check_workshop(workshop: Control) -> void:
	_check(workshop != null and not workshop.visible and not workshop.can_process()
		and workshop._highlighted == -1, "Le garage attend la première visite sans capter les commandes")
	if not workshop or DisplayServer.get_name() == "headless":
		return
	for name in ["Scene", "Mask"]:
		var view := workshop.get_node(name) as SubViewport
		_check(view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) > 0
			and view.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"Le garage a dessiné puis suspendu sa vue " + name)


func _initialize() -> void:
	await process_frame
	var temp := DirAccess.create_temp("bs4-startup")
	var store := Store.new(temp.get_current_dir())
	store.set_value("fullscreen", false)
	store.set_value("resolutionScale", 0.75)
	store.set_value("coach", "lagon")
	_check(store.set_value("keyboard", {"dodge_left:0": KEY_T}), "La touche de drift est enregistrée")
	var reduced := "--reduced" in OS.get_cmdline_user_args()
	store.set_value("reduced_motion", reduced)
	var start := Time.get_ticks_msec()
	var first := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var startup := first.instantiate()
	first = null
	startup.storage_dir = temp.get_current_dir()
	root.add_child(startup)
	current_scene = startup
	var last := start
	var previous := 0.0
	var max_frame := 0
	var frames := 0
	var motion := 0.0
	var events := []
	RenderingServer.frame_pre_draw.connect(_observe_preview)
	while current_scene == startup and Time.get_ticks_msec() - start < 60000:
		if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw():
			RenderingServer.force_draw(false)
		var screen = startup.get_node("Loading")
		_check(screen.progress >= previous and screen.progress <= 1.0, "Les arrêts progressent dans l’ordre")
		_check(screen.visible, "L’affiche couvre le chargement")
		motion = screen.elapsed
		var now := Time.get_ticks_msec()
		var dt := now - last
		max_frame = maxi(max_frame, dt)
		if dt > 90 or int(previous * 4) != int(screen.progress * 4):
			events.append([now - start, snappedf(screen.progress, 0.001), dt])
		previous = screen.progress
		last = now
		frames += 1
		await process_frame
	RenderingServer.frame_pre_draw.disconnect(_observe_preview)
	print("Démarrage en ms ", Time.get_ticks_msec() - start, ", images ", frames, ", pic en ms ", max_frame)
	print("Temps, progression, durée de l’image ", events.slice(0, 40))
	if current_scene == startup or not current_scene:
		printerr("Le garage n’a pas été atteint. Progression ", previous, ", images dessinées ",
			Engine.get_frames_drawn(), ", fenêtre affichable ", DisplayServer.window_can_draw())
		quit(1)
		return
	await process_frame
	var game = current_scene
	_check(game.name == "Arcade" and game.can_process() and not root.disable_3d, "Le jeu est prêt")
	_check(root.scaling_3d_scale == 0.75 and game._travel._hangar.scaling_3d_scale == 0.75
		and game._workshop.get_node("Scene").scaling_3d_scale == 0.75
		and game.get_node("%CabinetOptions/%Scale").selected == Store.SCALES.find(0.75),
		"La route, le hangar et le garage reprennent la résolution 3D avant le choix du profil")
	_check_race_assets()
	_check_workshop(game._workshop)
	if DisplayServer.get_name() != "headless":
		var hangar: SubViewport = game._travel._hangar
		_check(hangar.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME) > 0
			and hangar.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"Le hangar est déjà prêt et suspendu à l’arrivée sur les profils")
		_check_start_models(game.get_node("Road"), reduced)
		_check_shaders(game)
	var picker: Control = game.get_node("%ProfilePicker")
	_check(game.screen == game.Screen.PROFILES and picker.is_visible_in_tree() and game.active_slot == -1
		and not game.get_node("%Menu").visible, "Le choix du profil précède le garage")
	# Une instance sans ancrage dans le jeu exporté reste visible, mais mesure 0 × 0.
	var screen := root.get_visible_rect()
	_check(picker.get_global_rect().is_equal_approx(screen)
		and picker.get_node("Backdrop").get_global_rect().is_equal_approx(screen),
		"Le sélecteur de profils et son décor couvrent la fenêtre dès le démarrage")
	_check(picker.get_node("Center/Content").get_global_rect().get_center().distance_to(screen.get_center()) <= 1.0,
		"Les billets des profils sont centrés dès le démarrage")
	_check(root.gui_get_focus_owner() == picker.get_node("%Slots").get_child(0)
		and "progression" in picker.get_node("%Feedback").text, "La progression existante est signalée")
	_enter()
	await process_frame
	var field: LineEdit = picker.get_node("%PlayerName")
	_check(field.has_focus(), "La création permet de saisir son nom")
	field.text = "Camille"
	_enter()
	await process_frame
	_check(game.active_slot == 0 and not picker.visible and game.menu.profile.name == "Camille"
		and game.get_node("%ProfileMenu").text.is_empty(),
		"Valider le nom ouvre le garage sans démarrer une course")
	_check(game.storage_dir == temp.get_current_dir() and game.garage.preview_coach == "lagon", "Le bus choisi est conservé")
	_check("T" in Keyboard.names(&"dodge_left"), "La touche de drift est appliquée dès l’arrivée au garage")
	var dodge := game.get_node("%CabinetOptions/%Clavier").find_child("dodge_left_0", true, false) as Button
	var hints := game.get_node("%CabinetOptions/%CommandHints") as Control
	_check(dodge != null and dodge.text == "T" and hints.get_node("Dodge/Key1").text == "T",
		"Les commandes affichent la touche de drift du joueur")
	_check(game.get_node("Audio")._samples.has("boost"), "Les bruitages sont prêts")
	_check(not is_instance_valid(startup), "Les ressources de l’affiche peuvent être libérées")
	if DisplayServer.get_name() != "headless":
		for image in ["alpin", "mountains", "pines"]:
			_check(not ResourceLoader.has_cached("res://assets/loading/%s.png" % image),
				"Le garage libère la texture de chargement " + image)
		_check(previous == 1.0, "Le dernier arrêt est affiché avant le garage")
		_check((motion == 0.0) == reduced, "Le défilement suit les animations réduites")
		_check(game.get_node("Road").find_children("*", "SubViewport", true, false).is_empty(), "La prévisualisation est libérée")
	_check(not game.has_node("%LevelTestPanel"), "Aucun sélecteur de tours même avec --level-test")
	_check(game.menu.active_panel == null and game.screen == game.Screen.HOME, "Le menu attend la commande du joueur")
	_check(not hints.is_visible_in_tree()
		and game.get_node("%Primary").text == "Jouer en solo" and game.get_node("%More").is_visible_in_tree(),
		"Le garage présente le départ en solo et Plus sans bandeau de touches")
	_check(root.gui_get_focus_owner() == game.get_node("%Primary"), "Le départ a le focus au garage")
	_enter()
	await physics_frame
	_check(game.screen == game.Screen.DRIVING, "Le bouton de départ reste fonctionnel")
	current_scene = null
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	quit(1 if failed else 0)
