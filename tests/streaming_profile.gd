extends SceneTree
## Parcours reproductible du rendu, sans pilotage ni entrées. Lancer aussi avec un GPU.
## Les temps par image restent en mémoire jusqu’à la fin du passage.

const Run := preload("res://arcade/run.gd")
const RoadView := preload("res://view/road_view.gd")
const Road := preload("res://arcade/road.gd")
const Population := preload("res://view/biomes/population.gd")
const Game := preload("res://arcade.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const IMPACTS := ["oil", "oil_spill", "repair", "spell_sparks", "boost"]
const SPELLS := [Run.AttackSpell.SAW, Run.AttackSpell.EAGLE, "balloon", "snowflake", "alien"]

var arcade
var speed := Run.AlienRide.MAX_SPEED_KMH if "--fastest" in OS.get_cmdline_user_args() else Run.ROCKET_SPEED
var effects_only := "--effects-only" in OS.get_cmdline_user_args()
var graphics := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	await process_frame
	var begin := Time.get_ticks_usec()
	var temp := DirAccess.create_temp("bs4-profile")
	Store.new(temp.get_current_dir()).set_value("fullscreen", false)
	arcade = Game.instantiate()
	arcade.storage_dir = temp.get_current_dir()
	root.add_child(arcade)
	arcade.set_physics_process(false)
	root.focus_exited.disconnect(arcade._on_focus_lost)
	var road: RoadView = arcade.get_node("Road")
	var run: Run = arcade.run
	run._road_items = false
	run._bosses_enabled = false
	# Forcer le dessin même si la fenêtre passe derrière une autre application.
	if graphics:
		RenderingServer.render_loop_enabled = false
	for i in 35:
		road.render_run(run, true)
		if graphics:
			RenderingServer.force_draw(false)
		await process_frame
	print("Garage ms ", (Time.get_ticks_usec() - begin) / 1000.0, " km/h ", speed, " viewport ", root.size)
	_memory("garage")
	# Comparer la mémoire en fin de parcours à position et contenu identiques.
	var passes := 7 if "--endurance" in OS.get_cmdline_user_args() else 2
	for cycle in (1 if effects_only else passes):
		run.start(27)
		run.set_route(Run.BIOMES + ["hills"])
		run.speed = speed
		arcade._enter_drive()
		if graphics:
			RenderingServer.force_draw(false)
		await process_frame
		await _measure(road, run, cycle)
	arcade.free()
	quit()


func _measure(road: RoadView, run: Run, cycle: int) -> void:
	var cpu := PackedInt64Array()
	var wall := PackedInt64Array()
	var events := {}
	var slow := []
	var late := 0
	var last := 0
	var metres_per_frame := speed / 3.6 / 30.0
	var finish := Road.z_for_lap(1 + Run.BIOMES.size())
	for i in (240 if effects_only else ceili(finish / metres_per_frame)):
		run.road_z = i * metres_per_frame
		run.time = i / 30.0
		run.lap = run.road_lap()
		run.biome = run.biome_for_lap(run.lap)
		run.distance = Road.metres_at_z(run.road_z)
		var step := floori(i / 16.0) - 1
		var event := ""
		if i % 16 == 0:
			run.impacts.clear()
			run.objects.clear()
			run._clear_spells()
			run._clear_active_bonus()
			run.snowplow.clear()
			run._alien_transport = null
			run.rocket_remaining = 0.0
			if step >= 0 and step < IMPACTS.size():
				event = IMPACTS[step]
				run.impacts.append({"type": event, "z": run.road_z, "x": Road.road_x(run.road_z),
					"yaw": 0.0, "start": run.time - 0.12, "duration": 0.8, "strength": 1.0})
			elif step == IMPACTS.size():
				event = "rocket"
				run.rocket_remaining = 1.0
			elif step > IMPACTS.size() and step <= IMPACTS.size() + SPELLS.size():
				event = SPELLS[step - IMPACTS.size() - 1]
				run.store_spell(event)
				run.release_spell()
				if event == "alien":
					run.alien_ride.merge({"phase": "lift", "z": 0.0, "height": 9.0, "beam": 1.0}, true)
			elif step == IMPACTS.size() + SPELLS.size() + 1:
				event = "ghost"
				run.objects.append({"type": event, "id": 12, "z": 12.0, "lane": 0.0})
		if step == IMPACTS.size() + SPELLS.size() + 1 and i % 16 == 4:
			event = "ghost_bus"
			run._activate_road_bonus("ghost")
		var index := floori(run.road_z / Population.CHUNK)
		if index > last and not road._next_ready:
			late += 1
		last = index
		var before := Time.get_ticks_usec()
		road.render_run(run)
		arcade._refresh_hud(run, 1.0 / 30.0)
		var elapsed := Time.get_ticks_usec() - before
		cpu.append(elapsed)
		if graphics:
			RenderingServer.force_draw(false)
		await process_frame
		var frame := Time.get_ticks_usec() - before
		wall.append(frame)
		if not event.is_empty():
			events[event] = [elapsed, frame]
		if elapsed > 8000 or frame > 33000:
			slow.append([i, road._next_index, elapsed, frame, event])
		if i % 360 == 0:
			_memory("%d/%d" % [cycle + 1, i])
	_memory("end %d" % (cycle + 1))
	print("Pass ", cycle + 1, " late ", late, " cpu_us ", _stats(cpu), " wall_us ", _stats(wall))
	print("Events [cpu, wall] us ", JSON.stringify(events))
	print("Slow [frame, section, cpu, wall, event] ", JSON.stringify(slow.slice(0, 60)))


func _stats(samples: PackedInt64Array) -> Dictionary:
	samples.sort()
	return {"p95": samples[floori(samples.size() * 0.95)], "p99": samples[floori(samples.size() * 0.99)],
		"max": samples[-1], "over_16ms": samples.size() - samples.bsearch(16667),
		"over_33ms": samples.size() - samples.bsearch(33334), "frames": samples.size()}


func _memory(label: String) -> void:
	print("Memory ", label, " static_bytes ", OS.get_static_memory_usage(), " gpu_bytes ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		" draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" nodes ", get_node_count(), " resources ", int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		" models ", Population._mesh_cache.size())
