extends RefCounted
## Réglages natifs, progression du garage et top 10 local.

const COACHES := ["alpin", "lagon", "ecolier", "nocturne", "imperiale",
	"belvedere", "lilas", "bivouac", "solaire", "mistral", "bloc", "mue",
	"dragon", "licorne", "neon", "dragster", "militaire", "crs", "pompier"]
const STARTER_COACH_COUNT := 4
const TAXI_REWARD_COACH := "imperiale"
const ALIEN_LEGACY_REWARD_COACH := "belvedere"
const ALIEN_REWARD_COACH := "lilas"
const SPIDER_REWARD_COACH := "bivouac"
const DETAILS := ["low", "medium", "high", "extreme"]
const RENDERERS := ["gl_compatibility", "forward_plus"]
const FPS := [30, 60, 90, 120, 240, 0]
const SCALES := [1, 2]
const DEFAULTS := {
	"coach": "alpin", "detail": "medium", "targetFps": 0, "resolutionScale": 1,
	"volume": 60, "sound": true, "boss_music_volume": 100, "effects_volume": 100,
	"reduced_motion": false, "fullscreen": true, "show_fps": false,
}

var values := DEFAULTS.duplicate()
var renderer: String = RENDERERS[0]
var _renderer_path: String
var feedback := ""
var _base_dir: String
var _session_scores := {}
var _coach_progress: Dictionary[String, Dictionary] = {}


func _init(directory: String) -> void:
	_base_dir = ProjectSettings.globalize_path(directory)
	# Godot choisit le moteur avant le chargement de la scène et de cabinet.json.
	var override_path: String = ProjectSettings.get_setting("application/config/project_settings_override")
	_renderer_path = _base_dir.path_join(override_path.get_file())
	var config := ConfigFile.new()
	if FileAccess.file_exists(_renderer_path) and config.load(_renderer_path) == OK:
		var method = config.get_value("rendering", "renderer/rendering_method", "")
		if method in RENDERERS:
			renderer = method
	var stored = _read("cabinet.json")
	if stored is Dictionary:
		for key in DEFAULTS:
			if stored.has(key) and _valid(key, stored[key]):
				values[key] = int(stored[key]) if DEFAULTS[key] is int else stored[key]
	# Le Belvédère atteste d’une victoire contre l’Alien dans une ancienne sauvegarde.
	if is_coach_unlocked(ALIEN_LEGACY_REWARD_COACH) and not is_coach_unlocked(ALIEN_REWARD_COACH):
		unlock_coach(ALIEN_REWARD_COACH)
	if not is_coach_unlocked(values.coach):
		values.coach = DEFAULTS.coach


func set_renderer(method: String) -> bool:
	if method not in RENDERERS:
		return false
	var config := ConfigFile.new()
	config.set_value("rendering", "renderer/rendering_method", method)
	if not _write_text(_renderer_path, config.encode_to_text()):
		return false
	renderer = method
	return true


func set_value(key: String, value: Variant) -> bool:
	if not _valid(key, value) or (key == "coach" and not is_coach_unlocked(value)):
		return false
	values[key] = value
	# Un autre exemplaire du jeu peut avoir modifié une autre préférence.
	var latest = _read("cabinet.json")
	var saved: Dictionary = latest if latest is Dictionary else values.duplicate()
	saved[key] = value
	return _write("cabinet.json", saved)


func is_coach_unlocked(id: String) -> bool:
	var index := COACHES.find(id)
	if index < 0:
		return false
	return index < STARTER_COACH_COUNT or _coach_progress.has(id) or not _progress_for_coach(id).is_empty()


func unlock_coach(id: String) -> bool:
	if COACHES.find(id) < STARTER_COACH_COUNT:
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
	var progress: Dictionary = _coach_progress.get(id, {})
	if not progress.is_empty() and not progress.saved:
		return progress
	var stored = _read(_coach_unlock_file(id))
	if stored is Dictionary and stored.get("coach") == id:
		var pending = stored.get("reveal_pending")
		progress = {"reveal_pending": pending is bool and pending, "saved": true}
		_coach_progress[id] = progress
	return progress


func _save_coach_progress(id: String, progress: Dictionary) -> void:
	progress.saved = _write(_coach_unlock_file(id), {"coach": id, "reveal_pending": progress.reveal_pending})


static func _coach_unlock_file(id: String) -> String:
	return "unlock-coach-%s.json" % id


static func _whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floorf(value) == value)


static func _valid(key: String, value: Variant) -> bool:
	match key:
		"coach": return value in COACHES
		"detail": return value in DETAILS
		"targetFps": return _whole(value) and int(value) in FPS
		"resolutionScale": return _whole(value) and int(value) in SCALES
		"volume": return _whole(value) and value >= 1 and value <= 100
		"boss_music_volume", "effects_volume": return _whole(value) and value >= 0 and value <= 100
		"sound", "reduced_motion", "fullscreen", "show_fps": return value is bool
	return false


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


func add_score(text: String, score: int, distance: float) -> bool:
	var name := initials(text)
	if not _valid_initials(name):
		feedback = "Entre trois lettres de A à Z."
		return false
	if score < 0 or not is_finite(distance) or distance < 0:
		feedback = "Ce résultat est invalide."
		return false
	var id := "score-%d-%s.json" % [int(Time.get_unix_time_from_system() * 1e6), _unique_suffix()]
	var row := {"name": name, "score": score, "distance": floori(distance)}
	var saved := _write(id, row)
	if not saved:
		_session_scores[id] = row
	var sorted := _all_scores()
	for i in range(10, sorted.size()):
		var old_id: String = sorted[i].id
		_session_scores.erase(old_id)
		if saved and FileAccess.file_exists(_base_dir.path_join(old_id)):
			DirAccess.remove_absolute(_base_dir.path_join(old_id))
	feedback = "Score enregistré." if saved else "Score conservé pour cette session. Le stockage local est indisponible."
	return true


func top_scores() -> Array:
	return _all_scores().slice(0, 10)


func _all_scores() -> Array:
	var rows := _session_scores.duplicate()
	var dir := DirAccess.open(_base_dir)
	if dir:
		for filename in dir.get_files():
			if not filename.begins_with("score-") or not filename.ends_with(".json"):
				continue
			var row = _read(filename)
			if row is Dictionary and row.get("name") is String and _valid_initials(row.name) \
					and _whole(row.get("score")) and row.score >= 0 \
					and _whole(row.get("distance")) and row.distance >= 0:
				rows[filename] = row
	var sorted: Array = []
	for id in rows:
		var row: Dictionary = rows[id].duplicate()
		row.id = id
		sorted.append(row)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary):
		if a.score != b.score:
			return a.score > b.score
		if a.distance != b.distance:
			return a.distance > b.distance
		return a.id < b.id
	)
	return sorted


func _read(filename: String) -> Variant:
	var path := _base_dir.path_join(filename)
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return null
	var json := JSON.new()
	return json.data if json.parse(file.get_as_text()) == OK else null


static func _unique_suffix() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()


func _write(filename: String, contents: Dictionary) -> bool:
	return _write_text(_base_dir.path_join(filename), JSON.stringify(contents))


func _write_text(path: String, contents: String) -> bool:
	var temp_path := path + "." + _unique_suffix() + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(contents)
	file.close()
	if written and DirAccess.rename_absolute(temp_path, path) == OK:
		return true
	DirAccess.remove_absolute(temp_path)
	return false
