extends SceneTree
## Mesure le départ, l'entrée du Chasse-neige (--snowplow) ou tous les combats (--bosses).
## Un processus neuf vide les ressources en mémoire, mais conserve les caches disque.

const Game := preload("res://arcade.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const STEP := 1.0 / 60.0
const TARGET := 300.0
const FRAME_USEC := 16667

var _frames: Array[int] = []
var _peaks: Array[String] = []
var _seen_buses := {}
var _drive_peak := 0
var _drive_peak_metres := 0.0


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Lancer avec une fenêtre pour mesurer aussi les premiers dessins.")
		quit(2)
		return
	await process_frame
	var options := OS.get_cmdline_user_args()
	var temp := DirAccess.create_temp("bs4-solo-start")
	var store := Store.new(temp.get_current_dir())
	store.set_value("fullscreen", false)
	store.set_value("share_scores", false)
	store.set_value("reduced_motion", "--reduced" in options)
	var game = Game.instantiate()
	game.storage_dir = temp.get_current_dir()
	game.startup_store = store
	game.process_mode = Node.PROCESS_MODE_DISABLED
	game.get_node("Audio").begin_synthesis()
	root.disable_3d = true
	root.add_child(game)
	root.focus_exited.disconnect(game._on_focus_lost)
	process_frame.connect(_draw_if_hidden)
	await game.prepare_startup(func(_progress): pass)
	process_frame.disconnect(_draw_if_hidden)
	root.disable_3d = false
	game._open_garage()
	game.process_mode = Node.PROCESS_MODE_INHERIT

	# Un pas de physique par dessin, sans dépendre de la vitesse de la machine.
	game.set_physics_process(false)
	var road = game.get_node("Road")
	RenderingServer.render_loop_enabled = false
	var immediate := "--fast" in options
	for i in (1 if immediate else 110):
		game.garage.advance(game.run, STEP)
		RenderingServer.force_draw(false)
		await process_frame
	var completed: bool
	if "--bosses" in options:
		completed = await _measure_bosses(road)
	elif "--snowplow" in options:
		completed = await _measure_snowplow(game, road)
	else:
		completed = await _measure_start(game, road, immediate)
	if not _frames.is_empty():
		_report(game.run)
	RenderingServer.render_loop_enabled = true
	game.get_node("Audio").finish_run()
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	quit(0 if completed else 1)


func _draw_if_hidden() -> void:
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false)


func _measure_bosses(road) -> bool:
	# Les sauts de tour reconstruisent des tronçons entiers. Comparer les
	# compilations et non les temps d'image avec une arrivée en conduite.
	var run = road.Run.new(false, true)
	var ready := true
	for lap: int in run.debug_bosses():
		var before := _compilations()
		if not run.start_boss_debug(lap, 27):
			return false
		var id: String = run.boss.id
		var draw := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)
		for i in 100:
			if run.phase == "boss_dialogue":
				run.continue_boss_dialogue()
			run.step(0.2, 0.0, false)
			road.render_run(run)
			RenderingServer.force_draw(false)
			await process_frame
		if RenderingServer.get_rendering_device():
			var blocking := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) - draw
			print(id, " · compilations ", _compilations() - before, " dont au dessin ", blocking)
			if blocking > 0:
				ready = false
		else:
			print(id, " · 100 images, compteurs indisponibles en OpenGL")
	return ready


func _measure_start(game, road, immediate: bool) -> bool:
	# 21 donne deux bus différents, 14 un bus en panne dès les premiers mètres.
	seed(14 if immediate else 21)
	for frame in 2000:
		var start := Time.get_ticks_usec()
		if frame == 0:
			game._on_primary()
		else:
			game._advance_solo(STEP)
		var simulation := Time.get_ticks_usec() - start
		RenderingServer.force_draw(false)
		await process_frame
		_record(game.run, road._visible_props, simulation, Time.get_ticks_usec() - start)
		if game.run.distance >= TARGET or game.run.finished:
			break
	return game.run.distance >= TARGET


func _measure_snowplow(game, road) -> bool:
	# Franchir la borne en roulant. Un départ direct au tour 20 inclurait la
	# construction de toute la route dans la première image du boss.
	var run = game.run
	game._prepare_test_run()
	run._road_items = false
	var completed: int = run.SNOWPLOW_BOSS_LAP - 2
	run._reset_start(27, false, 0.0, run.LIGHT_NOON_SECONDS, completed, run.Road.LAP_METRES - 24.0)
	run.restore_past_bosses(completed)
	run.speed = run.INITIAL_TARGET_SPEED
	game._enter_drive()
	var dialogue_frames := 0
	for frame in 920:
		var phase: String = run.phase
		var before := _compilations()
		var start := Time.get_ticks_usec()
		if phase == "boss_dialogue":
			dialogue_frames += 1
			if dialogue_frames == 30:
				game._continue_boss_dialogue()
		game._advance_solo(STEP)
		var simulation := Time.get_ticks_usec() - start
		RenderingServer.force_draw(false)
		await process_frame
		var elapsed := Time.get_ticks_usec() - start
		if frame > 25: # Écarter la téléportation initiale.
			var event: String = run.phase if run.phase != phase else ""
			var count := _compilations() - before
			if count > 0:
				if not event.is_empty():
					event += " · "
				event += "1 compilation" if count == 1 else "%d compilations" % count
			_record(run, road._visible_props, simulation, elapsed, event)
	return run.boss != null and run.boss.id == "snowplow" and run.boss.jets_active


func _compilations() -> int:
	# Les compteurs de pipelines ne sont disponibles que sur RenderingDevice.
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)


func _record(run, visible_props: Dictionary, simulation: int, elapsed: int, event := "") -> void:
	var events: Array[String] = []
	if not event.is_empty():
		events.append(event)
	if _frames.is_empty():
		events.append("départ")
	elif simulation > _drive_peak:
		_drive_peak = simulation
		_drive_peak_metres = run.distance
	for vehicle in run.traffic:
		if vehicle.type == "bus":
			_note_bus(vehicle, events)
	for prop in run.objects:
		if prop.type == "broken_bus" and visible_props.has(prop.id):
			_note_bus(prop, events)
	_frames.append(elapsed)
	if not events.is_empty() or (elapsed >= FRAME_USEC and _peaks.size() < 15):
		_peaks.append("%6.1f m  %6.2f ms dont %6.2f ms en jeu  %s" % [
			run.distance, elapsed / 1000.0, simulation / 1000.0, ", ".join(events)])


func _note_bus(vehicle: Dictionary, events: Array[String]) -> void:
	var name := "%s %d" % [vehicle.type, vehicle.variant]
	if not _seen_buses.has(name):
		_seen_buses[name] = true
		events.append(name)


func _report(run) -> void:
	_frames.sort()
	print("Graine %d · %.1f m · %d images · p99 %.2f ms · pic %.2f ms · au-delà de 16,67 ms %d" % [
		run.course_seed, run.distance, _frames.size(), _frames[int(_frames.size() * 0.99)] / 1000.0,
		_frames.back() / 1000.0, _frames.size() - _frames.bsearch(FRAME_USEC)])
	print("Pic de la mise à jour en conduite %.2f ms à %.1f m" % [_drive_peak / 1000.0, _drive_peak_metres])
	for peak in _peaks:
		print(peak)
