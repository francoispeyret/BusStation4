extends SceneTree
## Les figures sont comptées du décollage à la réception, indépendamment des points.

const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Coop := preload("res://arcade/coop_run.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_thresholds()
	_career()
	_ultra_combo()
	_spins()
	_double_jump()
	_interruption()
	_draws()
	_full_queue()
	_resume()
	_coop()
	if not _failed:
		print("AIRSTYLE, figures terminées, paliers, raretés, réserve et reprise solo/coop vérifiés.")
	quit(1 if _failed else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		_failed = true


func _quiet(run: Run) -> void:
	run.objects.clear()
	run.traffic.clear()
	run._traffic._next_spawn = INF
	run.spawns._next_road_item_z = INF


func _run(seed_value := 27, career := false) -> Run:
	var run := Run.new(true, false)
	run.start(seed_value, false, 0.0, Run.LIGHT_NOON_SECONDS, {} if career else null)
	_quiet(run)
	return run


func _tricks(run: Run, count: int) -> void:
	for i in count:
		if i % 3 == 2:
			run.request_dodge(1)
		run.step(FRAME, 1.0 if i % 3 == 0 else 0.0, false, 1.0 if i % 3 == 1 else 0.0)
		for frame in 28:
			run.step(FRAME, 0.0, false)


func _land(run: Run) -> void:
	for frame in 1500:
		if run.jump_height == 0.0:
			return
		run.step(FRAME, 0.0, false)
	_check(false, "Le saut doit se terminer")


func _thresholds() -> void:
	for count in [0, 1, 2, 3, 4, 5, 6, 7, 8]:
		var run := _run(34, count in [2, 4, 5, 6, 8])
		var events: Array[String] = []
		run.event_happened.connect(func(kind: String, _points: int): events.append(kind))
		var relaunch: bool = count > 4
		if relaunch:
			run.store_spell("double_jump")
			run.super_spring_charges = 3
			run.spring_ready = true
			run.release_spell()
			_tricks(run, 4)
			_check(run.release_spell(), "Seconde impulsion après quatre figures")
			_tricks(run, count - 4)
		else:
			run.spring_ready = true
			run.jumps.take_off()
			_tricks(run, count)
		_check(run.airstyle_count == count and not events.has("airstyle") and run.jumps._airstyle_draws == 0,
			"Pas de gain en vol à %d figures" % count)
		for mark in [4, 6]:
			_check(run.quests.reached.has("figures_%d" % mark) == (run.career and count >= mark),
				"Palier %d en un vol à %d figures" % [mark, count])
		_land(run)
		for frame in 5:
			run.step(FRAME, 0.0, false)
		var expected := 1 if count >= 3 else 0
		_check(run.airstyle_count == 0 and events.count("airstyle") == expected and run.jumps._airstyle_draws == expected,
			"Une seule récompense du meilleur palier à %d figures" % count)
		_check(run.airstyle_figures == count * expected and events.count("spin") == count
			and run.combo_hundredths == 110 + 10 * int(relaunch) + count * 5, "Aucun point de collecte ajouté au combo")
		if expected:
			if count >= 6:
				_check(run.airstyle_rarity == "EPIC" and (run.airstyle_reward == Run.EpicSpell.GIGA) == (count >= 8),
					"ULTRA à six ou sept figures, GIGA dès huit")
			_check(run.airstyle_reward in Run.AIRSTYLE_REWARDS[run.airstyle_rarity]
				and (count >= 4 or run.airstyle_rarity != "R"), "Pouvoir éligible au palier atteint")
			var bursts := run.impacts.filter(func(hit): return hit.type == "airstyle")
			_check(bursts.size() == 1 and bursts[0].figures == count and bursts[0].rarity == run.airstyle_rarity
				and bursts[0].reward == run.airstyle_reward, "Une célébration correspondant au tirage")


func _career() -> void:
	# Le premier tirage de cette graine vaut 100. Il distingue le petit palier
	# (peu commun) du grand (ULTRA), y compris quand les deux commencent à trois.
	for ranks in [{}, {"airstyle_small": 1}, {"airstyle_big": 1}, {"airstyle_small": 1, "airstyle_big": 1}]:
		var first := 2 if ranks.has("airstyle_small") else 3
		var second := 3 if ranks.has("airstyle_big") else 4
		for count in range(1, 5):
			var run := Run.new(true, false)
			run.start(15, false, 0.0, Run.LIGHT_NOON_SECONDS, ranks)
			_quiet(run)
			run.spring_ready = true
			run.jumps.take_off()
			_tricks(run, count)
			var copy := Snapshot.decode(Snapshot.encode(run))
			_check(copy != null and copy.talent_ranks == ranks, "Les talents sont conservés en vol")
			if copy == null:
				continue
			_land(run)
			_land(copy)
			var expected := "EPIC" if count >= second else ("U" if count >= first else "")
			_check(run.airstyle_rarity == expected and run.jumps._airstyle_draws == int(count >= first)
				and run.airstyle_figures == (count if count >= first else 0)
				and Snapshot.encode(run) == Snapshot.encode(copy),
				"Un seul tirage au meilleur palier à %d figures avec %s" % [count, ranks])
			if not expected:
				continue
			_check(Snapshot.decode(Snapshot.encode(run)) != null, "Reprise du gain après l’atterrissage")
			if count == 2 or (count == 3 and expected == "EPIC"):
				run.talent_ranks.clear()
				_check(Snapshot.decode(Snapshot.encode(run)) == null, "Refus d’un gain sans le talent requis")
		for roll in range(1, 101):
			for count in range(first, 9):
				var base := 3 if count < second else maxi(count, 4)
				_check(Run._airstyle_rarity(count, roll, ranks) == Run._airstyle_rarity(base, roll),
					"Les talents changent les seuils sans changer les probabilités")


func _ultra_combo() -> void:
	var ranks := {"airstyle_ultra": 1}
	for roll in range(1, 101):
		_check(Run._airstyle_rarity(5, roll, ranks) == "EPIC", "ULTRA garanti dès cinq figures")
		_check(Run._airstyle_rarity(4, roll, ranks) == Run._airstyle_rarity(4, roll), "Tirage inchangé à quatre figures")
	var run := Run.new()
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, ranks, {}, ["ultra_cat", "giga_eagle"])
	_quiet(run)
	run.store_spell("double_jump")
	run.contacts.encounter({"type": "super_spring"})
	run.release_spell()
	_tricks(run, 3)
	run.release_spell()
	_tricks(run, 2)
	_land(run)
	_check(run.airstyle_figures == 5 and run.airstyle_reward == "ultra_cat" and run.quests.counts.epic == 1,
		"Cinq figures en un même vol donnent le seul ULTRA disponible")
	_check(Snapshot.decode(Snapshot.encode(run)) != null, "Reprise après le gain à cinq figures")
	run.jumps.grant_airstyle(8)
	_check(run.airstyle_reward == "giga_eagle", "Le GIGA conserve la priorité à huit figures")
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, ranks)
	run.jumps.grant_airstyle(5)
	_check(run.airstyle_rarity == "R", "Repli rare si aucun ULTRA n’est disponible")


func _spins() -> void:
	var run := _run(27, true)
	run.spring_ready = true
	run.jumps.take_off()
	for frame in 22:
		run.step(FRAME, 1.0, false)
	run.step(FRAME, 1.0, false, 1.0)
	_check(run.airstyle_count == 0 and run.jumps._queued_spin != Vector3.ZERO, "Une figure réservée ne compte pas")
	for frame in 6:
		run.step(FRAME, 1.0, false, 1.0)
	_check(run.airstyle_count == 1 and run.spin_axis == Vector3.LEFT, "Seul le tonneau est terminé")
	for frame in 60:
		run.step(FRAME, 1.0, false, 1.0)
	_check(run.airstyle_count == 2, "Un appui maintenu ne multiplie pas les figures")
	_land(run)
	run.spring_ready = true
	run.jumps.take_off()
	_tricks(run, 1)
	_land(run)
	_check(run.jumps._airstyle_draws == 0, "Les figures de deux sauts distincts ne se cumulent pas")
	run.spring_ready = true
	run.jumps.take_off()
	_tricks(run, 3)
	_land(run)
	_check(run.quests.counts.figures == 3 and not run.quests.reached.has("figures_4"), "Seule la meilleure série compte")


func _double_jump() -> void:
	var run := _run(27, true)
	run.store_spell("double_jump")
	run.contacts.encounter({"type": "super_spring"})
	run.release_spell()
	_tricks(run, 2)
	_check(run.release_spell() and run.airstyle_count == 2, "La relance en vol conserve les figures")
	_tricks(run, 2)
	_land(run)
	_check(run.jumps._airstyle_draws == 1 and run.airstyle_figures == 4, "Une seule réception pour un double saut")
	_check(run.quests.reached.has("figures_4") and not run.quests.reached.has("figures_6"),
		"Deux figures par impulsion valident seulement le premier palier")

	run = _run(28, true)
	run.store_spell("double_jump")
	run.contacts.encounter({"type": "super_spring"})
	run.release_spell()
	_tricks(run, 3)
	_check(not run.quests.reached.has("figures_4") and run.release_spell(), "Relance après trois figures")
	_tricks(run, 3)
	_check(run.jump_height > 0.0 and run.quests.reached.has_all(["figures_4", "figures_6"]),
		"Trois figures par impulsion valident les deux objectifs avant l’atterrissage")
	_land(run)
	_check(run.quests.counts.figures == 6 and run.jumps._airstyle_draws == 1, "Un seul vol de six figures")


func _interruption() -> void:
	var run := _run()
	run.spring_ready = true
	run.jumps.take_off()
	_tricks(run, 3)
	run.store_spell("alien")
	_check(run.release_spell() and run.airstyle_count == 0 and run.jumps._airstyle_draws == 0,
		"Un enlèvement en vol annule le saut")
	run = _run()
	run.spring_ready = true
	run.jumps.take_off()
	_tricks(run, 4)
	run.health = 1.0
	run.damage.hit_traffic("bus", 1.0)
	_tricks(run, 3)
	_check(run.airstyle_count == 0 and run.jumps._airstyle_draws == 0, "Un crash ne rapporte aucun sort")


func _draws() -> void:
	for figures in [3, 4, 5, 6, 7, 8]:
		var counts := {"C": 0, "U": 0, "R": 0, "EPIC": 0}
		for roll in range(1, 101):
			counts[Run._airstyle_rarity(figures, roll)] += 1
		var expected := [75, 25, 0, 0] if figures == 3 else [20, 60, 15, 5]
		if figures >= 6:
			expected = [0, 0, 0, 100]
		_check(counts.values() == expected, "Poids des raretés à %d figures" % figures)
	var run := _run()
	var seen := {}
	var placement := run.spawns._placement_rng.state
	var loot := run.spawns._loot_rng.state
	for i in 800:
		run.spells.clear()
		run.impacts.clear()
		run.jumps.grant_airstyle(4 + i % 2)
		seen[run.airstyle_reward] = true
		if run.airstyle_reward in Run.SPELLS:
			_check(run.spell_queue == [run.airstyle_reward], "Le sort rejoint le toit")
		else:
			_check(run.spell_queue.is_empty(), "Un effet automatique n’occupe aucun socle")
	_check(seen.size() == 34 and seen.has_all(Run.EPIC_REWARDS) and not seen.has(Run.EpicSpell.GIGA)
		and not seen.has("hypnosis") and not seen.has("shock_absorber"),
		"À quatre ou cinq figures, les 24 pouvoirs non épiques et les dix épiques hors GIGA sont accessibles")
	seen.clear()
	for i in 200:
		run.spells.clear()
		run.jumps.grant_airstyle(6 + i % 2)
		seen[run.airstyle_reward] = true
		_check(run.airstyle_reward in Run.EPIC_REWARDS, "Une récompense épique garantie")
	_check(seen.size() == 10, "Tous les ULTRA et la MÉGA poule peuvent être gagnés")
	for figures in [8, 9, 15]:
		run.spells.clear()
		run.jumps.grant_airstyle(figures)
		_check(run.spell_queue == ["giga_eagle"], "GIGA aigle garanti à partir de huit figures")
	_check(run.spawns._placement_rng.state == placement and run.spawns._loot_rng.state == loot and run.spawns._loot_ready_z.is_empty(),
		"Aucun décalage des tirages ou des délais des bonus de route")
	var locked := Run.new()
	locked.start(27)
	for i in 200:
		locked.spells.clear()
		locked.jumps.grant_airstyle(4)
		_check(locked.airstyle_reward not in ["shield", "super_shield", "surfer_ball"], "Respect des déblocages des boss")


func _full_queue() -> void:
	var run := _run(27, true)
	run.store_spell("rocket")
	for i in 20:
		run.jumps.grant_airstyle(4)
		if run.airstyle_pending.size() == 2:
			break
	_check(run.spell_queue == ["rocket"] and run.airstyle_pending.size() == 2, "Conserver les gains sans écraser un sort")
	if run.airstyle_pending.size() != 2:
		return
	var pending := run.airstyle_pending.duplicate()
	run = Snapshot.decode(Snapshot.encode(run))
	_check(run != null and run.airstyle_pending == pending, "Reprise de la file d’attente")
	if run == null:
		return
	_check(run.release_spell() and run.spell_queue == [pending[0]] and run.airstyle_pending == [pending[1]],
		"Le premier gain en attente prend la place libérée")
	run.start(27)
	_check(run.airstyle_pending.is_empty() and run.airstyle_reward.is_empty() and run.jumps._airstyle_draws == 0,
		"Aucune récompense conservée après redémarrage")


func _resume() -> void:
	for figures in [4, 5]:
		var lucky := _run(15) # Le premier tirage vaut 100.
		lucky.jumps.grant_airstyle(figures)
		var restored := Snapshot.decode(Snapshot.encode(lucky))
		_check(restored != null and restored.airstyle_rarity == "EPIC" and restored.airstyle_reward in Run.EPIC_REWARDS
			and restored.spell_queue == [lucky.airstyle_reward], "Reprise d’un épique gagné à %d figures" % figures)
		lucky.airstyle_figures = 3
		_check(Snapshot.decode(Snapshot.encode(lucky)) == null, "Refus d’un ULTRA à trois figures")
		lucky.airstyle_figures = figures
		lucky.airstyle_reward = Run.EpicSpell.GIGA
		_check(Snapshot.decode(Snapshot.encode(lucky)) == null, "Refus du GIGA aigle à %d figures" % figures)
	var run := _run(0xff12abcd)
	run.spring_ready = true
	run.jumps.take_off()
	_tricks(run, 3)
	run.step(FRAME, -1.0, false)
	var state := Snapshot.encode(run)
	var copy := Snapshot.decode(state)
	_check(copy != null and copy.airstyle_count == 3, "Reprise pendant la quatrième figure")
	if copy == null:
		return
	_land(run)
	_land(copy)
	_check(run.airstyle_figures == 4 and Snapshot.encode(copy) == Snapshot.encode(run), "Tirage identique après reprise")
	var saved: Dictionary = bytes_to_var(state)
	saved.airstyle_count = -1
	_check(Snapshot.decode(var_to_bytes(saved)) == null, "Refus d’un compteur négatif")
	for key in ["airstyle_count", "airstyle_rarity", "airstyle_figures", "airstyle_reward", "airstyle_pending", "_airstyle_draws"]:
		saved.erase(key)
	var legacy := Snapshot.decode(var_to_bytes(saved))
	_check(legacy != null and legacy.airstyle_count == 0 and legacy.airstyle_reward.is_empty(), "Reprise d’une ancienne sauvegarde")


func _coop() -> void:
	var race := Coop.new()
	# Reproduire le tirage du warp avec tous les pouvoirs peu communs débloqués.
	race.start(9, false, ["warp", "super_spring", "double_jump", Run.AttackSpell.SAW, "super_bike", "super_eagle"])
	_quiet(race.camera_run())
	var start := Run.Road.metres_at_z(race.camera_run().course_z())
	for player in race.players:
		player.spring_ready = true
		player.jumps.take_off()
	for frame in 120:
		var input := Vector4(0, 0, 1, 0) if frame % 30 == 0 else Vector4.ZERO
		race.step(FRAME, [input, input if frame < 90 else Vector4.ZERO])
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Reprise coop en l’air")
	if copy == null:
		return
	for frame in 420:
		race.step(FRAME, NEUTRAL)
		copy.step(FRAME, NEUTRAL)
	_check(race.players[0].airstyle_figures == 4 and race.players[1].airstyle_figures == 3
		and Snapshot.encode_coop(race) == Snapshot.encode_coop(copy), "Les deux pilotes gardent leur propre série à la reprise")
	for player in race.players:
		_check(race.players[0].airstyle_reward == "warp"
			and is_equal_approx(Run.Road.metres_at_z(player.course_z()) - start - player.distance, 100.0),
			"Le warp gagné en vol par J1 déplace les deux bus une fois à la réception")
