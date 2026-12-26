extends SceneTree
## Mesures isolées sans seuil lié à la machine. En mode graphique, mesurer
## uniquement la fabrication des panneaux, qui dépend du pilote graphique.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const RoadView := preload("res://view/road_view.gd")
const Section := preload("res://view/biomes/road_section.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		if "--sections" in OS.get_cmdline_user_args():
			await _sections()
			quit()
			return
		_solo(0)
		var times := PackedInt64Array()
		for i in 5:
			times.append(_solo(998))
		_report("Simulation dense", times)
		await _handoff()
	elif not _signs():
		quit(1)
		return
	quit()


## Neuf tronçons par paysage, après la préparation des modèles. Vérifier la
## géométrie et les poses du premier passage en dehors du chronométrage.
func _sections() -> void:
	var run := Run.new(false, false)
	run.start(27)
	await Section.Population.prepare_models()
	var paint := preload("res://view/biomes/course_paint.tres")
	var times := PackedInt64Array()
	var shapes := []
	for cycle in 3:
		var elapsed := 0
		for biome in Run.BIOMES:
			run.set_route([biome])
			for index in range(1, 10):
				var start := Time.get_ticks_usec()
				var section := Section.new()
				section.build(run, index, paint)
				elapsed += Time.get_ticks_usec() - start
				if cycle == 0:
					_record_section(section, shapes)
				section.free()
		times.append(elapsed)
	_report("Construction de %d tronçons" % (9 * Run.BIOMES.size()), times)
	print("Empreinte du terrain et des poses ", hash(shapes))


func _record_section(section: Section, shapes: Array) -> void:
	shapes.append(hash(section.mesh.surface_get_arrays(0)))
	for group in section.population.get_children():
		if group is MultiMeshInstance3D:
			for i in group.multimesh.instance_count:
				shapes.append(hash(group.multimesh.get_instance_transform(i)))


func _solo(completed: int) -> int:
	var run := Run.new(true, false)
	run.start_level_test(completed, 27)
	var total := 0
	var peak := 0
	var start := Time.get_ticks_usec()
	for i in 12000:
		run.health = Run.MAX_HEALTH
		run.step(1.0 / 60.0, sin(i * 0.02) * 0.2, false)
		total += run.objects.size()
		peak = maxi(peak, run.objects.size())
	var elapsed := Time.get_ticks_usec() - start
	print("Tours accomplis ", completed, ", objets cumulés ", total, ", maximum ", peak,
		", distance ", run.distance, ", empreinte ", hash(Snapshot.encode(run)))
	return elapsed


func _handoff() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var coop := Coop.new()
	coop.start(27)
	var first := coop.players[0]
	var second := coop.players[1]
	var times := PackedInt64Array()
	for i in 9:
		first.road_z = 880.0
		second.road_z = first.road_z
		road.set_partner(second, "lagon")
		road.set_coach("alpin")
		road.render_run(first)
		second._take_shared_road(first)
		var begin := Time.get_ticks_usec()
		road.set_partner(first, "alpin")
		road.set_coach("lagon")
		road.render_run(second)
		times.append(Time.get_ticks_usec() - begin)
		first._take_shared_road(second)
		await process_frame
	_report("Affichage du relais J1 → J2", times)
	road.free()


func _signs() -> bool:
	var run := Run.new(false, false)
	run.start(27)
	run.set_route(Run.BIOMES + ["hills"])
	Section.Population.prepare_models()
	var paint := StandardMaterial3D.new()
	var times := PackedInt64Array()
	for marker in range(2, 11):
		var index := floori(Run.Road.z_for_lap(marker) / Section.CHUNK)
		var section := Section.new()
		section.begin_build(run, index, paint)
		while not section.sign:
			var start := Time.get_ticks_usec()
			if section.advance_build(1):
				push_error("Panneau absent au tour %d" % marker)
				break
			if section.sign:
				times.append(Time.get_ticks_usec() - start)
		section.free()
	if times.size() != 9:
		return false
	_report("Construction du panneau", times)
	return true


func _report(label: String, times: PackedInt64Array) -> void:
	times.sort()
	print(label, " (µs) ", times, ", médiane ", times[times.size() >> 1])
