extends RefCounted
## Relie la course au profil local. Seul le contrôleur solo appelle advance.

const Run := preload("res://arcade/run.gd")
const Career := preload("res://arcade/career.gd")
const Options := preload("res://ui/cabinet_options.gd")
const Card := preload("res://ui/career_card.gd")
const Notice := preload("res://ui/quest_notice.gd")
const GIANTS_OBJECTIVE := "Voir tous les géants"
const TITLES := {"tickets": "Tickets ramassés", "passengers": "Passagers embarqués", "score": "Meilleur score",
	"collisions": "Collisions en une course", "speeding": "Excès de vitesse cumulés",
	"vehicles": "Véhicules percutés en une course", "jump": "Longueur d’un saut",
	"airstyle": "Pouvoirs AIRSTYLE", "epic": "Épiques AIRSTYLE", "distance": "Distance en une course",
	"figures": "Figures en un même vol", "all_rare": "Tous les pouvoirs rares", "all_epic": "Tous les pouvoirs épiques"}
const SUFFIXES := {"tickets": " tickets ramassés", "passengers": " passagers embarqués", "score": " points",
	"collisions": " collisions en une course", "speeding": " excès de vitesse",
	"vehicles": " véhicules percutés en une course", "jump": " m en un saut",
	"airstyle": " pouvoirs AIRSTYLE", "epic": " pouvoirs épiques AIRSTYLE", "figures": " figures en un même vol"}

var card := Card.new()
var notice := Notice.new()
var _profile: Options
var _bosses := {}
var _settled := 0
var _retry_in := 0.0


func setup(profile: Options, menu: Control, hud: Control) -> void:
	_profile = profile
	menu.add_child(card)
	hud.add_child(notice)
	_bosses = boss_catalogue()


static func format_stat(number: int) -> String:
	var digits := str(number)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, " ")
	return digits


static func km(metres: int) -> String:
	if metres % 1000 == 0:
		return "%d km" % floori(metres / 1000.0)
	# Ne jamais afficher un palier avant son franchissement.
	return ("%.1f km" % (floori(metres / 100.0) / 10.0)).replace(".", ",")


static func boss_catalogue() -> Dictionary:
	var bosses := {}
	for lap: int in Run.BOSS_SCHEDULE:
		var boss: Run.BossEncounter = Run.BOSS_SCHEDULE[lap].new()
		bosses["boss_" + boss.id] = [boss.title, "Tour %d" % lap]
	return bosses


func reset(quests: Career = null) -> void:
	if quests != null:
		_profile.load_progress(quests)
		_check_collections(quests)
	_settled = 0
	_retry_in = 0.0
	notice.clear_all()
	card.hide()


func advance(run: Run, delta: float, bottom: float) -> void:
	if _settled != run.quests.reached.size() or _profile.progress_changed(run.quests):
		_retry_in -= delta
		if _retry_in <= 0.0:
			_credit(run.quests)
	if run.phase == "boss_dialogue":
		notice.hide()
	else:
		notice.advance(delta, _profile.reduced_motion, bottom)


func _check_collections(quests: Career) -> void:
	for id in _pending_collections():
		quests.reach(id)


func credit_coop_collections() -> void:
	# La coop débloque des pouvoirs sans remplir le carnet de course solo.
	for id in _pending_collections():
		_profile.complete_quest(id)


func _pending_collections() -> Array[String]:
	var pending: Array[String] = []
	var collections := _profile.power_collections()
	var completed := _profile.completed_quests
	for id in collections:
		if collections[id].x == collections[id].y and not completed.has(id):
			pending.append(id)
	return pending


func _credit(quests: Career) -> void:
	_check_collections(quests)
	if _profile.progress_changed(quests) and not _profile.save_progress(quests):
		_retry_in = 3.0
	for id in quests.reached:
		if quests.reached[id] not in [Career.Award.PENDING, Career.Award.FAILED]:
			continue
		var award := _profile.complete_quest(id)
		quests.reached[id] = award
		if award == Career.Award.FAILED:
			_retry_in = 3.0
			return
		if id != "giant" and award in [Career.Award.POINT, Career.Award.BONUS]:
			notice.push(_title(id), award == Career.Award.POINT)
	_settled = quests.reached.size()


func _title(id: String) -> String:
	if id == "giant":
		return "Un arrêt de géant"
	if id == "all_giants":
		return "Tous les géants vus"
	if id == "passengers_1":
		return "Premier passager embarqué"
	if id == "epic_1":
		return "Premier ULTRA en AIRSTYLE"
	if id in Career.COLLECTIONS:
		return TITLES[id]
	if id.begins_with("distance_"):
		return km(id.get_slice("_", 1).to_int()) + " parcourus"
	if _bosses.has(id):
		return _bosses[id][0]
	return format_stat(id.get_slice("_", 1).to_int()) + SUFFIXES[id.get_slice("_", 0)]


func _earned(quests: Career, id: String) -> bool:
	return quests.reached.get(id) in [Career.Award.POINT, Career.Award.BONUS]


func _objectives(run: Run, completed: Dictionary) -> Array:
	var rows := []
	for family in Career.TARGETS:
		var mark := Career.next_target(family, completed)
		if mark == 0:
			if _earned(run.quests, Career.key(family, Career.TARGETS[family].back())):
				rows.append([family, TITLES[family], "Série complète", -1.0, true])
			continue
		var count := mini(run.quests.counts[family], mark)
		var detail := "%s / %s" % [format_stat(count), format_stat(mark)]
		if family == "distance":
			detail = "%s / %s" % [km(count), km(mark)]
		elif family == "jump":
			detail += " m"
		rows.append([family, TITLES[family], detail, float(count) / mark, false])
	if not completed.has("giant") or _earned(run.quests, "giant"):
		var done := completed.has("giant")
		rows.append(["giant", "S’arrêter devant un géant", "Arrêt validé" if done else "1 seconde à 0 km/h", -1.0, done])
	# Une collection validée avant l’ajout de nouveaux géants reste acquise.
	if not completed.has("all_giants") or _earned(run.quests, "all_giants"):
		var seen := run.quests.seen_giants.size()
		var total := Career.Giants.ALL.size()
		if completed.has("all_giants") and seen < total:
			rows.append(["giant", GIANTS_OBJECTIVE, "Objectif validé", -1.0, true])
		else:
			rows.append(["giant", GIANTS_OBJECTIVE, "%d / %d" % [seen, total], float(seen) / total, seen == total])
	# La pause présente la prochaine collection. Le Garage montre les deux.
	var collections := _profile.power_collections()
	for id in collections:
		if not completed.has(id):
			var progress: Vector2i = collections[id]
			rows.append(["epic", TITLES[id], "%d / %d" % [progress.x, progress.y], float(progress.x) / progress.y, false])
			break
	var candidates := _bosses.keys()
	if run.boss != null:
		candidates.push_front("boss_" + run.boss.id)
	for id in candidates:
		if _bosses.has(id) and not completed.has(id):
			rows.append(["boss", _title(id), "Première victoire · " + _bosses[id][1], -1.0, false])
			break
	return rows


func _summary(quests: Career, completed: Dictionary) -> Array:
	var rows := []
	# Garder une ligne par série pour laisser de la place aux victoires et au géant.
	for family in Career.TARGETS:
		var earned: Array[String] = []
		for mark in Career.TARGETS[family]:
			var id := Career.key(family, mark)
			if _earned(quests, id):
				earned.append(id)
		if earned.is_empty():
			continue
		var following := Career.next_target(family, completed)
		var detail := "Série complète"
		if following > 0:
			detail = ("Prochain à " if earned.size() > 1 else "Prochain palier · ") + (km(following) if family == "distance" else format_stat(following))
			if family == "jump":
				detail += " m"
		if earned.size() > 1:
			detail = "%d paliers · " % earned.size() + detail
		if quests.reached[earned.front()] == Career.Award.BONUS:
			detail = ("Défi bonus · " if earned.size() == 1 else "Défis bonus · ") + detail
		rows.append([family, _title(earned.back()), detail, -1.0, true])
	for id in quests.reached:
		if not _earned(quests, id) or Career.TARGETS.has(id.get_slice("_", 0)):
			continue
		var title := _title(id)
		var detail := "Premier arrêt devant un géant" if id == "giant" else "Première victoire"
		if id == "all_giants" and quests.seen_giants.size() < Career.Giants.ALL.size():
			title = GIANTS_OBJECTIVE
			detail = "Objectif validé"
		elif id == "all_giants" or id in Career.COLLECTIONS:
			detail = "Collection complète"
		if quests.reached[id] == Career.Award.BONUS:
			detail = "Défi bonus · " + detail
		rows.append(["", title, detail, -1.0, true])
	if rows.size() > 5:
		var others := rows.size() - 4
		rows = rows.slice(0, 4)
		rows.append(["", "%d autres objectifs" % others, "Objectifs validés", -1.0, true])
	return rows


func prepare_card(run: Run, results: bool) -> void:
	_credit(run.quests)
	if results:
		_profile.record_quest_bests(run.quests.counts)
	var completed := _profile.completed_quests
	var heading := "Objectifs"
	var rows := _objectives(run, completed)
	if results:
		var rewards := _summary(run.quests, completed)
		heading = "À retenter" if rewards.is_empty() else "Bilan"
		rows = rows.slice(0, 3) if rewards.is_empty() else rewards
	var total := Career.ids().size()
	if rows.is_empty():
		heading = "100 %"
		rows.append(["", "Carrière complète", "Tous les objectifs sont validés !", -1.0, true])
	var points := run.quests.reached.values().count(Career.Award.POINT)
	var footer := "+1 point de talent · %d maximum" % Career.max_points()
	if run.quests.reached.values().has(Career.Award.FAILED):
		footer = "Échec de sauvegarde du profil"
	elif completed.size() == total:
		footer = "%d points de talent gagnés" % Career.max_points()
	elif completed.size() >= Career.max_points():
		footer = "%d points gagnés · Vise les 100 %% !" % Career.max_points()
	elif points > 0:
		footer = ("1 point gagné" if points == 1 else "%d points gagnés" % points) + " sur cette course"
	card.content(heading, completed.size(), total, rows, footer)
