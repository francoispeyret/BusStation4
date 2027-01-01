extends RefCounted
## Réglages natifs, progression du garage et records locaux.

const Career := preload("res://arcade/career.gd")
const PowerUnlocks := preload("res://arcade/power_unlocks.gd")
const Talents := preload("res://arcade/talents.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const COACHES := ["alpin", "lagon", "ecolier", "nocturne", "imperiale",
	"belvedere", "lilas", "bivouac", "solaire", "mistral", "bloc", "mue",
	"dragon", "licorne", "neon", "dragster", "militaire", "crs", "pompier"]
const STARTER_COACH_COUNT := 4
# Indices de peinture, de roues et d’autocollants, sans charger la flotte 3D.
const STYLE_COUNTS := Vector3i(30, 10, 10)
const TAXI_REWARD_COACH := "imperiale"
const ALIEN_LEGACY_REWARD_COACH := "belvedere"
const ALIEN_REWARD_COACH := "lilas"
const SPIDER_REWARD_COACH := "bivouac"
const DETAILS := ["low", "medium", "high", "extreme"]
const FPS := [30, 60, 90, 120, 240, 0]
const SCALES := [0.5, 0.6, 0.75, 0.85, 1.0, 2.0]
const MSAA_AUTO := -1
const MSAA := [MSAA_AUTO, 0, 2, 4, 8]
const METRICS := ["score", "distance", "difficulty", "speedrun"]
const LOCAL_LIMIT := 10
const DEFAULTS := {
	"coach": "alpin", "detail": "medium", "targetFps": 0, "resolutionScale": 1.0, "msaa": MSAA_AUTO,
	"volume": 60, "sound": true, "boss_music_volume": 100, "effects_volume": 100,
	"reduced_motion": false, "fullscreen": true, "show_fps": false, "share_scores": true,
	"keyboard": {}, "guidance": false, "talent_points": 0, "talent_ranks": {},
}
const PLAYER_KEYS := ["coach", "guidance", "share_scores", "talent_points", "talent_ranks"]

static var _version_pattern := RegEx.create_from_string("^[0-9]+[.][0-9]+[.][0-9]+([-+][a-zA-Z0-9.+-]+)?$")

var values := DEFAULTS.duplicate()
var coach_styles: Dictionary[String, Vector3i] = {}
var completed_quests := {}
var seen_giants := PackedStringArray()
var quest_bests: Dictionary[String, int] = {}
var unlocked_powers: Array[String] = []
var _powers_unsaved := false
var feedback := ""
var _base_dir: String
var _player_path: String
var _settings_path: String
var _session_scores := {false: {}, true: {}}
var _coach_progress: Dictionary[String, Dictionary] = {}
var _legacy_capacity := false


func _init(directory: String, settings_directory := "") -> void:
	# Avant la sélection, seul le dossier des réglages est renseigné.
	if not directory.is_empty():
		_base_dir = ProjectSettings.globalize_path(directory)
		_player_path = _base_dir.path_join("cabinet.json")
	# Le premier profil conserve le fichier historique, commun aux réglages de la machine.
	_settings_path = _player_path
	if not settings_directory.is_empty():
		_settings_path = ProjectSettings.globalize_path(settings_directory).path_join("cabinet.json")
	var player = read_json(_player_path)
	var settings = player if _settings_path == _player_path else read_json(_settings_path)
	# L’ancien clavier de J1 proposait deux réglages distincts pour Z et W.
	var keyboard = settings.get("keyboard") if settings is Dictionary else null
	if keyboard is Dictionary and keyboard.has("speed_up:1"):
		if not keyboard.has("speed_up:0") or Keyboard.code(Keyboard.defaults("speed_up")[0]) == KEY_W:
			keyboard["speed_up:0"] = keyboard["speed_up:1"]
		keyboard.erase("speed_up:1")
	if keyboard is Dictionary and not keyboard.is_empty():
		Keyboard.migrate_direct_keys(keyboard)
	for key in DEFAULTS:
		var stored = player if key in PLAYER_KEYS else settings
		if stored is Dictionary and stored.has(key) and _valid(key, stored[key]):
			values[key] = int(stored[key]) if DEFAULTS[key] is int else stored[key]
	if _base_dir.is_empty():
		values.share_scores = false
		return
	if player is Dictionary:
		_read_career(player)
	# Le Belvédère atteste d’une victoire contre l’Alien dans une ancienne sauvegarde.
	if is_coach_unlocked(ALIEN_LEGACY_REWARD_COACH) and not is_coach_unlocked(ALIEN_REWARD_COACH):
		unlock_coach(ALIEN_REWARD_COACH)
	if not is_coach_unlocked(values.coach):
		values.coach = DEFAULTS.coach
	# Les quêtes et les bus des anciens profils attestent de victoires
	# individuelles, jamais des huit victoires dans une même course.
	var previous := PowerUnlocks.new()
	for id: String in Career.BOSSES:
		if completed_quests.has("boss_" + id):
			previous.defeat(id)
	if is_coach_unlocked(TAXI_REWARD_COACH):
		previous.defeat("nyc_taxi")
	if is_coach_unlocked(ALIEN_REWARD_COACH):
		previous.defeat("alien")
	_merge_powers(previous.earned())
	if player is Dictionary:
		_merge_powers(player.get("unlocked_powers"))
		_read_coach_styles(player)


static func _valid_style(value: Variant) -> bool:
	if not value is Array or value.size() != 3:
		return false
	for i in 3:
		if not _whole(value[i]) or value[i] < 0 or value[i] >= STYLE_COUNTS[i]:
			return false
	return true


func _read_coach_styles(profile: Dictionary) -> void:
	var styles = profile.get("coach_styles")
	if not styles is Dictionary:
		styles = {}
	# Les premiers hangars ne proposaient que L’Alpin.
	if not styles.has("alpin") and profile.has("alpin_style"):
		styles.alpin = profile.alpin_style
	for id: String in COACHES:
		var raw = styles.get(id)
		if _valid_style(raw):
			var style := Vector3i(int(raw[0]), int(raw[1]), int(raw[2]))
			if style != Vector3i.ZERO:
				coach_styles[id] = style


func set_coach_style(id: String, style: Vector3i) -> bool:
	var raw := [style.x, style.y, style.z]
	# Le profil peut préparer une livrée avant de gagner la clé. Cette écriture
	# ne touche ni au bus sélectionné, ni aux fichiers de déblocage.
	if _base_dir.is_empty() or id not in COACHES or not _valid_style(raw):
		return false
	if style == Vector3i.ZERO:
		coach_styles.erase(id)
	else:
		coach_styles[id] = style
	# Ne remplacer que la livrée modifiée, y compris si une autre session a écrit entre-temps.
	var profile = _editable_cabinet(_player_path)
	if profile == null:
		return false
	if not profile.get("coach_styles") is Dictionary:
		profile.coach_styles = {}
	if id == "alpin":
		profile.erase("alpin_style")
	if style == Vector3i.ZERO:
		profile.coach_styles.erase(id)
	else:
		profile.coach_styles[id] = raw
	return write_json(_player_path, profile)


func _merge_powers(kinds: Variant) -> void:
	if kinds is Array:
		for kind in kinds:
			if PowerUnlocks.known(kind) and kind not in unlocked_powers:
				unlocked_powers.append(kind)


func unlock_powers(kinds: Array[String]) -> bool:
	if _base_dir.is_empty() or not PowerUnlocks.valid_list(kinds):
		return false
	if not _powers_unsaved and kinds.all(unlocked_powers.has):
		return true
	var profile = _editable_cabinet(_player_path)
	_merge_powers(kinds)
	_powers_unsaved = true
	if profile == null:
		return false
	_merge_powers(profile.get("unlocked_powers"))
	profile.unlocked_powers = unlocked_powers
	_powers_unsaved = not write_json(_player_path, profile)
	return not _powers_unsaved


func _path_for(key: String) -> String:
	return _player_path if key in PLAYER_KEYS else _settings_path


func set_value(key: String, value: Variant) -> bool:
	var path := _path_for(key)
	if path.is_empty():
		return false
	if not _valid(key, value) or (key == "coach" and not is_coach_unlocked(value)):
		return false
	values[key] = value
	var saved = _editable_cabinet(path)
	if saved == null:
		return false
	saved[key] = value
	return write_json(path, saved)


func _editable_cabinet(path: String) -> Variant:
	# Un autre exemplaire du jeu peut avoir modifié une autre préférence.
	var latest = read_json(path)
	if latest is Dictionary:
		return latest
	# Conserver le réglage en session sans écraser une carrière devenue illisible.
	if FileAccess.file_exists(path):
		return null
	var saved := {}
	for key in values:
		# Seul un choix explicite de partage fait partie de la fiche du joueur.
		if _path_for(key) == path and key != "share_scores":
			saved[key] = values[key]
	if path == _player_path and not completed_quests.is_empty():
		saved.completed_quests = completed_quests.duplicate()
	return saved


func _read_career(profile: Dictionary) -> void:
	completed_quests = {}
	var quests = profile.get("completed_quests")
	if quests is Dictionary:
		for id in quests:
			if id is String and quests[id] is bool and quests[id] and Career.valid_id(id):
				completed_quests[id] = true
	_merge_quest_bests(profile.get("quest_bests"))
	_merge_giants(profile.get("seen_giants"))
	var balance = profile.get("talent_points")
	values.talent_points = int(balance) if _valid("talent_points", balance) else 0
	# JSON relit aussi les entiers comme des flottants. Isoler les entrées invalides.
	_legacy_capacity = false
	var ranks := {}
	var raw = profile.get("talent_ranks")
	if raw is Dictionary:
		for id in Talents.LIMITS:
			var rank = raw.get(id)
			if not _whole(rank):
				continue
			# L’ancien troisième rang de capacité reste au maximum, sans toucher au solde.
			if id == "capacity" and rank == 3:
				_legacy_capacity = true
				rank = Talents.LIMITS.capacity
			if rank >= 0 and rank <= Talents.LIMITS[id]:
				ranks[id] = int(rank)
	values.talent_ranks = ranks
	# Rattraper les objectifs autrefois sans récompense, sans recréditer les rangs achetés.
	var earned := mini(completed_quests.size(), Career.max_points())
	values.talent_points = maxi(values.talent_points, earned - _spent_points())


func _spent_points() -> int:
	return Talents.spent(values.talent_ranks) + int(_legacy_capacity)


func _merge_quest_bests(records: Variant) -> bool:
	var improved := false
	if records is Dictionary:
		for family in Career.TARGETS:
			var value = records.get(family)
			if _whole(value) and value > quest_bests.get(family, 0) and value <= 9007199254740991:
				quest_bests[family] = int(value)
				improved = true
	return improved


func _merge_giants(ids: Variant) -> void:
	if ids is Array:
		for id in ids:
			if id is String and id not in seen_giants and not Career.Giants.find(id).is_empty():
				seen_giants.append(id)


func save_progress(quests: Career) -> bool:
	var profile = _editable_cabinet(_player_path)
	if profile == null:
		return false
	_merge_giants(profile.get("seen_giants"))
	_merge_quest_bests(profile.get("quest_bests"))
	quests.merge_progress(seen_giants, quest_bests)
	profile.seen_giants = Array(quests.seen_giants)
	var records := quest_bests.duplicate()
	for family in Career.CUMULATIVE:
		records[family] = quests.counts[family]
	profile.quest_bests = records
	if not write_json(_player_path, profile):
		return false
	seen_giants = quests.seen_giants.duplicate()
	quest_bests = records
	return true


# Records du profil, sans effet sur la validation des paliers.
func record_quest_bests(counts: Dictionary) -> void:
	if _base_dir.is_empty() or not _merge_quest_bests(counts):
		return
	var profile = _editable_cabinet(_player_path)
	if profile != null:
		_merge_quest_bests(profile.get("quest_bests"))
		profile.quest_bests = quest_bests
		write_json(_player_path, profile)


func complete_quest(id: String) -> int:
	if _base_dir.is_empty() or not Career.valid_id(id):
		return Career.Award.FAILED
	# Une autre session peut avoir validé cet objectif ou dépensé des points.
	var profile = _editable_cabinet(_player_path)
	if profile == null:
		return Career.Award.FAILED
	_read_career(profile)
	if completed_quests.has(id):
		return Career.Award.DUPLICATE
	# Dépenser ou rembourser un rang ne débloque pas de récompense supplémentaire.
	var point: bool = values.talent_points + _spent_points() < Career.max_points()
	if not profile.get("completed_quests") is Dictionary:
		profile.completed_quests = {}
	profile.completed_quests[id] = true
	profile.talent_points = values.talent_points + int(point)
	# Le point et la validation deviennent effectifs ensemble, après le renommage.
	if not write_json(_player_path, profile):
		return Career.Award.FAILED
	_read_career(profile)
	return Career.Award.POINT if point else Career.Award.BONUS


func buy_talent(id: String) -> bool:
	if not Talents.LIMITS.has(id):
		return false
	# Relire le solde pour ne pas dépenser deux fois les points d’une session précédente.
	var profile = read_json(_player_path)
	if not profile is Dictionary:
		return false
	_read_career(profile)
	var rank: int = values.talent_ranks.get(id, 0)
	var price := Talents.cost(id)
	if values.talent_points < price or rank >= Talents.LIMITS[id]:
		return false
	# Le nouveau rang et le débit sont validés par un seul renommage atomique.
	profile.talent_points = values.talent_points - price
	# Conserver la trace d’un ancien troisième rang payé jusqu’au remboursement.
	if not profile.get("talent_ranks") is Dictionary:
		profile.talent_ranks = {}
	profile.talent_ranks[id] = rank + 1
	if not write_json(_player_path, profile):
		return false
	_read_career(profile)
	return true


func talent_refund() -> int:
	var paid := _spent_points()
	return mini(paid, maxi(0, Career.max_points() - values.talent_points))


func reset_talents() -> bool:
	var profile = read_json(_player_path)
	if not profile is Dictionary:
		return false
	var ranks: Dictionary = values.talent_ranks
	var refund := talent_refund()
	_read_career(profile)
	# Ne pas annuler un nouvel achat d’une autre session sans confirmation.
	if refund == 0 or refund != talent_refund() or ranks != values.talent_ranks:
		return false
	profile.talent_points = values.talent_points + refund
	profile.talent_ranks = {}
	if not write_json(_player_path, profile):
		return false
	_read_career(profile)
	return true


func is_coach_unlocked(id: String) -> bool:
	var index := COACHES.find(id)
	if index < 0:
		return false
	return index < STARTER_COACH_COUNT or _coach_progress.has(id) or not _progress_for_coach(id).is_empty()


func unlock_coach(id: String) -> bool:
	if _base_dir.is_empty() or COACHES.find(id) < STARTER_COACH_COUNT:
		return false
	var progress := _progress_for_coach(id)
	var newly_unlocked := progress.is_empty()
	if newly_unlocked:
		progress = {"reveal_pending": true, "saved": false}
		_coach_progress[id] = progress
	if not progress.saved:
		_save_coach_progress(id, progress)
	return newly_unlocked


func is_coach_reveal_pending(id: String) -> bool:
	return COACHES.find(id) >= STARTER_COACH_COUNT and _progress_for_coach(id).get("reveal_pending", false)


func acknowledge_coach_reveal(id: String) -> void:
	if COACHES.find(id) < STARTER_COACH_COUNT:
		return
	var progress := _progress_for_coach(id)
	if progress.is_empty() or (not progress.reveal_pending and progress.saved):
		return
	progress.reveal_pending = false
	_save_coach_progress(id, progress)


func _progress_for_coach(id: String) -> Dictionary:
	if _base_dir.is_empty():
		return {}
	var progress: Dictionary = _coach_progress.get(id, {})
	if not progress.is_empty() and not progress.saved:
		return progress
	var stored = read_json(_base_dir.path_join(_coach_unlock_file(id)))
	if stored is Dictionary and stored.get("coach") == id:
		var pending = stored.get("reveal_pending")
		progress = {"reveal_pending": pending is bool and pending, "saved": true}
		_coach_progress[id] = progress
	return progress


func _save_coach_progress(id: String, progress: Dictionary) -> void:
	progress.saved = write_json(_base_dir.path_join(_coach_unlock_file(id)),
		{"coach": id, "reveal_pending": progress.reveal_pending})


static func _coach_unlock_file(id: String) -> String:
	return "unlock-coach-%s.json" % id


static func _whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floorf(value) == value)


static func _valid(key: String, value: Variant) -> bool:
	match key:
		"keyboard": return value is Dictionary and Keyboard.valid(value)
		"coach": return value in COACHES
		"detail": return value in DETAILS
		"targetFps": return _whole(value) and int(value) in FPS
		"resolutionScale": return (value is int or value is float) and float(value) in SCALES
		"talent_points": return _whole(value) and int(value) >= 0
		"msaa": return _whole(value) and int(value) in MSAA
		"volume": return _whole(value) and value >= 1 and value <= 100
		"boss_music_volume", "effects_volume": return _whole(value) and value >= 0 and value <= 100
		"sound", "reduced_motion", "fullscreen", "show_fps", "share_scores", "guidance": return value is bool
	return false


func world_player_id() -> String:
	if _base_dir.is_empty():
		return ""
	# Ne créer le fichier qu’au premier départ partagé. Une panne de stockage
	# ne doit pas créer un nouveau pilote à chaque course.
	var path := _base_dir.path_join("world-player.json")
	if FileAccess.file_exists(path):
		var data = read_json(path)
		if data is Dictionary and data.get("player") is String:
			var player: String = data.player
			if player.length() == 64 and player.is_valid_hex_number(false):
				return player.to_lower()
		return ""
	var player := Crypto.new().generate_random_bytes(32).hex_encode()
	return player if player.length() == 64 and write_json(path, {"player": player}) else ""


static func initials(text: String) -> String:
	var normalized := text.to_upper().strip_edges()
	# Lettres usuelles d'un clavier français. Le classement historique utilise A–Z.
	for group in ["AÀÂÄÁÃÅ", "CÇ", "EÈÉÊË", "IÎÏÍÌ", "NÑ", "OÔÖÓÒÕ", "UÙÛÜÚ", "YŸÝ"]:
		for i in range(1, group.length()):
			normalized = normalized.replace(group[i], group[0])
	return normalized


static func _valid_initials(text: String) -> bool:
	if text.length() != 3:
		return false
	for i in 3:
		var code := text.unicode_at(i)
		if code < 65 or code > 90:
			return false
	return true


static func game_version() -> String:
	return ProjectSettings.get_setting("application/config/version")


static func valid_version(version: Variant) -> bool:
	return version is String and version.length() <= 64 and _version_pattern.search(version) != null


func add_score(text: String, score: int, distance: float, difficulty := 0, speedrun_ms := 0,
		coach := "", resumed := false) -> bool:
	if _base_dir.is_empty():
		return false
	var name := initials(text)
	if not _valid_initials(name):
		feedback = "Entre trois lettres de A à Z."
		return false
	if score < 0 or not is_finite(distance) or distance < 0 or difficulty < 0 or speedrun_ms < 0:
		feedback = "Ce résultat est invalide."
		return false
	var id := "score-%d-%s.json" % [int(Time.get_unix_time_from_system() * 1e6), _unique_suffix()]
	var row := {"name": name, "score": score, "distance": floori(distance), "version": game_version(), "resumed": resumed}
	if coach in COACHES:
		row.coach = coach
	if difficulty > 0:
		row.difficulty = difficulty
	if speedrun_ms > 0:
		row.speedrun = speedrun_ms
	var saved := write_json(_base_dir.path_join(id), row)
	if not saved:
		_session_scores[resumed][id] = row
	# Conserver l’union des quatre tops de cette version et catégorie. Un score provisoire
	# ne doit jamais évincer un résultat qui sera encore là au redémarrage.
	var rows: Dictionary = _read_scores(_base_dir, false, resumed) if saved else _session_scores[resumed]
	if rows.size() > LOCAL_LIMIT:
		var keep := {}
		for metric in METRICS:
			for record in _best(rows, metric):
				keep[record.id] = true
		for old_id in rows.keys():
			if keep.has(old_id):
				continue
			if saved:
				DirAccess.remove_absolute(_base_dir.path_join(old_id))
			else:
				rows.erase(old_id)
	feedback = "Score enregistré." if saved else "Score conservé pour cette session. Le stockage local est indisponible."
	return true


func top_scores(metric := "score", legacy := false, directory := "", resumed := false) -> Array:
	var folder := _base_dir if directory.is_empty() else ProjectSettings.globalize_path(directory)
	if folder.is_empty() or metric not in METRICS:
		return []
	var rows := _read_scores(folder, legacy, resumed)
	if folder == _base_dir:
		rows.merge(_session_scores[resumed])
	var best := _best(rows, metric)
	for i in best.size():
		best[i].personal_best = folder == _base_dir and i == 0
	return best


static func _read_scores(folder: String, legacy: bool, resumed: bool) -> Dictionary:
	var rows := {}
	var dir := DirAccess.open(folder)
	if not dir:
		return rows
	for filename in dir.get_files():
		if not filename.match("score-*.json"):
			continue
		var row = read_json(folder.path_join(filename))
		if row is Dictionary and row.get("name") is String and _valid_initials(row.name) \
				and _whole(row.get("score")) and row.score >= 0 \
				and _whole(row.get("distance")) and row.distance >= 0 \
				and row.get("resumed", false) is bool and row.get("resumed", false) == resumed \
				and (not row.has("version") or valid_version(row.version)) \
				and (legacy or row.get("version") == game_version()):
			rows[filename] = row
	return rows


static func _best(rows: Dictionary, metric: String) -> Array:
	var sorted := []
	for id in rows:
		var row: Dictionary = rows[id].duplicate()
		if metric in ["difficulty", "speedrun"] and (not _whole(row.get(metric)) or row[metric] <= 0):
			continue
		row.id = id
		sorted.append(row)
	sort_scores(sorted, metric)
	return sorted.slice(0, LOCAL_LIMIT)


static func sort_scores(rows: Array, metric: String) -> void:
	rows.sort_custom(func(a: Dictionary, b: Dictionary):
		if a[metric] != b[metric]:
			return a[metric] < b[metric] if metric == "speedrun" else a[metric] > b[metric]
		if metric == "score" and a.distance != b.distance:
			return a.distance > b.distance
		return a.id < b.id
	)


static func read_json(path: String) -> Variant:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return null
	var json := JSON.new()
	return json.data if json.parse(file.get_as_text()) == OK else null


static func _unique_suffix() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()


static func write_json(path: String, contents: Dictionary) -> bool:
	var temp_path := path + "." + _unique_suffix() + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(JSON.stringify(contents))
	file.flush()
	written = written and file.get_error() == OK
	file.close()
	if written and DirAccess.rename_absolute(temp_path, path) == OK:
		return true
	DirAccess.remove_absolute(temp_path)
	return false
