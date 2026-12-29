extends "res://arcade/run/controller.gd"
## Choix, lancement et expiration des sorts conservés sur le toit.

# Seules les sauvegardes de l’ancienne file à six places peuvent avoir un surplus.
var _legacy_spells: Array[String] = []


func spell_capacity() -> int:
	var run := current_run()
	if not run.career and not run.coop_talents:
		return MAX_SPELL_CAPACITY
	return Talents.BASE_SPELL_CAPACITY + int(run.talent_ranks.get("capacity", 0))


func _can_choose_spell() -> bool:
	var run := current_run()
	return run.phase == "driving" and not run.finished and run.health > 0.0


func swap_spell() -> bool:
	var run := current_run()
	if not _can_choose_spell() or run.spell_queue.size() < 2 or not run.talent_ranks.get("swap", 0):
		return false
	run.jumps.second_jump_ready = false
	run.spell_queue.append(run.spell_queue.pop_front())
	return true


# Même arbitrage pour l’aperçu cinématique et pour la commande effective.
func _brake_action() -> String:
	var run := current_run()
	if can_rabbit_jump():
		return "rabbit"
	if can_double_jump():
		return ""
	if run.hypnosis_distance_remaining > 0.0:
		return "hypnosis"
	if run.active_bonus == "shock_absorber":
		return "shock_absorber"
	if run.spring_ready and run.super_spring_charges == 0:
		return "spring"
	if run.shield_active and run.super_shield_charges == 0:
		return "shield"
	return ""


func pending_ultra(index := 0, brake_pressed := false) -> String:
	var run := current_run()
	if not _can_choose_spell() or index < 0 or index >= run.spell_queue.size():
		return ""
	if index > 0 and not run.talent_ranks.get("direct", 0):
		return ""
	if brake_pressed and not _brake_action().is_empty():
		return ""
	var kind := run.spell_queue[index]
	return kind if kind in ULTRA_SPELLS else ""


func request_power(brake_pressed: bool) -> bool:
	var run := current_run()
	# Utiliser les deux entrées du même pilote, avant le partage du frein en coop.
	if not _can_choose_spell():
		return false
	var effect := _brake_action() if brake_pressed else ""
	match effect:
		"":
			return release_spell()
		"rabbit":
			_launch_jump(run)
			return true
		"hypnosis":
			run._hypnosis_end_distance = run.distance
		"shock_absorber":
			run.bonuses.clear_active()
		"spring":
			run.spring_ready = false
		"shield":
			run.shield_active = false
	run.scoring.record("cancel_" + effect)
	return true


func can_double_jump() -> bool:
	var run := current_run()
	return _can_choose_spell() and run.jumps.second_jump_ready and run.jump_height > 0.0


func can_rabbit_jump() -> bool:
	return _can_choose_spell() and "ultra_rabbit" in current_run().epics


static func _launch_jump(run: Run, kind := "jump") -> void:
	run.transport.interrupt_ride()
	var relaunch := kind == "jump" and run.jump_height > 0.0
	run.jumps.take_off("double_jump_again" if relaunch else "spell_" + kind)


func release_spell(index := 0) -> bool:
	var run := current_run()
	if not _can_choose_spell() or index < 0:
		return false
	# Avec le lapin, l’appui simple garde la priorité à la file.
	if index == 0 and run.spell_queue.is_empty() and can_rabbit_jump():
		_launch_jump(run)
		return true
	if index >= run.spell_queue.size() or (index > 0 and not run.talent_ranks.get("direct", 0)):
		return false
	var kind := run.spell_queue[index]
	if kind not in SPELLS or (kind == "alien" and not run.transport.can_start_ride()):
		return false
	if kind == Surfer.BALL:
		if run.boss is Surfer:
			if not run.boss.active:
				return false
		elif "surfer" not in run.powers.victories and not run._road_loot_unlocked(kind):
			return false

	# Valider avant de modifier la file. L’aimant peut la remplir dès son lancement.
	if kind == "double_jump":
		run.spell_queue.remove_at(index)
		run.spell_queue.push_front("jump")
	else:
		consume(index)
	_launch(run, kind)
	return true


static func _launch(run: Run, kind: String) -> void:
	if kind in ["jump", "double_jump"]:
		_launch_jump(run, kind)
		return
	if kind not in AttackSpell.KINDS:
		run.transport.interrupt_ride()
	match kind:
		"magnet", "super_magnet":
			run.scoring.record("spell_" + kind)
			run.magnet.attract(kind)
			return
		"rocket":
			run.bonuses.ignite_rocket()
		"snowflake":
			run.bonuses.activate(kind)
		"alien":
			run.transport.begin_ride()
			run.world_driver().spawns.reserve_next_lap(kind, run.road_lap())
		"balloon":
			run.jumps.start_balloon()
		_ when kind in EpicSpell.KINDS:
			# Une nouvelle invocation de la même espèce renouvelle sa durée.
			run.epics.erase(kind)
			run.epics[kind] = EpicSpell.begin(run, kind)
		_ when kind in AttackSpell.KINDS:
			if kind == Surfer.BALL and run.boss is Surfer:
				run.boss.return_ball(run)
			else:
				run.attack_spells.append(AttackSpell.new(kind, run))
	run.scoring.record("spell_" + kind)
	if kind == "ultra_rabbit":
		run.jumps.take_off("double_jump_again" if run.jump_height > 0.0 else "spell_jump")


func consume(index: int) -> void:
	var run := current_run()
	run.spell_queue.remove_at(index)
	refill()
	run.spell_completed += 1


func refill() -> void:
	var run := current_run()
	while run.spell_queue.size() < spell_capacity():
		if not _legacy_spells.is_empty():
			run.spell_queue.append(_legacy_spells.pop_front())
		elif not run.airstyle_pending.is_empty():
			run.spell_queue.append(run.airstyle_pending.pop_front())
		else:
			break


func clear() -> void:
	var run := current_run()
	if run.balloon_elapsed >= 0.0:
		run.jumps.reset()
	for i in range(run.impacts.size() - 1, -1, -1):
		if run.impacts[i].has("magnet_next"):
			run.impacts.remove_at(i)
	run.jumps.second_jump_ready = false
	run.spell_queue.clear()
	_legacy_spells.clear()
	run.airstyle_pending.clear()
	run.epics.clear()
	run.attack_spells.clear()
	run.spell_completed = 0


func advance_attacks(dt: float) -> void:
	var run := current_run()
	# Les cibles sont encore dans le repère du sous-pas précédent.
	for player in run.contact_drivers():
		if player.phase != "driving":
			continue
		if not run.alien_transport_active():
			for effect: Dictionary in player.impacts:
				if effect.has("magnet_next"):
					player.magnet.sweep(effect)
			for kind: String in player.epics.keys():
				var effect: Dictionary = player.epics[kind]
				EpicSpell.advance(run, player, effect, dt)
				if effect.age >= effect.duration:
					player.epics.erase(kind)
		# Résoudre les contacts dans l’ordre des lancers, même pendant le transport.
		var index := 0
		while index < player.attack_spells.size():
			var shot: AttackSpell = player.attack_spells[index]
			shot.advance(run, player, dt)
			if shot.finished:
				player.attack_spells.remove_at(index)
			else:
				index += 1


func store_spell(kind: String) -> bool:
	var run := current_run()
	if run.spell_queue.size() >= spell_capacity():
		return false
	run.spell_queue.append(kind)
	return true


func valid_queue() -> bool:
	var run := current_run()
	var capacity := spell_capacity()
	if run.spell_queue.size() > capacity:
		return false
	if not _legacy_spells.is_empty() and (not run.career or _legacy_spells.size() > 3):
		return false
	if not _legacy_spells.is_empty() or not run.airstyle_pending.is_empty():
		if run.spell_queue.size() != capacity:
			return false
	for queue in [run.spell_queue, _legacy_spells, run.airstyle_pending]:
		for kind in queue:
			if kind not in SPELLS:
				return false
	return true
