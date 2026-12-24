extends RefCounted
## État de simulation solo ou coop locale. Les données binaires conservent les entiers 64 bits,
## les flottants, les vecteurs et les conteneurs typés, sans sérialiser d'Object.

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Lots := preload("res://view/biomes/city_lots.gd")
const SnowCourse := preload("res://arcade/bosses/snow_course.gd")
# Les accesseurs et l’identité du parcours sont recréés à la reprise.
# Lire "objects" ou "period" n'est pas nécessaire pour figer l'état de la route.
const SKIPPED := [
	"shared_route",
	"dodging", "difficulty_percent", "peak_difficulty", "speedrun_ms", "toll", "period",
	"boss", "defeated_boss", "michu_lap", "objects",
	"traffic", "boarding_progress", "jump_progress", "jump_scale", "can_spin", "balloon_elapsed",
	"spell_progress", "hypnosis_distance_remaining", "alien_ride",
	"_defer_warps", "_pending_warps",
]


# Le catalogue associe aussi une clé fixe à Michu, dont le tour réel dépend des infractions.
static var _bosses := Run.debug_bosses()


static func encode(run: Run) -> PackedByteArray:
	if run.player_count != 1 or run.scenic or run.finished:
		return PackedByteArray()
	return var_to_bytes(_capture(run))


static func encode_coop(race: CoopRun) -> PackedByteArray:
	if race.is_finished():
		return PackedByteArray()
	var first := race.players[0]
	var second := race.players[1]
	return var_to_bytes({
		"driver": race.camera_run().player_index,
		"shared_generators": first._placement_rng == second._placement_rng,
		"players": [_capture(first), _capture(second)],
	})


static func decode_coop(bytes: PackedByteArray) -> CoopRun:
	if bytes.size() < 8:
		return null
	var data = bytes_to_var(bytes)
	if not data is Dictionary or data.is_typed() or not data.get("driver") is int or data.driver not in [0, 1] \
			or not data.get("shared_generators") is bool or not data.get("players") is Array or data.players.size() != 2:
		return null
	# Le partenaire consulte le boss et les passagers du pilote dès la lecture.
	var race := CoopRun.new()
	race.link_players(data.driver)
	var driver := race.camera_run()
	var partner := race.players[1 - data.driver]
	for index: int in [data.driver, 1 - data.driver]:
		var player := race.players[index]
		var state = data.players[index]
		if not state is Dictionary or state.is_typed() or not _restore(player, state):
			return null
		if player.player_index != index or player.player_count != 2 or player.lanes != Run.COOP_LANES \
				or player.career or player.course_seed != driver.course_seed or not _validate_player(player):
			return null
		if not is_finite(player.depth_offset) or player.depth_offset < 0.0 or player.depth_offset > Run.MAX_DEPTH_OFFSET \
				or not player.coach_contact_size.is_finite() or player.coach_contact_size.x <= 0.0 \
				or player.coach_contact_size.y <= 0.0 \
				or (player.finished and player.phase not in ["stopping", "crashing"]):
			return null
		player.shared_route = RefCounted.new()
	if race.is_finished() or partner._boss != null or partner._toll != null:
		return null
	if partner.phase == "respawning" and driver.phase != "boarding":
		return null
	# Après un relais les deux bus référencent les mêmes générateurs. Ne pas
	# rejouer le relais, qui décalerait une deuxième fois le trafic et le boss.
	if data.shared_generators:
		partner._share_road_generators(driver)
	return race


static func decode(bytes: PackedByteArray) -> Run:
	if bytes.size() < 8:
		return null
	var data = bytes_to_var(bytes)
	var run := Run.new()
	if not data is Dictionary or data.is_typed():
		return null
	# Les premières sauvegardes de test précèdent le compteur de Michu.
	if not data.has("_infractions") and not data.has("_michu_lap"):
		data._infractions = 0
		data._michu_lap = 0
	# Une course sauvegardée avant le garage doit reprendre avec sa physique initiale.
	if not data.has("career") and not data.has("talent_ranks"):
		for key in ["career", "talent_ranks", "_rocket_roll_lap", "_slip_scale"]:
			data[key] = run.get(key)
	# Sans historique des quêtes, le profil fixera les cibles au chargement.
	if not data.has("quests"):
		data.quests = _capture(run.quests)
	if data.get("_traffic") is Dictionary and not data._traffic.has("pattern_queue"):
		data._traffic.pattern_queue = run._traffic.pattern_queue
	if not data.has("_recent_patterns"):
		data._recent_patterns = PackedInt32Array()
	if not data.has("_dodge_forced"):
		data._dodge_forced = false
	# Les anciens 360° tournaient uniquement autour de l'axe vertical.
	if not data.has("spin_axis") and data.get("_spin_direction") is float and data.get("spin_angle") is float:
		data.spin_axis = Vector3.DOWN * data._spin_direction
		data.spin_angle = absf(data.spin_angle)
		data.spin_points = 0
		data._held_axes = Vector2.ZERO
		data._queued_spin = Vector3.ZERO
	var old_queue: bool = not data.has("_legacy_spells")
	if old_queue:
		data._legacy_spells = run._legacy_spells
	if data.get("_boss") is Dictionary and data._boss.get("boss_lap") == Run.SURFER_BOSS_LAP:
		data._boss.get_or_add("reserved_aliens", Vector2i.ZERO)
	if not _restore(run, data) or run.player_count != 1 or run.player_index != 0 or run.finished or run.lanes != Run.LANES:
		return null
	if old_queue and run.career:
		# L’ancienne file allait de trois à six pouvoirs. Garder le sort actif
		# en tête et remettre le surplus en jeu à mesure que des places se libèrent.
		var rank = run.talent_ranks.get("capacity", 0)
		if not rank is int or rank < 0 or rank > 3 or run.spell_queue.size() > 3 + rank:
			return null
		if rank == 3:
			run.talent_ranks.capacity = Run.Talents.LIMITS.capacity
		var slots := run.spell_capacity()
		if run.spell_queue.size() > slots:
			run._legacy_spells = run.spell_queue.slice(slots)
			run.spell_queue.resize(slots)
	return run if _validate_player(run) else null


static func _validate_player(run: Run) -> bool:
	if not Run.EpicSpell.valid(run) or not run.powers.valid():
		return false
	if run._peak_difficulty < run._difficulty_percent or run._peak_difficulty < Run.RoadDensity.START_PERCENT \
			or run._peak_difficulty % Run.RoadDensity.LAP_STEP != 0:
		return false
	if not is_finite(run._speedrun_start) or run._speedrun_ms < 0 \
			or run._boss_wins.size() > Run.Career.BOSSES.size() \
			or (run._speedrun_ms > 0) != (run._boss_wins.size() == Run.Career.BOSSES.size()):
		return false
	for id in run._boss_wins:
		if id not in Run.Career.BOSSES or run._boss_wins.count(id) != 1:
			return false
	if not Run.Talents.valid_ranks(run.talent_ranks) or (not run.career and not run.talent_ranks.is_empty()):
		return false
	if run.airstyle_count < 0 or run._airstyle_draws < 0 or run.airstyle_pending.size() > run._airstyle_draws:
		return false
	if run._airstyle_draws == 0:
		if run.airstyle_figures != 0 or not run.airstyle_rarity.is_empty() or not run.airstyle_reward.is_empty():
			return false
	else:
		# La course garde les talents de son départ, même après une réinitialisation au garage.
		var figures := run.airstyle_figures
		if figures < Run.Talents.airstyle_small_threshold(run.talent_ranks) \
				or (figures < Run.Talents.airstyle_big_threshold(run.talent_ranks) and run.airstyle_rarity in ["R", "EPIC"]) \
				or (figures < 8 and run.airstyle_reward == Run.EpicSpell.GIGA) \
				or (figures >= 8 and run._road_loot_unlocked(Run.EpicSpell.GIGA) and run.airstyle_reward != Run.EpicSpell.GIGA) \
				or run.airstyle_reward not in Run.AIRSTYLE_REWARDS.get(run.airstyle_rarity, []):
			return false
	if not run.airstyle_pending.is_empty():
		if run.spell_queue.size() != run.spell_capacity():
			return false
		for kind in run.airstyle_pending:
			if kind not in Run.SPELLS:
				return false
	if run.super_shield_charges < 0 or run.super_shield_charges > 3 or (run.super_shield_charges > 0 and not run.shield_active) \
			or run.super_spring_charges < 0 or run.super_spring_charges > 3 or (run.super_spring_charges > 0 and not run.spring_ready) \
			or not is_finite(run._jump_start_height) or run._jump_start_height < 0.0:
		return false
	for kind in run.spell_queue:
		if kind not in Run.SPELLS:
			return false
	if not run.active_spell.is_empty() and (run.spell_queue.is_empty() or run.active_spell != run.spell_queue[0]):
		return false
	if not run.quests.valid() or run._recent_patterns.size() > Run.RoadPatterns.HISTORY:
		return false
	for plan in run._traffic.pattern_queue:
		if not plan.get("z") is float or not is_finite(plan.z) or not plan.get("lane") is float \
				or absf(plan.lane) != run.lanes.back() or not plan.get("direction") is int or plan.direction not in [-1, 1]:
			return false
	for axis: Vector3 in [run.spin_axis, run._queued_spin]:
		if axis.abs() not in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			return false
	if not is_finite(run.spin_angle) or not is_finite(run._spin_duration) or not is_finite(run._spin_elapsed):
		return false
	if not is_finite(run._jump_rate) or run._jump_rate < 0.0 or (run._jump_rate > 0.0) != (run._jump_peak > 0.0):
		return false
	if run._recent_dodges.size() > run.talent_ranks.get("dodge", 0):
		return false
	var previous_dodge := 0.0
	for dodge_time in run._recent_dodges:
		if not is_finite(dodge_time) or dodge_time < previous_dodge or dodge_time > run.time:
			return false
		previous_dodge = dodge_time
	if run._rocket_roll_lap < 0 or not is_finite(run._slip_scale) or run._slip_scale < 0.7 or run._slip_scale > 1.0:
		return false
	if not run._legacy_spells.is_empty():
		if not run.career or run.spell_queue.size() != run.spell_capacity() or run._legacy_spells.size() > 3:
			return false
		for spell in run._legacy_spells:
			if spell not in Run.SPELLS:
				return false
	if run.scenic or run.lap < 1 or run.biome not in Run.BIOMES or run.score < 0 \
			or not is_finite(run.health) or run.health < 0.0 or run.health > Run.MAX_HEALTH \
			or not is_finite(run.distance) or run.distance < 0.0 or not is_finite(run.time) or run.time < 0.0 \
			or not is_finite(run.road_z) or not is_finite(run._phase_time) or run._phase_time < 0.0 \
			or not is_finite(run.speed) or not is_finite(run.lane_x) or not is_finite(run.world_heading) \
			or run.rear_wheels.size() != 2 or run.spell_queue.size() > run.spell_capacity():
		return false
	if run.phase in CoopRun.STOP_PHASES:
		# Le second bus suit la manœuvre du pilote sans courbe ni horloge propres.
		if run.world_driver() == run and (not is_finite(run._service_duration) or run._service_duration <= 0.0 \
				or run._phase_time > run._service_duration or run._service_path.point_count < 2):
			return false
	elif run.phase == "respawning":
		if run.world_driver() == run or run._service_path.point_count < 2 \
				or not is_finite(run._service_duration) or run._service_duration <= 0.0:
			return false
	elif run.phase in CoopRun.BOSS_PHASES:
		if run.boss == null:
			return false
	elif run.phase not in ["starting", "driving", "crashing", "stopping"]:
		return false
	if not run.active_bonus.is_empty() and not Run.BONUS_METRES.has(run.active_bonus):
		return false
	if run.boss is Run.Surfer:
		if run.player_count == 1 and run.boss.pickup_footprints.has(Run.Surfer.BALL):
			# Avant la mise en réserve, cette empreinte déclenchait le renvoi au contact.
			run.boss.pickup_footprints.erase(Run.Surfer.BALL)
			run.boss.instruction = Run.Surfer.INSTRUCTION
			if run.phase == "driving":
				run._prepare_surfer_spells()
		var reserved: Vector2i = run.boss.reserved_aliens
		var count := reserved[run.player_index]
		if (run.player_count == 1 and reserved.y != 0) or count < 0 or count > run.spell_capacity() + (3 if run.career else 0):
			return false
	return true


# Parcourir les champs déclarés du jeu dans les deux sens, y compris les
# compteurs privés et les champs hérités des boss. Aucune clé du fichier
# ne peut désigner elle-même une propriété à écrire ni un script à charger.
static func _fields(source: RefCounted) -> Array[Dictionary]:
	var fields: Array[Dictionary] = []
	for field in source.get_property_list():
		if (field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		if source is Run:
			if field.name in SKIPPED:
				continue
			# Les liens faibles sont reconstruits par CoopRun. Les données
			# communes ne sont écrites et relues que chez le pilote de la route.
			if source._teammate != null and field.name in ["_teammate", "_world_driver"]:
				continue
			if source._world_driver != null and field.name in ["passengers", "powers"]:
				continue
		if source is Run.AttackSpell and field.name == "progress":
			continue
		fields.append(field)
	return fields


static func _capture(source: RefCounted) -> Dictionary:
	var data := {}
	if source is Run.BossEncounter:
		data.boss_lap = _bosses.find_key(source.get_script())
	for field in _fields(source):
		var key: String = field.name
		var value = source.get(key)
		if key == "_pending_bosses":
			var laps := PackedInt32Array()
			for script in value:
				laps.append(_bosses.find_key(script))
			data[key] = laps
		elif key == "_debug_lighting_boss" and value != null and value == source.boss:
			data[key] = "active"
		elif value is RandomNumberGenerator:
			data[key] = [value.seed, value.state]
		elif value is Curve2D:
			var points := PackedVector2Array()
			for i in value.point_count:
				points.append(value.get_point_position(i))
				points.append(value.get_point_in(i))
				points.append(value.get_point_out(i))
			data[key] = [value.bake_interval, points]
		elif value is RefCounted:
			data[key] = _capture(value)
		else:
			data[key] = value
	return data


static func _restore(target: RefCounted, data: Dictionary) -> bool:
	var legacy_powers := target is Run and target._world_driver == null and not data.has("powers")
	if legacy_powers:
		data.powers = _capture(target.powers)
	if target is Run:
		# Avant les classements par statistique, seul le niveau courant était connu.
		if not data.has("_peak_difficulty"):
			data._peak_difficulty = data.get("_difficulty_percent")
			data._boss_wins = PackedStringArray()
			data._speedrun_start = 0.0
			data._speedrun_ms = 0
		for key in ["guidance_enabled", "_recent_dodges", "epic", "super_shield_charges", "super_spring_charges",
				"airstyle_count", "airstyle_figures", "airstyle_rarity", "airstyle_reward", "airstyle_pending", "_airstyle_draws"]:
			data.get_or_add(key, target.get(key))
		if not data.has("_jump_start_height") and data.get("_jump_scale") is float:
			data._jump_start_height = 0.45 * data._jump_scale if data.get("jump_height", 0.0) != 0.0 else 0.0
	if target is Run.AttackSpell:
		data.get_or_add("_launch_height", target._launch_height)
		data.get_or_add("twin", null)
		data.get_or_add("left_wing", null)
		data.get_or_add("right_wing", null)
		data.get_or_add("_lock", Vector2i(-1, -1))
		data.get_or_add("_remaining_hits", 1)
		data.get_or_add("_boss_hit", false)
	for field in _fields(target):
		var key: String = field.name
		if not data.has(key):
			return false
		var value = data[key]
		var current = target.get(key)
		if key == "_pending_bosses":
			if not value is PackedInt32Array:
				return false
			for lap in value:
				if not _bosses.has(lap):
					return false
				current.append(_bosses[lap])
		elif key == "_debug_lighting_boss" and value is String:
			if value != "active" or not target.boss is Run.Spider:
				return false
			target.set(key, target.boss)
		elif current is RandomNumberGenerator:
			if not value is Array or value.size() != 2 or not value[0] is int or not value[1] is int:
				return false
			current.seed = value[0]
			current.state = value[1]
		elif current is Curve2D:
			if not value is Array or value.size() != 2 or not value[0] is float \
					or not is_finite(value[0]) or value[0] < 0.01 \
					or not value[1] is PackedVector2Array or value[1].size() % 3 != 0:
				return false
			current.bake_interval = value[0]
			var points: PackedVector2Array = value[1]
			for i in range(0, points.size(), 3):
				current.add_point(points[i], points[i + 1], points[i + 2])
		elif field.type == TYPE_OBJECT:
			if value == null and current == null:
				continue
			if not value is Dictionary:
				return false
			if current == null:
				current = _component(target, key, value)
			if current == null or not _restore(current, value):
				return false
			target.set(key, current)
		else:
			if typeof(value) != field.type:
				return false
			if (value is Array or value is Dictionary) and not value.is_same_typed(current):
				return false
			target.set(key, value)
	if legacy_powers:
		_restore_power_progress(target)
	if target is Run:
		# Retirer les anciens tirages préchargés sans toucher au toit ni aux récompenses en attente.
		for i in range(target._objects.size() - 1, -1, -1):
			var item: Dictionary = target._objects[i]
			var kind = item.get("type")
			if kind in Run.EPIC_SPELLS:
				target._objects.remove_at(i)
			elif legacy_powers and target.boss == null and Run.PowerUnlocks.known(kind) \
					and item.get("z") is float and not target._road_loot_unlocked(kind, target._loot_lap(item.z)):
				target._objects.remove_at(i)
	if target is Run.BossEncounter:
		_link_boss_items(target)
	return true


static func _restore_power_progress(run: Run) -> void:
	# La sortie de combat conserve le numéro du tour du boss.
	run.restore_past_bosses(run.lap)
	# En coop les anciens fichiers n’ont pas de quêtes. Michu est le seul
	# adversaire qui impose la ville à un tour hors du calendrier des boss.
	if run.quests.reached.has("boss_michu") or run.defeated_boss is Run.Michu \
			or (run.boss is Run.Michu and run.phase == "boss_outro"):
		run.powers.defeat(Run.Michu.ID)
	for marker in run._boss_lap_biomes:
		var level := run.lap_for_road_marker(marker)
		if level < run.lap and not Run.BOSS_SCHEDULE.has(level) and run._boss_lap_biomes[marker] == Run.Michu.BIOME:
			run.powers.defeat(Run.Michu.ID)
			break


# Les composants permanents existent dès la construction. Seuls les composants
# facultatifs ont besoin d'une fabrique, choisie par le champ de destination.
static func _component(target: RefCounted, key: String, data: Dictionary) -> RefCounted:
	match key:
		"_boss", "_defeated_boss", "_debug_lighting_boss":
			var definition: Script = _bosses.get(data.get("boss_lap"))
			if definition:
				var boss: Run.BossEncounter = definition.new()
				if boss.id == data.get("id"):
					return boss
		"_toll": return Run.Toll.new(1)
		"_alien_transport": return Run.AlienRide.new()
		"attack_spell":
			if data.get("kind") in Run.AttackSpell.KINDS:
				return Run.AttackSpell.new(data.kind, target)
		"course": return SnowCourse.new(0.0, 0.0, 0.0)
		"crash_lot": return Lots.CrashLot.new()
	return null


# Le format Variant recopie chaque dictionnaire. Rétablir les références
# partagées tant que l'élément visé figure encore dans le décor du boss.
static func _link_boss_items(boss: Run.BossEncounter) -> void:
	if boss is Run.Gwen:
		boss._target_tree = _linked(boss.trees, boss._target_tree)
	elif boss is Run.Jackie:
		boss._escape_car = _linked(boss.cars, boss._escape_car)
	elif boss is Run.Spider:
		boss._previous_scorch = _linked(boss.scorches, boss._previous_scorch)
		for i in boss.explosions.size():
			boss.explosions[i] = _linked(boss.scorches, boss.explosions[i])


static func _linked(items: Array[Dictionary], item: Dictionary) -> Dictionary:
	var index := items.find(item)
	return item if index < 0 else items[index]
