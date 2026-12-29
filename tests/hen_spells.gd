extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Hen := Run.HenSpell
const Road := Run.Road
const FRAME := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var failed := false


func _initialize() -> void:
	_targeting()
	_collection()
	_volley()
	_rewards()
	_coop()
	if not failed:
		print("Poule, SUPER poule et MÉGA poule vérifiées en solo, en coop et à la reprise.")
	quit(1 if failed else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr(label)


func _quiet(run: Run) -> void:
	run.spawns.clear_objects()
	run.traffic.clear()
	run._traffic._next_spawn = INF
	run.spawns._next_road_item_z = INF
	run.speed = 0.0
	run.target_speed = 0.0


func _solo() -> Run:
	var run := Run.new()
	run.start(23)
	_quiet(run)
	return run


func _launch(run: Run, kind: String) -> void:
	_check(run.store_spell(kind) and run.release_spell() and run.spell_queue.is_empty(), "Lancement de " + kind)


func _step(run: Run, frames: int) -> void:
	for i in frames:
		run.step(FRAME, 0.0, false)


func _targeting() -> void:
	var run := _solo()
	var z := Road.z_at_distance(30.0)
	run.spawns.add_object(0, z - 6, "cone")
	run.spawns.add_object(1, z, "barrier")
	run.spawns.add_object(0, z, "ticket")
	run.spawns.add_object(-1, z + 2, "rockfall")
	run.spawns.add_object(0, z + 8, "branch")
	run.spawns.add_object(0, z, "ramp")
	_launch(run, "hen")
	var egg: Dictionary = run.objects.back()
	_check(run.objects.size() == 7 and egg.type == "easter_egg" and egg.lane == 1 and egg.z == z,
		"La poule vise en mètres autour du point de chute, sans confondre cible, bonus et tremplin")
	_step(run, 10)
	_check(run.objects.size() == 7 and egg.has("flight"), "Pas de destruction avant l’impact")
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null, "Reprise en vol")
	if copy == null:
		return
	for player in [run, copy]:
		_step(player, 20)
		_check(player.objects.size() == 6 and not player.objects.any(func(item): return item.type == "barrier"),
			"Une seule destruction à la chute")
		_launch(player, "super_hen")
		_step(player, 30)
		var types: Array = player.objects.map(func(item): return item.type)
		_check(types.count("easter_egg") == 4 and types.has("ticket") and types.has("ramp") and types.size() == 6,
			"Les trois œufs se répartissent les trois obstacles restants")
	_check(Snapshot.encode(run) == Snapshot.encode(copy), "Reprise à l’identique, récompenses comprises")
	run = _solo()
	run.spawns.add_object(0, z - 0.3, "cone")
	run.spawns.add_object(0, z, "barrier")
	_launch(run, "hen")
	_step(run, 30)
	_check(run.objects.size() == 2 and run.objects[0].type == "cone",
		"En cas de chevauchement, l’obstacle visé prime sur l’ordre de création")
	run = _solo()
	_launch(run, "super_hen")
	_check(run.objects.size() == 3 and run.objects.all(func(it): return is_equal_approx(it.z, z))
		and run.objects.map(func(it): return it.lane).has(1.0)
		and run.objects.map(func(it): return it.lane).has(-1.0), "Trois voies à 30 m sans obstacle")
	run = _solo()
	run.road_z = Road.z_at_distance(370.0)
	run.lane_x = 2.5
	_launch(run, "super_hen")
	_check(run.objects.map(func(it): return it.lane) == [2.5, 1.5, -1.5],
		"Les œufs utilisent les voies extérieures sans tomber sur le terre-plein")
	run = _solo()
	run.road_z = Road.z_at_distance(330.0)
	_launch(run, "super_hen")
	var positions := {}
	for item in run.objects:
		positions[Vector2(item.lane, item.z)] = true
	_check(positions.size() == 3, "Les trois œufs restent distincts sur deux voies")


func _collection() -> void:
	var run := _solo()
	run.speed = Run.ROCKET_SPEED
	run.bonuses.ignite_rocket()
	run.spawns.add_object(0, Road.z_at_distance(30.0), "barrier")
	_launch(run, "hen")
	var reward: String = run.objects.back().egg_reward
	_step(run, 25)
	_check(run.objects.is_empty() and run.combo_hundredths == 105 and run.spawns._loot_ready_z.is_empty(),
		"À 300 km/h, une collecte, sans pénaliser le prochain tirage de route")
	_check(run.super_shield_charges == 3 if reward == "super_shield" else run.spell_queue == [reward],
		"La récompense suit le fonctionnement du pouvoir correspondant")
	run = _solo()
	_launch(run, "hen")
	var egg: Dictionary = run.objects.back()
	egg.z = 1.0
	egg.egg_reward = "mega_hen"
	egg.pickup_type = "spell"
	_launch(run, "magnet")
	_check(run.spell_queue.is_empty() and run.objects.has(egg), "Pas d’aspiration en plein vol")
	_step(run, 36)
	_check(run.spell_queue == ["mega_hen"] and run.powers.inherited.is_empty() and run.objects.is_empty(),
		"L’aimant récupère la récompense sans déblocage permanent")


func _volley() -> void:
	var run := _solo()
	_launch(run, "mega_hen")
	var first := run.objects[0]
	run.spawns.add_object(first.lane, first.z, "cone")
	run.spawns.add_object(1.0 if first.lane <= 0.0 else -1.0, first.z, "rockfall")
	_step(run, 29)
	_check(run.objects.size() == 2 and run.objects[1].type == "rockfall", "Seul l’obstacle touché disparaît")
	_step(run, 1)
	_check(run.objects.size() == 3, "Deuxième lancer à une demi-seconde")
	_step(run, 570)
	var eggs := run.objects.filter(func(it): return it.type == "mega_egg")
	var lanes := {}
	for egg in eggs:
		lanes[egg.lane] = true
		_check(not egg.has("flight") and is_equal_approx(Road.metres_at_z(egg.z), 30.0),
			"Les œufs de la MÉGA poule restent sur la route à 30 m")
	_check(eggs.size() == 20 and lanes.size() == 3 and run.epics.is_empty(), "Vingt lancers en dix secondes")
	_step(run, 60)
	_check(run.objects.size() == 20, "Aucun lancer supplémentaire")


func _rewards() -> void:
	var run := _solo()
	var loot := run.spawns._loot_rng.state
	for egg: String in Hen.EGGS:
		var epic := 0
		var seen := {}
		for i in 10000:
			Hen.launch(run, Hen.MEGA if egg == Hen.MEGA_EGG else Hen.HEN)
			var item: Dictionary = run.objects.pop_back()
			seen[item.egg_reward] = true
			epic += int(item.egg_reward in Run.EPIC_REWARDS)
		var expected := 2500 if egg == Hen.MEGA_EGG else 500
		_check(absi(epic - expected) < 150 and seen.has_all(Run.AIRSTYLE_REWARDS.R + Run.EPIC_REWARDS)
			and seen.size() == 18, "%s · %d gains épiques sur 10 000, uniquement des rares ou épiques" % [egg, epic])
	_check(loot == run.spawns._loot_rng.state, "Les œufs ont un tirage indépendant")
	_launch(run, "hen")
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	var flight: Dictionary = data._objects[0].flight
	flight.erase("origin_lane")
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refus d’un vol incomplet")
	data._objects[0].erase("flight")
	data._objects[0].lane = NAN
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refus d’une position invalide au sol")
	data._objects[0].lane = 0.0
	data._objects[0].egg_reward = "ticket"
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refus d’un œuf au contenu invalide")


func _coop() -> void:
	var race := Coop.new()
	race.start(42)
	var driver := race.camera_run()
	_quiet(driver)
	var guest := race.players[1]
	guest.depth_offset = 8.0
	guest.road_z = guest._road_z_at_course(driver.course_z())
	guest.store_spell("mega_hen")
	driver.store_spell("super_hen")
	race.step(FRAME, IDLE, 3)
	var egg: Dictionary = driver.objects.back()
	_check(driver.objects.size() == 4 and egg.type == "mega_egg" and egg.flight.thrower == 1
		and is_equal_approx(Road.metres_at_z(driver.road_z + egg.z) - Road.metres_at_z(guest.road_z), 30.0),
		"Le tir de J2 part à trente mètres de son propre bus sur la chaussée commune")
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Reprise des quatre œufs en vol")
	if copy == null:
		return
	for game in [race, copy]:
		game.players[1].contacts.encounter({"type": "stop_sign"})
		for tick in 610:
			game.step(FRAME, IDLE)
	_check(race.camera_run() == guest and guest.objects.size() == 23
		and Snapshot.encode_coop(race) == Snapshot.encode_coop(copy), "Relais en plein vol et rejeu des vingt lancers")
