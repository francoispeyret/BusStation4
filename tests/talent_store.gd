extends SceneTree
## Achats et progression du garage sur des profils temporaires.

const Options := preload("res://ui/cabinet_options.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const Career := preload("res://arcade/career.gd")
const Talents := preload("res://arcade/talents.gd")

var failed := false
var changes := 0


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _check_quests(directory: String) -> void:
	var path := directory.path_join("cabinet.json")
	var options = Options.instantiate()
	root.add_child(options)
	options.setup(null, directory, Store.new(directory))
	changes = 0
	options.talent_points_changed.connect(func(): changes += 1)
	var other := Store.new(directory)
	_check(options.complete_quest("tickets_10") == Career.Award.POINT
		and options.talent_points == 1 and changes == 1, "La première réussite crée le profil et crédite un point")
	var copy: Dictionary = options.completed_quests
	copy.clear()
	_check(options.completed_quests == {"tickets_10": true}
		and other.complete_quest("tickets_10") == Career.Award.DUPLICATE and other.values.talent_points == 1,
		"Une copie du carnet ou une seconde session ne permet pas de reprendre le même point")
	_check(other.buy_talent("capacity") and other.set_value("volume", 42)
		and other.complete_quest("giant") == Career.Award.POINT, "Dépense, réglage et validation depuis une autre session")
	_check(options.complete_quest("giant") == Career.Award.DUPLICATE and changes == 1
		and options.talent_ranks == {"capacity": 1}, "La relecture actualise les achats sans recréditer le géant")
	var ids := Career.ids().duplicate()
	_check(ids.size() == 47 and Career.max_points() == 38, "47 objectifs pour 38 points de talent")
	ids.erase("tickets_10")
	ids.erase("giant")
	for i in ids.size():
		var expected := Career.Award.POINT if i + 2 < Career.max_points() else Career.Award.BONUS
		_check(options.complete_quest(ids[i]) == expected, "Récompense du palier %s" % ids[i])
	var saved := Store.new(directory)
	_check(saved.completed_quests.size() == Career.ids().size() and saved.values.talent_points == 37
		and saved.values.talent_ranks == {"capacity": 1} and saved.values.volume == 42 and changes == 37,
		"Les neuf défis bonus ne changent pas le solde de 38 points moins un achat")
	_check(options.complete_quest("tickets_500") == Career.Award.FAILED
		and options.completed_quests.size() == Career.ids().size() and changes == 37, "Aucun point pour le seuil retiré")
	_check(saved.buy_talent("airstyle_big") and saved.values.talent_points == 34
		and not saved.buy_talent("airstyle_big") and saved.buy_talent("airstyle_small")
		and saved.values.talent_points == 31 and saved.talent_refund() == 7,
		"Chaque bonus AIRSTYLE coûte trois points, sans prérequis, en plus de la capacité")
	var stale := Store.new(directory)
	_check(saved.buy_talent("speed") and not stale.reset_talents() and stale.talent_refund() == 8,
		"Un achat concurrent doit être relu avant de confirmer la remise à zéro")
	_check(stale.reset_talents() and not saved.reset_talents() and not stale.reset_talents(),
		"Une nouvelle tentative ne crédite pas de second remboursement")
	var reset := Store.new(directory)
	_check(reset.values.talent_points == Career.max_points() and reset.values.talent_ranks.is_empty()
		and reset.completed_quests.size() == Career.ids().size() and reset.values.volume == 42
		and reset.complete_quest("giant") == Career.Award.DUPLICATE and reset.buy_talent("airstyle_small")
		and reset.values.talent_points == 35, "Les points sont réutilisables sans perdre les objectifs ni les réglages")
	options.queue_free()

	# Un profil complet sous l’ancien plafond a déjà dépensé quatre de ses 24 points.
	Store.write_json(path, {"completed_quests": reset.completed_quests, "talent_points": 20,
		"talent_ranks": {"capacity": 1, "airstyle_big": 1}})
	var migrated := Store.new(directory)
	_check(migrated.values.talent_points == 34 and migrated.talent_refund() == 4,
		"Les quatorze points manquants sont disponibles sans perdre les achats")
	for id in Talents.LIMITS:
		for i in range(migrated.values.talent_ranks.get(id, 0), Talents.LIMITS[id]):
			_check(migrated.buy_talent(id), "Le rattrapage finance %s au rang %d" % [id, i + 1])
	migrated = Store.new(directory)
	_check(migrated.values.talent_ranks == Talents.LIMITS and migrated.values.talent_points == 0
		and migrated.reset_talents() and Store.new(directory).values.talent_points == Career.max_points(),
		"Tous les rangs sont accessibles, sans double crédit à la relecture ou au remboursement")

	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"talent_points":6,"talent_ranks":{"dodge":2},"future":9,'
		+ '"completed_quests":{"unknown":true,"giant":1,"tickets_10":false}}')
	file.close()
	var previous := Store.new(directory)
	_check(previous.completed_quests.is_empty() and previous.complete_quest("tickets_10") == Career.Award.POINT
		and previous.values.talent_points == 7 and previous.values.talent_ranks == {"dodge": 2}
		and JSON.parse_string(FileAccess.get_file_as_string(path)).future == 9,
		"Les validations invalides sont isolées, le solde existant et les autres données sont conservés")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	_check(previous.complete_quest("giant") == Career.Award.FAILED and FileAccess.get_file_as_string(path) == "{"
		and previous.values.talent_points == 7 and not previous.completed_quests.has("giant"),
		"Une lecture impossible ne remplace pas le profil et ne valide aucune quête")
	_check(not previous.set_value("sound", false) and not previous.values.sound
		and FileAccess.get_file_as_string(path) == "{" and previous.values.talent_points == 7,
		"Un réglage reste en session sans écraser le profil illisible")


func _exercise() -> void:
	var temp := DirAccess.create_temp("bs4-talents-")
	if not temp:
		quit(1)
		return
	var directory := temp.get_current_dir()
	var path := directory.path_join("cabinet.json")
	_check(Talents.valid_ranks({}) and Talents.valid_ranks(Talents.LIMITS), "Rangs initiaux et maximaux valides")
	for invalid in [{"dodge": 6}, {"capacity": 3}, {"swap": 2}, {"speed": -1}, {"direct": false}, {"hydro": 2.5},
			{"other": 1}, {"airstyle_small": 2}, {"airstyle_big": 3}, {"airstyle_ultra": 2}, {"jump_height": 4}]:
		_check(not Talents.valid_ranks(invalid), "Rangs invalides acceptés %s" % invalid)

	# Le profil précédent ne contenait que le solde de points.
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"talent_points":2,"volume":27,"future_key":42}')
	file.close()
	var options = Options.instantiate()
	root.add_child(options)
	options.setup(null, directory, Store.new(directory))
	options.talent_points_changed.connect(func(): changes += 1)
	_check(options.talent_points == 2 and options.talent_ranks.is_empty(), "Reprise du solde précédent")
	_check(not options.buy_talent("airstyle_big") and not options.buy_talent("airstyle_small") and not options.buy_talent("airstyle_ultra")
		and options.talent_points == 2 and changes == 0, "Deux points ne suffisent pour aucun des trois talents AIRSTYLE")
	_check(not options.buy_talent("other") and options.buy_talent("direct")
		and not options.buy_talent("direct") and options.talent_points == 1 and changes == 1,
		"Un seul point et une seule notification pour un talent à rang unique")
	var other := Store.new(directory)
	_check(options.buy_talent("speed") and not options.buy_talent("speed") and changes == 2
		and options.talent_points == 0, "Aucun achat à crédit")
	_check(not other.buy_talent("swap") and other.values.talent_points == 0,
		"Le dernier point dépensé ne peut être repris par une session plus ancienne")
	var saved := Store.new(directory)
	_check(saved.values.talent_ranks == {"direct": 1, "speed": 1} and saved.values.talent_ranks.speed is int
		and saved.values.volume == 27 and JSON.parse_string(FileAccess.get_file_as_string(path)).future_key == 42,
		"La relecture conserve les rangs entiers et les autres préférences")

	# Solde préexistant supérieur au coût total, pour vérifier la conservation du reste.
	options.talent_points = 38
	for branch in Talents.BRANCHES:
		for id in branch:
			for i in range(options.talent_ranks.get(id, 0), Talents.LIMITS[id]):
				_check(options.buy_talent(id), "Achat de %s au rang %d" % [id, i + 1])
			_check(not options.buy_talent(id), "Le rang maximal bloque tout nouvel achat de %s" % id)
	_check(options.talent_points == 2 and Store.new(directory).values.talent_ranks == Talents.LIMITS
		and Talents.spent(Talents.LIMITS) == 38, "Les rangs restants coûtent 36 points, le solde non utilisé est conservé")
	var overpaid := Store.new(directory)
	_check(overpaid.reset_talents() and overpaid.values.talent_points == Career.max_points(),
		"Un profil incohérent ne rembourse pas au-delà du plafond de carrière")
	options.queue_free()
	await process_frame

	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"talent_points":5,"talent_ranks":{"capacity":3,"swap":1}}')
	file.close()
	var previous := Store.new(directory)
	_check(previous.values.talent_ranks == {"capacity": 2, "swap": 1}
		and not previous.buy_talent("capacity") and previous.values.talent_points == 5,
		"L’ancien rang trois reste au maximum sans changer le solde")
	_check(previous.talent_refund() == 4 and previous.buy_talent("airstyle_big")
		and Store.new(directory).talent_refund() == 7 and previous.reset_talents()
		and previous.values.talent_points == 9, "L’ancien troisième rang payé est remboursé même après un autre achat")

	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"talent_points":-1,"talent_ranks":{"dodge":2,"hydro":4,"capacity":4,"speed":0.5,"swap":true,"other":1}}')
	file.close()
	var malformed := Store.new(directory)
	_check(malformed.values.talent_points == 0 and malformed.values.talent_ranks == {"dodge": 2},
		"Les entrées incorrectes sont isolées")
	var unavailable := Store.new(directory.path_join("absent"))
	unavailable.values.talent_points = 1
	_check(not unavailable.buy_talent("swap") and not unavailable.reset_talents()
		and unavailable.values.talent_points == 1
		and unavailable.values.talent_ranks.is_empty(), "Une écriture impossible ne valide aucune transaction")
	_check(unavailable.complete_quest("giant") == Career.Award.FAILED
		and unavailable.values.talent_points == 1 and unavailable.completed_quests.is_empty(),
		"Une écriture impossible ne crédite aucun point et ne consomme pas la quête")
	var quests := DirAccess.create_temp("bs4-quests-")
	_check_quests(quests.get_current_dir())
	await process_frame
	if not failed:
		print("Garage vérifié, 47 objectifs, 38 points, achats et reprise des profils.")
	quit(1 if failed else 0)
