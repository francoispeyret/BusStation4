extends RefCounted
## Relie la course au profil local. Seul le contrôleur solo appelle advance.

const Run := preload("res://arcade/run.gd")
const Career := preload("res://arcade/career.gd")
const Options := preload("res://ui/cabinet_options.gd")
const Card := preload("res://ui/career_card.gd")
const Notice := preload("res://ui/quest_notice.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const TITLES := {"tickets": "Tickets ramassés", "passengers": "Passagers embarqués", "score": "Meilleur score"}
const SUFFIXES := {"tickets": " tickets ramassés", "passengers": " passagers embarqués", "score": " points"}

var card := Card.new()
var notice := Notice.new()
var _profile: Options
var _bosses := {}
var _settled := 0
var _retry_in := 0.0
var _giant_done := false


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


static func boss_catalogue() -> Dictionary:
	var bosses := {}
	for lap: int in Run.BOSS_SCHEDULE:
		var boss: Run.BossEncounter = Run.BOSS_SCHEDULE[lap].new()
		bosses["boss_" + boss.id] = [boss.title, "Tour %d" % lap]
	var michu := Run.Michu.new()
	bosses["boss_" + michu.id] = [michu.title, "%d infractions" % Run.MICHU_INFRACTIONS]
	return bosses


func reset() -> void:
	_settled = 0
	_retry_in = 0.0
	_giant_done = _profile.completed_quests.has("giant")
	notice.clear_all()
	card.hide()


func advance(run: Run, delta: float, bottom: float) -> void:
	if _settled != run.quests.reached.size():
		_retry_in -= delta
		if _retry_in <= 0.0:
			_credit(run.quests)
	if run.phase == "boss_dialogue":
		notice.hide()
	else:
		notice.advance(delta, _profile.reduced_motion, bottom)


func _credit(quests: Career) -> void:
	for id in quests.reached:
		if quests.reached[id] not in [Career.Award.PENDING, Career.Award.FAILED]:
			continue
		var award := _profile.complete_quest(id)
		quests.reached[id] = award
		if award == Career.Award.FAILED:
			_retry_in = 3.0
			return
		if id == "giant":
			_giant_done = true
		if award == Career.Award.POINT or award == Career.Award.BONUS:
			notice.push(_title(id), award == Career.Award.POINT)
	_settled = quests.reached.size()


func _title(id: String) -> String:
	if id == "giant":
		return "Un arrêt de géant"
	if _bosses.has(id):
		return _bosses[id][0]
	return format_stat(id.get_slice("_", 1).to_int()) + SUFFIXES[id.get_slice("_", 0)]


func giant_hint(run: Run, gamepad: bool, playstation: bool) -> String:
	if _giant_done and (run.speed >= 1.0 or not _earned(run.quests, "giant")):
		return ""
	var distance := run.giant_distance()
	if distance < Career.GIANT_NEAR or distance > 140.0:
		return ""
	if _giant_done or (distance > Career.GIANT_FAR and run.speed < 2.0):
		var up := ("R2" if playstation else "RT") if gamepad else Keyboard.names("speed_up_p2")[0]
		return up + (" · Repartir" if _giant_done else " · Approche encore un peu")
	if run.quests.stopped > 0.0:
		return "Reste à l’arrêt une seconde"
	if distance > Career.GIANT_FAR:
		return "Géant à %d m · Ralentis bientôt" % ceili(distance)
	var down := ("L2" if playstation else "LT") if gamepad else Keyboard.names("speed_down_p2")[0]
	return "Maintiens %s jusqu’à l’arrêt" % down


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
		rows.append([family, TITLES[family], detail, float(count) / mark, false])
	if not completed.has("giant") or _earned(run.quests, "giant"):
		var done := completed.has("giant")
		rows.append(["giant", "S’arrêter devant un géant", "Arrêt validé" if done else "1 seconde à 0 km/h", -1.0, done])
	var candidates := _bosses.keys()
	if run.michu_lap > 0:
		candidates.push_front("boss_" + Run.Michu.ID)
	if run.boss != null:
		candidates.push_front("boss_" + run.boss.id)
	for id in candidates:
		if not completed.has(id):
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
			detail = ("Prochain à " if earned.size() > 1 else "Prochain palier · ") + format_stat(following)
		if earned.size() > 1:
			detail = "%d paliers · " % earned.size() + detail
		if quests.reached[earned.front()] == Career.Award.BONUS:
			detail = ("Défi bonus · " if earned.size() == 1 else "Défis bonus · ") + detail
		rows.append([family, _title(earned.back()), detail, -1.0, true])
	for id in quests.reached:
		if not _earned(quests, id) or Career.TARGETS.has(id.get_slice("_", 0)):
			continue
		var detail := "Premier arrêt devant un géant" if id == "giant" else "Première victoire"
		if quests.reached[id] == Career.Award.BONUS:
			detail = "Défi bonus · " + detail
		rows.append(["", _title(id), detail, -1.0, true])
	if rows.size() > 5:
		var others := rows.size() - 4
		rows = rows.slice(0, 4)
		rows.append(["", "%d autres objectifs" % others, "Objectifs validés", -1.0, true])
	return rows


func prepare_card(run: Run, results: bool) -> void:
	_credit(run.quests)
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
	var footer := "+1 point de talent · %d maximum" % Career.MAX_POINTS
	if run.quests.reached.values().has(Career.Award.FAILED):
		footer = "Échec de sauvegarde du profil"
	elif completed.size() == total:
		footer = "%d points de talent gagnés" % Career.MAX_POINTS
	elif completed.size() >= Career.MAX_POINTS:
		footer = "%d points gagnés · Vise les 100 %% !" % Career.MAX_POINTS
	elif points > 0:
		footer = ("1 point gagné" if points == 1 else "%d points gagnés" % points) + " sur cette course"
	card.content(heading, completed.size(), total, rows, footer)
