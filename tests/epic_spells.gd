extends SceneTree
## Vérifie les pouvoirs épiques sur le tracé réel, en l’absence de trafic aléatoire.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var failed := false


func _initialize() -> void:
	_legacy_road()
	_lifetimes()
	_fauna()
	_whale()
	_turtle()
	_rabbit()
	_volleys()
	_coop()
	_teleports()
	if not failed:
		print("Pouvoirs épiques, durées, ciblage, guérison, relances et reprise coop vérifiés.")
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


func _legacy_road() -> void:
	var run := Run.new(true, false)
	run.start(66)
	_quiet(run)
	run.jumps.grant_airstyle(6)
	run.jumps.grant_airstyle(8)
	run.spawns.add_object(0, 15, "ticket")
	for kind in Run.EPIC_SPELLS:
		run.objects.append({"id": run.objects.size() + 1, "type": kind, "z": 50.0})
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null and copy.objects.size() == 1 and copy.objects[0].type == "ticket"
		and copy.spell_queue == run.spell_queue, "Reprise sans bonus épiques sur la route, gains AIRSTYLE conservés")


func _solo(kind: String) -> Run:
	var run := Run.new(true, false)
	run.start(66)
	_quiet(run)
	run.store_spell(kind)
	run.step(FRAME, 0.0, false)
	_check(run.spell_queue == [kind] and run.epic.is_empty(), "Réserve manuelle " + kind)
	_check(run.release_spell() and run.spell_queue.is_empty() and run.epic.kind == kind, "Activation " + kind)
	return run


func _drive(run: Run, frames: int) -> void:
	for i in frames:
		run.step(FRAME, 0.0, false)


func _lifetimes() -> void:
	var durations := {"ultra_ram": 4, "ultra_turtle": 6, "ultra_rabbit": 10, "ultra_cat": 6,
		"ultra_fennec": 5, "ultra_moth": 10, "ultra_butterfly": 10, "ultra_whale": 3, "giga_eagle": 5, "mega_hen": 10}
	for kind: String in durations:
		var run := _solo(kind)
		run.spawns.add_object(0, 35, "barrier")
		run._traffic.add_vehicle("car", 1, 0, 55)
		_drive(run, 17)
		var copy := Snapshot.decode(Snapshot.encode(run))
		_check(copy != null and copy.epic == run.epic, "État sauvegardé " + kind)
		if not copy:
			continue
		var remaining: int = durations[kind] * 60 - 18
		for player in [run, copy]:
			_drive(player, remaining)
			_check(not player.epic.is_empty() and player.epic.age < player.epic.duration, "Dernière image active " + kind)
			_drive(player, 1)
			_check(player.epics.is_empty(), "Durée exacte " + kind)
			_drive(player, 10)
			_check(player.spell_queue.is_empty() and player.spell_completed == 1, "Un seul socle consommé " + kind)
		_check(Snapshot.encode(run) == Snapshot.encode(copy), "Reprise déterministe " + kind)
	var state: Dictionary = bytes_to_var(Snapshot.encode(_solo("ultra_turtle")))
	state.epics.ultra_turtle.duration = INF
	_check(Snapshot.decode(var_to_bytes(state)) == null, "Refus d’une protection sans limite")


func _fauna() -> void:
	for kind: String in ["ultra_moth", "ultra_butterfly"]:
		var run := _solo(kind)
		for wave in 2:
			run.spawns.add_object(0.0, 22.0, "rockfall")
			run.spawns.add_object(0.0, 26.0, "ticket")
			var obstacle := run.objects[-2]
			var bus := run._traffic.add_vehicle("bus", -1, 0, 75.0)
			_drive(run, 2)
			_check(run.traffic.has(bus) == (kind == "ultra_butterfly") and run.objects.has(obstacle) == (kind == "ultra_moth")
				and run.objects.back().type == "ticket", "Deux vagues distinctes, bonus préservé " + kind)
			_drive(run, 72)
	var storm := _solo("ultra_fennec")
	storm.spawns.add_object(-1, 9.5, "pothole")
	storm.spawns.add_object(1, 10.5, "rockfall")
	storm._traffic.add_vehicle("bus", 1, 1, 8.0)
	_drive(storm, 1)
	_check(storm.traffic.is_empty() and storm.objects.size() == 1 and storm.objects[0].type == "rockfall",
		"La tempête emporte les cibles à 10 m sur les voies latérales")
	var herd := _solo("ultra_ram")
	var start := Run.Road.metres_at_z(herd.epic.z)
	for t: float in [0.65, 2.0, 3.35]:
		var lane := -1.0 if t == 2.0 else 1.0
		var z := Run.Road.z_at_distance(start + 30.0 * t) - herd.road_z
		herd.spawns.add_object(lane, z, "barrier")
		herd.spawns.add_object(-lane, z, "pothole")
	_drive(herd, 240)
	_check(herd.objects.size() == 3 and herd.objects.all(func(it): return it.type == "pothole"),
		"La horde balaie alternativement la droite, la gauche puis la droite en quatre secondes")


func _whale() -> void:
	var run := _solo("ultra_whale")
	for kind: String in ["barrier", "ticket", "ramp", "rockfall"]:
		run.spawns.add_object(0, 28.0 + run.objects.size() * 20.0, kind)
	run.spawns.add_object(0, 160, "barrier")
	var car := run._traffic.add_vehicle("car", 1, 0, 85.0)
	car.speed = 0.0
	_drive(run, 180)
	var types := run.objects.map(func(it): return it.type)
	_check(types.count("oil") == 2 and types.has("ticket") and types.has("ramp") and types.count("barrier") == 1
		and run.traffic.is_empty(), "La baleine crée une flaque par obstacle sur 150 m, et garde les bonus et tremplins")
	run = _solo("ultra_whale")
	run.bonuses.ignite_rocket()
	run.speed = Run.ROCKET_SPEED
	run._traffic.add_vehicle("bus", -1, 0, 30.0)
	_drive(run, 30)
	_check(run.health == Run.MAX_HEALTH and run.traffic.is_empty(), "La vague précède le bus même sous fusée")


func _turtle() -> void:
	var race := Coop.new()
	race.start(42)
	_quiet(race.camera_run())
	for bus in race.players:
		bus.health = 0.5
		bus.contacts.encounter({"type": "super_shield"})
	race.players[1].store_spell("ultra_turtle")
	race.step(FRAME, NEUTRAL, 2)
	for i in 59:
		race.step(FRAME, NEUTRAL)
	for bus in race.players:
		bus.damage.hit_traffic("bus", 1.0)
		bus.contacts.encounter({"type": "rockfall"})
		bus.damage.hit_boss_projectile()
		_check(bus.health == 1.0 and bus.super_shield_charges == 3, "La carapace de J2 soigne et protège les deux bus")
	for i in 300:
		race.step(FRAME, NEUTRAL)
	for bus in race.players:
		bus.damage.hit_traffic("bus", 1.0)
		_check(bus.health == Run.MAX_HEALTH and bus.super_shield_charges == 2, "Les boucliers prennent le relais à six secondes")


func _rabbit() -> void:
	var run := _solo("ultra_rabbit")
	run.contacts.encounter({"type": "super_spring"})
	var score := run.score
	for i in 9:
		_drive(run, 60)
		var height := run.jump_height
		_check(height > 0.0 and height <= 9.01 and run.request_power(false) and run.jump_height == height
			and run.jump_scale == Run.SPRING_JUMP_SCALE, "Relance sans limite et sans rupture de hauteur")
	_drive(run, 60)
	_check(not run.release_spell() and run.super_spring_charges == 3 and run.score == score,
		"Les relances ne consomment pas les ressorts de réserve et ne rapportent pas de points supplémentaires")
	_drive(run, 160)
	_check(run.jump_height == 0.0, "Atterrissage de la dernière relance")
	run = _solo("ultra_rabbit")
	run.store_spell("ultra_turtle")
	run.store_spell("bike")
	_drive(run, 12)
	_check(run.request_power(false) and run.epics.size() == 2 and run.can_rabbit_jump(),
		"Le lapin laisse lancer la tortue sans interrompre les rebonds")
	_drive(run, 6)
	_check(run.request_power(true) and run.jump_progress == 0.0 and run.spell_queue == ["bike"],
		"Frein et pouvoir relancent le lapin sans consommer le vélo")
	_check(run.request_power(false) and run.attack_spell != null and run.damage.consume_shield(),
		"Le vélo part en vol pendant les deux invocations")
	run.store_spell("jump")
	_check(run.request_power(true) and run.spell_queue == ["jump"], "La relance du lapin préserve aussi un saut en réserve")
	_drive(run, 360)
	_check(run.can_rabbit_jump() and not run.damage.consume_shield(), "La tortue expire avant le lapin")


func _volleys() -> void:
	for kind: String in ["ultra_cat", "giga_eagle"]:
		var run := _solo(kind)
		run.spawns.add_object(0.0, 20.0, "barrier")
		run.spawns.add_object(0.0, 40.0, "boost")
		var bus := run._traffic.add_vehicle("bus", 1, 1, 60.0)
		_drive(run, 21)
		_check(run.objects.size() == 1 and run.objects[0].type == "boost"
			and bus.get("destroyed", false) == (kind == "giga_eagle"), "Balles successives ou foudre simultanée " + kind)
		_drive(run, 30)
		_check(bus.get("destroyed", false), "Destruction du bus adverse " + kind)


func _coop() -> void:
	var race := Coop.new()
	race.start(19)
	_quiet(race.camera_run())
	race.players[0].store_spell("ultra_cat")
	race.players[1].store_spell("ultra_moth")
	race.camera_run().spawns.add_object(0, 20.0, "barrier")
	race.camera_run()._traffic.add_vehicle("car", 1, 0, 10.0)
	race.step(FRAME, NEUTRAL, 3)
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Sauvegarde avec un tir et une hypnose en cours")
	if copy == null:
		return
	for i in 45:
		race.step(FRAME, NEUTRAL)
		copy.step(FRAME, NEUTRAL)
	_check(race.camera_run().objects.is_empty() and race.camera_run().traffic.is_empty()
		and Snapshot.encode_coop(race) == Snapshot.encode_coop(copy), "Actions simultanées et route unique à la reprise")


func _teleports() -> void:
	for kind: String in ["ultra_ram", "ultra_whale"]:
		var race := Coop.new()
		race.start(42)
		var caster := race.players[0 if kind == "ultra_whale" else 1]
		var partner := race.players[1 - caster.player_index]
		_quiet(race.camera_run())
		caster.store_spell(kind)
		race.step(0.1, NEUTRAL, 1 << caster.player_index)
		var ahead := Run.Road.metres_at_z(caster.epic.z) - Run.Road.metres_at_z(caster.road_z)
		partner.contacts.encounter({"type": "warp"})
		_check(is_equal_approx(Run.Road.metres_at_z(caster.epic.z) - Run.Road.metres_at_z(caster.road_z), ahead),
			"Le warp emporte aussi l’invocation de l’autre pilote")
		partner.store_spell("alien")
		_check(partner.release_spell(), "Transport OVNI après le warp")
		for i in 1200:
			race.step(FRAME, NEUTRAL)
			if not partner.alien_transport_active():
				break
		_check(not partner.alien_transport_active() and not caster.epic.is_empty()
			and absf(Run.Road.metres_at_z(caster.epic.z) - Run.Road.metres_at_z(caster.road_z) - ahead) < 1.0,
			"À la dépose par l’OVNI, l’invocation reste devant le bus")
	var run := Run.new()
	run.start(23)
	_quiet(run)
	run.store_spell("ultra_eagle")
	run.release_spell()
	var start := Run.Road.metres_at_z(run.attack_spell.absolute_z())
	run.contacts.encounter({"type": "warp"})
	for bird in [run.attack_spell, run.attack_spell.left_wing, run.attack_spell.right_wing]:
		_check(absf(Run.Road.metres_at_z(bird.absolute_z()) - start - 100.0) < 2.0, "Les trois aigles suivent le warp")
