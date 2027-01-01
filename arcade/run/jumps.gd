extends "res://arcade/run/controller.gd"
## Décollage, trajectoire aérienne, figures et récompense à la réception.

var _airstyle_draws := 0
var _balloon_started := -1.0
var second_jump_ready := false
var _jump_progress := 0.0
var _jump_start_height := 0.0
var _takeoff_distance := -1.0
var _jump_rate := 0.0
var _jump_peak := 0.0
var _jump_scale := 1.0
var _held_axes := Vector2.ZERO
var _queued_spin := Vector3.ZERO
var _spin_elapsed := 0.0
var _spin_duration := 0.0


func reset_for_start() -> void:
	var run := current_run()
	_held_axes = Vector2.ZERO
	_airstyle_draws = 0
	run.airstyle_figures = 0
	run.airstyle_reward = ""
	run.airstyle_rarity = ""


func start_balloon() -> void:
	var run := current_run()
	run.motion.end_dodge()
	_takeoff_distance = -1.0
	# Reprendre la hauteur courante et laisser finir la figure déjà engagée.
	_balloon_started = run.time
	_jump_start_height = run.jump_height
	_jump_rate = 0.0
	_jump_progress = 0.0
	_jump_peak = 0.0
	_jump_scale = 1.0


func drop_from_ride() -> void:
	var run := current_run()
	if run.jump_height > 0.0:
		# Chute depuis le sommet de la parabole, sans impulsion ni gain de points.
		_jump_start_height = run.jump_height
		_jump_peak = run.jump_height * 0.25
		_jump_rate = 1.0 / AlienRide.DROP_SECONDS


func take_off(event := "jump") -> void:
	_balloon_started = -1.0
	var run := current_run()
	run.motion.end_dodge()
	var rabbit := run.can_rabbit_jump()
	var has_spring := rabbit or run.spring_ready
	var second := event == "double_jump_again" or (event == "spell_double_jump" and run.jump_height > 0.0)
	second_jump_ready = event == "spell_double_jump"
	# Les relances prolongent le même saut. La distance conduite exclut les téléportations.
	if run.career and (not second or _takeoff_distance < 0.0):
		_takeoff_distance = run.distance
	if not second:
		run.airstyle_count = 0
	if has_spring or event != "jump":
		var impulse := run.bonuses.record_impact("spell_jump", 0.62)
		impulse.second = second
		impulse.spring = has_spring
	if not rabbit:
		if run.super_spring_charges > 0:
			run.super_spring_charges -= 1
		run.spring_ready = run.super_spring_charges > 0
	_jump_scale = 1.0
	if has_spring:
		_jump_scale = SPRING_JUMP_SCALE
	elif run.active_bonus == "shock_absorber":
		_jump_scale = SHOCK_JUMP_SCALE
	var factor := Talents.jump_factor(run.talent_ranks)
	var momentum := clampf((run.speed - 30.0) / 115.0, 0.0, 1.0)
	_jump_progress = 0.0
	var duration := SPRING_JUMP_SECONDS if has_spring else (0.60 + 0.68 * momentum) * _jump_scale
	_jump_peak = (1.75 + 2.9 * momentum) * _jump_scale
	_jump_start_height = 0.45 * _jump_scale
	if second or has_spring:
		# Plafonner le vrai sommet de la parabole, départ du bus compris.
		var peak := _jump_peak + _jump_start_height * 0.5 + _jump_start_height ** 2 / (16.0 * _jump_peak)
		# Calculer la relance dans le repère du saut de base pour éviter de cumuler le bonus.
		_jump_start_height = run.jump_height / factor if second else 0.45
		var rise := minf(peak, SPRING_JUMP_HEIGHT) - _jump_start_height
		if second:
			rise = clampf(DOUBLE_JUMP_HEIGHT - _jump_start_height, 0.0, peak)
		_jump_peak = ((sqrt(rise) + sqrt(rise + _jump_start_height)) * 0.5) ** 2
		if second and not has_spring:
			duration *= sqrt(_jump_peak / peak)
	# Étendre la trajectoire et sa durée sans déplacer le bus à la relance.
	_jump_peak *= factor
	_jump_start_height = run.jump_height if second else _jump_start_height * factor
	_jump_rate = maxf(1.0 / duration, run.speed / (3.6 * MAX_JUMP_METRES)) / factor
	run.jump_height = _jump_start_height
	run.motion.update_wheel_contact()
	# Le lapin permet de prolonger le même saut à volonté. Seul le départ
	# depuis le sol marque des points, les figures restent comptées en vol.
	if rabbit and second:
		run.scoring.record("rabbit_bounce")
	else:
		run.scoring.reward("spring_jump" if has_spring and event == "jump" else event, 200 if has_spring else 100, 10)


func read_spin_input(steering: float, depth: float) -> void:
	var run := current_run()
	# Suivre les deux axes dès le sol. Une direction maintenue au décollage
	# laisse l'autre libre et ne relance jamais une figure toute seule.
	var axes := Vector2(signf(steering) if absf(steering) >= SPIN_THRESHOLD else 0.0,
		signf(depth) if absf(depth) >= SPIN_THRESHOLD else 0.0)
	var lateral := axes.x != 0.0 and axes.x != _held_axes.x
	var longitudinal := axes.y != 0.0 and axes.y != _held_axes.y
	_held_axes = axes
	if run.phase == "driving" and run.hypnosis_distance_remaining > 0.0:
		axes = -axes
	if lateral and (not longitudinal or absf(steering) >= absf(depth)):
		request_spin(Vector3.FORWARD * axes.x)
	elif longitudinal:
		request_spin(Vector3.LEFT * axes.y)


func airtime_left() -> float:
	var run := current_run()
	if run.phase == "crashing":
		return CRASH_SECONDS * (CRASH_TOUCHDOWN - run.crash_progress)
	# Le ballon et l’OVNI modifient aussi jump_height, mais seul un tremplin initialise _jump_rate.
	if run.phase == "driving" and _jump_rate > 0.0:
		return (1.0 - _jump_progress) / _jump_rate
	return 0.0


func request_spin(axis: Vector3) -> void:
	var run := current_run()
	# Accepter un appui un peu avant la fin du tour, sans prolonger le vol.
	var remaining := _spin_duration - _spin_elapsed
	var airtime := airtime_left()
	if remaining > SPIN_BUFFER_SECONDS or airtime < remaining + MIN_SPIN_SECONDS:
		return
	if run.spin_axis != Vector3.ZERO:
		_queued_spin = axis
	else:
		_start_spin(axis, airtime)


func _start_spin(axis: Vector3, airtime: float) -> void:
	var run := current_run()
	run.spin_axis = axis
	_spin_duration = minf(SPIN_SECONDS, airtime)
	if run.phase == "driving":
		run.spin_points = run.scoring.reward("spin", 50, 5)


func advance_spin(dt: float) -> void:
	var run := current_run()
	if run.spin_axis == Vector3.ZERO:
		return
	_spin_elapsed += dt
	if _spin_elapsed + 1e-8 >= _spin_duration:
		# Une impulsion ou une figure mise en attente ne compte pas encore.
		if (_jump_rate > 0.0 or _balloon_started >= 0.0) and run.phase in ["driving", "pulling_in", "boss_intro"]:
			run.airstyle_count += 1
			if run.career:
				run.quests.record_figures(run.airstyle_count)
		var next := _queued_spin
		var excess := maxf(0.0, _spin_elapsed - _spin_duration)
		_reset_spin()
		if next == Vector3.ZERO or airtime_left() <= 0.0:
			return
		# La fraction du pas après le premier tour appartient déjà au second.
		_start_spin(next, airtime_left() + excess)
		_spin_elapsed = excess
	run.spin_angle = TAU * smoothstep(0.0, _spin_duration, _spin_elapsed)


func _reset_spin() -> void:
	var run := current_run()
	run.spin_axis = Vector3.ZERO
	run.spin_angle = 0.0
	run.spin_points = 0
	_queued_spin = Vector3.ZERO
	_spin_duration = 0.0
	_spin_elapsed = 0.0


func land_before(seconds: float) -> void:
	var run := current_run()
	if run.jump_height <= 0.0 or _jump_rate <= 0.0:
		return
	var rate := (1.0 - _jump_progress) / maxf(0.1, seconds - 0.1)
	if rate <= _jump_rate:
		return
	# Raccourcir la parabole sans déplacer le bus ni accélérer sa montée.
	# Le terme entre parenthèses dans _advance_jump reste identique à cet instant.
	var peak := _jump_peak * _jump_rate / rate
	_jump_start_height += 4.0 * (_jump_peak - peak) * _jump_progress
	_jump_peak = peak
	_jump_rate = rate


func advance(dt: float) -> void:
	var run := current_run()
	var elapsed := run.balloon_elapsed
	if elapsed >= 0.0:
		advance_spin(dt)
		if elapsed + 1e-8 >= BALLOON_SECONDS:
			_land()
		elif elapsed < BALLOON_BURST_AT:
			run.jump_height = lerpf(_jump_start_height, BALLOON_HEIGHT, smoothstep(0.0, BALLOON_TRANSITION_SECONDS, elapsed))
		elif elapsed < BALLOON_TOUCHDOWN:
			var fall := inverse_lerp(BALLOON_BURST_AT, BALLOON_TOUCHDOWN, elapsed)
			run.jump_height = BALLOON_HEIGHT * (1.0 - fall * fall)
		else:
			var rebound := inverse_lerp(BALLOON_TOUCHDOWN, BALLOON_SECONDS, elapsed)
			run.jump_height = 0.65 * 4.0 * rebound * (1.0 - rebound)
		return
	if run.jump_height == 0.0:
		return
	if _takeoff_distance >= 0.0:
		run.quests.record_jump(floori(run.distance - _takeoff_distance))
	# La fusée d’un des pilotes peut accélérer les deux bus après le décollage.
	_jump_rate = maxf(_jump_rate, run.speed / (3.6 * MAX_JUMP_METRES * Talents.jump_factor(run.talent_ranks)))
	_jump_progress = minf(1.0, _jump_progress + dt * _jump_rate)
	run.jump_height = (_jump_start_height + 4.0 * _jump_peak * _jump_progress) * (1.0 - _jump_progress)
	advance_spin(dt)
	if _jump_progress == 1.0:
		_land()


func _land() -> void:
	var run := current_run()
	if _jump_rate > 0.0 and run.phase == "driving":
		# Dérivée de la parabole au moment où les pneus retrouvent la route.
		run.suspension.land((_jump_start_height + 4.0 * _jump_peak) * _jump_rate)
	var figures := run.airstyle_count
	reset()
	if figures >= Talents.airstyle_small_threshold(run.talent_ranks) and run.health > 0.0 \
			and run.phase in ["driving", "pulling_in", "boss_intro"]:
		grant_airstyle(figures)


func grant_airstyle(figures: int) -> void:
	var run := current_run()
	# Même récompense à la reprise et en LAN, sans modifier la route ni le tirage de l’autre pilote.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(run.course_seed, run.player_index, _airstyle_draws))
	_airstyle_draws += 1
	run.airstyle_figures = figures
	var roll := rng.randi_range(1, 100)
	run.airstyle_rarity = _airstyle_rarity(figures, roll, run.talent_ranks)
	var choices: Array[String] = []
	var driver = run.world_driver()
	# Un GIGA encore verrouillé laisse place aux autres épiques disponibles.
	var giga: bool = figures >= 8 and driver._road_loot_unlocked(EpicSpell.GIGA)
	var open_ultra := false
	if run.airstyle_rarity == "EPIC" and not giga:
		var unlocked := EPIC_REWARDS.any(driver._road_loot_unlocked)
		# Dès quatre figures, le tirage à 5 % inclut les neuf ULTRA sans les débloquer.
		# Même au palier garanti, conserver cette chance si la collection est vide.
		open_ultra = figures >= 4 and roll > 100 - AIRSTYLE_ULTRA_CHANCE \
			and (not unlocked or figures < Talents.airstyle_ultra_threshold(run.talent_ranks))
		if not unlocked and not open_ultra:
			run.airstyle_rarity = "R"
	for kind: String in AIRSTYLE_REWARDS[run.airstyle_rarity]:
		if run.airstyle_rarity == "EPIC" and (kind == EpicSpell.GIGA) != giga:
			continue
		if not (open_ultra and kind in ULTRA_SPELLS) and not driver._road_loot_unlocked(kind):
			continue
		# Le duel de Brice met de côté jusqu’à une file d’OVNI par pilote.
		if kind == "alien" and (run.boss != null or run.spell_queue.count(kind) + run.airstyle_pending.count(kind) >= run.spell_capacity()):
			continue
		if kind == "warp" and (run.phase != "driving" or driver.phase != "driving"):
			continue
		choices.append(kind)
	run.airstyle_reward = choices[rng.randi_range(0, choices.size() - 1)]
	if run.airstyle_reward in SPELLS:
		if not run.store_spell(run.airstyle_reward):
			run.airstyle_pending.append(run.airstyle_reward)
	else:
		run.bonuses.apply(run.airstyle_reward)
	var burst := run.bonuses.record_impact("airstyle", 1.15)
	burst.figures = figures
	burst.rarity = run.airstyle_rarity
	burst.reward = run.airstyle_reward
	run.scoring.record("airstyle")


func reset() -> void:
	var run := current_run()
	_balloon_started = -1.0
	_takeoff_distance = -1.0
	second_jump_ready = false
	run.jump_height = 0.0
	run.airstyle_count = 0
	_jump_start_height = 0.0
	_reset_spin()
	_jump_progress = 0.0
	_jump_rate = 0.0
	_jump_peak = 0.0
	_jump_scale = 1.0


func valid() -> bool:
	var run := current_run()
	if _takeoff_distance != -1.0 and (not run.career or _jump_rate <= 0.0 or not is_finite(_takeoff_distance) \
			or _takeoff_distance < 0.0 or _takeoff_distance > run.distance):
		return false
	if second_jump_ready and (run.spell_queue.is_empty() or run.spell_queue[0] != "jump"):
		return false
	if _balloon_started != -1.0 and (not is_finite(_balloon_started) or _balloon_started < 0.0 \
			or _balloon_started > run.time or run.balloon_elapsed >= BALLOON_SECONDS or _jump_rate != 0.0):
		return false
	if not is_finite(_jump_start_height) or _jump_start_height < 0.0:
		return false
	if not is_finite(_jump_rate) or _jump_rate < 0.0 or (_jump_rate > 0.0) != (_jump_peak > 0.0):
		return false
	if not is_finite(run.spin_angle) or not is_finite(_spin_duration) or not is_finite(_spin_elapsed):
		return false
	for axis: Vector3 in [run.spin_axis, _queued_spin]:
		if axis.abs() not in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			return false
	return _valid_airstyle(run)


func _valid_airstyle(run: Run) -> bool:
	if run.airstyle_count < 0 or _airstyle_draws < 0 or run.airstyle_pending.size() > _airstyle_draws:
		return false
	if _airstyle_draws == 0:
		if run.airstyle_figures != 0 or not run.airstyle_rarity.is_empty() or not run.airstyle_reward.is_empty():
			return false
	else:
		# La course garde les talents de son départ, même après une réinitialisation au garage.
		var figures := run.airstyle_figures
		if figures < Talents.airstyle_small_threshold(run.talent_ranks) \
				or (figures < Talents.airstyle_big_threshold(run.talent_ranks) and run.airstyle_rarity in ["R", "EPIC"]) \
				or (figures < 8 and run.airstyle_reward == EpicSpell.GIGA) \
				or (figures >= 8 and run._road_loot_unlocked(EpicSpell.GIGA) and run.airstyle_reward != EpicSpell.GIGA) \
				or run.airstyle_reward not in AIRSTYLE_REWARDS.get(run.airstyle_rarity, []):
			return false
	return true
