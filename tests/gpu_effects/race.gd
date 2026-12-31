extends Node
## Même conduite et même scène dans deux exports de distribution. Changer
## uniquement le point d'entrée de la copie temporaire (race_macos.sh).

const Game := preload("res://arcade.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const Run := preload("res://arcade/run.gd")
const Native := preload("res://native/terrain/backend.gd")
const CASES := ["clean", "mud", "elephant", "whale"]
const SEED := 27
const WARM := 60

var game


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless" or not Native.available():
		printerr("Fournir le chemin du rapport, une fenêtre et le terrain natif.")
		get_tree().quit(1)
		return
	var root := get_tree().root
	var temp := DirAccess.create_temp("bs4-gpu-race")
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
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var report := {"godot": Engine.get_version_info().string, "debug": OS.is_debug_build(),
		"cpu": OS.get_processor_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "size": str(root.size),
		"scale": root.scaling_3d_scale, "msaa": root.msaa_3d, "detail": store.values.detail,
		"seed": SEED, "warmup": WARM, "results": {}}
	var success := true
	for cycle in 6:
		for i in CASES.size():
			var key: String = CASES[i] if cycle % 2 == 0 else CASES[-1 - i]
			var sample := await _drive(key)
			if sample.is_empty():
				success = false
				break
			if cycle == 0:
				report.results[key] = []
			report.results[key].append(sample)
			print(key, " ", sample)
		if not success:
			break
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	game.get_node("Audio").finish_run()
	game.queue_free()
	await get_tree().process_frame
	var deadline := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit(0 if success and file else 1)


func _drive(key: String) -> Dictionary:
	seed(SEED)
	game._prepare_test_run()
	game.get_node("Road").set_coach("bloc")
	var run: Run = game.run
	var giant := key in ["whale", "elephant"]
	if giant:
		run.start_giant_debug(key, SEED)
		run.rocket_remaining = 2000.0
		run.speed = Run.ROCKET_SPEED
	else:
		run._reset_start(SEED, false, 0.0, Run.LIGHT_NOON_SECONDS, 0, 265.0)
		run.spawns.fill()
	game._enter_drive()
	await get_tree().process_frame
	var frames := 180 if giant else 300
	var times := PackedInt64Array()
	var elapsed := 0
	var update := 0
	var gpu_ms := 0.0
	var signature := 0
	var marks := 0
	var root := get_tree().root
	var pipelines := RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW
	var before := 0
	for i in range(-WARM, frames):
		run.health = Run.MAX_HEALTH
		if i == 0:
			if key == "mud":
				run.tire_tracks.soil(run.rear_wheels)
			before = RenderingServer.get_rendering_info(pipelines)
		var start := Time.get_ticks_usec()
		game._advance_solo(1.0 / 60.0)
		var end_update := Time.get_ticks_usec()
		# Laisser l'arbre synchroniser les transformations et présenter l'image.
		await get_tree().process_frame
		var end := Time.get_ticks_usec()
		if run.finished or not run.accepts_controls():
			printerr("Interruption de conduite ", key, " ", i, " ", run.phase)
			return {}
		if i < 0:
			continue
		update += end_update - start
		times.append(end - start)
		elapsed += end - start
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		marks += run.tire_tracks.marks.size()
		signature = hash([signature, run.road_z, run.lane_x, run.speed, run.score, run.objects.size(), marks])
	if (key == "mud" and marks == 0) or (key == "clean" and marks != 0):
		printerr("Nombre inattendu de marques ", key, " ", marks)
		return {}
	times.sort()
	return {"frames": frames, "frame_us": elapsed, "update_us": update, "gpu_ms": gpu_ms,
		"p50_us": times[ceili(frames * 0.50) - 1], "p95_us": times[ceili(frames * 0.95) - 1],
		"late": frames - times.bsearch(16667),
		"marks": marks, "signature": signature, "draw_compilations": RenderingServer.get_rendering_info(pipelines) - before}
