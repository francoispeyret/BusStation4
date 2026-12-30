extends RefCounted
## État de simulation solo ou coop locale. Les données binaires conservent les entiers 64 bits,
## les flottants, les vecteurs et les conteneurs typés, sans sérialiser d'Object.

const Run := preload("res://arcade/run.gd")
const Controller := preload("res://arcade/run/controller.gd")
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
	"attack_spell", "epic", "hypnosis_distance_remaining", "alien_ride",
]


# Les clés sur disque restent celles du premier calendrier, même quand les combats changent de tour.
static var _bosses := Run.BOSS_SCHEDULE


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
		"shared_generators": first.spawns._placement_rng == second.spawns._placement_rng,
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
		if player.depth_offset < 0.0 or player.depth_offset > Run.MAX_DEPTH_OFFSET \
				or not player.coach_contact_size.is_finite() or player.coach_contact_size.x <= 0.0 \
				or player.coach_contact_size.y <= 0.0 \
				or (player.finished and player.phase not in ["stopping", "crashing"]):
			return null
		player.shared_route = RefCounted.new()
	if partner.route._catalogue_size != driver.route._catalogue_size:
		return null
	if partner.endless != driver.endless or partner.finale_difficulty != driver.finale_difficulty:
		return null
	if partner.talent_ranks != driver.talent_ranks or partner.coop_talents != driver.coop_talents:
		return null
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
		data.career = run.career
		data.talent_ranks = run.talent_ranks
		data._rocket_roll_lap = run.spawns._rocket_roll_lap
		data._slip_scale = run.motion._slip_scale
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
	var original_size: int = data.spell_queue.size() if data.get("spell_queue") is Array else 0
	if old_queue:
		data._legacy_spells = run.spells._legacy_spells
	if data.get("_boss") is Dictionary and data._boss.get("id") == "surfer":
		data._boss.get_or_add("reserved_aliens", Vector2i.ZERO)
	if not _restore(run, data) or run.player_count != 1 or run.player_index != 0 or run.finished or run.lanes != Run.LANES:
		return null
	if old_queue and run.career:
		# Vérifier la taille de l’ancienne file avant déduction du pouvoir déjà lancé.
		var rank = run.talent_ranks.get("capacity", 0)
		if not rank is int or rank < 0 or rank > 3 or original_size > 3 + rank:
			return null
		if rank == 3:
			run.talent_ranks.capacity = Run.Talents.LIMITS.capacity
		var slots := run.spell_capacity()
		if run.spell_queue.size() > slots:
			run.spells._legacy_spells = run.spell_queue.slice(slots)
			run.spell_queue.resize(slots)
	return run if _validate_player(run) else null


static func _validate_player(run: Run) -> bool:
	if not Run.EpicSpell.valid(run) or not run.powers.valid() or not run.quests.valid():
		return false
	if run.coop_talents and run.player_count != 2:
		return false
	if not Run.Talents.valid_ranks(run.talent_ranks) or (not run.career and not run.coop_talents and not run.talent_ranks.is_empty()):
		return false
	if not run.route.valid_catalogue():
		return false
	if not run.route.valid_difficulty() or not run.scoring.valid_records() or not run.spawns.valid():
		return false
	if not run.motion.valid() or not run.jumps.valid() or not run.bonuses.valid() or not run.spells.valid_queue():
		return false
	if run.endless:
		if run.lap < Run.ALIEN_BOSS_LAP or run.boss != null or run.defeated_boss != null \
				or not run.encounters._pending_bosses.is_empty() or run.debug_boss_lap > 0 \
				or not Run.Career.BOSSES.all(run.powers.victories.has) \
				or not run.earned_powers().all(run.powers.inherited.has):
			return false
	elif run.lap > Run.ALIEN_BOSS_LAP or run.finale_difficulty != 0:
		return false
	if run.scenic or run.lap < 1 or run.michu_lap != 0 or run.biome not in Run.BIOMES or run.score < 0 \
			or not is_finite(run.health) or run.health < 0.0 or run.health > Run.MAX_HEALTH \
			or not is_finite(run.distance) or run.distance < 0.0 or not is_finite(run.time) or run.time < 0.0 \
			or not is_finite(run.road_z) or not is_finite(run.depth_offset) or not is_finite(run._phase_time) or run._phase_time < 0.0 \
			or not is_finite(run.speed) or not is_finite(run.lane_x) or not is_finite(run.world_heading) \
			or run.rear_wheels.size() != 2:
		return false
	if not _valid_phase(run):
		return false
	# Une sauvegarde antérieure à l’ajout d’un géant peut nommer l’ancien
	# paysage au milieu d’une rencontre. Le décor suit le catalogue du départ.
	var giant := run.giant_for_lap(run.road_lap())
	if not giant.is_empty():
		run.biome = giant.biome
	if run._world_driver == null:
		run.spawns.clear_boss_approach()
	if run.boss is Run.Surfer:
		return _restore_surfer_spells(run)
	return true


static func _valid_phase(run: Run) -> bool:
	if run.phase in CoopRun.STOP_PHASES:
		# Le second bus suit la manœuvre du pilote sans courbe ni horloge propres.
		return run.world_driver() != run or (run.stops.valid_path() and run.stops.remaining_time() >= 0.0)
	if run.phase == "respawning":
		return run.world_driver() != run and run.stops.valid_path()
	if run.phase in CoopRun.BOSS_PHASES:
		return run.boss != null
	return run.phase in ["starting", "driving", "crashing", "stopping"]


static func _restore_surfer_spells(run: Run) -> bool:
	if run.player_count == 1 and run.boss.pickup_footprints.has(Run.Surfer.BALL):
		# Avant la mise en réserve, cette empreinte déclenchait le renvoi au contact.
		run.boss.pickup_footprints.erase(Run.Surfer.BALL)
		run.boss.instruction = Run.Surfer.INSTRUCTION
		if run.phase == "driving":
			run.encounters.prepare_surfer_spells()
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
		if source is Controller and field.name in ["_owner", "_defer_warps", "_pending_warps"]:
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
		if value is Controller:
			# Les champs des contrôleurs conservent leurs clés historiques à la racine.
			data.merge(_capture(value))
		elif key == "attack_spells":
			var shots: Array[Dictionary] = []
			for shot: Run.AttackSpell in value:
				shots.append(_capture(shot))
			data[key] = shots
		elif key == "_pending_bosses":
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
	var legacy_spells := target is Run and not data.has("attack_spells")
	if legacy_spells and not _upgrade_spells(data):
		return false
	var legacy_powers := target is Run and target._world_driver == null and not data.has("powers")
	if target is Run and target._world_driver == null:
		# Conserver l’ordre initial si le duel du tour 40 est déjà programmé, en cours ou terminé.
		var old_order: bool = data.get("lap") is int and data.lap >= Run.SURFER_BOSS_LAP
		if legacy_powers:
			target.powers.legacy_boss_order = old_order
			data.powers = _capture(target.powers)
		elif data.powers is Dictionary:
			data.powers.get_or_add("legacy_boss_order", old_order)
	_supply_legacy_defaults(target, data)
	for field in _fields(target):
		if not _restore_field(target, field, data):
			return false
	if legacy_spells and not data.active_spell.is_empty():
		# La tête des anciennes files représentait aussi l’effet en cours.
		if target.spell_queue.is_empty() or target.spell_queue[0] != data.active_spell:
			return false
		if data.active_spell == "double_jump":
			target.spell_queue[0] = "jump"
		else:
			target.spells.consume(0)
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
					and item.get("z") is float and not target._road_loot_unlocked(kind, target.spawns.loot_lap(item.z)):
				target._objects.remove_at(i)
	if target is Run.BossEncounter:
		_link_boss_items(target)
	return true


# Jusqu’en 0.122, la file et le dernier effet partageaient une horloge et un socle.
static func _upgrade_spells(data: Dictionary) -> bool:
	if not data.get("active_spell") is String or not data.get("_spell_finished_at") is float \
			or not data.get("_spell_started") is float or not data.has("attack_spell"):
		return false
	var active: String = data.active_spell
	if not active.is_empty() and active not in Run.SPELLS:
		return false
	var ongoing: bool = data._spell_finished_at < 0.0
	data.second_jump_ready = active == "double_jump"
	data._balloon_started = data._spell_started if ongoing and active == "balloon" else -1.0
	var shots: Array[Dictionary] = []
	if data.attack_spell != null:
		if not data.attack_spell is Dictionary:
			return false
		shots.append(data.attack_spell)
	data.attack_spells = shots
	var epics: Dictionary[String, Dictionary] = {}
	var effect = data.get("epic", {})
	if not effect is Dictionary:
		return false
	if ongoing and active in Run.EpicSpell.KINDS:
		epics[active] = effect
	elif not effect.is_empty():
		return false
	data.epics = epics
	return true


static func _supply_legacy_defaults(target: RefCounted, data: Dictionary) -> void:
	if target is Run.Career and data.get("counts") is Dictionary and data.get("targets") is Dictionary:
		var missing := ["airstyle", "epic", "distance", "figures", "vehicles", "jump"]
		if not data.has("seen_giants"):
			data.seen_giants = PackedStringArray()
			missing.append_array(["collisions", "speeding"])
		for family in missing:
			if not data.counts.has(family):
				data.counts[family] = 0
				if not data.targets.is_empty():
					data.targets.get_or_add(family, Run.Career.TARGETS[family][0])
	if target is Run:
		# La première démo arrêtait la course à la victoire sur l’Alien.
		if not data.has("endless") and not data.has("finale_difficulty"):
			data.endless = false
			data.finale_difficulty = 0
		# Un amortisseur déjà ramassé pouvait encore afficher jusqu’à 300 m.
		if data.get("active_bonus") == "shock_absorber" and data.get("bonus_remaining") is float:
			data.bonus_remaining = minf(data.bonus_remaining, Run.BONUS_METRES.shock_absorber)
		data.get_or_add("coop_talents", false)
		data.get_or_add("cinematic_protection", 0.0)
		# Sur une ancienne route, les motifs déjà tirés peuvent occuper la voie centrale.
		if not data.has("_first_median_marker") and data.get("road_z") is float and is_finite(data.road_z):
			data._first_median_marker = Run.Road.lap_at_z(data.road_z) + 1
		# Avant les classements par statistique, seul le niveau courant était connu.
		if not data.has("_peak_difficulty"):
			data._peak_difficulty = data.get("_difficulty_percent")
			data._boss_wins = PackedStringArray()
			data._speedrun_start = 0.0
			data._speedrun_ms = 0
		data.get_or_add("_recent_dodges", target.motion._recent_dodges)
		data.get_or_add("_airstyle_draws", target.jumps._airstyle_draws)
		data.get_or_add("_takeoff_distance", -1.0)
		for key in ["guidance_enabled", "super_shield_charges", "super_spring_charges",
				"airstyle_count", "airstyle_figures", "airstyle_rarity", "airstyle_reward", "airstyle_pending"]:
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


static func _restore_field(target: RefCounted, field: Dictionary, data: Dictionary) -> bool:
	var key: String = field.name
	var current = target.get(key)
	if current is Controller:
		return _restore(current, data)
	if not data.has(key):
		return false
	var value = data[key]
	if key == "attack_spells":
		if not value is Array:
			return false
		for state in value:
			if not state is Dictionary or state.get("kind") not in Run.AttackSpell.KINDS:
				return false
			var shot := Run.AttackSpell.new(state.kind, target)
			if not _restore(shot, state):
				return false
			current.append(shot)
	elif key == "_pending_bosses":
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
			return true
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
	return true


static func _restore_power_progress(run: Run) -> void:
	# La sortie de combat conserve le numéro du tour du boss.
	run.restore_past_bosses(run.lap)
	# En coop les anciens fichiers n’ont pas de quêtes. Michu est le seul
	# adversaire qui impose la ville à un tour hors du calendrier des boss.
	if run.quests.reached.has("boss_michu") or run.defeated_boss is Run.Michu \
			or (run.boss is Run.Michu and run.phase == "boss_outro"):
		run.powers.defeat(Run.Michu.ID)
	for marker in run.route._boss_lap_biomes:
		var level := run.lap_for_road_marker(marker)
		if level < run.lap and not Run.BOSS_SCHEDULE.has(level) and run.route._boss_lap_biomes[marker] == Run.Michu.BIOME:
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
