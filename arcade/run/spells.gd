extends "res://arcade/run/controller.gd"
## Choix, lancement et expiration des sorts conservés sur le toit.

# Seules les sauvegardes de l’ancienne file à six places peuvent avoir un surplus.
var _legacy_spells: Array[String] = []
var _spell_started := 0.0
var _spell_finished_at := -1.0


func progress() -> float:
	var run := current_run()
	var elapsed := run.time - _spell_started
	match run.active_spell:
		"snowflake":
			return 1.0 if run.snowplow.is_empty() else clampf(elapsed / run.snowplow.duration, 0.0, 1.0)
		"alien":
			var ride: AlienRide = run.world_driver()._alien_transport
			return 1.0 if ride == null else ride.spell_progress()
		"balloon":
			return clampf(elapsed / BALLOON_SECONDS, 0.0, 1.0)
		"jump", "double_jump":
			return 1.0 if run.jump_height <= 0.0 else run.jump_progress
		_ when run.active_spell in EpicSpell.KINDS:
			return 1.0 if run.epic.is_empty() else run.epic.age / run.epic.duration
		_ when run.active_spell in AttackSpell.KINDS:
			if run.active_spell == Surfer.BALL and run.boss is Surfer:
				return clampf(elapsed / Surfer.RETURN_SECONDS, 0.0, 1.0)
			return 1.0 if run.attack_spell == null else run.attack_spell.progress
	return 0.0


func spell_capacity() -> int:
	var run := current_run()
	if not run.career:
		return MAX_SPELL_CAPACITY
	return Talents.BASE_SPELL_CAPACITY + int(run.talent_ranks.get("capacity", 0))


func _can_choose_spell() -> bool:
	var run := current_run()
	return run.phase == "driving" and not run.finished and run.health > 0.0 and run.active_spell.is_empty() \
		and not run.alien_transport_active()


func swap_spell() -> bool:
	var run := current_run()
	if not _can_choose_spell() or run.spell_queue.size() < 2 or not run.talent_ranks.get("swap", 0):
		return false
	run.spell_queue.append(run.spell_queue.pop_front())
	return true


func request_power(brake_pressed: bool) -> bool:
	var run := current_run()
	# Utiliser les deux entrées du même pilote, avant le partage du frein en coop.
	if not brake_pressed or can_double_jump() or can_rabbit_jump():
		return release_spell()
	if not run.accepts_controls() or run.phase != "driving" or run.health <= 0.0 or run.finished:
		return false
	var effect := ""
	if run.hypnosis_distance_remaining > 0.0:
		run._hypnosis_end_distance = run.distance
		effect = "hypnosis"
	elif run.active_bonus == "shock_absorber":
		run.bonuses.clear_active()
		effect = "shock_absorber"
	elif run.spring_ready and run.super_spring_charges == 0:
		run.spring_ready = false
		effect = "spring"
	elif run.shield_active and run.super_shield_charges == 0:
		run.shield_active = false
		effect = "shield"
	else:
		return release_spell()
	run.scoring.record("cancel_" + effect)
	return true


func can_double_jump() -> bool:
	var run := current_run()
	return run.active_spell == "double_jump" and run.phase == "driving" and not run.finished and run.health > 0.0 \
		and run.jump_height > 0.0 and not run.alien_transport_active()


func can_rabbit_jump() -> bool:
	var run := current_run()
	return run.active_spell == "ultra_rabbit" and not run.epic.is_empty() and run.phase == "driving" \
		and run.health > 0.0 and not run.finished and not run.alien_transport_active()


func release_spell(index := 0) -> bool:
	var run := current_run()
	if index == 0 and can_rabbit_jump():
		run.jumps.take_off("double_jump_again" if run.jump_height > 0.0 else "spell_jump")
		return true
	if index == 0 and can_double_jump():
		# La deuxième impulsion repart de l’altitude courante, même en pleine figure.
		run.spell_queue[0] = "jump"
		run.active_spell = "jump"
		run.jumps.take_off("double_jump_again")
		return true
	if not _can_choose_spell() or index < 0 or index >= run.spell_queue.size() \
			or (index > 0 and not run.talent_ranks.get("direct", 0)):
		return false
	var kind := run.spell_queue[index]
	match kind:
		"magnet", "super_magnet":
			# Libérer la place du lanceur avant la distribution, même avec un seul socle.
			consume(index)
			run.scoring.record("spell_" + kind)
			run.magnet.attract(kind)
			return true
		"rocket":
			if run.world_driver()._stop_sign_remaining > 0.0:
				return false
			consume(index)
			run.bonuses.ignite_rocket()
			run.scoring.record("spell_rocket")
			return true
	if not _start_effect(run, kind):
		return false
	# Le sort actif reste en tête de file jusqu’à son expiration.
	# Ne toucher à l’ordre des autres qu’une fois le lancement accepté.
	if index > 0:
		run.spell_queue.remove_at(index)
		run.spell_queue.push_front(kind)
	run.active_spell = kind
	_spell_started = run.time
	_spell_finished_at = -1.0
	if kind in ["jump", "double_jump"]:
		run.jumps.take_off("spell_" + kind)
	else:
		run.scoring.record("spell_" + kind)
		if kind == "ultra_rabbit":
			run.jumps.take_off("double_jump_again" if run.jump_height > 0.0 else "spell_jump")
	return true


# Les effets instantanés ont déjà consommé leur place. Les autres gardent
# la première place de la file tant que leur animation est en cours.
static func _start_effect(run: Run, kind: String) -> bool:
	match kind:
		"jump", "double_jump":
			if run.jump_height > 0.0:
				return false
		"snowflake":
			run.bonuses.activate(kind)
		"alien":
			if not run.transport.can_start_ride():
				return false
			run.transport.begin_ride()
			run.world_driver().spawns.reserve_next_lap(kind, run.road_lap())
		"balloon":
			if run.jump_height > 0.0:
				return false
			run.motion.end_dodge()
		_ when kind in EpicSpell.KINDS:
			run.epic = EpicSpell.begin(run, kind)
		_ when kind in AttackSpell.KINDS:
			if kind == Surfer.BALL and run.boss is Surfer:
				if not run.boss.active:
					return false
				run.boss.return_ball(run)
			# Les sorts déjà stockés, notamment ceux du combat de Gwen, restent utilisables.
			elif kind != Surfer.BALL or "surfer" in run.powers.victories or run._road_loot_unlocked(kind):
				run.attack_spell = AttackSpell.new(kind, run)
			else:
				return false
		_:
			return false
	return true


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


func advance() -> void:
	var run := current_run()
	if run.attack_spell != null and (run.phase != "driving" or run.alien_transport_active()):
		run.attack_spell = null
	if run.active_spell.is_empty() or (_spell_finished_at < 0.0 and run.spell_progress < 1.0):
		return
	if run.active_spell == "double_jump":
		# Sans relance aérienne, la seconde charge reste utilisable au sol.
		run.spell_queue[0] = "jump"
		run.active_spell = ""
		return
	if _spell_finished_at < 0.0:
		_spell_finished_at = run.time
		run.epic.clear()
		if run.active_spell == "balloon":
			run.jumps.reset()
	elif run.time - _spell_finished_at >= SPELL_FINISH_SECONDS:
		consume(0)
		run.active_spell = ""


func clear() -> void:
	var run := current_run()
	if run.balloon_elapsed >= 0.0:
		run.jumps.reset()
	for i in range(run.impacts.size() - 1, -1, -1):
		if run.impacts[i].has("magnet_next"):
			run.impacts.remove_at(i)
	run.spell_queue.clear()
	_legacy_spells.clear()
	run.airstyle_pending.clear()
	run.epic.clear()
	run.attack_spell = null
	run.active_spell = ""
	run.spell_completed = 0
	_spell_finished_at = -1.0


func advance_attacks(dt: float) -> void:
	var run := current_run()
	# Les cibles sont encore dans le repère du sous-pas précédent.
	for player in run.contact_drivers():
		if player.phase != "driving":
			continue
		for effect: Dictionary in player.impacts:
			if effect.has("magnet_next"):
				player.magnet.sweep(effect)
		if not player.epic.is_empty():
			EpicSpell.advance(run, player, dt)
		var shot: AttackSpell = player.attack_spell
		if shot != null:
			shot.advance(run, player, dt)
			if shot.finished:
				player.attack_spell = null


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
	if not run.active_spell.is_empty() and (run.spell_queue.is_empty() or run.active_spell != run.spell_queue[0]):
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
