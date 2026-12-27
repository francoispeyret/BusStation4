extends SceneTree
## Vérifie les effets du garage en conduite et la compatibilité des sauvegardes.

const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const FRAME := 1.0 / 60.0
var failed := false


func _initialize() -> void:
	_test_dodge()
	_test_wheels()
	_test_engine()
	_test_height()
	_test_spells()
	_test_saves()
	_test_old_queue()
	if not failed:
		print("Talents du garage vérifiés en course solo, y compris à la reprise.")
	quit(1 if failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)


func _solo(ranks: Dictionary) -> Run:
	var run := Run.new()
	run.start(23, false, -1.0, Run.LIGHT_NOON_SECONDS, ranks)
	run.objects.clear()
	run.traffic.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	return run


func _drive(run: Run, frames: int) -> void:
	for i in frames:
		run.step(FRAME, 0.0, false)


func _test_dodge() -> void:
	var duration := roundi(Run.DODGE_SECONDS / FRAME)
	for rank in 6:
		var run := _solo({"dodge": rank})
		run.request_dodge(1)
		_drive(run, duration)
		_check(is_equal_approx(run.lane_x, -0.5 + 0.1 * rank), "Largeur d’esquive au rang %d" % rank)

	var chain := _solo({"dodge": 5})
	chain.guidance_enabled = true
	chain.request_dodge(-1) # Refus au bord de la chaussée.
	for width: float in [1.0, 0.9, 0.8, 0.7, 0.6, 0.5, 0.5]:
		chain.request_dodge(1 if chain.lane_x < 0 else -1)
		_check(is_equal_approx(absf(chain.motion._dodge_lanes), width), "Esquive enchaînée sur %.1f voie" % width)
		chain.request_dodge(1) # Refus pendant le déplacement.
		_drive(chain, duration)
	_drive(chain, 300 - 7 * duration)
	chain.request_dodge(1)
	_check(is_equal_approx(chain.motion._dodge_lanes, 0.5), "Les esquives au plancher comptent aussi pendant 5 s.")

	var timed := _solo({"dodge": 5})
	timed.guidance_enabled = true
	timed.request_dodge(1)
	_drive(timed, 120)
	timed.request_dodge(-1)
	_check(is_equal_approx(timed.motion._dodge_lanes, -0.9), "La première esquive compte encore à 2 s.")
	var copy := Snapshot.decode(Snapshot.encode(timed))
	_check(copy != null, "Reprise pendant une série d’esquives.")
	if copy == null:
		return
	_drive(timed, 179)
	timed.request_dodge(1)
	_check(is_equal_approx(timed.motion._dodge_lanes, 0.8), "Juste avant 5 s, les deux esquives comptent encore.")
	_drive(copy, 180)
	copy.request_dodge(1)
	_check(is_equal_approx(copy.motion._dodge_lanes, 0.9), "À 5 s, seule l’esquive lancée à 2 s compte.")
	_drive(copy, 300)
	copy.request_dodge(-1)
	_check(is_equal_approx(copy.motion._dodge_lanes, -1.0), "Après 5 s sans esquive, toute la portée est disponible.")


func _test_wheels() -> void:
	for rank in 4:
		var run := _solo({"offroad": rank, "hydro": rank})
		run.target_speed = 90.0
		run.motion.update_speed(4.0, false, false, true)
		_check(is_equal_approx(run.speed, minf(90.0, 63.0 + rank * 10.0)), "Tout-terrain au rang %d" % rank)
		run.contacts.encounter({"type": "oil"})
		_check(is_equal_approx(run.slip, 1.6 * (1.0 - 0.1 * rank)), "Hydrophobe au rang %d" % rank)
		run.contacts.encounter({"type": Run.OIL_SPILL})
		_check(run.slip == 1.6, "L’huile n’est pas une flaque d’eau.")


func _test_engine() -> void:
	for rank in [0, 1, 10]:
		var run := _solo({"speed": rank})
		for i in 130:
			run.step(FRAME, 0.0, false, 1.0)
		_check(run.target_speed == 90.0 + rank * 5.0, "Plafond du régulateur au rang %d" % rank)
	var standard := _solo({})
	var boosted := _solo({"rocket": 1})
	var extra := 0
	for level in range(2, 1002):
		var z := Run.Road.z_for_lap(level) + 10.0
		var normal := standard.spawns.roll_loot(z)
		var enhanced := boosted.spawns.roll_loot(z)
		if normal != enhanced:
			extra += 1
			_check(enhanced == "rocket", "Le talent augmente uniquement la chance de fusée.")
		_check(standard.spawns.roll_loot(z + 10.0) == boosted.spawns.roll_loot(z + 10.0),
			"Une seule chance supplémentaire par tour, sans décaler les tirages suivants.")
	_check(extra > 25 and extra < 75, "Environ 5 % de chances de fusée supplémentaires.")


func _test_height() -> void:
	for spring in [false, true]:
		for rank in range(1, 4):
			var base := _solo({})
			var boosted := _solo({"jump_height": rank})
			for run in [base, boosted]:
				run.spring_ready = spring
				run.jumps.take_off()
			var factor := 1.0 + 0.1 * rank
			for i in 2:
				_check(is_equal_approx(base.jumps.airtime_left() * factor, boosted.jumps.airtime_left()), "Durée au rang %d" % rank)
				for frame in 20:
					base.jumps.advance(FRAME)
					boosted.jumps.advance(FRAME * factor)
					_check(is_equal_approx(boosted.jump_height, base.jump_height * factor), "Hauteur au rang %d" % rank)
				if i == 0:
					var height := boosted.jump_height
					for run in [base, boosted]:
						run.spring_ready = spring
						run.jumps.take_off("double_jump_again")
					_check(boosted.jump_height == height, "Relance sans rupture de hauteur")
			var copy := Snapshot.decode(Snapshot.encode(boosted))
			_check(copy != null and copy.talent_ranks.jump_height == rank, "Reprise du vol au rang %d" % rank)
			if copy != null:
				_drive(copy, 5)
				_drive(boosted, 5)
				_check(copy.jump_height == boosted.jump_height, "Trajectoire conservée après reprise")


func _test_spells() -> void:
	for rank in 3:
		var trial := _solo({} if rank == 0 else {"capacity": rank})
		_check(trial.spell_capacity() == 1 + rank, "Capacité au rang %d" % rank)
		for i in 1 + rank:
			_check(trial.store_spell("balloon"), "Place disponible au rang %d" % rank)
		_check(not trial.store_spell("alien"), "File pleine au rang %d" % rank)
	var run := _solo({"capacity": 1})
	run.store_spell("balloon")
	run.store_spell("snowflake")
	_check(not run.swap_spell() and not run.release_spell(1), "La capacité seule respecte l’ordre de la file.")
	run = _solo({"capacity": 2, "swap": 1, "direct": 1})
	for kind in ["snowflake", "alien", "balloon", "alien"]:
		run.spawns.add_object(run.lane_x, 0.2, kind)
		run.step(FRAME, 0.0, false)
	_check(run.spell_queue == ["snowflake", "alien", "balloon"], "Le quatrième pouvoir reste sur la route.")
	_check(run.swap_spell() and run.spell_queue.back() == "snowflake", "Rotation du premier pouvoir en fin de file.")
	var order := run.spell_queue.duplicate()
	run.jumps.take_off()
	_check(not run.release_spell(3) and run.spell_queue == order, "Un lancement refusé ne permute rien.")
	_check(run.release_spell(2) and not run.snowplow.is_empty(), "Le flocon se lance en plein saut.")
	order.remove_at(2)
	_check(run.spell_queue == order, "L’ordre relatif des autres pouvoirs est conservé.")
	_check(run.swap_spell() and run.spell_queue == ["balloon", "alien"] and run.release_spell()
		and run.balloon_elapsed >= 0.0, "Permutation et ballon sont disponibles sans attendre la fin du flocon.")


func _test_saves() -> void:
	var run := _solo(Run.Talents.LIMITS)
	for i in 3:
		run.store_spell("balloon")
	run.request_dodge(1)
	run.contacts.encounter({"type": "oil"})
	var bytes := Snapshot.encode(run)
	var copy := Snapshot.decode(bytes)
	_check(copy != null and Snapshot.encode(copy) == bytes, "Restituer les talents et trois pouvoirs en dérapage.")
	var data: Dictionary = bytes_to_var(bytes)
	data.talent_ranks.capacity = 1
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser une capacité incohérente.")
	var previous := _solo({"dodge": 3})
	_drive(previous, 60)
	data = bytes_to_var(Snapshot.encode(previous))
	for invalid in [[NAN], [2.0], [-1.0], [0.5, 0.0], [0.0, 0.3, 0.6, 0.9]]:
		data._recent_dodges = PackedFloat64Array(invalid)
		_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un historique d’esquives invalide.")
	data.erase("_recent_dodges")
	data._dodge_penalty = 0
	data._dodge_ready_at = 0.0
	copy = Snapshot.decode(var_to_bytes(data))
	_check(copy != null and copy.talent_ranks.dodge == 3 and copy.motion._recent_dodges.is_empty(),
		"Une ancienne course conserve le rang acheté sans historique d’esquives.")
	run.start(10)
	_check(not run.career and run.spell_capacity() == 3, "Les autres modes conservent leurs règles.")
	data = bytes_to_var(Snapshot.encode(run))
	for key in ["_legacy_spells", "career", "talent_ranks", "_recent_dodges", "_slip_scale", "_rocket_roll_lap"]:
		data.erase(key)
	var legacy := Snapshot.decode(var_to_bytes(data))
	_check(legacy != null and not legacy.career, "Les sauvegardes antérieures au garage restent jouables.")


func _test_old_queue() -> void:
	var run := _solo({})
	run.store_spell("snowflake")
	run.release_spell()
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	for key in ["_legacy_spells", "attack_spells", "epics", "_balloon_started"]:
		data.erase(key)
	data.active_spell = "snowflake"
	data._spell_started = 0.0
	data._spell_finished_at = -1.0
	data.attack_spell = null
	data.epic = {}
	data.spell_completed = 0
	data.spell_queue.append_array(["snowflake", "balloon", "alien"])
	var copy := Snapshot.decode(var_to_bytes(data))
	_check(copy != null and copy.spell_queue == ["balloon"] and not copy.snowplow.is_empty()
		and not copy.store_spell("alien"), "L’ancien flocon reste actif sans bloquer la première place.")
	if copy == null:
		return
	copy = Snapshot.decode(Snapshot.encode(copy))
	_check(copy != null, "Recharger le surplus d’une ancienne file.")
	if copy == null:
		return
	for i in 240:
		copy.step(FRAME, 0.0, false)
	_check(copy.spell_queue == ["balloon"], "Le pouvoir suivant est conservé même après une nouvelle sauvegarde.")
	data.spell_queue.append_array(["alien", "balloon", "snowflake"])
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refuser un dépassement de l’ancienne capacité.")
	data.talent_ranks = {"capacity": 3}
	copy = Snapshot.decode(var_to_bytes(data))
	_check(copy != null and copy.talent_ranks.capacity == 2 and copy.spell_capacity() == 3
		and copy.spell_queue == ["balloon", "alien", "alien"], "Une ancienne file pleine passe à trois places.")
