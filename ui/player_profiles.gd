extends RefCounted
## Les chemins dépendent uniquement de l’emplacement. Le nom reste une donnée d’affichage.

const Store := preload("res://ui/cabinet_store.gd")
const COUNT := 3
const MAX_NAME := 16
const AVATAR_COUNT := 12
const FILENAME := "player.json"

var feedback := ""
var _root: String


func _init(storage_dir: String) -> void:
	_root = storage_dir


func directory(slot: int) -> String:
	if slot < 0 or slot >= COUNT:
		return ""
	# Les sauvegardes antérieures restent à leur place, sans copie ni déplacement.
	return _root if slot == 0 else _root.path_join("profile-%d" % (slot + 1))


static func _valid_name(player_name: String) -> bool:
	return not player_name.is_empty() and player_name.length() <= MAX_NAME \
		and player_name == player_name.strip_edges() and player_name == player_name.strip_escapes()


func get_profile(slot: int) -> Dictionary:
	var folder := directory(slot)
	if folder.is_empty():
		return {"invalid": true}
	var path := folder.path_join(FILENAME)
	if not FileAccess.file_exists(path):
		return {}
	var data = Store.read_json(path)
	if data is Dictionary and data.get("name") is String and _valid_name(data.name):
		var avatar = data.get("avatar")
		if (avatar is int or avatar is float) and avatar >= 0 and avatar < AVATAR_COUNT and int(avatar) == avatar:
			return {"name": data.name, "avatar": int(avatar)}
	# Une fiche illisible ne doit jamais pouvoir être remplacée par une nouvelle.
	return {"invalid": true}


func create(slot: int, player_name: String, avatar: int) -> bool:
	if not get_profile(slot).is_empty():
		feedback = "Cet emplacement n’est pas disponible."
		return false
	return _save_identity(slot, player_name, avatar)


func update(slot: int, player_name: String, avatar: int) -> bool:
	if not get_profile(slot).has("name"):
		feedback = "Ce profil n’est pas disponible."
		return false
	return _save_identity(slot, player_name, avatar)


func _save_identity(slot: int, player_name: String, avatar: int) -> bool:
	feedback = ""
	player_name = player_name.strip_edges()
	if not _valid_name(player_name):
		feedback = "Choisis un nom de 1 à %d caractères." % MAX_NAME
		return false
	if avatar < 0 or avatar >= AVATAR_COUNT:
		feedback = "Choisis un avatar."
		return false
	var folder := ProjectSettings.globalize_path(directory(slot))
	if DirAccess.make_dir_recursive_absolute(folder) != OK \
			or not Store.write_json(folder.path_join(FILENAME), {"name": player_name, "avatar": avatar}):
		feedback = "Impossible d’enregistrer le profil sur cet appareil."
		return false
	return true


func open_store(slot: int) -> Store:
	if not get_profile(slot).has("name"):
		return null
	return Store.new(directory(slot), _root)


func local_scores(active: Store, metric: String, legacy: bool, resumed := false) -> Array:
	# Consulter uniquement les résultats, sans charger ni modifier les autres carrières.
	var rows := []
	for slot in COUNT:
		rows.append_array(active.top_scores(metric, legacy, directory(slot), resumed))
	Store.sort_scores(rows, metric)
	return rows


func has_legacy_progress() -> bool:
	if not get_profile(0).is_empty():
		return false
	var dir := DirAccess.open(_root)
	if not dir:
		return false
	for file in dir.get_files():
		if file.match("run-*.bs4") or file.match("unlock-coach-*.json") \
				or file.match("score-*.json") or file == "world-player.json":
			return true
	# Un simple réglage de la machine ne constitue pas une ancienne partie.
	var data = Store.read_json(_root.path_join("cabinet.json"))
	if data is Dictionary:
		if data.get("coach") is String and data.coach != Store.DEFAULTS.coach:
			return true
		for key in ["completed_quests", "talent_points", "talent_ranks", "unlocked_powers", "share_scores"]:
			if data.get(key):
				return true
	return false
