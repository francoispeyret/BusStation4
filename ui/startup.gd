extends CanvasLayer
## La sélection du profil apparaît après la préparation des sons, du décor et du rendu.

const GAME := "res://arcade.tscn"
const Store := preload("res://ui/cabinet_store.gd")
const Giants := preload("res://arcade/giants.gd")
const Profiles := preload("res://ui/player_profiles.gd")
const Options := preload("res://ui/cabinet_options.gd")
# Ouvrir les principaux groupes de dépendances dans l’ordre, avant que la scène
# ne les réclame tous sur la même image. Les chemins restent ceux du jeu exporté.
const MODULES := [
	"res://arcade/run.gd", "res://view/biomes/inhabitants.gd", "res://view/biomes/population.gd",
	"res://view/road_props.gd", "res://view/coach_stage.gd", "res://view/arcade_effects.gd",
	"res://view/boss_view.gd", "res://view/road_view.gd", "res://audio/arcade_audio.gd", "res://arcade.gd"
]

var storage_dir := "user://"
var _pending: Array[String] = []


func _ready() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var maintenance := headless and "--prepare-graphics-cache" in OS.get_cmdline_user_args()
	# L'installateur passe ici sans GPU avant la relance. Le contrôle au
	# démarrage couvre aussi le remplacement manuel du jeu et les retours arrière.
	if not OS.has_feature("editor") and (maintenance or not headless):
		var cache := preload("res://updates/graphics_cache.gd")
		var started_at := 0 if maintenance else floori(Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0)
		if not cache.prepare(storage_dir, ProjectSettings.get_setting("application/config/version"), started_at):
			push_warning("Cache graphique inaccessible. Nouvel essai au prochain lancement.")
	if maintenance:
		get_tree().quit()
		return
	if headless:
		_open_headless.call_deferred()
		return
	var store := Store.new("", storage_dir)
	$Loading.reduced_motion = store.values.reduced_motion
	get_window().min_size = Vector2i(660, 384)
	Options.apply_window_mode(get_window(), store.values.fullscreen)
	await RenderingServer.frame_post_draw
	var packed := await _load_game()
	_progress(0.25)
	await get_tree().process_frame
	if not packed:
		_failed()
		return
	var game := _make_game(packed)
	game.startup_store = store
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var window := get_window()
	window.disable_3d = true
	window.add_child(game)
	_progress(0.30)
	await get_tree().process_frame
	await game.prepare_startup(_progress)
	window.disable_3d = false
	# Laisser le pilote dessiner le vrai garage derrière l’affiche avant le fondu.
	await RenderingServer.frame_post_draw
	game.open_profiles()
	_progress(1.0)
	await RenderingServer.frame_post_draw
	if not store.values.reduced_motion:
		await create_tween().tween_property($Loading, "modulate:a", 0.0, 0.20).finished
	get_tree().current_scene = game
	game.process_mode = Node.PROCESS_MODE_INHERIT
	queue_free()


func _load_game() -> PackedScene:
	# Décoder en parallèle les modèles et les textures indépendants. Garder
	# les références jusqu'à ce que les scripts puis la scène les reprennent.
	var resources: Array[Resource] = []
	var files := ["res://assets/surfer-rig.glb", "res://assets/alien-tourist.glb", "res://assets/profiles/drivers.png"]
	for giant: Dictionary in Giants.ALL:
		files.append("res://assets/giants/%s.glb" % giant.id)
	for boss in ["taxi", "snowplow", "alien"]:
		files.append("res://assets/%s-boss-portrait.png" % boss)
	for pattern: String in ["skies/*.png", "pickups/*.webp", "inhabitants/*.glb",
			"road_creatures/*.glb", "bosses/*.glb", "passenger-*.glb", "*-wheels.png", "*-stickers.png"]:
		var directory := "res://assets".path_join(pattern.get_base_dir())
		for file in ResourceLoader.list_directory(directory):
			if file.match(pattern.get_file()):
				files.append(directory.path_join(file))
	for path: String in files:
		if not ResourceLoader.has_cached(path) and ResourceLoader.load_threaded_request(path) == OK:
			_pending.append(path)
	while not _pending.is_empty():
		for i in range(_pending.size() - 1, -1, -1):
			var path := _pending[i]
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			resources.append(ResourceLoader.load_threaded_get(path))
			_pending.remove_at(i)
		_progress(0.10 * (1.0 - float(_pending.size()) / files.size()))
		await get_tree().process_frame
	for i in MODULES.size():
		resources.append(load(MODULES[i]))
		_progress(0.10 + 0.14 * (i + 1) / MODULES.size())
		await get_tree().process_frame
	return load(GAME) as PackedScene


func _exit_tree() -> void:
	# Une fermeture pendant le décodage doit aussi consommer les demandes en cours.
	for path in _pending:
		ResourceLoader.load_threaded_get(path)


func _make_game(packed: PackedScene) -> Node:
	var game := packed.instantiate()
	game.storage_dir = storage_dir
	game.profiles = Profiles.new(storage_dir)
	return game


func _open_headless() -> void:
	var game := _make_game(load(GAME))
	get_window().add_child(game)
	get_tree().current_scene = game
	queue_free()


func _input(_event: InputEvent) -> void:
	# Ni un clic ni la confirmation d’une manette ne doivent démarrer une partie en coulisses.
	get_viewport().set_input_as_handled()


func _progress(value: float) -> void:
	$Loading.progress = maxf($Loading.progress, value)


func _failed() -> void:
	push_error("Échec du chargement de la scène arcade")
	$Loading.caption = "CHARGEMENT IMPOSSIBLE"
	$Loading.reduced_motion = true
	$Loading.queue_redraw()
