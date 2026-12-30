extends Node
## Course A/B dans un même exécutable. Les entrées au garage et les changements
## de position ne font pas partie des chronométrages.
const Game := preload("res://arcade.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const Run := preload("res://arcade/run.gd")
const Native := preload("res://native/terrain/backend.gd")
const STEP := 1.0 / 60.0
const SEED := 27
const WARM := 24

var game
var road
var fingerprints := {}
var output := {}
var path := ""
var present := false
var all_frames := {}
var all_updates := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless" or not Native.available():
		printerr("Le comparatif requiert un rapport, une fenêtre et la bibliothèque native.")
		get_tree().quit(1)
		return
	path = args[0]
	present = args.has("--present")
	var short := args.has("--short")
	var root := get_tree().root
	var temp := DirAccess.create_temp("bs4-terrain-race")
	var store := Store.new(temp.get_current_dir())
	store.set_value("fullscreen", false)
	store.set_value("share_scores", false)
	game = Game.instantiate()
	game.storage_dir = temp.get_current_dir()
	game.startup_store = store
	game.process_mode = Node.PROCESS_MODE_DISABLED
	root.disable_3d = true
	add_child(game)
	root.focus_exited.disconnect(game._on_focus_lost)
	await game.prepare_startup(func(_progress): pass)
	root.disable_3d = false
	game._open_garage()
	game.process_mode = Node.PROCESS_MODE_INHERIT
	game.set_physics_process(false)
	road = game.get_node("Road")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.render_loop_enabled = false
	output = {"version": ProjectSettings.get_setting("application/config/version"),
		"godot": Engine.get_version_info().string, "debug": OS.is_debug_build(),
		"cpu": OS.get_processor_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "window": str(root.size), "present": present,
		"scale": root.scaling_3d_scale, "msaa": root.msaa_3d, "detail": store.values.detail,
		"seed": SEED, "warmup": WARM, "hz": 60, "pairs": [], "passes": []}
	var scenarios := ["solo", "giant", "toll"]
	scenarios.append_array(Run.BIOMES)
	var complete := true
	# Quatre paires par scénario, deux dans chaque ordre. L'ordre est aussi
	# inversé pour le paysage suivant afin de répartir les premières apparitions.
	for cycle in (1 if short else 4):
		all_frames = {"cpp": PackedInt64Array(), "gd": PackedInt64Array()}
		all_updates = {"cpp": PackedInt64Array(), "gd": PackedInt64Array()}
		for index in scenarios.size():
			var scenario: String = scenarios[index]
			var pair := {"scenario": scenario, "cycle": cycle + 1}
			for order in 2:
				var cpp := (cycle + index + order) % 2 == 1
				var sample := await _drive(scenario, cpp, short)
				if sample.is_empty():
					complete = false
					break
				pair["cpp" if cpp else "gd"] = sample
			if not complete:
				break
			output.pairs.append(pair)
			if not _save():
				complete = false
				break
		if not complete:
			break
		var totals := {}
		for key in ["cpp", "gd"]:
			totals[key] = {"frame": _stats(all_frames[key]), "update": _stats(all_updates[key]),
				"frames": all_frames[key].size()}
		output.passes.append(totals)
		if not _save():
			complete = false
			break
		print("Passage ", cycle + 1, " · ", output.pairs.size(), " paires vérifiées")
	RenderingServer.render_loop_enabled = true
	game.get_node("Audio").finish_run()
	game.queue_free()
	# Comme dans tests/support/audio_cleanup.gd, laisser le mixeur libérer les
	# sons du dernier trajet. Le temps simulé peut avancer plus vite que lui.
	await get_tree().process_frame
	var deadline := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit(0 if complete else 1)


func _save() -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		printerr("Écriture impossible ", path)
		return false
	file.store_string(JSON.stringify(output) + "\n")
	file.close()
	return true


func _drive(scenario: String, cpp: bool, short: bool) -> Dictionary:
	Native.force_script = not cpp
	seed(SEED)
	game._prepare_test_run()
	var run: Run = game.run
	var frames := 156
	match scenario:
		"solo":
			run._reset_start(SEED, false, 0.0, Run.LIGHT_NOON_SECONDS, 0, 265.0)
			frames = 840
		"giant":
			run._reset_start(SEED, false, 0.0, Run.LIGHT_NOON_SECONDS, 3, 920.0)
			frames = 480
		"toll":
			run._reset_start(SEED, false, 0.0, Run.LIGHT_NOON_SECONDS, 6, 710.0)
			frames = 720
		_:
			run._reset_start(SEED, false, 0.0, Run.LIGHT_NOON_SECONDS, 0, 535.0)
			var next: int = (Run.BIOMES.find(scenario) + 1) % Run.BIOMES.size()
			run.set_route([scenario, Run.BIOMES[next]])
	run.spawns.fill()
	if scenario != "solo":
		run.rocket_remaining = 2000.0
		run.speed = Run.ROCKET_SPEED
	if short:
		frames = 60
	game._enter_drive()
	RenderingServer.force_draw(present)
	await get_tree().process_frame
	var frame_times := PackedInt64Array()
	var update_times := PackedInt64Array()
	var streamed := 0
	var checked := 0
	var seam := false
	var late := 0
	var objects := 0
	var signature := 0
	var start_distance := 0.0
	for i in range(-WARM, frames):
		if i == 0:
			start_distance = run.distance
		var ready: bool = road._next_ready
		var previous: int = road._first_chunk
		run.health = Run.MAX_HEALTH
		var start := Time.get_ticks_usec()
		game._advance_solo(STEP)
		var end_update := Time.get_ticks_usec()
		RenderingServer.force_draw(present)
		await get_tree().process_frame
		var end_frame := Time.get_ticks_usec()
		if run.finished or not run.accepts_controls():
			printerr("Conduite interrompue ", scenario, " ", i, " ", run.phase)
			return {}
		if i < 0:
			continue
		if previous != road._first_chunk:
			streamed += 1
			if not ready:
				late += 1
			if road._next_section and road._next_section._grid:
				var grid = road._next_section._grid
				checked += 1
				if grid.transition and grid.transition.before == scenario:
					seam = true
				if (grid.generator != null) != cpp:
					printerr("Générateur incorrect ", scenario)
					return {}
		frame_times.append(end_frame - start)
		update_times.append(end_update - start)
		objects += run.objects.size()
		signature = hash([signature, run.road_z, run.lane_x, run.speed, run.score, run.objects.size()])
	if not short and (checked == 0 or (scenario in Run.BIOMES and not seam)):
		printerr("Contrôle du terrain incomplet ", scenario, " ", checked, " ", seam)
		return {}
	if fingerprints.get(scenario, signature) != signature:
		printerr("Rejeu différent ", scenario, " ", signature, " / ", fingerprints[scenario])
		return {}
	fingerprints[scenario] = signature
	var kind := "cpp" if cpp else "gd"
	all_frames[kind].append_array(frame_times)
	all_updates[kind].append_array(update_times)
	return {"frame": _stats(frame_times), "update": _stats(update_times),
		"frames": frames, "sections": streamed, "late": late, "objects": objects,
		"distance": run.distance - start_distance, "signature": signature}


func _stats(samples: PackedInt64Array) -> Dictionary:
	samples.sort()
	var total := 0
	for value in samples:
		total += value
	return {"total": total, "p95": samples[ceili(samples.size() * 0.95) - 1],
		"p99": samples[ceili(samples.size() * 0.99) - 1], "max": samples[-1],
		"over16": samples.size() - samples.bsearch(16667),
		"over33": samples.size() - samples.bsearch(33334)}
