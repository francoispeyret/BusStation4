extends RefCounted
## État de simulation solo. Les données binaires conservent les entiers 64 bits,
## les flottants, les vecteurs et les conteneurs typés, sans sérialiser d'Object.

const Run := preload("res://arcade/run.gd")
const Lots := preload("res://view/biomes/city_lots.gd")
const SnowCourse := preload("res://arcade/bosses/snow_course.gd")
# Les accesseurs et l’identité du parcours coop sont exclus de la sauvegarde solo.
# Lire "objects" ou "period" n'est pas nécessaire pour figer l'état de la route.
const SKIPPED := [
	"shared_route",
	"dodging", "difficulty_percent", "toll", "period", "boss", "defeated_boss", "michu_lap", "objects",
	"traffic", "boarding_progress", "jump_progress", "jump_scale", "can_spin", "balloon_elapsed",
	"spell_progress", "hypnosis_distance_remaining", "alien_ride",
]


# Le catalogue associe aussi une clé fixe à Michu, dont le tour réel dépend des infractions.
static var _bosses := Run.debug_bosses()


static func encode(run: Run) -> PackedByteArray:
	if run.player_count != 1 or run.scenic or run.finished:
		return PackedByteArray()
	return var_to_bytes(_capture(run))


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
		for key in ["career", "talent_ranks", "_rocket_roll_lap", "_dodge_ready_at", "_dodge_penalty", "_slip_scale"]:
			data[key] = run.get(key)
	# Sans historique des quêtes, le profil fixera les cibles au chargement.
	if not data.has("quests"):
		data.quests = _capture(run.quests)
	if data.get("_traffic") is Dictionary and not data._traffic.has("pattern_queue"):
		data._traffic.pattern_queue = run._traffic.pattern_queue
	if not data.has("_recent_patterns"):
		data._recent_patterns = PackedInt32Array()
	if not data._recent_patterns is PackedInt32Array or data._recent_patterns.size() > Run.RoadPatterns.HISTORY:
		return null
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
	if not _restore(run, data) or not run.quests.valid():
		return null
	for plan in run._traffic.pattern_queue:
		if not plan.get("z") is float or not is_finite(plan.z) or not plan.get("lane") is float \
				or absf(plan.lane) != 1.0 or not plan.get("direction") is int or plan.direction not in [-1, 1]:
			return null
	for axis: Vector3 in [run.spin_axis, run._queued_spin]:
		if axis.abs() not in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			return null
	if not is_finite(run.spin_angle) or not is_finite(run._spin_duration) or not is_finite(run._spin_elapsed) \
			or (run._jump_long and (not is_finite(run._jump_rate) or run._jump_rate <= 0.0)):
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
	if not Run.Talents.valid_ranks(run.talent_ranks) or (not run.career and not run.talent_ranks.is_empty()) \
			or not is_finite(run._dodge_ready_at) or run._dodge_penalty < 0 or run._dodge_penalty > 3 \
			or run._rocket_roll_lap < 0 or not is_finite(run._slip_scale) or run._slip_scale < 0.7 or run._slip_scale > 1.0:
		return null
	if not run._legacy_spells.is_empty():
		if not run.career or run.spell_queue.size() != run.spell_capacity() or run._legacy_spells.size() > 3:
			return null
		for spell in run._legacy_spells:
			if spell not in Run.SPELLS:
				return null
	if run.player_count != 1 or run.player_index != 0 or run.scenic or run.finished or run.lap < 1 or run.biome not in Run.BIOMES \
			or not is_finite(run.road_z) or not is_finite(run.distance) or not is_finite(run.time) \
			or not is_finite(run.speed) or not is_finite(run.lane_x) or not is_finite(run.world_heading) \
			or run.lanes != Run.LANES or run.rear_wheels.size() != 2 or run.spell_queue.size() > run.spell_capacity() \
			or run.phase not in ["starting", "driving", "pulling_in", "boarding", "pulling_out",
				"boss_intro", "boss_dialogue", "boss_outro", "crashing", "stopping"]:
		return null
	if run.phase.begins_with("boss_") and run.boss == null:
		return null
	if run.phase in ["pulling_in", "pulling_out"] and run._service_path.point_count < 2:
		return null
	if not run.active_bonus.is_empty() and not Run.BONUS_METRES.has(run.active_bonus):
		return null
	if run.boss is Run.Surfer:
		if run.boss.pickup_footprints.has(Run.Surfer.BALL):
			# Avant la mise en réserve, cette empreinte déclenchait le renvoi au contact.
			run.boss.pickup_footprints.erase(Run.Surfer.BALL)
			run.boss.instruction = Run.Surfer.INSTRUCTION
			if run.phase == "driving":
				run._prepare_surfer_spells()
		var reserved: Vector2i = run.boss.reserved_aliens
		if reserved.y != 0 or reserved.x < 0 or reserved.x > run.spell_capacity() + (3 if run.career else 0):
			return null
	return run


# Parcourir les champs déclarés du jeu dans les deux sens, y compris les
# compteurs privés et les champs hérités des boss. Aucune clé du fichier
# ne peut désigner elle-même une propriété à écrire ni un script à charger.
static func _fields(source: RefCounted) -> Array[Dictionary]:
	var fields: Array[Dictionary] = []
	for field in source.get_property_list():
		if (field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		if source is Run and field.name in SKIPPED:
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
	if target is Run.BossEncounter:
		_link_boss_items(target)
	return true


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
			if data.get("kind") in [Run.AttackSpell.SAW, Run.AttackSpell.EAGLE]:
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
